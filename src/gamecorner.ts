// The Game Corner card: a Gimkit-style "Classic" quiz round during a class session. The teacher picks
// a question set and starts the round on host.html; students sit at a seat in the Cana Game
// Corner, and this big card covers the game. Right answers earn coins; coins buy upgrades that earn
// more coins. Your coins are your score, and they stay in the round (nothing carries into the game).
//
// Solo (no class): a player sits at a seat and pays coins for a short round of the question sets built
// into the game (public/gc_solo.json). No leaderboard; coins earned in the round turn into game coins.
//
// Keyboard: arrows move between answers, Enter / Space / Z picks, 1–4 pick directly.
import type { ClassPlay, GCQuestion, GCRound } from "./mp";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;

// ---------------------------------------------------------------- upgrades (levels and prices)
interface Upgrade { key: "per" | "streak" | "mult"; icon: string; name: string; what: (v: number) => string; values: number[]; costs: number[] }
const UPGRADES: Upgrade[] = [
  { key: "per", icon: "🪙", name: "Coins per answer", what: (v) => `${v} coins for each right answer`, values: [10, 20, 35, 55, 80], costs: [0, 60, 180, 450, 1000] },
  { key: "streak", icon: "🔥", name: "Streak bonus", what: (v) => v ? `+${v} more for every answer in a row` : "No bonus yet", values: [0, 3, 6, 10, 15], costs: [0, 50, 150, 400, 900] },
  { key: "mult", icon: "✖️", name: "Multiplier", what: (v) => `Everything × ${v}`, values: [1, 1.5, 2, 3], costs: [0, 250, 700, 1600] },
];

interface State {
  coins: number;
  lv: Record<Upgrade["key"], number>;
  streak: number;
  r: number;
  w: number;
  qs: Record<string, [number, number]>;   // "q3": [right, wrong]
  order: number[];
  at: number;
}
const fresh = (n: number): State => ({ coins: 0, lv: { per: 0, streak: 0, mult: 0 }, streak: 0, r: 0, w: 0, qs: {}, order: shuffle([...Array(n).keys()]), at: 0 });

function shuffle<T>(a: T[]): T[] {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}
const fmt = (n: number) => Math.round(n).toLocaleString();
const SOLO_MS = 3 * 60000;
const SOLO_RATE = 50;          // round coins per game coin won
const SOLO_MAX = 200;
interface SoloSet { title: string; qs: GCQuestion[] }

