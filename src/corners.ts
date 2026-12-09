// Four Corners (students): the teacher's page asks the questions; the game moves everyone to the
// Four Corners room, where each answer is a colored quarter of the floor (drawn by the game,
// ruby/multiplayer.rb). Wherever you stand when time runs out is your answer. Nobody is ever out:
// every right answer is +5 coins, a ⭐ and a point; the most points at the end wins +25.
// ⭐ stars buy power-ups during a question (one per question): Slow or Freeze a random classmate
// in the room for a few seconds, or a Shield that blocks the next one aimed at you.
import type { ClassPlay } from "./mp";
import { makeMinimizable } from "./boxes";
import { CharPick } from "./charpick";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
export const CORNER_NAMES = ["Red · top left", "Blue · top right", "Green · bottom left", "Yellow · bottom right"];
const RIGHT_COINS = 5;
const WIN_COINS = 25;
const FX_SECS = 5;
const POWERS = [
  { k: "slow", icon: "🐢", name: "Slow", cost: 3, hit: "slowed", note: "walks at half speed" },
  { k: "freeze", icon: "❄️", name: "Freeze", cost: 5, hit: "froze", note: "can't move" },
  { k: "shield", icon: "🛡️", name: "Shield", cost: 2, hit: "", note: "blocks the next one" },
] as const;

