/* Selector propio de Seismik. Mantiene el <select> real (formularios, validación y scripts siguen igual)
   y lo reemplaza visualmente por un desplegable accesible con teclado. */
(function () {
  'use strict';
  var uid = 0, all = [];
  var caret = '<svg class="sk-select-caret" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 7.5l5 5 5-5"/></svg>';

  function enhance(sel) {
    if (sel.__sk || sel.multiple || sel.size > 1 || sel.hasAttribute('data-native')) return;
    sel.__sk = true;
    var id = 'sk-sel-' + (++uid);
    var wrap = document.createElement('div'); wrap.className = 'sk-select';
    var btn = document.createElement('button'); btn.type = 'button'; btn.className = 'sk-select-btn';
    btn.setAttribute('aria-haspopup', 'listbox'); btn.setAttribute('aria-expanded', 'false'); btn.setAttribute('aria-controls', id);
    btn.innerHTML = '<span class="sk-select-label"></span>' + caret;
    var list = document.createElement('ul'); list.className = 'sk-select-list'; list.id = id; list.setAttribute('role', 'listbox'); list.tabIndex = -1;
    sel.parentNode.insertBefore(wrap, sel);
    wrap.appendChild(btn); wrap.appendChild(sel); wrap.appendChild(list); // el botón va primero: el <label> lo enfoca
    sel.tabIndex = -1; sel.setAttribute('aria-hidden', 'true');
    var labelEl = btn.firstChild, items = [], act = -1, typed = '', typedT, lastSig = '';

    function sig() { return sel.selectedIndex + '|' + sel.options.length + '|' + sel.disabled + '|' + (sel.options[sel.selectedIndex] || {}).text; }
    function build() {
      list.textContent = ''; items = [];
      Array.prototype.forEach.call(sel.children, function (n) {
        if (n.tagName === 'OPTGROUP') {
          var g = document.createElement('li'); g.className = 'sk-select-group'; g.setAttribute('role', 'presentation'); g.textContent = n.label; list.appendChild(g);
          Array.prototype.forEach.call(n.children, function (o) { add(o, n.disabled); });
        } else if (n.tagName === 'OPTION') add(n, false);
      });
      sync();
    }
    function add(o, groupOff) {
      var li = document.createElement('li'); li.className = 'sk-select-opt'; li.setAttribute('role', 'option'); li.id = id + '-' + items.length;
      li.textContent = o.text; if (o.disabled || groupOff) li.setAttribute('aria-disabled', 'true');
      li.__o = o; items.push(li); list.appendChild(li);
    }
    function sync() {
      var o = sel.options[sel.selectedIndex];
      labelEl.textContent = o ? o.text : '';
      wrap.classList.toggle('empty', !o || o.value === '');
      wrap.classList.toggle('disabled', sel.disabled);
      btn.disabled = sel.disabled;
      items.forEach(function (li) { li.setAttribute('aria-selected', li.__o.selected ? 'true' : 'false'); });
      lastSig = sig();
    }
    function setActive(i, scroll) {
      if (i < 0 || i >= items.length) return;
      if (items[act]) items[act].classList.remove('active');
      act = i; items[i].classList.add('active'); btn.setAttribute('aria-activedescendant', items[i].id);
      if (scroll !== false) items[i].scrollIntoView({ block: 'nearest' });
    }
    function step(d) {
      var i = act;
      do { i += d; } while (i >= 0 && i < items.length && items[i].getAttribute('aria-disabled') === 'true');
      if (i >= 0 && i < items.length) setActive(i);
    }
    function open() {
      if (sel.disabled) return;
      all.forEach(function (c) { if (c !== api) c.close(); });
      var r = wrap.getBoundingClientRect();
      wrap.classList.toggle('up', window.innerHeight - r.bottom < 280 && r.top > 300);
      wrap.classList.add('open'); btn.setAttribute('aria-expanded', 'true');
      setActive(Math.max(0, sel.selectedIndex));
    }
    function close() {
      wrap.classList.remove('open'); btn.setAttribute('aria-expanded', 'false'); btn.removeAttribute('aria-activedescendant');
    }
    function choose(i) {
      var li = items[i]; if (!li || li.getAttribute('aria-disabled') === 'true') return;
      var changed = sel.selectedIndex !== li.__o.index;
      sel.selectedIndex = li.__o.index; sync(); close(); btn.focus();
      if (changed) { sel.dispatchEvent(new Event('input', { bubbles: true })); sel.dispatchEvent(new Event('change', { bubbles: true })); }
    }
    var api = { close: close, wrap: wrap, sel: sel, check: function () { if (sig() !== lastSig) { if (sel.options.length !== items.length) build(); else sync(); } } };
    all.push(api);

    btn.addEventListener('click', function () { wrap.classList.contains('open') ? close() : open(); });
    list.addEventListener('mousedown', function (e) { e.preventDefault(); });
    list.addEventListener('click', function (e) { var li = e.target.closest('.sk-select-opt'); if (li) choose(items.indexOf(li)); });
    list.addEventListener('mousemove', function (e) { var li = e.target.closest('.sk-select-opt'); if (li && li.getAttribute('aria-disabled') !== 'true') setActive(items.indexOf(li), false); });
    btn.addEventListener('keydown', function (e) {
      var isOpen = wrap.classList.contains('open');
      switch (e.key) {
        case 'ArrowDown': e.preventDefault(); isOpen ? step(1) : open(); break;
        case 'ArrowUp': e.preventDefault(); isOpen ? step(-1) : open(); break;
        case 'Home': if (isOpen) { e.preventDefault(); setActive(0); } break;
        case 'End': if (isOpen) { e.preventDefault(); setActive(items.length - 1); } break;
        case 'Enter': case ' ': if (isOpen) { e.preventDefault(); choose(act); } break;
        case 'Escape': if (isOpen) { e.preventDefault(); e.stopPropagation(); close(); } break;
        case 'Tab': close(); break;
        default:
          if (e.key.length === 1 && !e.ctrlKey && !e.metaKey) {
            clearTimeout(typedT); typed += e.key.toLowerCase(); typedT = setTimeout(function () { typed = ''; }, 700);
            for (var i = 0; i < items.length; i++) if (items[i].textContent.toLowerCase().indexOf(typed) === 0) { isOpen ? setActive(i) : choose(i); break; }
          }
      }
    });
    btn.addEventListener('blur', function () { setTimeout(function () { if (!wrap.contains(document.activeElement)) close(); }, 0); });
    sel.addEventListener('change', sync);
    try { new MutationObserver(function () { build(); }).observe(sel, { childList: true, subtree: true }); } catch (_) {}
    try { new MutationObserver(sync).observe(sel, { attributes: true, attributeFilter: ['disabled'] }); } catch (_) {}
    build();
  }

  function scan(root) { Array.prototype.forEach.call((root || document).querySelectorAll('select'), enhance); }
  function init() {
    scan();
    try { new MutationObserver(function (ms) {
      ms.forEach(function (m) { Array.prototype.forEach.call(m.addedNodes, function (n) {
        if (n.nodeType !== 1) return; if (n.tagName === 'SELECT') enhance(n); else if (n.querySelectorAll) scan(n); }); });
    }).observe(document.body, { childList: true, subtree: true }); } catch (_) {}
    // Los scripts de cada página asignan select.value sin avisar: se vigila de forma ligera.
    setInterval(function () { all.forEach(function (c) { c.check(); }); }, 350);
    document.addEventListener('mousedown', function (e) { all.forEach(function (c) { if (!c.wrap.contains(e.target)) c.close(); }); });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
