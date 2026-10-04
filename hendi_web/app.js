(() => {
  let D = window.HENDI_LOCAL_DATA || {provinces:[],meals:{},tags:{},sourcePolicy:[],venues:[]};
  const $ = s => document.querySelector(s);
  const $$ = s => [...document.querySelectorAll(s)];
  const uid = p => p + "-" + Date.now().toString(36) + Math.random().toString(36).slice(2,7);
  const money = n => new Intl.NumberFormat("vi-VN").format(Math.round(Number(n)||0)) + "đ";
  const norm = s => String(s||"").normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/đ/g,"d");
  const DEFAULT_STATE = {version:2,savedVenueIds:[],visitedVenueIds:[],customPlaces:[],settings:{}};

  let state = JSON.parse(JSON.stringify(DEFAULT_STATE));
  let activeMeal = "all";
  let activeQuick = "all";
  let savedTab = "want";
  let radiusKm = 3;
  let currentLocation = null;
  let currentVenue = null;
  let pendingCoords = null;
  let toastTimer = null;
  let remoteFeed = false;

  const Native = window.Native = {
    pending:new Map(),
    call(action,data=null){
      if (window.webkit?.messageHandlers?.hendi) {
        return new Promise((resolve,reject) => {
          const id=uid("n");
          this.pending.set(id,{resolve,reject});
          window.webkit.messageHandlers.hendi.postMessage({id,action,data});
          setTimeout(()=>{
            if(!this.pending.has(id)) return;
            this.pending.delete(id);
            reject(new Error("Native timeout"));
          },12000);
        });
      }
      return fallback(action,data);
    },
    receive(payload){
      const p=this.pending.get(payload.id);
      if(!p) return;
      this.pending.delete(payload.id);
      payload.ok ? p.resolve(payload.data) : p.reject(new Error(payload.error||"Native error"));
    }
  };

  function fallback(action,data){
    if(action==="load"){
      try{return Promise.resolve(JSON.parse(localStorage.getItem("hendi.state"))||DEFAULT_STATE);}
      catch(_){return Promise.resolve(DEFAULT_STATE);}
    }
    if(action==="save"){
      localStorage.setItem("hendi.state",JSON.stringify(data));
      return Promise.resolve({saved:true});
    }
    if(action==="haptic") return Promise.resolve({fired:true});
    if(action==="getLocation"){
      return new Promise((resolve,reject)=>{
        if(!navigator.geolocation) return reject(new Error("Thiết bị không hỗ trợ vị trí."));
        navigator.geolocation.getCurrentPosition(
          p=>resolve({lat:p.coords.latitude,lon:p.coords.longitude,accuracy:p.coords.accuracy}),
          e=>reject(new Error(e.message)),
          {enableHighAccuracy:true,timeout:5000,maximumAge:15000}
        );
      });
    }
    if(action==="openMap"){
      const q=data?.lat!=null&&data?.lon!=null ? `${data.lat},${data.lon}` : [data?.name,data?.address].filter(Boolean).join(", ");
      window.open("https://www.google.com/maps/search/?api=1&query="+encodeURIComponent(q),"_blank");
      return Promise.resolve({opened:true});
    }
    if(action==="share"){
      if(navigator.share) return navigator.share({text:data?.text||""}).then(()=>({opened:true}));
      navigator.clipboard?.writeText(data?.text||"");
      return Promise.resolve({opened:true});
    }
    if(action==="export"){
      const blob=new Blob([JSON.stringify(data,null,2)],{type:"application/json"});
      const a=document.createElement("a");a.href=URL.createObjectURL(blob);a.download="HenDi_LocalFood_Backup.json";a.click();
      return Promise.resolve({opened:true});
    }
    return Promise.reject(new Error("Không hỗ trợ "+action));
  }

  async function boot(){
    try{
      const loaded=await Native.call("load");
      state={
        version:2,
        savedVenueIds:Array.isArray(loaded?.savedVenueIds)?loaded.savedVenueIds:[],
        visitedVenueIds:Array.isArray(loaded?.visitedVenueIds)?loaded.visitedVenueIds:[],
        customPlaces:Array.isArray(loaded?.customPlaces)?loaded.customPlaces:[],
        settings:loaded?.settings||{},
        appointments:[]
      };
      await Native.call("save",state).catch(()=>{});
    }catch(e){console.warn(e);}
    renderAll();
    loadRemoteFeed();
  }

  async function loadRemoteFeed(){
    const controller=new AbortController();
    const t=setTimeout(()=>controller.abort(),2800);
    try{
      const url="https://raw.githubusercontent.com/mrbach222-droid/ViThe/hen-di-local-v2/trend-feed/local-food.json?ts="+Date.now();
      let next;
      try{
        const r=await fetch(url,{cache:"no-store",signal:controller.signal});
        if(!r.ok) throw new Error("feed "+r.status);
        next=await r.json();
      }catch(webError){
        const native=await Native.call("fetchText",{url});
        next=JSON.parse(native.text);
      }
      if(!next||!Array.isArray(next.venues)||!next.venues.length) throw new Error("feed invalid");
      D=next;remoteFeed=true;renderAll();
    }catch(e){
      console.warn("Local food feed fallback:",e);
      remoteFeed=false;renderFeedStatus();
    }finally{clearTimeout(t);}
  }

  function save(){
    return Native.call("save",state).catch(e=>{console.warn(e);toast("Chưa lưu được dữ liệu.");});
  }
  function toast(text){
    const el=$("#toast");if(!el)return;
    el.textContent=text;el.classList.add("show");
    clearTimeout(toastTimer);toastTimer=setTimeout(()=>el.classList.remove("show"),2100);
  }
  function esc(s){return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c]));}
  function spendText(v){
    const a=v.spend||[0,0];
    if(!a[0]&&!a[1]) return "Chưa rõ giá";
    if(a[0]===a[1]) return money(a[0]);
    return money(a[0])+" – "+money(a[1]);
  }
  function haversine(a,b){
    if(!a||!b||!Number.isFinite(Number(a.lat))||!Number.isFinite(Number(a.lon))||!Number.isFinite(Number(b.lat))||!Number.isFinite(Number(b.lon))) return Infinity;
    const R=6371,toRad=x=>x*Math.PI/180;
    const dLat=toRad(Number(b.lat)-Number(a.lat)),dLon=toRad(Number(b.lon)-Number(a.lon));
    const s=Math.sin(dLat/2)**2+Math.cos(toRad(Number(a.lat)))*Math.cos(toRad(Number(b.lat)))*Math.sin(dLon/2)**2;
    return R*2*Math.atan2(Math.sqrt(s),Math.sqrt(1-s));
  }

  function customAsVenue(x){
    const min=Number(x.price??x.priceMin??x.spend?.[0]??0);
    const max=Number(x.price??x.priceMax??x.spend?.[1]??min);
    return {
      ...x,
      id:x.id,
      name:x.name,
      province:x.province||"Quán của tôi",
      locality:x.locality||"Tự lưu",
      area:x.area||"",
      dish:x.dish||"Món local",
      spend:x.spend||[min,max],
      tags:["local"],
      meals:["all"],
      localScore:100,
      years:"Bạn tự lưu",
      verification:"personal",
      sources:[{platform:"Của tôi"}],
      isCustom:true
    };
  }
  function allVenues(){
    return [...(D.venues||[]),...state.customPlaces.map(customAsVenue)];
  }
  function venueById(id){return allVenues().find(v=>v.id===id);}
  function isSaved(id){return state.savedVenueIds.includes(id);}
  function isVisited(id){return state.visitedVenueIds.includes(id);}

  function renderAll(){
    renderProvinceOptions();
    renderMeals();
    renderDiscover();
    renderNear();
    renderSaved();
    renderProfile();
    renderFeedStatus();
  }

  function renderProvinceOptions(){
    const sel=$("#provinceFilter");if(!sel)return;
    const keep=sel.value||"all";
    sel.innerHTML='<option value="all">Toàn Việt Nam</option>'+(D.provinces||[]).map(x=>`<option value="${esc(x)}">${esc(x)}</option>`).join("");
    sel.value=[...sel.options].some(o=>o.value===keep)?keep:"all";
  }
  function renderMeals(){
    const box=$("#mealChips");if(!box)return;
    box.innerHTML=Object.entries(D.meals||{}).map(([k,v])=>`<button class="meal-chip ${activeMeal===k?"active":""}" data-meal="${k}">${v.emoji} ${esc(v.name)}</button>`).join("");
  }

  function filteredVenues(){
    const q=norm($("#searchInput")?.value||"");
    const province=$("#provinceFilter")?.value||"all";
    const cap=$("#priceFilter")?.value||"all";
    return allVenues().filter(v=>{
      if(province!=="all"&&v.province!==province) return false;
      if(activeMeal!=="all"&&!(v.meals||[]).includes(activeMeal)) return false;
      if(cap!=="all"&&Number(v.spend?.[0]||0)>Number(cap)) return false;
      if(activeQuick!=="all"){
        if(activeQuick==="cheap"&&Number(v.spend?.[0]||Infinity)>50000) return false;
        else if(activeQuick!=="cheap"&&!(v.tags||[]).includes(activeQuick)) return false;
      }
      if(q){
        const hay=norm([v.name,v.dish,v.province,v.locality,v.area,v.address,v.note,(v.tags||[]).join(" ")].join(" "));
        if(!hay.includes(q)) return false;
      }
      return true;
    }).sort((a,b)=>(b.localScore||0)-(a.localScore||0));
  }

  function renderDiscover(){
    const list=filteredVenues();
    $("#discoverCount").textContent=list.length+" điểm";
    const province=$("#provinceFilter")?.value||"all";
    $("#discoverTitle").textContent=province==="all"?"Dân địa phương mách":province+" ăn gì?";
    $("#discoverList").innerHTML=list.length?list.map(venueCard).join(""):'<div class="empty">Chưa có quán khớp bộ lọc. Hãy thử bỏ bớt điều kiện hoặc thêm một quán local bạn biết.</div>';
    $("#clearSearchBtn").classList.toggle("hidden",!($("#searchInput")?.value||""));
  }

  function venueCard(v,opts={}){
    const tags=(v.tags||[]).slice(0,3).map(k=>{
      const t=D.tags?.[k];return t?`<span>${t.emoji} ${esc(t.name)}</span>`:"";
    }).join("");
    const distance=Number.isFinite(opts.distance)?`<b class="distance">${opts.distance<1?Math.round(opts.distance*1000)+" m":opts.distance.toFixed(1)+" km"}</b>`:"";
    const status=v.verification==="personal"?"Của tôi":v.verification==="cross"?"Đã đối chiếu":"Lead local";
    return `<article class="venue-card" data-open-venue="${esc(v.id)}">
      <div class="venue-top">
        <div class="score-ring"><b>${Math.round(v.localScore||0)}</b><small>LOCAL</small></div>
        <div class="venue-main">
          <div class="venue-name">${esc(v.name)}</div>
          <div class="venue-loc">📍 ${esc([v.locality,v.area].filter(Boolean).join(" · ")||v.province)}</div>
        </div>
        ${distance||`<b class="price-mini">${v.spend?.[0]?money(v.spend[0]).replace("đ","")+"+":""}</b>`}
      </div>
      <div class="dish-line"><b>${esc(v.dish||"Món local")}</b><span>${esc(v.years||"")}</span></div>
      <div class="tag-row">${tags}</div>
      <div class="venue-foot">
        <span class="verify ${v.verification||"community"}">● ${status}</span>
        <div>
          <button class="heart-mini" data-save-venue="${esc(v.id)}">${isSaved(v.id)?"♥":"♡"}</button>
          <button class="check-mini ${isVisited(v.id)?"done":""}" data-visited-venue="${esc(v.id)}">✓</button>
        </div>
      </div>
    </article>`;
  }

  function renderNear(){
    const listEl=$("#nearList"),status=$("#nearStatus");
    if(!currentLocation){
      status.textContent="Cho phép vị trí để xếp quán theo khoảng cách.";
      $("#nearCount").textContent="";
      listEl.innerHTML='<div class="empty">Bấm “Lấy vị trí hiện tại” để tìm quán local gần bạn.</div>';
      return;
    }
    const list=allVenues().map(v=>({v,d:haversine(currentLocation,v)}))
      .filter(x=>Number.isFinite(x.d)&&x.d<=radiusKm)
      .sort((a,b)=>a.d-b.d);
    status.textContent=`Đã lấy vị trí • độ chính xác ±${Math.round(currentLocation.accuracy||0)}m`;
    $("#nearCount").textContent=list.length+" điểm";
    listEl.innerHTML=list.length?list.map(x=>venueCard(x.v,{distance:x.d})).join(""):`<div class="empty">Chưa có điểm đã gắn tọa độ trong ${radiusKm} km. Thử tăng bán kính hoặc thêm quán local bạn biết.</div>`;
  }

  function renderSaved(){
    let list=[],title="";
    if(savedTab==="want"){list=state.savedVenueIds.map(venueById).filter(Boolean);title="Quán muốn thử";}
    else if(savedTab==="visited"){list=state.visitedVenueIds.map(venueById).filter(Boolean);title="Quán đã ăn";}
    else {list=state.customPlaces.map(customAsVenue);title="Quán của tôi";}
    $("#savedTitle").textContent=title;
    $("#savedCount").textContent=list.length+" quán";
    $("#savedList").innerHTML=list.length?list.map(venueCard).join(""):'<div class="empty">Chưa có gì ở đây.</div>';
    $$(".saved-tab").forEach(b=>b.classList.toggle("active",b.dataset.savedTab===savedTab));
  }

  function renderProfile(){
    $("#statSaved").textContent=state.savedVenueIds.length;
    $("#statVisited").textContent=state.visitedVenueIds.length;
    const provinces=new Set(state.visitedVenueIds.map(venueById).filter(Boolean).map(v=>v.province));
    $("#statProvinces").textContent=provinces.size;
    $("#sourceCloud").innerHTML=(D.sourcePolicy||[]).map(x=>`<span>${esc(x)}</span>`).join("");
    $("#dataVersion").textContent=D.version||"local";
    $("#checkedDate").textContent=D.checked||"—";
  }
  function renderFeedStatus(){
    const el=$("#feedStatus");if(!el)return;
    el.textContent=remoteFeed?"● Feed online":"● Dữ liệu trong máy";
    el.classList.toggle("online",remoteFeed);
  }

  function openVenue(id){
    const v=venueById(id);if(!v)return;
    currentVenue=v;
    $("#venueArea").textContent=[v.province,v.locality,v.area].filter(Boolean).join(" • ");
    $("#venueName").textContent=v.name;
    const tagHtml=(v.tags||[]).map(k=>{const t=D.tags?.[k];return t?`<span>${t.emoji} ${esc(t.name)}</span>`:"";}).join("");
    const sourceHtml=(v.sources||[]).map(s=>`<li><b>${esc(s.platform)}</b>${s.note?" — "+esc(s.note):""}</li>`).join("");
    $("#venueBody").innerHTML=`
      <div class="detail-score">
        <div><b>${Math.round(v.localScore||0)}/100</b><span>Điểm Local</span></div>
        <div><b>${esc(v.years||"—")}</b><span>Độ lâu năm</span></div>
        <div><b>${spendText(v)}</b><span>Giá tham khảo</span></div>
      </div>
      <div class="detail-block"><span class="eyebrow">MÓN NÊN GỌI</span><h3>${esc(v.dish||"Món local")}</h3></div>
      <div class="detail-block"><span class="eyebrow">ĐỊA CHỈ</span><p>${esc(v.address||[v.area,v.locality,v.province].filter(Boolean).join(", "))}</p></div>
      <div class="tag-row big">${tagHtml}</div>
      <div class="local-note"><b>Vì sao được gợi ý?</b><p>${esc(v.note||"Được lưu vì có tín hiệu local.")}</p></div>
      <div class="sources"><b>Nguồn tín hiệu</b><ul>${sourceHtml||"<li>Chưa gắn nguồn công khai.</li>"}</ul></div>
      <div class="inline-actions">
        <button class="small-btn" data-share-current>↗ Chia sẻ</button>
        ${v.isCustom?'<button class="small-btn danger" data-delete-current>Xóa quán</button>':""}
      </div>`;
    updateVenueButtons();
    openDialog("venueDialog");
  }
  function updateVenueButtons(){
    if(!currentVenue)return;
    $("#venueSaveBtn").textContent=isSaved(currentVenue.id)?"♥ Đã lưu":"♡ Muốn thử";
    $("#venueVisitedBtn").textContent=isVisited(currentVenue.id)?"✓ Đã ăn":"✓ Đã ăn";
    $("#venueVisitedBtn").classList.toggle("done",isVisited(currentVenue.id));
  }

  async function toggleSaved(id){
    const i=state.savedVenueIds.indexOf(id);
    if(i>=0) state.savedVenueIds.splice(i,1); else state.savedVenueIds.unshift(id);
    await save();renderDiscover();renderNear();renderSaved();renderProfile();updateVenueButtons();
    Native.call("haptic",{style:"soft"}).catch(()=>{});
  }
  async function toggleVisited(id){
    const i=state.visitedVenueIds.indexOf(id);
    if(i>=0) state.visitedVenueIds.splice(i,1);
    else{
      state.visitedVenueIds.unshift(id);
      state.savedVenueIds=state.savedVenueIds.filter(x=>x!==id);
    }
    await save();renderDiscover();renderNear();renderSaved();renderProfile();updateVenueButtons();
    Native.call("haptic",{style:"medium"}).catch(()=>{});
  }

  function openMap(v){
    Native.call("openMap",{name:v.name,address:v.address,lat:v.lat,lon:v.lon}).catch(e=>toast(e.message));
  }
  function shareVenue(v){
    const text=`🍜 ${v.name}\n⭐ Local ${Math.round(v.localScore||0)}/100 · 💰 ${spendText(v)}\n🍽 ${v.dish||""}\n📍 ${v.address||[v.area,v.locality,v.province].filter(Boolean).join(", ")}\n\nGợi ý từ Hẹn Đi • Local Food`;
    Native.call("share",{text}).catch(e=>toast(e.message));
  }

  async function captureLocation(goNear=false){
    const buttons=[$("#nearLocationBtn"),$("#topLocationBtn"),$("#heroNearBtn"),$("#locationBtn")].filter(Boolean);
    buttons.forEach(b=>b.disabled=true);
    if($("#coordsText")&&$("#placeDialog")?.open) $("#coordsText").textContent="Đang lấy vị trí...";
    try{
      const loc=await Native.call("getLocation");
      currentLocation={lat:Number(loc.lat),lon:Number(loc.lon),accuracy:Number(loc.accuracy||0)};
      if($("#placeDialog")?.open){
        pendingCoords={...currentLocation};
        $("#coordsText").textContent=`${pendingCoords.lat.toFixed(6)}, ${pendingCoords.lon.toFixed(6)} · ±${Math.round(pendingCoords.accuracy)}m`;
      }
      renderNear();
      if(goNear) switchTab("near");
      toast("Đã lấy vị trí hiện tại.");
    }catch(e){toast("Không lấy được vị trí: "+e.message);}
    finally{buttons.forEach(b=>b.disabled=false);}
  }

  function spinRandom(){
    const cap=$("#randomPrice").value;
    const type=$("#randomType").value;
    let pool=allVenues().filter(v=>{
      if(cap!=="all"&&Number(v.spend?.[0]||0)>Number(cap)) return false;
      if(type!=="all"&&!(v.tags||[]).includes(type)) return false;
      return true;
    });
    if(currentLocation){
      const withD=pool.map(v=>({v,d:haversine(currentLocation,v)})).filter(x=>Number.isFinite(x.d)).sort((a,b)=>a.d-b.d);
      const nearby=withD.filter(x=>x.d<=20).map(x=>x.v);
      if(nearby.length) pool=nearby;
    }
    if(!pool.length)return toast("Chưa có quán phù hợp điều kiện này.");
    const v=pool[Math.floor(Math.random()*pool.length)];
    Native.call("haptic",{style:"medium"}).catch(()=>{});
    $("#randomResult").innerHTML='<div class="section-heading"><div><span class="eyebrow">HÔM NAY ĂN ĐÂY</span><h3>Chốt một quán thôi</h3></div></div>'+venueCard(v);
    setTimeout(()=>$("#randomResult").scrollIntoView({behavior:"smooth",block:"nearest"}),50);
  }

  async function addPlaceSubmit(e){
    e.preventDefault();
    const fd=new FormData(e.currentTarget);
    const price=Number(String(fd.get("price")||"").replace(/\D/g,""))||0;
    const place={
      id:uid("local"),name:String(fd.get("name")||"").trim(),
      dish:String(fd.get("dish")||"").trim(),
      address:String(fd.get("address")||"").trim(),
      province:String(fd.get("province")||"").trim()||"Quán của tôi",
      locality:"Tự lưu",area:"",
      price,spend:[price,price],
      note:String(fd.get("note")||"").trim(),
      lat:pendingCoords?.lat??null,lon:pendingCoords?.lon??null,
      createdAt:new Date().toISOString()
    };
    if(!place.name||!place.address)return;
    state.customPlaces.unshift(place);
    await save();e.currentTarget.reset();pendingCoords=null;
    $("#coordsText").textContent="Chưa có tọa độ";
    closeDialog("placeDialog");savedTab="mine";renderAll();switchTab("saved");
    toast("✓ Đã lưu quán local của bạn.");
  }
  async function deleteCurrent(){
    if(!currentVenue?.isCustom)return;
    const id=currentVenue.id;
    state.customPlaces=state.customPlaces.filter(x=>x.id!==id);
    state.savedVenueIds=state.savedVenueIds.filter(x=>x!==id);
    state.visitedVenueIds=state.visitedVenueIds.filter(x=>x!==id);
    await save();closeDialog("venueDialog");renderAll();toast("Đã xóa quán.");
  }

  function switchTab(tab){
    $$(".page").forEach(p=>p.classList.toggle("active",p.dataset.page===tab));
    $$(".nav-item").forEach(b=>b.classList.toggle("active",b.dataset.tab===tab));
    const names={discover:"Ăn như người địa phương",near:"Quanh đây ăn gì?",random:"Ăn gì bây giờ?",saved:"Bộ sưu tập",profile:"Cá nhân"};
    $("#pageTitle").textContent=names[tab]||"Hẹn Đi";
    window.scrollTo({top:0,behavior:"smooth"});
    if(tab==="near")renderNear();
    if(tab==="saved")renderSaved();
    if(tab==="profile")renderProfile();
  }
  function openDialog(id){
    const d=$("#"+id);if(d?.showModal){d.showModal();requestAnimationFrame(syncModal);}
  }
  function closeDialog(id){
    const d=$("#"+id);if(d?.open)d.close();requestAnimationFrame(syncModal);
  }
  function syncModal(){
    const open=!!document.querySelector("dialog[open]");
    document.documentElement.classList.toggle("dialog-open",open);
    try{window.webkit?.messageHandlers?.visuals?.postMessage({type:"modal",open});}catch(_){}
  }

  document.addEventListener("click",e=>{
    const t=e.target instanceof Element?e.target:null;if(!t)return;
    const nav=t.closest("[data-tab]");if(nav)return switchTab(nav.dataset.tab);
    const meal=t.closest("[data-meal]");if(meal){activeMeal=meal.dataset.meal;renderMeals();renderDiscover();return;}
    const quick=t.closest("[data-quick]");if(quick){
      activeQuick=quick.dataset.quick;
      $$(".quick-chip").forEach(b=>b.classList.toggle("active",b.dataset.quick===activeQuick));
      renderDiscover();return;
    }
    const radius=t.closest("[data-radius]");if(radius){
      radiusKm=Number(radius.dataset.radius)||3;
      $$(".radius").forEach(b=>b.classList.toggle("active",Number(b.dataset.radius)===radiusKm));
      renderNear();return;
    }
    const st=t.closest("[data-saved-tab]");if(st){savedTab=st.dataset.savedTab;renderSaved();return;}
    const saveBtn=t.closest("[data-save-venue]");if(saveBtn){e.stopPropagation();toggleSaved(saveBtn.dataset.saveVenue);return;}
    const visitBtn=t.closest("[data-visited-venue]");if(visitBtn){e.stopPropagation();toggleVisited(visitBtn.dataset.visitedVenue);return;}
    const open=t.closest("[data-open-venue]");if(open){openVenue(open.dataset.openVenue);return;}
    const close=t.closest("[data-close]");if(close){closeDialog(close.dataset.close);return;}
    if(t.closest("[data-share-current]")&&currentVenue)return shareVenue(currentVenue);
    if(t.closest("[data-delete-current]"))return deleteCurrent();
  });

  $("#searchInput").addEventListener("input",renderDiscover);
  $("#clearSearchBtn").addEventListener("click",()=>{$("#searchInput").value="";renderDiscover();$("#searchInput").focus();});
  $("#provinceFilter").addEventListener("change",renderDiscover);
  $("#priceFilter").addEventListener("change",renderDiscover);
  $("#resetFiltersBtn").addEventListener("click",()=>{
    activeMeal="all";activeQuick="all";$("#provinceFilter").value="all";$("#priceFilter").value="all";$("#searchInput").value="";
    $$(".quick-chip").forEach(b=>b.classList.toggle("active",b.dataset.quick==="all"));renderMeals();renderDiscover();
  });
  $("#nearLocationBtn").addEventListener("click",()=>captureLocation(false));
  $("#topLocationBtn").addEventListener("click",()=>captureLocation(true));
  $("#heroNearBtn").addEventListener("click",()=>captureLocation(true));
  $("#randomBtn").addEventListener("click",spinRandom);
  $("#addLocalBtn").addEventListener("click",()=>openDialog("placeDialog"));
  $("#locationBtn").addEventListener("click",()=>captureLocation(false));
  $("#placeForm").addEventListener("submit",addPlaceSubmit);
  $("#placeForm").addEventListener("input",e=>{
    const input=e.target;if(!(input instanceof HTMLInputElement)||input.name!=="price")return;
    const digits=input.value.replace(/\D/g,"");input.value=digits?new Intl.NumberFormat("en-US").format(Number(digits)):"";
  });
  $("#venueSaveBtn").addEventListener("click",()=>currentVenue&&toggleSaved(currentVenue.id));
  $("#venueVisitedBtn").addEventListener("click",()=>currentVenue&&toggleVisited(currentVenue.id));
  $("#venueMapBtn").addEventListener("click",()=>currentVenue&&openMap(currentVenue));
  $("#exportBtn").addEventListener("click",()=>Native.call("export",{state,exportedAt:new Date().toISOString(),app:"Hẹn Đi Local Food"}).catch(e=>toast(e.message)));
  $$("dialog").forEach(d=>d.addEventListener("close",syncModal));

  window.HenDiApp={
    openVenueById(id){setTimeout(()=>openVenue(id),120);},
    refreshLocalFood(){loadRemoteFeed();},
    openPlanById(){switchTab("discover");}
  };
  boot();
})();
