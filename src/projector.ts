// The projector window (opened from the teacher's page, dragged to the TV): live and big.
//  - no game going: the class code, huge, so students can type it in;
//  - a Game Corner round: Classic leaderboard / Feed the 5,000 basket / Boats race;
//  - Four Corners: the question, the four corners with how many stand in each, results, winners.
// Same browser as the teacher's page, so the same sign-in and the same class (hostCode).
import "@fontsource/atkinson-hyperlegible/400.css";
import "@fontsource/atkinson-hyperlegible/700.css";
import "./projector.css";
import { initializeApp } from "firebase/app";
import { getAuth, signInAnonymously } from "firebase/auth";
import { forceWebSockets, getDatabase, ref, onValue, type Unsubscribe } from "firebase/database";
import { configFor } from "./firebase-config";
import { BOAT_NAMES } from "./mp";
import { CORNER_LABELS, FC_MAP, answerText, cornerOf } from "./classgames";
import { ALL_MONS, SPOTS } from "./fish";
import { WOLF_SKINS } from "./wolfskins";
import { breakoutOf, EXTRA_PATROLS, EXIT, LEVELS, PATROLS, TOWN_H, TOWN_W, patrolTicks } from "./egypt";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const el = (tag: string, cls = "", text = "") => { const e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; };
const fmt = (n: number) => Math.round(n).toLocaleString();

type Json = Record<string, any>;   // eslint-disable-line @typescript-eslint/no-explicit-any
// the server of the class the teacher's page has open (its code's first digit is the class hour)
const startCode = (() => { try { return localStorage.getItem("hostCode") ?? ""; } catch { return ""; } })();
// A failed WebSocket (a crowded server, a Wi-Fi blip) makes Firebase remember it and use long
// polling from then on, which school networks block, so the page never connects. Always use WebSockets.
try { localStorage.removeItem("firebase:previous_websocket_failure"); } catch { /* ignore */ }
forceWebSockets();
const app = initializeApp(configFor(startCode), "projector");
const db = getDatabase(app);
let skew = 0;
onValue(ref(db, ".info/serverTimeOffset"), (s) => (skew = Number(s.val()) || 0));
const now = () => Date.now() + skew;

let code = "";
let gc: Json | null = null;
let gcb: Json | null = null;
let corners: Json | null = null;
let wolves: Json | null = null;
let fish: Json | null = null;
let egypt: Json | null = null;
let egSpots: Record<string, Json> = {};
let egInHouse: Record<string, Json> = {};
let spots: Record<string, Json> = {};
let who: Record<string, Json> = {};
let stops: Unsubscribe[] = [];

// click the timer for one more minute (the teacher's page, open in this same browser, adds it)
$("pj-time").title = "Click to add 1 minute";
$("pj-time").onclick = () => { if (!$("pj-time").textContent) return; try { localStorage.setItem("addMinute", String(Date.now())); } catch { /* ignore */ } };
$("pj-full").onclick = () => void (document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen()).catch(() => {});

function watch(c: string) {
  stops.forEach((f) => f());
  code = c;
  const s = `sessions/${c}`;
  stops = [
    onValue(ref(db, `${s}/events/gc`), (v) => { gc = v.val(); render(); }),
    onValue(ref(db, `${s}/events/gcb`), (v) => { gcb = v.val(); render(); }),
    onValue(ref(db, `${s}/events/corners`), (v) => { corners = v.val(); render(); }),
    onValue(ref(db, `${s}/events/wolves`), (v) => { wolves = v.val(); render(); }),
    onValue(ref(db, `${s}/events/fish`), (v) => { fish = v.val(); render(); }),
    onValue(ref(db, `${s}/events/egypt`), (v) => { egypt = v.val(); render(); }),
    onValue(ref(db, `${s}/maps/168`), (v) => { egSpots = v.val() ?? {}; }),
    onValue(ref(db, `${s}/maps/169`), (v) => { egInHouse = v.val() ?? {}; }),
    onValue(ref(db, `${s}/maps/${FC_MAP}`), (v) => { spots = v.val() ?? {}; render(); }),
    onValue(ref(db, `${s}/who`), (v) => { who = v.val() ?? {}; render(); }),
    onValue(ref(db, `${s}/expires`), (v) => { if (!v.exists() || Number(v.val()) <= now()) { code = ""; render(); } }),
  ];
}

