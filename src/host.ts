import { mixAnswers } from "./mix";
import { every } from "./ticker";
// The teacher's page for class sessions: start a session to get a 4-digit code, watch who joined,
// and end it. Students join from the game (☰ → 👥 Join class).
import "@fontsource/atkinson-hyperlegible/400.css";
import "@fontsource/atkinson-hyperlegible/700.css";
import "./host.css";
import { goTab } from "./hostui";
import { initializeApp } from "firebase/app";
import { getAuth, signInAnonymously } from "firebase/auth";
import { forceWebSockets, getDatabase, ref, get, set, push, remove, update, onValue, serverTimestamp, type Unsubscribe } from "firebase/database";
import { HOURS, configFor, SESSION_MS } from "./firebase-config";
import { BOAT_NAMES } from "./mp";
import { CORNER_LABELS, FC_MAP, answerText, cornerOf } from "./classgames";
import { WolfHost, type HostDB } from "./wolfhost";
import { WOLF_MAP, WOLF_MAPS, type WolfGame } from "./wolves";
import { FishHost } from "./fishhost";
import { EgyptHost } from "./egypthost";
import { SPEEDS, level as egLevel, type EgyptGame } from "./egypt";
import { SPOTS, money as fmtMoney, type FishGame } from "./fish";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const status = (t: string) => ($("status").textContent = t);

// Each class hour has its own Firebase project (firebase-config.ts). The page works with one at a
// time: the hour of the session it has open, or else the hour picked on the start screen.
const OTHER = "9";
const savedHostCode = (() => { try { return localStorage.getItem("hostCode") ?? ""; } catch { return ""; } })();
const pickedHour = (() => { try { return localStorage.getItem("hostHour") ?? "1"; } catch { return "1"; } })();
const hourKey = savedHostCode ? savedHostCode[0] : pickedHour;
// A failed WebSocket (a crowded server, a Wi-Fi blip) makes Firebase remember it and use long
// polling from then on, which school networks block, so the page never connects. Always use WebSockets.
try { localStorage.removeItem("firebase:previous_websocket_failure"); } catch { /* ignore */ }
forceWebSockets();
const app = initializeApp(configFor(hourKey), `host-${hourKey}`);
const db = getDatabase(app);
let uid = "";
let code = "";
let stops: Unsubscribe[] = [];
let skew = 0;
onValue(ref(db, ".info/serverTimeOffset"), (s) => (skew = Number(s.val()) || 0));
const now = () => Date.now() + skew;

async function signIn() {
  if (uid) return uid;
  const cred = await signInAnonymously(getAuth(app));
  uid = cred.user.uid;
  return uid;
}

// ---- Real names: the teacher's list for each class hour, and which student (by their Chromebook's
// id) is who. Kept in this browser; sent to each class as events/names, so the game uses the real
// name for that student (in the roster, leaderboards, name tags and the Wolves game: no name step).
const namesHour = () => (code ? code[0] : "");
function realNames(): Record<string, string> { try { return JSON.parse(localStorage.getItem(`realNames:${namesHour()}`) ?? "{}"); } catch { return {}; } }
function nameList(): string[] { try { return JSON.parse(localStorage.getItem(`nameList:${namesHour()}`) ?? "[]"); } catch { return []; } }
async function sendNames() {
  if (!code) return;
  await set(ref(db, `sessions/${code}/events/names`), { k: "names", t: serverTimestamp(), dur: SESSION_MS, list: realNames() }).catch((e) => console.error("names", e));
}
/** every Chromebook (id) that has had each name: where an old save backup can come from */
function nameHistory(): Record<string, string[]> { try { return JSON.parse(localStorage.getItem(`nameHist:${namesHour()}`) ?? "{}"); } catch { return {}; } }
function setRealName(uid: string, name: string) {
  const all = realNames();
  if (name) {
    const h = nameHistory();
    h[name] = [...new Set([...(h[name] ?? []), uid])];
    try { localStorage.setItem(`nameHist:${namesHour()}`, JSON.stringify(h)); } catch { /* ignore */ }
    // one student per name: whoever had it before loses it
    for (const [u, n] of Object.entries(all)) if (n === name && u !== uid) delete all[u];
    all[uid] = name;
  } else delete all[uid];
  try { localStorage.setItem(`realNames:${namesHour()}`, JSON.stringify(all)); } catch { /* ignore */ }
  void sendNames();
  whoRefresh();
}
async function restoreSave(to: string, name: string, from: string[]) {
  if (!code) return;
  // the newest backup among this name's other Chromebooks
  let best: { uid: string; at: number; slot: string } | null = null;
  for (const u of from) {
    const i = (await get(ref(db, `saves/${u}/info`)).catch(() => null))?.val() as { at?: number; slot?: string } | null;
    if (i?.at && (!best || i.at > best.at)) best = { uid: u, at: i.at, slot: i.slot === "b" ? "b" : "a" };
  }
  if (!best) { alert(`No saved copy of ${name}'s game was found from another Chromebook.`); return; }
  const when = new Date(best.at).toLocaleString([], { weekday: "short", month: "short", day: "numeric", hour: "numeric", minute: "2-digit" });
  if (!confirm(`Bring back ${name}'s game from ${when}?\n\nTheir game on this Chromebook will be replaced by it and restart.`)) return;
  await set(ref(db, `sessions/${code}/events/restore`), { k: "restore", t: serverTimestamp(), dur: 600000, id: Date.now().toString(36), to, from: best.uid, slot: best.slot })
    .catch((e) => { console.error(e); alert("Couldn't send it. Check the internet and try again."); });
}
function showNames() {
  $<HTMLTextAreaElement>("names-list").value = nameList().join("\n");
  $("names-msg").textContent = nameList().length ? `${nameList().length} names for this class hour.` : "";
}
$("names-save").onclick = () => {
  const list = [...new Set($<HTMLTextAreaElement>("names-list").value.split(/\n/).map((x) => x.trim().slice(0, 20)).filter(Boolean))];
  try { localStorage.setItem(`nameList:${namesHour()}`, JSON.stringify(list)); } catch { /* ignore */ }
  $("names-msg").textContent = `Saved ${list.length} names ✔ Now pick each student's name in the list above.`;
  whoRefresh();
};
let whoRefresh: () => void = () => {};

function show(c: string, expires: number) {
  code = c;
  try { localStorage.setItem("hostCode", c); } catch { /* ignore */ }
  $("start-box").hidden = true;
  $("live-box").hidden = false;
  $("tools").hidden = false;
  gcSession(c);
  void shareSets();
  $("code").textContent = c;
  showNames();
  void sendNames();
  const t = new Date(expires).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
  $("ends").textContent = `Ends at ${t}.`;
  stops.forEach((f) => f());
  stops = [
    onValue(ref(db, `sessions/${c}/who`), function whoCb(s) {
      whoRefresh = () => whoCb(s);
      const who = (s.val() ?? {}) as Record<string, { n?: string; p?: string; b?: number; dx?: number; lv?: number; g?: number }>;
      whoNow = who;
      const list = Object.entries(who).sort((a, b) => String(a[1].n).localeCompare(String(b[1].n)));
      $("count").textContent = String(list.length);
      const ul = $("roster");
      if (ul.contains(document.activeElement)) return;   // (picking a name: don't rebuild under the mouse)
      const real = realNames();
      ul.replaceChildren(...list.map(([uid, w]) => {
        const li = document.createElement("li");
        const n = document.createElement("strong");
        n.textContent = w.n || "Player";
        if (w.g) { const gb = document.createElement("span"); gb.className = "g-badge"; gb.textContent = "G"; gb.title = "Signed in with Google"; n.append(" ", gb); }
        // the real name (Real names box below): pick one for this student
        const sel = document.createElement("select");
        sel.className = "real-name";
        sel.title = "This student's real name";
        sel.append(Object.assign(document.createElement("option"), { value: "", textContent: real[uid] ? "— no name —" : "🏷️ Real name…" }));
        for (const nm of [...new Set([...nameList(), ...(real[uid] ? [real[uid]] : [])])]) sel.append(Object.assign(document.createElement("option"), { value: nm, textContent: nm }));
        sel.value = real[uid] ?? "";
        sel.onchange = () => { sel.blur(); setRealName(uid, sel.value); };
        const p = document.createElement("span");
        p.textContent = w.p || "";
        const st = document.createElement("span");
        st.className = "stats";
        if (w.dx != null) st.textContent = `🏅 ${w.b ?? 0} ${(w.b ?? 0) === 1 ? "seal" : "seals"} · 📖 ${w.dx} caught · ⭐ Lv ${w.lv ?? 0}`;
        // a named student on a new Chromebook: their last backup from an old one can come back
        const old = real[uid] ? (nameHistory()[real[uid]] ?? []).filter((u) => u !== uid) : [];
        const rb = document.createElement("button");
        rb.type = "button";
        rb.className = "restore-btn";
        rb.textContent = "♻️ Restore save";
        rb.hidden = !old.length;
        rb.onclick = () => void restoreSave(uid, real[uid], old);
        // send just this student somewhere (the same places as the buttons for everyone)
        const go = document.createElement("select");
        go.className = "send-one";
        go.title = "Send just this student somewhere";
        go.append(Object.assign(document.createElement("option"), { value: "", textContent: "📍 Send…" }),
          Object.assign(document.createElement("option"), { value: "gc", textContent: "📜 Bet Midrash" }),
          ...[...$<HTMLSelectElement>("place-pick").options].map((o) => Object.assign(document.createElement("option"), { value: o.value, textContent: o.textContent })),
          Object.assign(document.createElement("option"), { value: "back", textContent: "🏠 Back to where they were" }));
        go.onchange = () => {   // (the note shows under the list: "send-msg")
          const v = go.value;
          const label = go.selectedOptions[0]?.textContent ?? "";
          go.value = "";
          go.blur();
          if (!v) return;
          const who = real[uid] || w.n || "the student";
          void sendEvent(v === "gc" ? { k: "gc_go", who: [uid] } : v === "back" ? { k: "gc_back", who: [uid] } : { k: "go_place", to: v, who: [uid] }, 10, "send-msg",
            `Sending ${who} ${v === "back" ? "back to where they were" : `to ${label.replace(/^[^\p{L}]+/u, "")}`} ✔`);
        };
        li.append(n, sel, go, rb, p, st);
        return li;
      }));
      if (!list.length) {
        const li = document.createElement("li");
        li.className = "empty";
        li.textContent = "Nobody yet. When students join, they show up here.";
        ul.append(li);
      }
    }),
    onValue(ref(db, `sessions/${c}/expires`), (s) => {
      if (!s.exists() || Number(s.val()) <= now()) ended("This session has ended.");
    }),
    onValue(ref(db, `sessions/${c}/events/free`), (s) => {
      const on = s.exists();
      $("hold-box").hidden = on;
      $("go-note").hidden = !on;
    }),
    onValue(ref(db, `sessions/${c}/events/sit`), (s) => {
      const v = s.val() as { on?: boolean; id?: string } | null;
      sitOn = !!v?.on;
      const b = $("sit");
      b.textContent = sitOn ? "🚶 Let them get up" : "🪑 Everyone to their seat";
      b.classList.toggle("on", sitOn);
    }),
    onValue(ref(db, `sessions/${c}/events/parch`), (s) => {
      parchOpen = (s.val() as { open?: boolean } | null)?.open !== false;
      const b = $("parch");
      b.textContent = parchOpen ? "📜 Parchments: open" : "📜 Parchments: closed";
      b.classList.toggle("closed", !parchOpen);
    }),
    onValue(ref(db, `sessions/${c}/events/pause`), (s) => {
      paused = !!(s.val() as { on?: boolean } | null)?.on;
      const b = $("pause");
      b.textContent = paused ? "▶ Resume everyone" : "✋ Pause everyone";
      b.classList.toggle("on", paused);
    }),
  ];
}

