const ORIGIN = "https://seismik-support-izkzxyaukq-ue.a.run.app";
const ALLOWED_ORIGINS = new Set(["https://seismik.org", "https://www.seismik.org"]);
const ROUTES = new Map([
  ["/v1/support/chat", ["POST", "OPTIONS"]],
  ["/v1/support/verify/start", ["POST", "OPTIONS"]],
  ["/v1/support/verify/confirm", ["POST", "OPTIONS"]],
]);

function cors(headers, origin) {
  if (!ALLOWED_ORIGINS.has(origin)) return headers;
  headers.set("Access-Control-Allow-Origin", origin);
  headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  headers.set("Access-Control-Allow-Headers", "Content-Type");
  headers.set("Access-Control-Max-Age", "600");
  headers.append("Vary", "Origin");
  return headers;
}

export function isSupport(hostname, pathname) {
  return hostname === "api.seismik.org" && pathname.startsWith("/v1/support/");
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const origin = request.headers.get("origin") || "";
    const methods = ROUTES.get(url.pathname);
    if (!methods) return new Response(null, { status: 404 });
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(new Headers(), origin) });
    if (!methods.includes(request.method)) {
      return new Response(null, { status: 405, headers: cors(new Headers({ Allow: methods.join(", ") }), origin) });
    }
    if (origin && !ALLOWED_ORIGINS.has(origin)) return new Response(null, { status: 403 });
    const headers = new Headers(request.headers);
    headers.delete("cookie");
    const upstream = await env.upstreamFetch(new Request(new URL(url.pathname, ORIGIN), {
      method: "POST", headers, signal: request.signal, body: request.body, duplex: "half",
    }));
    const out = new Headers(upstream.headers);
    cors(out, origin);
    return new Response(upstream.body, { status: upstream.status, headers: out });
  },
};
