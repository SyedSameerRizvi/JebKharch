<p align="center">
  <a href="https://jugaar-app.jebkharch-bot.workers.dev">
    <img src="docs/readme/banner.webp" alt="Jugaar. Mahina lamba, jeb choti? Jugaar hai na! Three app screens rise out of a denim pocket." width="100%">
  </a>
</p>

<h1 align="center">Jugaar</h1>

<p align="center">
  <b><i>"Mahina lamba, jeb choti? Jugaar hai na!"</i></b><br>
  Long month, small pocket? Jugaar has you covered.
</p>

<p align="center">
  <a href="https://jugaar-app.jebkharch-bot.workers.dev"><img alt="Open the web app" src="https://img.shields.io/badge/Open_the_web_app-9DBEF5?style=for-the-badge&logo=googlechrome&logoColor=15203A"></a>
  <a href="https://jugaar.jebkharch-bot.workers.dev"><img alt="Download for Android" src="https://img.shields.io/badge/Download_for_Android-FFB35C?style=for-the-badge&logo=android&logoColor=15203A"></a>
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-17181C?style=flat-square&logo=flutter&logoColor=9DBEF5">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-17181C?style=flat-square&logo=dart&logoColor=9DBEF5">
  <img alt="SQLite" src="https://img.shields.io/badge/SQLite-17181C?style=flat-square&logo=sqlite&logoColor=9DBEF5">
  <img alt="Supabase" src="https://img.shields.io/badge/Supabase-17181C?style=flat-square&logo=supabase&logoColor=9DBEF5">
  <img alt="Cloudflare Workers" src="https://img.shields.io/badge/Cloudflare_Workers-17181C?style=flat-square&logo=cloudflare&logoColor=FFB35C">
</p>

---

## Scene kya hai?

It's the 18th. Your allowance is almost gone, an assignment is due, and Netflix just renewed.

Other apps tell you where your money **went**. **Jugaar tells you how to make it last.** Enter your allowance and monthly costs, and you get one number: **what you can spend today.**

Made for students in Pakistan, useful for anyone whose money has to last the month.

<p align="center"><img src="docs/readme/screens.webp" alt="Four app screens: today's limit, monthly costs, the Le lun price check, and reminders" width="100%"></p>

- **Home:** aaj ka limit, in one look
- **Kharcha:** every cost, and what dropping it gives you
- **Le lun?:** check before you buy
- **Reminders:** deadlines, before they bite

## Jebby se milo

<table>
  <tr>
    <td width="36%" valign="top"><img src="docs/readme/jebby.webp" alt="Jebby answers whether to keep Spotify, using the user's own numbers"></td>
    <td valign="top">
      <p align="center"><img src="https://i.giphy.com/media/v1.Y2lkPTc5MGI3NjExcmpoZTc5aDF1OTZxdGJrMHE0YjJiamJnbHY4ZWFjd2JmY3BzcjYyNiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/Tz30dcgKE3GCTYpxol/giphy.gif" alt="A small pixel robot standing in front of ones and zeros" width="260"></p>
      <p><b>Jebby is a pocket with a face</b>, and the friend who tells you the truth about your Spotify.</p>
      <blockquote><b>You:</b> Spotify rakhun ya chor dun?<br><br><b>Jebby:</b> Chor de yaar, Spotify Rs 350 ka non essential hai. Usay drop karne par tera roz ka limit Rs 1,223 ho jayega, abhi Rs 1,196 hai, so music thora ads ke saath sahi hai fr.</blockquote>
      <ul>
        <li>Talks in Roman Urdu and English</li>
        <li>Knows your costs, so you never retype them</li>
        <li><b>The app does the maths, the AI only does the talking</b></li>
        <li>No internet? It still answers, with built-in replies</li>
      </ul>
    </td>
  </tr>
</table>

## Apna vibe chuno

Four looks, one tap: **Night denim**, **Clean**, **Rooh Afza** and **Pista**.

<p align="center"><img src="docs/readme/themes.webp" alt="The home screen in four colour themes: dark blue, white, pink and green" width="100%"></p>

## What it does

| Feature | How it helps |
|---|---|
| **Daily limit** | What is left, divided by the days left in the month |
| **Monthly costs** | Tap Bykea, Netflix, Foodpanda and more, then fix the amount |
| **One-time costs** | A movie ticket counts this month only |
| **Le lun?** | Type a price and see your new daily limit. Nothing is saved |
| **Add from chat** | "naya kharcha 2000 Turf ka", then tap Confirm |
| **Reminders** | Phone notifications that work offline. On the web they ring while the page is open |
| **Backup** | Optional account, encrypted before it leaves your device |

## Teri jeb, teri marzi

- **Your data lives on your phone.** No SMS reading, no bank access, no analytics. No account needed.
- **Backups are locked with your password.** Even we can't read them.
- **Jebby is optional.** If you allow AI replies, your allowance, costs and last 10 messages go through our server to OpenAI, which can keep them for up to 30 days. Reminders, name and email are not attached.

## How it works

```mermaid
flowchart LR
    A["Jugaar<br>Android + web"] --> B[("SQLite<br>on your device")]
    A -- "budget + recent messages,<br>only if you allow it" --> C["Cloudflare Worker<br>holds the key, checks replies"]
    C --> D["OpenAI"]
    A -- "encrypted backup,<br>only if you sign up" --> E[("Supabase")]
```

| Folder | What is inside |
|---|---|
| [`lib/`](lib) | The app: screens, database, reminders, encryption |
| [`worker/`](worker) | Jebby's server: prompt, guardrails, rate limit |
| [`web_app/`](web_app) | The same app, built for the browser |
| [`site/`](site) | The download page |
| [`test/`](test) | Flutter tests |

## Run it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) and an Android phone or emulator.

```bash
git clone https://github.com/SyedSameerRizvi/JebKharch.git
cd JebKharch
flutter pub get
flutter run
```

This runs with Jebby's offline replies. For live AI replies, set up your own copy of [`worker/`](worker) and pass its address and token:

```bash
flutter run --dart-define=BOT_URL=<your worker address> --dart-define=BOT_TOKEN=<your token>
```

Run the tests:

```bash
flutter test
cd worker && node --test
```

<details>
<summary><b>Why does the code say JebKharch?</b></summary>
<br>
That was our first name: <i>jeb kharch</i> means pocket money. The app became Jugaar during the hackathon. The internal name stayed, so nobody loses their data in an update.
</details>

## Built by

<table>
  <tr>
    <td align="center"><b>Syed Sameer Rizvi</b><br><br><a href="https://www.linkedin.com/in/syed-sameer-rizvi">LinkedIn</a></td>
    <td align="center"><b>Hanzala Rashid</b><br><br><a href="https://www.linkedin.com/in/hanzala-rashid/">LinkedIn</a></td>
  </tr>
</table>

<p align="center"><br><b>Jeb choti ho sakti hai, jugaar nahi.</b><br><sub>Built for a 72-hour hackathon in Pakistan, December 2026.</sub></p>