// the class the teacher's page has open (same browser); checks again when it changes
let lastCode = "";
const readCode = () => { try { return localStorage.getItem("hostCode") ?? ""; } catch { return ""; } };
async function start() {
  await signInAnonymously(getAuth(app));
  const check = () => {
    const c = readCode();
    if (c && c[0] !== (startCode[0] ?? c[0])) { location.reload(); return; }   // a class on another hour's server
    if (!startCode && c) { location.reload(); return; }
    if (c !== lastCode) { lastCode = c; if (c) watch(c); else { stops.forEach((f) => f()); stops = []; code = ""; } }
    render();
  };
  check();
  window.addEventListener("storage", check);
  setInterval(check, 1000);   // the clock, and a new class code
}

const left = (ends: number) => {
  const ms = Math.max(0, ends - now());
  return `${Math.floor(ms / 60000)}:${String(Math.floor((ms % 60000) / 1000)).padStart(2, "0")}`;
};

function render() {
  const body = $("pj-body");
  const title = $("pj-title");
  const time = $("pj-time");
  time.textContent = "";
  // the class code always shows at the top, whatever game is on
  const tag = $("pj-codetag");
  tag.hidden = !code;
  tag.replaceChildren(el("span", "pj-codetag-label", "Code"), el("span", "pj-codetag-num", code));
  if (!code) {
    title.textContent = "Road to Jerusalem";
    body.replaceChildren(el("p", "pj-big", "No class session right now."), el("p", "pj-note", "Start one on the teacher's page."));
    return;
  }
  // Escape to Egypt while it's going (and a minute after)
  if (egypt && (egypt.state !== "done" || now() - Number(egypt.ends ?? egypt.t ?? 0) < 60000)) {
    renderEgypt(body, title, time);
    return;
  }
  // Fishers of Men while it's going (and a minute after)
  if (fish && (fish.state !== "done" || now() - Number(fish.ends ?? fish.t ?? 0) < 60000)) {
    renderFish(body, title, time);
    return;
  }
  // Wolves Among the Sheep while it's going (and a minute after)
  if (wolves && (wolves.state !== "done" || now() - Number(wolves.t ?? 0) < 60000)) {
    renderWolves(body, title, time);
    return;
  }
  // Four Corners comes first while it's going
  const cornersOn = !!corners && (corners.state !== "done" || now() - Number(corners.t ?? 0) < 60000);
  const roundLive = !!gc && gc.state === "live" && now() < Number(gc.ends);
  if (cornersOn && !(roundLive && corners!.state === "done")) {
    renderCorners(body, title, time);
    return;
  }
  if (gc && (gc.state === "live" || now() - Number(gc.ends ?? 0) < 5 * 60000)) {
    renderRound(body, title, time);
    return;
  }
  title.textContent = "Road to Jerusalem";
  const n = Object.keys(who).length;
  body.replaceChildren(
    el("p", "pj-label", "Class code"),
    el("p", "pj-code", code),
    el("p", "pj-note", "Open the game and type this code."),
    el("p", "pj-count", `👥 ${n} ${n === 1 ? "student" : "students"} in class`),
  );
}

function renderRound(body: HTMLElement, title: HTMLElement, time: HTMLElement) {
  const live = gc!.state === "live" && now() < Number(gc!.ends);
  time.textContent = live ? `⏱ ${left(Number(gc!.ends))}` : "Time's up!";
  const b = gcb && gcb.id === gc!.id ? gcb : null;
  const mode = gc!.mode ?? "classic";
  if (mode === "feed") {
    title.textContent = `🍞 Feed the 5,000 · ${gc!.title}`;
    const total = Number(b?.total) || 0;
    const goal = Number(gc!.goal) || 5000;
    const pct = Math.min(100, (total / goal) * 100);
    const bar = el("div", "pj-bar");
    const fill = el("div", "pj-fill");
    fill.style.width = `${pct}%`;
    bar.append(fill);
    const crowd = el("p", "pj-crowd", "🧑".repeat(Math.max(0, 20 - Math.floor(pct / 5))) + "😋".repeat(Math.floor(pct / 5)));
    body.replaceChildren(
      el("p", "pj-big", total >= goal ? "🎉 Everyone ate and was full!" : `${fmt(total)} of ${fmt(goal)} people fed`),
      bar, crowd,
      el("p", "pj-note", "Every right answer feeds more people. Work together!"),
    );
    return;
  }
  if (mode === "boats") {
    title.textContent = `⛵ Boats on the Lake · ${gc!.title}`;
    const t: number[] = Array.isArray(b?.teamTotals) ? b!.teamTotals.map(Number) : [0, 0];
    const max = Math.max(1, t[0], t[1]);
    const storm = b?.storm && now() < Number(b.storm.until) ? Number(b.storm.team) : -1;
    const lanes = el("div", "pj-lanes");
    [0, 1].forEach((i) => {
      const lane = el("div", `pj-lane pj-lane${i}`);
      const boat = el("span", "pj-boat", storm === i ? "⛈️⛵" : "⛵");
      boat.style.left = `calc(${(t[i] / max) * 85}% )`;
      lane.append(el("span", "pj-lane-name", `${BOAT_NAMES[i]}: ${fmt(t[i])}`), boat);
      lanes.append(lane);
    });
    const lead = t[0] === t[1] ? "It's tied!" : `${BOAT_NAMES[t[0] > t[1] ? 0 : 1]} is ahead!`;
    body.replaceChildren(el("p", "pj-big", live ? lead : t[0] === t[1] ? "It's a tie!" : `🏆 ${BOAT_NAMES[t[0] > t[1] ? 0 : 1]} wins!`), lanes);
    return;
  }
  title.textContent = `📜 ${gc!.title}`;
  const ol = el("ol", "pj-board");
  for (const p of (Array.isArray(b?.top) ? b!.top : []).slice(0, 5)) {
    const li = el("li");
    li.append(el("span", "", String(p.n)), el("strong", "", `⭐ ${fmt(Number(p.pts))}`));
    ol.append(li);
  }
  body.replaceChildren(el("p", "pj-big", live ? "Leaderboard" : "Final scores"), ol);
}

