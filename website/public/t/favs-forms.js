// Tilda forms on the home page post to our /api/subscribe (Cloudflare Pages Function) instead of Tilda.
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('form.t-form').forEach(function (form) {
    form.setAttribute('novalidate', '');
    form.addEventListener('submit', function (e) {
      e.preventDefault();
      e.stopImmediatePropagation();
      var input = form.querySelector('input[type=email]');
      var box = form.querySelector('.js-successbox');
      var btn = form.querySelector('[type=submit]');
      var email = input ? input.value.trim() : '';
      function show(text, ok) {
        if (!box) return;
        box.textContent = text;
        box.style.display = 'block';
        box.style.color = ok ? '' : '#c00';
      }
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) { show('Please enter a valid email.', false); return; }
      if (btn) btn.disabled = true;
      fetch('/api/subscribe', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: email }) })
        .then(function (r) { return r.json().then(function (j) { return [r.ok, j]; }); })
        .then(function (res) {
          if (res[0]) {
            var inputs = form.querySelector('.t-form__inputsbox');
            if (inputs) inputs.style.display = 'none';
            show('Thanks! You are on the list. We will email you when Favs is on the App Store.', true);
            if (window.fbq) fbq('track', 'Lead');
          } else show(res[1].error || 'Something went wrong, try again.', false);
        })
        .catch(function () { show('Something went wrong, try again.', false); })
        .then(function () { if (btn) btn.disabled = false; });
    }, true);
  });
});
