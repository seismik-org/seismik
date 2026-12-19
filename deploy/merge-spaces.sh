#!/bin/sh
sh /tmp/inject-ui.sh
for f in /srv/llms.txt /srv/sitemap.xml; do
  [ -f "$f" ] || continue
  sed -i -e 's#https://ayuda\.seismik\.org/#https://seismik.org/ayuda/#g' -e 's#https://datos\.seismik\.org/#https://seismik.org/datos/#g' \
    -e 's#https://preparate\.seismik\.org/#https://seismik.org/preparate/#g' -e 's#https://simulacros\.seismik\.org/#https://seismik.org/simulacros/#g' \
    -e 's#https://explora\.seismik\.org/#https://seismik.org/explore.html#g' "$f"
done
for d in ayuda datos preparate simulacros; do echo "$d $(grep -c 'topbar.js' /srv/$d/index.html)"; done