let paused = false;
/** who's in the class right now (uid -> name, place, ...) */
let whoNow: Record<string, { n?: string }> = {};
$("proj-open").onclick = () => openProjector();
// the game, opened as an invisible student that follows whoever you pick (main.ts ?watch=)
$("watch-open").onclick = () => { if (code) window.open(`./?watch=${code}`, "rtj-watch"); };
/** The projector window: its own page, so it can be dragged to the TV (projector.html). */
function openProjector() {
  const w = window.open("projector.html", "rtj-projector", "popup,width=1280,height=760");
  if (!w) status("Your browser blocked the window. Allow pop-ups for this page, then try again.");
}
// Let everyone go: the class leaves the Game Corner for where they left off (late arrivals skip it)
$("go").onclick = async () => {
  if (!code) return;
  try {
    await set(ref(db, `sessions/${code}/events/free`), { k: "free", t: serverTimestamp() });
  } catch (e) {
    console.error(e);
    status("Couldn't let everyone go. Check the internet and try again.");
  }
};
// Everyone to their seat: one seat each in the Bet Midrash (in name order), frozen there until
// "Let them get up". The parchments switch is separate (closed: nobody can answer).
let sitOn = false;
let parchOpen = true;
$("sit").onclick = async () => {
  if (!code) return;
  try {
    if (sitOn) {
      await set(ref(db, `sessions/${code}/events/sit`), { k: "sit", on: false, id: now().toString(36), t: serverTimestamp() });
      return;
    }
    const seats: Record<string, number> = {};
    Object.entries(whoNow).sort((a, b) => String(a[1].n ?? "").localeCompare(String(b[1].n ?? ""))).forEach(([u], i) => (seats[u] = i));
    await set(ref(db, `sessions/${code}/events/sit`), { k: "sit", on: true, id: now().toString(36), seats, t: serverTimestamp() });
  } catch (e) {
    console.error(e);
    status("Couldn't reach the students. Check the internet and try again.");
  }
};
/** let everyone up (quietly: starting a class game moves them anyway) */
async function standUp() {
  if (!code || !sitOn) return;
  sitOn = false;
  await set(ref(db, `sessions/${code}/events/sit`), { k: "sit", on: false, id: now().toString(36), t: serverTimestamp() }).catch((e) => console.error(e));
}
$("parch").onclick = async () => {
  if (!code) return;
  try {
    await set(ref(db, `sessions/${code}/events/parch`), { k: "parch", open: !parchOpen, t: serverTimestamp() });
  } catch (e) {
    console.error(e);
    status("Couldn't reach the students. Check the internet and try again.");
  }
};
// Pause everyone: freezes every game with "Eyes on your teacher" until Resume
$("pause").onclick = async () => {
  if (!code) return;
  try {
    await set(ref(db, `sessions/${code}/events/pause`), { k: "pause", on: !paused, t: serverTimestamp() });
  } catch (e) {
    console.error(e);
    status("Couldn't reach the students. Check the internet and try again.");
  }
};

function ended(msg: string) {
  stops.forEach((f) => f());
  stops = [];
  code = "";
  try { localStorage.removeItem("hostCode"); } catch { /* ignore */ }
  $("live-box").hidden = true;
  $("tools").hidden = true;
  gcSession("");
  $("start-box").hidden = false;
  status(msg);
}

// Which class hour: each has its own server (switching reloads the page onto that hour's server)
{
  const sel = $<HTMLSelectElement>("hour");
  sel.replaceChildren(...HOURS.map((h) => new Option(`${h.label} · ${h.subject}`, String(h.hour))), new Option("Other (testing)", OTHER));
  sel.value = HOURS.some((h) => String(h.hour) === hourKey) ? hourKey : OTHER;
  sel.onchange = () => {
    const h = HOURS.find((x) => String(x.hour) === sel.value);
    try {
      localStorage.setItem("hostHour", sel.value);
      // the question sets follow the hour's subject, if that class exists
      const classes = JSON.parse(localStorage.getItem("gcClasses") ?? "[]");
      if (h && Array.isArray(classes) && classes.includes(h.subject)) localStorage.setItem("gcClass", h.subject);
    } catch { /* ignore */ }
    location.reload();
  };
}

// Class end time: defaults to 50 minutes from now, rounded to 5 minutes
const endInput = $<HTMLInputElement>("end-time");
{
  const d = new Date(Date.now() + 50 * 60000);
  d.setMinutes(Math.ceil(d.getMinutes() / 5) * 5, 0, 0);
  endInput.value = `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
}
/** The chosen end time as a timestamp, or an error message */
function chosenEnd(): number | string {
  const [h, m] = endInput.value.split(":").map(Number);
  if (!Number.isFinite(h) || !Number.isFinite(m)) return "Pick a time for class to end.";
  const d = new Date();
  d.setHours(h, m, 0, 0);
  const ms = d.getTime() - Date.now();
  if (ms <= 60000) return "Pick a time later than now.";
  if (ms > SESSION_MS) return "Pick a time within the next 3 hours.";
  return now() + ms;
}

$("start").onclick = async () => {
  const end = chosenEnd();
  if (typeof end === "string") { status(end); return; }
  status("Starting…");
  $<HTMLButtonElement>("start").disabled = true;
  try {
    await signIn();
    for (let tries = 0; tries < 20; tries++) {
      // the first digit is the class hour (it picks the hour's project); "other" uses 8 or 9
      const first = HOURS.some((h) => String(h.hour) === hourKey) ? hourKey : String(8 + Math.floor(Math.random() * 2));
      const c = first + String(Math.floor(Math.random() * 1000)).padStart(3, "0");
      const s = await get(ref(db, `sessions/${c}/expires`));
      if (s.exists() && Number(s.val()) > now()) continue; // in use by another class
      if (s.exists()) await remove(ref(db, `sessions/${c}`)).catch(() => {});
      const expires = Math.min(end, now() + SESSION_MS);
      try {
        await set(ref(db, `sessions/${c}`), { host: uid, created: serverTimestamp(), expires });
      } catch {
        continue; // someone else's old session: try another code
      }
      status("");
      show(c, expires);
      return;
    }
    status("Couldn't find a free code. Try again.");
  } catch (e) {
    console.error(e);
    status("Couldn't reach the class server. Check the internet and try again.");
  } finally {
    $<HTMLButtonElement>("start").disabled = false;
  }
};

$("end").onclick = async () => {
  if (!code) return;
  if (!confirm(`End class ${code}? Everyone's game saves and locks.`)) return;
  try {
    await remove(ref(db, `sessions/${code}`));
    ended("Session ended.");
  } catch (e) {
    console.error(e);
    status("Couldn't end the session. Check the internet and try again.");
  }
};

// the same button, at the top of every tab
$("top-end").onclick = () => $("end").click();

// Reopening this page brings back a session you started (same browser)
(async () => {
  let saved = "";
  try { saved = localStorage.getItem("hostCode") ?? ""; } catch { /* ignore */ }
  if (!saved) return;
  try {
    await signIn();
    const host = (await get(ref(db, `sessions/${saved}/host`))).val();
    const expires = Number((await get(ref(db, `sessions/${saved}/expires`))).val());
    if (host === uid && expires > now()) show(saved, expires);
    else localStorage.removeItem("hostCode");
  } catch { /* offline: stay on the start screen */ }
})();

// ---------------------------------------------------------------- announcements and events
const flash = (id: string, text: string) => {
  $(id).textContent = text;
  setTimeout(() => { if ($(id).textContent === text) $(id).textContent = ""; }, 6000);
};
const sendEvent = async (ev: Record<string, unknown>, minutes: number, msgId: string, done: string) => {
  if (!code) return;
  try {
    const r = push(ref(db, `sessions/${code}/events`));
    await set(r, { ...ev, t: serverTimestamp(), dur: Math.round(minutes * 60000) });
    flash(msgId, done);
    return r.key;
  } catch (e) {
    console.error(e);
    flash(msgId, "Couldn't send. Check the internet and try again.");
    return null;
  }
};
const val = (id: string) => ($(id) as HTMLInputElement | HTMLSelectElement).value;

$<HTMLFormElement>("ann-form").onsubmit = async (e) => {
  e.preventDefault();
  const text = val("ann-text").trim();
  if (!text || !code) return;
  try {
    await set(ref(db, `sessions/${code}/announce`), { id: String(Date.now()), text, save: $<HTMLInputElement>("ann-save").checked, t: serverTimestamp() });
    $<HTMLTextAreaElement>("ann-text").value = "";
    flash("ann-msg", "Sent ✔");
  } catch (err) {
    console.error(err);
    flash("ann-msg", "Couldn't send. Check the internet and try again.");
  }
};

$<HTMLFormElement>("gift-form").onsubmit = (e) => {
  e.preventDefault();
  const sel = $<HTMLSelectElement>("gift-item");
  void sendEvent({ k: "gift", item: sel.value, qty: Number(val("gift-qty")) }, 0, "gift-msg",
    `Sent ${val("gift-qty")} × ${sel.options[sel.selectedIndex].text} ✔`);
};

$<HTMLFormElement>("bonus-form").onsubmit = (e) => {
  e.preventDefault();
  const min = Number(val("bonus-min"));
  void sendEvent({ k: "bonus" }, min, "bonus-msg", `Bonus time is on for ${min} minutes ✔`);
};

$<HTMLFormElement>("swarm-form").onsubmit = (e) => {
  e.preventDefault();
  const [map, place, level] = val("swarm-map").split("|");
  const mon = $<HTMLSelectElement>("swarm-mon");
  const min = Number(val("swarm-min"));
  void sendEvent({ k: "swarm", species: mon.value, map: Number(map), place, level: Number(level) }, min, "swarm-msg",
    `${mon.options[mon.selectedIndex].text} is in ${place} for ${min} minutes ✔`);
};

let stopAnswers: Unsubscribe | null = null;
$<HTMLFormElement>("q-form").onsubmit = async (e) => {
  e.preventDefault();
  const q = val("q-text").trim();
  const inputs = [...document.querySelectorAll<HTMLInputElement>(".q-choice")];
  const right = Number((document.querySelector<HTMLInputElement>('input[name="q-right"]:checked'))?.value ?? 0);
  const choices: string[] = [];
  let answer = -1;
  inputs.forEach((inp, i) => {
    const t = inp.value.trim();
    if (!t) return;
    if (i === right) answer = choices.length;
    choices.push(t);
  });
  if (!q || choices.length < 2) return flash("q-msg", "Write a question and at least two answers.");
  if (answer < 0) return flash("q-msg", "Mark the right answer (the circle next to it).");
  const key = await sendEvent({ k: "question", q, choices, answer, reward: val("q-reward") }, 5, "q-msg", "Asked ✔ Answers show below.");
  if (!key) return;
  stopAnswers?.();
  const results = $("q-results");
  stopAnswers = onValue(ref(db, `sessions/${code}/answers/${key}`), (s) => {
    const all = Object.values((s.val() ?? {}) as Record<string, { n?: string; ok?: boolean }>);
    const ok = all.filter((a) => a.ok).map((a) => a.n || "Player");
    const no = all.filter((a) => !a.ok).map((a) => a.n || "Player");
    results.replaceChildren();
    const p1 = document.createElement("p");
    p1.textContent = `"${q}": ${ok.length} right, ${no.length} not yet.`;
    results.append(p1);
    if (ok.length) { const p = document.createElement("p"); p.className = "names"; p.textContent = "✔ " + ok.join(", "); results.append(p); }
    if (no.length) { const p = document.createElement("p"); p.className = "names"; p.textContent = "✗ " + no.join(", "); results.append(p); }
  });
};


