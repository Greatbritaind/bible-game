// Four Corners (students): the teacher asks a question from the teacher's page; each answer is a
// colored corner of the Cana Game Corner floor (drawn by the game, ruby/multiplayer.rb). Students
// walk to a corner before time runs out; the teacher's page checks where everyone stands. A wrong
// corner puts you out of the running to win, but everyone keeps answering: every right corner is
// +5 coins, out or not. The last ones still in win +25.
import type { ClassPlay } from "./mp";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
export const CORNER_NAMES = ["Red · top left", "Blue · top right", "Green · bottom left", "Yellow · bottom right"];
const RIGHT_COINS = 5;
const WIN_COINS = 25;

export function setupCorners(play: ClassPlay, voice: { say: (t: string) => void }, label: (t: string) => string) {
  const box = $("corners");
  const paid = new Set<string>();
  let spoken = "";
  let wasAlive = true;
  let closed = "";          // the game id whose "game over" box the student closed (or that timed out)
  let closeTimer = 0;
  const close = (id: string) => { closed = id; box.hidden = true; $<HTMLCanvasElement>("screen").focus(); };

  const render = () => {
    const c = play.corners;
    if (!c || !play.joined || (c.state === "done" && closed === c.id)) { box.hidden = true; return; }
    box.hidden = false;
    const me = play.uid;
    const alive = play.cornersAlive();
    const lines: HTMLElement[] = [];
    const p = (cls: string, text: string) => Object.assign(document.createElement("p"), { className: cls, textContent: text });
    lines.push(p("corners-title", "🟥🟦 Four Corners"));
    if (c.state === "lobby") {
      lines.push(p("corners-q", "Your teacher will ask a question."), p("corners-note", "Walk to the corner of the room with your answer!"));
      say(`lobby${c.id}`, "Four Corners! Walk to the corner with your answer.");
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
      lines.push(p("corners-time", alive ? `⏱ ${left}s · walk to your corner!` : `⏱ ${left}s · walk to your corner for coins!`));
      say(`ask${c.id}:${c.qn}`, `${c.q} ... ${c.c.map((t, i) => `${CORNER_NAMES[i].split(" ")[0]}: ${label(t)}`).join(". ")}`);
      wasAlive = alive;
    } else if (c.state === "result") {
      const right = c.right.includes(me);
      const answer = label(c.c[c.a] ?? "");
      if (right) {
        lines.push(p("corners-q ok", `✔ Right! +${RIGHT_COINS} 🪙`),
          p("corners-note", alive ? `The answer was ${answer}. You're still in!` : `The answer was ${answer}. Keep it up!`));
        pay(`${c.id}:${c.qn}`, RIGHT_COINS);
        say(`res${c.id}:${c.qn}`, "Right!");
      } else if (wasAlive && alive) {
        lines.push(p("corners-q", "Nobody still in got that one, so you stay in!"), p("corners-note", `The answer was ${answer}.`));
      } else if (wasAlive) {
        lines.push(p("corners-q no", "✗ Not this time."), p("corners-note", `The answer was ${answer}. You can't win this game, but keep answering for coins!`));
        say(`res${c.id}:${c.qn}`, `Not this time. The answer was ${answer}.`);
        wasAlive = false;
      } else {
        lines.push(p("corners-q no", "✗ Not this time."), p("corners-note", `The answer was ${answer}. Keep answering for coins!`));
      }
    } else {
      const won = c.winners.includes(me);
      lines.push(p("corners-q ok", won ? `🏆 You won Four Corners! +${WIN_COINS} 🪙` : "🏆 Four Corners is over!"));
      if (c.winnerNames.length) lines.push(p("corners-note", `Winner${c.winnerNames.length > 1 ? "s" : ""}: ${c.winnerNames.join(", ")}`));
      if (won) pay(`${c.id}:win`, WIN_COINS);
      say(`done${c.id}`, won ? "You won Four Corners!" : "Four Corners is over!");
      const ok = Object.assign(document.createElement("button"), { type: "button", className: "corners-ok", textContent: "OK" });
      ok.onclick = () => close(c.id);
      lines.push(ok);
      // it goes away by itself too, so nobody is stuck with it
      if (!closeTimer) closeTimer = window.setTimeout(() => { closeTimer = 0; if (play.corners?.state === "done") close(play.corners.id); }, 12000);
    }
    box.replaceChildren(...lines);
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
    if (play.corners?.state === "lobby") wasAlive = true;
    if (play.corners?.state !== "done" && closeTimer) { window.clearTimeout(closeTimer); closeTimer = 0; }
    render();
  };
  window.setInterval(() => { if (play.corners?.state === "ask") render(); }, 500);
}
