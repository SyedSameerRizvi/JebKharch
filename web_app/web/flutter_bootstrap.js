{{flutter_js}}
{{flutter_build_config}}

// Wide screens show the app in a phone-sized frame next to the intro.
const framed = window.innerWidth >= 900;
document.documentElement.classList.toggle("framed", framed);

const banner = document.getElementById("banner");
let hide;
function say(title, body, ms) {
  clearTimeout(hide);
  banner.querySelector("b").textContent = title;
  banner.querySelector("span").textContent = body;
  banner.hidden = false;
  if (ms) hide = setTimeout(() => (banner.hidden = true), ms);
}
banner.querySelector("button").onclick = () => (banner.hidden = true);

let told = false;
window.jugaarReminderSet = () => {
  if (told) return;
  told = true;
  say("Reminder set", "Keep this page open. A browser can't ring once it's closed.", 7000);
  if (!("Notification" in window) || Notification.permission === "denied") return;
  // Android browsers only show notifications through a service worker.
  navigator.serviceWorker?.register("alerts_sw.js").catch(() => {});
  if (Notification.permission === "default") Notification.requestPermission();
};

window.jugaarAlert = async (title, body) => {
  say(title, body);
  if (!("Notification" in window) || Notification.permission !== "granted") return;
  const worker = await navigator.serviceWorker?.getRegistration("alerts_sw.js");
  if (worker) worker.showNotification(title, { body, icon: "icons/Icon-192.png" }).catch(() => {});
};

window.addEventListener("flutter-first-frame", () => document.getElementById("loading").remove());

_flutter.loader.load({
  config: {
    // Emoji and Urdu fonts come through our server, so Google sees no visitors.
    fontFallbackBaseUrl: "/fonts/",
    ...(framed && { hostElement: document.getElementById("app") }),
  },
});
