// Wolves Among the Sheep: a class game like Among Us ("Beware of false prophets, which come to you
// in sheep's clothing", Matthew 7:15). Shared by the teacher's page (host.ts runs the game) and the
// students' page (wolfplay.ts).
//
//  - Everyone goes to the wolves village (map 137, with houses 138..143). It's night: each student
//    sees only a small circle around them (torches light more).
//  - Everyone goes to the wolves map. Each student is secretly a 🐑 sheep or a 🐺 wolf.
//  - Sheep walk to task stations and answer a question to do the task; the class's task bar fills.
//  - Wolves answer questions too (at stations, to look busy): right answers charge their next
//    scatter. A charged wolf walks up to a sheep and presses the action button: the sheep falls
//    asleep right there (lying down) and keeps playing as a ghost.
//  - Finding a sleeping sheep (action button on them), or the alarm, calls a meeting: everyone
//    gathers, talks it over out loud, then votes. The most votes is sent out of the village.
//  - Sheep win when the task bar fills or every wolf is out; wolves win when they're as many as
//    the sheep still awake.
//
// The database (no new rules needed):
//  - events/wolves: the game, written by the teacher's page (everyone can read it). Roles are in it
//    sealed: each student's role is locked with a key only that student and the teacher have.
//  - answers/wk_<id>/<uid> {ok, key, n}: the student's key (only they and the teacher can read it).
//  - answers/wa_<id>/<uid> {ok, tasks, tag, report, alarm, vote}: what the student did (the same).
import type { GCQuestion as GCQ } from "./mp";

/** The wolves village (map 137): everyone starts here (tools/rmxp/wolves_village.rb) */
export const WOLF_MAP = 137;
/** the village and its houses (each house inside is its own map) */
export const WOLF_MAPS = [137, 138, 139, 140, 141, 142, 143];
/** the synagogue: where meetings happen */
export const MEET_MAP = 143;
/** tasks each sheep does to fill their part of the task bar */
export const TASKS_EACH = 4;
/** right answers a wolf needs for one scatter */
export const CHARGE_NEEDED = 2;
/** a wolf can't scatter again for this long (also right after a meeting) */
export const SCATTER_COOLDOWN_MS = 20000;
/** ...or this long with Quick paws */
export const QUICK_COOLDOWN_MS = 10000;

/** The market tent: things to buy with ⭐ stars (one star for every right answer in this game). */
export type ShopItem = "lantern" | "bell" | "shoes" | "cloak" | "paws";
export const SHOP: { id: ShopItem; name: string; price: number; who: "sheep" | "wolf" | "all"; what: string }[] = [
  { id: "shoes", name: "👟 Running shoes", price: 2, who: "all", what: "Walk faster for the rest of the game." },
  { id: "lantern", name: "🏮 Lantern", price: 3, who: "sheep", what: "A bigger light: see farther in the dark." },
  { id: "bell", name: "🔔 Bell", price: 4, who: "sheep", what: "Ring the alarm one more time." },
  { id: "paws", name: "🐾 Quick paws", price: 3, who: "wolf", what: "Wait only 10 seconds between scatters." },
  { id: "cloak", name: "🧥 Sheep's clothing", price: 4, who: "wolf", what: "For 20 seconds your name shows as someone else's." },
];

export type WolfPhase = "join" | "play" | "meeting" | "vote" | "result" | "done";
export interface Sleeper { n: string; m: number; x: number; y: number; s: string; body: boolean }
export interface WolfGame {
  id: string;
  state: WolfPhase;
  map: number;
  qs: GCQ[];
  /** uid -> role locked with that student's key ("sheep", or "wolf|names of the other wolves") */
  sealed: Record<string, string>;
  /** the name each student picked for this game (no two alike) */
  names: Record<string, string>;
  /** uid -> a name they asked for that someone else already has (they pick again) */
  taken: Record<string, string>;
  asleep: Record<string, Sleeper>;
  tasksDone: number;
  tasksGoal: number;
  /** join: when roles are handed out; meeting: talk ends; vote: voting ends; result: play again */
  ends: number;
  meeting: { id: string; why: string; talkEnds: number; voteEnds: number } | null;
  result: { out: string; name: string; wolf: boolean; skipped: boolean } | null;
  winner: "" | "sheep" | "wolves";
  /** told at the end */
  wolves: string[];
  /** wolves can't scatter until then (after a meeting) */
  calm: number;
}
export interface WolfActs {
  ok: true;
  n: string;
  tasks: Record<string, boolean>;
  tag: { seq: number; to: string };
  report: { seq: number; body: string };
  alarm: { seq: number };
  vote: { meeting: string; to: string };
  /** bought at the market: extra alarms (Bell), shorter wait between scatters (Quick paws) */
  bells: number;
  quick: boolean;
}
export const emptyActs = (n: string): WolfActs => ({ ok: true, n, tasks: {}, tag: { seq: 0, to: "" }, report: { seq: 0, body: "" }, alarm: { seq: 0 }, vote: { meeting: "", to: "" }, bells: 0, quick: false });

// ---------------------------------------------------------------- sealing roles
// A simple lock: the text XOR a stream made from SHA-256(key + counter). Good enough to keep a
// curious student from reading who the wolves are; it isn't meant to stop a determined hacker.
const enc = new TextEncoder();
async function stream(key: string, n: number): Promise<Uint8Array> {
  const out = new Uint8Array(n);
  for (let i = 0, block = 0; i < n; block++) {
    const h = new Uint8Array(await crypto.subtle.digest("SHA-256", enc.encode(`${key}:${block}`)));
    for (let j = 0; j < h.length && i < n; j++, i++) out[i] = h[j];
  }
  return out;
}
export async function seal(key: string, text: string): Promise<string> {
  const b = enc.encode(text);
  const s = await stream(key, b.length);
  let bin = "";
  b.forEach((x, i) => (bin += String.fromCharCode(x ^ s[i])));
  return btoa(bin);
}
export async function unseal(key: string, sealed: string): Promise<string> {
  try {
    const bin = atob(sealed);
    const s = await stream(key, bin.length);
    const b = Uint8Array.from(bin, (c, i) => c.charCodeAt(0) ^ s[i]);
    return new TextDecoder().decode(b);
  } catch { return ""; }
}
/** A game name: letters, numbers and spaces, 2 to 12 long (anything else is dropped). */
export const cleanName = (s: string) => String(s ?? "").replace(/[^\p{L}\p{N} ]/gu, "").replace(/\s+/g, " ").trim().slice(0, 12);
export const nameOk = (s: string) => cleanName(s).length >= 2;
export const newKey = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (x) => x.toString(16).padStart(2, "0")).join("");