// ---------------------------------------------------------------- Game Corner (quiz rounds)
// Question sets live in this browser (with a backup file). A round is written to events/gc and the
// leaderboard to events/gcb; students write their coins to answers/gc_<round>/<uid>.
interface GCQ { q: string; c: string[]; a: number }
interface GCSet { id: string; title: string; qs: GCQ[]; cls?: string }
interface GCRec { n?: string; pts?: number; r?: number; w?: number; qs?: Record<string, [number, number]>; team?: number; storms?: number }
type GCMode = "classic" | "feed" | "boats";
const MODE_NAMES: Record<GCMode, string> = { classic: "📜 Classic", feed: "🍞 Feed the 5,000", boats: "⛵ Boats on the Lake" };

const loadSets = (): GCSet[] => {
  try {
    const v = JSON.parse(localStorage.getItem("gcSets") ?? "[]");
    return Array.isArray(v) ? v : [];
  } catch { return []; }
};
let sets = loadSets();

// ---- classes: each question set belongs to one (sets made before classes existed: New Testament)
const DEFAULT_CLASS = "New Testament";
const classOf = (st: GCSet) => st.cls || DEFAULT_CLASS;
let classes: string[] = (() => { try { const v = JSON.parse(localStorage.getItem("gcClasses") ?? "null"); return Array.isArray(v) && v.length ? v : [DEFAULT_CLASS, "Old Testament"]; } catch { return [DEFAULT_CLASS, "Old Testament"]; } })();
let curClass: string = (() => { try { return localStorage.getItem("gcClass") ?? DEFAULT_CLASS; } catch { return DEFAULT_CLASS; } })();
for (const st of sets) if (!classes.includes(classOf(st))) classes.push(classOf(st));
if (!classes.includes(curClass)) curClass = classes[0];
/** This class's question sets */
const mine = () => sets.filter((st) => classOf(st) === curClass);
function renderClasses() {
  const sel = $<HTMLSelectElement>("cls-sel");
  sel.replaceChildren(...classes.map((c) => new Option(c, c)));
  sel.value = curClass;
}
$<HTMLSelectElement>("cls-sel").onchange = (e) => {
  curClass = (e.target as HTMLSelectElement).value;
  try { localStorage.setItem("gcClass", curClass); } catch { /* ignore */ }
  renderSets();
  renderReport();
  void shareSets();
};
$("cls-add").onclick = () => {
  const name = prompt("Name of the class (for example: 7th Grade Old Testament)")?.trim().slice(0, 40);
  if (!name) return;
  if (!classes.includes(name)) classes.push(name);
  try { localStorage.setItem("gcClasses", JSON.stringify(classes)); } catch { /* ignore */ }
  curClass = name;
  try { localStorage.setItem("gcClass", curClass); } catch { /* ignore */ }
  renderClasses();
  renderSets();
  void shareSets();
};
const saveSets = () => { try { localStorage.setItem("gcSets", JSON.stringify(sets)); } catch { /* full or private */ } void shareSets(); };

// Ready-made sets from the lesson slides (public/lesson_sets.json): each is added once, to its class
// (the class is added if this browser doesn't have it); one the teacher deletes stays deleted.
void fetch(`lesson_sets.json?t=${Date.now()}`).then((r) => r.json()).then((j: { sets?: (GCSet & { cls: string; v?: number })[] }) => {
  let seen: string[] = [];
  try { seen = JSON.parse(localStorage.getItem("gcSeeded") ?? "[]"); } catch { /* ignore */ }
  // a newer version of a set added before: swapped in, unless the teacher edited it (an edited set has no v)
  let updated = 0;
  for (const st of j.sets ?? []) {
    const i = sets.findIndex((x) => x.id === st.id);
    const mine = i >= 0 ? (sets[i] as GCSet & { v?: number; edited?: boolean }) : null;
    if (mine && !mine.edited && (st.v ?? 1) > (mine.v ?? 1)) { sets[i] = { id: st.id, title: st.title, qs: st.qs, cls: mine.cls ?? st.cls, v: st.v } as GCSet; updated++; }
  }
  const added = (j.sets ?? []).filter((st) => st?.id && Array.isArray(st.qs) && !seen.includes(st.id) && !sets.some((x) => x.id === st.id));
  if (!added.length) { if (updated) { saveSets(); renderSets(); } return; }
  for (const st of added) {
    sets.push({ id: st.id, title: st.title, qs: st.qs, cls: st.cls, v: st.v ?? 1 } as GCSet);
    if (!classes.includes(st.cls)) classes.push(st.cls);
    seen.push(st.id);
  }
  try {
    localStorage.setItem("gcSeeded", JSON.stringify(seen));
    localStorage.setItem("gcClasses", JSON.stringify(classes));
  } catch { /* ignore */ }
  saveSets();
  renderClasses();
  renderSets();
}).catch(() => { /* offline: try next time */ });

// Which sets the next game uses (one or more, mixed together); remembered on this computer
let picked: string[] = (() => { try { return JSON.parse(localStorage.getItem("gcPicked") ?? "[]"); } catch { return []; } })();
const savePicked = () => { try { localStorage.setItem("gcPicked", JSON.stringify(picked)); } catch { /* ignore */ } };
/** The questions for the next game: every checked set together (or the one in the dropdown). */
function playSets(): { title: string; qs: GCQ[] } | null {
  let list = mine().filter((x) => picked.includes(x.id));
  if (!list.length) list = mine().filter((x) => x.id === setSel.value);
  if (!list.length) return null;
  return { title: list.map((x) => x.title).join(" + "), qs: list.flatMap((x) => x.qs) };
}
function renderPick() {
  picked = picked.filter((id) => sets.some((x) => x.id === id));
  $("gc-pick").replaceChildren(...mine().sort((a, b) => a.title.localeCompare(b.title, undefined, { numeric: true })).map((x) => {
    const lab = document.createElement("label");
    const cb = document.createElement("input");
    cb.type = "checkbox";
    cb.checked = picked.includes(x.id);
    cb.onchange = () => {
      picked = cb.checked ? [...picked, x.id] : picked.filter((id) => id !== x.id);
      savePicked();
      renderPick();
    };
    lab.append(cb, ` ${x.title}`);
    return lab;
  }));
  const p = playSets();
  $("gc-pick-info").textContent = p ? `Next game: ${p.title} (${p.qs.length} questions)` : "Make a set with ➕ New set first.";
}

/** Students practicing at the parchments can pick any of these (events/sets, during a class session). */
async function shareSets() {
  if (!code) return;
  const list = mine().sort((a, b) => a.title.localeCompare(b.title, undefined, { numeric: true })).map((x) => ({ title: x.title, qs: x.qs }));
  await set(ref(db, `sessions/${code}/events/sets`), { k: "sets", t: serverTimestamp(), dur: SESSION_MS, cls: curClass, list }).catch((e) => console.error(e));
}
const setSel = $<HTMLSelectElement>("gc-set");
let editing: string | null = null;

function renderSets(pick?: string) {
  setTimeout(renderPick, 0);
  const keep = pick ?? setSel.value;
  const here = mine().sort((a, b) => a.title.localeCompare(b.title, undefined, { numeric: true }));
  setSel.replaceChildren(...(here.length ? here.map((st) => new Option(`${st.title} (${st.qs.length})`, st.id)) : [new Option(`No question sets for ${curClass} yet`, "")]));
  if (here.some((st) => st.id === keep)) setSel.value = keep;
  const cur = sets.find((st) => st.id === setSel.value);
  $("gc-set-info").textContent = cur ? `${cur.qs.length} questions. Example: "${cur.qs[0]?.q ?? ""}"` : "Make a set with ➕ New set. Tip: 10 or more questions works best.";
  $<HTMLButtonElement>("gc-edit").disabled = !cur;
  $<HTMLButtonElement>("gc-del").disabled = !cur;
  $<HTMLButtonElement>("gc-solo").disabled = !cur;
  renderSetList(here);
}

/** Question sets tab: one row per set (title, how many questions, an example), with Play / Edit / … */
function renderSetList(here: GCSet[]) {
  $("sets-class").textContent = curClass;
  const ul = $("set-list");
  if (!here.length) {
    ul.replaceChildren(Object.assign(document.createElement("li"), { className: "empty", textContent: `No question sets for ${curClass} yet. Press ➕ New set to make one.` }));
    return;
  }
  ul.replaceChildren(...here.map((st) => {
    const li = document.createElement("li");
    const info = document.createElement("div");
    info.className = "set-info";
    info.append(Object.assign(document.createElement("b"), { textContent: st.title }),
      Object.assign(document.createElement("span"), { textContent: `${st.qs.length} question${st.qs.length === 1 ? "" : "s"} · "${st.qs[0]?.q ?? ""}"` }));
    const btn = (text: string, cls: string, title: string, fn: () => void) => {
      const b = Object.assign(document.createElement("button"), { type: "button", className: cls, textContent: text, title });
      b.onclick = fn;
      return b;
    };
    const pickThis = () => { setSel.value = st.id; };
    const acts = document.createElement("div");
    acts.className = "set-acts";
    acts.append(
      btn("▶ Play", "go", "Set up a game with this set", () => { picked = [st.id]; savePicked(); renderPick(); goTab("games", 1); }),
      btn("✏️ Edit", "", "Edit the questions", () => { pickThis(); $("gc-edit").click(); }),
      btn("📋", "small-btn", "Copy for solo play (paste it to Claude to build it into the game)", () => { pickThis(); $("gc-solo").click(); $("set-msg").textContent = $("gc-set-info").textContent; }),
      btn("🗑", "small-btn end", "Delete this set", () => { pickThis(); $("gc-del").click(); }),
    );
    li.append(info, acts);
    return li;
  }));
}
setSel.onchange = () => renderSets();

/** Reads the textarea: question line, then 2–4 answers, * marks the right one, blank line between. */
function parseSets(text: string): { qs: GCQ[]; errors: string[] } {
  const qs: GCQ[] = [];
  const errors: string[] = [];
  const blocks = text.replace(/\r/g, "").split(/\n\s*\n/).map((b) => b.split("\n").map((l) => l.trim()).filter(Boolean)).filter((b) => b.length);
  blocks.forEach((lines, i) => {
    const q = lines[0].replace(/^(\d+[.)]|Q\d*[:.)])\s*/i, "").trim();
    const raw = lines.slice(1);
    let a = -1;
    const c = raw.map((l, j) => {
      let t = l.replace(/^([a-d][.)]|-|•)\s+/i, "");
      if (t.startsWith("*")) { a = j; t = t.slice(1).trim(); }
      else if (t.endsWith("*")) { a = j; t = t.slice(0, -1).trim(); }
      return t;
    });
    const label = `Question ${i + 1} ("${q.slice(0, 40)}")`;
    if (c.length < 2) errors.push(`${label} needs at least 2 answers.`);
    else if (c.length > 4) errors.push(`${label} has ${c.length} answers. Use 4 or fewer.`);
    else if (a < 0) errors.push(`${label}: put * in front of the right answer.`);
    else qs.push({ q: q.slice(0, 200), c: c.map((x) => x.slice(0, 80)), a });
  });
  return { qs, errors };
}
const toText = (st: GCSet) => st.qs.map((q) => [q.q, ...q.c.map((c, i) => (i === q.a ? "* " : "") + c)].join("\n")).join("\n\n");

