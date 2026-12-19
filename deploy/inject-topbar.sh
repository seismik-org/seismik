#!/bin/sh
n=0
for f in $(find /srv -name '*.html' -not -path '*/archive/*'); do
  grep -q 'topbar.js' "$f" && continue
  if grep -q '</head>' "$f"; then
    sed -i 's#</head>#<link rel="stylesheet" href="/topbar.css?v=1"><script src="/topbar.js?v=1"></script></head>#' "$f"
    n=$((n+1))
  else
    echo "SIN_HEAD $f"
  fi
done
echo INYECTADOS=$n
echo TOTAL=$(grep -rl 'topbar.js' /srv --include='*.html' | wc -l)
