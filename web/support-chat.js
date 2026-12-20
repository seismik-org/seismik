(function () {
  'use strict';
  if (window.__skSupport) return;
  window.__skSupport = true;

  var BASE = 'https://api.seismik.org/v1/support';
  var ENDPOINT = BASE + '/chat';
  var TOKEN_STORE = 'sk-support-token';
  var STORE = 'sk-support-chat';
  var GREETING = 'Hola, soy el asistente de Seismik. ¿En qué te puedo ayudar?';
  var SUGGESTIONS = [
    'Cómo me uno a la beta',
    'Qué hace el Modo Emergencia',
    'Qué fuentes oficiales usa Seismik',
    'Quiero hablar con una persona'
  ];
  var MAX_SEND = 13;
  var store = (function () { try { return window.sessionStorage; } catch (_) { return null; } })();

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text != null) node.textContent = text;
    return node;
  }

  function load() {
    if (!store) return [];
    try {
      var data = JSON.parse(store.getItem(STORE) || '[]');
      return Array.isArray(data) ? data.filter(function (t) { return t && (t.role === 'user' || t.role === 'model') && typeof t.text === 'string'; }) : [];
    } catch (_) { return []; }
  }

  function loadToken() {
    if (!store) return null;
    try {
      var data = JSON.parse(store.getItem(TOKEN_STORE) || 'null');
      return data && data.token && data.exp > Date.now() ? data.token : null;
    } catch (_) { return null; }
  }

  function saveToken(token, seconds) {
    if (!store) return;
    try {
      if (token) store.setItem(TOKEN_STORE, JSON.stringify({ token: token, exp: Date.now() + seconds * 1000 - 15000 }));
      else store.removeItem(TOKEN_STORE);
    } catch (_) {}
  }

  function post(path, body) {
    return fetch(BASE + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
      credentials: 'omit'
    }).then(function (res) {
      return res.json().catch(function () { return {}; }).then(function (data) { return { ok: res.ok, status: res.status, data: data }; });
    });
  }

  function save(turns) {
    if (!store) return;
    try { store.setItem(STORE, JSON.stringify(turns.slice(-40))); } catch (_) {}
  }

  function linkify(parent, text) {
    var pattern = /(https:\/\/[a-z0-9.-]*seismik\.org[^\s<>"')]*|[a-z0-9._-]+@seismik\.org)/gi;
    var last = 0, match;
    while ((match = pattern.exec(text))) {
      if (match.index > last) parent.appendChild(document.createTextNode(text.slice(last, match.index)));
      var raw = match[0].replace(/[.,;:!?]+$/, '');
      var a = el('a', 'sk-chat-link', raw);
      a.href = raw.indexOf('@') > -1 && raw.indexOf('http') !== 0 ? 'mailto:' + raw : raw;
      if (raw.indexOf('http') === 0) { a.target = '_blank'; a.rel = 'noopener'; }
      parent.appendChild(a);
      last = match.index + raw.length;
      pattern.lastIndex = last;
    }
    if (last < text.length) parent.appendChild(document.createTextNode(text.slice(last)));
  }

  function createChat(mode) {
    var turns = load();
    var busy = false;
    var root = el('section', 'sk-chat sk-chat-' + mode);
    root.setAttribute('aria-label', 'Asistente de soporte de Seismik');

    var log = el('div', 'sk-chat-log');
    log.setAttribute('role', 'log');
    log.setAttribute('aria-live', 'polite');

    var form = el('form', 'sk-chat-form');
    var input = el('textarea', 'sk-chat-input');
    input.rows = 1;
    input.maxLength = 1000;
    input.placeholder = 'Escribe tu pregunta…';
    input.setAttribute('aria-label', 'Tu mensaje');
    var send = el('button', 'sk-chat-send');
    send.type = 'submit';
    send.setAttribute('aria-label', 'Enviar mensaje');
    send.innerHTML = '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg>';
    form.appendChild(input);
    form.appendChild(send);

    var foot = el('p', 'sk-chat-foot', 'Asistente con IA. Puede equivocarse; no sustituye a las autoridades.');

    root.appendChild(log);
    root.appendChild(form);
    root.appendChild(foot);

    function scroll() { log.scrollTop = log.scrollHeight; }

    function bubble(role, text) {
      var row = el('div', 'sk-chat-row sk-chat-' + (role === 'user' ? 'me' : 'bot'));
      var body = el('div', 'sk-chat-bubble');
      linkify(body, text);
      row.appendChild(body);
      log.appendChild(row);
      scroll();
      return row;
    }

    function handoff() {
      var box = el('div', 'sk-chat-handoff');
      var mail = el('a', 'sk-chat-action', 'Escribir a soporte');
      mail.href = 'mailto:support@seismik.org?subject=Soporte%20Seismik';
      var pqrs = el('a', 'sk-chat-action sk-chat-action-ghost', 'Radicar PQRS');
      pqrs.href = 'https://pqrs.seismik.org/';
      pqrs.target = '_blank';
      pqrs.rel = 'noopener';
      box.appendChild(mail);
      box.appendChild(pqrs);
      log.appendChild(box);
      scroll();
    }

    function verifyCard() {
      var card = el('div', 'sk-chat-verify');
      card.appendChild(el('strong', null, 'Verifica tu cuenta'));
      card.appendChild(el('p', null, 'Te enviaremos un código de un solo uso al correo de tu cuenta de Seismik.'));
      var email = el('input', 'sk-chat-field');
      email.type = 'email';
      email.placeholder = 'Correo de tu cuenta';
      email.autocomplete = 'email';
      email.maxLength = 254;
      var sendBtn = el('button', 'sk-chat-action', 'Enviar código');
      sendBtn.type = 'button';
      var code = el('input', 'sk-chat-field');
      code.type = 'text';
      code.inputMode = 'numeric';
      code.placeholder = 'Código de 6 dígitos';
      code.maxLength = 6;
      code.autocomplete = 'one-time-code';
      code.hidden = true;
      var confirmBtn = el('button', 'sk-chat-action', 'Verificar');
      confirmBtn.type = 'button';
      confirmBtn.hidden = true;
      var msg = el('p', 'sk-chat-verify-msg');
      card.appendChild(email);
      card.appendChild(sendBtn);
      card.appendChild(code);
      card.appendChild(confirmBtn);
      card.appendChild(msg);
      sendBtn.addEventListener('click', function () {
        var value = email.value.trim().toLowerCase();
        if (!/^[^@\s]+@[^@\s]+\.[^@\s]{2,}$/.test(value)) { msg.textContent = 'Escribe un correo válido.'; return; }
        sendBtn.disabled = true;
        msg.textContent = 'Enviando…';
        post('/verify/start', { email: value }).then(function (r) {
          sendBtn.disabled = false;
          if (!r.ok) { msg.textContent = r.data && r.data.detail ? r.data.detail : 'No pudimos enviar el código ahora.'; return; }
          msg.textContent = 'Si el correo tiene una cuenta, te llegó un código. Vence en 10 minutos.';
          code.hidden = false;
          confirmBtn.hidden = false;
          code.focus();
        }).catch(function () { sendBtn.disabled = false; msg.textContent = 'No pudimos conectar. Intenta de nuevo.'; });
      });
      confirmBtn.addEventListener('click', function () {
        var value = email.value.trim().toLowerCase();
        if (!/^[0-9]{6}$/.test(code.value.trim())) { msg.textContent = 'El código tiene 6 dígitos.'; return; }
        confirmBtn.disabled = true;
        post('/verify/confirm', { email: value, code: code.value.trim() }).then(function (r) {
          confirmBtn.disabled = false;
          if (!r.ok) { msg.textContent = r.data && r.data.detail ? r.data.detail : 'Código incorrecto o vencido.'; return; }
          saveToken(r.data.token, r.data.expires_in || 1800);
          card.remove();
          bubble('model', 'Listo, verifiqué tu cuenta. Dime qué necesitas hacer.');
        }).catch(function () { confirmBtn.disabled = false; msg.textContent = 'No pudimos conectar. Intenta de nuevo.'; });
      });
      log.appendChild(card);
      scroll();
    }

    function typing() {
      var row = el('div', 'sk-chat-row sk-chat-bot sk-chat-typing');
      var body = el('div', 'sk-chat-bubble');
      body.appendChild(el('span', 'sk-dot'));
      body.appendChild(el('span', 'sk-dot'));
      body.appendChild(el('span', 'sk-dot'));
      row.appendChild(body);
      log.appendChild(row);
      scroll();
      return row;
    }

    function suggestions() {
      var box = el('div', 'sk-chat-suggest');
      SUGGESTIONS.forEach(function (text) {
        var chip = el('button', 'sk-chat-chip', text);
        chip.type = 'button';
        chip.addEventListener('click', function () { box.remove(); ask(text); });
        box.appendChild(chip);
      });
      log.appendChild(box);
    }

    function render() {
      log.textContent = '';
      bubble('model', GREETING);
      turns.forEach(function (t) { bubble(t.role, t.text); });
      if (!turns.length) suggestions();
      scroll();
    }

    function payload() {
      var slice = turns.slice(-MAX_SEND);
      while (slice.length && slice[0].role !== 'user') slice.shift();
      return slice;
    }

    function setBusy(state) {
      busy = state;
      send.disabled = state;
      input.disabled = state;
      if (!state && mode === 'page') input.focus();
    }

    function ask(text) {
      text = (text || '').trim();
      if (!text || busy) return;
      var chips = log.querySelector('.sk-chat-suggest');
      if (chips) chips.remove();
      turns.push({ role: 'user', text: text.slice(0, 1000) });
      save(turns);
      bubble('user', text);
      input.value = '';
      input.style.height = '';
      setBusy(true);
      var wait = typing();
      var controller = typeof AbortController === 'function' ? new AbortController() : null;
      var timer = window.setTimeout(function () { if (controller) controller.abort(); }, 30000);
      fetch(ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ turns: payload(), token: loadToken() || undefined }),
        credentials: 'omit',
        signal: controller ? controller.signal : undefined
      }).then(function (res) {
        return res.json().catch(function () { return {}; }).then(function (data) { return { ok: res.ok, status: res.status, data: data }; });
      }).then(function (r) {
        wait.remove();
        if (!r.ok) {
          var message = r.status === 429 && r.data && r.data.detail
            ? r.data.detail
            : 'No pude responder ahora. Escribe a support@seismik.org y una persona te ayudará.';
          bubble('model', message);
          handoff();
          turns.pop();
          save(turns);
          return;
        }
        var reply = String(r.data.reply || '').trim() || 'No pude responder ahora.';
        turns.push({ role: 'model', text: reply });
        save(turns);
        bubble('model', reply);
        if (r.data.verified === false && loadToken()) saveToken(null, 0);
        if (r.data.needs_verification) verifyCard();
        if (r.data.needs_human && !r.data.case_id && !r.data.needs_verification) handoff();
      }).catch(function () {
        wait.remove();
        bubble('model', 'No pude conectarme. Revisa tu conexión o escribe a support@seismik.org.');
        handoff();
        turns.pop();
        save(turns);
      }).then(function () {
        window.clearTimeout(timer);
        setBusy(false);
      });
    }

    function grow() {
      input.style.height = 'auto';
      input.style.height = Math.min(input.scrollHeight, 140) + 'px';
    }

    form.addEventListener('submit', function (e) { e.preventDefault(); ask(input.value); });
    input.addEventListener('input', grow);
    input.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); ask(input.value); }
    });

    render();
    return {
      root: root,
      focus: function () { input.focus(); },
      reset: function () { turns = []; save(turns); saveToken(null, 0); render(); }
    };
  }

  function mountPage(host) {
    var chat = createChat('page');
    host.appendChild(chat.root);
    var clear = document.getElementById('sk-chat-clear');
    if (clear) clear.addEventListener('click', function () { chat.reset(); chat.focus(); });
  }

  function mountPopup() {
    var chat = createChat('popup');
    var launcher = el('button', 'sk-chat-launcher');
    launcher.type = 'button';
    launcher.setAttribute('aria-label', 'Abrir el chat de soporte');
    launcher.setAttribute('aria-expanded', 'false');
    launcher.innerHTML = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/><path d="M8.5 11.5h.01M12 11.5h.01M15.5 11.5h.01"/></svg>';

    var panel = el('div', 'sk-chat-panel');
    panel.setAttribute('role', 'dialog');
    panel.setAttribute('aria-label', 'Soporte de Seismik');
    panel.hidden = true;

    var head = el('header', 'sk-chat-head');
    var title = el('div', 'sk-chat-title');
    title.appendChild(el('strong', null, 'Soporte Seismik'));
    title.appendChild(el('span', null, 'Responde un asistente con IA'));
    var full = el('a', 'sk-chat-headbtn', 'Pantalla completa');
    full.href = '/soporte/';
    var close = el('button', 'sk-chat-headbtn sk-chat-close');
    close.type = 'button';
    close.setAttribute('aria-label', 'Cerrar el chat');
    close.textContent = '×';
    head.appendChild(title);
    head.appendChild(full);
    head.appendChild(close);

    panel.appendChild(head);
    panel.appendChild(chat.root);

    function open() {
      panel.hidden = false;
      launcher.classList.add('on');
      launcher.setAttribute('aria-expanded', 'true');
      launcher.setAttribute('aria-label', 'Cerrar el chat de soporte');
      chat.focus();
    }
    function shut() {
      panel.hidden = true;
      launcher.classList.remove('on');
      launcher.setAttribute('aria-expanded', 'false');
      launcher.setAttribute('aria-label', 'Abrir el chat de soporte');
      launcher.focus();
    }
    launcher.addEventListener('click', function () { if (panel.hidden) open(); else shut(); });
    close.addEventListener('click', shut);
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && !panel.hidden) shut(); });

    document.body.appendChild(panel);
    document.body.appendChild(launcher);
  }

  function start() {
    var host = document.getElementById('sk-chat-page');
    if (host) mountPage(host);
    else mountPopup();
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
