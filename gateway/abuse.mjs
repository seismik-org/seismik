// abuse.seismik.org: buzón de reportes de abuso (Cloud Run privado, `seismik-abuse`).
// El gateway solo reenvía las rutas conocidas y nunca pasa cookies al servicio.
export const ABUSE_HOSTS = new Set(["abuse.seismik.org"]);
const ORIGIN = "https://seismik-abuse-izkzxyaukq-ue.a.run.app";
const ROUTES = new Map([
  ["/", ["GET", "HEAD"]], ["/app.js", ["GET", "HEAD"]], ["/style.css", ["GET", "HEAD"]],
  ["/api/chat", ["POST"]], ["/api/case", ["POST"]], ["/favicon.ico", ["GET", "HEAD"]],
  ["/assets/favicon-16.png", ["GET", "HEAD"]], ["/assets/favicon-32.png", ["GET", "HEAD"]],
  ["/assets/apple-touch-icon.png", ["GET", "HEAD"]], ["/assets/seismik_logo.webp", ["GET", "HEAD"]],
]);

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const methods = ROUTES.get(url.pathname);
    if (!methods) return new Response(null, { status: 404 });
    if (!methods.includes(request.method)) return new Response(null, { status: 405, headers: { Allow: methods.join(", ") } });
    const headers = new Headers(request.headers);
    headers.delete("cookie");
    const body = request.method === "POST" ? request.body : undefined;
    return env.upstreamFetch(new Request(new URL(url.pathname + url.search, ORIGIN), {
      method: request.method, headers, signal: request.signal, ...(body ? { body, duplex: "half" } : {}),
    }));
  },
};
