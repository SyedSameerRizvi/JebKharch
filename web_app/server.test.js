import assert from "node:assert/strict";
import { test } from "node:test";
import server from "./server.js";

const site = "https://jugaar.test";
const env = {
  APP_TOKEN: "secret",
  BOT: { fetch: async (r) => new Response(r.headers.get("x-jeb-token") + (await r.text())) },
  ASSETS: { fetch: async () => new Response("file") },
};
const chat = (origin) => server.fetch(
  new Request(`${site}/chat`, { method: "POST", body: "hi", headers: { origin, "x-jeb-token": "mine" } }), env);

test("chat adds the token and only works from our own page", async () => {
  assert.equal(await (await chat(site)).text(), "secrethi");
  assert.equal((await chat("https://evil.test")).status, 403);
});

test("only font files are fetched from Google", async () => {
  const asked = [];
  const real = globalThis.fetch;
  globalThis.fetch = async (url) => (asked.push(url), new Response("f"));
  try {
    await server.fetch(new Request(`${site}/fonts/notocoloremoji/v32/a-b.0.woff2`), env);
    assert.equal(await (await server.fetch(new Request(`${site}/fonts/../../x`), env)).text(), "file");
    assert.equal(await (await server.fetch(new Request(`${site}/fonts/a/v1/x.html`), env)).text(), "file");
  } finally {
    globalThis.fetch = real;
  }
  assert.deepEqual(asked, ["https://fonts.gstatic.com/s/notocoloremoji/v32/a-b.0.woff2"]);
});
