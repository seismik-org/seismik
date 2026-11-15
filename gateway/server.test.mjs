import assert from "node:assert/strict";
import { request } from "node:http";
import { once } from "node:events";
import { test } from "node:test";
import { server } from "./server.mjs";

function get(port, host, path, headers = {}) {
  return new Promise((resolve, reject) => {
    request({ port, path, headers: { host, ...headers } }, response => {
      let body = "";
      response.setEncoding("utf8");
      response.on("data", data => { body += data; });
      response.on("end", () => resolve({ status: response.statusCode, headers: response.headers, body }));
      response.on("error", reject);
    }).on("error", reject).end();
  });
}

test("Cloud Run adapter preserves host routing, redirects and upstream access", async t => {
  const seen = [];
  t.mock.method(globalThis, "fetch", async upstream => {
    seen.push(upstream);
    if (upstream.url.endsWith("/ifeltit.html")) {
      return new Response("<!doctype html><script>window.works = true;</script>",
        { headers: { "Content-Type": "text/html" } });
    }
    if (upstream.url.includes("/v1/oauth/start")) {
      return new Response(null, { status: 303, headers: [
        ["Location", "https://accounts.google.com/"],
        ["Set-Cookie", "first=one; Path=/; Secure"],
        ["Set-Cookie", "second=two; Path=/; Secure"],
      ] });
    }
    return new Response("upstream");
  });

  const listener = server("test-origin-secret").listen(0);
  await once(listener, "listening");
  t.after(() => listener.close());
  const { port } = listener.address();

  assert.equal((await get(port, "elsewhere.example", "/")).status, 421);
  const wave = await get(port, "waves.seismik.org", "/");
  assert.match(wave.body, /<title>Waves/);
  assert.equal(seen.length, 0);

  await get(port, "admin.seismik.org", "/v1/admin/auth/status", {
    "X-Seismik-Origin-Auth": "client-supplied",
    "X-Seismik-Admin-Host": "client-supplied",
    "CF-Connecting-IP": "203.0.113.10",
    "X-Seismik-LB-Client-IP": "198.51.100.5",
  });
  let upstream = seen.at(-1);
  assert.match(upstream.url, /^https:\/\/seismik-api-.*\/v1\/admin\/auth\/status$/);
  assert.equal(upstream.headers.get("X-Seismik-Origin-Auth"), "test-origin-secret");
  assert.equal(upstream.headers.get("X-Seismik-Admin-Host"), "admin.seismik.org");
  assert.equal(upstream.headers.get("X-Seismik-Client-IP"), "198.51.100.5");
  assert.equal(upstream.headers.get("host"), null);

  const oauth = await get(port, "auth.seismik.org", "/v1/oauth/start");
  assert.equal(seen.at(-1).redirect, "manual");
  assert.equal(oauth.status, 303);
  assert.equal(oauth.headers.location, "https://accounts.google.com/");
  assert.equal(oauth.headers["set-cookie"].length, 2);

  await get(port, "seismik.org", "//unexpected.example/some-path");
  upstream = seen.at(-1);
  assert.match(upstream.url, /^https:\/\/seismik-web-/);
  assert.equal(upstream.headers.get("X-Seismik-Origin-Auth"), null);

  const felt = await get(port, "ifeltit.seismik.org", "/");
  const nonce = /'nonce-([a-f0-9]+)'/.exec(felt.headers["content-security-policy"])[1];
  assert.match(felt.body, new RegExp(`<script nonce="${nonce}">`));
});
