import { createServer } from "node:http";
import { isIP } from "node:net";
import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";
import { fileURLToPath } from "node:url";
import { parse, serialize } from "parse5";
import seismik from "../deploy/cloudflare-edge-router.js";
import waves from "../waves/edge/worker.js";

const HOSTS = new Set([
  "seismik.org", "www.seismik.org", "api.seismik.org", "auth.seismik.org",
  "admin.seismik.org", "devs.seismik.org", "group.seismik.org",
  "ifeltit.seismik.org", "liveahora.seismik.org", "waves.seismik.org",
]);
const BODYLESS = new Set(["GET", "HEAD"]);
const METHODS = new Set(["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]);
const HOP_HEADERS = [
  "connection", "keep-alive", "proxy-authenticate", "proxy-authorization",
  "te", "trailer", "transfer-encoding", "upgrade",
];
const STATIC_TYPES = {
  css: "text/css; charset=utf-8", html: "text/html; charset=utf-8",
  js: "text/javascript; charset=utf-8", json: "application/json",
  png: "image/png", webp: "image/webp", xml: "application/xml",
  txt: "text/plain; charset=utf-8",
};

function removeHopHeaders(headers) {
  for (const key of (headers.get("connection") || "").split(",")) {
    if (key.trim()) headers.delete(key.trim());
  }
  for (const key of HOP_HEADERS) headers.delete(key);
}

async function upstreamFetch(request) {
  const headers = new Headers(request.headers);
  removeHopHeaders(headers);
  headers.delete("host");
  headers.delete("accept-encoding");
  const upstream = await fetch(new Request(request, { headers, redirect: "manual" }));
  const output = new Headers(upstream.headers);
  removeHopHeaders(output);
  // fetch decodes compressed responses. Compression and lengths belong to the transport.
  if (output.has("content-encoding")) {
    output.delete("content-encoding");
    output.delete("content-length");
  }
  return new Response(upstream.body, { status: upstream.status, headers: output });
}

async function feltHTML(response, nonce) {
  const tree = parse(await response.text());
  const pending = [tree];
  while (pending.length) {
    const node = pending.pop();
    if (node.tagName === "script") {
      node.attrs = node.attrs.filter(attr => attr.name !== "nonce");
      node.attrs.push({ name: "nonce", value: nonce });
    }
    pending.push(...(node.childNodes || []));
    if (node.content) pending.push(node.content);
  }
  const headers = new Headers(response.headers);
  headers.delete("content-length");
  return new Response(serialize(tree), { status: response.status, headers });
}

const assets = {
  async fetch(request) {
    const name = new URL(request.url).pathname.slice(1);
    if (!/^[a-z0-9][a-z0-9.-]*$/i.test(name)) return new Response(null, { status: 404 });
    const type = STATIC_TYPES[name.split(".").at(-1)];
    if (!type) return new Response(null, { status: 404 });
    const file = fileURLToPath(new URL(`../waves/static/${name}`, import.meta.url));
    try {
      if (!(await stat(file)).isFile()) return new Response(null, { status: 404 });
    } catch (error) {
      if (error.code === "ENOENT") return new Response(null, { status: 404 });
      throw error;
    }
    return new Response(request.method === "HEAD" ? null : Readable.toWeb(createReadStream(file)), {
      headers: { "content-type": type },
    });
  },
};

function browserRequest(incoming, outgoing) {
  const method = incoming.method;
  const host = incoming.headers.host?.toLowerCase();
  if (!HOSTS.has(host)) return new Response(null, { status: 421 });
  if (!METHODS.has(method)) return new Response(null, { status: 405 });
  if (!incoming.url.startsWith("/")) return new Response(null, { status: 400 });
  const url = new URL(`https://${host}${incoming.url}`);
  if (url.hostname !== host) return new Response(null, { status: 400 });
  const headers = new Headers();
  for (const [name, values] of Object.entries(incoming.headersDistinct)) {
    // HTTP/2 cookie fields form one semicolon-delimited Cookie value in HTTP/1.
    if (name === "cookie") headers.set(name, values.join("; "));
    else for (const value of values) headers.append(name, value);
  }
  removeHopHeaders(headers);
  const clientIP = headers.get("X-Seismik-LB-Client-IP");
  for (const name of ["host", "forwarded", "x-forwarded-for", "x-forwarded-host",
    "x-forwarded-proto", "cf-connecting-ip", "x-seismik-lb-client-ip"]) {
    headers.delete(name);
  }
  if (isIP(clientIP || "")) headers.set("CF-Connecting-IP", clientIP);
  const controller = new AbortController();
  outgoing.once("close", () => {
    if (!outgoing.writableFinished) controller.abort();
  });
  return new Request(url, {
    method, headers, signal: controller.signal,
    ...(BODYLESS.has(method) ? {} : { body: Readable.toWeb(incoming), duplex: "half" }),
  });
}

async function send(response, outgoing, method) {
  const headers = new Headers(response.headers);
  const cookies = headers.getSetCookie();
  headers.delete("set-cookie");
  removeHopHeaders(headers);
  for (const [name, value] of headers) outgoing.setHeader(name, value);
  if (cookies.length) outgoing.setHeader("set-cookie", cookies);
  outgoing.writeHead(response.status);
  if (response.body && method !== "HEAD") await pipeline(Readable.fromWeb(response.body), outgoing);
  else outgoing.end();
}

export function server(secret) {
  if (!secret) throw new Error("EDGE_ORIGIN_SECRET is required");
  const env = { EDGE_ORIGIN_SECRET: secret, ASSETS: assets, rewriteFeltHTML: feltHTML, upstreamFetch };
  return createServer(async (incoming, outgoing) => {
    try {
      if (incoming.method === "GET" && incoming.url === "/health/gateway") {
        await send(Response.json({ status: "ok" }, { headers: { "cache-control": "no-store" } }), outgoing);
        return;
      }
      const request = browserRequest(incoming, outgoing);
      const result = request instanceof Response ? request
        : await (new URL(request.url).hostname === "waves.seismik.org" ? waves : seismik).fetch(request, env);
      await send(result, outgoing, incoming.method);
    } catch {
      if (outgoing.headersSent || outgoing.destroyed) outgoing.destroy();
      else await send(Response.json({ detail: "Service temporarily unavailable" }, { status: 503 }), outgoing);
    }
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  server(process.env.EDGE_ORIGIN_SECRET).listen(Number(process.env.PORT || 8080), "0.0.0.0");
}
