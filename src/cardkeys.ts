// The keyboard on the class games' cards (Wolves Among the Sheep, Fishers of Men): no reaching for the
// mouse in the middle of running around with the arrow keys.
//   1–4: answer A–D right away
//   arrows: move between the buttons (the answers are a 2×2 grid, like choosing a move in battle)
//   Enter / Space / Z / C: press the highlighted button (the first press just highlights one)
//   Esc / X: close the card (when it can be closed)
// (The Game Corner's own question screen has its own keys, in gamecorner.ts.)

const visible = (e: Element | null): e is HTMLElement => !!e && (e as HTMLElement).offsetParent !== null && !(e as HTMLElement).hidden;

export function setupCardKeys() {
  window.addEventListener("keydown", (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    const card = [...document.querySelectorAll<HTMLElement>(".wolf-card")].find(visible);
    if (!card) return;
    if ((e.target as HTMLElement)?.closest?.("input, textarea, select")) return;
    const btns = [...card.querySelectorAll<HTMLButtonElement>("button")].filter((b) => !b.disabled && visible(b));
    const close = btns.find((b) => b.classList.contains("wolf-card-x"));
    const main = btns.filter((b) => b !== close);
    const answers = main.filter((b) => b.classList.contains("wolf-ans"));
    const at = main.indexOf(document.activeElement as HTMLButtonElement);
    const stop = () => { e.preventDefault(); e.stopImmediatePropagation(); };
    const focus = (b: HTMLButtonElement | undefined) => { if (b) b.focus({ focusVisible: true } as FocusOptions); };
    const code = e.code;
    const num = /^(Digit|Numpad)([1-4])$/.exec(code);
    if (num) {
      const all = [...card.querySelectorAll<HTMLButtonElement>(".wolf-ans")];
      const b = all[Number(num[2]) - 1];
      if (b && !b.disabled) { stop(); b.click(); }
      else stop();
      return;
    }
    if (code === "Escape" || code === "KeyX") {
      stop();
      close?.click();
      return;
    }
    if (code === "Enter" || code === "NumpadEnter" || code === "Space" || code === "KeyZ" || code === "KeyC") {
      stop();
      if (e.repeat) return;
      if (at >= 0) main[at].click();
      else focus(answers[0] ?? main[0]);
      return;
    }
    if (!code.startsWith("Arrow")) return;
    stop();
    if (at < 0) { focus(answers[0] ?? main[0]); return; }
    const ai = answers.indexOf(main[at]);
    if (ai >= 0) {
      const go = (j: number) => focus(answers[j]);
      if (code === "ArrowRight" && ai % 2 === 0 && answers[ai + 1]) return go(ai + 1);
      if (code === "ArrowLeft" && ai % 2 === 1) return go(ai - 1);
      if (code === "ArrowDown" && answers[ai + 2]) return go(ai + 2);
      if (code === "ArrowUp" && ai >= 2) return go(ai - 2);
      if (code === "ArrowLeft" || code === "ArrowRight") return;
    }
    const step = code === "ArrowDown" || code === "ArrowRight" ? 1 : -1;
    focus(main[(at + step + main.length) % main.length]);
  }, true);
}