// picture answers ([name] or [name|label]) use the game's picture list (public/gcpics)
let picNames: Record<string, string> = {};
void fetch("gcpics/index.json").then((r) => r.json()).then((j) => {
  picNames = j;
  $("gc-pic-list").textContent = Object.keys(j).join(", ");
}).catch(() => ($("gc-pic-list").textContent = "(couldn't load the list)"));
const badPictures = (qs: GCQ[]) => {
  const bad = new Set<string>();
  for (const q of qs) for (const c of q.c) {
    const m = /^\[([a-z0-9_]+)(?:\|[^\]]+)?\]$/i.exec(c.trim());
    if (m && Object.keys(picNames).length && !picNames[m[1].toLowerCase()]) bad.add(m[1]);
  }
  return [...bad].map((n) => `There's no picture called [${n}]. Check the list under the box.`);
};

function checkEditor() {
  const parsed = parseSets($<HTMLTextAreaElement>("gc-text").value);
  const qs = parsed.qs;
  const errors = [...parsed.errors, ...badPictures(parsed.qs)];
  const el = $("gc-check");
  el.className = "gc-check " + (errors.length ? "bad" : qs.length ? "good" : "");
  el.textContent = errors.length ? errors.slice(0, 5).join("\n") + (errors.length > 5 ? `\n…and ${errors.length - 5} more.` : "") : qs.length ? `✔ ${qs.length} questions look good.` : "";
}
$("gc-text").addEventListener("input", checkEditor);
function openEditor(st: GCSet | null) {
  editing = st?.id ?? null;
  $<HTMLInputElement>("gc-title").value = st?.title ?? "";
  const cs = $<HTMLSelectElement>("gc-cls");
  cs.replaceChildren(...classes.map((c) => new Option(c, c)));
  cs.value = st ? classOf(st) : curClass;
  $<HTMLTextAreaElement>("gc-text").value = st ? toText(st) : "";
  $("gc-editor").hidden = false;
  checkEditor();
  $<HTMLInputElement>("gc-title").focus();
}
$("gc-new").onclick = () => openEditor(null);
$("gc-edit").onclick = () => { const st = sets.find((x) => x.id === setSel.value); if (st) openEditor(st); };
$("gc-cancel").onclick = () => { $("gc-editor").hidden = true; };
$<HTMLFormElement>("gc-editor").onsubmit = (e) => {
  e.preventDefault();
  const title = $<HTMLInputElement>("gc-title").value.trim();
  const { qs, errors } = parseSets($<HTMLTextAreaElement>("gc-text").value);
  if (errors.length || badPictures(qs).length) { checkEditor(); return; }
  if (!qs.length) { $("gc-check").textContent = "Add at least one question."; return; }
  const id = editing ?? "s" + Date.now().toString(36);
  const st = { id, title: title || "Questions", qs, cls: $<HTMLSelectElement>("gc-cls").value || curClass };
  if (editing) (st as GCSet & { edited?: boolean }).edited = true;   // (a newer ready-made version won't replace it)
  sets = editing ? sets.map((x) => (x.id === id ? st : x)) : [...sets, st];
  saveSets();
  $("gc-editor").hidden = true;
  renderSets(id);
  flash("set-msg", `Saved "${st.title}" in ${st.cls} ✔`);
};
$("gc-del").onclick = () => {
  const st = sets.find((x) => x.id === setSel.value);
  if (!st || !confirm(`Delete "${st.title}"? This can't be undone (unless you have a backup).`)) return;
  sets = sets.filter((x) => x.id !== st.id);
  saveSets();
  renderSets();
};
// solo play (students on their own) uses sets built into the game: copy one to paste to Claude
$("gc-solo").onclick = async () => {
  const cur = sets.find((st) => st.id === setSel.value);
  if (!cur) return;
  const text = JSON.stringify({ title: cur.title, qs: cur.qs });
  try {
    await navigator.clipboard.writeText(text);
    $("gc-set-info").textContent = `Copied "${cur.title}". Paste it to Claude to add it to solo play.`;
  } catch {
    prompt("Copy this and paste it to Claude:", text);
  }
};
$("gc-backup").onclick = () => {
  const blob = new Blob([JSON.stringify({ gameCornerSets: sets }, null, 1)], { type: "application/json" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = `game-corner-questions-${new Date().toISOString().slice(0, 10)}.json`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
};
$<HTMLInputElement>("gc-restore").onchange = async (e) => {
  const f = (e.target as HTMLInputElement).files?.[0];
  if (!f) return;
  try {
    const v = JSON.parse(await f.text());
    const add = (Array.isArray(v?.gameCornerSets) ? v.gameCornerSets : []) as GCSet[];
    const good = add.filter((st) => st && typeof st.title === "string" && Array.isArray(st.qs));
    // one class's sets (like a lesson file): into the class you have picked; a full backup keeps its classes
    const oneClass = new Set(good.map((st) => st.cls || "")).size <= 1;
    for (const st of good) {
      st.cls = oneClass ? curClass : (st.cls || curClass);
      if (!classes.includes(st.cls)) { classes.push(st.cls); try { localStorage.setItem("gcClasses", JSON.stringify(classes)); } catch { /* ignore */ } }
      const i = sets.findIndex((x) => x.id === st.id);
      if (i >= 0) sets[i] = st; else sets.push(st);
    }
    renderClasses();
    saveSets();
    renderSets(good[0]?.id);
    flash("set-msg", `Loaded ${good.length} ${good.length === 1 ? "set" : "sets"} ✔`);
  } catch {
    flash("set-msg", "That file isn't a Bet Midrash backup.");
  }
  (e.target as HTMLInputElement).value = "";
};
renderClasses();
renderSets();

// ---- rounds
let round: { id: string; title: string; qs: GCQ[]; ends: number; state: "live" | "done"; mode: GCMode; goal: number; teams: Record<string, number> } | null = null;
/** boats: storms already counted per student, and the storm going now */
let stormsSeen: Record<string, number> = {};
let storm: { team: number; until: number } | null = null;
let stopRound: Unsubscribe | null = null;
let recs: Record<string, GCRec> = {};
let boardTimer = 0;
let lastBoard = "";
let clock: () => void = () => {};

function gcSession(c: string) {
  fcSession(c);
  reportSession(c);
  $("gc-play").hidden = !c;
  $("gc-play-off").hidden = !!c;
  if (!c) { stopRound?.(); stopRound = null; round = null; clock(); $("gc-live").hidden = true; return; }
  // reopening the page during a round picks it back up
  void get(ref(db, `sessions/${c}/events/gc`)).then((s) => {
    const v = s.val();
    if (v && v.id && Array.isArray(v.qs)) follow({ id: String(v.id), title: String(v.title ?? ""), qs: v.qs, ends: Number(v.ends), state: v.state === "done" ? "done" : "live", mode: (v.mode ?? "classic") as GCMode, goal: Number(v.goal) || 5000, teams: v.teams ?? {} });
  }).catch(() => {});
  void resumeGames(c);
}

/** Reopening the page in the middle of Wolves, Fishers or Four Corners picks the game back up
 * (the students' games never stopped: only this page's view of it was gone). */
async function resumeGames(c: string) {
  const ev = async (k: string) => (await get(ref(db, `sessions/${c}/events/${k}`)).catch(() => null))?.val() as Record<string, unknown> | null;
  const live = (v: Record<string, unknown> | null) => !!v && !!v.id && v.state !== "done" && now() < Number(v.t ?? 0) + Number(v.dur ?? 0);
  try {
    const w = await ev("wolves");
    if (live(w) && !wolf && code === c) {
      const g = w as unknown as WolfGame;
      const h = await WolfHost.resume(hostDB, c, { map: g.map || WOLF_MAP, qs: g.qs ?? [], wolves: Number(val("wolf-n")), talkS: Number(val("wolf-talk")), voteS: 20, expected: fcExpected, name: fcName }, g);
      if (!wolf && code === c) { wolf = h; wolf.onChange = wolfRender; await wolf.start(); wolfRender(); goTab("games", 1); }
    }
    const f = await ev("fish");
    if (live(f) && !fishG && code === c) {
      fishG = FishHost.resume(hostDB, c, f as unknown as FishGame);
      fishG.onChange = fishRender;
      await fishG.start();
      fishRender();
      goTab("games", 1);
    }
    const eg = await ev("egypt");
    if (live(eg) && !egG && code === c) {
      egG = await EgyptHost.resume(hostDB, c, eg as unknown as EgyptGame);
      egG.onChange = egRender;
      await egG.start();
      egRender();
      goTab("games", 1);
    }
    const k = await ev("corners");
    if (live(k) && !fc && code === c && Array.isArray(k!.qs) && Array.isArray(k!.order)) {
      const v = k as Record<string, unknown> & { qs: GCQ[]; order: number[] };
      fc = { id: String(v.id), qs: v.qs, order: v.order, qn: Number(v.qn) | 0, alive: null, scores: (v.scores ?? {}) as Record<string, number>,
        state: String(v.state) as NonNullable<typeof fc>["state"], cur: v.q ? { q: String(v.q), c: (v.c ?? []) as string[], a: Number(v.a) | 0 } as NonNullable<typeof fc>["cur"] : null,
        ends: Number(v.ends) || 0, next: Number(v.next) || 0, auto: v.auto !== false };
      fcStop?.();
      fcStop = onValue(ref(db, `sessions/${c}/maps/${FC_MAP}`), (s) => { fcSpots = (s.val() ?? {}) as typeof fcSpots; fcRender(); });
      fcTimer();
      fcTimer = every(fcTick, 500);
      fcButtons();
      fcRender();
      goTab("games", 1);
    }
  } catch (e) { console.error("resume", e); }
}

function follow(r: NonNullable<typeof round>) {
  round = r;
  recs = {};
  lastBoard = "";
  stormsSeen = {};
  storm = null;
  stopRound?.();
  stopRound = onValue(ref(db, `sessions/${code}/answers/gc_${r.id}`), (s) => {
    recs = (s.val() ?? {}) as Record<string, GCRec>;
    renderBoard();
    queueBoard();
  });
  $("gc-live").hidden = false;
  $("gc-live-title").textContent = `${MODE_NAMES[r.mode]} · ${r.title}`;
  clock();
  clock = every(tickRound, 500);
  tickRound();
  buttons();
}

function buttons() {
  const live = round?.state === "live";
  $("gc-start").hidden = live;
  $("gc-stop").hidden = !live;
}

function teamFor(uid: string, rec?: GCRec): number {
  if (rec && (rec.team === 0 || rec.team === 1)) return rec.team;
  const t = round?.teams[uid];
  if (t === 0 || t === 1) return t;
  let h = 0;
  for (const ch of uid) h = (h * 31 + ch.charCodeAt(0)) | 0;
  return Math.abs(h) % 2;
}

function ranked() {
  return Object.entries(recs)
    .map(([uid, r]) => ({ uid, n: String(r.n || "Player"), pts: Number(r.pts) || 0, r: Number(r.r) || 0, w: Number(r.w) || 0 }))
    .sort((a, b) => b.pts - a.pts || b.r - a.r || a.n.localeCompare(b.n));
}

function renderBoard() {
  const list = ranked();
  const sum = $("gc-summary");
  if (round?.mode === "feed") sum.textContent = `🍞🐟 The class fed ${list.reduce((a, p) => a + p.pts, 0).toLocaleString()} of ${round.goal.toLocaleString()} people`;
  else if (round?.mode === "boats") {
    const t = [0, 0];
    for (const [uid, rec] of Object.entries(recs)) t[teamFor(uid, rec)] += Number(rec.pts) || 0;
    sum.textContent = `⛵ ${BOAT_NAMES[0]}: ${t[0].toLocaleString()} · ${BOAT_NAMES[1]}: ${t[1].toLocaleString()}`;
  } else sum.textContent = "";
  $("gc-board").replaceChildren(...(list.length ? list.map((p) => {
    const li = document.createElement("li");
    const n = document.createElement("strong"); n.textContent = p.n;
    const sub = document.createElement("span"); sub.className = "sub"; sub.textContent = `${p.r} right · ${p.w} missed`;
    const pts = document.createElement("span"); pts.className = "pts"; pts.textContent = `🪙 ${p.pts.toLocaleString()}`;
    li.append(n, sub, pts);
    return li;
  }) : [Object.assign(document.createElement("li"), { textContent: "Nobody has answered yet." })]));
  // most missed questions
  const tally = new Map<number, [number, number]>();
  for (const r of Object.values(recs)) for (const [k, v] of Object.entries(r.qs ?? {})) {
    const i = Number(k.slice(1));
    const t = tally.get(i) ?? [0, 0];
    t[0] += Number(v?.[0]) || 0; t[1] += Number(v?.[1]) || 0;
    tally.set(i, t);
  }
  const missed = [...tally.entries()].filter(([, t]) => t[1] > 0).sort((a, b) => b[1][1] / (b[1][0] + b[1][1]) - a[1][1] / (a[1][0] + a[1][1]) || b[1][1] - a[1][1]).slice(0, 5);
  $("gc-missed").replaceChildren(...(missed.length ? missed.map(([i, t]) => {
    const q = round?.qs[i];
    const li = document.createElement("li");
    li.textContent = `${q?.q ?? "?"} (missed ${t[1]} of ${t[0] + t[1]} times; answer: ${q ? q.c[q.a] : "?"})`;
    return li;
  }) : [Object.assign(document.createElement("li"), { textContent: "No misses yet." })]));
  renderProjector();
}

/** The leaderboard the students see (their own place), at most every 3 seconds. */
function queueBoard(now = false) {
  if (now) { clearTimeout(boardTimer); boardTimer = 0; void writeBoard(); return; }
  if (!boardTimer) boardTimer = window.setTimeout(() => { boardTimer = 0; void writeBoard(); }, 3000);
}
async function writeBoard() {
  if (!round || !code) return;
  const list = ranked();
  const ranks: Record<string, number> = {};
  list.forEach((p, i) => (ranks[p.uid] = i + 1));
  // Feed: everyone's people fed; Boats: each boat's catch (and storms one boat sends at the other)
  const total = list.reduce((a, p) => a + p.pts, 0);
  const teamTotals = [0, 0];
  for (const [uid, rec] of Object.entries(recs)) {
    const t = teamFor(uid, rec);
    teamTotals[t] += Number(rec.pts) || 0;
    const sent = Number(rec.storms) || 0;
    if (round.mode === "boats" && sent > (stormsSeen[uid] ?? 0)) {
      stormsSeen[uid] = sent;
      if (!storm || now() > storm.until) storm = { team: 1 - t, until: now() + 10000 };
    }
  }
  const board = {
    k: "gcb", id: round.id, top: list.slice(0, 5).map((p) => ({ n: p.n, pts: p.pts })), ranks, count: list.length,
    total, teamTotals, storm: storm && now() < storm.until ? storm : null,
  };
  const j = JSON.stringify(board);
  if (j === lastBoard) return;
  lastBoard = j;
  await set(ref(db, `sessions/${code}/events/gcb`), { ...board, t: serverTimestamp() }).catch((e) => console.error(e));
}

function tickRound() {
  if (!round) return;
  const left = Math.max(0, round.ends - now());
  const t = round.state === "done" ? "Done" : `${Math.floor(left / 60000)}:${String(Math.floor((left % 60000) / 1000)).padStart(2, "0")}`;
  $("gc-live-time").textContent = t;
  $("gc-proj-time").textContent = t;
  if (round.state === "live" && left <= 0) void endRound("⏰ Time's up! Final scores are below.");
}

$("gc-start").onclick = async () => {
  const st = playSets();
  if (!code) return;
  if (!st || !st.qs.length) return flash("gc-msg", "Pick a question set first (or make one with ➕ New set).");
  const min = Number(val("gc-min"));
  const id = Date.now().toString(36);
  const mode = ((document.querySelector<HTMLInputElement>('input[name="gc-mode"]:checked'))?.value ?? "classic") as GCMode;
  const kids = Object.keys(whoNow);
  // Feed the 5,000: a hard-but-possible goal for this class: about 3 right answers a minute each
  const goal = 5000;
  const per = Math.max(5, Math.ceil(goal / Math.max(1, kids.length * min * 3) / 5) * 5);
  // Boats: alternate students between the two boats (late arrivals get a boat by their id)
  const teams: Record<string, number> = {};
  kids.sort((a, b) => String(whoNow[a].n).localeCompare(String(whoNow[b].n))).forEach((uid, i) => (teams[uid] = i % 2));
  const r = { id, title: st.title, qs: st.qs, ends: now() + min * 60000, state: "live" as const, mode, goal, teams };
  try {
    await set(ref(db, `sessions/${code}/events/gc`), { k: "gc", t: serverTimestamp(), dur: min * 60000 + 600000, ...r, per, start: now() });
    follow(r);
    flash("gc-msg", mode === "classic"
      ? `The round is on for ${min} minutes ✔ Students: sit at a parchment in the Bet Midrash.`
      : `${MODE_NAMES[mode]} is on for ${min} minutes ✔ It opened for everyone in the class.`);
  } catch (e) {
    console.error(e);
    flash("gc-msg", "Couldn't start the round. Check the internet and try again.");
  }
};

async function endRound(msg: string) {
  if (!round || round.state === "done" || !code) return;
  round.state = "done";
  round.ends = Math.min(round.ends, now());
  buttons();
  tickRound();
  try {
    await update(ref(db, `sessions/${code}/events/gc`), { state: "done", ends: round.ends });
    queueBoard(true);
    flash("gc-msg", msg);
  } catch (e) {
    console.error(e);
    flash("gc-msg", "Couldn't end the round. Check the internet and try again.");
  }
}
// Click the timer (here, or on the projector window) for one more minute, like Gimkit
async function addMinute() {
  if (!code) return;
  if (round && round.state === "live" && round.ends > now()) {
    round.ends += 60000;
    tickRound();
    await update(ref(db, `sessions/${code}/events/gc`), { ends: round.ends }).catch((e) => console.error(e));
    flash("gc-msg", "⏱ +1 minute");
    return;
  }
  if (fishG) await fishG.addMinute();
  if (egG) await egG.addMinute();
}
for (const id of ["gc-live-time", "gc-proj-time", "fish-time", "eg-time"]) {
  const t = $(id);
  t.classList.add("add-min");
  t.title = "Click to add 1 minute";
  t.onclick = (e) => { e.stopPropagation(); void addMinute(); };
}
window.addEventListener("storage", (e) => { if (e.key === "addMinute" && e.newValue) void addMinute(); });
$("gc-stop").onclick = () => { if (confirm("End the round now?")) void endRound("Round ended ✔"); };
$("gc-go").onclick = () => void sendEvent({ k: "gc_go" }, 10, "gc-msg", "Sending everyone to the Bet Midrash ✔ (they go as soon as they're free)");
$("place-go").onclick = () => {
  const sel = $<HTMLSelectElement>("place-pick");
  void sendEvent({ k: "go_place", to: sel.value }, 10, "gc-msg", `Sending everyone to ${sel.selectedOptions[0]?.textContent ?? "the town"} ✔ (not anyone in a class game)`);
};
// (a class game still going ends first: otherwise it would keep pulling everyone back into it)
$("gc-back").onclick = async () => {
  if (wolf && wolf.g.state !== "done") await wolf.end().catch(() => {});
  if (fishG && fishG.g.state !== "done") await fishG.end().catch(() => {});
  if (egG && egG.g.state !== "done") await egG.end().catch(() => {});
  if (fc && fc.state !== "done") await fcFinish("Game over.").catch(() => {});
  void sendEvent({ k: "gc_back" }, 10, "gc-msg", "Sending everyone back ✔");
};

// ---- projector view (big leaderboard for the class)
function renderProjector() {
  if ($("gc-projector").hidden) return;
  $("gc-proj-title").textContent = round ? `📜 ${round.title}` : "📜 Bet Midrash";
  $("gc-proj-board").replaceChildren(...ranked().slice(0, 10).map((p) => {
    const li = document.createElement("li");
    const n = document.createElement("span"); n.textContent = p.n;
    const pts = document.createElement("strong"); pts.textContent = `🪙 ${p.pts.toLocaleString()}`;
    li.append(n, pts);
    return li;
  }));
}
$("gc-proj").onclick = () => openProjector();
const closeProj = () => { $("gc-projector").hidden = true; if (document.fullscreenElement) void document.exitFullscreen().catch(() => {}); };
$("gc-projector").onclick = closeProj;
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !$("gc-projector").hidden) closeProj(); });

