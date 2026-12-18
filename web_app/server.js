// Serves the web app. Passes chat to the bot Worker and emoji fonts from Google,
// so the page itself holds no token and talks to no font server.
const FONT = /^\/fonts\/([a-z0-9]+\/v\d+\/[\w.-]+\.(?:woff2|ttf|otf))$/i;

export default {
  async fetch(req, env) {
    const { pathname, origin } = new URL(req.url);
    if (pathname === "/chat") {
      // Other websites must not use our bot through their visitors.
      if (req.headers.get("origin") !== origin) return new Response("forbidden", { status: 403 });
      const headers = new Headers(req.headers);
      headers.set("x-jeb-token", env.APP_TOKEN);
      return env.BOT.fetch(new Request(req, { headers }));
    }
    const font = req.method === "GET" && pathname.match(FONT);
    if (font) {
      const res = await fetch(`https://fonts.gstatic.com/s/${font[1]}`, { cf: { cacheEverything: true, cacheTtl: 2592000 } });
      if (!res.ok) return new Response("not found", { status: 404 });
      return new Response(res.body, {
        headers: {
          "content-type": res.headers.get("content-type") ?? "font/woff2",
          "cache-control": "public, max-age=31536000, immutable",
        },
      });
    }
    return env.ASSETS.fetch(req);
  },
};
