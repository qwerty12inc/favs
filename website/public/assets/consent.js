// Cookie consent + Meta Pixel. The Pixel loads only after the visitor accepts.
(function () {
  var PIXEL_ID = '8235972613096205';
  var KEY = 'favs-consent'; // 'all' | 'necessary'

  function loadPixel() {
    if (window.fbq) return;
    !function (f, b, e, v, n, t, s) {
      if (f.fbq) return; n = f.fbq = function () { n.callMethod ? n.callMethod.apply(n, arguments) : n.queue.push(arguments) };
      if (!f._fbq) f._fbq = n; n.push = n; n.loaded = !0; n.version = '2.0'; n.queue = [];
      t = b.createElement(e); t.async = !0; t.src = v; s = b.getElementsByTagName(e)[0]; s.parentNode.insertBefore(t, s)
    }(window, document, 'script', 'https://connect.facebook.net/en_US/fbevents.js');
    fbq('init', PIXEL_ID);
    fbq('track', 'PageView');
  }

  function get() { try { return localStorage.getItem(KEY) } catch (e) { return null } }
  function set(v) { try { localStorage.setItem(KEY, v) } catch (e) {} }

  function banner() {
    var el = document.getElementById('consent');
    if (!el) return;
    el.style.display = 'block';
    el.querySelector('[data-accept]').onclick = function () { set('all'); el.style.display = 'none'; loadPixel() };
    el.querySelector('[data-reject]').onclick = function () { set('necessary'); el.style.display = 'none' };
  }

  window.favsCookieSettings = function () { try { localStorage.removeItem(KEY) } catch (e) {} banner(); return false };

  document.addEventListener('DOMContentLoaded', function () {
    var c = get();
    if (c === 'all') loadPixel();
    else if (!c) banner();
  });
})();

// Newsletter form: posts to /api/subscribe (Cloudflare Pages Function) without leaving the page.
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('form.sub').forEach(function (form) {
    form.addEventListener('submit', function (e) {
      e.preventDefault();
      var msg = form.parentNode.querySelector('.msg');
      var btn = form.querySelector('button');
      btn.disabled = true;
      fetch(form.action, { method: 'POST', body: new FormData(form), headers: { Accept: 'application/json' } })
        .then(function (r) { return r.json().then(function (j) { return [r.ok, j] }) })
        .then(function (res) {
          msg.hidden = false;
          msg.textContent = res[0] ? 'Thanks! You are on the list.' : (res[1].error || 'Something went wrong, try again.');
          if (res[0]) { form.reset(); if (window.fbq) fbq('track', 'Lead'); }
        })
        .catch(function () { msg.hidden = false; msg.textContent = 'Something went wrong, try again.' })
        .finally(function () { btn.disabled = false });
    });
  });
});
