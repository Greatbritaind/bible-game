// Looks for Wolves Among the Sheep: students collect them by opening packs (bought with the coins
// they earn from right answers) and keep them in their locker (saved in their save file by the
// game: see "locker_get" / "pack_buy" in src/ruby/multiplayer.rb).
import type { ClassPlay } from "./mp";
import { WOLF_SKINS } from "./wolfskins";

export const PACK_PRICE = 50;
export const PACK_SIZE = 3;
/** a look you already have gives back this many coins */
export const DUPE_REFUND = 10;
/** everyone starts with these */
export const STARTER = ["NPC 01", "NPC 02", "NPC 05", "NPC 09"];
const EPIC = ["aRoman Soldier1", "NPC Zealot", "NPC Zealot Woman", "Bride NPC", "Groom NPC", "trainer_POKEMONTRAINER_Leaf", "Trainer_BIG MAN"];
const RARE = ["NPC Gad", "NPC Hannah", "NPC Jotham", "NPC Miriam", "NPC Tirzah", "NPC Apprentice", "NPC Stonecutter", "NPC Stonecutter Woman",
  "Trainer_SHEPHERD", "Trainer_FISHERMAN", "Trainer_OLD FISHERMAN", "Trainer_TENTMAKER", "aMarket Vendor1", "trainer_SPICETRADER", "trainer_WEAVER",
  "trainer_YOUNGCOUPLE", "trainer_YOUNGCOUPLE_2"];
export type Rarity = "common" | "rare" | "epic";
export const rarity = (s: string): Rarity => (EPIC.includes(s) ? "epic" : RARE.includes(s) ? "rare" : "common");
const RARITY_NAME: Record<Rarity, string> = { common: "Common", rare: "Rare!", epic: "EPIC!!" };

/** a friendly name for a look ("NPC 05" -> "Villager 5", "aRoman Soldier1" -> "Roman Soldier") */
export function lookName(s: string): string {
  const special: Record<string, string> = { "trainer_POKEMONTRAINER_Leaf": "Traveler", "Trainer_BIG MAN": "Big Man", "Bride NPC": "Bride", "Groom NPC": "Groom" };
  if (special[s]) return special[s];
  const npc = /^NPC (\d+)$/.exec(s);
  if (npc) return `Villager ${Number(npc[1])}`;
  return s.replace(/^(trainer_|Trainer_|NPC |a(?=[A-Z]))/, "").replace(/_/g, " ").replace(/\s*\(?\d+\)?$/, "").toLowerCase()
    .replace(/\b\w/g, (c) => c.toUpperCase()).trim() || s;
}

/** the picture of a look (from public/wolfskins.png), w px wide */
export function lookPic(el: HTMLElement, s: string, w = 40) {
  const i = WOLF_SKINS.indexOf(s);
  el.style.backgroundImage = "url(wolfskins.png)";
  el.style.backgroundSize = `auto ${w * 1.5}px`;
  el.style.backgroundPosition = `${-i * w}px 0`;
  el.style.backgroundRepeat = "no-repeat";
}

export class Locker {
  owned = new Set<string>(STARTER);
  coins = -1;
  onChange: () => void = () => {};
  private waiting: ((res: string) => void) | null = null;
  constructor(private play: ClassPlay) {
    // (more than one locker can listen: the Wolves box and the lobby screens)
    const before = play.onLocker;
    play.onLocker = (m) => {
      before?.(m);
      this.owned = new Set([...STARTER, ...m.skins.filter((s) => WOLF_SKINS.includes(s))]);
      this.coins = m.coins;
      this.waiting?.(m.res);
      this.waiting = null;
      this.onChange();
    };
  }
  refresh() { this.play.lockerGet(); }
  has = (s: string) => this.owned.has(s);
  count = () => WOLF_SKINS.filter((s) => this.owned.has(s)).length;

  /** pick a pack (random, with rarer looks less often) and pay for it */
  async buy(): Promise<{ got: string[]; dupes: boolean[] } | string> {
    if (this.coins >= 0 && this.coins < PACK_PRICE) return "coins";
    const pool = (r: Rarity) => WOLF_SKINS.filter((s) => rarity(s) === r && !STARTER.includes(s));
    const got: string[] = [];
    for (let i = 0; i < PACK_SIZE; i++) {
      const x = Math.random();
      const list = pool(x < 0.06 ? "epic" : x < 0.3 ? "rare" : "common");
      got.push(list[Math.floor(Math.random() * list.length)]);
    }
    const seen = new Set(this.owned);
    const dupes = got.map((s) => { const d = seen.has(s); seen.add(s); return d; });
    const refund = dupes.filter(Boolean).length * DUPE_REFUND;
    const res = await new Promise<string>((done) => {
      this.waiting = done;
      this.play.packBuy(PACK_PRICE, got, refund);
      window.setTimeout(() => { if (this.waiting === done) { this.waiting = null; done("timeout"); } }, 5000);
    });
    return res === "ok" ? { got, dupes } : res;
  }
}

/** the pack opening: three cards turn over one by one */
export function showPack(got: string[], dupes: boolean[], onClose: () => void) {
  const wrap = document.createElement("div");
  wrap.className = "wolf-pack";
  const row = document.createElement("div");
  row.className = "pack-row";
  got.forEach((s, i) => {
    const c = document.createElement("div");
    c.className = `pack-card ${rarity(s)}`;
    const back = Object.assign(document.createElement("div"), { className: "pack-back", textContent: "?" });
    const front = document.createElement("div");
    front.className = "pack-front";
    const pic = document.createElement("div");
    pic.className = "pack-pic";
    lookPic(pic, s, 64);
    front.append(Object.assign(document.createElement("b"), { textContent: RARITY_NAME[rarity(s)] }), pic,
      Object.assign(document.createElement("span"), { textContent: lookName(s) }),
      Object.assign(document.createElement("em"), { textContent: dupes[i] ? `Already had it: +${DUPE_REFUND} 🪙` : "NEW!" }));
    c.append(back, front);
    row.append(c);
    window.setTimeout(() => c.classList.add("open"), 600 + i * 900);
  });
  const ok = Object.assign(document.createElement("button"), { type: "button", className: "pack-ok", textContent: "Nice!" });
  ok.onclick = () => { wrap.remove(); onClose(); };
  wrap.append(Object.assign(document.createElement("p"), { className: "pack-title", textContent: "🎁 New characters!" }), row, ok);
  document.body.append(wrap);
}
