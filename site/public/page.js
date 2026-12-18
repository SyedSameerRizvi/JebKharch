// Same file in web_app/web and site/public: change both.
// The scene around the app on wide screens: money falls into the footer pocket,
// and Jebby watches the pointer. Nothing here touches the app or its data.
(() => {
  const canvas = document.getElementById("rain");
  const eyes = document.getElementById("eyes");
  const jebby = document.getElementById("jebby");
  const ctx = canvas.getContext("2d");
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  const mouse = { x: -999, y: -999 };
  const burst = [];
  let w, h, texts, last = 0, drops = [];

  const drop = (y) => ({
    x: Math.random() * w, y, vx: 0, vy: 26 + Math.random() * 44,
    size: 9 + Math.random() * 13, turn: Math.random() * 6, spin: 0.8 + Math.random() * 1.8,
    tilt: Math.random() * 6, note: Math.random() < 0.35, alpha: 0.2 + Math.random() * 0.45,
  });

  function resize() {
    const sameWidth = w === innerWidth; // a phone hiding its address bar
    const ratio = Math.min(devicePixelRatio || 1, 2);
    w = innerWidth; h = innerHeight;
    canvas.width = w * ratio; canvas.height = h * ratio;
    ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
    if (!sameWidth) drops = Array.from({ length: Math.round((w * h) / 34000) }, () => drop(Math.random() * h));
    draw();
  }

  function paint(d) {
    ctx.save();
    ctx.translate(d.x, d.y);
    ctx.rotate(d.note ? d.tilt : 0.2);
    // Fade out behind the words, so they stay easy to read.
    const gap = Math.min(...texts.map((r) =>
      Math.hypot(Math.max(r.left - d.x, 0, d.x - r.right), Math.max(r.top - d.y, 0, d.y - r.bottom))));
    ctx.globalAlpha = d.alpha * Math.min(0.15 + gap / 90, 1);
    ctx.lineWidth = 2;
    const flip = Math.cos(d.turn); // turning in the air
    if (d.note) {
      ctx.scale(1, 0.35 + 0.65 * Math.abs(flip));
      ctx.strokeStyle = "#9DBEF5";
      ctx.strokeRect(-d.size * 1.5, -d.size * 0.8, d.size * 3, d.size * 1.6);
      ctx.beginPath(); ctx.arc(0, 0, d.size * 0.35, 0, 7); ctx.stroke();
    } else {
      ctx.scale(Math.max(Math.abs(flip), 0.12), 1);
      ctx.fillStyle = "#FFB35C"; ctx.strokeStyle = "#DE8A45";
      ctx.beginPath(); ctx.arc(0, 0, d.size, 0, 7); ctx.fill(); ctx.stroke();
    }
    ctx.restore();
  }

  function draw() {
    ctx.clearRect(0, 0, w, h);
    texts = [...document.querySelectorAll("header, .quiet")].map((e) => e.getBoundingClientRect()); // they scroll
    drops.forEach(paint);
    burst.forEach(paint);
  }

  function step(now) {
    const t = Math.min((now - last) / 1000, 0.05);
    last = now;
    for (const d of drops) {
      const dx = d.x - mouse.x, dy = d.y - mouse.y, near = Math.hypot(dx, dy);
      if (near < 130) d.vx += (dx / (near || 1)) * (130 - near) * 6 * t; // the pointer blows them aside
      d.vx *= 1 - 1.5 * t;
      d.x += d.vx * t; d.y += d.vy * t;
      d.turn += d.spin * t; d.tilt += d.spin * 0.15 * t;
      if (d.y > h + 30 || d.x < -60 || d.x > w + 60) Object.assign(d, drop(-30));
    }
    for (const d of burst) {
      d.vy += 900 * t; d.x += d.vx * t; d.y += d.vy * t; d.turn += 9 * t;
    }
    for (let i = burst.length; i--;) if (burst[i].y > h) burst.splice(i, 1);
    draw();
    if (running()) requestAnimationFrame(step); else active = false;
  }

  let active = false;
  const running = () => !still.matches && !document.hidden && document.documentElement.classList.contains("framed");
  function start() {
    if (active || !running()) return;
    active = true;
    last = performance.now();
    requestAnimationFrame(step);
  }

  addEventListener("pointermove", (e) => {
    mouse.x = e.clientX; mouse.y = e.clientY;
    const box = jebby.getBoundingClientRect();
    if (!box.width) return;
    const dx = e.clientX - (box.x + box.width / 2), dy = e.clientY - (box.y + box.height * 0.45);
    const far = Math.hypot(dx, dy) || 1, reach = Math.min(far / 25, 9);
    eyes.style.transform = `translate(${(dx / far) * reach}px, ${(dy / far) * reach}px)`;
  }, { passive: true });

  const blink = () => eyes.animate([{ scale: "1 1" }, { scale: "1 .1" }, { scale: "1 1" }], 180);
  setInterval(() => { if (running()) blink(); }, 4200);

  jebby.addEventListener("click", () => {
    if (still.matches) return;
    blink();
    const box = jebby.getBoundingClientRect();
    for (let i = 0; i < 22; i++) {
      burst.push({
        ...drop(box.y + 10), x: box.x + box.width * (0.2 + Math.random() * 0.6), alpha: 1, note: i % 5 === 0,
        vx: (Math.random() - 0.5) * 520, vy: -380 - Math.random() * 420,
      });
    }
  });

  addEventListener("resize", resize);
  document.addEventListener("visibilitychange", start);
  still.addEventListener("change", start);
  resize();
  // flutter_bootstrap.js decides whether this is a wide screen.
  addEventListener("load", () => { resize(); start(); });
})();
