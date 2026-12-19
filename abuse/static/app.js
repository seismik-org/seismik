/* Barra de carga de Seismik (sin dependencias, sin estilos en línea: compatible con el CSP del sitio). */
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

(() => {
  const $ = (id) => document.getElementById(id);
  const log = $('log'), form = $('form'), msg = $('msg'), send = $('send');
  const turns = [];
  let finished = false;

  // El token viaja en el fragmento (#t=...): no llega a los registros del servidor. Se quita de la barra.
  let token = null;
  const m = /[#&]t=([A-Za-z0-9_.-]+)/.exec(location.hash);
  if (m) { token = m[1]; history.replaceState(null, '', location.pathname); $('verified').hidden = false; }

  function bubble(text, who) {
    const d = document.createElement('div');
    d.className = 'b ' + who;
    d.textContent = text;
    log.appendChild(d);
    log.scrollTop = log.scrollHeight;
    return d;
  }
  function typing() {
    const d = document.createElement('div');
    d.className = 'b bot typing';
    d.setAttribute('aria-label', 'El asistente está escribiendo');
    d.innerHTML = '<i></i><i></i><i></i>';
    log.appendChild(d);
    log.scrollTop = log.scrollHeight;
    return d;
  }
  // Como en un chat: Enter envía, Shift+Enter hace salto de línea y el cuadro crece con el texto.
  const grow = () => { msg.style.height = 'auto'; msg.style.height = Math.min(msg.scrollHeight, 140) + 'px'; };
  msg.addEventListener('input', grow);
  msg.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); form.requestSubmit(); }
  });
  bubble('Hola. Siento que estés pasando por esto. Cuéntame con tus palabras qué ocurrió y yo te voy guiando.', 'bot');

  async function post(path, body) {
    const r = await fetch(path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
    const data = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(typeof data.detail === 'string' ? data.detail : 'No se pudo completar la solicitud.');
    return data;
  }

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (finished) return;
    const text = msg.value.trim();
    if (!text) return;
    msg.value = ''; grow();
    bubble(text, 'me');
    const wait = typing();
    turns.push({ role: 'user', text });
    send.disabled = true;
    try {
      const contact = $('contact').value.trim();
      const data = await post('/api/chat', { turns, token, contact: contact || null, anonymous: !contact });
      wait.remove();
      bubble(data.reply, 'bot');
      turns.push({ role: 'model', text: data.reply.slice(0, 1200) });
      if (data.submitted) {
        finished = true; msg.disabled = true;
        $('case-id').textContent = data.submitted.case_id;
        $('case-secret').textContent = data.submitted.secret;
        $('done').hidden = false;
        $('done').scrollIntoView({ behavior: 'smooth', block: 'nearest' });
      } else { send.disabled = false; }
    } catch (err) {
      wait.remove();
      bubble(err.message, 'bot');
      turns.pop();
      send.disabled = false;
    }
  });

  $('lookup').addEventListener('submit', async (e) => {
    e.preventDefault();
    const out = $('lk-out');
    try {
      const d = await post('/api/case', { case_id: $('lk-id').value.trim().toUpperCase(), secret: $('lk-secret').value.trim() });
      const label = { open: 'abierto, en revisión', closed: 'cerrado' }[d.status] || d.status;
      out.textContent = 'Estado: ' + label + (d.note ? '. Mensaje de soporte: ' + d.note : '.');
    } catch (err) { out.textContent = err.message; }
  });
})();