// ---------------------------------------------------------------- Four Corners
// The teacher's page runs it: it writes events/corners (the question and who's still in); the
// students' games move everyone to the Four Corners room (maps/136). When time runs out it reads
// where everyone stands to see who picked right. It runs by itself: the first question comes when
// everyone has arrived (or after LOBBY_S), the next one RESULT_S after each answer is shown.
const FC_LOBBY_S = 15;
const FC_RESULT_S = 7;
interface FC {
  id: string; qs: GCQ[]; order: number[]; qn: number;
  alive: Record<string, boolean> | null;   // (no one is out anymore: always null)
  /** right answers so far, per student */
  scores: Record<string, number>;
  state: "lobby" | "ask" | "result" | "done";
  cur: GCQ | null; ends: number;
  /** when the next question comes by itself (0: paused) */
  next: number;
  auto: boolean;
}
let fc: FC | null = null;
let fcTimer: () => void = () => {};
let fcStop: Unsubscribe | null = null;
let fcSpots: Record<string, { x?: number; y?: number }> = {};

function fcSession(c: string) {
  if (!c && wolf) { wolf.stop(); wolf = null; wolfRender(); }
  if (!c && fishG) { fishG.stop(); fishG = null; fishRender(); }
  if (!c && egG) { egG.stop(); egG = null; egRender(); }
  $("fc-play").hidden = !c;
  $("fc-off").hidden = !!c;
  if (!c) fcReset();
}
function fcReset() {
  fc = null;
  fcTimer();
  fcStop?.();
  fcStop = null;
  fcButtons();
  $("fc-live").hidden = true;
}
function fcButtons() {
  $("fc-start").hidden = !!fc && fc.state !== "done";
  $("fc-next").hidden = !fc || fc.state === "ask" || fc.state === "done";
  $("fc-auto").hidden = !fc || fc.state === "done";
  $("fc-auto").textContent = fc?.auto ? "⏸ Pause after this question" : "▶ Keep going by itself";
  $("fc-end").hidden = !fc || fc.state === "done";
}
const fcName = (uid: string) => String(whoNow[uid]?.n || "Player");
/** Everyone in the Four Corners room (nobody is ever out: a wrong answer just doesn't score) */
const fcEveryone = (): string[] => Object.keys(fcSpots);
function fcRender() {
  if (!fc) return;
  $("fc-live").hidden = false;
  const q = fc.cur;
  const left = Math.max(0, Math.ceil((fc.ends - now()) / 1000));
  const nextIn = fc.next ? Math.max(0, Math.ceil((fc.next - now()) / 1000)) : 0;
  $("fc-q").textContent = fc.state === "lobby"
    ? `Everyone is heading to the Four Corners room. ${fc.next ? `First question in ${nextIn}s (or when everyone is there).` : "Press ❓ Next question when you're ready."}`
    : q ? `${fc.qn}. ${q.q}${fc.state === "ask" ? `  (⏱ ${left}s)` : fc.state === "result" ? (fc.next ? `  · next question in ${nextIn}s` : "  · paused") : ""}` : "";
  const players = fcEveryone();
  const counts = [0, 0, 0, 0];
  let none = 0;
  for (const uid of players) {
    const p = fcSpots[uid];
    const z = cornerOf(Number(p.x), Number(p.y));
    if (z >= 0 && q && z < q.c.length) counts[z]++; else none++;
  }
  $("fc-counts").replaceChildren(...(q && fc.state !== "lobby" ? q.c.map((t, i) => {
    const li = document.createElement("li");
    li.className = `fc-c${i}` + (fc!.state !== "ask" && i === q.a ? " right" : "");
    li.textContent = `${CORNER_LABELS[i]}: ${answerText(t)} · ${counts[i]} standing here${fc!.state !== "ask" && i === q.a ? " ✔" : ""}`;
    return li;
  }) : []));
  const top = fcTop(5).map(([uid, n]) => `${fcName(uid)} ${n}`).join(" · ");
  $("fc-status").textContent = (fc.state === "done" ? "Game over." : `${players.length} in the room${none && fc.state === "ask" ? ` · ${none} not on a color yet` : ""}`)
    + (top ? ` · Most right: ${top}` : "");
}
/** The top students by right answers: [uid, how many] */
function fcTop(n: number): [string, number][] {
  return Object.entries(fc?.scores ?? {}).filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1] || fcName(a[0]).localeCompare(fcName(b[0]))).slice(0, n);
}
async function fcWrite(extra: Record<string, unknown>) {
  if (!fc || !code) return;
  await set(ref(db, `sessions/${code}/events/corners`), {
    k: "corners", t: serverTimestamp(), dur: 3 * 3600000, id: fc.id, state: fc.state, qn: fc.qn,
    alive: null, scores: fc.scores, top: fcTop(5).map(([uid, n]) => ({ n: fcName(uid), s: n })), next: fc.next || 0,
    qs: fc.qs, order: fc.order, auto: fc.auto,   // (so a reopened teacher's page can carry on)
    ...extra,
  });
}

