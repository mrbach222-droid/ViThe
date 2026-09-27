/* Runs only in the separate ZaloPay WebView; never submits a top-up. */
(() => {
  'use strict';
  if (window !== window.top || location.protocol !== 'https:' || location.hostname !== 'zalopay.vn' || !/^\/nap-dien-thoai\/?$/.test(location.pathname)) return;
  if (window.__viTheZaloFill) window.__viTheZaloFill.stop();
  const wanted = {phone: '0369007792', email: 'Mrbach2296@gmail.com'};
  let timer, stopped = false, attempts = 0, openedMenu = false, stable = 0, settleUntil = 0, submitted = false, confirmed = false;
  const started = Date.now();
  const report = code => { try { window.webkit.messageHandlers.vitheZaloStatus.postMessage(code); } catch (_) {} };
  const safePage = () => location.protocol === 'https:' && location.hostname === 'zalopay.vn' && /^\/nap-dien-thoai\/?$/.test(location.pathname);
  function stop(code) {
    if (stopped) return;
    stopped = true; clearTimeout(timer);
    ['pointerdown','keydown','input','submit'].forEach(type => document.removeEventListener(type, takeOver, true));
    if (code) report(code);
  }
  function takeOver(event) { if (event.isTrusted) stop('manual'); }
  window.__viTheZaloFill = {stop: () => stop()};
  ['pointerdown','keydown','input','submit'].forEach(type => document.addEventListener(type, takeOver, true));
  function setValue(input, value) {
    const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
    setter.call(input, value);
    input.dispatchEvent(new Event('input', {bubbles: true}));
    input.dispatchEvent(new Event('change', {bubbles: true}));
  }
  const visible = el => !!(el && el.getClientRects().length && !el.disabled);
  const isSaymee = img => /\/saymee\.(?:svg|png)(?:\?|$)/i.test(img?.getAttribute('src') || '');
  function next() { if (!stopped) timer = setTimeout(tick, 300); }
  function tick() {
    if (stopped) return;
    if (!safePage()) { stop(); return; }
    if (Date.now() - started > 30000) { stop('incomplete'); return; }
    try {
      const phone = document.querySelector('input[type="tel"][placeholder="Nhập số điện thoại"]');
      const email = document.querySelector('input[type="email"][placeholder="Vui lòng nhập email"]');
      if (!visible(phone) || !visible(email)) { next(); return; }
      if (phone.value !== wanted.phone || email.value !== wanted.email) {
        if (++attempts > 4) { stop('incomplete'); return; }
        if (phone.value !== wanted.phone) setValue(phone, wanted.phone);
        if (email.value !== wanted.email) setValue(email, wanted.email);
        settleUntil = Date.now() + 900; stable = 0;
        next(); return;
      }
      if (Date.now() < settleUntil) { next(); return; }
      // The carrier picker is the button next to this phone input, not partner logos below.
      let group = phone.parentElement, picker;
      for (let i = 0; group && i < 3; i++, group = group.parentElement) {
        picker = [...group.querySelectorAll('button')].find(b => b.querySelector('img[alt="supplier-logo"]'));
        if (picker) break;
      }
      if (!visible(picker)) { next(); return; }
      if (!isSaymee(picker.querySelector('img'))) {
        stable = 0;
        const option = [...document.querySelectorAll('img[alt="supplier-logo"]')].find(img => isSaymee(img) && !img.closest('button') && visible(img));
        if (option) { option.click(); openedMenu = false; settleUntil = Date.now() + 600; }
        else if (!openedMenu) { openedMenu = true; picker.click(); }
        next(); return;
      }
      const denomination = [...document.querySelectorAll('label')].find(label => label.textContent.replace(/\s/g, '') === '1.000.000đ' && visible(label));
      if (!denomination) { next(); return; }
      const selected = denomination.classList.contains('text-blue-500') && denomination.parentElement.classList.contains('border-blue-500');
      if (!selected) { denomination.click(); stable = 0; next(); return; }
      // Recheck across renders so a late automatic carrier update cannot give a false success.
      if (++stable < 4) { next(); return; }

      // Continue only through ZaloPay's information-confirmation step.
      // Do NOT interact with any payment method or final payment authorization.
      if (!submitted) {
        const topup = [...document.querySelectorAll('button')].find(b =>
          visible(b) && b.textContent.trim() === 'Nạp ngay'
        );
        if (!topup) { next(); return; }
        submitted = true;
        topup.click();
        settleUntil = Date.now() + 500;
        next(); return;
      }

      if (!confirmed) {
        const confirm = [...document.querySelectorAll('button')].find(b =>
          visible(b) && b.textContent.trim() === 'Xác nhận'
        );
        if (!confirm) { next(); return; }
        confirmed = true;
        confirm.click();
        report('confirmed');
        // Stop here. Everything after information confirmation stays manual.
        stop();
        return;
      }
      stop();
    } catch (_) { stop('incomplete'); }
  }
  report('filling');
  next();
})();
