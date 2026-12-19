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
