// Escape to Egypt (students): the character screen, the job list, the job and jail-gate questions,
// being spotted, and the end. The rules are in egypt.ts; the teacher's page runs the game, and the
// game (src/ruby/multiplayer.rb) walks the soldiers and spots the player.
import type { ClassPlay } from "./mp";
import { mixAnswers } from "./mix";
import { CharPick } from "./charpick";
import { WOLF_SKINS } from "./wolfskins";
import { FX_TEXT, PEBBLES, RAIN_SIGHT, breakoutOf, HANDOFF, HELP_MAX, JOBS, RESCUE_RIGHT, LIGHT, WIN_COINS, emptyActs, handoffText, jobInfo, level, myJobs, type EgyptActs, type EgyptGame } from "./egypt";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const mk = <K extends keyof HTMLElementTagNameMap>(tag: K, cls = "", text = "") => {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text) e.textContent = text;
  return e;
};

export function setupEgypt(play: ClassPlay, voice: { say: (t: string) => void }, label: (t: string) => string) {
  const hud = mk("div", "fish-hud egypt-hud");
  hud.hidden = true;
  const stepEl = mk("div", "fish-pill egypt-step");
  const timeEl = mk("div", "fish-pill fish-time");
  const ptsEl = mk("div", "fish-pill egypt-pts");
  hud.append(stepEl, timeEl, ptsEl);
  // pebbles (bottom right): the D key, or tap
  const pebEl = mk("button", "egypt-pebbles");
  pebEl.type = "button";
  pebEl.hidden = true;
  pebEl.onclick = () => { pebEl.blur(); focusGame(); play.egyptThrow(); };
  const jobsBox = mk("div", "wolf-jobs egypt-jobs");
  jobsBox.hidden = true;
  const prompt = mk("div", "fish-prompt");
  prompt.hidden = true;
  const card = mk("div", "wolf-card fish-card");
  card.hidden = true;
  const toastEl = mk("div", "fish-toast");
  toastEl.hidden = true;
  // the countdown before the soldiers start walking: big, low in the middle of the screen
  const countEl = mk("div", "egypt-count");
  countEl.hidden = true;
  document.body.append(hud, jobsBox, prompt, card, toastEl, countEl, pebEl);
  const pick = new CharPick(play, voice);

  let gid = "";
  let acts: EgyptActs | null = null;
  let cardOpen = false;
  let cardClose: (() => void) | null = null;
  let toastTimer = 0;
  let saveTimer = 0;
  let overFor = "";
  let newsSeen = 0;
  let stateWas = "";
  let fxSeen = 0;
  let sentBreak = 0;
  const g = () => play.egypt;
  const me = () => play.uid;
  const save = () => {
    clearTimeout(saveTimer);
    saveTimer = window.setTimeout(() => { if (gid && acts) void play.egyptSave(gid, acts); }, 250);
  };
  const toast = (t: string, ms = 4000, speak = true) => {
    toastEl.textContent = t;
    toastEl.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => (toastEl.hidden = true), ms);
    if (speak) voice.say(t.replace(/[^\p{L}\p{N}\s!.,'?]/gu, ""));
  };
  const focusGame = () => $<HTMLCanvasElement>("screen")?.focus();
  const key = () => (navigator.getGamepads?.() ?? []).some((p) => p && p.connected) ? "A" : "Enter";
  const live = () => !!acts && !!g() && g()!.id === gid && g()!.state !== "done" && play.egyptOn();
  /** my jobs (the hand-off is added once I have a partner) */
  const mineNow = () => { const e = g(); return e ? myJobs(e, me()) : []; };
  const ownDone = () => mineNow().filter((j) => acts?.done[j]).length;
  const partner = () => g()?.pairs[me()];
  const jobLabel = (j: string) => { const p = partner(); return j === HANDOFF && p ? handoffText(p, g()?.names[p.to] ?? "a friend") : `${jobInfo(j)?.e ?? ""} ${j}`; };
  const jailed = () => !!g()?.jail[me()];
  const look = () => { try { const v = localStorage.getItem("classLook") ?? ""; return WOLF_SKINS.includes(v) ? v : ""; } catch { return ""; } };

  async function startGame(e: EgyptGame) {
    gid = e.id;
    acts = emptyActs(play.myName);
    newsSeen = e.news[0]?.[0] ?? 0;
    fxSeen = e.fx.last?.id ?? 0;
    const old = await play.egyptLoad(e.id);
    if (gid !== e.id) return;
    if (old && typeof old === "object") acts = { ...emptyActs(play.myName), ...old, done: old.done ?? {}, miss: old.miss ?? {}, caught: old.caught ?? { seq: 0 }, rescue: old.rescue ?? { seq: 0 }, breakout: old.breakout ?? { seq: 0 }, family: old.family ?? { seq: 0 } };
    acts.n = play.myName;
    acts.look = look();
    save();
    if (!acts.ready && e.state === "join") {
      pick.show(`egypt:${e.id}`, "🌙 Escape to Egypt", () => { if (!acts) return; acts.ready = true; acts.look = look(); save(); render(); });
    } else if (!acts.ready) { acts.ready = true; save(); }
    render();
  }
  window.addEventListener("classlook", () => { if (acts) { acts.look = look(); save(); } });

  // ---- one question in a card (a job or the jail's lock): right -> ok(), wrong -> wait, try again
  /** ok() says what happened; more() (if given) says to keep going with another question */
  function ask(title: string, intro: string | (() => string), ok: () => string, more?: () => boolean) {
    const e = g();
    if (!e || !acts || !e.qs.length) { play.gcClosed(false); return; }
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const next = () => {
      if (!cardOpen || !acts) return;
      const missed = Object.keys(acts.miss).map(Number).filter((i) => i < e.qs.length);
      const qi = missed.length && Math.random() < 0.4 ? missed[Math.floor(Math.random() * missed.length)] : Math.floor(Math.random() * e.qs.length);
      const q = mixAnswers(e.qs[qi]);
      const list = mk("div", "wolf-card-answers");
      const msg = mk("p", "wolf-card-msg", typeof intro === "string" ? intro : intro());
      q.c.forEach((c, i) => {
        const b = mk("button", `wolf-ans wa${i}`, label(c));
        b.type = "button";
        b.onclick = () => {
          if (!acts) return;
          list.querySelectorAll("button").forEach((y) => ((y as HTMLButtonElement).disabled = true));
          acts.q++;
          if (i === q.a) {
            b.classList.add("right");
            acts.r++;
            if (e.opts.coins > 0) play.payCoins(e.opts.coins);
            const said = ok();
            msg.textContent = `✔ Right! ${said}`;
            voice.say(`Right! ${said}`);
            save();
            if (more?.()) setTimeout(next, 900);
            else setTimeout(() => { if (cardOpen && card.contains(msg)) close(); }, 1300);
          } else {
            b.classList.add("wrong");
            acts.miss[String(qi)] = (acts.miss[String(qi)] ?? 0) + 1;
            save();
            const good = list.querySelectorAll("button")[q.a];
            if (good) { good.classList.add("answer"); good.textContent = `✔ ${good.textContent}`; }
            msg.textContent = `✗ Not quite. The answer is: ${label(q.c[q.a])}.`;
            voice.say(`Not quite. The answer is ${label(q.c[q.a])}.`);
            const wait = e.opts.wait * 1000;
            const goOn = () => {
              x.disabled = false;
              const again = mk("button", "pack-ok", "Try another question");
              again.type = "button";
              again.onclick = next;
              card.append(again);
              again.focus();
            };
            if (wait > 0) {
              x.disabled = true;
              const bar = mk("div", "wolf-wait");
              const fill = mk("i");
              fill.style.animationDuration = `${wait}ms`;
              bar.append(fill);
              card.append(bar);
              setTimeout(() => { if (!bar.isConnected) return; bar.remove(); goOn(); }, wait);
            } else goOn();
          }
        };
        list.append(b);
      });
      card.replaceChildren(x, mk("p", "wolf-card-title", title), mk("p", "wolf-card-q", q.q), list, msg, mk("p", "wolf-card-keys", "⌨ Press 1–4 to answer"));
      voice.say(`${q.q} ... ${q.c.map((c) => label(c)).join(". ")}`);
    };
    next();
    card.hidden = false;
  }
  // a card with just a message
  function note(title: string, text: string) {
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const ok = mk("button", "pack-ok", "OK");
    ok.type = "button";
    ok.onclick = close;
    card.replaceChildren(x, mk("p", "wolf-card-title", title), mk("p", "wolf-card-q", text), ok);
    card.hidden = false;
    ok.focus();
    voice.say(text);
  }

  play.onEgyptTask = (job) => {
    const e = g();
    if (!live() || !e || !acts) { play.gcClosed(false); return; }
    const info = jobInfo(job);
    const t = `${info?.e ?? "⭐"} ${job}`;
    if (e.state === "join" || play.now() < e.starts) return note(t, "Wait for the night to begin!");
    if (jailed()) return note(t, "You're in jail! Wait for a friend to open the gate.");
    if (e.state !== "jobs") return note(t, e.state === "gather" ? "The family is ready! Find their house (look for the ❗)." : "Go! Take the family down the road to the south!");
    const mine = mineNow();
    if (mine.includes(job)) {
      if (acts.done[job]) return note(t, "You already did this job. ✔");
      return ask(t, "Answer right to do this job.", () => { acts!.done[job] = true; render(); return ownDone() >= mine.length ? "That was your last job! Help with more, or watch out for soldiers." : `${mine.length - ownDone()} more to go.`; });
    }
    if (ownDone() < mine.length) return note(t, `This isn't one of your jobs. Your jobs: ${mine.filter((j) => !acts!.done[j]).map(jobLabel).join(", ")}.`);
    if (acts.help >= HELP_MAX) return note(t, "You've helped a lot! Now keep your friends out of jail.");
    return ask(t, "Help the class: answer right to do one more job.", () => { acts!.help++; render(); return "You helped the class!"; });
  };
  play.onEgyptJail = () => {
    const e = g();
    if (!live() || !e || !acts) { play.gcClosed(false); return; }
    const inside = Object.keys(e.jail);
    const a = acts;
    // inside: the teacher's number of right answers to break out (counted for this stay in jail)
    if (jailed()) {
      const since = e.jail[me()];
      if (a.breakFor !== since) { a.breakFor = since; a.breakR = 0; }
      return ask("💪 Break out", () => { const need = breakoutOf(g()?.opts ?? e.opts); return `Answer ${need} right to break out: ${a.breakR}/${need}. (A friend at the gate can help too.)`; }, () => {
        if (!jailed() || a.breakFor !== g()?.jail[me()]) return "You're already out!";
        a.breakR++;
        const need = breakoutOf(g()?.opts ?? e.opts);
        if (a.breakR >= need) { a.breakout.seq++; return "You broke out!"; }
        return `${a.breakR}/${need}`;
      }, () => jailed() && a.breakR < breakoutOf(g()?.opts ?? e.opts));
    }
    if (!inside.length) return note("🔒 The jail", "The jail is empty. Keep it that way!");
    // outside: every 3 right answers let one friend out (picked at random)
    const who = () => Object.keys(g()?.jail ?? {}).map((u) => g()?.names[u] ?? "someone").join(", ");
    ask("🔓 Pick the lock", () => `Inside: ${who()}. Every ${RESCUE_RIGHT} right answers let one person out (picked at random). Lock: ${a.lock}/${RESCUE_RIGHT}`, () => {
      if (!Object.keys(g()?.jail ?? {}).length) return "The jail is already empty!";
      a.lock++;
      if (a.lock >= RESCUE_RIGHT) { a.lock = 0; a.rescue.seq++; return "Click! The gate opens for one person!"; }
      return `Lock: ${a.lock}/${RESCUE_RIGHT}`;
    }, () => a.lock > 0 && Object.keys(g()?.jail ?? {}).length > 0);
  };
  let sayAt = 0;
  let saidLast = "";
  play.onEgyptSay = (t) => {
    if (!live()) return;
    const speak = t !== saidLast || Date.now() - sayAt > 6000;
    saidLast = t;
    sayAt = Date.now();
    toast(t, 3500, speak);
  };
  // the hand-off: facing my partner, each of us answers a question to pass the item
  play.onEgyptMeet = (target) => {
    const e = g();
    const p = partner();
    if (!live() || !e || !acts || e.state !== "jobs" || jailed() || play.now() < e.starts || !p || p.to !== target || acts.done[HANDOFF]) { play.gcClosed(false); return; }
    const who = e.names[p.to] ?? "your friend";
    ask(jobLabel(HANDOFF), `You found ${who}! Answer right to ${p.give ? "hand it over" : "take it"}. (${who} answers one too.)`, () => {
      acts!.done[HANDOFF] = true;
      render();
      return p.give ? `You gave it to ${who}!` : `You got it from ${who}!`;
    });
  };
  // a pebble landed (the game drew it flying): the teacher's page tells every screen's soldiers
  play.onEgyptPebble = (x, y) => {
    if (!live() || !acts) return;
    if ((acts.pebble?.seq ?? 0) >= PEBBLES) return;
    acts.pebble = { seq: (acts.pebble?.seq ?? 0) + 1, x, y };
    save();
    render();
  };
  play.onEgyptCaught = (family) => {
    if (!live() || !acts) return;
    if (family) acts.family.seq++;
    else acts.caught.seq++;
    save();
    if (cardOpen && cardClose) cardClose();
    toast(family ? "🚨 A soldier saw the family! Back to the house!" : g()?.state === "escape" ? "🚨 A soldier saw you! Back to the family's door!" : "🚨 A soldier saw you! Off to jail!");
  };
  play.onEgyptNear = () => render();
  play.closers.push(() => { if (!card.hidden && cardClose) cardClose(); });

  // ---- the end
  function gameOver(e: EgyptGame) {
    if (overFor === e.id || !acts) return;
    overFor = e.id;
    if (cardOpen && cardClose) cardClose();
    pick.hide();
    const won = e.winner === "family";
    const paidKey = `egyptWin:${e.id}`;
    let already = false;
    try { already = sessionStorage.getItem(paidKey) === "1"; sessionStorage.setItem(paidKey, "1"); } catch { /* ignore */ }
    if (won && !already) play.payCoins(WIN_COINS);
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = () => { card.hidden = true; focusGame(); };
    card.replaceChildren(x, mk("p", "wolf-card-title", "🌙 Escape to Egypt"),
      mk("p", "wolf-card-q", won ? "🎉 The family got away to Egypt!" : e.winner === "time" ? "🌅 The sun came up. The family hid. Try again tomorrow!" : "Game over."),
      mk("p", "wolf-card-msg", won ? `Class points: ${e.points}. +${WIN_COINS} coins for everyone!` : `The family got ${e.progress}% of the way to Egypt. You answered ${acts.r} of ${acts.q} right.`),
      mk("p", "corners-note", won ? "\"Out of Egypt I called my son.\" (Matthew 2:15)" : "Everyone goes back to the Bet Midrash in a moment."));
    card.hidden = false;
    voice.say(won ? "The family got away to Egypt!" : "The sun came up. The family hid. Try again tomorrow!");
    window.setTimeout(() => { if (overFor === e.id) card.hidden = true; }, 12000);
  }

  // ---- drawing, and what the game needs to know
  function render() {
    const e = g();
    const on = !!e && !!acts && e.id === gid && play.egyptOn() && e.state !== "done";
    if (on) document.body.classList.add("in-class-game");
    else if ((!play.wolves || play.wolves.state === "done") && (!play.fish || play.fish.state === "done")) document.body.classList.remove("in-class-game");
    hud.hidden = !on;
    jobsBox.hidden = !on || e!.state === "join";
    if (!on || !e || !acts) { prompt.hidden = true; pebEl.hidden = true; countEl.hidden = true; return; }
    // (the name comes in a moment after joining)
    if (acts.n !== play.myName && play.myName !== "Player") { acts.n = play.myName; save(); }
    const now = play.now();
    const counting = e.state !== "join" && now < e.starts;
    const lv = level(e.opts.level);
    const safe = !!e.safe[me()];
    const mine = mineNow();
    const helping = ownDone() >= mine.length;
    const marks = e.state === "gather" ? [`door:${e.house}`] : e.state !== "jobs" ? [] : helping ? (acts.help < HELP_MAX ? JOBS.map((j) => j.name) : []) : mine.filter((j) => j !== HANDOFF && !acts!.done[j]);
    // the teacher's chaos: a search party sees farther, clouds make it darker, more soldiers, rain
    const search = now < e.fx.search, cloud = now < e.fx.cloud, rain = !!e.fx.rain;
    const pebbles = Math.max(0, PEBBLES - (acts.pebble?.seq ?? 0));
    play.egyptTell({
      gid: e.id, phase: e.state, me: me(), leader: e.leader, jailed: jailed(), safe, back: e.back[me()] ?? 0, house: e.house,
      light: cloud ? 1.5 : LIGHT, range: Math.max(2, lv.range + (search ? 3 : 0) - (rain ? RAIN_SIGHT : 0)), near: lv.near + (search ? 1 : 0), beat: lv.beat,
      tick: lv.tick, pace: e.pace, extra: e.fx.extra, rain, noise: e.noise, pebbles: counting ? 0 : pebbles,
      fx: e.fx.last?.id ?? 0, fxk: e.fx.last?.kind ?? "", marks, frozen: counting, over: false,
    });
    pebEl.hidden = e.state === "join" || jailed() || safe;
    pebEl.disabled = !pebbles;
    pebEl.replaceChildren(mk("b", "", `🪨 ${pebbles}`), mk("small", "", pebbles ? "D: throw a pebble" : "No pebbles left"));
    // ...and the warning on screen when it starts
    if (e.fx.last && e.fx.last.id > fxSeen) {
      fxSeen = e.fx.last.id;
      if (now - e.fx.last.id < 10000) toast(FX_TEXT[e.fx.last.kind], 4500);
    }
    document.body.classList.toggle("egypt-alarm", now < e.fx.sprint || now < e.fx.search);
    // the big countdown
    countEl.hidden = !counting;
    if (counting) countEl.textContent = String(Math.max(1, Math.ceil((e.starts - now) / 1000)));
    // the top: the step, the clock, the class points
    const step = e.state === "join" ? "🌙 Get ready..." : e.state === "jobs" ? `📋 Jobs: ${e.jobsDone}/${e.jobsGoal}`
      : e.state === "gather" ? `🏠 To the house: ${e.inHouse}/${e.here}` : `🏃 Escape! ${Object.keys(e.safe).length}/${e.here} out`;
    stepEl.textContent = counting ? `⏳ ${Math.ceil((e.starts - now) / 1000)}...` : step;
    const left = e.ends ? Math.max(0, Math.ceil((e.ends - now) / 1000)) : -1;
    timeEl.hidden = e.state === "join" || left < 0;
    timeEl.textContent = left >= 0 ? `⏱ ${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}` : "";
    timeEl.classList.toggle("low", left >= 0 && left <= 60);
    ptsEl.textContent = `⭐ ${e.points}`;
    ptsEl.hidden = e.state !== "escape";
    // the job list (bottom left)
    const p = (cls: string, t: string) => mk("p", cls, t);
    const L: HTMLElement[] = [];
    if (jailed()) {
      const n = acts.breakFor === e.jail[me()] ? acts.breakR : 0;
      const BREAKOUT_RIGHT = breakoutOf(e.opts);
      L.push(p("wolf-jobs-title", "🔒 In jail!"), p("wolf-jobs-note", `Break out: answer ${BREAKOUT_RIGHT} right at the gate (${n}/${BREAKOUT_RIGHT}). Or wait for a friend: every ${RESCUE_RIGHT} right answers outside lets one person out.`));
    }
    else if (e.state === "jobs") {
      L.push(p("wolf-jobs-title", "📋 Your jobs"));
      const ul = mk("ul");
      for (const j of mine) { const li = mk("li", acts.done[j] ? "done" : "", jobLabel(j)); li.title = j === HANDOFF ? "Find them, face them and press Enter" : jobInfo(j)?.place ?? ""; ul.append(li); }
      L.push(ul, p("wolf-jobs-note", helping ? `All done! Help with any job (${acts.help}/${HELP_MAX}) or free friends from jail.` : `Find the ❗ marks${partner() && !acts.done[HANDOFF] ? ` and meet ${e.names[partner()!.to] ?? "your partner"}` : ""}. Stay out of the soldiers' sight and light!`));
    } else if (e.state === "gather") L.push(p("wolf-jobs-title", "🏠 Go to the family's house"), p("wolf-jobs-note", "Look for the ❗ over the door. Everyone must be inside!"));
    else if (e.state === "escape") {
      const lead = e.leader === me() ? "You lead the family!" : `${e.names[e.leader] ?? "Someone"} leads the family.`;
      L.push(p("wolf-jobs-title", safe ? "🛤️ You made it out!" : "🏃 Out the south road!"), p("wolf-jobs-note", safe ? "Wait here for everyone." : `${lead} Get out the road at the bottom. Spotted = back to the house, −${e.opts.penalty} points.`));
    }
    jobsBox.replaceChildren(...L);
    // the prompt box
    const near = play.egyptNear;
    let text = "";
    if (near.startsWith("task:")) text = near.slice(5);
    else if (near === "jail") text = jailed() ? "Break out (answer questions)" : Object.keys(e.jail).length ? "Pick the lock (free a friend)" : "The jail";
    else if (near.startsWith("door:")) text = Number(near.slice(5)) === e.house && e.state === "gather" ? "Go inside (the family's house)" : "Hide in the doorway";
    else if (near.startsWith("player:")) { const p = partner(); if (p && e.state === "jobs" && near.slice(7) === p.to && !acts.done[HANDOFF]) text = jobLabel(HANDOFF); }
    else if (near === "out") text = "The door";
    prompt.hidden = !text || cardOpen;
    if (text) prompt.replaceChildren(mk("span", "fish-key", key()), (() => { const t = mk("span", "fish-prompt-txt"); t.append(mk("small", "", `Press ${key()}`), mk("b", "", text)); return t; })());
    // news (from the teacher's page)
    const n = e.news[0];
    if (n && n[0] > newsSeen) {
      newsSeen = n[0];
      if (/^(⚠️|🔦|☁️|⚔️|The extra)/u.test(n[1])) return;   // (the chaos has its own warning)
      if (!n[1].includes(play.myName) || !n[1].startsWith("🚨")) toast(n[1], 5000, n[1].startsWith("✅") || n[1].startsWith("🏃") || n[1].startsWith("🔓"));
    }
    if (stateWas !== e.state) {
      if (e.state === "jobs" && stateWas === "join") toast("🌙 Do your jobs. Don't let Herod's soldiers see you!", 5000);
      stateWas = e.state;
    }
  }

  play.onEgypt = () => {
    const e = g();
    if (e && e.state !== "done" && e.id !== gid) void startGame(e);
    if (e && e.state === "done" && e.id === gid) { gameOver(e); play.egyptTell({ gid: e.id, phase: "done", over: true }); }
    if (e && e.state !== "join") pick.hide();
    // the teacher lowered the break-out number below what I already have: I'm out
    if (e && acts && jailed() && acts.breakFor === e.jail[me()] && acts.breakR >= breakoutOf(e.opts) && sentBreak !== e.jail[me()]) {
      sentBreak = e.jail[me()];
      acts.breakout.seq++;
      save();
    }
    // spotted while a job card was open: it closes (the break-out card stays)
    if (e && jailed() && cardOpen && cardClose && card.querySelector(".wolf-card-answers") && !card.textContent?.includes("Break out")) cardClose();
    // the jail emptied while picking the lock: that card closes
    if (e && !Object.keys(e.jail).length && cardOpen && cardClose && card.textContent?.includes("🔓 Pick the lock")) cardClose();
    // out of jail while answering break-out questions: that card closes
    if (e && !jailed() && cardOpen && cardClose && card.textContent?.includes("💪 Break out")) cardClose();
    render();
  };
  setInterval(() => { if (!hud.hidden) render(); }, 500);
}
