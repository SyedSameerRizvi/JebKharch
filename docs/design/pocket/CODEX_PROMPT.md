# Master prompt for Codex: build "The Pocket" UI

You are the UI developer for JebKharch, a Flutter app for Pakistani students. The human has approved a design called **The Pocket**. Build it across the whole app so that it looks like a shipped product and feels smooth on a real Android phone.

Work in this repo. Read `AGENTS.md` first: it is the source of truth for product rules. This file is the source of truth for the look and motion. If they clash on looks, this file wins, and you update `AGENTS.md` section 12 in the same PR. If they clash on product, data or privacy, `AGENTS.md` wins.

## 1. The idea

A student's pocket money lives in a pocket. The pocket is the mascot, the bot and the main gauge of the app.

- Today's limit is a banknote sticking out of the pocket.
- The pocket smiles when the budget is fine and frowns, red and empty, when the user is over budget.
- Costs are slips of paper that go into the pocket.

The biggest number on Home is **what the user can spend today**, not what is already gone. That is the pitch: "JebKharch tells you how to make it last."

**The moment that must be perfect:** on stage, with a Rs 25,000 allowance and Netflix, Spotify and Bykea added, someone types "naya kharcha 20000 Trip ka add kar" in the Bot tab and taps Confirm. In the Bot header, the limit counts down and the pocket's face changes. Then they open Home and watch the note sink into the pocket as it turns red.

## 2. Reference files

Open every PNG before you write code. The HTML beside each one has exact sizes, colours and SVG paths at 390 x 844; copy values from it. Names and amounts in them are samples. The chat line in `5-bot` ("naya kharcha 2000 Turf ka") does not bring up the confirm card in today's app: the parser needs an add word, such as "add kar". That is a known logic issue outside this job; do not change `lib/bot/actions.dart`.

| Screen | Reference |
|---|---|
| Home | `docs/design/pocket/1-home.png` |
| Home, over budget | `docs/design/pocket/2-home-over-budget.png` |
| Kharcha | `docs/design/pocket/3-kharcha.png` |
| Reminders | `docs/design/pocket/4-reminders.png` |
| Bot | `docs/design/pocket/5-bot.png` |

Match composition, proportions, colour and type. Exact pixel parity is not needed: real data, small phones and large text come first.

## 3. Start

1. `git fetch`, then `git switch -c feat/pocket-ui origin/Development-Branch`. The files in `docs/design/pocket/` and the new `HANDOFF.md` entry may be uncommitted: keep them and commit them first.
2. Run `flutter analyze` and `flutter test` before you change anything, so you know the baseline.
3. Read `lib/theme.dart`, every file in `lib/screens/`, `lib/bot/greetings.dart`, `lib/bot/snapshot.dart`, `lib/models/` and `test/`.

## 4. Do not change

- **Logic and data:** the database, providers, accounts, encryption, backup, the Worker, Supabase, the bot prompt, what is sent to the bot, and notification scheduling. This is a UI job. The only new logic allowed is the small display helpers named below.
- **Money:** integers only. Use `BotSnapshot`, `dailyLimit`, `percentOfAllowance` and `formatRs`. Never write a second version of the maths, and never use `double` for a rupee amount.
- **Nothing is automated.** An expense from chat is saved only after Confirm.
- **Privacy:** no new network calls, analytics or runtime font downloads. Keep the consent dialog, `botReceives` and the privacy policy word for word.
- **Hidden demo switch:** long-pressing the "JebKharch" title on Home toggles demo mode. Keep it.
- **Account button** on all four tabs, hidden when `cloudProvider` is null.
- **Backup card** ("Wanna save all this?") on Home under the same conditions. It is part of the demo.
- **Every confirm dialog, error message, loading state and retry** that exists today.

## 5. Design system

Put all of it in `lib/theme.dart`. Screens read from the theme, with no loose hex values.

**Colour**