function renderWolves(body: HTMLElement, title: HTMLElement, time: HTMLElement) {
  const g = wolves!;
  title.textContent = "🐺🐑 Wolves Among the Sheep";
  const names: Record<string, string> = g.names ?? {};
  const asleep: Record<string, Json> = g.asleep ?? {};
  const nm = (u: string) => String(names[u] ?? asleep[u]?.n ?? "?");
  if (g.state === "join") {
    const n = Object.keys(names).length;
    time.textContent = `⏱ ${left(Number(g.ends))}`;
    body.replaceChildren(el("p", "pj-big", "Pick a name and a character!"), el("p", "pj-note", "The game starts soon. Keep your role a secret."),
      el("p", "pj-count", `👥 ${n} ${n === 1 ? "player" : "players"} ready`));
    return;
  }
  // the sheep's tasks bar
  const goal = Math.max(1, Number(g.tasksGoal) || 1);
  const pct = Math.min(100, Math.round((Number(g.tasksDone) || 0) / goal * 100));
  const bar = el("div", "pj-bar");
  const fill = el("div", "pj-fill");
  fill.style.width = `${pct}%`;
  bar.append(fill);
  const ghosts = Object.keys(asleep).map(nm).sort((a, b) => a.localeCompare(b));
  const alive = Object.keys(names).filter((u) => !asleep[u]).map(nm).sort((a, b) => a.localeCompare(b));
  const lists = el("div", "pj-wolf-lists");
  const col = (head: string, list: string[], cls: string) => {
    const d = el("div", `pj-wolf-col ${cls}`);
    d.append(el("p", "pj-label", `${head} (${list.length})`), el("p", "pj-wolf-names", list.join(" · ") || "—"));
    return d;
  };
  lists.append(col("🏠 Still in", alive, "alive"), col("👻 Ghosts", ghosts, "ghosts"));
  let top: HTMLElement;
  if (g.state === "done") {
    const wolvesWon = g.winner === "wolves";
    const w: string[] = (Array.isArray(g.wolves) ? g.wolves : []).map(nm);
    top = el("div");
    top.append(el("p", "pj-big", wolvesWon ? "🐺 The wolves win!" : "🐑 The sheep win!"), el("p", "pj-note", `The wolves were: ${w.join(" · ") || "—"}`));
  } else if (g.state === "meeting" || g.state === "vote" || g.state === "result") {
    if (g.state === "result" && g.result && !g.result.skipped) {
      // the same reveal as on the students' screens: voted out... was a... WOLF!/SHEEP
      const t = now() - (Number(g.ends) - 9000);
      top = el("div");
      top.append(el("p", "pj-big", `${g.result.name} was voted out.`));
      if (t > 2200) top.append(el("p", "pj-note", `${g.result.name} was a...`));
      if (t > 4600) top.append(el("p", "pj-winners", g.result.wolf ? "🐺 WOLF!" : "🐑 SHEEP"));
    } else top = el("p", "pj-big", g.state === "vote" ? "🗳️ Voting!" : g.state === "result" ? "Nobody was voted out." : "📢 Meeting in the synagogue!");
  } else top = el("p", "pj-big", now() < Number(g.starts) ? "Get ready..." : "The night has begun...");
  body.replaceChildren(top, el("p", "pj-label", `🐑 Sheep's tasks: ${pct}%`), bar, lists);
}

