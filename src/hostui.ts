// The teacher's page layout (host.html): tabs (Class · Games · Question sets · Reports), the
// "set up a game" steps (1 pick a game, 2 pick questions, 3 options, then Start), the Extras pop-ups,
// and the "Live · code" pill. The game logic itself stays in host.ts: the Start button here presses
// its (hidden) ▶ Start round / ▶ Start Four Corners buttons.
const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const TABS = ["class", "games", "sets", "reports"];
const GAME_NAMES: Record<string, string> = { classic: "📜 Classic Quiz", corners: "🟥🟦 Four Corners", wolves: "🐺 Wolves Among the Sheep", fish: "🎣 Fishers of Men", egypt: "🌙 Escape to Egypt", feed: "🍞 Feed the 5,000", boats: "⛵ Boats on the Lake" };
const PRIZES: Record<string, string> = {
  classic: "Every right answer earns real coins for the Tailor. Most points wins the round.",
  feed: "Every right answer earns real coins and adds bread to the class's baskets.",
  boats: "Every right answer earns real coins and moves your team's boat.",
  corners: "Every right answer earns +5 coins, a ⭐ for power-ups and a point. Nobody is out. The most points at the end wins +25.",
  wolves: "Every right answer earns +3 coins. The winning team (sheep or wolves) gets +25.",
  fish: "Every right answer earns real coins (you pick how many). The top 3 earners get +30, +20 and +10.",
  egypt: "Every right answer earns real coins (you pick how many). If the family gets away, everyone gets +20.",
};
let step = 1;
/** (only when it changes: setting it again would wake the observers below forever) */
const show = (el: HTMLElement, on: boolean) => { if (el.hidden === on) el.hidden = !on; };

export function goTab(name: string, gameStep?: number) {
  if (!TABS.includes(name)) name = "class";
  document.querySelectorAll<HTMLButtonElement>(".tabs [data-tab]").forEach((b) => {
    const on = b.dataset.tab === name;
    b.classList.toggle("on", on);
    b.setAttribute("aria-selected", String(on));
  });
  for (const t of TABS) $(`tab-${t}`).hidden = t !== name;
  try { localStorage.setItem("hostTab", name); } catch { /* ignore */ }
  if (gameStep) setStep(gameStep);
  window.scrollTo({ top: 0 });
}

const game = () => document.querySelector<HTMLInputElement>('input[name="gc-mode"]:checked')?.value ?? "classic";

function setStep(n: number) {
  step = Math.max(1, Math.min(3, n));
  document.querySelectorAll<HTMLElement>("#game-setup .step").forEach((el) => show(el, Number(el.dataset.step) === step));
  document.querySelectorAll<HTMLElement>("#game-setup .steps li").forEach((li) => {
    const k = Number(li.dataset.step);
    li.classList.toggle("on", k === step);
    li.classList.toggle("done", k < step);
  });
  show($("step-back"), step !== 1);
  show($("step-next"), step !== 3);
  show($("game-start"), step === 3);
  refreshSetup();
}

function refreshSetup() {
  const g = game();
  document.querySelectorAll<HTMLElement>(".game-card").forEach((c) => c.classList.toggle("on", c.dataset.game === g));
  document.querySelectorAll<HTMLElement>(".opt-row").forEach((r) => {
    const f = r.dataset.for;
    show(r, !f || f.split(" ").includes(g));
  });
  $("opt-prize").textContent = PRIZES[g] ?? "";
  const info = $("gc-pick-info").textContent ?? "";
  const n = /\((\d+) questions\)/.exec(info)?.[1];
  $("setup-sum").textContent = `${GAME_NAMES[g] ?? ""}${n ? ` · ${n} questions` : ""}`;
  $<HTMLButtonElement>("game-start").textContent = `▶ Start ${GAME_NAMES[g]?.replace(/^\S+\s/, "") ?? "game"}`;
}