export function setupGameCorner(play: ClassPlay, voice: { say: (t: string) => void; read: (t: string) => void }, name: () => string) {
  const root = $("gc");
  const body = $("gc-body");
  const coinsEl = $("gc-coins");
  const streakEl = $("gc-streak");
  const timeEl = $("gc-time");
  const rankEl = $("gc-rank");
  let open = false;
  let st: State | null = null;
  let roundId = "";
  let view: "wait" | "q" | "fb" | "shop" | "over" = "wait";
  let cur: { qi: number; q: GCQuestion; order: number[] } | null = null;
  let tick = 0;
  let saveTimer = 0;
  let solo: GCRound | null = null;      // a solo round (no class)
  let soloMode = false;
  const round = () => (soloMode ? solo : play.gcRound);
  const clock = () => (soloMode ? Date.now() : play.now());
  const soloWon = () => Math.min(SOLO_MAX, Math.floor((st?.coins ?? 0) / SOLO_RATE));

  const storeKey = () => `gc:${play.classCode}:${roundId}`;
  const load = (round: GCRound): State => {
    try {
      const v = JSON.parse(localStorage.getItem(`gc:${play.classCode}:${round.id}`) ?? "null") as State | null;
      if (v && Array.isArray(v.order) && v.order.length === round.qs.length) return v;
    } catch { /* new round */ }
    return fresh(round.qs.length);
  };
  const keep = () => {
    if (!st || !roundId || soloMode) return;
    try { localStorage.setItem(storeKey(), JSON.stringify(st)); } catch { /* private window */ }
    // the teacher's leaderboard: send at most twice a second
    if (!saveTimer) {
      saveTimer = window.setTimeout(() => {
        saveTimer = 0;
        if (st) void play.gcScore(roundId, { n: name().slice(0, 20), pts: Math.round(st.coins), r: st.r, w: st.w, qs: st.qs });
      }, 500);
    }
  };
  const val = (u: Upgrade) => u.values[st!.lv[u.key]];
  const earn = () => {
    const per = val(UPGRADES[0]);
    const bonus = val(UPGRADES[1]) * Math.min(st!.streak, 10);
    return Math.round((per + bonus) * val(UPGRADES[2]));
  };

  // ---------------------------------------------------------------- the top bar
  const bar = () => {
    const r0 = round();
    coinsEl.textContent = st ? fmt(st.coins) : "0";
    streakEl.textContent = st ? String(st.streak) : "0";
    if (r0 && r0.state === "live") {
      const left = Math.max(0, r0.ends - clock());
      const m = Math.floor(left / 60000);
      const s = Math.floor((left % 60000) / 1000);
      timeEl.textContent = `${m}:${String(s).padStart(2, "0")}`;
    } else timeEl.textContent = "–:––";
    if (soloMode) { rankEl.textContent = `+${soloWon()} 🪙`; return; }
    const b = play.gcBoard;
    const r = b && b.id === roundId ? b.ranks[play.uid] : 0;
    rankEl.textContent = r ? `#${r} of ${b!.count}` : "–";
  };

  // ---------------------------------------------------------------- screens
  const el = <K extends keyof HTMLElementTagNameMap>(tag: K, cls = "", text = "") => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  };
  const button = (cls: string, text: string, onClick: () => void) => {
    const b = el("button", cls, text);
    b.type = "button";
    b.onclick = onClick;
    return b;
  };
  const focusFirst = () => setTimeout(() => (body.querySelector<HTMLButtonElement>("button:not(:disabled)") ?? root).focus(), 30);

  function showWait() {
    view = "wait";
    body.dataset.view = "wait";
    const r0 = play.gcRound;
    body.replaceChildren(
      el("p", "gc-big", r0?.state === "done" ? "That round is over." : "Waiting for your teacher to start the round…"),
      el("p", "gc-note", "Stay here. The questions will pop up when it starts."),
      button("gc-leave", "Stand up", () => close(false)),
    );
    focusFirst();
  }

  function nextQuestion() {
    const r0 = round()!;
    if (st!.at >= st!.order.length) {
      // went through them all: shuffle again, without repeating the last one first
      const last = st!.order[st!.order.length - 1];
      st!.order = shuffle([...Array(r0.qs.length).keys()]);
      if (st!.order.length > 1 && st!.order[0] === last) st!.order.push(st!.order.shift()!);
      st!.at = 0;
    }
    const qi = st!.order[st!.at];
    const q = r0.qs[qi];
    cur = { qi, q, order: shuffle([...q.c.keys()]) };
    showQuestion();
  }

  function showQuestion() {
    view = "q";
    body.dataset.view = "q";
    const { q, order } = cur!;
    const head = el("div", "gc-qhead");
    head.append(el("p", "gc-q", q.q), button("gc-read", "🔊", () => voice.read(spoken())));
    head.lastElementChild!.setAttribute("aria-label", "Read the question out loud");
    const grid = el("div", "gc-answers");
    order.forEach((ci, i) => {
      const b = button(`gc-ans gc-c${i}`, "", () => answer(i));
      b.append(el("span", "gc-key", String(i + 1)), el("span", "gc-ans-text", q.c[ci]));
      grid.append(b);
    });
    const foot = el("div", "gc-foot");
    foot.append(
      button("gc-shop-btn", "🛒 Shop", showShop),
      el("span", "gc-worth", `Right answer = ${fmt(earn())} coins`),
      button("gc-leave small", soloMode ? "Stop" : "Stand up", () => close(false)),
    );
    body.replaceChildren(head, grid, foot);
    voice.say(spoken());
    setTimeout(() => grid.querySelector<HTMLButtonElement>("button")?.focus(), 30);
  }
  const spoken = () => cur ? `${cur.q.q} ... ${cur.order.map((ci, i) => `${i + 1}: ${cur!.q.c[ci]}`).join(". ")}` : "";

  function answer(i: number) {
    if (view !== "q" || !cur || !st) return;
    const { q, qi, order } = cur;
    const right = order[i] === q.a;
    const key = "q" + qi;
    const tally = st.qs[key] ?? [0, 0];
    let gained = 0;
    if (right) {
      st.streak++;
      gained = earn();
      st.coins += gained;
      st.r++;
      tally[0]++;
    } else {
      st.streak = 0;
      st.w++;
      tally[1]++;
    }
    st.qs[key] = tally;
    st.at++;
    keep();
    bar();
    // feedback: the right one turns green, a wrong pick turns red
    view = "fb";
    body.dataset.view = "fb";
    const btns = [...body.querySelectorAll<HTMLButtonElement>(".gc-ans")];
    btns.forEach((b, j) => {
      b.disabled = true;
      if (order[j] === q.a) b.classList.add("gc-right");
      else if (j === i) b.classList.add("gc-wrong");
    });
    const msg = el("div", `gc-fb ${right ? "ok" : "no"}`);
    msg.append(el("p", "gc-fb-big", right ? `✔ Right! +${fmt(gained)} coins` : "✗ Not quite."));
    if (!right) msg.append(el("p", "gc-fb-small", `The answer was: ${q.c[q.a]}`));
    else if (st.streak >= 3) msg.append(el("p", "gc-fb-small", `🔥 ${st.streak} in a row!`));
    const go = button("gc-next", "Next question ▶", () => { if (!roundOver()) nextQuestion(); });
    msg.append(go);
    body.querySelector(".gc-foot")?.replaceWith(msg);
    voice.say(right ? "Right!" : `Not quite. The answer was ${q.c[q.a]}.`);
    setTimeout(() => go.focus(), 30);
  }

  function showShop() {
    view = "shop";
    body.dataset.view = "shop";
    const list = el("div", "gc-shop");
    for (const u of UPGRADES) {
      const lv = st!.lv[u.key];
      const max = lv >= u.values.length - 1;
      const row = el("div", "gc-up");
      const info = el("div", "gc-up-info");
      info.append(el("p", "gc-up-name", `${u.icon} ${u.name}`), el("p", "gc-up-now", `Now: ${u.what(u.values[lv])}`));
      if (!max) info.append(el("p", "gc-up-next", `Next: ${u.what(u.values[lv + 1])}`));
      const pips = el("p", "gc-pips", u.values.map((_, j) => (j <= lv ? "●" : "○")).join(" "));
      info.append(pips);
      const cost = max ? 0 : u.costs[lv + 1];
      const buy = button("gc-buy", max ? "Maxed!" : `Buy · ${fmt(cost)} 🪙`, () => {
        if (max || st!.coins < cost) return;
        st!.coins -= cost;
        st!.lv[u.key]++;
        keep();
        bar();
        showShop();
      });
      buy.disabled = max || st!.coins < cost;
      row.append(info, buy);
      list.append(row);
    }
    body.replaceChildren(
      el("p", "gc-big", "🛒 Shop"),
      el("p", "gc-note", "Upgrades help you earn coins faster. Spending lowers your coins for now!"),
      list,
      button("gc-next", "◀ Back to questions", () => (cur && view === "shop" ? showQuestion() : nextQuestion())),
    );
    focusFirst();
  }

  function showOver() {
    view = "over";
    body.dataset.view = "over";
    if (soloMode) {
      const won = soloWon();
      body.replaceChildren(
        el("p", "gc-big", "⏰ Time's up!"),
        el("p", "gc-result", `You finished with ${fmt(st?.coins ?? 0)} points.`),
        el("p", "gc-result", won ? `You won ${won} game coins! 🪙` : "No game coins this time."),
        el("p", "gc-note", `${st?.r ?? 0} right, ${st?.w ?? 0} not yet. Every ${SOLO_RATE} points = 1 game coin.`),
        button("gc-next", "Back to the game ▶", () => close(true)),
      );
      voice.say(won ? `Time's up! You won ${won} game coins.` : "Time's up!");
      focusFirst();
      return;
    }
    const b = play.gcBoard;
    const r = b && b.id === roundId ? b.ranks[play.uid] : 0;
    const top = el("ol", "gc-top");
    for (const t of (b && b.id === roundId ? b.top : []).slice(0, 5)) {
      const li = el("li");
      li.append(el("span", "", t.n), el("strong", "", fmt(t.pts)));
      top.append(li);
    }
    body.replaceChildren(
      el("p", "gc-big", "⏰ Time's up!"),
      el("p", "gc-result", `You finished with ${fmt(st?.coins ?? 0)} coins${r ? ` · #${r} of ${b!.count}` : ""}.`),
      el("p", "gc-note", `${st?.r ?? 0} right, ${st?.w ?? 0} not yet.`),
      top,
      button("gc-next", "Back to the game ▶", () => close(true)),
    );
    voice.say(`Time's up! You finished with ${Math.round(st?.coins ?? 0)} coins.`);
    focusFirst();
  }

  /** True (and shows the results) when the round has ended. */
  function roundOver() {
    const r0 = round();
    if (!r0 || r0.id !== roundId) return false;
    if (r0.state === "done" || clock() >= r0.ends) {
      if (view !== "over") showOver();
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------- the round changing
  function sync() {
    if (!open || soloMode) return;
    const round = play.gcRound;
    if (round && round.id !== roundId && round.state === "live") {
      roundId = round.id;
      st = load(round);
      cur = null;
      nextQuestion();
    } else if (!round || (round.id !== roundId && round.state !== "live")) {
      if (view !== "over") showWait();
    } else {
      roundOver();
    }
    bar();
  }
  play.onGC = () => {
    // practicing while the class waits, and the teacher starts a round: stop practice (coins kept)
    // so the student can sit down for the round (the game says so)
    if (open && soloMode && play.joined && play.gcRound?.state === "live") {
      close(false);
      return;
    }
    sync();
    if (open && !soloMode && view === "over") showOver();   // final ranks arrive after the round ends
  };

  // ---------------------------------------------------------------- opening and closing
  function show() {
    if (open) return;
    soloMode = false;
    solo = null;
    open = true;
    root.hidden = false;
    roundId = "";
    st = null;
    view = "wait";
    sync();
    if (view === "wait") showWait();
    tick = window.setInterval(() => { bar(); if (view === "q" || view === "shop") roundOver(); }, 500);
    root.focus();
  }
  function close(back: boolean) {
    if (!open) return;
    open = false;
    root.hidden = true;
    clearInterval(tick);
    speechSynthesis.cancel();
    if (soloMode) play.gcClosed(back, { won: soloWon(), played: !!st && st.r + st.w > 0 });
    else play.gcClosed(back);
    soloMode = false;
    $<HTMLCanvasElement>("screen").focus();
  }
  play.onGCOpen = show;

  // ---------------------------------------------------------------- solo rounds
  let soloSets: SoloSet[] | null = null;
  async function loadSets(): Promise<SoloSet[]> {
    if (soloSets) return soloSets;
    try {
      const r = await fetch("gc_solo.json", { cache: "no-cache" });
      const j = await r.json() as { sets?: SoloSet[] };
      soloSets = (j.sets ?? []).filter((s) => Array.isArray(s.qs) && s.qs.length)
        .map((s) => ({ title: String(s.title ?? "Questions").slice(0, 60), qs: s.qs.map((q) => ({ q: String(q.q), c: q.c.map(String).slice(0, 4), a: Number(q.a) | 0 })) }));
    } catch { soloSets = []; }
    return soloSets;
  }
  function startSolo(set: SoloSet) {
    const t = Date.now();
    solo = { id: "solo" + t, state: "live", title: set.title, qs: set.qs, start: t, ends: t + SOLO_MS };
    roundId = solo.id;
    st = fresh(set.qs.length);
    cur = null;
    nextQuestion();
    bar();
  }
  async function showSolo() {
    if (open) return;
    open = true;
    soloMode = true;
    root.hidden = false;
    roundId = "";
    st = null;
    view = "wait";
    body.dataset.view = "wait";
    body.replaceChildren(el("p", "gc-big", "Opening the parchment…"));
    tick = window.setInterval(() => { bar(); if (view === "q" || view === "shop") roundOver(); }, 500);
    root.focus();
    bar();
    const sets = await loadSets();
    if (!open || !soloMode) return;
    if (!sets.length) {
      body.replaceChildren(el("p", "gc-big", "This parchment is blank right now."), el("p", "gc-note", "Your coins are safe."), button("gc-leave", "Put it down", () => close(false)));
      focusFirst();
      return;
    }
    if (sets.length === 1) { startSolo(sets[0]); return; }
    const list = el("div", "gc-shop");
    for (const s of sets) list.append(button("gc-buy", `📜 ${s.title}`, () => startSolo(s)));
    body.replaceChildren(
      el("p", "gc-big", "Pick a parchment"),
      el("p", "gc-note", `You get ${SOLO_MS / 60000} minutes. Every ${SOLO_RATE} points = 1 game coin.`),
      list,
      button("gc-leave", "Put it down", () => close(false)),
    );
    focusFirst();
  }
  play.onGCSolo = () => void showSolo();

  // keyboard: arrows between buttons, Enter/Space/Z to pick, 1–4 to answer
  root.addEventListener("keydown", (e) => {
    if (!open) return;
    if (view === "q" && /^Digit[1-4]$/.test(e.code)) {
      e.preventDefault();
      const i = Number(e.code.slice(5)) - 1;
      if (i < (cur?.order.length ?? 0)) answer(i);
      return;
    }
    const btns = [...body.querySelectorAll<HTMLButtonElement>("button:not(:disabled)")];
    const at = btns.indexOf(document.activeElement as HTMLButtonElement);
    if (e.code === "KeyZ" || e.code === "KeyC") {
      e.preventDefault();
      (btns[at] ?? btns[0])?.click();
      return;
    }
    const answers = view === "q" ? [...body.querySelectorAll<HTMLButtonElement>(".gc-ans")] : [];
    const ai = answers.indexOf(document.activeElement as HTMLButtonElement);
    const move = (to: number) => { e.preventDefault(); btns[(to + btns.length) % btns.length]?.focus(); };
    if (ai >= 0) {
      // the 2×2 answer grid, like choosing a move in battle
      const go = (j: number) => { e.preventDefault(); answers[j]?.focus(); };
      if (e.code === "ArrowRight" && ai % 2 === 0 && answers[ai + 1]) return go(ai + 1);
      if (e.code === "ArrowLeft" && ai % 2 === 1) return go(ai - 1);
      if (e.code === "ArrowDown" && answers[ai + 2]) return go(ai + 2);
      if (e.code === "ArrowUp" && ai >= 2) return go(ai - 2);
      if (e.code === "ArrowDown") return move(btns.indexOf(answers[answers.length - 1]) + 1);
      if (e.code === "ArrowUp") return move(btns.indexOf(answers[0]) - 1);
      if (e.code.startsWith("Arrow")) { e.preventDefault(); return; }
    }
    if (e.code === "ArrowDown" || e.code === "ArrowRight") return move(at + 1);
    if (e.code === "ArrowUp" || e.code === "ArrowLeft") return move(at - 1);
  });
  return { show, close, get open() { return open; } };
}
