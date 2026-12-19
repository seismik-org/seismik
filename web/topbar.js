/* Barra de carga de Seismik (sin dependencias ni estilos en línea: compatible con el CSP de los portales).
   Continúa entre páginas: al navegar guarda su avance y la página siguiente la retoma desde ahí. */
(function () {
  'use strict';
  if (window.__skTopbar) return;
  window.__skTopbar = true;
  var KEY = 'sk-topbar', host, bar, glow, timer, value = 0, active = false, shownAt = 0, hideT, resetT;
  var store = (function () { try { return window.sessionStorage; } catch (_) { return null; } })();

  function build() {
    var root = document.documentElement;
    if (host && host.parentNode === root) return;
    if (!host) {
      host = document.createElement('div');
      host.id = 'sk-topbar';
      host.setAttribute('aria-hidden', 'true');
      bar = document.createElement('div'); bar.className = 'sk-bar';
      glow = document.createElement('div'); glow.className = 'sk-glow';
      host.appendChild(bar); host.appendChild(glow);
    }
    root.appendChild(host); // Cuenta con <html>: los portales que reescriben <body> no la borran.
  }
  function set(v) {
    value = v;
    build();
    bar.style.transform = 'scaleX(' + v + ')';
    glow.style.transform = 'translateX(' + (v * host.clientWidth) + 'px)';
  }
  function save() {
    if (!store) return;
    try { store.setItem(KEY, JSON.stringify({ v: active ? value : 0, t: Date.now() })); } catch (_) {}
  }
  function resume() {
    if (!store) return 0;
    try {
      var s = JSON.parse(store.getItem(KEY) || 'null'); store.removeItem(KEY);
      if (s && s.v > 0.05 && Date.now() - s.t < 6000) return Math.min(0.85, s.v);
    } catch (_) {}
    return 0;
  }
  function start(from) {
    build();
    clearInterval(timer); clearTimeout(hideT); clearTimeout(resetT);
    active = true; shownAt = Date.now();
    host.classList.remove('done');
    host.classList.add('on');
    set(from || 0.08);
    timer = setInterval(function () {
      set(Math.min(0.93, value + (0.95 - value) * 0.07 + 0.003));
    }, 150);
  }
  function finish() {
    if (!active) return;
    // Visible un instante mínimo para que no parpadee en páginas rápidas.
    var wait = Math.max(0, 450 - (Date.now() - shownAt));
    setTimeout(function () {
      if (!active) return;
      active = false; clearInterval(timer);
      host.classList.add('done');
      set(1);
      hideT = setTimeout(function () { host.classList.remove('on'); }, 380);
      resetT = setTimeout(function () { if (!active) { host.classList.remove('done'); set(0); } }, 1500);
    }, wait);
  }

  start(resume());
  // Si algún script de la página la quita del documento, vuelve a colocarse.
  try { new MutationObserver(function () { if (host && host.parentNode !== document.documentElement) build(); })
    .observe(document.documentElement, { childList: true }); } catch (_) {}

  if (document.readyState === 'complete') finish();
  else window.addEventListener('load', finish);
  window.addEventListener('pageshow', function (e) { if (e.persisted) { active = true; finish(); } });
  window.addEventListener('pagehide', save);

  var guard;
  // Si la navegación no descarga la página (aplicaciones de una sola página), la barra termina sola.
  function go() { start(value > 0.05 && active ? value : 0.08); save(); clearTimeout(guard); guard = setTimeout(finish, 9000); }
  try {
    ['pushState'].forEach(function (m) {
      var orig = history[m];
      history[m] = function () { var r = orig.apply(this, arguments); if (active) setTimeout(finish, 250); return r; };
    });
  } catch (_) {}
  document.addEventListener('click', function (e) {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a || (a.target && a.target !== '_self') || a.hasAttribute('download')) return;
    var u; try { u = new URL(a.href, location.href); } catch (_) { return; }
    if (u.origin !== location.origin || !/^https?:$/.test(u.protocol)) return;
    if (u.pathname === location.pathname && u.search === location.search) return;
    go();
  }, true);
  document.addEventListener('submit', function (e) { if (!e.defaultPrevented) go(); }, true);
})();