// ---- Escape to Egypt: the step, the class bar, the news, and the jail with whoever is in it
function skinPic(look: string) {
  const d = el("i", "pj-eg-skin");
  const i = Math.max(0, WOLF_SKINS.indexOf(look));
  d.style.backgroundImage = "url(wolfskins.png)";
  d.style.backgroundSize = `${WOLF_SKINS.length * 100}% 100%`;
  d.style.backgroundPosition = `${WOLF_SKINS.length > 1 ? (i / (WOLF_SKINS.length - 1)) * 100 : 0}% 0`;
  return d;
}
function renderEgypt(body: HTMLElement, title: HTMLElement, time: HTMLElement) {
  const g = egypt!;
  title.textContent = "🌙 Escape to Egypt";
  const names: Record<string, string> = g.names ?? {};
  const looks: Record<string, string> = g.looks ?? {};
  const jail: Record<string, number> = g.jail ?? {};
  const prog: Record<string, number> = g.jailProg ?? {};
  const safe: Record<string, boolean> = g.safe ?? {};
  const t = now();
  if (g.state === "join") {
    time.textContent = "";
    body.replaceChildren(el("p", "pj-big", "🌙 Bethlehem, at night..."), el("p", "pj-note", "Pick your character. Herod's soldiers are coming!"),
      el("p", "pj-count", `👥 ${Object.keys(names).length} ready`), recordsBoard());
    return;
  }
  if (g.state !== "done" && Number(g.ends)) time.textContent = `⏱ ${left(Number(g.ends))}`;
  const left2 = el("div", "pj-eg-main");
  let head: string;
  let pct = 0;
  let sub = "";
  if (g.state === "done") {
    head = g.winner === "family" ? "🎉 The family got away to Egypt!" : g.winner === "time" ? "🌅 The sun came up. The family hid." : "Game over.";
    sub = g.winner === "family" ? "\"Out of Egypt I called my son.\" (Matthew 2:15)" : g.winner === "time" ? `The family got ${Number(g.progress) || 0}% of the way to Egypt. Try again tomorrow!` : "";
  } else if (t < Number(g.starts)) {
    head = `Get ready... ${Math.ceil((Number(g.starts) - t) / 1000)}`;
  } else if (g.state === "jobs") {
    head = "📋 Get the family ready!";
    pct = Math.min(100, Math.round((Number(g.jobsDone) || 0) / Math.max(1, Number(g.jobsGoal) || 1) * 100));
    sub = `Jobs done: ${g.jobsDone ?? 0} of ${g.jobsGoal ?? 0}`;
  } else if (g.state === "gather") {
    head = "🏠 Everyone to the family's house!";
    pct = Math.round((Number(g.inHouse) || 0) / Math.max(1, Number(g.here) || 1) * 100);
    sub = `Inside: ${g.inHouse ?? 0} of ${g.here ?? 0}`;
  } else {
    head = `🏃 Escape! ${names[g.leader] ?? "Someone"} leads the family.`;
    const out = Object.keys(safe).length;
    pct = Math.round(out / Math.max(1, Number(g.here) || 1) * 100);
    sub = `Out of town: ${out} of ${g.here ?? 0}`;
  }
  // the teacher's chaos
  const fx: Json = g.fx ?? {};
  const alarms = [t < Number(fx.sprint) ? "⚠️ SOLDIERS RUNNING!" : "", t < Number(fx.search) ? "🔦 SEARCH PARTY!" : "", t < Number(fx.cloud) ? "☁️ CLOUDS!" : "", fx.extra ? "⚔️ 9 SOLDIERS OUT" : ""].filter(Boolean);
  if (alarms.length && g.state !== "done") left2.append(el("p", "pj-eg-alarm", alarms.join("  ")));
  left2.append(el("p", "pj-big pj-eg-head", head));
  if (g.state !== "done" && g.state !== "join" && t >= Number(g.starts)) {
    const bar = el("div", "pj-bar");
    const fill = el("div", "pj-fill");
    fill.style.width = `${pct}%`;
    bar.append(fill);
    left2.append(bar);
  }
  if (sub) left2.append(el("p", "pj-note", sub));
  left2.append(el("p", "pj-eg-points", `⭐ Class points: ${g.points ?? 0}`));
  const news: [number, string][] = Array.isArray(g.news) ? g.news : [];
  const ul = el("ul", "pj-eg-news");
  for (const [, n] of news.slice(0, 2)) ul.append(el("li", "", String(n)));
  left2.append(ul);
  // the jail
  const cell = el("div", "pj-jail");
  cell.append(el("p", "pj-jail-title", "🔒 Herod's Jail"));
  const inside = el("div", "pj-jail-in");
  const who = Object.keys(jail).sort((a, b) => Number(jail[a]) - Number(jail[b]));
  for (const u of who) {
    const d = el("div", "pj-jail-kid");
    d.append(skinPic(String(looks[u] ?? "")), el("span", "", String(names[u] ?? "?")), el("small", "pj-jail-prog", `💪 ${Number(prog[u]) || 0}/${breakoutOf(g.opts ?? {})}`));
    inside.append(d);
  }
  if (!who.length) inside.append(el("p", "pj-jail-empty", g.state === "jobs" ? "Empty! Keep it that way." : "Empty"));
  inside.append(el("div", "pj-jail-bars"));
  cell.append(inside);
  if (who.length) cell.append(el("p", "pj-jail-note", `Gate: 3 right frees one (random) · Inside: ${breakoutOf(g.opts ?? {})} right breaks out`));
  if (g.state === "done") left2.append(recordsBoard());
  // the drama map (big, on the left): the dark town, the soldiers' torches, everyone, the family
  const side = el("div", "pj-eg-side");
  side.append(left2, cell);
  const grid = el("div", "pj-eg");
  grid.append(egCanvas, side);
  body.replaceChildren(grid);
  startEgMap();
}

