// Every box on the game screen can be put away: a small – button folds a box down to its title
// (press + to open it again), and Escape closes the card or pop-up on top.
export function makeMinimizable(box: HTMLElement) {
  const btn = Object.assign(document.createElement("button"), { type: "button", className: "box-min", textContent: "–", title: "Hide" });
  btn.setAttribute("aria-label", "Hide this box");
  const set = (min: boolean) => {
    box.classList.toggle("min", min);
    btn.textContent = min ? "+" : "–";
    btn.title = min ? "Show" : "Hide";
  };
  btn.onclick = () => {
    set(!box.classList.contains("min"));
    document.querySelector<HTMLCanvasElement>("#screen")?.focus();
  };
  const orig = box.replaceChildren.bind(box);
  box.replaceChildren = (...nodes: (Node | string)[]) => orig(btn, ...nodes);
  return { set };
}

/** Escape: close the pop-up or card on top (if it has a close button) */
export function escapeCloses() {
  window.addEventListener("keydown", (e) => {
    if (e.key !== "Escape") return;
    const pack = document.querySelector<HTMLButtonElement>(".wolf-pack .pack-ok");
    const x = document.querySelector<HTMLButtonElement>(".wolf-card:not([hidden]) .wolf-card-x");
    const target = pack ?? x;
    if (!target) return;
    e.preventDefault();
    e.stopPropagation();
    target.click();
  }, true);
}