| Name | Hex | Use |
|---|---|---|
| ground | `#0A1A15` | Screen background |
| panel | `#12291F` | Cards, nav bar, input fields |
| line | `#234637` | Quiet outlines |
| text | `#EFFBF4` | Main text |
| muted | `#9DBDAE` | Secondary text |
| mint | `#54F5AF` | Pocket, main button, selected state |
| deep mint | `#1FC184` | Pocket lip and shadow side |
| ink | `#06251A` | Text on mint, note, coral or slips |
| note | `#FFF3C4`, edge `#D9BF6A` | The banknote and anything that is money in hand |
| coral | `#FF8A70`, shade `#D9583F` | Over budget, errors, overdue. Set as `colorScheme.error` |
| slips | `#FFF3C4`, `#BFF7DC`, `#FFD3C7` | Kharcha slips, repeating in this order |

Flat colour only: no gradients, glass, glow or blurred shadows. Normal text needs at least 4.5:1 contrast.

**Type**

- **Baloo Bhaijaan 2** (ExtraBold) for titles and amounts. **Figtree** (400 to 700) for everything else.
- Bundle the font files under `assets/fonts/`, with their OFL licence files, and declare them in `pubspec.yaml`. Do not add `google_fonts`: it downloads at runtime.
- Check on a device that the bold weights really render bold, and that Baloo's tall letters are not clipped.
- Sizes: hero 74, large amount 52, title 28, card amount 28, body 16, small 14. Nothing below 13.

**Shape and spacing:** 20 px side gutters. Full-pill main buttons 54 high. Cards 18 to 20 radius, slips 14, note 12. Touch targets at least 48 x 48.

**Icons:** rounded Material icons in the nav and buttons, replacing the emoji there. Keep the emoji that users pick for their own costs, and the emoji in copy.

## 6. The pocket

Build one `Pocket` widget and painter, and use it everywhere: Home, the Bot header, Reminders, onboarding, empty states and the app icon. It replaces `PocketAvatar`. Draw it with `CustomPainter` from the paths in `1-home.html`, scaled from a 342 x 250 box. No image files, Lottie or Rive.

| Mood | When | Look |
|---|---|---|
| Happy | Costs under 60% of allowance | Mint, open eyes, smile |
| Worried | 60% to 100% | Mint, smaller eyes, flat mouth |
| Broke | Over budget | Coral, short eyes, frown |
| Waiting | No allowance set yet | Mint, smile, no note |

Put the mood choice in one small pure function with a unit test covering 59%, 60%, 100% and over 100%. It must treat Rs 0 free as Worried, not Broke. Decide Broke from `overBy`, not from the rounded percentage.

**Note height:** the note rises with the share of the allowance still free. Its amount must always be fully readable above the lip, even at the lowest position. The mockup shows 52% free.

The painter interpolates between moods, so the mouth, eyes and colour morph rather than swap.

## 7. Screens

**Shell.** Keep `NavigationBar` and `IndexedStack` (tabs keep their scroll and draft text). Four tabs: Home, Kharcha, Reminders, Bot, with a mint pill behind the selected icon. Dark status and navigation bar styling, edge to edge, no content under the system bars.

**Home** (`1-home`, `2-home-over-budget`), top to bottom:
1. Title and account button.
2. One short greeting line. Add a function beside `greeting()` that returns only the hello and the vibe, with no numbers, because the note already shows them. Leave `greeting()` alone for the chat.
3. The pocket with the note: "Aaj ka limit", the amount, "14 din baaki" ("Aakhri din" on the last day).
4. The bar: fixed against free.
5. The next deadline, one row that opens the Reminders tab. With none: "Koi deadline nahi abhi. Chill 😌".
6. The main button "Bot se poocho".
7. The backup card, when it applies.

Over budget: "Budget se upar" and the shortfall in coral above the Broke pocket, with a small moth flying out. The deadline row becomes the biggest cost, for example "Petrol chora to Rs 214/day", using `dailyIfDropped`; tapping it opens that cost. If dropping it still leaves Rs 0/day, show only its name and cost and promise nothing. The button reads "Kya cut karun?". Both buttons only open the Bot tab; neither sends a message.

No allowance: the Waiting pocket, "Allowance set nahi hai" and a button to the Kharcha tab. Allowance but no costs: the full note, and a prompt to add the first cost.