// ---- the drama map: drawn about 12 times a second (the rest of the screen is rebuilt on changes)
const egCanvas = document.createElement("canvas");
egCanvas.className = "pj-eg-map";
egCanvas.width = TOWN_W * 16;
egCanvas.height = TOWN_H * 16;
const egDark = document.createElement("canvas");
const egPic = new Image();
egPic.src = "egyptmap.webp";
const egTicks = [...PATROLS, ...EXTRA_PATROLS].map(patrolTicks);
let egTimer = 0;
function startEgMap() {
  if (egTimer) return;
  egTimer = window.setInterval(() => {
    if (!egCanvas.isConnected) { clearInterval(egTimer); egTimer = 0; return; }
    drawEgMap();
  }, 80);
  drawEgMap();
}
function drawEgMap() {
  const g = egypt;
  const c = egCanvas.getContext("2d");
  if (!g || !c) return;
  const T = 16, t = now();
  const W = egCanvas.width, H = egCanvas.height;
  c.fillStyle = "#05070f";
  c.fillRect(0, 0, W, H);
  if (egPic.complete && egPic.naturalWidth) c.drawImage(egPic, 0, 0, W, H);
  const dots: (() => void)[] = [];
  // the night: a dark layer with soft holes where the lights are (drawn after the dots' positions are known)
  const lights: [number, number, number][] = [];
  const light = (x: number, y: number, r: number, _tint?: string) => { lights.push([x, y, r]); };
  const fx: Json = g.fx ?? {};
  const lv = LEVELS[String(g.opts?.level ?? "normal")] ?? LEVELS.normal;
  const near = (lv.near + (t < Number(fx.search) ? 1 : 0)) * T + 8;
  // the soldiers (where the class pace puts them: the same as on every screen)
  const pace: Json | null = g.pace ?? null;
  if (pace && g.state !== "join") {
    const steps = Number(pace.steps) + ((t - Number(pace.at)) / 1000) * Number(pace.rate);
    egTicks.forEach((ticks, i) => {
      if (i >= PATROLS.length && !fx.extra) return;
      const [x, y] = ticks[((Math.floor(steps) % ticks.length) + ticks.length) % ticks.length];
      const cx = x * T + T / 2, cy = y * T + T / 2;
      light(cx, cy, near);
      dots.push(() => {
        c.fillStyle = "#e0342a";
        c.beginPath(); c.arc(cx, cy, 5, 0, Math.PI * 2); c.fill();
        c.strokeStyle = "#fff8e6"; c.lineWidth = 1.5; c.stroke();
      });
    });
  }
  // the students (and the family with the leader)
  const names: Record<string, string> = g.names ?? {};
  const jail: Record<string, number> = g.jail ?? {};
  for (const [u, p] of Object.entries(egSpots)) {
    if (!p || jail[u]) continue;
    const cx = Number(p.x) * T + T / 2, cy = Number(p.y) * T + T / 2;
    const lead = g.state === "escape" && u === g.leader;
    light(cx, cy, lead ? 34 : 18);
    dots.push(() => {
      if (lead) { c.font = "20px sans-serif"; c.textAlign = "center"; c.fillText("🫏", cx - 14, cy + 6); }
      c.fillStyle = lead ? "#ffd84a" : "#cfe3ff";
      c.beginPath(); c.arc(cx, cy, lead ? 6 : 4, 0, Math.PI * 2); c.fill();
      c.fillStyle = "#fff8e6"; c.font = "bold 11px sans-serif"; c.textAlign = "center";
      c.fillText(String(names[u] ?? "").slice(0, 8), cx, cy - 8);
    });
  }
  // the dark, with the holes
  egDark.width = W; egDark.height = H;
  const d = egDark.getContext("2d")!;
  d.fillStyle = "rgba(4,6,14,0.86)";
  d.fillRect(0, 0, W, H);
  d.globalCompositeOperation = "destination-out";
  for (const [x, y, r] of lights) {
    const gr = d.createRadialGradient(x, y, r * 0.35, x, y, r);
    gr.addColorStop(0, "rgba(0,0,0,1)");
    gr.addColorStop(1, "rgba(0,0,0,0)");
    d.fillStyle = gr;
    d.beginPath(); d.arc(x, y, r, 0, Math.PI * 2); d.fill();
  }
  c.drawImage(egDark, 0, 0);
  dots.forEach((f) => f());
  // the road out
  c.fillStyle = "rgba(120,220,120,0.35)";
  c.fillRect(EXIT.x1 * T, EXIT.y * T, (EXIT.x2 - EXIT.x1 + 1) * T, (TOWN_H - EXIT.y) * T);
  c.fillStyle = "#bff5bf"; c.font = "bold 13px sans-serif"; c.textAlign = "center";
  c.fillText("TO EGYPT ⬇", (EXIT.x1 + EXIT.x2 + 1) / 2 * T, (EXIT.y + 2) * T);
  if (g.state === "gather") {
    c.fillStyle = "#ffe36b"; c.font = "bold 14px sans-serif";
    c.fillText(`🏠 In the house: ${Object.keys(egInHouse).length}`, W / 2, 18);
  }
}