$("fc-start").onclick = async () => {
  void standUp();   // (a class game takes them out of their seats)
  const st = playSets();
  if (!code) return;
  const usable = st ? st.qs.filter((q) => q.c.length >= 2 && q.c.length <= 4) : [];
  if (!usable.length) return flash("fc-msg", "Pick a question set first (in 📜 Bet Midrash above).");
  fc = { id: Date.now().toString(36), qs: usable, order: usable.map((_, i) => i).sort(() => Math.random() - 0.5), qn: 0, alive: null, scores: {}, state: "lobby", cur: null, ends: 0,
    next: now() + FC_LOBBY_S * 1000, auto: true };
  fcStop?.();
  fcStop = onValue(ref(db, `sessions/${code}/maps/${FC_MAP}`), (s) => { fcSpots = (s.val() ?? {}) as typeof fcSpots; fcRender(); });
  fcTimer();
  fcTimer = every(fcTick, 500);
  try {
    await fcWrite({});   // the students' games see it and go to the Four Corners room
    flash("fc-msg", "Four Corners! Everyone is heading to the Four Corners room ✔");
  } catch (e) {
    console.error(e);
    flash("fc-msg", "Couldn't start. Check the internet and try again.");
  }
  fcButtons();
  fcRender();
};

$("fc-next").onclick = () => void fcAsk();
$("fc-auto").onclick = () => {
  if (!fc || fc.state === "done") return;
  fc.auto = !fc.auto;
  // paused: the next question waits for ❓ Next question; going again: soon
  fc.next = fc.auto && fc.state !== "ask" ? now() + FC_RESULT_S * 1000 : 0;
  fcButtons();
  fcRender();
  void fcWrite(fc.cur ? { q: fc.cur.q, c: fc.cur.c, a: fc.cur.a, ends: fc.ends } : {}).catch(() => {});
};

async function fcAsk() {
  if (!fc || fc.state === "ask" || fc.state === "done") return;
  if (fc.qn >= fc.order.length) return void fcFinish("Out of questions!");
  const q = mixAnswers(fc.qs[fc.order[fc.qn]]);
  fc.qn++;
  fc.cur = q;
  fc.state = "ask";
  fc.next = 0;
  fc.ends = now() + Number(val("fc-secs")) * 1000;
  fcButtons();
  fcRender();
  await fcWrite({ q: q.q, c: q.c, a: q.a, ends: fc.ends }).catch((e) => { console.error(e); flash("fc-msg", "Couldn't send the question."); });
}

/** Students in class right now (not away), to tell when everyone has made it to the room */
function fcExpected(): number {
  return Object.values(whoNow).filter((w) => w && !(w as { away?: boolean }).away).length;
}

function fcTick() {
  if (!fc) return;
  fcRender();
  if (fc.state === "ask" && now() >= fc.ends + 1000) void fcResolve();
  else if (fc.state === "lobby" && fc.next) {
    const here = fcEveryone().length;
    // everyone is here (give them a few seconds to look around first), or time's up
    if (now() >= fc.next || (here > 0 && here >= fcExpected() && now() >= fc.next - (FC_LOBBY_S - 6) * 1000)) void fcAsk();
  } else if (fc.state === "result" && fc.auto && fc.next && now() >= fc.next) void fcAsk();
}

async function fcResolve() {
  if (!fc || fc.state !== "ask" || !fc.cur || !code) return;
  fc.state = "result";
  // where everyone stands now (fresh from the server)
  const spots = ((await get(ref(db, `sessions/${code}/maps/${FC_MAP}`)).catch(() => null))?.val() ?? fcSpots) as typeof fcSpots;
  fcSpots = spots;
  // everyone in the right corner scores (and earns coins); a wrong answer just doesn't score
  const right = fcEveryone().filter((uid) => cornerOf(Number(spots[uid].x), Number(spots[uid].y)) === fc!.cur!.a);
  for (const uid of right) fc.scores[uid] = (fc.scores[uid] ?? 0) + 1;
  const outOfQs = fc.qn >= fc.order.length;
  fc.next = fc.auto && !outOfQs ? now() + FC_RESULT_S * 1000 : 0;
  fcButtons();
  fcRender();
  await fcWrite({ q: fc.cur.q, c: fc.cur.c, a: fc.cur.a, ends: fc.ends, right }).catch((e) => console.error(e));
  flash("fc-msg", `${right.length} got it right.`);
  if (outOfQs) setTimeout(() => void fcFinish("Out of questions!"), 5000);
}

async function fcFinish(msg: string) {
  if (!fc || fc.state === "done") return;
  fc.state = "done";
  fc.next = 0;
  // the winners: the most right answers (ties all win)
  const best = Math.max(0, ...Object.values(fc.scores));
  const winners = best > 0 ? Object.keys(fc.scores).filter((uid) => fc!.scores[uid] === best) : [];
  fcButtons();
  fcRender();
  await fcWrite({ q: fc.cur?.q ?? "", c: fc.cur?.c ?? [], a: fc.cur?.a ?? 0, winners, winnerNames: winners.map(fcName) }).catch((e) => console.error(e));
  flash("fc-msg", `${msg} ${winners.length ? `Winner${winners.length > 1 ? "s" : ""}: ${winners.map(fcName).join(", ")} (${best} right)` : ""}`);
}
$("fc-end").onclick = () => void fcFinish("Game over.");

// ---------------------------------------------------------------- Wolves Among the Sheep
// The game itself runs in wolfhost.ts; this is its panel on the teacher's page.
let wolf: WolfHost | null = null;
/** a "Remove" button on a player in a class game's list (a student who left class, etc.) */
function kickBtn(name: string, kick: () => Promise<void>) {
  const b = Object.assign(document.createElement("button"), { className: "kick", textContent: "🚪 Remove", title: `Take ${name} out of this game` });
  b.onclick = (e) => {
    e.stopPropagation();
    if (!confirm(`Take ${name} out of this game? Their tasks won't be needed anymore, and they go back to the Bet Midrash.`)) return;
    b.disabled = true;
    void kick();
  };
  return b;
}
const hostDB: HostDB = {
  set: (p, v) => set(ref(db, p), v),
  get: async (p) => (await get(ref(db, p))).val(),
  on: (p, cb) => onValue(ref(db, p), (s) => cb(s.val())),
  now,
};
$("wolf-start").onclick = async () => {
  void standUp();   // (a class game takes them out of their seats)
  if (!code) return;
  if (!WOLF_MAP) return flash("fc-msg", "The village map for Wolves Among the Sheep isn't ready yet.");
  const st = playSets();
  const usable = st ? st.qs.filter((q) => q.c.length >= 2 && q.c.length <= 4) : [];
  if (!usable.length) return flash("fc-msg", "Pick a question set first.");
  wolf?.stop();
  wolf = new WolfHost(hostDB, code, { map: WOLF_MAP, qs: usable, wolves: Number(val("wolf-n")), talkS: Number(val("wolf-talk")), voteS: 20, expected: fcExpected, name: fcName });
  wolf.onChange = wolfRender;
  try {
    await wolf.start();
    flash("fc-msg", "Wolves Among the Sheep! Everyone is heading to the village ✔");
  } catch (e) {
    console.error(e);
    flash("fc-msg", "Couldn't start. Check the internet and try again.");
  }
  wolfRender();
};
$("wolf-meet").onclick = () => void wolf?.meeting("Your teacher called a meeting!");
$("wolf-end").onclick = () => void wolf?.end();
// after a game: the same game again (same question sets and options), or back to set up a new one
$("wolf-again").onclick = () => $("wolf-start").click();
$("wolf-new").onclick = () => { wolf?.stop(); wolf = null; wolfRender(); goTab("games", 1); };
function wolfRender() {
  const w = wolf;
  $("wolf-live").hidden = !w;
  if (!w) return;
  const g = w.g;
  const t = (ms: number) => Math.max(0, Math.ceil((ms - now()) / 1000));
  $("wolf-status").textContent = g.state === "join" ? `Everyone is heading to the village · ${Object.keys(g.names).length} ready · roles in ${t(g.ends)}s (or when everyone is there)`
    : g.state === "play" ? `Playing · 🐑 ${w.count("sheep")} sheep awake · 🐺 ${w.count("wolf")} wolves`
    : g.state === "meeting" ? `📢 Meeting: ${g.meeting?.why} · voting in ${t(g.meeting?.talkEnds ?? 0)}s`
    : g.state === "vote" ? `🗳️ Voting · ${t(g.meeting?.voteEnds ?? 0)}s left`
    : g.state === "result" ? (g.result?.skipped ? "Nobody was sent out." : `${g.result?.name} was sent out: ${g.result?.wolf ? "a wolf!" : "not a wolf."}`)
    : g.winner ? `Game over: the ${g.winner} win!` : "Game over.";
  const pct = g.tasksGoal ? Math.min(100, Math.round((g.tasksDone / g.tasksGoal) * 100)) : 0;
  $("wolf-hfill").style.width = `${pct}%`;
  $("wolf-htext").textContent = `Sheep's tasks ${g.tasksDone}/${g.tasksGoal || "–"} (${pct}%)`;
  $("wolf-meet").hidden = g.state !== "play";
  $("wolf-end").hidden = g.state === "done";
  $("wolf-again").hidden = g.state !== "done";
  $("wolf-new").hidden = g.state !== "done";
  const uids = Object.keys(w.roles).length ? Object.keys(w.roles) : Object.keys(g.names);
  $("wolf-players").replaceChildren(...uids.sort((a, b) => w.nm(a).localeCompare(w.nm(b))).map((u) => {
    const li = document.createElement("li");
    const r = w.roles[u];
    li.className = `${r ?? ""}${g.asleep[u] ? " asleep" : ""}`;
    const sc = w.scores[u];
    const out = !!g.kicked?.[u];
    if (out) li.className += " kicked";
    li.textContent = `${r === "wolf" ? "🐺" : r === "sheep" ? "🐑" : "⏳"} ${w.nm(u)}${out ? " · removed" : g.asleep[u] ? (g.asleep[u].body ? " 💤" : " 🚪") : ""}${sc ? ` · ✔ ${sc.r}/${sc.n}` : ""}`;
    if (!out && g.state !== "done") li.append(kickBtn(w.nm(u), () => w.kick(u)));
    return li;
  }));
  $("wolf-log").replaceChildren(...w.log.map((x) => Object.assign(document.createElement("li"), { textContent: x })));
}
setInterval(() => { if (wolf && wolf.g.state !== "done") wolfRender(); }, 1000);