**Kharcha** (`3-kharcha`). Total, "48% of Rs 25,000" and an Edit button. Costs are overlapping paper slips tilted by 1 or 2 degrees, each with emoji, name, amount and "Chora to Rs 1,285/day". Hide that line when no allowance is set or the result is Rs 0. The mint pocket edge is fixed at the bottom and holds the "Jeb mein kharcha daalo" button, with its "+" icon.
- It is a real scrolling list: it must work with 0, 1, 3 and 30 costs, and slips scroll behind the pocket edge.
- At large text sizes, drop the tilt and overlap and let slips grow. Never cut off a name or amount.
- The bin icon leaves the slip. Tapping a slip opens the edit form, which gets a "Delete kharcha" button with the same confirm dialog.

**Reminders** (`4-reminders`). "Sab se pehle" with the next deadline and a small pocket, then the list. Each row shows a tile with the days left, title, type, date and a done button. Tiles read "2 din", "Aaj", "Kal" or "Late" (coral). Count calendar days in one pure function with a unit test, including 11:59 PM tonight and the end of a month. "Due soon" must stay visible as it is today. Done items go to the bottom with a line through them. Tapping a row edits it; deleting moves into the edit form, with the same confirm dialog.

**Bot** (`5-bot`). This is the hero screen, so spend the most care here.
- Header: the live pocket with its current mood, "JebKharch Bot", the existing status line, and today's limit (or the shortfall in coral). Keep Clear chat and the account button; the mockup leaves them out, so fit them in, for example on a second line.
- The user's messages are mint bubbles on the right. The bot's replies are plain text on the left, 17 px.
- **Comparison tiles** "Rakho Rs 928 / Chor do Rs 1,142": show them under the newest bot reply only when the user asked about keeping or dropping one of their own costs. Match the cost name in Dart, sharing the matching already in `fallbackReply` instead of copying it. Take both numbers from the snapshot as it was when the question was sent. Keep the tiles in memory only: never save them, never send them, and remove them when the next message goes out or the budget changes. Unit-test the match.
- The confirm card looks like a banknote: the existing summary text, with Confirm and Cancel.
- While waiting, the pocket looks around and three dots move. Keep the "Thinking…" label for screen readers.
- Keep day dividers, suggested questions, the draft text rules, the 500 character limit and the offline behaviour.

**Screens without a mockup.** Design these yourself in the same language. Keep all their behaviour and wording.
- **Welcome and login:** the pocket at the top, filled rounded fields, one mint button, quiet links, "Continue without an account" at the bottom. The pocket shrinks away when the keyboard opens.
- **Onboarding:** step 1 asks for the allowance, and a blank note takes the amount as it is typed. In step 2, each cost the user picks drops into the pocket, and the limit updates live. It must still take about 30 seconds.
- **Add and edit forms:** live preview of the slip or the date tile. Use a bottom sheet for editing the allowance or a quick cost if it keeps the same checks and messages.
- **Account, recovery code, privacy:** calm grouped rows with no mascot clutter. Privacy text stays easy to read.
- **Dialogs, snackbars, empty, loading and error states:** all themed. No default purple, grey or white Material surfaces anywhere.

## 8. Motion and feel

Use only Flutter's own animation tools. Every animation explains a change; nothing moves just to decorate.

| What | How |
|---|---|
| Daily limit changes | The amount counts to the new value, the note slides, the bar resizes: 600 ms, `easeOutCubic` |
| Mood changes | Face and colour morph together: 450 ms |
| Over budget | The note sinks, the pocket shakes once, the moth flies out, light haptic |
| Cost added | The new slip slides down into place: 350 ms |
| Cost deleted or reminder done | The row collapses or moves down; the others close the gap: 250 ms |
| Reminder ticked | The check draws itself, light haptic |
| Bot reply arrives | Fades and rises 8 px: 200 ms. No fake typing |
| Button press | Scales to 0.97 and back: 100 ms |
| Screen push | One shared transition from the theme; Android's predictive back must work |

Rules:
- **Show changes when they can be seen.** Tabs stay mounted, so a change made in the Bot tab would animate on Home while hidden. Home keeps the last values it showed and animates to the new ones when its tab opens. On first launch it shows the final values at once.
- **Interruptible:** a new value during an animation continues from the current position, never jumps.
- **Never blocking:** taps work during every animation.
- **Reduced motion:** when `MediaQuery.disableAnimationsOf(context)` is true, go straight to the final state.
- **Nothing loops forever** except the waiting dots and the pocket looking around while a reply is on its way. Endless animations drain the battery and hang `pumpAndSettle` in tests.
- **Haptics:** Flutter's `HapticFeedback`, on confirm, reminder done and going over budget only.

