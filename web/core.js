(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.Cards = api;
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';
  const MAX = 1000000000000;
  const COLORS = ['navy', 'green', 'blue', 'plum', 'orange'];
  const money = new Intl.NumberFormat('vi-VN', {maximumFractionDigits: 0});
  function parseMoney(value, label = 'Số tiền', signed = true) {
    const raw = String(value).trim().replace(/\u00a0/g, ' ');
    if (!/^-?(?:\d+|\d{1,3}(?:\.\d{3})+|\d{1,3}(?:,\d{3})+|\d{1,3}(?: \d{3})+)$/.test(raw))
      throw new Error(label + ': nhập số tiền nguyên bằng đồng, ví dụ 50.000.000.');
    const n = Number(raw.replace(/[., ]/g, ''));
    if (!Number.isSafeInteger(n) || Math.abs(n) > MAX || (!signed && n < 0))
      throw new Error(label + ': số tiền không hợp lệ (tối đa 1.000 tỷ đồng).');
    return n;
  }
  function integer(n, label, signed = true) {
    if (typeof n !== 'number' || !Number.isSafeInteger(n) || Math.abs(n) > MAX || (!signed && n < 0))
      throw new Error(label + ' không hợp lệ.');
    return n;
  }
  function normalizePayment(p) {
    if (!p || typeof p !== 'object') throw new Error('Lịch sử thanh toán không hợp lệ.');
    const date = typeof p.date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(p.date) ? p.date : new Date().toISOString().slice(0,10);
    const paidAt = typeof p.paidAt === 'string' && Number.isFinite(Date.parse(p.paidAt)) ? p.paidAt : `${date}T00:00:00`;
    return {id: typeof p.id === 'string' ? p.id : uid(), amount: integer(p.amount, 'Số tiền đã thanh toán', false), date, paidAt, note: typeof p.note === 'string' ? p.note.slice(0,120) : ''};
  }
  function normalizeCard(c) {
    if (!c || typeof c !== 'object' || Array.isArray(c)) throw new Error('Dữ liệu thẻ không hợp lệ.');
    if (typeof c.id !== 'string' || !/^[a-zA-Z0-9_-]{1,80}$/.test(c.id)) throw new Error('Mã thẻ không hợp lệ.');
    if (typeof c.bank !== 'string' || !c.bank.trim() || c.bank.trim().length > 60) throw new Error('Tên thẻ cần từ 1 đến 60 ký tự.');
    if (typeof c.last4 !== 'string' || !/^\d{4}$/.test(c.last4)) throw new Error('Đuôi thẻ cần đúng 4 chữ số.');
    if (!Number.isInteger(c.statementDay) || c.statementDay < 1 || c.statementDay > 31) throw new Error('Ngày sao kê cần từ 1 đến 31.');
    if (typeof c.updatedAt !== 'string' || !Number.isFinite(Date.parse(c.updatedAt))) throw new Error('Ngày cập nhật không hợp lệ.');
    const debt = integer(c.debt, 'Dư nợ');
    const payments = Array.isArray(c.payments) ? c.payments.map(normalizePayment) : [];
    const cycleDebt = c.cycleDebt == null ? Math.max(0,debt) : integer(c.cycleDebt, 'Dư nợ cần thanh toán', false);
    const graceDays = c.graceDays == null ? null : integer(c.graceDays, 'Số ngày từ sao kê đến hạn', false);
    const cycleStatementDate = (typeof c.cycleStatementDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(c.cycleStatementDate)) ? c.cycleStatementDate : null;
    const lastCycleCompleted = c.lastCycleCompleted === true;
    const completedCycles = Array.isArray(c.completedCycles) ? c.completedCycles : [];
    if (graceDays != null && (graceDays < 1 || graceDays > 60)) throw new Error('Số ngày từ sao kê đến hạn cần từ 1 đến 60.');
    return {
      id: c.id, bank: c.bank.trim(), last4: c.last4,
      limit: integer(c.limit, 'Hạn mức cấp ban đầu', false),
      available: integer(c.available, 'Hạn mức còn lại'), debt, statementDay: c.statementDay,
      color: COLORS.includes(c.color) ? c.color : 'navy', updatedAt: c.updatedAt,
      cycleDebt, payments, graceDays, cycleStatementDate, lastCycleCompleted, completedCycles, remind: c.remind !== false
    };
  }
  function normalizeLoanEntry(entry) {
    if (!entry || typeof entry !== 'object') throw new Error('Lịch sử cho vay không hợp lệ.');
    const date = typeof entry.date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(entry.date) ? entry.date : new Date().toISOString().slice(0,10);
    const type = ['lend','repay','adjust'].includes(entry.type) ? entry.type : 'adjust';
    const amount = integer(entry.amount ?? 0, 'Số tiền giao dịch', false);
    const balanceAfter = integer(entry.balanceAfter ?? 0, 'Số dư khoản vay', false);
    return {id: typeof entry.id === 'string' ? entry.id : uid(), date, type, amount, balanceAfter, note: typeof entry.note === 'string' ? entry.note.slice(0,240) : ''};
  }
  function normalizeLoan(loan) {
    if (!loan || typeof loan !== 'object' || Array.isArray(loan)) throw new Error('Khoản vay không hợp lệ.');
    if (typeof loan.id !== 'string' || !/^[a-zA-Z0-9_-]{1,80}$/.test(loan.id)) throw new Error('Mã khoản vay không hợp lệ.');
    if (typeof loan.name !== 'string' || !loan.name.trim() || loan.name.trim().length > 80) throw new Error('Tên người vay cần từ 1 đến 80 ký tự.');
    const entries = Array.isArray(loan.entries) ? loan.entries.map(normalizeLoanEntry) : [];
    return {id: loan.id, name: loan.name.trim(), entries, createdAt: typeof loan.createdAt === 'string' ? loan.createdAt : new Date().toISOString()};
  }
  function empty() { return {version: 1, cards: [], loans: [], loanBookInitialized:false, settings: {hideAmounts: false, remindersEnabled:false, reminderHour:9, reminderMinute:0, reminderTimes:['09:00'], reminderStart:'09:00', reminderEnd:'21:00', reminderIntervalHours:2}}; }
  function validate(data) {
    if (!data || data.version !== 1 || !Array.isArray(data.cards) || data.cards.length > 500)
      throw new Error('File không đúng định dạng Ví thẻ v1 hoặc có quá 500 thẻ.');
    const cards = data.cards.map(normalizeCard);
    if (new Set(cards.map(c => c.id)).size !== cards.length) throw new Error('File có mã thẻ trùng nhau.');
    if (new Set(cards.map(c => c.bank.toLocaleLowerCase('vi-VN') + ':' + c.last4)).size !== cards.length)
      throw new Error('File có thẻ trùng tên và đuôi thẻ.');
    const hour=data.settings?.reminderHour??9, minute=data.settings?.reminderMinute??0;
    if(!Number.isInteger(hour)||hour<0||hour>23||!Number.isInteger(minute)||minute<0||minute>59) throw new Error('Giờ nhắc không hợp lệ.');
    let reminderTimes=Array.isArray(data.settings?.reminderTimes)?data.settings.reminderTimes.filter(v=>/^\d{2}:\d{2}$/.test(v)).slice(0,16):[];
    reminderTimes=[...new Set(reminderTimes.filter(v=>{const [h,m]=v.split(':').map(Number);return h>=0&&h<24&&m>=0&&m<60;}))].sort();
    if(!reminderTimes.length)reminderTimes=[`${String(hour).padStart(2,'0')}:${String(minute).padStart(2,'0')}`];
    const [firstHour,firstMinute]=reminderTimes[0].split(':').map(Number);
    const loans = Array.isArray(data.loans) ? data.loans.map(normalizeLoan) : [];
    return {version: 1, cards, loans, shoppingDrafts:normalizeShoppingDrafts(data.shoppingDrafts), loanBookInitialized:data.loanBookInitialized === true, settings: {hideAmounts: data.settings?.hideAmounts === true, remindersEnabled:data.settings?.remindersEnabled===true, reminderHour:firstHour, reminderMinute:firstMinute, reminderTimes, reminderStart:typeof data.settings?.reminderStart==='string'?data.settings.reminderStart:reminderTimes[0], reminderEnd:typeof data.settings?.reminderEnd==='string'?data.settings.reminderEnd:reminderTimes[reminderTimes.length-1], reminderIntervalHours:[1,2,3,4,6].includes(Number(data.settings?.reminderIntervalHours))?Number(data.settings.reminderIntervalHours):2}};
  }
  function nextStatement(day, now = new Date()) {
    if (!Number.isInteger(day) || day < 1 || day > 31) throw new Error('Ngày sao kê không hợp lệ.');
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    function inMonth(y, m) { return new Date(y, m, Math.min(day, new Date(y, m + 1, 0).getDate())); }
    const current = inMonth(today.getFullYear(), today.getMonth());
    return current >= today ? current : inMonth(today.getFullYear(), today.getMonth() + 1);
  }
  function daysUntil(date, now = new Date()) {
    return Math.round((Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000);
  }
  function paid(c) { return (c.payments || []).reduce((s,p)=>s+p.amount,0); }
  function remaining(c) { return Math.max(0,(c.cycleDebt || 0)-paid(c)); }
  function totals(cards) { return cards.reduce((t,c) => ({limit:t.limit+c.limit,available:t.available+c.available,debt:t.debt+c.debt}), {limit:0,available:0,debt:0}); }
  function uid() { return typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : 'c_' + Date.now().toString(36) + '_' + Math.random().toString(36).slice(2); }
  function fromForm(f, existing) {
    const debt = parseMoney(f.debt, 'Dư nợ');
    const oldDebt = existing?.debt;
    const hadPayments = (existing?.payments || []).length > 0;
    return normalizeCard({
      id: existing?.id || uid(), bank:f.bank, last4:f.last4,
      limit:parseMoney(f.limit,'Hạn mức cấp ban đầu',false), available:parseMoney(f.available,'Hạn mức còn lại'),
      debt, statementDay:Number(f.statementDay), graceDays: f.graceDays ? Number(f.graceDays) : (existing?.graceDays ?? null), color:f.color, updatedAt:new Date().toISOString(),
      cycleStatementDate: f.cycleMonth ? (()=>{const [y,m]=f.cycleMonth.split('-').map(Number); const day=Math.min(Number(f.statementDay),new Date(y,m,0).getDate()); return `${y}-${String(m).padStart(2,'0')}-${String(day).padStart(2,'0')}`;})() : (existing?.cycleStatementDate ?? null),
      cycleDebt: existing ? ((!hadPayments && existing.cycleDebt === Math.max(0,oldDebt)) ? Math.max(0,debt) : existing.cycleDebt) : Math.max(0,debt),
      payments: existing?.payments || [],
      lastCycleCompleted: existing?.lastCycleCompleted === true, completedCycles: existing?.completedCycles || [], remind: f.remind !== false
    });
  }
  function reminderPlan(data, now=new Date()) {
    if(!data.settings.remindersEnabled)return null;
    const today=new Date(now.getFullYear(),now.getMonth(),now.getDate());
    const eligible=data.cards.filter(c=>c.remind!==false && c.cycleDebt>0 && !c.lastCycleCompleted && remaining(c)>0).map(c=>{
      let d; if(c.cycleStatementDate&&/^\d{4}-\d{2}-\d{2}$/.test(c.cycleStatementDate)){const [y,m,day]=c.cycleStatementDate.split('-').map(Number);d=new Date(y,m-1,day);} else d=new Date(now.getFullYear(),now.getMonth(),Math.min(c.statementDay,new Date(now.getFullYear(),now.getMonth()+1,0).getDate()));
      return {c,d};
    }).sort((a,b)=>a.d-b.d);
    if(!eligible.length)return null;
    const times=data.settings.reminderTimes||[`${String(data.settings.reminderHour).padStart(2,'0')}:${String(data.settings.reminderMinute).padStart(2,'0')}`];
    let first=new Date(eligible[0].d); if(first<today)first=today;
    let next=null;for(let day=0;day<2&&!next;day++)for(const value of times){const [hh,mm]=value.split(':').map(Number),d=new Date(first);d.setDate(d.getDate()+day);d.setHours(hh,mm,0,0);if(d>now){next=d;break;}} if(!next){next=new Date(first);next.setDate(next.getDate()+1);const [hh,mm]=times[0].split(':').map(Number);next.setHours(hh,mm,0,0);}
    const iso=x=>`${x.getFullYear()}-${String(x.getMonth()+1).padStart(2,'0')}-${String(x.getDate()).padStart(2,'0')}`;
    return {firstDate:iso(next),hour:next.getHours(),minute:next.getMinutes(),times,cardIds:eligible.map(x=>x.c.id),dueCardIds:eligible.filter(x=>x.d<=today).map(x=>x.c.id)};
  }
  const SHOP_HOSTS={shopee:['shopee.vn','shope.ee','shp.ee'],lazada:['lazada.vn'],tiki:['tiki.vn','ti.ki']};
  function shoppingURL(value,service){
    if(!SHOP_HOSTS[service])throw new Error('Sàn không được hỗ trợ.');
    const found=String(value||'').trim().match(/https?:\/\/[^\s<>"']+/gi);
    if(!found||found.length!==1)throw new Error('Dán một link sản phẩm của '+service+'.');
    let u;try{u=new URL(found[0]);}catch{throw new Error('Link chưa hợp lệ.');}
    if(u.username||u.password||u.port||!SHOP_HOSTS[service].some(d=>u.hostname===d||u.hostname.endsWith('.'+d)))throw new Error('Link này không thuộc '+service+'.');
    u.protocol='https:';return u.href;
  }
  function normalizeShoppingDrafts(value){
    const result={};for(const service of Object.keys(SHOP_HOSTS)){
      const rows=Array.isArray(value?.[service])?value[service].slice(0,30):[];
      result[service]=rows.map(row=>({url:String(row?.url||'').slice(0,4096),price:String(row?.price??'').slice(0,24),quantity:String(row?.quantity??'1').slice(0,4)}));
    }return result;
  }
  function shoppingTotals(rows){
    let total=0,incomplete=0;const lines=rows.map(row=>{
      if(!row.url.trim()&&!row.price.trim())return null;
      try{if(!row.price.trim())throw new Error();const price=parseMoney(row.price,'Giá sản phẩm',false),quantity=Number(row.quantity);
        if(!price||!/^\d+$/.test(row.quantity)||!Number.isInteger(quantity)||quantity<1||quantity>999)throw new Error();
        const sum=price*quantity;if(sum>MAX||total+sum>MAX)throw new Error();total+=sum;return sum;
      }catch{incomplete++;return null;}
    });return {total,incomplete,lines};
  }
  return {MAX,COLORS,parseMoney,normalizeCard,validate,empty,nextStatement,daysUntil,totals,uid,fromForm,paid,remaining,reminderPlan,shoppingURL,normalizeShoppingDrafts,shoppingTotals,
    format:n=>money.format(n),currency:n=>money.format(n)+' ₫'};
});