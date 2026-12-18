// Copies the phone app's code (../lib) into lib/shared, swaps the few parts a
// browser cannot run, and builds build/web. The phone app is never changed.
import { cpSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { execSync } from "node:child_process";
import { fileURLToPath } from "node:url";

process.chdir(fileURLToPath(new URL("..", import.meta.url)));
const shared = "lib/shared";
rmSync(shared, { recursive: true, force: true });
cpSync("../lib", shared, { recursive: true });
rmSync(`${shared}/main.dart`);
cpSync("../assets/fonts", "assets/fonts", { recursive: true });

// Every swap must hit, so a change in ../lib cannot slip past unnoticed.
function swap(file, pairs) {
  let s = readFileSync(`${shared}/${file}`, "utf8").replaceAll("\r\n", "\n");
  for (const [from, to] of pairs) {
    if (!s.includes(from)) throw new Error(`${file}: not found: ${from}`);
    s = s.replaceAll(from, to);
  }
  writeFileSync(`${shared}/${file}`, s);
}

writeFileSync(`${shared}/services/notifications.dart`, "export '../../web_notifications.dart';\n");
swap("services/vault.dart", [
  ["import 'dart:isolate';\n", ""],
  // Browsers have no isolates. The pause lets the waiting state show first.
  ["Isolate.run(() async {", "Future.delayed(const Duration(milliseconds: 60), () async {"],
]);
swap("screens/account/account_screen.dart", [["'phone, cancel", "'browser, cancel"], ["'phone stays.'", "'browser stays.'"]]);
swap("screens/privacy/privacy_screen.dart", [
  ["saved in the app\\'s '\n        'private storage. Reminder notifications are made on the phone.'",
   "saved in '\n        'this browser\\'s storage. Anyone who uses this browser can open them. '\n        'Reminders ring only while this page is open.'"],
]);

swap("theme.dart", [[
  ".apply(bodyColor: p.text, displayColor: p.text);",
  ".apply(bodyColor: p.text, displayColor: p.text, fontFamilyFallback: ['JugaarEmoji']);",
]]);

// Wording: here the data is in a browser, not on a phone.
for (const f of readdirSync(shared, { recursive: true }).map(String).filter((f) => f.endsWith(".dart"))) {
  const path = `${shared}/${f}`;
  const s = readFileSync(path, "utf8").split("\n").map((line) => {
    if (/^\s*\/\//.test(line)) return line;
    const out = line
      .replace(/\b(O|o)n (this|your) phone/g, (_, o, w) => `${o === "O" ? "I" : "i"}n ${w} browser`)
      .replace(/\b(this|your) phone/g, "$1 browser")
      .replace("Another phone", "Another device");
    if (/['" ]phone\b/.test(out)) throw new Error(`${f}: says phone: ${line.trim()}`);
    return out;
  });
  writeFileSync(path, s.join("\n"));
}

// --no-web-resources-cdn: serve the drawing engine ourselves, not from Google.
execSync("flutter build web --release --no-web-resources-cdn", { stdio: "inherit" });
