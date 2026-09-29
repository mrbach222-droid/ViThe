(() => {
  const STATUS = [
    "Cần tác động tiếp",
    "Chây ì / trốn tránh",
    "Khó khăn cần phương án",
    "Có hứa hẹn"
  ];

  const emptyState = () => ({
    version: 1,
    customers: [],
    settings: {
      remindersEnabled: true,
      dayBeforeHour: 18,
      sameDayHour: 8,
      photoQuality: 0.48
    }
  });

  let state = emptyState();
  let activeFilter = "Tất cả";
  let currentCustomerId = null;
  let actionLocation = null;
  let actionPhotoFull = "";
  let actionPhotoThumb = "";
  let appLoaded = false;
  let pendingNativeCustomer = null;
  let customerDialogReturnToDetail = false;
  let actionDialogReturnToDetail = false;

  const $ = (id) => document.getElementById(id);
  const esc = (v="") => String(v).replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c]));
  const uid = () => (crypto.randomUUID ? crypto.randomUUID() : Date.now().toString(36) + Math.random().toString(36).slice(2));

  window.Native = {
    pending: new Map(),
    call(action, data = null) {
      if (!window.webkit?.messageHandlers?.debtmanager) {
        return Promise.resolve({ __webFallback: true });
      }
      const id = uid();
      return new Promise((resolve, reject) => {
        this.pending.set(id, { resolve, reject });
        window.webkit.messageHandlers.debtmanager.postMessage({ id, action, data });
        setTimeout(() => {
          if (!this.pending.has(id)) return;
          this.pending.delete(id);
          reject(new Error("Native timeout"));
        }, 180000);
      });
    },
    receive(message) {
      const entry = this.pending.get(message.id);
      if (!entry) return;
      this.pending.delete(message.id);
      if (message.ok) entry.resolve(message.data);
      else entry.reject(new Error(message.error || "Native error"));
    }
  };

  function haptic(style="selection") {
    window.webkit?.messageHandlers?.visuals?.postMessage({ type:"haptic", style });
  }

  function toast(text) {
    const el = $("toast");
    el.textContent = text;
    el.classList.add("show");
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => el.classList.remove("show"), 2300);
  }
  function showTransfer(title, percent = 0, detail = "") {
    const overlay = $("transferOverlay");
    $("transferTitle").textContent = title || "Đang xử lý dữ liệu";
    $("transferPercent").textContent = `${Math.max(0, Math.min(100, Number(percent) || 0))}%`;
    $("transferBar").style.width = `${Math.max(0, Math.min(100, Number(percent) || 0))}%`;
    $("transferDetail").textContent = detail || "Vui lòng chờ…";
    overlay.classList.remove("hidden");
  }

  function hideTransfer(delay = 0) {
    clearTimeout(hideTransfer.timer);
    hideTransfer.timer = setTimeout(() => $("transferOverlay").classList.add("hidden"), delay);
  }


  function fillStatusSelect(select, value) {
    select.innerHTML = STATUS.map(s => `<option${s===value?" selected":""}>${s}</option>`).join("");
  }

  async function loadState() {
    try {
      const result = await Native.call("load");
      if (result?.__webFallback) {
        const raw = localStorage.getItem("quanlykhachno.state");
        state = raw ? JSON.parse(raw) : emptyState();
      } else {
        state = result || emptyState();
      }
    } catch {
      const raw = localStorage.getItem("quanlykhachno.state");
      state = raw ? JSON.parse(raw) : emptyState();
    }
    if (!Array.isArray(state.customers)) state.customers = [];
    if (!state.settings) state.settings = emptyState().settings;
    renderAll();
    appLoaded = true;
    if (pendingNativeCustomer) {
      const id = pendingNativeCustomer;
      pendingNativeCustomer = null;
      setTimeout(() => openCustomer(id), 80);
    }
  }

  async function saveState(message = "Đã lưu") {
    try {
      const result = await Native.call("save", state);
      if (result?.__webFallback) {
        localStorage.setItem("quanlykhachno.state", JSON.stringify(state));
      }
      if (message) toast(message);
    } catch {
      localStorage.setItem("quanlykhachno.state", JSON.stringify(state));
      if (message) toast(message + " (cục bộ)");
    }
    renderAll();
  }

  function parseDate(value) {
    if (!value) return null;
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }

  function dayKey(d) {
    return [d.getFullYear(), String(d.getMonth()+1).padStart(2,"0"), String(d.getDate()).padStart(2,"0")].join("-");
  }

  function isToday(value) {
    const d = parseDate(value);
    return d && dayKey(d) === dayKey(new Date());
  }

  function timeLabel(value) {
    const d = parseDate(value);
    if (!d) return "Chưa hẹn";
    const today = new Date();
    const diffDays = Math.floor((new Date(d.getFullYear(),d.getMonth(),d.getDate()) - new Date(today.getFullYear(),today.getMonth(),today.getDate())) / 86400000);
    const time = d.toLocaleTimeString("vi-VN",{hour:"2-digit",minute:"2-digit"});
    if (diffDays < 0) return `Quá hẹn · ${d.toLocaleDateString("vi-VN")} ${time}`;
    if (diffDays === 0) return `Hôm nay · ${time}`;
    if (diffDays === 1) return `Ngày mai · ${time}`;
    return `${d.toLocaleDateString("vi-VN")} · ${time}`;
  }

  function urgencyClass(value) {
    const d = parseDate(value);
    if (!d) return "";
    const now = new Date();
    if (d < now && !isToday(value)) return "urgent";
    if (isToday(value)) return "today";
    return "";
  }

  function customerScore(c) {
    let score = c.priority ? 120 : 0;
    if (c.status === "Có hứa hẹn") score += 65;
    const d = parseDate(c.nextActionAt);
    if (d) {
      const hours = (d - new Date()) / 3600000;
      if (hours < 0) score += 100;
      else if (hours <= 24) score += 90;
      else if (hours <= 72) score += 60;
      else if (hours <= 168) score += 30;
    }
    return score;
  }

  function sortedCustomers(list) {
    return [...list].sort((a,b) => {
      const score = customerScore(b) - customerScore(a);
      if (score) return score;
      const ad = parseDate(a.nextActionAt)?.getTime() ?? Number.MAX_SAFE_INTEGER;
      const bd = parseDate(b.nextActionAt)?.getTime() ?? Number.MAX_SAFE_INTEGER;
      if (ad !== bd) return ad - bd;
      return (a.code || "").localeCompare(b.code || "", "vi");
    });
  }

  function renderAll() {
    renderSummary();
    renderFilters();
    renderCustomers();
    renderSchedule();
    refreshDetailIfOpen();
  }

  function renderSummary() {
    $("sumTotal").textContent = state.customers.length;
    $("sumToday").textContent = state.customers.filter(c => isToday(c.nextActionAt)).length;
    $("sumPromise").textContent = state.customers.filter(c => c.status === "Có hứa hẹn").length;
  }

  function renderFilters() {
    const items = ["Tất cả", ...STATUS];
    $("statusFilter").innerHTML = items.map(s =>
      `<button class="${activeFilter===s?"active":""}" data-filter="${esc(s)}">${esc(s)}</button>`
    ).join("");
    $("filterButton").textContent = activeFilter;
  }

  function renderCustomers() {
    const q = $("searchInput").value.trim().toLocaleLowerCase("vi");
    let list = state.customers.filter(c => {
      const matchesText = !q || [c.code,c.name,c.phone].some(x => String(x||"").toLocaleLowerCase("vi").includes(q));
      const matchesStatus = activeFilter === "Tất cả" || c.status === activeFilter;
      return matchesText && matchesStatus;
    });
    list = sortedCustomers(list);
    $("visibleCount").textContent = `${list.length} khách`;
    const root = $("customerList");
    if (!list.length) {
      root.innerHTML = '<div class="empty">Chưa có khách phù hợp. Bấm “＋” để thêm khách hàng đầu tiên.</div>';
      return;
    }
    root.innerHTML = list.map(c => {
      const next = c.nextActionAt ? timeLabel(c.nextActionAt) : "Chưa hẹn";
      return `<button class="customer-row ${c.priority?"priority":""}" data-id="${esc(c.id)}">
        <div class="customer-main">
          <div class="customer-top"><span class="code">${esc(c.code || "—")}</span><span class="customer-name">${esc(c.name || "Chưa đặt tên")}</span></div>
          <div class="customer-bottom"><span class="status-dot"></span><span class="status-text">${esc(c.status || STATUS[0])}${c.priority?" · Ưu tiên":""}</span></div>
        </div>
        <div class="next-time ${urgencyClass(c.nextActionAt)}">${esc(next)}</div>
      </button>`;
    }).join("");
  }

  function renderSchedule() {
    const list = state.customers
      .filter(c => c.nextActionAt)
      .sort((a,b) => parseDate(a.nextActionAt) - parseDate(b.nextActionAt));
    const root = $("scheduleList");
    if (!list.length) {
      root.innerHTML = '<div class="empty">Chưa có lịch hẹn hoặc hứa hẹn.</div>';
      return;
    }
    root.innerHTML = list.map(c => `<button class="schedule-row customer-row" data-id="${esc(c.id)}">
      <div class="customer-main">
        <div class="customer-top"><span class="code">${esc(c.code||"—")}</span><span class="customer-name">${esc(c.name)}</span></div>
        <div class="customer-bottom"><span class="status-dot"></span><span class="status-text">${esc(c.nextActionType || "Tác động tiếp")} · ${esc(c.status || "")}</span></div>
      </div>
      <div class="next-time ${urgencyClass(c.nextActionAt)}">${esc(timeLabel(c.nextActionAt))}</div>
    </button>`).join("");
  }

  function openAddCustomer() {
    haptic("soft");
    customerDialogReturnToDetail = false;
    currentCustomerId = null;
    $("customerDialogTitle").textContent = "Thêm khách hàng";
    $("customerId").value = "";
    $("customerCode").value = "";
    $("customerName").value = "";
    $("customerPhone").value = "";
    fillStatusSelect($("customerStatus"), STATUS[0]);
    $("customerPriority").checked = false;
    $("nextActionType").value = "";
    $("nextActionAt").value = "";
    $("customerDialog").showModal();
  }

  function openEditCustomer(id) {
    const c = state.customers.find(x => x.id === id);
    if (!c) return;
    currentCustomerId = id;
    $("customerDialogTitle").textContent = "Sửa khách hàng";
    $("customerId").value = c.id;
    $("customerCode").value = c.code || "";
    $("customerName").value = c.name || "";
    $("customerPhone").value = c.phone || "";
    fillStatusSelect($("customerStatus"), c.status || STATUS[0]);
    $("customerPriority").checked = !!c.priority;
    $("nextActionType").value = c.nextActionType || "";
    $("nextActionAt").value = c.nextActionAt || "";
    $("customerDialog").showModal();
  }

  function openCustomer(id) {
    const c = state.customers.find(x => x.id === id);
    if (!c) {
      toast("Không tìm thấy khách hàng này.");
      return;
    }
    currentCustomerId = id;
    $("detailName").textContent = c.name || "Khách hàng";
    $("detailCode").textContent = c.code || "";
    const chips = [
      c.status,
      c.priority ? "⭐ Ưu tiên" : "",
      c.nextActionType && c.nextActionAt ? `${c.nextActionType}: ${timeLabel(c.nextActionAt)}` : ""
    ].filter(Boolean);
    $("detailMeta").innerHTML = chips.map(x => `<span class="chip">${esc(x)}</span>`).join("");
    renderTimeline(c);
    if (!$("detailDialog").open) $("detailDialog").showModal();
    haptic("selection");
  }

  function renderTimeline(c) {
    const events = [...(c.events || [])].sort((a,b) => String(b.timestamp).localeCompare(String(a.timestamp)));
    const root = $("timeline");
    if (!events.length) {
      root.innerHTML = '<div class="empty">Chưa có lịch sử tác động.</div>';
      return;
    }
    root.innerHTML = events.map(e => {
      const d = parseDate(e.timestamp);
      const when = d ? d.toLocaleString("vi-VN",{dateStyle:"short",timeStyle:"short"}) : "";
      const location = (e.lat != null && e.lon != null)
        ? `<button class="event-location" data-lat="${e.lat}" data-lon="${e.lon}">📍 ${Number(e.lat).toFixed(5)}, ${Number(e.lon).toFixed(5)} · Chỉ đường</button>`
        : "";
      const image = e.thumbnail ? `<button type="button" class="event-image-button" data-event-id="${esc(e.id)}"><img src="${e.thumbnail}" alt="Ảnh tác động"></button>` : "";
      return `<article class="event">
        <div class="event-head"><span>${esc(when)}</span><span>${esc(e.status || "")}</span></div>
        <div class="event-content">${esc(e.content || "").replace(/\n/g,"<br>")}</div>
        ${location}${image}
      </article>`;
    }).join("");
  }

  async function openEventImage(eventId) {
    const c = state.customers.find(x => x.id === currentCustomerId);
    const record = c?.events?.find(x => x.id === eventId);
    if (!record?.thumbnail) return;

    $("imageViewer").src = record.thumbnail;
    $("imageViewerStatus").textContent = record.imageRef ? "Đang tải bản ảnh nét…" : "Đang xem bản ảnh nhẹ.";
    if (!$("imageDialog").open) $("imageDialog").showModal();

    if (!record.imageRef) return;
    try {
      const result = await Native.call("loadMedia", {
        ref: record.imageRef,
        storage: record.imageStorage || "local"
      });
      if (result?.dataUrl) {
        $("imageViewer").src = result.dataUrl;
        $("imageViewerStatus").textContent = "Ảnh chất lượng đầy đủ đã lưu.";
      } else {
        $("imageViewerStatus").textContent = "Đang xem bản ảnh nhẹ.";
      }
    } catch {
      $("imageViewerStatus").textContent = "Không tải được bản nét, đang hiển thị bản ảnh nhẹ.";
    }
  }

  function refreshDetailIfOpen() {
    if (!$("detailDialog").open || !currentCustomerId) return;
    const c = state.customers.find(x => x.id === currentCustomerId);
    if (!c) return;
    $("detailName").textContent = c.name;
    $("detailCode").textContent = c.code || "";
    renderTimeline(c);
  }

  function openActionDialog() {
    const c = state.customers.find(x => x.id === currentCustomerId);
    if (!c) return;
    actionLocation = null;
    actionPhotoFull = "";
    actionPhotoThumb = "";
    $("actionContent").value = "";
    fillStatusSelect($("actionStatus"), c.status || STATUS[0]);
    $("actionNextType").value = c.nextActionType || "";
    $("actionNextAt").value = c.nextActionAt || "";
    $("locationPreview").textContent = "Chưa lấy tọa độ";
    $("photoPreview").innerHTML = "";
    $("actionPhoto").value = "";
    actionDialogReturnToDetail = $("detailDialog").open;
    Native.call("warmLocation").catch(() => {});
    if ($("detailDialog").open) $("detailDialog").close();
    if (!$("actionDialog").open) $("actionDialog").showModal();
  }

  async function captureLocation() {
    $("locationPreview").textContent = "Đang lấy vị trí…";
    try {
      const pos = await Native.call("getCurrentLocation");
      if (pos?.__webFallback) throw new Error("Native unavailable");
      actionLocation = pos;
      $("locationPreview").textContent = `📍 ${Number(pos.lat).toFixed(6)}, ${Number(pos.lon).toFixed(6)} · sai số ~${Math.round(pos.accuracy || 0)}m`;
      haptic("success");
    } catch {
      $("locationPreview").textContent = "Không lấy được vị trí. Kiểm tra quyền Location trong Cài đặt.";
      toast("Không lấy được tọa độ.");
    }
  }

  function readFileAsDataURL(file) {
    return new Promise((resolve,reject) => {
      const r = new FileReader();
      r.onload = () => resolve(r.result);
      r.onerror = reject;
      r.readAsDataURL(file);
    });
  }

  async function compressImage(file, maxWidth, quality) {
    const src = await readFileAsDataURL(file);
    const img = new Image();
    await new Promise((resolve,reject) => { img.onload=resolve; img.onerror=reject; img.src=src; });
    const scale = Math.min(1, maxWidth / img.width);
    const canvas = document.createElement("canvas");
    canvas.width = Math.max(1, Math.round(img.width * scale));
    canvas.height = Math.max(1, Math.round(img.height * scale));
    canvas.getContext("2d").drawImage(img, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL("image/jpeg", quality);
  }

  async function handlePhoto(file) {
    if (!file) return;
    $("photoPreview").textContent = "Đang nén ảnh…";
    try {
      [actionPhotoFull, actionPhotoThumb] = await Promise.all([
        compressImage(file, 960, Number(state.settings.photoQuality || 0.48)),
        compressImage(file, 220, 0.52)
      ]);
      $("photoPreview").innerHTML = `<img src="${actionPhotoThumb}" alt="Ảnh xem trước">`;
    } catch {
      $("photoPreview").textContent = "Không đọc được ảnh.";
    }
  }

  async function saveAction(event) {
    event.preventDefault();
    const c = state.customers.find(x => x.id === currentCustomerId);
    if (!c) return;

    const record = {
      id: uid(),
      timestamp: new Date().toISOString(),
      content: $("actionContent").value.trim(),
      status: $("actionStatus").value
    };

    if (actionLocation) {
      record.lat = actionLocation.lat;
      record.lon = actionLocation.lon;
      record.accuracy = actionLocation.accuracy;
    }

    if (actionPhotoThumb) {
      record.thumbnail = actionPhotoThumb;
      try {
        const saved = await Native.call("saveMedia", { base64: actionPhotoFull, customerId: c.id });
        if (saved && !saved.__webFallback) {
          record.imageRef = saved.ref;
          record.imageStorage = saved.storage;
        }
      } catch {
        record.imageStorage = "thumbnail-only";
      }
    }

    c.status = $("actionStatus").value;
    c.nextActionType = $("actionNextType").value;
    c.nextActionAt = $("actionNextAt").value;
    c.events = Array.isArray(c.events) ? c.events : [];
    c.events.push(record);

    actionDialogReturnToDetail = false;
    $("actionDialog").close();
    await saveState("Đã lưu lịch sử tác động");
    openCustomer(c.id);
  }

  function changePage(name) {
    document.querySelectorAll(".page").forEach(p => p.classList.toggle("active", p.id === `page-${name}`));
    document.querySelectorAll(".nav-btn[data-page]").forEach(b => b.classList.toggle("active", b.dataset.page === name));
    if (name === "data") refreshDataStatus();
    haptic("selection");
  }

  async function refreshDataStatus() {
    try {
      const s = await Native.call("notificationStatus");
      if (s?.__webFallback) $("notificationStatus").textContent = "Chỉ khả dụng trong app iOS.";
      else $("notificationStatus").textContent = `Đã lên lịch: ${s.scheduled || 0}${s.nextReminder ? " · Lần tới: " + s.nextReminder : ""}`;
    } catch { $("notificationStatus").textContent = "Chưa đọc được trạng thái thông báo."; }

    $("driveStatus").textContent = "Sao lưu: chọn Google Drive trong bảng chia sẻ iOS · Khôi phục: chọn file backup từ Drive.";
  }

  window.DebtApp = {
    openCustomerFromNative(id) {
      if (!appLoaded) {
        pendingNativeCustomer = id;
        return;
      }
      openCustomer(id);
    },
    nativeTransferProgress(payload = {}) {
      showTransfer(
        payload.title || (payload.kind === "restore" ? "Khôi phục dữ liệu" : "Đang sao lưu"),
        payload.percent || 0,
        payload.detail || ""
      );
      if (Number(payload.percent) >= 100) hideTransfer(1100);
    }
  };

  document.addEventListener("click", async (e) => {
    const close = e.target.closest("[data-close]");
    if (close) {
      const dialogID = close.dataset.close;
      const dlg = $(dialogID);
      const shouldReturn =
        (dialogID === "actionDialog" && actionDialogReturnToDetail) ||
        (dialogID === "customerDialog" && customerDialogReturnToDetail);
      if (dlg?.open) dlg.close();
      if (dialogID === "actionDialog") actionDialogReturnToDetail = false;
      if (dialogID === "customerDialog") customerDialogReturnToDetail = false;
      if (shouldReturn && currentCustomerId) {
        setTimeout(() => openCustomer(currentCustomerId), 30);
      }
      haptic("selection");
      return;
    }

    const row = e.target.closest(".customer-row,.schedule-row");
    if (row?.dataset.id) {
      openCustomer(row.dataset.id);
      return;
    }

    const filter = e.target.closest("[data-filter]");
    if (filter) {
      activeFilter = filter.dataset.filter;
      renderFilters();
      renderCustomers();
      return;
    }

    const photo = e.target.closest(".event-image-button");
    if (photo?.dataset.eventId) {
      openEventImage(photo.dataset.eventId);
      return;
    }

    const loc = e.target.closest(".event-location");
    if (loc) {
      try { await Native.call("openMaps",{lat:Number(loc.dataset.lat),lon:Number(loc.dataset.lon)}); }
      catch { toast("Không mở được Google Maps."); }
      return;
    }

    const nav = e.target.closest(".nav-btn[data-page]");
    if (nav) changePage(nav.dataset.page);
  });

  $("addCustomerNav").addEventListener("click", openAddCustomer);
  $("searchInput").addEventListener("input", renderCustomers);
  $("filterButton").addEventListener("click", () => $("statusFilter").classList.toggle("hidden"));

  $("customerForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const id = $("customerId").value || uid();
    let c = state.customers.find(x => x.id === id);
    if (!c) {
      c = { id, events: [] };
      state.customers.push(c);
    }
    c.code = $("customerCode").value.trim();
    c.name = $("customerName").value.trim();
    c.phone = $("customerPhone").value.trim();
    c.status = $("customerStatus").value;
    c.priority = $("customerPriority").checked;
    c.nextActionType = $("nextActionType").value;
    c.nextActionAt = $("nextActionAt").value;
    const shouldReturn = customerDialogReturnToDetail;
    customerDialogReturnToDetail = false;
    $("customerDialog").close();
    currentCustomerId = id;
    await saveState("Đã lưu khách hàng");
    if (shouldReturn) openCustomer(id);
  });

  $("addAction").addEventListener("click", openActionDialog);
  $("editCustomer").addEventListener("click", () => {
    customerDialogReturnToDetail = true;
    if ($("detailDialog").open) $("detailDialog").close();
    if (currentCustomerId) openEditCustomer(currentCustomerId);
  });
  $("captureLocation").addEventListener("click", captureLocation);
  $("actionPhoto").addEventListener("change", e => handlePhoto(e.target.files?.[0]));
  $("actionForm").addEventListener("submit", saveAction);

  $("enableNotifications").addEventListener("click", async () => {
    try {
      const r = await Native.call("enableNotifications");
      if (r?.granted) {
        await Native.call("syncNotifications");
        toast("Đã bật nhắc lịch khách hàng.");
      } else toast("Chưa cấp quyền thông báo.");
    } catch { toast("Không bật được thông báo."); }
    refreshDataStatus();
  });

  $("testNotifications").addEventListener("click", async () => {
    try {
      await Native.call("testNotification");
      toast("Đã lên lịch 4 thông báo thử, bắt đầu sau 10 giây.");
    } catch { toast("Không tạo được thông báo thử."); }
  });

  $("backupToDrive").addEventListener("click", async () => {
    showTransfer("Đang sao lưu", 0, "Đang chuẩn bị dữ liệu khách hàng và ảnh…");
    try {
      const r = await Native.call("exportDriveBackup");
      if (r?.cancelled) {
        hideTransfer(250);
        return;
      }
      showTransfer("Sao lưu thành công", 100, "Bản sao lưu đã được gửi tới nơi bạn chọn.");
      $("driveStatus").textContent = "Đã sao lưu thành công.";
      toast("Đã sao lưu thành công.");
      hideTransfer(1200);
    } catch {
      hideTransfer(150);
      toast("Sao lưu chưa thành công.");
    }
  });

  $("restoreFromDrive").addEventListener("click", async () => {
    showTransfer("Khôi phục dữ liệu", 0, "Chọn file backup từ Google Drive…");
    try {
      const r = await Native.call("restoreDriveBackup");
      if (r?.cancelled) {
        hideTransfer(250);
        return;
      }

      if (r?.restored && r.state) {
        state = r.state;
        if (!Array.isArray(state.customers)) state.customers = [];
        if (!state.settings) state.settings = emptyState().settings;
        renderAll();
        showTransfer(
          "Khôi phục thành công",
          100,
          `Đã khôi phục ${r.customers || state.customers.length} khách hàng${r.media ? " và " + r.media + " ảnh" : ""}.`
        );
        $("driveStatus").textContent = "Đã khôi phục dữ liệu thành công.";
        toast("Khôi phục thành công.");
        hideTransfer(1400);
      }
    } catch {
      hideTransfer(150);
      toast("Khôi phục thất bại. Kiểm tra lại file backup.");
    }
  });

  $("exportCSV").addEventListener("click", async () => {
    try { await Native.call("exportCSV"); }
    catch { toast("Không xuất được file Excel/CSV."); }
  });

  $("exportJSON").addEventListener("click", async () => {
    try { await Native.call("exportJSON"); }
    catch { toast("Không xuất được file JSON."); }
  });

  fillStatusSelect($("customerStatus"), STATUS[0]);
  fillStatusSelect($("actionStatus"), STATUS[0]);
  loadState();
})();
