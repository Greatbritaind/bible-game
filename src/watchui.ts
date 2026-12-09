// The teacher's "Watch as a student" (?watch=CODE from the teacher's page): a panel to pick which
// student the camera follows (or look around with the arrow keys). The watcher is invisible and
// nothing it does is saved or sent (see ClassPlay.watching and RTJMP.watch_update).
import type { ClassPlay } from "./mp";

export function setupWatch(play: ClassPlay, code: string) {
  document.body.classList.add("watching");
  const box = document.createElement("div");
  box.className = "watch-box";
  const title = Object.assign(document.createElement("p"), { className: "watch-title", textContent: `👀 Teacher view · class ${code}` });
  const row = document.createElement("div");
  row.className = "watch-row";
  const prev = Object.assign(document.createElement("button"), { type: "button", textContent: "◀", title: "Previous student" });
  const next = Object.assign(document.createElement("button"), { type: "button", textContent: "▶", title: "Next student" });
  const pick = document.createElement("select");
  const note = Object.assign(document.createElement("p"), { className: "watch-note" });
  row.append(prev, pick, next);
  box.append(title, row, note);
  document.body.append(box);
  const focusGame = () => document.getElementById("screen")?.focus();

  const list = () => Object.entries(play.watchAll).sort((a, b) => a[1].n.localeCompare(b[1].n));
  let shown = "";
  const render = () => {
    const l = list();
    const key = JSON.stringify([play.watchUid, l.map(([u, p]) => [u, p.n])]);
    if (key !== shown) {
      shown = key;
      pick.replaceChildren(Object.assign(document.createElement("option"), { value: "", textContent: "🔭 Look around (arrow keys)" }),
        ...l.map(([u, p]) => Object.assign(document.createElement("option"), { value: u, textContent: p.n })));
      pick.value = l.some(([u]) => u === play.watchUid) ? play.watchUid : "";
    }
    const t = play.watchUid ? play.watchAll[play.watchUid] : null;
    note.textContent = !play.joined ? "Connecting to the class…"
      : t ? `Following ${t.n}. Nobody can see you.`
      : play.watchUid ? "Following… (they're changing places)"
      : l.length ? "Pick a student to follow, or use the arrow keys to look around." : "No students in the game yet.";
  };
  pick.onchange = () => { play.follow(pick.value); focusGame(); };
  const step = (d: number) => {
    const l = list();
    if (!l.length) return;
    const i = l.findIndex(([u]) => u === play.watchUid);
    const j = i < 0 ? (d > 0 ? 0 : l.length - 1) : (i + d + l.length) % l.length;
    play.follow(l[j][0]);
    focusGame();
  };
  prev.onclick = () => step(-1);
  next.onclick = () => step(1);
  // [ and ] switch students from the keyboard
  window.addEventListener("keydown", (e) => {
    if (e.target instanceof HTMLInputElement || e.target instanceof HTMLSelectElement) return;
    if (e.key === "]") step(1);
    else if (e.key === "[") step(-1);
  });
  play.onWatch = render;
  setInterval(render, 1000);
  render();
}
