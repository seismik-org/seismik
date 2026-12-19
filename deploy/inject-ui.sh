#!/bin/sh
# Capa de interfaz compartida de Seismik sobre /srv (idempotente):
#  - barra de carga (topbar.css/js) en todas las páginas,
#  - selector propio (sk-select.css/js) en las páginas con <select>,
#  - estilo de I Felt It (ifeltit-seismik.css).
# Requiere que web/topbar.*, web/sk-select.* y web/ifeltit-seismik.css ya estén copiados a /srv.
V=3
TB="<link rel=\"stylesheet\" href=\"/topbar.css?v=$V\"><script src=\"/topbar.js?v=$V\"></script>"
SEL='<link rel="stylesheet" href="/sk-select.css?v=1"><script src="/sk-select.js?v=1" defer></script>'
for f in $(find /srv -name '*.html' -not -path '*/archive/*'); do
  sed -i -e 's#<link rel="stylesheet" href="/topbar\.css?v=[0-9]*">##' -e 's#<script src="/topbar\.js?v=[0-9]*"></script>##' "$f"
  grep -q '</head>' "$f" && sed -i "s#</head>#$TB</head>#" "$f" || echo "SIN_HEAD $f"
done
for f in /srv/ifeltit.html /srv/explore.html /srv/admin/index.html /srv/contact/index.html; do
  grep -q 'sk-select.js' "$f" || sed -i "s#</head>#$SEL</head>#" "$f"
done
grep -q 'ifeltit-seismik.css' /srv/ifeltit.html || sed -i 's#</head>#<link rel="stylesheet" href="/ifeltit-seismik.css?v=1"></head>#' /srv/ifeltit.html
