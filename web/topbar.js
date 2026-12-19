/* Barra de carga de Seismik (sin dependencias, sin estilos en línea: compatible con el CSP del sitio). */
(function () {
  'use strict';
  if (window.__skTopbar) return;
  window.__skTopbar = true;
  var host, bar, timer, value = 0, active = false;

  function build() {
    if (host) return;
    host = document.createElement('div');
    host.id = 'sk-topbar';
    host.setAttribute('aria-hidden', 'true');
    bar = document.createElement('div');
    bar.className = 'sk-bar';
    host.appendChild(bar);
    (document.body || document.documentElement).appendChild(host);
  }
  function set(v) { value = v; bar.style.transform = 'scaleX(' + v + ')'; }
  function start() {
    build();
    clearInterval(timer);
    active = true;
    host.classList.remove('done');
    host.classList.add('on');
    set(0.06);
    timer = setInterval(function () {
      // Avanza rápido al inicio y se frena cerca del 92 %, hasta que la página termine.
      set(Math.min(0.92, value + (0.94 - value) * 0.09 + 0.004));
    }, 160);
  }
  function finish() {
    if (!active) return;
    active = false;
    clearInterval(timer);
    build();
    host.classList.add('done');
    set(1);
    setTimeout(function () { host.classList.remove('on'); }, 420);
    setTimeout(function () { if (!active) set(0); }, 900);
  }

  start();
  if (document.readyState === 'complete') finish();
  else window.addEventListener('load', finish);
  window.addEventListener('pageshow', function (e) { if (e.persisted) finish(); });

  // Navegación interna: la barra vuelve a correr mientras carga la página siguiente.
  document.addEventListener('click', function (e) {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a || (a.target && a.target !== '_self') || a.hasAttribute('download')) return;
    var u;
    try { u = new URL(a.href, location.href); } catch (_) { return; }
    if (u.origin !== location.origin || !/^https?:$/.test(u.protocol)) return;
    if (u.pathname === location.pathname && u.search === location.search) return;
    start();
  }, true);
  document.addEventListener('submit', function (e) {
    if (!e.defaultPrevented) start();
  }, true);
  window.addEventListener('beforeunload', function () { if (!active) start(); });
})();
