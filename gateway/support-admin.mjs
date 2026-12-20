import seismik from "../deploy/cloudflare-edge-router.js";

const PANEL = "https://seismik-support-panel-izkzxyaukq-ue.a.run.app";
const HOST = "admin.seismik.org";
const PREFIX = "/soporte";
const HEADERS = { "cache-control": "no-store", "x-content-type-options": "nosniff" };

export function isSupportAdmin(hostname, pathname) {
  return hostname === HOST && (pathname === PREFIX || pathname.startsWith(PREFIX + "/"));
}

async function adminEmail(request, env) {
  const check = await seismik.fetch(new Request(`https://${HOST}/v1/admin/me`, {
    headers: { cookie: request.headers.get("cookie") || "", accept: "application/json" },
  }), env);
  if (!check.ok) return null;
  try {
    const me = await check.json();
    return typeof me.email === "string" && me.email ? me.email : null;
  } catch {
    return null;
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === PREFIX) {
      return new Response(null, { status: 301, headers: { ...HEADERS, location: PREFIX + "/" } });
    }
    const email = await adminEmail(request, env);
    if (!email) return new Response("No autorizado. Inicia sesión en el panel de administración.", { status: 401, headers: HEADERS });
    const headers = new Headers(request.headers);
    for (const name of ["cookie", "host", "x-support-actor", "authorization"]) headers.delete(name);
    headers.set("x-support-actor", email);
    const target = new URL(url.pathname.slice(PREFIX.length) || "/", PANEL);
    target.search = url.search;
    const bodyless = request.method === "GET" || request.method === "HEAD";
    const upstream = await env.upstreamFetch(new Request(target, {
      method: request.method, headers, signal: request.signal,
      ...(bodyless ? {} : { body: request.body, duplex: "half" }),
    }));
    const out = new Headers(upstream.headers);
    out.set("cache-control", "no-store");
    return new Response(upstream.body, { status: upstream.status, headers: out });
  },
};
