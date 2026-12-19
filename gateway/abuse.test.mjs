import test from "node:test";
import assert from "node:assert/strict";
import abuse, { ABUSE_HOSTS } from "./abuse.mjs";

test("solo reenvía las rutas conocidas y nunca las cookies", async () => {
  const seen = [];
  const env = { upstreamFetch: async (req) => { seen.push(req); return new Response("ok"); } };
  assert.ok(ABUSE_HOSTS.has("abuse.seismik.org"));
  const get = new Request("https://abuse.seismik.org/", { headers: { cookie: "sid=1" } });
  assert.equal((await abuse.fetch(get, env)).status, 200);
  assert.equal(seen[0].headers.get("cookie"), null);
  assert.equal(seen[0].url, "https://seismik-abuse-izkzxyaukq-ue.a.run.app/");
  assert.equal((await abuse.fetch(new Request("https://abuse.seismik.org/admin"), env)).status, 404);
  assert.equal((await abuse.fetch(new Request("https://abuse.seismik.org/api/chat"), env)).status, 405);
  const post = new Request("https://abuse.seismik.org/api/chat", { method: "POST", body: "{}", headers: { "content-type": "application/json" } });
  assert.equal((await abuse.fetch(post, env)).status, 200);
  assert.equal((await abuse.fetch(new Request("https://abuse.seismik.org/favicon.ico"), env)).status, 200);
  assert.equal((await abuse.fetch(new Request("https://abuse.seismik.org/assets/seismik_logo.webp"), env)).status, 200);
  assert.equal((await abuse.fetch(new Request("https://abuse.seismik.org/assets/../x"), env)).status, 404);
  assert.equal(seen.length, 4);
});