// The live map: the Wolves maps with every student on them (roles showing; for the teacher only)
const WOLF_MAP_NAMES: Record<number, string> = { 137: "Village", 138: "West House", 139: "East House", 140: "Stair House", 141: "Upstairs", 142: "Long House", 143: "Synagogue", 144: "Hedge Maze" };
const wolfPics: Record<number, HTMLImageElement> = {};
let wolfMapSel = WOLF_MAP;
function wolfPic(m: number) {
  if (!wolfPics[m]) { const im = new Image(); im.src = `wolfmap/${m}.webp`; im.onload = () => drawWolfMap(); wolfPics[m] = im; }
  return wolfPics[m];
}
function drawWolfMap() {
  const w = wolf;
  if (!w) return;
  const T = 16;
  const g = w.g;
  // who's on which map (a student who fell asleep stays where they fell)
  const on: Record<number, { u: string; x: number; y: number }[]> = {};
  for (const [u, p] of Object.entries(w.spots)) {
    const a = g.asleep[u];
    const m = a ? a.m : Number(p.m), x = a ? a.x : Number(p.x), y = a ? a.y : Number(p.y);
    if (!Number.isFinite(m) || !Number.isFinite(x)) continue;
    (on[m] ??= []).push({ u, x, y });
  }
  $("wolf-map-tabs").replaceChildren(...WOLF_MAPS.map((m) => {
    const b = document.createElement("button");
    b.type = "button";
    const n = (on[m] ?? []).length;
    b.textContent = `${WOLF_MAP_NAMES[m] ?? m}${n ? ` (${n})` : ""}`;
    b.className = m === wolfMapSel ? "on" : "";
    b.onclick = () => { wolfMapSel = m; drawWolfMap(); };
    return b;
  }));
  const im = wolfPic(wolfMapSel);
  const cv = $("wolf-map") as HTMLCanvasElement;
  if (!im.complete || !im.naturalWidth) return;
  // drawn at 2x so names stay sharp
  const S = 2;
  if (cv.width !== im.naturalWidth * S) { cv.width = im.naturalWidth * S; cv.height = im.naturalHeight * S; }
  const c = cv.getContext("2d")!;
  c.imageSmoothingEnabled = false;
  c.drawImage(im, 0, 0, cv.width, cv.height);
  c.textAlign = "center";
  for (const { u, x, y } of on[wolfMapSel] ?? []) {
    const cx = (x + 0.5) * T * S, cy = (y + 0.5) * T * S;
    const role = w.roles[u];
    const asleep = !!g.asleep[u];
    c.beginPath();
    c.arc(cx, cy, 14, 0, Math.PI * 2);
    c.fillStyle = asleep ? "#8a8f9c" : role === "wolf" ? "#d8382c" : role === "sheep" ? "#ffffff" : "#f2b33d";
    c.fill();
    c.lineWidth = 3; c.strokeStyle = "#1b2347"; c.stroke();
    c.font = "18px sans-serif";
    c.fillText(asleep ? "💤" : role === "wolf" ? "🐺" : role === "sheep" ? "🐑" : "", cx, cy + 6);
    c.font = "bold 18px sans-serif";
    c.lineWidth = 4; c.strokeStyle = "rgba(0,0,0,.8)";
    const name = w.nm(u);
    c.strokeText(name, cx, cy - 19);
    c.fillStyle = "#fff"; c.fillText(name, cx, cy - 19);
  }
}
setInterval(() => { if (wolf) drawWolfMap(); }, 500);
// ?wolfmapdemo: a pretend game, to check the live map
if (new URLSearchParams(location.search).has("wolfmapdemo")) {
  const fake = { g: { asleep: { c: { n: "Caleb", m: 137, x: 20, y: 14, s: "", body: true } }, state: "play", names: {} }, roles: { a: "wolf", b: "sheep", c: "sheep", d: "sheep" },
    spots: { a: { m: 137, x: 14, y: 12 }, b: { m: 137, x: 9, y: 9 }, c: { m: 137, x: 20, y: 14 }, d: { m: 143, x: 10, y: 8 } }, count: () => 1, log: [], here: () => [], nm: (u: string) => ({ a: "Levi", b: "Miriam", c: "Caleb", d: "Ruth" } as Record<string, string>)[u] ?? u };
  wolf = fake as unknown as WolfHost;
  $("wolf-live").hidden = false;
  goTab("games", 1);
  drawWolfMap();
}

// ---------------------------------------------------------------- Fishers of Men
// Each student's page runs their own fishing; fishhost.ts keeps the clock and the leaderboard.
let fishG: FishHost | null = null;
$("fish-start").onclick = async () => {
  void standUp();   // (a class game takes them out of their seats)
  if (!code) return;
  const st = playSets();
  const usable = st ? st.qs.filter((q) => q.c.length >= 2 && q.c.length <= 4) : [];
  if (!usable.length) return flash("fc-msg", "Pick a question set first.");
  fishG?.stop();
  fishG = new FishHost(hostDB, code, usable, {
    min: Number(val("fish-min")), bait: Number(val("fish-bait")), wait: Number(val("fish-wait")), price: Number(val("fish-price")),
    start: Number(val("fish-start-money")), spots: Number(val("fish-spots")), late: val("fish-late") === "1", coins: Number(val("fish-coins")),
  });
  fishG.onChange = fishRender;
  try {
    await fishG.start();
    flash("fc-msg", "Fishers of Men! Everyone is heading to Capernaum Shore ✔");
  } catch (e) {
    console.error(e);
    flash("fc-msg", "Couldn't start. Check the internet and try again.");
  }
  fishRender();
};
$("fish-end").onclick = () => void fishG?.end();
$("fish-again").onclick = () => $("fish-start").click();
$("fish-new").onclick = () => { fishG?.stop(); fishG = null; fishRender(); goTab("games", 1); };
function fishRender() {
  const f = fishG;
  $("fish-live").hidden = !f;
  if (!f) return;
  const g = f.g;
  const left = g.ends ? Math.max(0, Math.ceil((g.ends - now()) / 1000)) : -1;
  const st = g.stats;
  $("fish-status").textContent = g.state === "done" ? "Game over." : `Playing · ${g.board.length} fishing · ✔ ${st.right}/${st.asked} right · 🐟 ${st.caught} caught`;
  $("fish-time").hidden = g.state === "done" || left < 0;
  $("fish-time").textContent = left >= 0 ? `⏱ ${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}` : "";
  $("fish-end").hidden = g.state === "done";
  $("fish-again").hidden = g.state !== "done";
  $("fish-new").hidden = g.state !== "done";
  $("fish-board").replaceChildren(...g.board.map((r) => {
    const a = f.acts[r.u];
    const li = Object.assign(document.createElement("li"), { textContent: `${r.n} · ${fmtMoney(r.e)} earned · ${SPOTS[r.spot]?.name ?? ""}${a ? ` · ✔ ${a.r}/${a.q}` : ""}` });
    if (g.state !== "done") li.append(kickBtn(r.n, () => f.kick(r.u)));
    return li;
  }));
  $("fish-missed").replaceChildren(...g.missed.map((m) => Object.assign(document.createElement("li"), { textContent: `${m.q} (missed ${m.w}×)` })));
}
setInterval(() => { if (fishG && fishG.g.state !== "done") fishRender(); }, 1000);

