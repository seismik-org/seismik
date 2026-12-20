(function () {
  'use strict';

  var STATUS = { open: 'Abierto', in_progress: 'En curso', resolved: 'Resuelto' };
  var filter = 'open';
  var cases = [];
  var current = null;

  function $(id) { return document.getElementById(id); }

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text != null) node.textContent = text;
    return node;
  }

  function toast(message) {
    var box = $('toast');
    box.textContent = message;
    box.classList.remove('hidden');
    window.setTimeout(function () { box.classList.add('hidden'); }, 3500);
  }

  function api(path, method, body) {
    var options = { method: method || 'GET', headers: { 'X-Panel': '1' }, credentials: 'same-origin' };
    if (body !== undefined) {
      options.headers['Content-Type'] = 'application/json';
      options.body = JSON.stringify(body);
    }
    return fetch(path, options).then(function (res) {
      return res.json().catch(function () { return {}; }).then(function (data) {
        if (!res.ok) throw new Error(data.detail || ('Error ' + res.status));
        return data;
      });
    });
  }

  function fmt(iso) {
    var d = new Date(iso);
    return isNaN(d) ? '' : d.toLocaleString('es-CO', { dateStyle: 'short', timeStyle: 'short' });
  }

  function renderFilters() {
    var box = $('filters');
    box.textContent = '';
    [['open', 'Abiertos'], ['in_progress', 'En curso'], ['resolved', 'Resueltos'], ['all', 'Todos']].forEach(function (pair) {
      var chip = el('button', 'chip' + (filter === pair[0] ? ' on' : ''), pair[1]);
      chip.type = 'button';
      chip.addEventListener('click', function () { filter = pair[0]; renderFilters(); renderList(); });
      box.appendChild(chip);
    });
  }

  function renderList() {
    var box = $('case-list');
    box.textContent = '';
    var rows = cases.filter(function (c) { return filter === 'all' || c.status === filter; });
    if (!rows.length) box.appendChild(el('p', 'muted', 'No hay casos.'));
    rows.forEach(function (c) {
      var item = el('button', 'item' + (current === c.case_id ? ' on' : ''));
      item.type = 'button';
      var top = el('div', 'head');
      top.appendChild(el('strong', null, c.case_id));
      top.appendChild(el('span', 'badge ' + c.status, STATUS[c.status] || c.status));
      if (c.verified) top.appendChild(el('span', 'badge ok', 'Verificado'));
      item.appendChild(top);
      item.appendChild(el('span', null, c.summary || '(sin resumen)'));
      item.appendChild(el('small', null, (c.category || 'otro') + ' · ' + fmt(c.created_at)));
      item.addEventListener('click', function () { openCase(c.case_id); });
      box.appendChild(item);
    });
  }

  function loadCases() {
    return api('api/cases').then(function (rows) { cases = rows; renderList(); }).catch(function (e) { toast(e.message); });
  }

  function accountTools(box, email) {
    var row = el('div', 'row wrap');
    [['lookup', 'Consultar cuenta', 'btn ghost'], ['close-sessions', 'Cerrar sesiones', 'btn ghost'], ['unlink-devices', 'Desvincular dispositivos', 'btn ghost'], ['lift-suspension', 'Levantar suspensión', 'btn warn']].forEach(function (a) {
      var b = el('button', a[2], a[1]);
      b.type = 'button';
      b.addEventListener('click', function () { runAccount(a[0], email, out); });
      row.appendChild(b);
    });
    var out = el('pre', 'out');
    box.appendChild(row);
    box.appendChild(out);
  }

  function runAccount(action, email, out) {
    if (action !== 'lookup' && !window.confirm('¿Confirmas esta acción sobre ' + email + '? Verifica antes la identidad de la persona.')) return;
    out.textContent = 'Ejecutando…';
    api('api/account/' + action, 'POST', { email: email }).then(function (data) {
      out.textContent = JSON.stringify(data, null, 2);
    }).catch(function (e) { out.textContent = e.message; });
  }

  function renderDetail(c) {
    var box = $('detail');
    box.textContent = '';
    var head = el('div', 'head');
    head.appendChild(el('h2', null, c.case_id));
    head.appendChild(el('span', 'badge ' + c.status, STATUS[c.status] || c.status));
    if (c.verified) head.appendChild(el('span', 'badge ok', 'Verificado: ' + (c.verified_email || '')));
    box.appendChild(head);
    box.appendChild(el('p', 'muted', 'Contacto: ' + c.contact + ' · ' + (c.category || 'otro') + ' · ' + fmt(c.created_at)));
    box.appendChild(el('h3', null, 'Resumen'));
    box.appendChild(el('p', null, c.summary || ''));

    var statusRow = el('div', 'row wrap');
    Object.keys(STATUS).forEach(function (key) {
      var b = el('button', 'btn ghost', 'Marcar ' + STATUS[key].toLowerCase());
      b.type = 'button';
      b.disabled = c.status === key;
      b.addEventListener('click', function () {
        api('api/cases/' + c.case_id + '/status', 'POST', { status: key }).then(function () { toast('Estado actualizado'); openCase(c.case_id); loadCases(); }).catch(function (e) { toast(e.message); });
      });
      statusRow.appendChild(b);
    });
    box.appendChild(statusRow);

    box.appendChild(el('h3', null, 'Conversación'));
    var convo = el('div', 'convo');
    (c.conversation || []).forEach(function (m) { convo.appendChild(el('div', 'msg ' + m.role, m.text)); });
    box.appendChild(convo);

    box.appendChild(el('h3', null, 'Cuenta'));
    var email = /@/.test(c.contact || '') ? c.contact : (c.verified_email || '');
    if (email) accountTools(box, email); else box.appendChild(el('p', 'muted', 'El contacto no es un correo: usa la pestaña Cuentas con el correo de la cuenta.'));

    if ((c.user_updates || []).length) {
      box.appendChild(el('h3', null, 'Novedades de la persona'));
      c.user_updates.forEach(function (n) { box.appendChild(el('div', 'note', fmt(n.at) + ': ' + n.text)); });
    }

    box.appendChild(el('h3', null, 'Notas internas'));
    (c.notes || []).forEach(function (n) { box.appendChild(el('div', 'note', fmt(n.at) + ' · ' + n.by + ': ' + n.text)); });
    var note = el('textarea');
    note.placeholder = 'Nota interna (no se envía a la persona)';
    var addNote = el('button', 'btn ghost', 'Guardar nota');
    addNote.type = 'button';
    addNote.addEventListener('click', function () {
      if (!note.value.trim()) return;
      api('api/cases/' + c.case_id + '/note', 'POST', { text: note.value }).then(function () { openCase(c.case_id); }).catch(function (e) { toast(e.message); });
    });
    box.appendChild(note);
    box.appendChild(addNote);

    box.appendChild(el('h3', null, 'Respuesta a la persona'));
    (c.replies || []).forEach(function (n) { box.appendChild(el('div', 'note', fmt(n.at) + ' · ' + n.by + ': ' + n.text)); });
    var reply = el('textarea');
    reply.placeholder = 'Se enviará por correo al contacto del caso';
    var send = el('button', 'btn', 'Enviar respuesta');
    send.type = 'button';
    send.disabled = !/@/.test(c.contact || '');
    send.addEventListener('click', function () {
      if (!reply.value.trim() || !window.confirm('¿Enviar esta respuesta a ' + c.contact + '?')) return;
      send.disabled = true;
      api('api/cases/' + c.case_id + '/reply', 'POST', { text: reply.value }).then(function () { toast('Respuesta enviada'); openCase(c.case_id); }).catch(function (e) { toast(e.message); send.disabled = false; });
    });
    box.appendChild(reply);
    box.appendChild(send);
  }

  function openCase(id) {
    current = id;
    renderList();
    api('api/cases/' + id).then(renderDetail).catch(function (e) { toast(e.message); });
  }

  function renderAudit(rows) {
    var box = $('audit-list');
    box.textContent = '';
    rows.forEach(function (r) {
      var line = el('div', 'audit');
      line.appendChild(el('span', 'muted', fmt(r.at)));
      line.appendChild(el('span', null, r.actor));
      line.appendChild(el('span', null, r.action + (r.case_id ? ' · ' + r.case_id : '') + ' · ' + JSON.stringify(r.result || {})));
      box.appendChild(line);
    });
    if (!rows.length) box.appendChild(el('p', 'muted', 'Sin registros.'));
  }

  function show(view) {
    ['cases', 'tools', 'audit'].forEach(function (v) {
      $('view-' + v).classList.toggle('hidden', v !== view);
    });
    document.querySelectorAll('.tab').forEach(function (t) { t.classList.toggle('on', t.getAttribute('data-view') === view); });
    if (view === 'audit') api('api/audit').then(renderAudit).catch(function (e) { toast(e.message); });
  }

  function init() {
    document.querySelectorAll('.tab').forEach(function (t) {
      t.addEventListener('click', function () { show(t.getAttribute('data-view')); });
    });
    api('api/me').then(function (d) { $('actor').textContent = d.actor; }).catch(function () {});
    $('tools-form').addEventListener('submit', function (e) {
      e.preventDefault();
      runAccount('lookup', $('tools-email').value.trim(), $('tools-out'));
    });
    document.querySelectorAll('#tools-actions button').forEach(function (b) {
      b.addEventListener('click', function () {
        var email = $('tools-email').value.trim();
        if (email) runAccount(b.getAttribute('data-act'), email, $('tools-out'));
      });
    });
    renderFilters();
    loadCases();
  }

  init();
})();
