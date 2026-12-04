// The Game Corner card: a Gimkit-style "Classic" quiz round during a class session. The teacher picks
// a question set and starts the round on host.html; students sit at a seat in the Cana Game
// Corner, and this big card covers the game. Right answers earn coins; coins buy upgrades that earn
// more coins. Your coins are your score, and they stay in the round (nothing carries into the game).
//
// Solo (no class): a player sits at a seat and pays coins for a short round of the question sets built
// into the game (public/gc_solo.json). No leaderboard; coins earned in the round turn into game coins.
//
// Keyboard: arrows move between answers, Enter / Space / Z picks, 1–4 pick directly.
import { BOAT_NAMES, teamOf, type ClassPlay, type GCQuestion, type GCRound } from "./mp";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;

// ---------------------------------------------------------------- upgrades (levels and prices)
interface Upgrade { key: "per" | "streak" | "mult"; icon: string; name: string; what: (v: number) => string; values: number[]; costs: number[] }
const UPGRADES: Upgrade[] = [
  { key: "per", icon: "⭐", name: "Points per answer", what: (v) => `${v} points for each right answer`, values: [10, 20, 35, 55, 80], costs: [0, 60, 180, 450, 1000] },
  { key: "streak", icon: "🔥", name: "Streak bonus", what: (v) => v ? `+${v} more for every answer in a row` : "No bonus yet", values: [0, 3, 6, 10, 15], costs: [0, 50, 150, 400, 900] },
  { key: "mult", icon: "✖️", name: "Multiplier", what: (v) => `Everything × ${v}`, values: [1, 1.5, 2, 3], costs: [0, 250, 700, 1600] },
];

interface State {
  coins: number;      // points: the score for this round (upgrades spend them)
  bank: number;       // game coins earned this round (kept, whatever happens)
  paid: number;       // of those, already handed to the game
  storms?: number;    // boats: storms sent at the other boat
  lv: Record<Upgrade["key"], number>;
  streak: number;
  r: number;
  w: number;
  qs: Record<string, [number, number]>;   // "q3": [right, wrong]
  order: number[];
  at: number;
}
const fresh = (n: number): State => ({ coins: 0, bank: 0, paid: 0, lv: { per: 0, streak: 0, mult: 0 }, streak: 0, r: 0, w: 0, qs: {}, order: shuffle([...Array(n).keys()]), at: 0 });

function shuffle<T>(a: T[]): T[] {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}
const fmt = (n: number) => Math.round(n).toLocaleString();

// ---------------------------------------------------------------- picture answers
// An answer written as [name] or [name|label] shows a picture from public/gcpics (built by
// tools/sprites/gc_pictures.py) with its label under it; the label is what gets read aloud.
let pics: Record<string, string> = {};
void fetch("gcpics/index.json").then((r) => r.json()).then((j) => (pics = j)).catch(() => {});
const PIC = /^\[([a-z0-9_]+)(?:\|([^\]]+))?\]$/i;
function answerParts(text: string): { pic: string | null; label: string } {
  const m = PIC.exec(text.trim());
  if (!m) return { pic: null, label: text };
  const name = m[1].toLowerCase();
  return { pic: name, label: m[2]?.trim() || pics[name] || name };
}
export const label = (text: string) => answerParts(text).label;