// ---------------------------------------------------------------- Escape to Egypt
// egypthost.ts runs it (jobs, jail, the steps, class points); each student's page asks the questions.
let egG: EgyptHost | null = null;
$("eg-start").onclick = async () => {
  void standUp();   // (a class game takes them out of their seats)
  if (!code) return;
  const st = playSets();
  const usable = st ? st.qs.filter((q) => q.c.length >= 2 && q.c.length <= 4) : [];
  if (!usable.length) return flash("fc-msg", "Pick a question set first.");
  egG?.stop();
  egG = new EgyptHost(hostDB, code, usable, {
    min: Number(val("eg-min")), each: Number(val("eg-each")), level: val("eg-level"), penalty: Number(val("eg-penalty")), coins: Number(val("eg-coins")), wait: Number(val("eg-wait")), chaos: val("eg-chaos-opt") !== "0", rain: val("eg-rain-opt") === "1", breakout: Number(val("eg-breakout")) || 30,
  }, fcExpected);
  egG.onChange = egRender;
  try {
    await egG.start();
    flash("fc-msg", "Escape to Egypt! Everyone is heading to Bethlehem ✔");
  } catch (e) {
    console.error(e);
    flash("fc-msg", "Couldn't start. Check the internet and try again.");
  }
  egRender();
};
$("eg-end").onclick = () => void egG?.end();
$("eg-free").onclick = () => void egG?.freeAll();
$("eg-sprint").onclick = () => void egG?.chaos("sprint");
$("eg-search").onclick = () => void egG?.chaos("search");
$("eg-cloud").onclick = () => void egG?.chaos("cloud");
$("eg-extra").onclick = () => void egG?.chaos(egG.g.fx.extra ? "calm" : "extra");
$("eg-rain").onclick = () => void egG?.setRain(!egG.g.fx.rain);
$<HTMLSelectElement>("eg-breakout-live").onchange = () => void egG?.setBreakout(Number(val("eg-breakout-live")));
$<HTMLSelectElement>("eg-speed").onchange = () => void egG?.setSpeed(SPEEDS[Number(val("eg-speed"))]?.m ?? 1);
$<HTMLInputElement>("eg-auto").onchange = () => void egG?.setAuto($<HTMLInputElement>("eg-auto").checked);
$("eg-again").onclick = () => $("eg-start").click();
$("eg-new").onclick = () => { egG?.stop(); egG = null; egRender(); goTab("games", 1); };
function egRender() {
  const h = egG;
  $("eg-live").hidden = !h;
  if (!h) return;
  const g = h.g;
  const t = now();
  const left = g.ends ? Math.max(0, Math.ceil((g.ends - t) / 1000)) : -1;
  const jailN = Object.keys(g.jail).length;
  $("eg-status").textContent = g.state === "join" ? `Everyone is picking a character · ${h.players().filter((u) => h.acts[u]?.ready).length} ready · starts in ${Math.max(0, Math.ceil((g.starts - t) / 1000))}s (or when everyone is ready)`
    : g.state === "jobs" ? `📋 Jobs ${g.jobsDone}/${g.jobsGoal} · 🔒 ${jailN} in jail · ${egLevel(g.opts.level).name} soldiers`
    : g.state === "gather" ? `🏠 Meeting at the family's house: ${g.inHouse}/${g.here} inside`
    : g.state === "escape" ? `🏃 Escaping! ${Object.keys(g.safe).length}/${g.here} out · ⭐ ${g.points} points`
    : g.winner === "family" ? `🎉 The family got away! ⭐ ${g.points} points` : g.winner === "time" ? `🌅 Time ran out. The family hid (they got ${g.progress}% of the way).` : "Game over.";
  $("eg-time").hidden = g.state === "done" || g.state === "join" || left < 0;
  $("eg-time").textContent = left >= 0 ? `⏱ ${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}` : "";
  $("eg-free").hidden = !jailN || g.state === "done";
  // the chaos buttons (while the game is on)
  const on = g.state === "jobs" || g.state === "gather" || g.state === "escape";
  $("eg-chaos").hidden = !on;
  $("eg-extra").textContent = g.fx.extra ? "⚔️ Send the extra soldiers away" : "⚔️ Send 3 more soldiers";
  $("eg-rain").textContent = g.fx.rain ? "🌧️ Heavy rain: ON (stop it)" : "🌧️ Heavy rain: off";
  const bo = $<HTMLSelectElement>("eg-breakout-live");
  if (document.activeElement !== bo) {
    const n = String(g.opts.breakout ?? 30);
    if (![...bo.options].some((o) => o.value === n)) bo.append(Object.assign(document.createElement("option"), { value: n, textContent: `${n} right` }));
    bo.value = n;
  }
  // the class hour's night, for the projector's board (kept in this browser)
  if (g.state === "done" && g.winner && code) {
    try {
      const done = JSON.parse(localStorage.getItem("egyptDone") ?? "[]") as string[];
      if (!done.includes(g.id)) {
        const recs = JSON.parse(localStorage.getItem("egyptRecords") ?? "[]") as unknown[];
        recs.push({ hour: code[0], at: Date.now(), won: g.winner === "family", points: g.points, progress: g.progress, secs: Math.max(0, Math.round((g.ends - g.starts) / 1000)) });
        localStorage.setItem("egyptRecords", JSON.stringify(recs.slice(-200)));
        localStorage.setItem("egyptDone", JSON.stringify([...done, g.id].slice(-50)));
      }
    } catch { /* ignore */ }
  }
  const auto = $<HTMLInputElement>("eg-auto");
  if (document.activeElement !== auto) auto.checked = g.fx.auto;
  const sp = $<HTMLSelectElement>("eg-speed");
  if (document.activeElement !== sp) sp.value = String(Math.max(0, SPEEDS.findIndex((x) => x.m === g.fx.speed)));
  const fxOn = [t < g.fx.sprint ? `🏃 sprinting ${Math.ceil((g.fx.sprint - t) / 1000)}s` : "", t < g.fx.search ? `🔦 search party ${Math.ceil((g.fx.search - t) / 1000)}s` : "",
    t < g.fx.cloud ? `☁️ clouds ${Math.ceil((g.fx.cloud - t) / 1000)}s` : "", g.fx.extra ? "⚔️ 9 soldiers out" : "", g.fx.auto && g.fx.next ? `🎲 next surprise in ${Math.max(0, Math.ceil((g.fx.next - t) / 1000))}s` : ""].filter(Boolean);
  $("eg-fx").textContent = fxOn.join(" · ");
  $("eg-end").hidden = g.state === "done";
  $("eg-again").hidden = g.state !== "done";
  $("eg-new").hidden = g.state !== "done";
  $("eg-players").replaceChildren(...h.players().sort((a, b) => h.nm(a).localeCompare(h.nm(b))).map((u) => {
    const a = h.acts[u];
    const mine = h.jobsOf(u);
    const done = mine.filter((j) => a?.done?.[j]).length;
    const where = g.jail[u] ? " 🔒" : g.safe[u] ? " 🛤️" : "";
    const li = Object.assign(document.createElement("li"), { textContent: `${h.nm(u)}${where} · 📋 ${done}/${mine.length}${a?.help ? ` +${a.help}` : ""} · ✔ ${a?.r ?? 0}/${a?.q ?? 0}${u === g.leader && g.state === "escape" ? " · 🫏 leads" : ""}` });
    if (g.state !== "done") li.append(kickBtn(h.nm(u), () => h.kick(u)));
    return li;
  }));
  $("eg-log").replaceChildren(...h.log.map((x) => Object.assign(document.createElement("li"), { textContent: x })));
}
setInterval(() => { if (egG && egG.g.state !== "done") egRender(); }, 1000);

// ---------------------------------------------------------------- class report
// Students send their progress on this class's sets (answers/progress/<uid>: learned per set,
// rounds, and right/wrong per question). Shown as a table plus the most missed questions.
interface ProgSet { title: string; total: number; learned: number; plays: number; lastR: number; lastW: number; best: number }
interface ProgQ { s: string; q: string; a: string; r: number; w: number }
interface Prog { n?: string; sets?: ProgSet[]; qs?: ProgQ[] }
let progress: Record<string, Prog> = {};
let progStop: Unsubscribe | null = null;

function reportSession(c: string) {
  $("rp-on").hidden = !c;
  $("rp-off").hidden = !!c;
  progStop?.();
  progStop = null;
  progress = {};
  if (!c) return;
  progStop = onValue(ref(db, `sessions/${c}/answers/progress`), (s) => { progress = (s.val() ?? {}) as Record<string, Prog>; renderReport(); });
}
const reportTitles = () => mine().map((x) => x.title).sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
const cellClass = (p: ProgSet | undefined) => !p || (!p.plays && !p.learned) ? "none" : p.learned / Math.max(1, p.total) >= 0.8 ? "strong" : p.learned / Math.max(1, p.total) >= 0.34 ? "mid" : "work";

function renderReport() {
  const titles = reportTitles();
  const kids = Object.values(progress).sort((a, b) => String(a.n).localeCompare(String(b.n)));
  const table = $("rp-table");
  const head = document.createElement("tr");
  head.append(Object.assign(document.createElement("th"), { textContent: "Student" }), ...titles.map((t) => Object.assign(document.createElement("th"), { textContent: t })));
  const rows = kids.map((k) => {
    const tr = document.createElement("tr");
    tr.append(Object.assign(document.createElement("td"), { className: "name", textContent: k.n || "Player" }));
    for (const t of titles) {
      const p = (k.sets ?? []).find((x) => x.title === t);
      const td = document.createElement("td");
      td.className = cellClass(p);
      td.textContent = p && (p.plays || p.learned) ? `${p.learned}/${p.total}  ▶${p.plays}` : "–";
      if (p?.plays) td.title = `Last round: ${p.lastR} right, ${p.lastW} missed. Best: ${p.best} coins.`;
      tr.append(td);
    }
    return tr;
  });
  // class average per set
  const avg = document.createElement("tr");
  avg.className = "avg";
  avg.append(Object.assign(document.createElement("td"), { className: "name", textContent: "Class average" }));
  for (const t of titles) {
    const ps = kids.map((k) => (k.sets ?? []).find((x) => x.title === t)).filter((p): p is ProgSet => !!p && p.total > 0 && (p.plays > 0 || p.learned > 0));
    const pct = ps.length ? Math.round((ps.reduce((a, p) => a + p.learned / p.total, 0) / ps.length) * 100) : 0;
    avg.append(Object.assign(document.createElement("td"), { textContent: ps.length ? `${pct}% learned` : "–" }));
  }
  table.replaceChildren(head, ...(rows.length ? rows : [Object.assign(document.createElement("tr"), { innerHTML: `<td colspan="${titles.length + 1}">No students yet.</td>` })]), ...(rows.length ? [avg] : []));
  // most missed questions (at least 3 tries across the class)
  const tally = new Map<string, ProgQ & { who: number }>();
  for (const k of kids) for (const q of k.qs ?? []) {
    if (!titles.includes(q.s)) continue;
    const key = `${q.s}|${q.q}`;
    const t = tally.get(key) ?? { ...q, r: 0, w: 0, who: 0 };
    t.r += Number(q.r) || 0;
    t.w += Number(q.w) || 0;
    if (Number(q.w) > 0) t.who++;
    tally.set(key, t);
  }
  const missed = [...tally.values()].filter((t) => t.w > 0 && t.r + t.w >= 3)
    .sort((a, b) => b.w / (b.r + b.w) - a.w / (a.r + a.w) || b.w - a.w).slice(0, 12);
  $("rp-missed").replaceChildren(...(missed.length ? missed.map((t) => {
    const li = document.createElement("li");
    const pct = Math.round((t.w / (t.r + t.w)) * 100);
    li.append(
      Object.assign(document.createElement("strong"), { textContent: t.q }),
      document.createTextNode(` missed ${t.w} of ${t.r + t.w} times (${pct}%), by ${t.who} ${t.who === 1 ? "student" : "students"}. Answer: ${answerText(t.a)}. `),
      Object.assign(document.createElement("span"), { className: "rp-set", textContent: t.s }),
    );
    return li;
  }) : [Object.assign(document.createElement("li"), { textContent: "Nothing missed often yet." })]));
}

$("rp-csv").onclick = () => {
  const titles = reportTitles();
  const esc = (v: unknown) => `"${String(v).replace(/"/g, '""')}"`;
  const lines = [["Student", "Set", "Learned", "Questions", "Rounds practiced", "Last round right", "Last round missed", "Best coins"].map(esc).join(",")];
  for (const k of Object.values(progress)) for (const t of titles) {
    const p = (k.sets ?? []).find((x) => x.title === t);
    if (p) lines.push([k.n || "Player", t, p.learned, p.total, p.plays, p.lastR, p.lastW, p.best].map(esc).join(","));
  }
  lines.push("", ["Question", "Set", "Right", "Missed", "Answer"].map(esc).join(","));
  const tally = new Map<string, ProgQ>();
  for (const k of Object.values(progress)) for (const q of k.qs ?? []) {
    const key = `${q.s}|${q.q}`;
    const t = tally.get(key) ?? { ...q, r: 0, w: 0 };
    t.r += Number(q.r) || 0; t.w += Number(q.w) || 0;
    tally.set(key, t);
  }
  for (const t of tally.values()) lines.push([t.q, t.s, t.r, t.w, answerText(t.a)].map(esc).join(","));
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([lines.join("\n")], { type: "text/csv" }));
  a.download = `class-report-${curClass.replace(/\W+/g, "-")}-${new Date().toISOString().slice(0, 10)}.csv`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
};

// ?demoreport: the class report with made-up students (to see what it looks like without a class)
if (/[?&]demoreport/.test(location.search)) {
  const t = reportTitles();
  const mk = (n: string, l: number[], p: number[]): Prog => ({ n, sets: t.map((title, i) => ({ title, total: 20, learned: l[i] ?? 0, plays: p[i] ?? 0, lastR: 8, lastW: 3, best: 30 })),
    qs: t.length ? [{ s: t[0], q: "Where was Jesus most likely born?", a: "In a family's home", r: 2, w: 4 }, { s: t[0], q: "What is a manger?", a: "A feeding trough for animals", r: 5, w: 1 }] : [] });
  progress = { a: mk("Zena", [18, 9, 2], [4, 2, 1]), b: mk("Eli", [12, 4, 0], [3, 1, 0]), c: mk("Miriam", [20, 16, 7], [5, 4, 2]) };
  $("rp-on").hidden = false;
  $("rp-off").hidden = true;
  renderReport();
}
