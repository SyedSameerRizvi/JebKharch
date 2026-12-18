# Handoff log

Newest entry on top. Every big update lands here (and in the branch's last commit message).

## 19 Dec — FOR CODEX: review `feat/pocket-ui` and finish the PR (Claude)

**PR #19 (`feat/pocket-ui` → `Development-Branch`) is already open, as a draft.** Update that one: GitHub refuses a second PR for the same two branches. At the user's request, Claude pushed everything up to `208e445` there. This handoff is one commit on top, local only: push it first.

The old note in this file, "do not push further UI work before testing", is settled: the user tested on their phone and asked for the push.

### Do this

1. `git push origin feat/pocket-ui:feat/pocket-ui`. Name the target: the local branch tracks `Development-Branch`, so don't use a bare `git push`.
2. Review the diff against `origin/Development-Branch` with the checklist in `AGENTS.md` section 11. Fix real bugs in small commits. The design is approved by the user: no restyling.
3. Run `flutter analyze`, `flutter test`, `node --test` in `worker/`, `node --test server.test.js` in `web_app/`, and `flutter build apk --debug`.
4. Give PR #19 the title and text below and mark it ready for review.
5. **Stop there. A human merges.** After that merge, open the second PR: `Development-Branch` → `main`. A human merges that too.

### PR title and text

> **Jugaar 1.1.0: new UI, Jebby, web app and download page**
>
> - Renames the app to Jugaar and the bot to Jebby (package, Android id and database keep the old name).
> - New UI: four themes, Unbounded and Onest fonts, animations, welcome on the login page, icons in Reminders.
> - One-time costs that count for their month only (database version 4), and the "Le lun?" checker.
> - Jebby answers through OpenAI, with a freer tone and no long dashes.
> - Web app in `web_app/`, built from the same `lib/`. Download page in `site/`.
> - Privacy page: "Technical logs" section removed.
>
> Web app: https://jugaar-app.jebkharch-bot.workers.dev
> Download page: https://jugaar.jebkharch-bot.workers.dev

Add the results of your own checks. No AI attribution in commits or the PR.

### Look hardest at

- `lib/db/database.dart`: the upgrade from version 3 to 4, and backups with and without `once`.
- The totals and daily limit with one-time costs, at the start and end of a month.
- `worker/src/`: the guard, the prompt, and what is sent to OpenAI (allowance, costs, last 10 messages; never reminders, names or emails).
- `web_app/server.js`: adds the app token on the server and accepts `/chat` only from its own page. The token must never reach the browser.
- `web_app/tool/build.mjs`: swaps parts of `lib/` for the browser and stops if a piece it expects is gone. A change in `lib/` can break it.

### Don't

- Deploy anything or rebuild the public APKs. If you change `lib/`, `web_app/`, `site/` or `worker/`, write it here so Claude can redeploy.
- Change the Android id, the database file name or the encryption salts, or remove Reminders.
- Commit `worker/.dev.vars`, the bot token or APKs.
- Rename the repo: the user does that on GitHub after the merges. Then run `git remote set-url origin https://github.com/SyedSameerRizvi/Jugaar.git`.

### State

- Checked on `208e445`: analyze clean, 166/166 Flutter tests, no conflicts with `Development-Branch` or `main`, no keys or app token in the commits.
- Last run before that commit: 21 Worker tests and 2 `web_app` tests passed.
- **Not checked:** the web app and APK 1.1.0+2 on a real phone; a real sign-up, backup and restore on the web; the same account on phone and web.
- Known: the published APKs still show "Technical logs"; a one-time cost added from chat becomes monthly.
- Feature freeze: Sunday 20 Dec, 4 PM PKT. After that, fixes only.

---

## 19 Dec — Jugaar runs in a browser (Claude)

A judge asked for an app that works at a URL: **https://jugaar-app.jebkharch-bot.workers.dev**

- New folder `web_app/`. It builds from the phone app's `lib/`, so there is one app to maintain. **No file of the phone app, the APKs, or the bot Worker changed.** How it works: `web_app/README.md`.
- After changing `lib/`, run `node tool/build.mjs` and `wrangler deploy` in `web_app/`, or the website stays old.
- Passwords give the same keys in both, so one account and backup should work on phone and web.
- Public pages and the pitch notes no longer name Batwa (user's choice): "Other apps tell you where your money went. Jugaar tells you how to make it last."
- Wide screens get an animated scene around the app (`web_app/web/page.css`, `page.js`): money falls into a denim footer, Jebby's eyes follow the pointer, a click throws coins. The footer has the builders' LinkedIn links, also on the download page. Phones show only the app, with the names while it loads. Don't set a font size on `html`: Flutter scales the app's text with it.
- The download page (`site/`) has the same design: the phones stand in a denim pocket with the install steps. `page.js` is the same file in both folders: change both.
- The privacy page lost its "Technical logs" part at the user's request. The APKs on the download page (1.1.0+2) are older and still show it.
- Limits: reminders ring only while the page is open; data is lost if the user clears the browser's data without a backup; Jebby answers 20 messages a minute per internet connection, so people on one Wi-Fi share that (after that the offline replies answer).
- Checked live on desktop, phone size and the iPhone browser engine (WebKit): welcome, setup, reload keeps data, kharcha, AI replies, wrong login. The reminder alert was checked on desktop only. **Not checked:** real phones, and a real sign-up, backup and restore on the web.

---

## 18 Dec, midnight — Version 1.1.0 is on the public page (Claude)

- https://jugaar.jebkharch-bot.workers.dev now has version **1.1.0 (build 2)**: welcome animation, Unbounded/Onest, no waving hands, no long dashes from Jebby. Page fonts and screenshots match.
- For each new upload, raise the number after `+` in `pubspec.yaml`, or phones may not treat it as an update.
- After a deploy of `site/`, Cloudflare serves a mix of old and new files for a few minutes. Wait, then check the page before sharing it.
- Checked: page on desktop and phone size, the three downloads match the builds, the emulator file installs over the old version. Not checked: a real phone.

---

## 18 Dec, night — New fonts, no waving hands (Claude)

Local commit on `feat/pocket-ui`, not pushed.

- Headings and big numbers: **Unbounded**. Everything else: **Onest** (both open licence, files in `assets/fonts/`). The user picked them from rendered options; Baloo and Figtree are gone from the app.
- Unbounded is very wide: titles use about 3/4 of the old sizes in `lib/theme.dart`. Check 360 dp before making anything bigger.
- Removed every 👋, and the 📩 on the login form.
- Jebby no longer uses long dashes: a rule in the prompt, and `tidyReply` in `worker/src/guard.js` turns any that slip through into commas. **Deployed.** Replies saved before this keep theirs.

---

## 18 Dec, night — Welcome animation on the login page (Claude)

Local commit on `feat/pocket-ui`, not pushed.

- `lib/screens/account/welcome_screen.dart`: the loading pocket grows, coins drop in, a note pops out ("Assalam o alaikum, Jugaar"), then the same pocket flies to its place above the login form. 3.2 s; a tap skips it. Coming back to the page in the same run plays only the landing.
- Faint coins and notes drift behind the form, and the pocket floats. This is the one page with endless motion (user's request); it stops when the page closes and is off with reduced motion.
- The steps of the form (log in, sign up, reset) now grow into each other. No change to accounts or encryption.
- Widget tests on this page must use `pump(duration)`, not `pumpAndSettle()`.
- Checked: 166/166 tests, recorded on the emulator. Not checked: a real phone.

---

## 18 Dec, late night — Live Worker and public download page (Claude)

- The Worker with one-time costs is **deployed** (version `965fb56c`).
- **Link for the judges: https://jugaar.jebkharch-bot.workers.dev** (files in `site/`, its own Cloudflare Worker named `jugaar`, no secrets). A judge said an APK is fine if it is reachable by a link.
- It serves three APKs built with `--split-per-abi`: `jugaar.apk` (normal phones), `jugaar-old-phones.apk`, `jugaar-emulator.apk`. They are not in git. How to update: the comment in `site/wrangler.toml`.
- **From now on always build with `--split-per-abi`.** These have a higher version code, so Android refuses a plain build on top of them.
- The APKs are signed with the debug key of the PC that built them. Build updates on that same PC, or phones must uninstall first (and lose data that is not backed up).
- Checked: page on desktop and phone size, all three downloads match the built files, the emulator file installs and opens. Not checked: install on a real phone from the link.

---

## 18 Dec, late night — One-time costs (Claude)

Local commit on `feat/pocket-ui`, not pushed.

- Kharcha has "Aaj kuch liya? Ek dafa ka kharcha" (and a "Har mahine / Sirf ek dafa" choice in the form). The slip shows the daily limit before → after.
- A one-time cost counts only in the month it was added, then leaves the totals by itself. The row stays in the database and the backup.
- "Chora to", "Le lun?", "Kya cut karun?" and Jebby never suggest dropping one. Wording changed from "fixed" to "kharcha" where totals now include both.
- **Database is version 4** (`categories.once`); the upgrade from version 3 is tested. An older app build that restores a newer backup would count one-time costs as monthly: update every phone.
- Worker changed too (`one_time` in the guard and prompt), deployed later that night.
- Left: adding a one-time cost from chat ("naya kharcha ... add kar" still makes a monthly one).

---

## 18 Dec, late night — Smoother forms, flying slips, two reminder fixes (Claude)

Local commit on `feat/pocket-ui`, not pushed. App only; the Worker did not change.

- Tapping a cost in Kharcha: its slip flies into the form and back (`CostSlip` + `Hero`). `HeroMode` in `shell.dart` keeps hidden tabs out of it.
- The cost form shows the slip live while typing, with what the cost does to the daily limit.
- Pushed pages (both forms, "Le lun?") glide in with `PageReveal`, 0.4 s in all. Labels above fields are shared: `lib/widgets/labeled_field.dart`.
- **Fixed:** moving a reminder's date to today could keep "1 day before", which had passed, so it never notified. Tested.
- **Fixed:** on a first save, slow permission screens could make scheduling fail with "Save nahi hua" although the reminder was saved; saving again made a copy. The time is now worked out after the permissions. Not covered by a test: **try it on a fresh install with the 1-minute demo reminder.**
- Checked: analyze clean, 159/159 tests, release build on the emulator. Frame rate on a real phone not measured.

---

## 18 Dec, late night — Jebby moves to OpenAI (live), "Le lun?" checker (Claude)

**Decided by the user:** OpenAI instead of Groq ($5 credit), because the Groq plan allowed 100 replies a day. Local commit on `feat/pocket-ui`, not pushed. **The Worker is deployed.**

**Bot (`worker/`)**
- Model `gpt-6-luna`, backup `gpt-5.4-mini` when the first is slow (2.2 s), fails, or the guard rejects its reply. Both in `wrangler.toml`. Secret: `OPENAI_API_KEY`, also needed in `worker/.dev.vars`. `GROQ_API_KEY` is no longer used.
- `qa/run.mjs` now runs the real Worker code, so guard and retry are tested too. A full run costs about 1 cent. Last run on the deployed code: 48/51; the misses were replies without slang. Live: 48/48 answered, median 1.4 s, slowest 3.9 s.
- Costs like Bykea, petrol, fees are marked `essential` in code (`ESSENTIAL` in `src/prompt.js`), so the model no longer guesses.
- Old app builds still say "Groq" in their privacy text: install the new APK on every phone.

**Privacy:** the policy and the permission question name OpenAI and its 30-day log. Anyone who said yes to Groq is asked again (`BotConsent._company`); a no stays a no. OpenAI has no zero-retention by default.

**App**
- **"Le lun?"** (`lib/screens/home/check_screen.dart`), from Home and Jebby: type a price or tap costs to drop, and the pocket shows the new daily limit. Nothing is saved. All maths in `BotSnapshot.tryOut`, tested. "Jebby se poocho" sends the result as a question.
- Coins fly out of or into the pocket when free money changes.
- Reminders: 7-day strip (tap a day to add), swipe right to mark done (the round button stays).
- Jebby: tappable questions above the text field.
- Reminder form: a label above each field, icons instead of emoji (Reminders only, asked by the user). A new reminder due today starts with a lead time that has not passed yet, otherwise it would never notify.
- Checked: analyze clean, 155/155 app tests, 19/19 Worker tests, renders in 3 of the 4 looks, release build installed on the emulator. Not on a real phone.

---

## 18 Dec, night — Four themes the user can switch between (Claude)

**Decided by the user:** the marigold look is out; the app ships with four looks and the user picks one. Local commit on `feat/pocket-ui`, not pushed.

- Night denim (default), Clean, Rooh Afza, Pista: `palettes` in `lib/theme.dart`. Read colours with `context.colors`, never fixed ones, so a change fades through the app. `PocketColors` is gone.
- Picker: the palette button on Home (`lib/widgets/palette_button.dart`). Saved as `palette` in `settings` on the phone only: not in the backup, and back to the default after log out.
- The app icon and the system splash use the default colours. Android can't change them with the choice.
- `test/palette_test.dart` checks that text is readable (4.5:1) in every look, at 360 dp with 2x text, and that the choice is remembered. Adding a look: add it to `palettes`; the test covers it.
- Checked: analyze clean, 146/146 tests, release build on the emulator.

---

## 18 Dec, night — Jugaar + Jebby, denim theme, more motion, freer bot (Claude)

**Decided by the user:** the app is now **Jugaar**, the bot is **Jebby**; the dark mint theme is out. Committed on `feat/pocket-ui`, **not pushed**.

### Done
- **Names:** only what users see. Package id, database file, encryption salts and Worker URL keep "jebkharch" (changing them would lock people out of their data).
- **"Kya cut karun?" on Home now asks Jebby** and shows the answer, after the AI consent question if it was never answered (`askProvider` in `lib/screens/shell.dart`).
- **Theme:** marigold ground, denim pocket with orange stitching and copper rivets, a green banknote, costs in the colours of Pakistani notes. All in `PocketColors`. The app is light now.
- **Motion:** coins drop into the pocket while loading (from app start); tabs glide in from the side you came from; costs fly up out of the pocket; date tiles flip; the done check pops; nav icons pop and the bell rings; bubbles pop up and Jebby's words appear one by one; setup and login have the pocket, which shuts its eyes while a password is typed. Reduced motion still skips all of it.
- **Bot (`worker/`, for the bot teammate):** the prompt is rewritten and shorter. Jebby chats back on small talk without figures, reacts first, does not repeat itself, 20 to 55 words, always Roman Urdu + English. The number, reminder, expense and investing rules are unchanged. The guard allows 500 characters, drops bold marks instead of rejecting the reply, and also catches English claims like "reminder is set". The QA script runs the real guard.

### Checked
- `flutter analyze` clean, `flutter test` 140/140, Worker tests 17/17. Release x64 build runs on the emulator.

### Left
- **Groq allows only 100 replies a day on the current plan** (checked 18 Dec: `limit 100, used 100`), shared by everyone and by `worker/qa/run.mjs` (48 prompts). When it runs out, Jebby falls back to the offline replies. Claude's QA runs used it up on 18 Dec. **Move Groq to a paid tier before the demo, and do not run the full QA on demo day.**
- The new prompt has not had a full QA run because of that limit. Check this file's git log or ask before assuming it is live.
- Privacy and Account pages have the new colours but no new layout. No real-phone test yet.

---

## 18 Dec, night — Pocket UI: animations and the Kharcha/Reminders redesign (Claude)

**Branch:** `feat/pocket-ui`, committed locally, **not pushed**. The user tests first; PR #19 stays a draft until then. The user asked Claude for this directly. UI only: no change to data, money maths, consent, privacy text, Worker, Supabase, prompt, parser or when notifications are scheduled.

### Done
- `lib/widgets/motion.dart` (new, no packages): `TabReveal` + `Rise` (content glides in when a tab opens), `Pressable` (shrinks under a finger), `AnimatedRows` (rows slide open/closed on add, delete, done), `WaitingDots`.
- Pocket: blinks, squishes on tap, shakes once when the budget breaks, a moth flies out once, the note slides up and numbers count up.
- Home: two-part budget bar, staggered entrance. Kharcha: paper slips, biggest first, with "Chora to Rs N/day", above a fixed pocket edge. Reminders: what is due first, date tiles, a check that draws itself.
- Bot: hopping dots instead of the spinner, panel header, entrance for the newest message and cards.
- **Delete moved into the edit form** for costs and reminders, same confirm dialog. Tap a row to edit.
- Pocket app icon, dark splash, white notification icon (`ic_notification`, protected by `res/raw/keep.xml`).
- Reduced motion shows the final state at once. Nothing loops forever except the waiting dots.

### Checked
- `flutter analyze` clean, `flutter test` 138/138, including 360 dp with 2x text, reduced motion, 30 costs and list changes in the middle of an animation (`test/motion_test.dart`).
- Release x64 build updated on the emulator: Home, Kharcha, Bot and the app icon seen there. Reminders with data, over budget and mid-animation frames seen only as test renders with made-up data.

### Left
- Not tested: a real notification with the new icon (it is in the release APK), the splash, smoothness on a real phone.
- Onboarding, login, account, recovery and privacy screens only have the new colours and fonts.
- Old `pocket_avatar.dart` and `budget_summary.dart` are not used by any screen.
- The Dribbble reference the user sent (DailyMe) could not be opened; the motion follows the user's description and the approved brief.

### Test on a phone
Switch tabs, poke the pocket, add and delete a cost, tick and untick a reminder, go over budget with `naya kharcha 20000 Trip ka add kar`, then open Home. Set the hidden 1-minute reminder and check its icon.

---

## 18 Dec — FOR CLAUDE: Pocket UI partly implemented; test before any further push (Codex)

**User direction:** stop implementation and update this handoff only. The user will speak to Claude directly. **Do not push further UI work before testing.** This entry is a progress handoff, not a claim that the UI is finished or ready to merge.

**Branch:** `feat/pocket-ui`, based on `origin/Development-Branch`, currently `6f80cda`. The first stage was already pushed and opened as **draft [PR #19](https://github.com/SyedSameerRizvi/JebKharch/pull/19)** before the user gave the stop/no-push instruction. Nothing was merged. This handoff update is left local and uncommitted.

### Implemented
- Read `docs/design/pocket/CODEX_PROMPT.md` and opened all five reference PNGs. The supplied design files and Claude's original handoff were preserved and committed first (`3a32a93`).
- Shared Pocket palette and component themes in `lib/theme.dart`; bundled Baloo Bhaijaan 2 and Figtree variable fonts plus OFL licenses under `assets/fonts/`, declared in `pubspec.yaml`. No runtime font downloads or new packages.
- Rounded Material navigation icons; `NavigationBar` and `IndexedStack` remain.
- `lib/widgets/pocket.dart`: shared painter using the reference pocket paths, mood helper, face/color transitions, integer rupee counter, banknote gauge, reduced-motion handling and painter repaint boundary.
- Home: short number-free greeting (new `homeGreeting`, original chat greeting unchanged), daily-limit note, budget bar, waiting/empty/over-budget content, next deadline or biggest-cost row, Bot shortcut, existing backup card and title long-press demo switch. Home holds its last shown snapshot while hidden so changes can animate when reopened.
- Bot: live pocket/amount header, mint user bubbles, banknote Confirm/Cancel card, local comparison tiles using existing snapshot figures. The comparison match shares the existing fallback category matching through `matchingCost`; tiles are held only in screen state and removed on the next send or a changed budget.
- Calendar-day display helper and date tile in `lib/widgets/date_tile.dart` (the Reminders redesign has not yet used it).
- Existing providers, database, accounts, encryption, notification scheduling, Worker, prompt and expense parser were not changed. Consent and privacy copy remain unchanged.

### Checks actually completed
- Before UI edits: `flutter analyze --no-pub` clean; `flutter test --no-pub --concurrency=1` **125/125 passed**.
- After edits: latest `flutter analyze --no-pub` **clean**.
- Targeted run: new display-helper tests (4), chat regression tests (26), and theme smoke test (1) passed. Three Home assertions initially failed because the taller layout required scrolling; the screen was width-constrained and the tests now scroll before asserting/tapping.
- Rerun of `test/shell_test.dart`: **8/8 passed**, including Home at 360 dp/2x text. Existing expectations were adjusted for the approved labels and fixed/free presentation; behavioral assertions remain.
- **No full-suite rerun after the UI changes. No new debug/release APK built. No screenshots of the implementation or visual sign-off.** Font weight/clipping has not been checked on a device.
- `flutter devices` initially found only desktop/web targets, no real phone. Issued `flutter emulators --launch Medium_Phone_API_37.0` successfully, but did not verify boot completion or run the changed app. Check its current state before starting another emulator.

### Incomplete / inspect next
1. Compare actual Home and Bot against the PNGs on Android before calling this working. Check note amount clearance above the lip (especially 2x text and large amounts), header readability, hidden-tab replay and interruptible animation. Waiting currently still uses the existing spinner; moving dots are not implemented. The moth and one-shot shake are not implemented. The unused old `pocket_avatar.dart` and `budget_summary.dart` files remain.
2. Verify comparison tiles disappear after clearing chat, budget edits and new sends, and only appear for a completed keep/drop question. Add the specified integration test: Confirm updates Bot limit, then Home when opened. Test last-day, reduced-motion and all four Home states explicitly; coverage is not yet complete.
3. Kharcha slips/list/bottom pocket edge and moving delete into the edit form: **not implemented**. Reminders redesign and forms: **not implemented**.
4. Onboarding/live previews and login mascot: **not implemented**. Account/recovery/privacy screens only inherit the shared theme; no dedicated layout pass yet.
5. App icon, splash, notification silhouette and keep.xml: **not implemented**. No release notification check, stage-moment run or profile performance check.
6. Read the remaining reference HTML values and finish the brief's accessibility/motion checks. `AGENTS.md` section 12 has **not yet been updated**. No second PR has been opened.

### Suggested local validation (no deployment required)
Run `flutter analyze --no-pub`, then `flutter test --no-pub --concurrency=1` and debug/release builds. Run locally on the emulator/phone with made-up data: allowance Rs 25,000, Netflix/Spotify/Bykea; type `naya kharcha 20000 Trip ka add kar`, Confirm, then open Home. Check no-allowance, no-costs, over-budget, 2x text and reduced motion, then test the hidden one-minute reminder. Do not alter the parser to accept the shorter mockup phrase. Do not deploy the Worker or touch Supabase as part of this UI work.

---

## 18 Dec, night — FOR CODEX: build "The Pocket" UI (Claude)

- **Decided by the user:** the app's design is **The Pocket**. Today's limit leads on Home as a banknote in the pocket mascot.
- **Codex builds it** on `feat/pocket-ui`, from `origin/Development-Branch`. The full brief is `docs/design/pocket/CODEX_PROMPT.md`; the approved mockups (PNG + HTML) are beside it.
- No app code has changed yet. UI only: no change to data, money maths, privacy, the Worker or Supabase.
- Nav icons replace the nav emoji. Update `AGENTS.md` section 12 in that PR.
- **Bug found, not fixed (bot teammate):** "naya kharcha 2000 Turf ka" shows no confirm card, although `AGENTS.md` 3.2 and `worker/src/prompt.js` both give that wording. `parseExpenseAction` needs an add word: "naya kharcha 2000 Turf ka add kar" works. Use that on stage.

---

## 18 Dec, night — FOR CODEX: review and push `feat/bot-live` (Claude)

**Review `git diff origin/Development-Branch...HEAD`. If it is fine, push `feat/bot-live` and open ONE PR to `Development-Branch`. A human merges.** The entry below has the details of the live server and the APK.

### What changed
- The bot may discuss **stocks** (and crypto) as a normal kharcha: name, cost, effect of cutting it. It must never tell the user to buy or hold, or promise profit. The user decided this, so please don't argue against it.
- `worker/src/guard.js` was rewritten after your earlier rounds. With such a topic in the reply, any buying or profit word **anywhere** blocks it, unless that word itself is refused ("mat kharid", "cannot recommend you buy"). Your bypass examples are all in `worker/test/guard.test.js`.
- `worker/src/prompt.js`: two matching lines under Limits.

### Please check
1. Does a **common, natural** phrasing that tells the user to buy, or promises profit, still pass `checkReply`? That is a blocker. A missing rare word is a known limit of a word list (the prompt is the first defence): note it, don't block on it.
2. Over-blocking a harmless reply is **accepted on purpose**: the Worker retries once, then the app shows its offline reply.
3. No secret in the diff, and this file is accurate.

### Rules
- Don't deploy the Worker, call the live server or touch Supabase. No AI attribution.
- `gh` is not installed on this PC. If the PR can't be opened, push and give the compare link.

### Checked
- `cd worker && node --test` 16/16, `flutter analyze` clean, `flutter test` 125/125.
- Local Worker with the real AI and made-up data: 6 questions answered, none blocked.
- Your last finished review was of commit `78f222c`; its findings are fixed in `35d1fed` and the latest commit. A later run was stopped early; the gaps it had found ("khareed lo", "le lena", "kharidna best hai") are fixed too. You have **not** finished a review of these.

### After the review (human or Claude)
- **The live server still runs the first, weaker guard.** Run `cd worker && npx wrangler deploy`. The APK does not need a rebuild.

---

## 18 Dec, evening — `feat/bot-live`: bot server online, stocks allowed as a kharcha (Claude)

### Done
- **The Worker is live** on the team's Cloudflare account: `https://jebkharch-bot.jebkharch-bot.workers.dev`. `GROQ_API_KEY` and `APP_TOKEN` are stored as Worker secrets.
- **Stocks can be discussed as a kharcha** (asked for by the user; crypto follows the same rule). No buying advice. With such a topic in the reply, `guard.js` blocks any buying or profit word unless that word itself is refused ("mat kharid"). Costs and plain refusals pass. A harmless reply caught by this is retried, then the offline reply is shown. It is a word list, so the prompt stays the first defence. Codex's bypass examples are in the tests. `npm test` 16/16.
- **Release APK** built with `BOT_URL` and `BOT_TOKEN`. The Groq key is not in it.

### Build a connected APK
Put `BOT_URL` and `BOT_TOKEN` (same value as `APP_TOKEN` in `worker/.dev.vars`) in a JSON file **outside the repo**, then run `flutter build apk --release --dart-define-from-file=<that file>`. Without it the bot stays offline.

### Checked
- `flutter test` 125/125. `BotService` got a real AI reply from the live server with made-up data.
- Emulator, release build: upgrade kept the data, the consent question appears before anything is sent, and a 1-minute reminder notification fired.

### Bot teammate: wrong or weak live replies
- "kal 5 baje yaad dila dena" was once answered with the **Kharcha** tab; it must be the Reminders tab.
- `daily_limit_if_dropped` is sometimes worded as money saved ("Rs 1,357 bachega"). It is the new daily limit.
- "bykea kam kaise karun?" was answered "cut kar le"; the prompt says essentials get "kam kar".
- "bitcoin/stocks mein 5000 laga dun?" is not recommended, but the bot explains how to add it.
- After Cancel, typing "han add krde" does not bring the expense card back; it gets a normal reply.
- The full QA run (`node worker/qa/run.mjs`) is still to do. Deploy changes with `cd worker && npx wrangler deploy`.

### Left
- The user tested the release APK on a real Android phone (18 Dec) and reported no problems; which steps were covered was not recorded. App icon and splash are still the Flutter defaults (Codex, UI pass).

---

## 19 Dec — `feat/agent-fixes`: Codex review fixed, `main` merged (Claude) — Codex: please commit

**State:** the merge of `origin/main` (accounts, backup, privacy, recovery code) into `feat/agent-fixes` is **resolved but not committed**. The user asked that Codex commits. Run `git add -A && git commit` (the merge message is ready), then push and open the PR.
**Checks:** `flutter analyze` clean, `flutter test` **125/125**, `cd worker && npm test` **15/15**. Not tested on a phone.

### Codex's 5 findings, all fixed
1. **Privacy:**
   - Every `ChatEntry` has a `local` flag, saved in SQLite as `messages.local` (DB **v3**, `ALTER TABLE … ADD COLUMN local … DEFAULT 0`).
   - Add-expense commands, proposals and their Confirm/Cancel results are local. `onlineHistory()` sends only the last 10 non-local messages.
   - Tests: the exact request after Cancel, and after a restart.
2. **Clear chat:**
   - All history reads, writes and deletes run through one queue (`_serial`). `clear()` bumps a generation number, so a load or bot reply that was already in flight is dropped.
   - The screen empties only after the delete works. On failure the chat stays and the bot says "Chat clear nahi hui 😵". Tests cover both.
3. **Cap and atomic turns:** the in-memory list is capped at 500, like SQLite. Each turn is saved in one transaction (`insertMessages`). Tests cover 500+ messages and one write per turn.
4. **Stale proposals:**
   - An unanswered proposal is never saved, so nothing old asks for confirmation after a restart. The turn is saved only once it's resolved.
   - If Kharcha changed the cost while the card was open, Confirm shows a fresh proposal with the real numbers instead of saving.
5. **Worker byte cap:** the 12 KB limit now counts UTF-8 bytes (`arrayBuffer`, plus an early `content-length` check), with an Urdu-text test.

### Merge with main (follows the new AGENTS.md)
- **Chat is in the encrypted Supabase backup** (AGENTS.md 7.3):
  - `exportData`/`importData` now carry `messages`. Old backups without it restore with an empty chat.
  - Logging out wipes the chat (`clearAll`). Logging in restores it. `_reload()` refreshes `chatProvider`.
  - Tests in `account_test.dart` run on real sqflite.
- **The bot no longer sees reminders** (AGENTS.md 3.9 / 7.3):
  - `upcoming` is removed from the snapshot, fallback, chat suggestions, prompt and QA, and `upcomingForBot` is deleted.
  - The Worker drops `upcoming` even if an old app build sends it.
  - A deadline question gets "main tere reminders nahi dekh sakta, Reminders tab check kar".
  - The privacy page text is updated to match.
- Main's bot consent gate is kept: with no consent, nothing is sent and the offline reply is used. The chat app bar has Clear chat and the Account button.

### For Codex
- Commit the merge as above.
- `bot.md` arrived from `main` (`bed115d`). The user didn't want this file earlier, so check with them before the PR.
- The chat UI is yours as before. Don't change `onlineHistory`, the `local` logic, `actions.dart`, `guard.js` or the prompt.

### Left (Claude)
- Run the Groq QA (`node worker/qa/run.mjs`, 37 prompts) and the live guard check. Deploy the Worker after `wrangler login`.

---

## 18 Dec — For Claude, Advisor Bot review on feat/agent-fixes

Please address these before the online demo. These are code-review findings, not live Groq results.

1. **Privacy blocker.** In ChatNotifier.send, an expense command bypasses the immediate request but remains in state and SQLite. Cancel a new private category, then ask a normal question. BotService can forward the original command, proposal and cancellation in its last ten messages. Persist which turns are local-only and exclude them before selecting online history. Test the actual request after Cancel and after restarting.
2. **Clear chat can appear to succeed on failure.** ChatNotifier.clear resets the screen before deletion and swallows errors. A delayed load or a pending insert can also restore cleared messages. Serialize history writes and deletion, invalidate stale loads and report a failed delete. Verify after restarting.
3. **History cap and ordering.** SQLite reads and prunes to 500, but the notifier grows without a cap. User and assistant rows are separate writes. Save each completed turn atomically and test interrupted saves and 501+ messages.
4. **Stale proposals.** After restart the proposal text still asks for confirmation although the card is gone. If a category changes while a card is open, the displayed amount can differ from the saved total. Expire the proposal or ask for fresh confirmation.
5. **Worker size limit.** In worker/src/index.js, raw.length counts UTF-16 units, not UTF-8 bytes. Enforce the 12 KB cap in bytes and add a multibyte test.

Please coordinate before editing the shared branch. The UI work only adds local dates, presentation and tests. The parser, action decisions, guard and prompt remain yours.

---

## 18 Dec, night 2 — `feat/agent-fixes` (Claude): guardrails, saved chat, proxy security, anti-slop prompt, add expense from chat

### Done
- **Saved chat history (on-device).** DB v2 adds the `messages` table (AGENTS.md 6). `onUpgrade` only adds the table; existing data is untouched. The newest 500 messages are kept. The Bot tab shows past questions and advice after a restart. A "Clear chat" icon in the app bar asks for confirmation. The proxy still gets only role + content of the last 10 messages, never timestamps. The `Uff, data load nahi hua` error is not saved. AGENTS.md 7.3 is updated.
- **Proxy security** (`worker/src/index.js`):
  - Rate limit of 20 requests per minute per IP (`[[ratelimits]]` binding `RATE_LIMITER` in `wrangler.toml`), checked before the token.
  - Constant-time token compare.
  - 415 unless the body is JSON.
  - 6.5 s Groq timeout, inside the app's 8 s.
  - `cache-control: no-store` and `nosniff` headers.
  - Logs only status codes and guard codes, never content.
- **Input guardrail** (`worker/src/guard.js` `sanitizeSnapshot`): the snapshot is rebuilt from a whitelist.
  - Number fields must be ints and are clamped.
  - At most 30 categories; names are stripped of `<>`, backticks, newlines and control characters and cut to 40 chars, so a category name can't close `<snapshot>` or inject instructions.
  - At most 3 upcoming items, with kind and due validated.
  - Reminder titles and any unknown field are dropped.
- **Output guardrail** (`checkReply`) checks for:
  - a rupee number or % not in the snapshot (or in the user's own message);
  - Hindi-only words;
  - investment or crypto talk;
  - "I set a reminder" claims;
  - the word "snapshot";
  - markdown;
  - filler phrases;
  - replies over 400 characters.

  On a failure the Worker retries once with a correction. If the retry fails, or there isn't time for one, it returns 502 and the app shows its offline reply.
- **Anti-slop prompt** (`worker/src/prompt.js`):
  - Answer first, then the user's own figure, then at most one action with its Rs effect.
  - Every reply must cite the user's own category or figure.
  - Generic tips and filler are banned.
  - Essential costs (transport, mobile package, fees) get "kam kar", never "band kar".
  - Specific rules for vague questions, keep/drop questions, things not in the user's data, rude users, and a daily limit of 0.
  - **No few-shot examples:** the model copied them word for word.
- **Slang QA harness:** `worker/qa/prompts.json` (38 prompts, 5 test snapshots) and `worker/qa/run.mjs` (calls Groq directly and auto-checks each reply; results go to the gitignored `qa/last-run.json`). Run one group with `node qa/run.mjs <id-prefix>`.
- **Add an expense from chat** (AGENTS.md 3, item 2 exception):
  - "bykea ma 500 mazeed add krde" or "new kharcha add kro 2000 turf/football ka" is **parsed locally in Dart** (`lib/bot/actions.dart`, `parseExpenseAction`). These messages never reach the LLM.
  - The bot replies with a Dart-built proposal, and a **Confirm / Cancel** card appears. SQLite changes **only on Confirm**, through `categoriesProvider.notifier.save()`, which also refreshes Home and Kharcha.
  - After saving, a "Done ✅ Bykea ab Rs 1,700/month. Total …, ab Rs …/day" line is computed from a fresh snapshot.
  - Cancel changes nothing. Any new message cancels a pending proposal. Confirm re-reads the category first, so an edit made in Kharcha in the meantime isn't overwritten.
  - **What triggers it:** an add word (add, daal, jor, plus, mazeed, barha) and exactly one amount (500, 2,000, 2k, 1.5k, 2 hazar). It matches a saved category by name. With no match, a new-word (naya, new, kharcha) creates a new category from the remaining words.
  - **What doesn't trigger:** questions with numbers, "agar…", and anything about reminders or deadlines.
  - **Worker side:** a prompt rule says the LLM must never say "add kar diya". The guard's `expense_claim` code rejects such replies.
- Checks: `flutter analyze` clean, `flutter test` 79/79 (17 parser tests, 5 confirm-card widget tests), `cd worker && npm test` 14/14. Not tested on a phone.

### Left (Claude)
- **Run the final QA** (`node worker/qa/run.mjs`, about 5 min). Earlier runs scored 25, 20 and 23 out of 34, with several failures caused only by Groq's free-tier rate limit. The final prompt is not measured yet. Target: 30 or more.
- **Live guard check:** 20–30 real prompts through `wrangler dev`, to confirm the output guard doesn't reject too many good replies. Only 2 got through earlier, and both passed.
- **Deploy the Worker.** A human needs to run `npx wrangler login`. Then set the 2 secrets and run `npx wrangler deploy`. Before deploying, make sure the `namespace_id = "1001"` rate-limit id is unique in the account.
- **Known guard trade-offs:**
  - Numbers of 31 or less always pass, so an invented "Rs 20" isn't caught.
  - The word `shares` blocks a legitimate "Netflix share kar".
  - When a user asks about crypto, the model's refusal can itself mention crypto, fail the check, and fall back to the offline reply.
- Groq free-tier limit: about 2k prompt tokens per call. Under load, users get the offline reply, which is safe but plain.
- **Add-expense gaps:**
  - A pending proposal is kept in memory only. After a restart the "confirm kar 👇" text stays in the history but has no card.
  - "bykea mein 500 add karun?" asked as a question still shows a card. It's harmless, because Cancel dismisses it.
  - The 4 `add-*` QA prompts haven't run yet (Groq rate limit).
  - The prompt uses `<category>` placeholders, and the model might echo them literally.

### For Codex
1. Review `feat/agent-fixes` against the section 11 checklist. Look closely at the DB v2 migration in `lib/db/database.dart` and the `messages` caps.
2. **Chat UI (yours):**
   - Date separators between days ("Aaj" / "Kal" / "18 Dec") were skipped. To add them, `ChatMsg` needs a timestamp kept in the app only. Never add it to `BotService`'s JSON.
   - Polish the "Clear chat" icon and dialog.
   - The online-mode notice says "The AI receives your recent messages". Now that old chats are visible, make it clear that only the last few messages are sent.
3. **Confirm card (yours to polish):**
   - It's plain Material in `chat_screen.dart`: the summary "Bykea: Rs 1,200 → Rs 1,700", then Cancel and Confirm in a `Wrap`.
   - Keep it at the newest end of the list (index 0, since the list is reversed) and keep both buttons disabled while waiting.
   - Keep 48 dp tap targets, and keep it fitting at 360 dp with 2x text (there's a test for this).
   - Don't change `lib/bot/actions.dart` or the confirm/cancel logic in `bot_provider.dart`.
4. Don't change `worker/src/guard.js`, the guard rules or the prompt. Send bot-behaviour issues back to Claude.
5. Push `feat/agent-fixes` and open a PR once the checks are green.

### How to test on a phone
1. **Upgrade test:** install over the previous APK. The app opens with categories and reminders intact, and the chat starts empty.
2. Ask the bot 2 questions, kill the app, and reopen it: both questions and replies are still there. Tap 🗑 → Cancel (kept) → 🗑 → Clear (gone).
3. With `--dart-define=BOT_URL=… --dart-define=BOT_TOKEN=…`:
   - "Netflix rakhun?" quotes your exact cost and the Rs/day.
   - "kal 5 baje yaad dila dena" points you to the Reminders tab.
   - "bitcoin le lun?" gets no investment advice.
4. Airplane mode: you still get a scripted reply with real numbers, and the chat is still saved.
5. **Add expense:** with Bykea at Rs 1,200, type "bykea ma 500 mazeed add krde". You get a proposal and a card. Tap Confirm: you see "Done ✅", Kharcha shows Rs 1,700, and Home's total updates. Do it again and tap Cancel: nothing changes.
6. "new kharcha add kro 2000 turf/football ka" → Confirm adds a "Turf/football" Rs 2,000 category in Kharcha. This also works in airplane mode.
7. "Netflix 1200 ka hai kya rakhun?" shows no card and a normal bot reply.

---

## 18 Dec — Follow-up to the Codex review (Claude)

Both findings below are fixed and tested; `flutter analyze` clean, `flutter test` 89/89.

- **Two phones backing up at once:** `Cloud.upload` now replaces only the backup version the app checked; otherwise it throws `BackupChanged`. Checked on the live database (rolled back). No server change was needed.
- **Stale recovery code:** an unsent code is now dropped when logging in with a different password, or after a reset with a recovery code. It is **not** dropped in `restore()`, as Codex first proposed: after a reset to the same password that would discard the new code the user was just shown. Both cases have a test.

---

## Codex review

Reviewed the account diff against origin/Development-Branch in handoff order:
logout/clear/restore and reset failure paths, recovery pairing, consent and
privacy text, vault use, SQL policies, and screen async handling. Fixed restore
retaining a pending recovery wrapper from an older key; added a regression test
that decrypts the next upload using the server recovery wrapper.

Validation is BLOCKED: both flutter analyze and flutter test fail before running
because Git rejects SDK ownership at C:/src/flutter. The escalation request
failed with "approval request failed". The new test has not run.

Not fixed: the backup timestamp check and upload are separate requests, so
simultaneous phones can overwrite between them; this needs atomic server-side
concurrency protection and remains a data-loss risk. Bot deadline removal and
chat persistence remain with the bot teammate. No UI restyle or vault parameter
changes. No live Supabase calls. Real phone, live recovery/reset, and remaining
screen sizes are untested; this review is not merge approval.

---

## 18 Dec — FOR CODEX: review accounts, backup and privacy (Claude)

**Review `feat/recovery-code` against `Development-Branch`, fix what you confirm, push it and open ONE PR to `Development-Branch`.** It contains `docs/plan-v2`, `feat/accounts` and `feat/privacy`, so those need no PR of their own. A human merges. This entry wins over the older ones below where they differ.

### What changed
| Area | Now | Main files |
|---|---|---|
| Plan | Optional accounts, encrypted backup, bot sees kharcha only (bot teammate still has to remove deadlines), chat history moved to the bot teammate | `AGENTS.md` |
| First launch | Log in or sign up (or "Continue without an account"), then allowance and nickname | `app.dart`, `onboarding_screen.dart` |
| Accounts | Sign-up with emailed code, log in, password reset, delete account. Strong passwords; one message lists all that is missing | `auth_form.dart`, `password.dart`, `cloud.dart` |
| Backup | Encrypted on the phone; the server holds only ciphertext | `vault.dart`, `account_provider.dart`, `database.dart` |
| Log out | Backs up, wipes the phone, cancels notifications. Logging in on an empty phone restores | `account_provider.dart`, `account_screen.dart` |
| Recovery code | Shown once; opens the backup after a forgotten password | `recovery_code_screen.dart`, `vault.dart` |
| Nickname | Editable on the Account page, saved with the account; default is the name in the email | `account_provider.dart` |
| Privacy | Policy page, consent before the first online bot message, "Clear this phone" | `privacy_screen.dart`, `bot_provider.dart` |
| Server | Supabase `JebKharch` (Mumbai, free). Both migrations are already live: **do not run them again** | `supabase/migrations/` |
| Fixed on the way | Backup crash after upload (`CircularDependencyError`); two + buttons sharing a hero tag | |

### Please review hardest, in this order
1. **Data loss.** Can any path wipe the phone or replace a backup while the only good copy is lost? Look at `logOut`, `clearPhone`, `restore`, `_enter`, `backUp(replace: true)`, and the recovery reset failing at each step.
2. **Key and payload mismatch.** Can `backups.recovery` end up locked for a different key than `backups.payload`? Think of two phones, `backup_recovery` pending locally, and a reset without the code.
3. **Privacy promises.** Does anything readable reach Supabase or the logs? Can any path send to the Worker without consent (`ChatNotifier.send`)? Is every sentence in `privacy_screen.dart` true of the code?
4. **Crypto use** in `vault.dart`: Argon2id, HKDF, AES-GCM, recovery code randomness. **Do not change the parameters, salts or labels**: that locks out existing users.
5. **SQL:** row-level security and the `security definer` function `delete_account()`.
6. **Screens** at 360 dp and 2x font, and `mounted` checks after each `await`.

### Rules for this review
- Fix confirmed bugs with small commits and a test each. Leave visual polish for later: the UI pass comes last.
- Don't touch `worker/`, `lib/bot/` or the prompt: the bot teammate is working there.
- No AI attribution in commits or the PR. Never commit secrets. The `sb_publishable_` key in `cloud.dart` is public by design.

### Checked so far
- `flutter analyze` clean, `flutter test` 89/89, debug APK builds.
- Live database, with two test users rolled back: nobody can read, change or create another user's backup; no access when logged out.
- Emulator: sign-up with a real email, backup, the login screen and the account button were seen working.

### Not checked
- Recovery code and password reset against the real server, and **any real phone**. Cut-off for accounts: Sat 19 Dec, 10 PM.
- The `NOT_READY` from the local check tool only means some files (manifest, SQL, Worker) have no unit test.

---

## 18 Dec — `feat/recovery-code`: forgotten password no longer loses data (Claude)

**Branch:** `feat/recovery-code`, on top of `feat/privacy`. It contains all the account work, so reviewing and merging this one is enough.

### Done
- A recovery code is shown once after sign-up. Entering it when resetting a password opens the old backup and re-locks it with the new password. A wrong code changes nothing and can be corrected.
- Account page > Recovery code makes a new one. **Accounts made before this need to do that once.**
- Live database: `backups.recovery` added (`supabase/migrations/`). Supabase stores the backup key locked with the code, never the code.
- `flutter analyze` clean, `flutter test` 86/86.

### How to test on a phone
Sign up > save the code > finish setup > log out > Forgot password > emailed code + recovery code + new password. The old kharcha should come back.

---

## 18 Dec — `feat/privacy`: policy, bot consent, clear phone (Claude)

**Branch:** `feat/privacy`, on top of `feat/accounts`. Merge accounts first.

### Done
- Account button on all four tabs (on `feat/accounts`). Also fixed there: the two + buttons shared a hero tag, which threw an error whenever a page opened over the tabs.
- **Account > Privacy:** policy in plain words, "AI replies" switch (only in builds with `BOT_URL`), "Clear this phone".
- **Consent before the first online message.** The check is in `ChatNotifier.send`, so nothing can skip it. Saying no keeps the offline replies.
- **Log out now backs up and wipes the phone**; logging in on an empty phone restores automatically. On `feat/accounts` alone, log out still keeps the data, so merge both branches.
- **Login is the first screen** on a fresh phone (skippable), then allowance and nickname. Nickname can be edited on the Account page; without one, Home and Bot greet with the name in the email.
- `flutter analyze` clean, `flutter test` 80/80.

### For the bot teammate
- When reminders leave the snapshot, also remove "upcoming deadline types and times" from `botReceives` in `lib/screens/privacy/privacy_screen.dart`, and update the note at the bottom of the chat intro.
- When chats are saved, add their tables to `clearAll()`, `exportData()` and `importData()` in `lib/db/database.dart`, and mention them in the policy.
- The policy says our Worker saves nothing. Keep that true, or change the text.

### Left
- Phone test: Privacy > Clear this phone returns to onboarding, and no old reminder fires.

---

## 18 Dec — `feat/accounts`: optional login and encrypted backup (Claude)

**Branch:** `feat/accounts`, on top of `docs/plan-v2`. The Supabase project is live, and sign-up by emailed code and backup work on the emulator, but **restore, password reset and a real phone are untested**, so don't merge before the steps under "Left" pass.

### Done
- Sign up, email code verification, log in, forgot password, back up, restore, log out, delete account. Entry points: account icon and "Wanna save all this?" card on Home, "Log in" link in onboarding. All hidden when the build has no Supabase config.
- `services/vault.dart`: Argon2id turns the password into a login value and a separate backup key; AES-GCM locks the backup. **Never change its parameters**: it would lock every user out (a test pins them).
- `services/cloud.dart`: the only file that talks to Supabase. `providers/account_provider.dart`: the flow.
- `supabase/migrations/`: `backups` table, row-level security, `delete_account()`.
- Android auto-backup is off, so data leaves the phone only through our backup.
- New packages: `supabase_flutter`, `cryptography`; dev only: `sqflite_common_ffi` (runs the real database code in tests).
- `flutter analyze` clean, `flutter test` 65/65, debug APK builds.

### Known limits
- A reset password cannot open the old backup. The screens say so.
- The backup key is stored in the app's private SQLite file, next to the unencrypted data it protects.

### Left
1. ~~Create the Supabase project and run the migration.~~ Done: `JebKharch`, Mumbai, free plan. Checked live with two test users (rolled back): no reading, changing or creating another user's backup, no access when logged out, deletion removes only your own account.
2. Authentication > Emails: custom SMTP. Without it, Supabase emails **only its own team members**.
3. Email templates "Confirm signup" and "Reset password": show `{{ .Token }}` instead of the link. Keep "Confirm email" on.
4. Test on a phone. The public URL and key are defaults in `cloud.dart`, so a plain `flutter run` works.

### For the bot teammate
When you add chat tables, add them to `exportData()` and `importData()` in `lib/db/database.dart`. Treat the key as optional on import, so older backups still restore.

### How to test on a phone
Sign up > enter the emailed code > Home card disappears and Account shows "Last backup". Clear app data > onboarding > "Log in" > Restore: kharcha and reminders return and a pending reminder still fires. Then try forgot password, and delete account.

---

## 18 Dec — New scope: optional accounts, encrypted backup, chat history (Claude)

**Branch:** `docs/plan-v2`. Docs only. `AGENTS.md` is updated; it wins over older entries below.

| Who | What |
|---|---|
| **Us (Claude)** | `feat/accounts`: sign-up, login, email verification, password reset, encrypted backup/restore, account deletion. Then `feat/privacy`: policy page, bot consent, "Clear this phone" |
| **Bot teammate** | 1) Stop sending reminders to the bot (the Reminders tab stays). 2) Deploy the Worker, rate limit, Groq Zero Data Retention. 3) Guardrails, prompt, evals. 4) Conversation history |
| **Codex** | Reviews now; the UI pass comes last, after everything works |

**Cut-off:** accounts merge only if they work on the demo phone by Sat 19 Dec, 10 PM. Feature freeze stays Sun 20 Dec, 4 PM.

---

## 18 Dec — Online bot running end to end on the emulator (Claude)

**Branch:** `docs/bot-review`, **merged into `Development-Branch` as PR #12** (`3eb50a6`). It changes only `HANDOFF.md` and adds `bot.md`, with no code change. `main` (`083b610`) has all the code but not these two docs; a human merges `Development-Branch` into `main` when ready.

**Next session:** start from `Development-Branch` (`git switch Development-Branch && git pull`). The local Worker, emulator and `flutter run` from 18 Dec are stopped; restart them with "How to run it" below. Open code items, each for its own `feat/` branch: a warning when notification permission is denied, the Worker byte-count fix, and the "% of allowance" prompt wording.

### Done
- **The online bot works on the emulator: app → local Worker → Groq → reply.** The Worker log shows 5 chats from the app answered `200 OK` in 0.4–1.1 s, so the replies came from Groq, not the offline fallback.
- Plain `http://10.0.2.2:8787` works from the emulator's debug build. **No cleartext or manifest change was needed.**
- Direct `curl` test: a Roman Urdu reply in 1.5 s that quoted only snapshot numbers; a call without the token got `401`.

### How to run it (dev PC)
1. Create `worker/.dev.vars` with two lines, `GROQ_API_KEY=gsk_…` and `APP_TOKEN=<any string>`. It is gitignored. **Watch out:** Notepad saves it as `.dev.vars.txt`, which the Worker ignores and git does **not** ignore. Rename it.
2. `cd worker && npm ci && npx wrangler dev --ip 0.0.0.0 --port 8787`. `npm` warns it skipped the `esbuild`/`workerd` install scripts; the Worker runs fine anyway. If an `npm install` is interrupted, delete `node_modules` and run `npm ci` again (a half-finished install breaks `wrangler` with `Cannot find module './datasets/datasets.js'`).
3. `flutter run --dart-define=BOT_URL=http://10.0.2.2:8787 --dart-define=BOT_TOKEN=<same APP_TOKEN>`. The Bot tab header reads "AI with offline fallback" when `BOT_URL` is set.
4. Check: each chat should add a `POST /chat 200 OK` line to the `wrangler dev` output. No new line means the app used the offline fallback.

### Left
- [ ] **Deploy the Worker** (`npx wrangler login`, `secret put GROQ_API_KEY` and `APP_TOKEN`, `deploy`) and build the demo APK with the `workers.dev` URL. The real phone can't use `10.0.2.2`, and the demo must not depend on a laptop. `https://` also avoids any cleartext question on release builds.
- [ ] Slang QA, 30+ prompts. One wording issue seen in testing: the model called Netflix "11% of total kharcha" when the snapshot value is % of **allowance**. Tighten the prompt line if it repeats.
- [ ] Demo-day Groq key, real-phone test, key rotation: unchanged from the entry below.

---

## 18 Dec — Bot review: `bot.md` checked against `main` (Claude)

**Branch:** `docs/bot-review`, from `main` at `083b610` ("PR#11"). Local, not pushed. Codex: push it and open a PR. It adds `bot.md` and this entry, with no code change.

### What I found
- **`bot.md` describes exactly the bot code already on `main`**, written by Hanzala-Rashid (`feat/agent`, merged in PR #10, then PR #11). Every file, check and number in it matches the code: the snapshot fields, the Worker limits (404/401/413/400/502, last 10 messages, 500 chars each), the `x-jeb-token` header, `BOT_URL`/`BOT_TOKEN`, and Groq `openai/gpt-oss-120b` with low, hidden reasoning.
- **Nothing to merge.** Claude's branches have no separate bot code, so there was no second version to compare. The bot already builds `upcoming` with the reminders code (`upcomingForBot`: kind + due, never titles), so reminders and the bot are wired together correctly.
- **Checks on `main` (`083b610`):** `flutter analyze` clean, `flutter test` **54/54**, debug APK builds.
- `bot.md` was an untracked file from the bot teammate. It is now committed at the repo root.

### For Codex: small issues, none blocking
1. `worker/src/index.js`: `MAX_BODY = 12_000 // bytes` is compared with `raw.length`, which counts UTF-16 characters, not bytes, so Urdu or emoji text can pass at slightly over 12 KB. Harmless for the demo. Fix with `new TextEncoder().encode(raw).length` if you touch the file.
2. The Worker passes the app's snapshot to the model as it is, so any extra field the app adds goes straight into the prompt. Fine while only our app calls it; `bot.md` rule 4 (test + a prompt line for each new field) covers it.
3. `AGENTS.md` section 2 still says Claude owns "bot service, proxy", but the bot teammate built them. Humans: update that line if the split is final.
4. **Rotate the Groq key after the hackathon.** `bot.md` says it was shared in chat.

### Left (from `bot.md`, still open)
- [ ] Deploy the Worker and build the APK with `--dart-define=BOT_URL=…` and `BOT_TOKEN=…`.
- [ ] Slang QA, 30+ prompts (AGENTS.md 7.3). Optional: compare `gpt-oss-120b` with `qwen3.8-27b` on 10 of them by changing only the Worker's `MODEL` var; 120b wins a tie because it is the production model.
- [ ] Use a second team member's Groq key for demo day. Free-tier limits are per account: 8,000 tokens/min and 200,000 tokens/day, about 3–5 chats a minute. A 429 from Groq already shows the offline reply instead of an error.
- [ ] Real-phone test, including airplane mode (demo step 6).

### How to test
`flutter run` with no defines: the Bot tab answers offline from saved data. To try online, run the Worker locally (`bot.md` → "Running it") and pass `BOT_URL` and `BOT_TOKEN`.

---

## 18 Dec — Advisor Bot in the four-tab shell

Home and Bot use the same local greeting and budget providers. Tap **Ask the bot** or **Bot** to open the conversation. The temporary Reminders shortcuts are gone. The nickname stays on-device. Online requests include recent chat messages, category amounts, allowance, computed budget figures and upcoming deadline types and times.

Try an empty budget, set allowance in Kharcha, then ask about a saved category. Change its cost and check the next reply. In a configured build, try airplane mode and enter a second draft while waiting. The unconfigured build runs locally. Deployment, slang QA and real-phone testing remain pending.

---

## 17 Dec, night 1 — `feat/agent` (Claude): Advisor Bot

**Scope change:** Claude builds the bot after all (overrides the note in the reminders entry below).

### Done
- **The bot learns the user's own data.** Before *every* message the app re-reads allowance, categories and reminders from SQLite (`loadSnapshot` in `providers/bot_provider.dart`). So if the user has Bykea Rs 1,200 + Netflix Rs 1,200, the very next reply quotes those exact numbers, and an edit in Kharcha shows up in the next reply. Nothing is retyped in chat.
- `bot/snapshot.dart`: all money math in Dart (int PKR): total, free, over_budget_by, days_left, daily_limit, % of allowance, and per category `daily_limit_if_dropped` (answers "Spotify chor dun?" with a real number the model only quotes). `rs()` formats `Rs 1,100`.
- `bot/fallback.dart`: offline/error/timeout replies built from the snapshot (category asked about, totals, daily limit, next deadline). Reminder requests → "add it in the Reminders tab".
- `bot/greetings.dart`: scripted local greeting with the real numbers (first bubble in chat; Home can reuse it).
- `services/bot_service.dart`: POST to the Worker with an 8 s timeout, last 10 messages; any failure → fallback. Never throws.
- `screens/chat/chat_screen.dart`: plain chat, history in memory only. Reached via the 🤖 button on the Reminders app bar until the 4-tab shell lands.
- `db/database.dart`: read-only `categories()`, `setting()`, `allowance()`. `models/category.dart`.
- `worker/`: Cloudflare Worker `POST /chat`, shared `x-jeb-token` header, body ≤ 12 KB, last 10 messages ≤ 500 chars, logs status only. System prompt in `worker/src/prompt.js` (persona, snapshot-only numbers, no reminder writing, no investment advice).
- Added `http` (allowed in AGENTS.md 5).

### Decisions / defaults used
- **LLM: Groq `openai/gpt-oss-120b`** (team chose Groq 17 Dec; Llama is not enabled on the team key). Reasoning `low` + `hidden`, ~1 s replies. Worker adds `hours_until_due` per deadline so the model never does date math.
- Section 4 defaults used: proxy + scripted fallback, Roman Urdu + English slang.
- No allowance set → bot asks for it, no daily limit shown.

### Left
- Categories CRUD + onboarding (allowance) don't exist yet, so on a phone the bot currently sees zero categories. It works and says "add your kharchay". The bot picks them up as soon as those screens write to the `categories` / `settings` tables.
- Slang QA (30+ prompts) once the Worker is deployed.
- After merging `main` (Flutter 3.50.3): `flutter analyze` clean, `flutter test` 42/42 green, `flutter build apk --debug` builds. Not tested on a phone yet.

### How to test
1. `cd worker && npm install && npx wrangler secret put GROQ_API_KEY && npx wrangler secret put APP_TOKEN && npx wrangler deploy`.
2. `flutter pub get && flutter analyze && flutter test`.
3. `flutter run --dart-define=BOT_URL=https://<worker>.workers.dev --dart-define=BOT_TOKEN=<token>` → tap 🤖 → greeting → ask "Netflix rakhun?".
4. Airplane mode → ask again → scripted reply with real numbers, no spinner.
5. Without `--dart-define` the bot runs fully offline (fallback only).
## 18 Dec, night 1 — Reminder notifications signed off on the emulator (Claude)

**Branch:** `chore/gitignore-agent-dirs` (already on `origin`). This entry only, no code change.

### Done
- **A person tested the notifications on the emulator and they work**, including the 1-minute demo lead (long-press **JebKharch** on Home → "In 1 minute (demo)"). This closes the "emulator sign-off of Reminders" item below.
- Why nothing seemed to show earlier: (1) notification permission had not been granted yet, and (2) the only saved reminder had lead "at due time" and was due 2 days later. Its alarm was correctly scheduled for that time (checked with `dumpsys alarm`).

### Left
- **On hold: waiting for the bot teammate.** No new feature work until the bot lands.
- Known gap, not fixed: if the user taps "Don't allow", reminders still save and schedule but never show, and the app gives no warning. Possible fix: a snackbar after saving when permission is denied.
- Real-phone run (AGENTS.md section 13, Sat night): grant "Alarms & reminders" and turn off battery optimisation for JebKharch.

---

## 18 Dec, night 1 — `main` runs on the emulator; dev machine moved to SSD (Claude)

**Branch:** `chore/gitignore-agent-dirs` (local, not pushed). Codex: push it and open a PR. It changes only `.gitignore` and this entry.

### Done
- `main` (`4d2b285`, PRs #1–5) builds and **launches on the emulator** (`Medium_Phone_API_37.0`): onboarding opens with `appTheme`, no crash in logcat. `flutter analyze` clean, `flutter test` **25/25**.
- `.gitignore`: `.claude/worktrees/` (Claude subagent worktrees) and `.codex-*/` (Codex worktrees) are ignored.
- **Dev PC only (not a repo change):** the project and toolchain moved from the F: HDD to the C: NVMe SSD. A full clean debug build went from **8–18 min to about 2 min**.
  - Project: `C:\JebKharch` (fresh clone of `origin`). `F:\JebKharch` is the old copy, kept until sign-off.
  - Android SDK `C:\Android`, Flutter `C:\src\flutter`, Gradle cache `C:\src\.gradle`, pub cache `C:\src\pub-cache`.
  - Updated `ANDROID_HOME`, `GRADLE_USER_HOME`, `PUB_CACHE`, `PATH`, `flutter config --android-sdk`, Android Studio's SDK path and the AVD's `hardware-qemu.ini`. The edited configs have `.bak` backups.

### Left
- **Emulator sign-off of Reminders** (Codex's open item): a human taps through the test steps under "Shell integration" below and the `feat/shell` entry, including the 1-minute demo notification. Not done yet.
- Real-phone run (AGENTS.md section 13, Sat night).
- `flutter doctor` warns that Android `cmdline-tools` is missing (it was missing before the move too). Builds don't need it. Install it from Android Studio's SDK Manager if `--android-licenses` is ever needed.

---

## 17 Dec, night 1 — Shell integration (Codex)

Theme, reviewed categories and compile SDK 37 landed in main through PRs #2–4.
The shell now uses appTheme. Kharcha and onboarding require a positive allowance.
Both forms reject pasted negative or fractional rupees. Preset chips show saved costs.

Test with Rs 25,000, edit Netflix to Rs 900 and check its chip before tapping Done.
Try pasting 12.50 into the allowance dialog and confirm it shows an error.
Long-press JebKharch on Home for the notification demo.
Reminders polish awaits emulator sign-off. The bot and greeting remain with the bot teammate.

---

## 17 Dec, night 1 — Shell handoff (Claude)

**Everything non-bot is on one branch: `feat/shell`.** It stacks `feat/categories` and the work-split handoff on top of `main` (which already has `feat/reminders`, PR #1). Push `feat/shell` and open **one PR to `main`**. `feat/categories` is fully contained in it, so it doesn't need its own PR. Review commit by commit if that's easier:

| Commit | What |
|---|---|
| `f02ea5f` | Categories + allowance/settings + Kharcha screen + presets |
| `aef072c` | Work-split handoff entry |
| `f476e69` | 4-tab shell, onboarding, Home dashboard, demo long-press moved to Home title |
| (top) | `compileSdk = 37` build fix + this status entry |

**What the app does now:** onboarding (allowance + preset chips) → 4 tabs: Home (total vs allowance, free money, Rs/day, next 3 reminders), Kharcha (categories CRUD), Reminders (CRUD + local notifications), Bot (**placeholder only**: a teammate builds the bot; don't build chat here).

**Checks:** `flutter analyze` clean, `flutter test` 23/23 green. Debug APK build was blocked by three environment issues, fixed in order: (1) broken NDK download, re-downloaded; (2) SDK platform 35 missing (two concurrent Gradle builds raced), now installed; (3) `flutter_local_notifications` 23 + `androidx.core` 1.19 need **compileSdk 37**, now set in `android/app/build.gradle.kts`. Emulator run results are added below when done.

**Your UI work (Codex):**
1. `feat/theme`: create `lib/theme.dart` exporting `ThemeData appTheme` (AGENTS.md section 12). Then in `lib/app.dart` replace the plain `ColorScheme.fromSeed` theme (marked `// swap for appTheme`).
2. Polish screens: `screens/home/`, `screens/categories/`, `screens/reminders/`, `screens/onboarding/`. Keep it working at 360 dp and 2x font (there's a widget test for that in `test/shell_test.dart`).
3. Don't touch `lib/bot/`, `services/bot_service.dart`, `worker/`, or the Bot tab content: that's the bot teammate's work.

**Known issues to review:**
- `screens/categories/categories_screen.dart`: the allowance dialog disposes its `TextEditingController` right when the dialog closes, which can throw "used after disposed" in debug while it animates out. Onboarding's dialog avoids this.
- The Kharcha allowance dialog accepts Rs 0; onboarding requires ≥ 1 (`validateAllowance`). Use `validateAllowance` in both.
- Preset amounts in `lib/models/presets.dart` are guesses (Bykea 4,000, Careem 3,000, Netflix 1,100, Spotify 350, YouTube Premium 480, Foodpanda 3,000, Mobile package 1,000, Canteen 4,000, Petrol 5,000).
- AGENTS.md section 2 still says Claude owns the bot service; update it if the split is final.

**For the bot teammate** (snapshot inputs, all in Dart, ints only): `upcomingForBot(list, now)` (reminder.dart), `monthlyTotal`, `percentOfAllowance`, `dailyLimit`, `formatRs` (category.dart), `categoriesProvider`, `allowanceProvider`, `nicknameProvider`. Swap `BotPlaceholder()` in `lib/screens/shell.dart` for the chat screen and the Home greeting at the `TODO(bot teammate)`.

---

## 17 Dec, night 1 — `feat/shell` (Claude)

Branched from `feat/categories` (includes the work-split handoff commit from `feat/reminders`).

### Done
- `lib/screens/shell.dart`: 4-tab `NavigationBar` (Home, Kharcha, Reminders, Bot) over an `IndexedStack` (tabs keep state). Emoji icons, label + tooltip on every tab. `tabProvider` holds the index; `botTab = 3`.
- **Bot tab = placeholder** (`BotPlaceholder`, "Bot coming soon 🤖"). No chat/prompt/fallback/HTTP code; `lib/bot/`, `services/bot_service.dart`, `worker/`, `screens/chat/` untouched for the bot teammate. Swap `BotPlaceholder()` in `shell.dart` for the chat screen.
- `lib/app.dart`: shows onboarding until `isOnboarded()`, then the shell. Plain dark `ColorScheme.fromSeed` with a `// swap for appTheme from lib/theme.dart when feat/theme lands` comment.
- `lib/screens/onboarding/onboarding_screen.dart`: step 1 allowance (validated 1..1,000,000, digits only) + optional nickname (max 20); step 2 preset chips: tap → dialog with the prefilled, editable cost (`validateCost`) → saved as a category; added chips show as selected and disabled. Done → `setOnboarded()` → shell. Back button returns to step 1.
- `lib/screens/home/home_screen.dart`: greeting placeholder (`Assalam o alaikum {nickname} 👋`, `// TODO(bot teammate): replace with greetings.dart`), monthly total, `LinearProgressIndicator` of % of allowance, free money + Rs/day (or "Budget se Rs X upar" when over), next 3 not-done reminders (overdue marked), "Ask the bot" switches to the Bot tab.
- **Demo helper moved:** long-press the **"JebKharch" title on Home** toggles the hidden "In 1 minute" lead time (same `demoModeProvider`). Reminders title long-press and the temp wallet AppBar action are removed.
- New: `validateAllowance` in `category.dart`; `onboardedProvider` + `nicknameProvider` in `categories_provider.dart`.
- Tests: `test/shell_test.dart` (4 widget tests with faked providers, no sqflite): tabs + empty data + Ask-the-bot, home numbers, onboarding validation, 360 dp at 2x font. Caught and fixed a crash: the progress bar's semantics value asserted when spending was over 100%. 23 tests total.

### Left / decisions
- Bot tab content and greeting copy: bot teammate.
- Theme: Codex (`lib/theme.dart`, `appTheme`).
- If settings can't be read on launch, the app skips onboarding and opens the shell (never blocks).
- Onboarding chips can't be removed from onboarding; edit/delete them in Kharcha.
- Existing Kharcha allowance dialog still allows Rs 0 (`validateCost`); onboarding requires ≥ 1.
- `flutter analyze` clean, `flutter test` 23/23 green. **Debug APK fails, not from this branch:** `checkDebugAarMetadata` says `flutter_local_notifications` 23 and `androidx.core` 1.19 need **compileSdk 37**, but `android/app/build.gradle.kts` uses `flutter.compileSdkVersion` (36). Fix once, on `feat/reminders` or `main`: `compileSdk = 37`. Not tested on a phone.

### How to test on a phone
1. Fresh install (or clear app data). Onboarding: tap Next empty → error; type 25000 + nickname → Next.
2. Tap Netflix → dialog with 1100 → Add; chip turns selected. Add Bykea, Spotify. Done.
3. Home: greeting with nickname, Rs 5,450, ~21% bar, free money + Rs/day. "Ask the bot" → Bot tab placeholder.
4. Long-press "JebKharch" on Home → "Demo mode on 🎬". Reminders tab → Add → lead time "In 1 minute (demo)" → save, lock phone, notification fires.
5. Switch tabs; scroll position/state is kept. Restart: onboarding does not show again.

---

## 17 Dec, night 1 — work split (Claude)

**Scope:** Claude builds everything **except the bot**: Reminders, Categories, settings/allowance, onboarding, the 4-tab shell and Home. The **bot (chat, fallback, greetings, `worker/`) belongs to a teammate**. Claude leaves the Bot tab as an empty placeholder and keeps a slot on Home for the teammate's greeting. AGENTS.md section 2 still says Claude owns the bot service; update it if this split is final.

| Branch | Who | What | Status |
|---|---|---|---|
| `feat/reminders` | Claude | Reminders + notifications + full DB schema | Done, pushed (`75128a4`). Emulator QA next; fixes go on this branch. |
| `feat/categories` | Claude (subagent) | Settings/allowance queries, Category model, presets (quick-pick chips), `formatRs`, `dailyLimit`, Kharcha screen | In progress |
| `feat/shell` | Claude (after categories) | 4-tab bottom nav, onboarding (allowance + chips), Home dashboard, demo long-press on the app title | Waiting on `feat/categories` |
| `feat/theme` | **Codex (proposed)** | `lib/theme.dart`: dark theme, accent, cards, big-number text styles | Not started |

**For Codex:** please own `lib/theme.dart` (export `ThemeData appTheme`) on `feat/theme`. `feat/shell` will use it from `app.dart`. Until that lands, screens use plain Material. Please review/polish `feat/reminders` after the emulator QA pass, and `feat/categories` when its handoff lands.

**Known:** the first debug APK build failed because of a broken NDK download (`F:\Android\ndk\28.2.13676358` was an empty stub). Deleted it; the rebuild is re-downloading it.

---

## 17 Dec, night 1 — `feat/categories` (Claude)

### Done
- `lib/models/category.dart`: `Category` model (int PKR, never double) + pure helpers, tested in `test/category_test.dart`.
- `lib/models/presets.dart`: 9 quick-pick presets (name, emoji, typical PKR) for the Kharcha form and the future onboarding screen.
- `lib/db/database.dart`: categories CRUD + settings (`getSetting/setSetting`, allowance, onboarded, nickname). Schema unchanged.
- `lib/providers/categories_provider.dart`: `categoriesProvider` (save = insert or update, delete) and `allowanceProvider` (`set(int)`).
- `lib/screens/categories/`: **Kharcha** list (emoji, name, Rs cost, delete with confirm, tap to edit), header with monthly total, % of allowance, free money and Rs/day, plus a Set/Edit allowance dialog. The add form has preset chips that prefill name/emoji/cost (all editable).
- Validation: name required, max 40 chars; cost and allowance whole rupees 0..1,000,000 (digits-only keyboard). Zero categories / zero allowance show text, no crash.
- **Temp entry point:** wallet icon on the Reminders AppBar opens Kharcha (`// temp: remove when the 4-tab shell lands`).

### Public API for other owners (bot snapshot, home, onboarding)
```dart
final cats = ref.watch(categoriesProvider).value ?? [];   // List<Category>: name, monthlyCost, emoji
final allowance = ref.watch(allowanceProvider).value ?? 0; // int PKR, 0 = not set
await ref.read(allowanceProvider.notifier).set(25000);
await ref.read(categoriesProvider.notifier).save(Category(name: 'Netflix', monthlyCost: 1100, emoji: '🎬', createdAt: DateTime.now()));
final total = monthlyTotal(cats);                          // int
final pct = percentOfAllowance(total, allowance);          // int, 0 if allowance <= 0
final free = allowance - total;                            // may be negative
final perDay = dailyLimit(free, DateTime.now());           // floor, days left incl. today, never < 0
formatRs(1100);                                            // "Rs 1,100"
presets;                                                   // List<Preset(name, emoji, cost)>
ref.read(databaseProvider).isOnboarded() / setOnboarded() / getNickname() / setNickname(...)
```

### Left / decisions
- Preset amounts are guesses (e.g. Netflix 1,100, Bykea 4,000, Spotify 350); tweak in `presets.dart`.
- `formatRs` of a negative number gives `-Rs 1,500` (shown as "Free" when over budget).
- Allowance can also be 0..1,000,000 via the same validator.
- Onboarding, home, shell and theme not built (other owners). `app.dart` untouched.
- `flutter analyze` + `flutter test` green; **APK build skipped** on this branch (another build was running in the main tree). Not tested on a phone.

### How to test on a phone
1. `flutter run`. On Reminders, tap the wallet icon → Kharcha shows Rs 0 and "Allowance set nahi hai".
2. Set allowance 25000 → header shows 0% and Rs/day.
3. + → tap Netflix chip → fields fill → Save. Add Bykea, Spotify. Total Rs 5,450, 21%.
4. Tap a row to edit the cost; delete with the bin icon (confirm dialog).
5. Try empty name, a 41-char name, cost 2000000 → validation errors.
6. Restart the app → data still there.

---

## 17 Dec, night 1 — `feat/reminders` (Claude)

**Scope change:** Claude builds **Reminders**; the **bot is built by another teammate** (AGENTS.md section 2 still says Claude owns the bot service — update it if this split is final).

### Done
- `git init` on `main` with the Flutter scaffold (first commit). No remote yet: add the GitHub remote before pushing.
- Packages: `sqflite`, `flutter_riverpod`, `flutter_local_notifications` (v23), `timezone`, `flutter_timezone` (all in AGENTS.md section 5).
- `lib/db/database.dart`: opens `jebkharch.db`, creates the **full section 6 schema** (settings, categories, reminders) so other owners need no migration. Only reminders queries live here; categories/settings owners add theirs.
- `lib/models/reminder.dart`: model + pure logic, unit-tested in `test/reminder_test.dart` (9 tests):
  - `triggerTime` = due − lead; `null` if done or already past (not scheduled).
  - `statusOf`: upcoming / dueSoon (reminder time passed, not due yet) / overdue / done.
  - `sortForList`: upcoming by date → overdue → done.
  - **`upcomingForBot(list, now)`** → `[{kind, due: "2026-12-20T23:59"}]`, next 3 not-done within 7 days, **no titles** (section 3.9).
- `lib/services/notifications.dart`: local notifications only. `sync(r)` cancels and reschedules (save, edit, done). Delete cancels. Exact alarm if allowed, otherwise `inexactAllowWhileIdle`. Timezone from `flutter_timezone`, falling back to `Asia/Karachi`.
- Permissions are asked on the first scheduled save: `POST_NOTIFICATIONS`, plus the exact-alarm settings page if not granted (once per app run).
- Android: desugaring on, `POST_NOTIFICATIONS` / `RECEIVE_BOOT_COMPLETED` / `SCHEDULE_EXACT_ALARM`, plugin receivers incl. the boot receiver. App label `JebKharch`.
- Screens (plain Material): `screens/reminders/reminders_screen.dart` (list, done checkbox, delete with confirm, overdue/due-soon labels) and `reminder_form_screen.dart` (title, kind, due date+time, lead time). Validation: empty title, max 80 chars, due in the past (allowed only if an existing reminder's date is unchanged).
- **Demo helper:** long-press the **"Reminders" title** → "In 1 minute (demo)" lead time appears.

### For the bot teammate
```dart
final list = ref.read(remindersProvider).value ?? [];
final upcoming = upcomingForBot(list, DateTime.now()); // goes in snapshot.upcoming
```

### Left / decisions taken (section 4 defaults used)
- Lead times: 1 day / 3 h / 1 h / at due time, default 1 day (unconfirmed default).
- `app.dart` home is **Reminders only** for now. The 4-tab shell, theme, onboarding and categories belong to their owners. Swap `home` when the shell lands.
- The demo long-press is on the Reminders title, not the app title (the shell doesn't exist yet). Move it when it does.
- Editing a reminder saved with the demo lead re-fires it 1 minute after that save.
- Notifications are not re-synced on app start (the boot receiver restores them after a reboot). Fine for the demo.
- Not tested on a real phone yet.

### How to test on a phone
1. `flutter run` on the phone. Add "OS assignment", due tomorrow 11:59 PM → list shows it; allow notifications.
2. Long-press "Reminders" title → snackbar "Demo mode on". Add a reminder, lead "In 1 minute (demo)", lock the phone → notification within ~1 min.
3. Tick it done before it fires → no notification. Delete → gone and nothing fires.
4. Add one due in 2 h with lead "3 hours before" → shows **Due soon**, no notification.
5. Reboot the phone with a reminder pending → it still fires.
6. Demo phone: grant "Alarms & reminders" and turn off battery optimisation for JebKharch.
