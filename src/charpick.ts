// The lobby screen for Fishers of Men and Four Corners (like the Wolves lobby): picking a character
// takes most of the screen, and nobody can walk until they press Done. Once per game (a reload
// remembers it). The look is the same one the Wolves box and the menu's Characters use.
import type { ClassPlay } from "./mp";
import { Locker, PACK_PRICE, lookName, lookPic, showPack } from "./locker";
import { WOLF_SKINS } from "./wolfskins";

export class CharPick {
  private box = document.createElement("div");
  private locker: Locker;
  private skin = "";
  private onDone: (() => void) | null = null;
  private key = "";
  open = false;

  constructor(private play: ClassPlay, private voice: { say: (t: string) => void }) {
    this.box.className = "corners wolves lobby charpick";
    this.box.hidden = true;
    document.body.append(this.box);
    this.locker = new Locker(play);
    this.locker.onChange = () => { if (this.open) this.draw(); };
    try { const v = localStorage.getItem("classLook") ?? ""; this.skin = WOLF_SKINS.includes(v) ? v : ""; } catch { /* ignore */ }
  }

  private doneKey = (key: string) => `lobbyDone:${key}`;
  /** already pressed Done for this game */
  done(key: string) { try { return sessionStorage.getItem(this.doneKey(key)) === "1"; } catch { return false; } }

  /** the screen for this game (key: one per game), unless they already pressed Done */
  show(key: string, title: string, onDone?: () => void) {
    if (this.done(key) || (this.open && this.key === key)) return;
    this.key = key;
    this.onDone = onDone ?? null;
    this.open = true;
    this.play.lobbyFreeze(true);
    this.locker.refresh();
    this.title = title;
    this.draw();
    this.box.hidden = false;
    this.voice.say("Pick your character, then press Done.");
  }
  private title = "";

  /** (the game moved on without them pressing Done) */
  hide() {
    if (!this.open) return;
    this.open = false;
    this.box.hidden = true;
    this.play.lobbyFreeze(false);
  }

  private finish() {
    try { sessionStorage.setItem(this.doneKey(this.key), "1"); } catch { /* ignore */ }
    this.hide();
    document.getElementById("screen")?.focus();
    const f = this.onDone;
    this.onDone = null;
    f?.();
  }

  private setSkin(s: string) {
    this.skin = s;
    try { localStorage.setItem("classLook", s); } catch { /* ignore */ }
    this.play.wolfSkin(s);
    window.dispatchEvent(new CustomEvent("classlook", { detail: s }));
    this.draw();
  }

  private draw() {
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const L = this.locker;
    if (this.skin && L.coins >= 0 && !L.has(this.skin)) this.skin = "";
    const grid = document.createElement("div");
    grid.className = "wolf-skins";
    const mine = Object.assign(document.createElement("button"), { type: "button", className: `wolf-skin me${this.skin ? "" : " on"}`, textContent: "Me", title: "Your own look" });
    mine.onclick = () => this.setSkin("");
    grid.append(mine);
    for (const s of [...WOLF_SKINS.filter((x) => L.has(x)), ...WOLF_SKINS.filter((x) => !L.has(x))]) {
      const b = Object.assign(document.createElement("button"), { type: "button", className: `wolf-skin${this.skin === s ? " on" : ""}` });
      lookPic(b, s);
      if (L.has(s)) { b.title = lookName(s); b.onclick = () => this.setSkin(s); }
      else { b.classList.add("locked"); b.disabled = true; b.title = "Not found yet: open character packs!"; }
      grid.append(b);
    }
    const packs = document.createElement("div");
    packs.className = "wolf-packs";
    const open = Object.assign(document.createElement("button"), { type: "button", className: "wolf-vote pack-btn", textContent: `🎁 Open a character pack · ${PACK_PRICE} 🪙` });
    open.disabled = L.coins >= 0 && L.coins < PACK_PRICE;
    open.onclick = async () => {
      open.disabled = true;
      const r = await L.buy();
      if (typeof r === "string") { this.draw(); return; }
      showPack(r.got, r.dupes, () => this.draw());
      this.voice.say("You opened a pack!");
    };
    packs.append(open, Object.assign(document.createElement("span"), { textContent: `${L.coins >= 0 ? `You have ${L.coins} 🪙 · ` : ""}${L.count()}/${WOLF_SKINS.length} characters` }));
    const done = Object.assign(document.createElement("button"), { type: "button", className: "pack-ok lobby-done", textContent: "Done ✔" });
    done.onclick = () => this.finish();
    this.box.replaceChildren(p("corners-title", this.title), p("corners-q", "Pick your character"),
      p("corners-note", "Pick who you'll look like (or open a character pack). Then press Done to start!"), grid, packs, done);
    setTimeout(() => { if (this.open && !this.box.contains(document.activeElement)) done.focus(); }, 50);
  }
}
