// ☰ → Class: join the class session your teacher started (a 4-digit code), or leave it.
// Also the 😄 emote picker and the teacher's announcements.
import { ClassPlay } from "./mp";
import type { SharedBuffers } from "./shared";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;

export interface ClassEntry {
  /** The class the student came in with from the start-screen lobby (joined right away). */
  code: string;
  /** the teacher watching (invisible, never counted) */
  watch?: boolean;
  /** The class session ended: the page saves and locks the game. */
  onEnded: () => void;
  /** Pause everyone from the teacher's page. */
  onPause: (on: boolean) => void;
}

export function setupClass(shared: SharedBuffers, toast: (m: string, ms?: number) => void, voice: { say: (t: string) => void; read: (t: string) => void }, test: boolean, entry: ClassEntry | null = null) {
  const play = new ClassPlay(shared, test);
  play.watching = !!entry?.watch;
  const pop = $("class-pop");
  const form = $<HTMLFormElement>("class-form");
  const input = $<HTMLInputElement>("class-code");
  const msg = $("class-msg");
  const btn = $("hud-class");
  const emoteBtn = $("hud-emote");
  const emotePop = $("emote-pop");
  const focusGame = () => $<HTMLCanvasElement>("screen").focus();
  const render = () => {
    $("class-in").hidden = !play.joined;
    $("class-out").hidden = play.joined;
    if (play.joined) {
      $("class-which").textContent = play.classCode;
      $("class-here").textContent = play.here === 0 ? "No classmates on this map right now."
        : play.here === 1 ? "1 classmate is on this map." : `${play.here} classmates are on this map.`;
    }
    // came in through the lobby: the class is how you play, so there's no leaving it
    $("class-leave").hidden = !!entry;
    btn.setAttribute("data-label", play.joined ? `Class ${play.classCode}` : "Join class");
    btn.classList.toggle("on", play.joined);
    emoteBtn.hidden = !play.joined;
    if (!play.joined) emotePop.hidden = true;
  };
  play.onChange = render;
  play.onEnded = () => (entry ? entry.onEnded() : toast("The class session ended.", 4000));
  if (entry) play.onPause = entry.onPause;

  // teacher announcements
  const box = $("announce");
  let annText = "";
  play.onAnnounce = (a) => {
    annText = a.text;
    $("announce-text").textContent = a.text;
    $("announce-save").hidden = !a.save;
    box.hidden = false;
    voice.say("Message from your teacher. " + a.text);
  };
  $("announce-ok").onclick = () => { box.hidden = true; focusGame(); };
  $("announce-read").onclick = () => voice.read(annText);

  form.onsubmit = async (e) => {
    e.preventDefault();
    msg.textContent = "Joining…";
    const r = await play.join(input.value);
    if (r === "ok") {
      msg.textContent = "";
      input.value = "";
      toast(`You joined class ${play.classCode}! 👥`, 3000);
      pop.hidden = true;
      focusGame();
    } else if (r === "nocode") msg.textContent = "No class with that code. Check the code and try again.";
    else msg.textContent = "Couldn't reach the class server. Check the internet and try again.";
  };
  input.addEventListener("input", () => (input.value = input.value.replace(/\D/g, "").slice(0, 4)));
  $("class-leave").onclick = () => { play.leave(); toast("You left the class.", 2500); };
  $("class-done").onclick = () => (pop.hidden = true);
  $("class-done2").onclick = () => (pop.hidden = true);

  // emotes
  for (const b of emotePop.querySelectorAll<HTMLButtonElement>(".emote-btn")) {
    b.onclick = () => { play.emote(Number(b.dataset.e)); emotePop.hidden = true; focusGame(); };
  }
  $("emote-done").onclick = () => { emotePop.hidden = true; focusGame(); };

  render();
  if (entry) {
    // from the lobby: the teacher already started the class
    // keeps trying (a slow connection can take a while); until it works, a note says so, so the
    // teacher can spot who isn't in the class yet
    const note = $("class-wait");
    const tryJoin = (n: number) => void play.join(entry.code).then((r) => {
      if (r === "ok") {
        note.hidden = true;
        toast(`You're in class ${entry.code}! 👥`, 3000);
      } else if (r === "nocode") {
        note.hidden = true;
        entry.onEnded();
      } else {
        note.hidden = false;
        setTimeout(() => tryJoin(n + 1), Math.min(15000, 3000 + n * 2000));
      }
    });
    const slow = setTimeout(() => { if (!play.joined) note.hidden = false; }, 10000);
    tryJoin(0);
    play.onJoinedOnce = () => { clearTimeout(slow); note.hidden = true; };
  } else {
    // Rejoin after a reload (the code is kept for 3 hours)
    const saved = play.savedCode();
    if (saved) void play.join(saved).then((r) => { if (r === "ok") toast(`Back in class ${saved} 👥`, 2500); });
  }
  return {
    play,
    toggle() {
      pop.hidden = !pop.hidden;
      msg.textContent = "";
      render();
      if (!pop.hidden && !play.joined) setTimeout(() => input.focus(), 50);
    },
    toggleEmotes() { emotePop.hidden = !emotePop.hidden; },
  };
}
