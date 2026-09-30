(() => {
  const D = window.HENDI_DATA;
  const $ = s => document.querySelector(s);
  const $$ = s => [...document.querySelectorAll(s)];
  const byId = id => D.venues.find(v => v.id === id);
  const planById = id => D.plans.find(p => p.id === id);
  const money = n => new Intl.NumberFormat("vi-VN").format(Math.round(n)) + "đ";
  const budgetText = p => money(p.budgetMin) + " – " + money(p.budgetMax);
  const spendText = v => v.spend ? money(v.spend[0]) + " – " + money(v.spend[1]) : "Kiểm tra giá";
  const uid = p => p + "-" + Date.now().toString(36) + Math.random().toString(36).slice(2,7);

  const DEFAULT_STATE = {
    version:1, favoritePlanIds:[], customPlaces:[], customPlans:[], appointments:[], history:[],
    settings:{remindersEnabled:true,defaultReminderMinutes:120,theme:"glass"}
  };
  let state = JSON.parse(JSON.stringify(DEFAULT_STATE));
  let activeCategory = "all";
  let libraryCategory = "all";
  let currentPlan = null;
  let pendingCoords = null;
  let toastTimer = null;

  const Native = window.Native = {
    pending:new Map(),
    call(action,data=null){
      if (window.webkit?.messageHandlers?.hendi) {
        return new Promise((resolve,reject) => {
          const id = uid("n");
          this.pending.set(id,{resolve,reject});
          window.webkit.messageHandlers.hendi.postMessage({id,action,data});
          setTimeout(() => {
            if (!this.pending.has(id)) return;
            this.pending.delete(id);
            reject(new Error("Native timeout"));
          },12000);
        });
      }
      return fallback(action,data);
    },
    receive(payload){
      const p = this.pending.get(payload.id);
      if (!p) return;
      this.pending.delete(payload.id);
      payload.ok ? p.resolve(payload.data) : p.reject(new Error(payload.error || "Native error"));
    }
  };

  function fallback(action,data){
    if(action==="load"){
      try { return Promise.resolve(JSON.parse(localStorage.getItem("hendi.state")) || DEFAULT_STATE); }
      catch(_){ return Promise.resolve(DEFAULT_STATE); }
    }
    if(action==="save"){
      localStorage.setItem("hendi.state",JSON.stringify(data));
      return Promise.resolve({saved:true});
    }
    if(action==="haptic") return Promise.resolve({fired:true});
    if(action==="getLocation"){
      return new Promise((resolve,reject)=>{
        if(!navigator.geolocation) return reject(new Error("Trình duyệt không hỗ trợ vị trí."));
        navigator.geolocation.getCurrentPosition(
          p=>resolve({lat:p.coords.latitude,lon:p.coords.longitude,accuracy:p.coords.accuracy}),
          e=>reject(new Error(e.message)),
          {enableHighAccuracy:true,timeout:3000,maximumAge:20000}
        );
      });
    }
    if(action==="openMap"){
      const q = data?.lat != null && data?.lon != null ? `${data.lat},${data.lon}` : data?.address || "";
      window.open("https://www.google.com/maps/search/?api=1&query="+encodeURIComponent(q),"_blank");
      return Promise.resolve({opened:true});
    }
    if(action==="share"){
      if(navigator.share) return navigator.share({text:data?.text||""}).then(()=>({opened:true}));
      navigator.clipboard?.writeText(data?.text||"");
      toast("Đã sao chép nội dung chia sẻ.");
      return Promise.resolve({opened:true});
    }
    if(action==="export"){
      const blob = new Blob([JSON.stringify(data,null,2)],{type:"application/json"});
      const a=document.createElement("a"); a.href=URL.createObjectURL(blob); a.download="HenDi_SaoLuu.json"; a.click();
      return Promise.resolve({opened:true});
    }
    if(["enableNotifications","notificationStatus","syncNotifications","testNotification"].includes(action))
      return Promise.resolve({granted:false,scheduled:0});
    return Promise.reject(new Error("Không hỗ trợ "+action));
  }

  async function load(){
    try {
      const loaded = await Native.call("load");
      state = {...DEFAULT_STATE,...loaded,settings:{...DEFAULT_STATE.settings,...(loaded.settings||{})}};
      state.favoritePlanIds = Array.isArray(state.favoritePlanIds) ? state.favoritePlanIds : [];
      state.customPlaces = Array.isArray(state.customPlaces) ? state.customPlaces : [];
      state.appointments = Array.isArray(state.appointments) ? state.appointments : [];
    } catch(e) { console.warn(e); }
    renderAll();
  }

  async function save(){
    try { await Native.call("save",state); }
    catch(e){ console.warn(e); toast("Chưa lưu được dữ liệu."); }
  }

  function toast(text){
    const el=$("#toast"); el.textContent=text; el.classList.add("show");
    clearTimeout(toastTimer); toastTimer=setTimeout(()=>el.classList.remove("show"),2100);
  }

  function renderAll(){
    renderCategoryChips();
    renderAreaOptions();
    renderDiscover();
    renderCategoryGrid();
    renderLibrary();
    renderSaved();
    renderAppointments();
    renderNextDate();
    $("#checkedDate").textContent=D.checked;
  }

  function renderCategoryChips(){
    const items=[["all","✨","Tất cả"],...Object.entries(D.categories).map(([k,v])=>[k,v.emoji,v.name])];
    $("#categoryChips").innerHTML=items.map(([k,e,n])=>
      `<button class="chip ${activeCategory===k?"active":""}" data-category="${k}">${e} ${n}</button>`
    ).join("");
  }

  function renderAreaOptions(){
    const select=$("#areaFilter");
    if(select.dataset.ready) return;
    const areas=[...new Set(D.plans.map(p=>p.area))].sort((a,b)=>a.localeCompare(b,"vi"));
    select.innerHTML='<option value="all">Tất cả</option>'+areas.map(a=>`<option>${a}</option>`).join("");
    select.dataset.ready="1";
  }

  function filteredPlans(){
    const cap=$("#budgetFilter")?.value || "all";
    const area=$("#areaFilter")?.value || "all";
    return D.plans.filter(p=>{
      if(activeCategory!=="all" && p.category!==activeCategory) return false;
      if(area!=="all" && p.area!==area) return false;
      if(cap!=="all" && p.budgetMin>Number(cap)) return false;
      return true;
    });
  }

  function renderDiscover(){
    const list=filteredPlans();
    $("#resultCount").textContent=list.length+" plan";
    $("#resultTitle").textContent=activeCategory==="all" ? "Plan hợp với bạn" : D.categories[activeCategory].name;
    $("#discoverPlans").innerHTML=list.length ? list.map(planCard).join("") : '<div class="empty">Chưa có Plan khớp bộ lọc. Thử tăng ngân sách hoặc đổi khu vực.</div>';
  }

  function planCard(p){
    const c=D.categories[p.category];
    const names=p.stops.map(id=>byId(id)?.name).filter(Boolean);
    const fav=state.favoritePlanIds.includes(p.id);
    return `<article class="plan-card" data-open-plan="${p.id}">
      <div class="plan-top">
        <div class="plan-emoji">${c.emoji}</div>
        <div class="plan-main"><div class="plan-title">${esc(p.title)}</div><div class="plan-meta">${esc(p.area)} · ${esc(p.duration)} · ${p.rainy?"☔ đi mưa được":"☀️ ưu tiên trời khô"}</div></div>
        <div class="price">${money(p.budgetMin)}+</div>
      </div>
      <div class="route">${names.slice(0,3).map((n,i)=>`${i?'<i>→</i>':''}<span>${esc(n)}</span>`).join("")}</div>
      <div class="card-foot"><span class="vibe">${esc(p.vibe)}</span><button class="heart" data-fav="${p.id}">${fav?"♥":"♡"}</button></div>
    </article>`;
  }

  function renderCategoryGrid(){
    $("#categoryGrid").innerHTML=Object.entries(D.categories).map(([key,c])=>{
      const count=D.plans.filter(p=>p.category===key).length;
      return `<button class="category-card" data-library-category="${key}">
        <span class="big-emoji">${c.emoji}</span><b>${esc(c.name)}</b><small>${count} Plan có sẵn</small>
      </button>`;
    }).join("");
  }

  function renderLibrary(){
    const list=libraryCategory==="all" ? D.plans : D.plans.filter(p=>p.category===libraryCategory);
    $("#allPlans").innerHTML=list.map(planCard).join("");
  }

  function renderSaved(){
    const favs=state.favoritePlanIds.map(planById).filter(Boolean);
    $("#savedPlans").innerHTML=favs.length ? favs.map(planCard).join("") : '<div class="empty">Chưa lưu Plan nào. Bấm ♡ ở một Plan để giữ lại.</div>';
    $("#customPlaces").innerHTML=state.customPlaces.length ? state.customPlaces.map(customPlaceCard).join("") : '<div class="empty">Chưa có địa điểm riêng. Bấm “＋ Địa điểm” để thêm.</div>';
  }

  function customPlaceCard(v){
    const coord=v.lat!=null && v.lon!=null ? `📍 ${v.lat.toFixed(6)}, ${v.lon.toFixed(6)}` : "📍 Chưa lưu tọa độ";
    return `<article class="place-card" data-custom-place="${v.id}">
      <h4>${esc(v.name)}</h4><p>${esc(v.address)}<br>${coord}${v.note?'<br>'+esc(v.note):''}</p>
      <div class="place-actions">
        <button class="small-btn" data-map-custom="${v.id}">🧭 Chỉ đường</button>
        <button class="small-btn" data-share-custom="${v.id}">↗ Chia sẻ</button>
        <button class="small-btn" data-delete-custom="${v.id}">Xóa</button>
      </div>
    </article>`;
  }

  function renderAppointments(){
    const now=Date.now();
    const list=state.appointments.filter(a=>new Date(a.startAt).getTime()>now).sort((a,b)=>new Date(a.startAt)-new Date(b.startAt));
    $("#appointmentList").innerHTML=list.length ? list.map(a=>{
      const d=new Date(a.startAt);
      return `<article class="appointment-card" data-appointment="${a.id}">
        <h4>${esc(a.title)}</h4><p>${formatDate(d)} · ${a.reminderEnabled!==false?"🔔 Có nhắc":"Tắt nhắc"}</p>
        <div class="place-actions"><button class="small-btn" data-open-plan="${a.planId}">Mở Plan</button><button class="small-btn" data-delete-appointment="${a.id}">Hủy lịch</button></div>
      </article>`;
    }).join("") : '<div class="empty">Chưa có lịch hẹn sắp tới.</div>';
  }

  function renderNextDate(){
    const now=Date.now();
    const a=state.appointments.filter(x=>new Date(x.startAt).getTime()>now).sort((x,y)=>new Date(x.startAt)-new Date(y.startAt))[0];
    const card=$("#nextDateCard");
    if(!a){ card.classList.add("hidden"); return; }
    card.classList.remove("hidden");
    card.innerHTML=`<span class="eyebrow">LỊCH GẦN NHẤT</span><b>${esc(a.title)}</b><small>${formatDate(new Date(a.startAt))} · Bấm để mở Plan</small>`;
    card.dataset.openPlan=a.planId;
  }

  function openPlan(id){
    const p=planById(id); if(!p) return;
    currentPlan=p;
    const c=D.categories[p.category];
    $("#planCategory").textContent=c.emoji+" "+c.name;
    $("#planTitle").textContent=p.title;
    const fav=state.favoritePlanIds.includes(p.id);
    $("#favoritePlanBtn").textContent=fav?"♥ Đã lưu":"♡ Lưu Plan";
    const stopHtml=p.stops.map((id,i)=>{
      const v=byId(id); if(!v) return "";
      const rating=v.rating ? `<span>★ ${v.rating}${v.reviews?" · "+new Intl.NumberFormat("vi-VN").format(v.reviews)+" đánh giá":""}</span>` : "";
      return `<div class="stop">
        <div class="stop-index">${i+1}</div>
        <div class="stop-card">
          <h4>${esc(v.name)}</h4><p>${esc(v.address)}</p>
          <div class="stop-meta"><span>${esc(v.type)}</span><span>💰 ${spendText(v)}</span>${rating}</div>
          <div class="stop-actions"><button class="small-btn" data-map-venue="${v.id}">🧭 Chỉ đường</button><button class="small-btn" data-share-venue="${v.id}">↗ Chia sẻ</button></div>
        </div>
      </div>`;
    }).join("");
    $("#planBody").innerHTML=`
      <div class="plan-summary"><span>💰 ${budgetText(p)}</span><span>⏱ ${esc(p.duration)}</span><span>📍 ${esc(p.area)}</span></div>
      <div class="timeline">${stopHtml}</div>
      <div class="plan-note"><b>${esc(p.vibe)}</b><br>${esc(p.note)}
        ${p.rainy?"":"<br><br>☔ Plan này có điểm ngoài trời; nếu mưa có thể chuyển sang Plan indoor cùng nhóm."}
      </div>
      <div class="place-actions">
        <button class="small-btn" id="sharePlanBtn">↗ Chia sẻ Plan</button>
        <button class="small-btn" id="anotherPlanBtn">🔄 Plan khác</button>
        ${p.rainy?"":'<button class="small-btn" id="rainPlanBtn">☔ Plan mưa</button>'}
      </div>`;
    openDialog("planDialog");
  }

  function favorite(id){
    const i=state.favoritePlanIds.indexOf(id);
    if(i>=0) state.favoritePlanIds.splice(i,1); else state.favoritePlanIds.unshift(id);
    save(); renderDiscover(); renderLibrary(); renderSaved();
    if(currentPlan?.id===id) $("#favoritePlanBtn").textContent=state.favoritePlanIds.includes(id)?"♥ Đã lưu":"♡ Lưu Plan";
  }

  function shareVenue(v){
    const q=v.lat!=null&&v.lon!=null ? v.lat+","+v.lon : v.address;
    const url="https://www.google.com/maps/search/?api=1&query="+encodeURIComponent(q);
    Native.call("share",{text:`📍 ${v.name}\n${v.address}\n${url}`}).catch(e=>toast(e.message));
  }

  function shareCurrentPlan(){
    if(!currentPlan) return;
    const c=D.categories[currentPlan.category];
    const lines=currentPlan.stops.map((id,i)=>{const v=byId(id);return `${i+1}. ${v?.name||""} — ${v?.address||""}`;});
    Native.call("share",{text:`${c.emoji} ${currentPlan.title}\n💰 ${budgetText(currentPlan)} · ⏱ ${currentPlan.duration}\n\n${lines.join("\n")}`}).catch(e=>toast(e.message));
  }

  function openMap(v){ Native.call("openMap",{name:v.name,address:v.address,lat:v.lat,lon:v.lon}).catch(e=>toast(e.message)); }

  function anotherPlan(rainOnly=false){
    if(!currentPlan) return;
    const pool=D.plans.filter(p=>p.category===currentPlan.category && p.id!==currentPlan.id && (!rainOnly || p.rainy));
    if(!pool.length) return;
    openPlan(pool[Math.floor(Math.random()*pool.length)].id);
  }

  function roulette(){
    const pool=filteredPlans();
    if(!pool.length) return toast("Bộ lọc hiện tại chưa có Plan.");
    const p=pool[Math.floor(Math.random()*pool.length)];
    Native.call("haptic",{style:"soft"}).catch(()=>{});
    openPlan(p.id);
  }

  function openSchedule(){
    if(!currentPlan) return;
    $("#scheduleTitle").textContent=currentPlan.title;
    const d=new Date(); d.setDate(d.getDate()+1); d.setHours(19,0,0,0);
    $("#startAtInput").value=localInput(d);
    closeDialog("planDialog");
    openDialog("scheduleDialog");
  }

  async function scheduleSubmit(e){
    e.preventDefault(); if(!currentPlan) return;
    const raw=$("#startAtInput").value;
    if(!raw) return;
    const start=new Date(raw);
    if(start.getTime()<=Date.now()) return toast("Hãy chọn thời gian trong tương lai.");
    const mins=$("#reminderInput").value.split(",").map(Number).filter(Number.isFinite);
    state.appointments.push({
      id:uid("appt"),planId:currentPlan.id,title:currentPlan.title,startAt:start.toISOString(),
      reminderMinutes:mins,reminderEnabled:true
    });
    await save();
    try { await Native.call("enableNotifications"); await Native.call("syncNotifications"); } catch(_){}
    closeDialog("scheduleDialog"); renderAppointments(); renderNextDate(); toast("Đã lưu lịch hẹn và lịch nhắc.");
  }

  async function addPlaceSubmit(e){
    e.preventDefault();
    const fd=new FormData(e.currentTarget);
    const place={
      id:uid("place"),name:String(fd.get("name")||"").trim(),address:String(fd.get("address")||"").trim(),
      priceMin:Number(String(fd.get("priceMin")||"").replace(/\D/g,""))||0,
      priceMax:Number(String(fd.get("priceMax")||"").replace(/\D/g,""))||0,
      note:String(fd.get("note")||"").trim(),
      lat:pendingCoords?.lat??null,lon:pendingCoords?.lon??null,createdAt:new Date().toISOString()
    };
    if(!place.name||!place.address) return;
    state.customPlaces.unshift(place); await save(); e.currentTarget.reset(); pendingCoords=null;
    $("#coordsText").textContent="Chưa có tọa độ"; closeDialog("placeDialog"); renderSaved();
    setTimeout(()=>toast("✓ Đã lưu địa điểm thành công"),120);
  }

  async function captureLocation(){
    $("#locationBtn").disabled=true; $("#coordsText").textContent="Đang lấy vị trí...";
    try{
      const loc=await Native.call("getLocation");
      pendingCoords={lat:Number(loc.lat),lon:Number(loc.lon),accuracy:Number(loc.accuracy||0)};
      $("#coordsText").textContent=`${pendingCoords.lat.toFixed(6)}, ${pendingCoords.lon.toFixed(6)} · ±${Math.round(pendingCoords.accuracy)}m`;
    }catch(e){$("#coordsText").textContent="Không lấy được tọa độ";toast(e.message);}
    finally{$("#locationBtn").disabled=false;}
  }

  function deleteCustom(id){
    state.customPlaces=state.customPlaces.filter(x=>x.id!==id); save(); renderSaved(); toast("Đã xóa địa điểm.");
  }
  function deleteAppointment(id){
    state.appointments=state.appointments.filter(x=>x.id!==id); save(); renderAppointments(); renderNextDate(); toast("Đã hủy lịch.");
  }

  function syncNativeModalState(){
    const open = !!document.querySelector("dialog[open]");
    document.documentElement.classList.toggle("dialog-open",open);
    try{ window.webkit?.messageHandlers?.visuals?.postMessage({type:"modal",open}); }catch(_){}
  }
  function openDialog(id){
    const d=$("#"+id);
    if(d?.showModal){
      d.showModal();
      requestAnimationFrame(syncNativeModalState);
    }
  }
  function closeDialog(id){
    const d=$("#"+id);
    if(d?.open) d.close();
    requestAnimationFrame(syncNativeModalState);
  }
  $("dialog").forEach(d=>d.addEventListener("close",syncNativeModalState));

  function switchTab(tab){
    $$(".page").forEach(p=>p.classList.toggle("active",p.dataset.page===tab));
    $$(".nav-item").forEach(b=>b.classList.toggle("active",b.dataset.tab===tab));
    const names={discover:"Hôm nay đi đâu?",plans:"Thư viện Plan",saved:"Đã lưu",profile:"Cá nhân"};
    $("#pageTitle").textContent=names[tab]||"Hẹn Đi";
    window.scrollTo({top:0,behavior:"smooth"});
    if(tab==="saved") renderSaved();
    if(tab==="profile"){renderAppointments();renderNextDate();}
  }

  function formatDate(d){
    return new Intl.DateTimeFormat("vi-VN",{weekday:"short",day:"2-digit",month:"2-digit",year:"numeric",hour:"2-digit",minute:"2-digit"}).format(d);
  }
  function localInput(d){
    const z=n=>String(n).padStart(2,"0");
    return `${d.getFullYear()}-${z(d.getMonth()+1)}-${z(d.getDate())}T${z(d.getHours())}:${z(d.getMinutes())}`;
  }
  function esc(s){return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c]));}

  document.addEventListener("click",e=>{
    const t=e.target instanceof Element?e.target:null; if(!t) return;
    const nav=t.closest("[data-tab]"); if(nav) return switchTab(nav.dataset.tab);
    const cat=t.closest("[data-category]"); if(cat){activeCategory=cat.dataset.category;renderCategoryChips();renderDiscover();return;}
    const lib=t.closest("[data-library-category]"); if(lib){libraryCategory=lib.dataset.libraryCategory;renderLibrary();$("#allPlans").scrollIntoView({behavior:"smooth",block:"start"});return;}
    const fav=t.closest("[data-fav]"); if(fav){e.stopPropagation();favorite(fav.dataset.fav);return;}
    const op=t.closest("[data-open-plan]"); if(op){openPlan(op.dataset.openPlan);return;}
    const mv=t.closest("[data-map-venue]"); if(mv){const v=byId(mv.dataset.mapVenue);if(v)openMap(v);return;}
    const sv=t.closest("[data-share-venue]"); if(sv){const v=byId(sv.dataset.shareVenue);if(v)shareVenue(v);return;}
    const mc=t.closest("[data-map-custom]"); if(mc){const v=state.customPlaces.find(x=>x.id===mc.dataset.mapCustom);if(v)openMap(v);return;}
    const sc=t.closest("[data-share-custom]"); if(sc){const v=state.customPlaces.find(x=>x.id===sc.dataset.shareCustom);if(v)shareVenue(v);return;}
    const dc=t.closest("[data-delete-custom]"); if(dc){deleteCustom(dc.dataset.deleteCustom);return;}
    const da=t.closest("[data-delete-appointment]"); if(da){deleteAppointment(da.dataset.deleteAppointment);return;}
    const close=t.closest("[data-close]"); if(close){closeDialog(close.dataset.close);return;}
    if(t.closest("#sharePlanBtn")) return shareCurrentPlan();
    if(t.closest("#anotherPlanBtn")) return anotherPlan(false);
    if(t.closest("#rainPlanBtn")) return anotherPlan(true);
  });

  function formatMoneyInputValue(value){
    const digits=String(value||"").replace(/\D/g,"");
    if(!digits) return "";
    return new Intl.NumberFormat("en-US").format(Number(digits));
  }

  $("#placeForm").addEventListener("input",e=>{
    const input=e.target;
    if(!(input instanceof HTMLInputElement)) return;
    if(input.name!=="priceMin" && input.name!=="priceMax") return;
    const end=input.selectionStart===input.value.length;
    input.value=formatMoneyInputValue(input.value);
    if(end) input.setSelectionRange(input.value.length,input.value.length);
  });

  $("#budgetFilter").addEventListener("change",renderDiscover);
  $("#areaFilter").addEventListener("change",renderDiscover);
  $("#rouletteBtn").addEventListener("click",roulette);
  $("#quickAddBtn").addEventListener("click",()=>openDialog("placeDialog"));
  $("#addPlaceBtn").addEventListener("click",()=>openDialog("placeDialog"));
  $("#favoritePlanBtn").addEventListener("click",()=>currentPlan&&favorite(currentPlan.id));
  $("#schedulePlanBtn").addEventListener("click",openSchedule);
  $("#scheduleForm").addEventListener("submit",scheduleSubmit);
  $("#placeForm").addEventListener("submit",addPlaceSubmit);
  $("#locationBtn").addEventListener("click",captureLocation);
  $("#notificationBtn").addEventListener("click",async()=>{
    try{const r=await Native.call("enableNotifications");toast(r.granted?"Đã bật thông báo.":"Chưa cấp quyền thông báo.");}
    catch(e){toast(e.message);}
  });
  $("#testNotificationBtn").addEventListener("click",async()=>{
    try{await Native.call("enableNotifications");await Native.call("testNotification");toast("Thông báo thử sẽ tới sau khoảng 10 giây.");}
    catch(e){toast(e.message);}
  });
  $("#exportBtn").addEventListener("click",()=>Native.call("export",state).catch(e=>toast(e.message)));

  window.HenDiApp = { openPlanById(id){ setTimeout(()=>openPlan(id),120); } };
  load();
})();
