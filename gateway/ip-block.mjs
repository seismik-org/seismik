const API = "https://internal.api.seismik.org";
const ORIGIN_AUTH_HEADER = "X-Seismik-Origin-Auth";
const EXEMPT_HOSTS = new Set(["admin.seismik.org", "auth.seismik.org", "api.seismik.org"]);
const CACHE_MS = 30_000;

const PAGE = `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex"><title>Acceso restringido</title>
<style>body{margin:0;min-height:100vh;display:grid;place-items:center;font:16px/1.6 system-ui,sans-serif;background:#0b0f17;color:#e8edf5}
main{max-width:520px;padding:32px}h1{font-size:1.6rem;margin:0 0 12px}p{color:#a9b4c4}a{color:#7cc4ff}</style></head>
<body><main><h1>Acceso restringido</h1><p>El acceso desde tu dirección IP está restringido temporalmente.</p>
<p>Si crees que es un error, escribe a <a href="mailto:support@seismik.org">support@seismik.org</a>.</p></main></body></html>`;

export function ipBlockGuard(secret, fetchImpl = fetch, now = Date.now) {
  const cache = new Map();

  async function portalsBlocked(ip) {
    const hit = cache.get(ip);
    if (hit && hit.until > now()) return hit.value;
    let value = false;
    try {
      const response = await fetchImpl(`${API}/v1/internal/ip-block?ip=${encodeURIComponent(ip)}`, {
        headers: { [ORIGIN_AUTH_HEADER]: secret }, redirect: "error", signal: AbortSignal.timeout(1500),
      });
      if (response.ok) value = (await response.json()).portals === true;
    } catch {
      value = false;
    }
    if (cache.size > 20_000) cache.clear();
    cache.set(ip, { value, until: now() + CACHE_MS });
    return value;
  }

  return async request => {
    const host = new URL(request.url).hostname;
    const ip = request.headers.get("CF-Connecting-IP");
    if (!ip || EXEMPT_HOSTS.has(host) || !(await portalsBlocked(ip))) return null;
    return new Response(request.method === "HEAD" ? null : PAGE, {
      status: 403, headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" },
    });
  };
}
