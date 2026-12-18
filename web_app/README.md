# Jugaar in a browser

Live: https://jugaar-app.jebkharch-bot.workers.dev (Cloudflare Worker `jugaar-app`).

The screens are the phone app's own code. `tool/build.mjs` copies `../lib` into `lib/shared`
(not in git) and swaps only what a browser cannot run. Never edit `lib/shared`: change `../lib`
and build again. If a swap no longer fits the phone code, the build stops and says where.

| Part | Phone | Browser |
|---|---|---|
| Data | SQLite file | SQLite in the browser's storage |
| Reminders | Android notifications | Banner + browser notification, only while the page is open |
| Jebby | App sends the token | `server.js` adds the token, so it is not in the page |
| Wording | "this phone" | "this browser" |

    flutter pub get
    node tool/build.mjs                                  # builds build/web
    node --test server.test.js
    ../worker/node_modules/.bin/wrangler dev             # try it locally (Jebby answers offline)
    ../worker/node_modules/.bin/wrangler deploy          # publish

Secret (already set): `wrangler secret put APP_TOKEN`, the same value as the bot Worker's.
`web/sqlite3.wasm` and `web/sqflite_sw.js` come from `dart run sqflite_common_ffi_web:setup`.
