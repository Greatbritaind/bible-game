// The Bet Midrash's prompt boxes (like the class games'): stand by something you can use and a box
// at the bottom of the screen says what the action button does there. The game says what's in front
// (multiplayer.rb: gc_near_what); this draws the box (the same look as Wolves and Fishers of Men).
import type { ClassPlay } from "./mp";

const TEXT: Record<string, [string, boolean]> = {
  parch: ["Answer questions for coins", false],
  parch_solo: ["Practice questions for coins", false],
  parch_closed: ["Parchments are closed. Eyes on your teacher!", true],
  trader: ["Trade your coins for prizes", false],
  tailor: ["Buy or change clothes", false],
  box: ["Your Pokémon storage", false],
  door: ["Leave the Bet Midrash", false],
  door_locked: ["Wait here for your teacher", true],
};

export function setupRoomPrompt(play: ClassPlay) {
  const el = document.createElement("div");
  el.className = "fish-prompt";
  el.hidden = true;
  document.body.append(el);
  let shown = "";
  const keyName = () => (navigator.getGamepads?.() ?? []).some((p) => p && p.connected) ? "A" : "Enter";
  play.onGcNear = (what) => {
    const t = TEXT[what];
    el.hidden = !t;
    if (!t || shown === what) { if (!t) shown = ""; return; }
    shown = what;
    const [text, off] = t;
    el.classList.toggle("off", off);
    const key = Object.assign(document.createElement("span"), { className: "fish-key", textContent: off ? "✋" : what.startsWith("door") ? "↓" : keyName() });
    const box = Object.assign(document.createElement("span"), { className: "fish-prompt-txt" });
    if (off) box.textContent = text;
    else box.append(Object.assign(document.createElement("small"), { textContent: what === "door" ? "Step on the mat" : `Press ${keyName()}` }), Object.assign(document.createElement("b"), { textContent: text }));
    el.replaceChildren(key, box);
  };
}