/** the best night of each class hour (kept in this browser by the teacher's page) */
function recordsBoard() {
  let recs: Json[] = [];
  try { recs = JSON.parse(localStorage.getItem("egyptRecords") ?? "[]"); } catch { /* ignore */ }
  if (demo === "egypt") recs = [{ hour: "2", won: true, points: 80, secs: 610 }, { hour: "4", won: false, progress: 72 }, { hour: "5", won: true, points: 90, secs: 702 }];
  const best: Record<string, Json> = {};
  const better = (a: Json, b: Json) => (a.won ? 1 : 0) - (b.won ? 1 : 0) || (a.won ? Number(a.points) - Number(b.points) || Number(b.secs) - Number(a.secs) : Number(a.progress) - Number(b.progress));
  for (const r of recs) if (!best[r.hour] || better(r, best[r.hour]) > 0) best[r.hour] = r;
  const rows = Object.values(best).sort((a, b) => -better(a, b));
  const box = el("div", "pj-eg-records");
  box.append(el("p", "pj-label", "🏆 Best night, by class hour"));
  if (!rows.length) box.append(el("p", "pj-note", "No nights yet. Be the first class to get the family out!"));
  rows.forEach((r, i) => {
    const m = Math.floor(Number(r.secs) / 60), sec = Number(r.secs) % 60;
    box.append(el("p", `pj-eg-rec${i === 0 ? " top" : ""}`, `${i === 0 ? "👑" : `${i + 1}.`} Hour ${r.hour}: ${r.won ? `got away! ⭐ ${r.points} points · ${m}:${String(sec).padStart(2, "0")}` : `${r.progress}% of the way`}`));
  });
  return box;
}