// ---------------------------------------------------------------- spaced repetition
// Each question has a box (Leitner): 0 = never seen, 1 = missed, up to 5 = known well. A right
// answer moves it up one box, a wrong one back to box 1. Lower boxes come up more often, so the
// questions a student misses come back soon and the ones they know show up less.
const BOX_WEIGHT = [6, 8, 4, 2, 1, 0.5];
const LEARNED_BOX = 4;
type Boxes = Record<string, number>;
const qKey = (q: GCQuestion) => {
  let h = 0;
  for (const ch of q.q + "|" + q.c[q.a]) h = (h * 31 + ch.charCodeAt(0)) | 0;
  return "q" + (h >>> 0).toString(36);
};
const loadBoxes = (): Boxes => { try { return JSON.parse(localStorage.getItem("gcBoxes") ?? "{}") ?? {}; } catch { return {}; } };
const saveBoxes = (b: Boxes) => { try { localStorage.setItem("gcBoxes", JSON.stringify(b)); } catch { /* full or private */ } };
/** Picks the next question: weighted by box, never one of the last two shown. */
function pickQuestion(qs: GCQuestion[], boxes: Boxes, recent: number[]): number {
  const avoid = qs.length > 3 ? recent.slice(-2) : recent.slice(-1);
  const pool = qs.map((q, i) => ({ i, w: avoid.includes(i) && qs.length > 1 ? 0 : BOX_WEIGHT[boxes[qKey(q)] ?? 0] }));
  const total = pool.reduce((a, p) => a + p.w, 0);
  let r = Math.random() * total;
  for (const p of pool) { r -= p.w; if (r <= 0 && p.w > 0) return p.i; }
  return pool.find((p) => p.w > 0)?.i ?? 0;
}
const SOLO_MS = 3 * 60000;
// Game coins (what the Tailor takes) come straight from right answers, like Gimkit's XP: kept the
// moment they're earned, never spent by upgrades. Points are only this round's score.
const COINS_PER_RIGHT = 3;
const STREAK_EVERY = 5;        // every 5 right in a row...
const STREAK_COINS = 5;        // ...earns this many extra coins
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
  /** coins earned that the game hasn't been given yet */
  const unpaid = () => Math.max(0, (st?.bank ?? 0) - (st?.paid ?? 0));
  const goalEl = $("gc-goal");
  const showGoal = () => {
    const g = play.gcGoal;
    goalEl.hidden = !g;
    if (!g) return;
    const have = g.have + unpaid();
    const pct = Math.min(100, Math.floor((have / g.price) * 100));
    $("gc-goal-text").textContent = have >= g.price ? `🎉 You can buy ${g.name}!` : `Saving for ${g.name}: ${fmt(have)} / ${fmt(g.price)} 🪙`;
    $("gc-goal-fill").style.width = `${pct}%`;
  };

  const storeKey = () => `gc:${play.classCode}:${roundId}`;
  const load = (round: GCRound): State => {
    try {
      const v = JSON.parse(localStorage.getItem(`gc:${play.classCode}:${round.id}`) ?? "null") as State | null;
      if (v && Array.isArray(v.order) && v.order.length === round.qs.length) return { ...v, bank: v.bank ?? 0, paid: v.paid ?? 0 };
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
        const r0 = round();
        if (st) void play.gcScore(roundId, {
          n: name().slice(0, 20), pts: Math.round(st.coins), r: st.r, w: st.w, qs: st.qs,
          ...(r0?.mode === "boats" ? { team: teamOf(r0, play.uid), storms: st.storms ?? 0 } : {}),
        });
      }, 500);
    }
  };
  const val = (u: Upgrade) => u.values[st!.lv[u.key]];
  const mode = () => round()?.mode ?? "classic";
  const myTeam = () => { const r0 = round(); return r0 ? teamOf(r0, play.uid) : 0; };
  /** boats: my boat is in a storm right now (answers count half) */
  const stormed = () => {
    const b = play.gcBoard;
    return mode() === "boats" && !!b?.storm && b.id === roundId && b.storm.team === myTeam() && play.now() < b.storm.until;
  };
  const earn = () => {
    if (mode() === "feed") return round()!.per;   // feeding: everyone's answers count the same
    const per = val(UPGRADES[0]);
    const bonus = val(UPGRADES[1]) * Math.min(st!.streak, 10);
    const pts = Math.round((per + bonus) * val(UPGRADES[2]));
    return stormed() ? Math.round(pts / 2) : pts;
  };
  const STORM_COST = 300;

  // ---------------------------------------------------------------- the top bar
  const bar = () => {
    const r0 = round();
    coinsEl.textContent = st ? fmt(st.coins) : "0";
    $("gc-bank").textContent = fmt(unpaid());
    showGoal();
    streakEl.textContent = st ? String(st.streak) : "0";
    if (r0 && r0.state === "live") {
      const left = Math.max(0, r0.ends - clock());
      const m = Math.floor(left / 60000);
      const s = Math.floor((left % 60000) / 1000);
      timeEl.textContent = `${m}:${String(s).padStart(2, "0")}`;
    } else timeEl.textContent = "–:––";
    if (soloMode) { rankEl.textContent = "–"; return; }
    const b = play.gcBoard;
    const here = b && b.id === roundId;
    if (mode() === "feed") {
      rankEl.textContent = `🍞 ${fmt(here ? b!.total : 0)} / ${fmt(round()!.goal)} fed`;
      return;
    }
    if (mode() === "boats") {
      const t = here ? b!.teamTotals : [0, 0];
      const me = myTeam();
      rankEl.textContent = `⛵ ${fmt(t[me])} vs ${fmt(t[1 - me])}${stormed() ? " ⛈️" : ""}`;
      return;
    }
    const r = here ? b!.ranks[play.uid] : 0;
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

  let recent: number[] = [];
  function nextQuestion() {
    const r0 = round()!;
    const qi = pickQuestion(r0.qs, loadBoxes(), recent);
    recent = [...recent.slice(-4), qi];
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
    const anyPic = order.some((ci) => answerParts(q.c[ci]).pic);
    grid.classList.toggle("gc-pics", anyPic);
    order.forEach((ci, i) => {
      const b = button(`gc-ans gc-c${i}`, "", () => answer(i));
      const { pic, label: text } = answerParts(q.c[ci]);
      b.append(el("span", "gc-key", String(i + 1)));
      if (pic) {
        const img = el("img", "gc-pic");
        img.src = `gcpics/${pic}.png`;
        img.alt = "";
        b.append(img);
      }
      b.append(el("span", "gc-ans-text", text));
      grid.append(b);
    });
    const foot = el("div", "gc-foot");
    const m = mode();
    if (m !== "feed") foot.append(button("gc-shop-btn", "🛒 Shop", showShop));
    foot.append(el("span", "gc-worth", m === "feed"
      ? `Right answer = ${COINS_PER_RIGHT} 🪙 + feeds ${fmt(earn())} people`
      : `Right answer = ${COINS_PER_RIGHT} 🪙 + ${fmt(earn())} ⭐${stormed() ? " (storm!)" : ""}`));
    // class games open by themselves for everyone and stay up until the round ends
    if (soloMode || m === "classic") foot.append(button("gc-leave small", soloMode ? "Stop" : "Stand up", () => close(false)));
    const banner = m === "boats" ? el("p", "gc-team", `⛵ You're on ${BOAT_NAMES[myTeam()]}${stormed() ? " · ⛈️ Storm! Your answers count half" : ""}`) : null;
    body.replaceChildren(...(banner ? [banner] : []), head, grid, foot);
    voice.say(spoken());
    setTimeout(() => grid.querySelector<HTMLButtonElement>("button")?.focus(), 30);
  }
  const spoken = () => cur ? `${cur.q.q} ... ${cur.order.map((ci, i) => `${i + 1}: ${label(cur!.q.c[ci])}`).join(". ")}` : "";

  function answer(i: number) {
    if (view !== "q" || !cur || !st) return;
    const { q, qi, order } = cur;
    const right = order[i] === q.a;
    const key = "q" + qi;
    const tally = st.qs[key] ?? [0, 0];
    let gained = 0;
    let streakBonus = 0;
    if (right) {
      st.streak++;
      gained = earn();
      st.coins += gained;
      streakBonus = st.streak % STREAK_EVERY === 0 ? STREAK_COINS : 0;
      st.bank += COINS_PER_RIGHT + streakBonus;
      st.r++;
      tally[0]++;
    } else {
      st.streak = 0;
      st.w++;
      tally[1]++;
    }
    st.qs[key] = tally;
    st.at++;
    // every answer counts toward the teacher's class report (most-missed questions)
    const qs0 = loadQStats();
    const t0 = qs0[qKey(q)] ?? [0, 0];
    t0[right ? 0 : 1]++;
    qs0[qKey(q)] = t0;
    try { localStorage.setItem("gcQStats", JSON.stringify(qs0)); } catch { /* full or private */ }
    // spaced repetition: move this question up a box, or back to box 1
    const boxes = loadBoxes();
    const bk = qKey(q);
    const before = boxes[bk] ?? 0;
    boxes[bk] = right ? Math.min(5, Math.max(1, before) + 1) : 1;
    saveBoxes(boxes);
    const justLearned = right && before < LEARNED_BOX && boxes[bk] >= LEARNED_BOX;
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
    msg.append(el("p", "gc-fb-big", right ? `✔ Right! +${COINS_PER_RIGHT + streakBonus} 🪙` : "✗ Not quite."));
    if (!right) msg.append(el("p", "gc-fb-small", `The answer was: ${label(q.c[q.a])}. It will come back soon!`));
    else if (justLearned) msg.append(el("p", "gc-fb-small", "📘 You've learned this one!"));
    else if (mode() === "feed") msg.append(el("p", "gc-fb-small", `🍞🐟 You fed ${fmt(gained)} more people!`));
    else if (streakBonus) msg.append(el("p", "gc-fb-small", `🔥 ${st.streak} in a row! Streak bonus: +${streakBonus} 🪙`));
    else msg.append(el("p", "gc-fb-small", `+${fmt(gained)} ⭐ points${st.streak >= 2 ? ` · 🔥 ${st.streak} in a row` : ""}`));
    const go = button("gc-next", "Next question ▶", () => { if (!roundOver()) nextQuestion(); });
    msg.append(go);
    body.querySelector(".gc-foot")?.replaceWith(msg);
    voice.say(right ? "Right!" : `Not quite. The answer was ${label(q.c[q.a])}.`);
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
      const buy = button("gc-buy", max ? "Maxed!" : `Buy · ${fmt(cost)} ⭐`, () => {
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
    if (mode() === "boats") {
      // one gentle prank: slow the other boat for 10 seconds
      const b = play.gcBoard;
      const busy = !!b?.storm && b.id === roundId && play.now() < b.storm.until;
      const row = el("div", "gc-up");
      const info = el("div", "gc-up-info");
      info.append(el("p", "gc-up-name", "⛈️ Storm the other boat"), el("p", "gc-up-now", "Their answers count half for 10 seconds."));
      const go = button("gc-buy", busy ? "A storm is going" : `Send · ${STORM_COST} ⭐`, () => {
        if (busy || st!.coins < STORM_COST) return;
        st!.coins -= STORM_COST;
        st!.storms = (st!.storms ?? 0) + 1;
        keep();
        bar();
        voice.say("Storm sent!");
        showShop();
      });
      go.disabled = busy || st!.coins < STORM_COST;
      row.append(info, go);
      list.append(row);
    }
    body.replaceChildren(
      el("p", "gc-big", "🛒 Shop"),
      el("p", "gc-note", mode() === "boats"
        ? "Upgrades get you more points for your boat. They cost points, never your 🪙 coins."
        : "Upgrades get you more points (your score this round). They cost points, never your 🪙 coins."),
      list,
      button("gc-next", "◀ Back to questions", () => (cur && view === "shop" ? showQuestion() : nextQuestion())),
    );
    focusFirst();
  }

  /** "You've learned 8 of 20 questions in this set." */
  const learnedLine = () => {
    const r0 = round();
    if (!r0) return "";
    const boxes = loadBoxes();
    const n = r0.qs.filter((q) => (boxes[qKey(q)] ?? 0) >= LEARNED_BOX).length;
    return `📘 You've learned ${n} of ${r0.qs.length} questions in this set.`;
  };

  function showOver() {
    view = "over";
    body.dataset.view = "over";
    if (soloMode) {
      const won = st?.bank ?? 0;
      body.replaceChildren(
        el("p", "gc-big", "⏰ Time's up!"),
        el("p", "gc-result", won ? `You earned ${won} coins! 🪙` : "No coins this time. Keep practicing!"),
        el("p", "gc-note", `${st?.r ?? 0} right, ${st?.w ?? 0} not yet · ${fmt(st?.coins ?? 0)} ⭐ points.`),
        el("p", "gc-result", learnedLine()),
        button("gc-next", "Back to the game ▶", () => close(true)),
      );
      voice.say(won ? `Time's up! You earned ${won} coins.` : "Time's up!");
      focusFirst();
      return;
    }
    const b = play.gcBoard;
    const here = !!b && b.id === roundId;
    if (mode() === "feed") {
      const total = here ? b!.total : 0;
      const goal = round()!.goal;
      const won = total >= goal;
      body.replaceChildren(
        el("p", "gc-big", won ? "🎉 The crowd is fed!" : "⏰ Time's up!"),
        el("p", "gc-result", `The class fed ${fmt(total)} of ${fmt(goal)} people.${won ? " Everyone ate and was full!" : " So close!"}`),
        el("p", "gc-result", `You fed ${fmt(st?.coins ?? 0)} people and earned ${st?.bank ?? 0} coins! 🪙`),
        el("p", "gc-result", learnedLine()),
        button("gc-next", "Back to the game ▶", () => close(true)),
      );
      voice.say(won ? "The crowd is fed! Great job, everyone." : `Time's up! The class fed ${total} people.`);
      focusFirst();
      return;
    }
    if (mode() === "boats") {
      const t = here ? b!.teamTotals : [0, 0];
      const me = myTeam();
      const winner = t[0] === t[1] ? -1 : t[0] > t[1] ? 0 : 1;
      body.replaceChildren(
        el("p", "gc-big", winner < 0 ? "⛵ It's a tie!" : winner === me ? "🏆 Your boat wins!" : "⛵ Good try!"),
        el("p", "gc-result", `${BOAT_NAMES[0]}: ${fmt(t[0])} · ${BOAT_NAMES[1]}: ${fmt(t[1])}`),
        el("p", "gc-result", `You caught ${fmt(st?.coins ?? 0)} ⭐ for your boat and earned ${st?.bank ?? 0} coins! 🪙`),
        el("p", "gc-result", learnedLine()),
        button("gc-next", "Back to the game ▶", () => close(true)),
      );
      voice.say(winner < 0 ? "It's a tie!" : winner === me ? "Your boat wins!" : `${BOAT_NAMES[winner]} wins!`);
      focusFirst();
      return;
    }
    const r = here ? b!.ranks[play.uid] : 0;
    const top = el("ol", "gc-top");
    for (const t of (b && b.id === roundId ? b.top : []).slice(0, 5)) {
      const li = el("li");
      li.append(el("span", "", t.n), el("strong", "", fmt(t.pts)));
      top.append(li);
    }
    body.replaceChildren(
      el("p", "gc-big", "⏰ Time's up!"),
      el("p", "gc-result", `You finished with ${fmt(st?.coins ?? 0)} ⭐ points${r ? ` · #${r} of ${b!.count}` : ""}.`),
      el("p", "gc-result", `You earned ${st?.bank ?? 0} coins! 🪙`),
      el("p", "gc-note", `${st?.r ?? 0} right, ${st?.w ?? 0} not yet.`),
      top,
      button("gc-next", "Back to the game ▶", () => close(true)),
    );
    voice.say(`Time's up! You finished with ${Math.round(st?.coins ?? 0)} points, and earned ${st?.bank ?? 0} coins.`);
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
    // Feed the 5,000 and Boats open by themselves for everyone in class (wherever they are)
    const r0 = play.gcRound;
    if (!open && play.joined && r0 && r0.state === "live" && r0.mode !== "classic" && r0.id !== autoOpened && play.now() < r0.ends) {
      autoOpened = r0.id;
      show();
    }
  };
  let autoOpened = "";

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
    // hand the game the coins earned (a class round can be reopened: only what wasn't paid yet)
    const won = unpaid();
    if (soloMode) saveRound();
    setTimeout(sendProgress, 1500);
    if (st) { st.paid = st.bank; if (!soloMode) keep(); }
    play.gcClosed(back, { won, played: !!st && st.r + st.w > 0 });
    soloMode = false;
    $<HTMLCanvasElement>("screen").focus();
  }
  play.onGCOpen = show;
  play.closers.push(() => close(false));

  // ---------------------------------------------------------------- solo rounds
  let soloSets: SoloSet[] | null = null;
  /** Built-in sets plus the teacher's (in class), one of each title, in lesson order (2.1, 2.2, ...). */
  async function practiceSets(): Promise<SoloSet[]> {
    const built = await loadSets();
    const all = [...(play.joined ? play.practiceSets : []), ...built];
    const seen = new Set<string>();
    return all.filter((x) => !seen.has(x.title) && seen.add(x.title))
      .sort((a, b) => a.title.localeCompare(b.title, undefined, { numeric: true }));
  }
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
  // ---- the teacher's class report: how this student does on each of the class's sets
  const loadQStats = (): Record<string, [number, number]> => { try { return JSON.parse(localStorage.getItem("gcQStats") ?? "{}") ?? {}; } catch { return {}; } };
  function sendProgress() {
    if (!play.joined || !play.practiceSets.length) return;
    const boxes = loadBoxes();
    const hist = loadHist();
    const qstats = loadQStats();
    const sets = play.practiceSets.map((x) => {
      const h = hist[x.title];
      return {
        title: x.title, total: x.qs.length,
        learned: x.qs.filter((q) => (boxes[qKey(q)] ?? 0) >= LEARNED_BOX).length,
        plays: h?.plays ?? 0, lastR: h?.lastR ?? 0, lastW: h?.lastW ?? 0, best: h?.best ?? 0,
      };
    });
    const qs = play.practiceSets.flatMap((x) => x.qs.map((q) => {
      const t = qstats[qKey(q)];
      return t ? { s: x.title, q: q.q.slice(0, 160), a: label(q.c[q.a]).slice(0, 80), r: t[0], w: t[1] } : null;
    }).filter(Boolean));
    void play.saveProgress({ sets, qs });
  }
  play.onSets = () => setTimeout(sendProgress, 2000);

  // ---- practice history (this computer): per set, plays, last round and best coins
  type Hist = Record<string, { plays: number; lastR: number; lastW: number; best: number; at: number }>;
  const loadHist = (): Hist => { try { return JSON.parse(localStorage.getItem("gcHistory") ?? "{}") ?? {}; } catch { return {}; } };
  const saveRound = () => {
    if (!solo || !st || st.r + st.w === 0) return;
    const h = loadHist();
    const o = h[solo.title] ?? { plays: 0, lastR: 0, lastW: 0, best: 0, at: 0 };
    h[solo.title] = { plays: o.plays + 1, lastR: st.r, lastW: st.w, best: Math.max(o.best, st.bank), at: Date.now() };
    try { localStorage.setItem("gcHistory", JSON.stringify(h)); } catch { /* full or private */ }
  };
  /** One row in the parchment list: how well this student knows the set. */
  function setRow(set: SoloSet, hist: Hist, boxes: Boxes) {
    const learned = set.qs.filter((q) => (boxes[qKey(q)] ?? 0) >= LEARNED_BOX).length;
    const seen = set.qs.filter((q) => (boxes[qKey(q)] ?? 0) > 0).length;
    const pct = set.qs.length ? learned / set.qs.length : 0;
    const h = hist[set.title];
    const tag = !h && !seen ? ["new", "✨ New"] : pct >= 0.8 ? ["strong", "💪 Strong"] : pct >= 0.34 ? ["mid", "📈 Getting there"] : ["work", "🛠️ Needs work"];
    const b = button("gc-set-row", "", () => startSolo(set));
    const top = el("span", "gc-set-top");
    top.append(el("span", "gc-set-name", `📜 ${set.title}`), el("span", `gc-tag gc-tag-${tag[0]}`, tag[1]));
    const barEl = el("span", "gc-set-bar");
    const fill = el("span", "gc-set-fill");
    fill.style.width = `${Math.round(pct * 100)}%`;
    barEl.append(fill);
    const info = el("span", "gc-set-info", [
      `📘 Learned ${learned} of ${set.qs.length}`,
      h ? `Last time: ${h.lastR} right, ${h.lastW} missed` : "Not played yet",
      h ? `Best: ${h.best} 🪙` : "",
    ].filter(Boolean).join(" · "));
    b.append(top, barEl, info);
    b.setAttribute("aria-label", `${set.title}. ${tag[1].slice(2)}. Learned ${learned} of ${set.qs.length}.`);
    return b;
  }

  function startSolo(set: SoloSet) {
    const t = Date.now();
    solo = { id: "solo" + t, state: "live", title: set.title, qs: set.qs, start: t, ends: t + SOLO_MS, mode: "classic", per: 0, goal: 0, teams: {} };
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
    solo = null;   // the clock and coins in the top bar start fresh
    view = "wait";
    body.dataset.view = "wait";
    body.replaceChildren(el("p", "gc-big", "Opening the parchment…"));
    tick = window.setInterval(() => { bar(); if (view === "q" || view === "shop") roundOver(); }, 500);
    root.focus();
    bar();
    const sets = await practiceSets();
    if (!open || !soloMode) return;
    if (!sets.length) {
      body.replaceChildren(el("p", "gc-big", "This parchment is blank right now."), el("p", "gc-note", "Your coins are safe."), button("gc-leave", "Put it down", () => close(false)));
      focusFirst();
      return;
    }
    const list = el("div", "gc-set-list");
    const hist = loadHist();
    const boxes = loadBoxes();
    for (const s of sets) list.append(setRow(s, hist, boxes));
    body.replaceChildren(
      el("p", "gc-big", "Pick a parchment to practice"),
      el("p", "gc-note", `You get ${SOLO_MS / 60000} minutes. Every right answer earns ${COINS_PER_RIGHT} 🪙, and you keep them even if you stop early. The bar shows how many questions you've learned.`),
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