## 9. Smoothness

- Check on a **profile build** (`flutter run --profile`), on a real phone if one is connected. Target: no dropped frames while switching tabs, scrolling 30 costs and 100 messages, and playing the pocket animation.
- Put the pocket in a `RepaintBoundary`, drive the painter with `repaint:`, and do not rebuild the whole screen on each tick.
- Use builder lists for costs, reminders and messages. Watch only the provider values a widget needs.
- No white flash at launch, no jump when fonts load, no flicker of "Allowance set nahi hai" while data loads, and no spinner for anything that takes under 200 ms.
- The chat input stays above the keyboard, and the newest message stays visible when it opens.

## 10. Icon, splash and notification

- **App icon:** the happy pocket on `#0A1A15`, as an adaptive icon plus the old sizes. Generate the files once; do not add an icon package.
- **Splash:** ground colour with the pocket, in light and dark system themes and on Android 12+. No white frame.
- **Notification icon:** a white pocket silhouette on transparent, as a drawable. Point `AndroidInitializationSettings` at it, and change nothing else in `lib/services/notifications.dart`. The release build can strip a drawable that is only named in Dart, so protect it with `res/raw/keep.xml`, then check a notification in a **release** build.

## 11. Accessibility

- Works at 360 dp wide with 2x text: nothing clipped or overlapping, and everything reachable by scrolling. Hero amounts may shrink to fit on one line.
- The pocket has one spoken label, such as "Aaj ka limit Rs 928, 14 din baaki". Its drawing is hidden from screen readers, and the counting number is not read out at every step.
- Never show a state by colour alone. Mood, overdue and over budget always have words too.
- Long names, Rs 1,000,000 amounts, missing emoji and Urdu text all render properly.

## 12. Tests

- Existing tests protect behaviour. Do not delete one or weaken what it checks. Update a finder only where this prompt changes visible text, such as "Ask the bot" becoming "Bot se poocho", or the Home totals.
- Keep `NavigationBar`, the "Account", "Send" and "Clear chat" tooltips, `FilledButton` for Confirm and `TextButton` for Cancel. The tests find them that way.
- Add tests for: mood thresholds, days-left labels, the cost-question match, the short greeting, Home in its four states, Kharcha with 0 and 30 costs, and every changed screen at 360 dp with 2x text.
- Add one test that a Confirm in chat changes the limit in the Bot header, and then on Home once Home is opened.

## 13. Order of work

Commit after each step, with the app working every time. The feature freeze is **Sun 20 Dec, 4 PM PKT**, so this order keeps the demo safe if time runs out.

1. Theme, fonts, `Pocket` widget, shell.
2. Home in all its states.
3. Bot. **Open the first PR here.**
4. Kharcha and Reminders, with their forms.
5. Onboarding and login.
6. Icon, splash, notification icon.
7. Account, recovery code, privacy, dialogs.
8. Final pass for smoothness, large text and reduced motion. **Second PR**, on a new branch if the first is already merged.

If you run short of time, cut from the bottom of the section 8 table, never from sections 4, 9 or 11.

## 14. Done means

- `flutter analyze` is clean, `flutter test` is green, and `flutter build apk --debug` and a release build both work.
- You ran the app on the emulator or phone, opened every screen, and compared the five main screens with the PNGs side by side. Fix what differs, then compare again.
- You ran the stage moment in section 1 from start to finish, and the 1-minute demo reminder still fires.
- You checked: fresh install, no allowance, no costs, over budget, last day of the month, offline, reduced motion and 2x text.
- Screenshots of every screen are in the PR, taken with made-up data.
- `AGENTS.md` section 12 and `HANDOFF.md` are updated: done, left, how to test on a phone.
- Open the PRs to `Development-Branch`. If `gh` is missing, push and give the compare link. A human merges. No AI attribution anywhere.

Report honestly: name anything you did not finish or could not check, such as smoothness on a real phone.

Make sensible choices on small things and keep going. Stop and ask only if something here would change data, privacy or the maths.