const monName = (id: string) => SPOTS.flatMap((s) => s.mons).find((m) => m.id === id)?.name ?? id;
function monPic(id: string) {
  const d = el("i", "pj-mon");
  const i = Math.max(0, ALL_MONS.indexOf(id));
  d.style.backgroundImage = "url(fishmons.png)";
  d.style.backgroundSize = `${ALL_MONS.length * 100}% 100%`;
  d.style.backgroundPosition = `${ALL_MONS.length > 1 ? (i / (ALL_MONS.length - 1)) * 100 : 0}% 0`;
  return d;
}
function renderFish(body: HTMLElement, title: HTMLElement, time: HTMLElement) {
  const g = fish!;
  title.textContent = "🎣 Fishers of Men";
  const board: Json[] = Array.isArray(g.board) ? g.board : [];
  const st: Json = g.stats ?? {};
  const money = (n: number) => `$${fmt(n)}`;
  if (g.state === "done") {
    time.textContent = "Time's up!";
    const top: string[] = Array.isArray(g.top) ? g.top : [];
    const pod = el("div", "pj-fish-podium");
    top.forEach((u, i) => {
      const r = board.find((x) => x.u === u);
      const p = el("div", `pj-fish-place p${i}`);
      p.append(el("span", "pj-fish-medal", ["🥇", "🥈", "🥉"][i]), el("b", "", String(r?.n ?? "?")), el("span", "", money(Number(r?.e) || 0)));
      pod.append(p);
    });
    body.replaceChildren(el("p", "pj-big", "🏆 The best fishers"), pod,
      el("p", "pj-note", `The class caught ${fmt(Number(st.caught) || 0)} Pokémon and answered ${fmt(Number(st.asked) || 0)} questions.`));
    return;
  }
  if (Number(g.ends)) time.textContent = `⏱ ${left(Number(g.ends))}`;
  // the leaderboard (money earned)
  const ol = el("ol", "pj-board pj-fish-board");
  for (const r of board.slice(0, 8)) {
    const li = el("li");
    li.append(el("span", "", String(r.n)), el("small", "pj-fish-spot", SPOTS[Number(r.spot)]?.name ?? ""), el("strong", "", money(Number(r.e) || 0)));
    ol.append(li);
  }
  if (!board.length) ol.append(el("li", "", "Answer questions at the stand to get bait!"));
  // the class's numbers
  const side = el("div", "pj-fish-side");
  const asked = Number(st.asked) || 0, right = Number(st.right) || 0;
  const stat = (k: string, v: string) => { const d = el("div", "pj-fish-stat"); d.append(el("span", "", k), el("b", "", v)); return d; };
  side.append(stat("❓ Questions answered", fmt(asked)), stat("✔ Right", asked ? `${Math.round((right / asked) * 100)}%` : "—"), stat("🐟 Pokémon caught", fmt(Number(st.caught) || 0)));
  if (st.rare && st.rare.mon) {
    const d = el("div", "pj-fish-rare");
    d.append(monPic(String(st.rare.mon)), el("span", "", `Rarest catch: ${monName(String(st.rare.mon))}`), el("small", "", `by ${st.rare.n}`));
    side.append(d);
  }
  const counts = SPOTS.map((s, i) => ({ s, n: board.filter((r) => Number(r.spot) === i).length })).filter((x) => x.n);
  if (counts.length) side.append(el("p", "pj-fish-where", counts.map((x) => `⛵ ${x.s.name}: ${x.n}`).join(" · ")));
  const missed: Json[] = Array.isArray(g.missed) ? g.missed : [];
  if (missed.length) {
    side.append(el("p", "pj-label pj-fish-mlabel", "Missed most"));
    for (const m of missed) side.append(el("p", "pj-fish-missed", `${m.q}`));
  }
  const grid = el("div", "pj-fish");
  grid.append(ol, side);
  body.replaceChildren(grid);
}

function renderCorners(body: HTMLElement, title: HTMLElement, time: HTMLElement) {
  const c = corners!;
  title.textContent = "🟥🟦 Four Corners";
  const players = Object.keys(spots);   // everyone answers; nobody is out
  const top: { n: string; s: number }[] = Array.isArray(c.top) ? c.top : [];
  const topLine = top.length ? `⭐ Most right: ${top.map((t) => `${t.n} ${t.s}`).join(" · ")}` : "";
  if (c.state === "lobby") {
    body.replaceChildren(el("p", "pj-big", "Everyone to the Four Corners room!"), el("p", "pj-note", "Stand on the color of your answer when the question comes."));
    return;
  }
  if (c.state === "done") {
    const names: string[] = Array.isArray(c.winnerNames) ? c.winnerNames : [];
    body.replaceChildren(el("p", "pj-big", "🏆 Four Corners winner" + (names.length > 1 ? "s" : "")), el("p", "pj-winners", names.join(" · ") || "—"),
      ...(top.length ? [el("p", "pj-note", `Most right: ${top.map((t) => `${t.n} ${t.s}`).join(" · ")}`)] : []));
    return;
  }
  if (c.state === "ask") time.textContent = `⏱ ${Math.max(0, Math.ceil((Number(c.ends) - now()) / 1000))}s`;
  const choices: string[] = Array.isArray(c.c) ? c.c : [];
  const counts = [0, 0, 0, 0];
  for (const uid of players) {
    const z = cornerOf(Number(spots[uid].x), Number(spots[uid].y));
    if (z >= 0) counts[z]++;
  }
  const grid = el("div", "pj-corners");
  choices.forEach((t, i) => {
    const show = c.state === "result";
    const box = el("div", `pj-corner pj-c${i}${show && i === c.a ? " right" : ""}${show && i !== c.a ? " wrong" : ""}`);
    box.append(el("span", "pj-corner-name", CORNER_LABELS[i]), el("span", "pj-corner-text", answerText(t)), el("span", "pj-corner-count", `${counts[i]} 🧍`));
    grid.append(box);
  });
  body.replaceChildren(
    el("p", "pj-q", `${c.qn}. ${c.q}`),
    grid,
    el("p", "pj-note", c.state === "result" ? `✔ ${Array.isArray(c.right) ? c.right.length : 0} got it right${topLine ? ` · ${topLine}` : ""}` : topLine),
  );
}