export function setupCorners(play: ClassPlay, voice: { say: (t: string) => void }, label: (t: string) => string) {
  const box = $("corners");
  makeMinimizable(box);
  const pick = new CharPick(play, voice);
  const paid = new Set<string>();
  let spoken = "";
  let closed = "";          // the game id whose "game over" box the student closed (or that timed out)
  let closeTimer = 0;
  const close = (id: string) => { closed = id; box.hidden = true; $<HTMLCanvasElement>("screen").focus(); };

  // ---- stars and power-ups (this game only)
  let gameId = "";
  let stars = 0;
  let shield = false;
  let usedOn = "";          // the question (id:qn) a power-up was already used on
  let lastTarget = "";
  let news = "";            // the latest power-up message
  let newsTimer = 0;
  const content = document.createElement("div");
  const bar = document.createElement("div");
  bar.className = "corners-powers";
  const starLine = Object.assign(document.createElement("p"), { className: "corners-stars" });
  const buttons = POWERS.map((pw) => {
    const b = Object.assign(document.createElement("button"), { type: "button", className: "corners-power" });
    b.innerHTML = "";
    b.append(Object.assign(document.createElement("span"), { className: "corners-power-icon", textContent: pw.icon }),
      document.createTextNode(` ${pw.name} `),
      Object.assign(document.createElement("span"), { className: "corners-power-cost", textContent: `${pw.cost}⭐` }));
    b.title = pw.note;
    b.onclick = () => use(pw.k);
    return b;
  });
  const newsLine = Object.assign(document.createElement("p"), { className: "corners-news" });
  const row = document.createElement("div");
  row.className = "corners-power-row";
  row.append(...buttons);
  bar.append(starLine, row, newsLine);
  box.replaceChildren(content, bar);

  const tell = (text: string) => {
    news = text;
    clearTimeout(newsTimer);
    newsTimer = window.setTimeout(() => { news = ""; render(); }, 6000);
    voice.say(text.replace(/[^\p{L}\p{N}\s!.,']/gu, ""));
    render();
  };
  const qKey = () => (play.corners ? `${play.corners.id}:${play.corners.qn}` : "");

  function use(k: string) {
    const c = play.corners;
    const pw = POWERS.find((p) => p.k === k);
    if (!c || c.state !== "ask" || !pw || usedOn === qKey() || stars < pw.cost) return;
    if (k === "shield") {
      if (shield) return tell("🛡️ Your shield is already up.");
      stars -= pw.cost;
      usedOn = qKey();
      shield = true;
      return tell("🛡️ Shield up! It blocks the next power-up aimed at you.");
    }
    const others = play.peers();
    if (!others.length) return tell("Nobody else is in the room yet.");
    const pick = others.length > 1 ? others.filter((o) => o.id !== lastTarget) : others;
    const who = pick[Math.floor(Math.random() * pick.length)];
    lastTarget = who.id;
    stars -= pw.cost;
    usedOn = qKey();
    play.sendFx(who.id, k);
    tell(`${pw.icon} You ${pw.hit} ${who.n}!`);
  }

  // a power-up aimed at me
  play.onFx = (k, from) => {
    const pw = POWERS.find((p) => p.k === k);
    const c = play.corners;
    if (!pw || k === "shield" || !c || c.state === "done") return;
    if (shield) {
      shield = false;
      return tell(`🛡️ Your shield blocked ${from}'s ${pw.name.toLowerCase()}!`);
    }
    play.applyFx(k, FX_SECS);
    tell(`${pw.icon} ${from} ${pw.hit} you! (${FX_SECS} seconds)`);
  };

  const render = () => {
    const c = play.corners;
    if (!c || !play.joined || (c.state === "done" && closed === c.id)) { pick.hide(); box.hidden = true; if (!document.querySelector(".corners.wolves:not([hidden])")) document.body.classList.remove("in-class-game"); return; }
    if (c.id !== gameId) { gameId = c.id; stars = 0; shield = false; usedOn = ""; lastTarget = ""; }
    box.hidden = false;
    document.body.classList.toggle("in-class-game", c.state !== "done");
    // the questions sit off to the side (in the black space beside the game), out of the way of the floor
    box.classList.toggle("side", c.state !== "done");   // (no save downloads while it's on)
    const me = play.uid;
    const mine = Number(c.scores?.[me] ?? 0);
    const pts = `${mine} right so far`;
    const lines: HTMLElement[] = [];
    const p = (cls: string, text: string) => Object.assign(document.createElement("p"), { className: cls, textContent: text });
    const nextIn = c.next ? Math.max(0, Math.ceil((c.next - play.now()) / 1000)) : 0;
    lines.push(p("corners-title", "🟥🟦 Four Corners"));
    pick.hide();   // (no changing characters in Four Corners)
    if (c.state === "lobby") {
      lines.push(p("corners-q", "Get ready!"), p("corners-note", "Each color on the floor is an answer. Stand on your answer before time runs out!"));
      if (c.next) lines.push(p("corners-time", `First question in ${nextIn}s`));
      say(`lobby${c.id}`, "Four Corners! Each color on the floor is an answer.");
    } else if (c.state === "ask") {
      const left = Math.max(0, Math.ceil((c.ends - play.now()) / 1000));
      lines.push(p("corners-q", `${c.qn}. ${c.q}`));
      const ul = document.createElement("ul");
      ul.className = "corners-list";
      c.c.forEach((t, i) => {
        const li = document.createElement("li");
        li.className = `corner-${i}`;
        li.textContent = `${i + 1}  ${label(t)}`;
        const where = document.createElement("span");
        where.textContent = CORNER_NAMES[i];
        li.append(where);
        ul.append(li);
      });
      lines.push(ul);
      lines.push(p("corners-time", `⏱ ${left}s · stand on your answer! · ${pts}`));
      say(`ask${c.id}:${c.qn}`, `${c.q} ... ${c.c.map((t, i) => `${CORNER_NAMES[i].split(" ")[0]}: ${label(t)}`).join(". ")}`);
    } else if (c.state === "result") {
      const right = c.right.includes(me);
      const answer = label(c.c[c.a] ?? "");
      if (play.watching) {
        lines.push(p("corners-q", `The answer was ${answer}.`), p("corners-note", `${c.right.length} got it right.`));
      } else if (right) {
        lines.push(p("corners-q ok", `✔ Right! +${RIGHT_COINS} 🪙 +1 ⭐`), p("corners-note", `The answer was ${answer}. ${pts}!`));
        if (!paid.has(`${c.id}:${c.qn}`)) stars++;
        pay(`${c.id}:${c.qn}`, RIGHT_COINS);
        say(`res${c.id}:${c.qn}`, "Right!");
      } else {
        lines.push(p("corners-q no", "✗ Not this time."), p("corners-note", `The answer was ${answer}. Keep going! ${pts}.`));
        say(`res${c.id}:${c.qn}`, `Not this time. The answer was ${answer}. Keep going!`);
      }
      lines.push(p("corners-time", c.next ? `Next question in ${nextIn}s` : "Wait for your teacher…"));
    } else {
      const won = c.winners.includes(me);
      lines.push(p("corners-q ok", won ? `🏆 You won Four Corners! +${WIN_COINS} 🪙` : "🏆 Four Corners is over!"),
        p("corners-note", `You got ${mine} right.`));
      if (c.winnerNames.length) lines.push(p("corners-note", `Winner${c.winnerNames.length > 1 ? "s" : ""}: ${c.winnerNames.join(", ")}`));
      lines.push(p("corners-note", "Everyone goes back to the Bet Midrash in a few seconds."));
      if (won) pay(`${c.id}:win`, WIN_COINS);
      say(`done${c.id}`, won ? "You won Four Corners!" : "Four Corners is over!");
      const ok = Object.assign(document.createElement("button"), { type: "button", className: "corners-ok", textContent: "OK" });
      ok.onclick = () => close(c.id);
      lines.push(ok);
      // it goes away by itself too, so nobody is stuck with it
      if (!closeTimer) closeTimer = window.setTimeout(() => { closeTimer = 0; if (play.corners?.state === "done") close(play.corners.id); }, 12000);
    }
    content.replaceChildren(...lines);
    // power-ups: shown during the game, usable while a question is up
    bar.hidden = c.state === "done";
    starLine.textContent = `⭐ ${stars} star${stars === 1 ? "" : "s"}${shield ? " · 🛡️ shield up" : ""}`;
    const can = c.state === "ask" && usedOn !== qKey();
    POWERS.forEach((pw, i) => { buttons[i].disabled = !can || stars < pw.cost || (pw.k === "shield" && shield); });
    newsLine.textContent = news || (c.state === "ask" ? (usedOn === qKey() ? "One power-up per question." : stars ? "Use a power-up!" : "Right answers earn ⭐ for power-ups.") : "");
  };
  const say = (key: string, text: string) => {
    if (spoken === key) return;
    spoken = key;
    voice.say(text);
  };
  const pay = (key: string, n: number) => {
    if (paid.has(key)) return;
    paid.add(key);
    play.payCoins(n);
  };
  play.onCorners = () => {
    if (play.corners?.state !== "done" && closeTimer) { window.clearTimeout(closeTimer); closeTimer = 0; }
    render();
  };
  window.setInterval(() => { const s = play.corners?.state; if (s === "ask" || s === "lobby" || s === "result") render(); }, 500);
}