/** The game that's on: shown above the setup; the setup hides while a game is running. */
function refreshLive() {
  const wolves = !$("wolf-live").hidden;
  const fish = !$("fish-live").hidden;
  const egypt = !$("eg-live").hidden;
  const running = !$("gc-stop").hidden || !$("fc-end").hidden || (wolves && !$("wolf-end").hidden) || (fish && !$("fish-end").hidden) || (egypt && !$("eg-end").hidden);
  const corners = !$("fc-live").hidden || !$("fc-end").hidden;
  show($("game-live"), running || !$("gc-live").hidden || corners || wolves || fish || egypt);
  show($("game-setup"), !running);
  show($("fc-play"), corners);
  show($("gc-proj"), !$("gc-live").hidden);
  show($("gc-live-time"), !$("gc-live").hidden);
  const name = egypt ? "🌙 Escape to Egypt" : fish ? "🎣 Fishers of Men" : wolves ? "🐺🐑 Wolves Among the Sheep" : corners ? "🟥🟦 Four Corners" : running ? "Game on" : "Last game";
  if ($("game-live-name").textContent !== name) $("game-live-name").textContent = name;
}

function refreshPill() {
  show($("live-pill"), !$("live-box").hidden);
  show($("top-end"), !$("live-box").hidden);   // (End session, on every tab)
  const c = $("code").textContent ?? "";
  if ($("pill-code").textContent !== c) $("pill-code").textContent = c;
}

function init() {
  // tabs
  document.querySelectorAll<HTMLButtonElement>(".tabs [data-tab]").forEach((b) => (b.onclick = () => goTab(b.dataset.tab!)));
  document.querySelectorAll<HTMLAnchorElement>("[data-goto]").forEach((a) => (a.onclick = (e) => {
    e.preventDefault();
    goTab(a.dataset.goto!);
    if (a.dataset.newSet) $("gc-new").click();
  }));
  let first = "class";
  try { first = localStorage.getItem("hostTab") ?? "class"; } catch { /* ignore */ }
  goTab(first);

  // set up a game
  document.querySelectorAll<HTMLInputElement>('input[name="gc-mode"]').forEach((r) => (r.onchange = () => refreshSetup()));
  document.querySelectorAll<HTMLElement>("#game-setup .steps li").forEach((li) => (li.onclick = () => setStep(Number(li.dataset.step))));
  $("step-back").onclick = () => setStep(step - 1);
  $("step-next").onclick = () => {
    if (step === 2 && !/\(\d+ questions\)/.test($("gc-pick-info").textContent ?? "")) {
      $("gc-pick-info").classList.add("warn");
      setTimeout(() => $("gc-pick-info").classList.remove("warn"), 1500);
      return;
    }
    setStep(step + 1);
  };
  $("game-start").onclick = () => {
    (game() === "corners" ? $("fc-start") : game() === "wolves" ? $("wolf-start") : game() === "fish" ? $("fish-start") : game() === "egypt" ? $("eg-start") : $("gc-start")).click();
    setTimeout(() => { refreshLive(); if (!$("game-live").hidden) setStep(1); }, 400);
  };
  new MutationObserver(refreshSetup).observe($("gc-pick-info"), { childList: true, characterData: true, subtree: true });
  setStep(1);

  // the game that's on
  new MutationObserver(refreshLive).observe($("gc-play"), { attributes: true, attributeFilter: ["hidden"], subtree: true });
  refreshLive();

  // the live pill
  new MutationObserver(refreshPill).observe($("live-box"), { attributes: true, attributeFilter: ["hidden"] });
  new MutationObserver(refreshPill).observe($("code"), { childList: true, characterData: true, subtree: true });
  refreshPill();

  // Extras pop-ups
  document.querySelectorAll<HTMLButtonElement>(".tile[data-dlg]").forEach((b) => (b.onclick = () => $<HTMLDialogElement>(b.dataset.dlg!).showModal()));
  document.querySelectorAll<HTMLDialogElement>("dialog.extra-dlg").forEach((d) => {
    d.querySelector<HTMLButtonElement>(".dlg-x")!.onclick = () => d.close();
    d.addEventListener("click", (e) => { if (e.target === d) d.close(); });   // click outside the box
  });
}

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
else init();