// ?demo=code|classic|feed|boats|corners|wolves|fish|egypt: shows made-up data, no class needed (to try it out on the TV)
const demo = new URLSearchParams(location.search).get("demo");
if (demo) {
  code = "4827";
  const t = Date.now();
  who = { a: { n: "Zena" }, b: { n: "Eli" }, c: { n: "Miriam" }, d: { n: "Gad" } };
  const qs = [{ q: "Who were the zealots?", c: ["[zealot|Jews who wanted to fight Rome]", "[soldier|Roman soldiers]", "[pharisee|Pharisees]", "[fisherman|Fishermen]"], a: 0 }];
  if (demo === "feed" || demo === "boats" || demo === "classic") {
    gc = { id: "d", state: "live", title: "The story so far", mode: demo, goal: 5000, ends: t + 150000, qs };
    gcb = { id: "d", total: 3150, teamTotals: [1840, 2210], storm: { team: 0, until: t + 8000 }, top: [{ n: "Zena", pts: 1450 }, { n: "Eli", pts: 1210 }, { n: "Miriam", pts: 980 }, { n: "Gad", pts: 640 }] };
  }
  if (demo === "fish") {
    fish = { id: "d", state: "play", ends: t + 600000, board: [{ u: "a", n: "Zena", e: 412, spot: 2 }, { u: "b", n: "Eli", e: 260, spot: 1 }, { u: "c", n: "Miriam", e: 75, spot: 0 }],
      stats: { asked: 140, right: 112, caught: 96, rare: { n: "Zena", mon: "CORSOLA", price: 30 } }, missed: [{ q: "Who were the zealots?", w: 6 }], top: [], t };
  }
  if (demo === "wolves") {
    wolves = { id: "d", state: "play", names: { a: "Lion", b: "Owl", c: "Star", d: "Bolt" }, asleep: { c: { n: "Star" } }, tasksDone: 13, tasksGoal: 30, starts: t - 5000, t };
  }
  if (demo === "egypt") {
    egypt = { id: "d", state: "jobs", names: { a: "Zena", b: "Eli", c: "Miriam", d: "Gad", e: "Levi" }, looks: { a: "NPC Tirzah", b: "Trainer_SHEPHERD", c: "NPC Miriam" },
      jail: { b: t - 20000, c: t - 5000 }, jailProg: { b: 12, c: 3 }, safe: {}, jobsDone: 9, jobsGoal: 15, points: 100, starts: t - 60000, ends: t + 540000, here: 5, inHouse: 0,
      pace: { at: t - 60000, steps: 0, rate: 2.2 }, fx: { extra: true, sprint: t + 600000, search: 0, cloud: 0 }, opts: { level: "normal" }, leader: "a",
      news: [[t, "🚨 A soldier caught Miriam! (jail)"], [t - 15000, "🚨 A soldier caught Eli! (jail)"], [t - 60000, "🌙 The night begins. 5 students. Do your jobs without being seen!"]], t };
  }
  if (demo === "egypt") egSpots = { a: { x: 19, y: 14 }, d: { x: 8, y: 20 }, e: { x: 30, y: 29 } };
  if (demo === "corners") {
    corners = { id: "d", state: "ask", qn: 3, q: qs[0].q, c: qs[0].c, a: 0, ends: t + 14000, alive: null, t };
    spots = { a: { x: 5, y: 6 }, b: { x: 12, y: 6 }, c: { x: 5, y: 10 }, d: { x: 6, y: 5 } };
  }
  render();
  setInterval(render, 1000);
} else void start().catch((e) => {
  console.error(e);
  $("pj-body").replaceChildren(el("p", "pj-big", "Couldn't reach the class server."), el("p", "pj-note", "Check the internet, then reload this window."));
});
