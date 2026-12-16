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
export const WOLF_MAPS = [137, 138, 139, 140, 141, 142, 143, 144];
/** the synagogue: where meetings happen */
export const MEET_MAP = 143;
/** students can't call another meeting (alarm or report) until this long after the last one */
export const MEET_GAP_MS = 120000;
/** right answers a student needs (since the last meeting) before they can ring the alarm */
export const ALARM_CHARGE = 3;
/** the countdown after everyone is spread out over the village */
export const COUNTDOWN_MS = 6000;
/** where students are spread out when the game starts (open village tiles, 4+ steps apart) */
export const SPAWNS: [number, number][] = [[3, 5], [3, 9], [3, 13], [3, 20], [3, 24], [5, 16], [5, 26], [6, 4], [6, 12], [6, 21], [7, 9], [8, 18], [9, 25], [10, 11], [11, 15], [11, 20], [12, 5], [12, 24], [13, 12], [13, 18], [14, 22], [14, 26], [15, 9], [17, 7], [17, 15], [17, 21], [17, 25], [18, 4], [18, 10], [19, 17], [20, 26], [21, 9], [21, 14], [21, 21], [23, 4], [24, 11], [24, 15], [25, 8], [25, 18], [25, 24]];
/** this student's spot: everyone gets a different one (shuffled the same way on every screen) */
export function spawnFor(gameId: string, uids: string[], uid: string): [number, number] {
  let seed = 0;
  for (const c of gameId) seed = (seed * 31 + c.charCodeAt(0)) >>> 0;
  const rnd = () => ((seed = (seed * 1103515245 + 12345) >>> 0) / 4294967296);
  const order = SPAWNS.map((s) => [rnd(), s] as const).sort((a, b) => a[0] - b[0]).map((x) => x[1]);
  const i = Math.max(0, [...uids].sort().indexOf(uid));
  return order[i % order.length];
}
/** each sheep's own jobs (4 different work spots) */
export const TASKS_EACH = 4;
/** the class task bar: this many jobs per sheep, so sheep keep helping after their own 4 */
export const BAR_EACH = 6;
/** most helping jobs one sheep can add to the bar */
export const HELP_MAX = 8;
/** The work spots (the map events call RTJMP.wolf_task with these names) and where they are.
 *  Long jobs take LONG_STEPS right answers in a row of questions (walk away and it waits for you);
 *  everyone near you sees your bar over your head (an alibi!). Quick jobs take one right answer. */
export const STATIONS: { name: string; place: string; long?: boolean; maze?: boolean }[] = [
  { name: "Draw water", place: "Well", long: true },
  { name: "Grind the grain", place: "Stair house (upstairs)", long: true },
  { name: "Stack the pots", place: "Long house", long: true },
  { name: "Set the table", place: "West house", long: true },
  { name: "Sweep the benches", place: "Benches" },
  { name: "Find the lost lamb", place: "Hedge maze", maze: true },
  { name: "Pick the berries", place: "Hedge maze", maze: true },
  { name: "Fill the water jug", place: "Hedge maze", maze: true },
  { name: "Put away the dishes", place: "East house" },
  { name: "Light the fire", place: "Stair house" },
  { name: "Wipe the table", place: "Long house" },
  { name: "Put away the scrolls", place: "Synagogue" },
];
export const LONG_STEPS = 4;
/** the hedge maze's hiding places ("Maze spot 1".."Maze spot N" on map 144): each game the maze jobs
 *  are hidden at different ones, so nobody can learn where things are */
export const MAZE_SPOTS = 11;
export function hideMazeJobs(): Record<string, string> {
  const spots = Array.from({ length: MAZE_SPOTS }, (_, i) => String(i + 1)).sort(() => Math.random() - 0.5);
  const out: Record<string, string> = {};
  STATIONS.filter((s) => s.maze).forEach((s, i) => (out[spots[i]] = s.name));
  return out;
}
export const isLong = (name: string) => !!STATIONS.find((s) => s.name === name)?.long;
/** each student's own list: 1 long job and 3 quick ones (wolves get a pretend list to look busy) */
export function jobsFor(gameId: string, uid: string): string[] {
  let seed = 7;
  for (const c of gameId + uid) seed = (seed * 31 + c.charCodeAt(0)) >>> 0;
  const rnd = () => ((seed = (seed * 1103515245 + 12345) >>> 0) / 4294967296);
  const pick = (list: string[], n: number) => list.map((x) => [rnd(), x] as const).sort((a, b) => a[0] - b[0]).slice(0, n).map((x) => x[1]);
  return [...pick(STATIONS.filter((s) => s.long).map((s) => s.name), 1), ...pick(STATIONS.filter((s) => !s.long).map((s) => s.name), 3)];
}
/** right answers a wolf needs for one scatter */
export const CHARGE_NEEDED = 2;
/** a wolf can't scatter again for this long (also right after a meeting) */
export const SCATTER_COOLDOWN_MS = 60000;
/** ...or this long with Quick paws */
export const QUICK_COOLDOWN_MS = 40000;

/** The market tent: things to buy with ⭐ stars (one star for every right answer in this game). */
export type ShopItem = "lantern" | "bell" | "shoes" | "cloak" | "paws" | "blackout" | "playdead" | "snare";
/** Blackout (wolves): the sheep's lights flicker, then go out; the wolves still see */
export const BLACKOUT_FLICKER_MS = 3000;
export const BLACKOUT_MS = 15000;
/** a wolf playing dead stays down this long (or until a sheep comes to report them) */
export const PLAYDEAD_MS = 30000;
/** a 🪤 snare: the sheep who steps in it can't walk this long; an unsprung one goes away after SNARE_LIFE_MS */
export const SNARE_STUCK_MS = 10000;
export const SNARE_LIFE_MS = 120000;
/** a wolf who was voted out keeps answering: every this many right answers... */
export const HAUNT_EVERY = 3;
/** ...the sheep's lights flicker, then go out this long (short: a ghost's trick, not a Blackout) */
export const HAUNT_DARK_MS = 3000;
export const SHOP: { id: ShopItem; name: string; price: number; who: "sheep" | "wolf" | "all"; what: string }[] = [
  { id: "shoes", name: "👟 Running shoes", price: 2, who: "all", what: "Walk faster for the rest of the game." },
  { id: "lantern", name: "🏮 Lantern", price: 3, who: "sheep", what: "A bigger light: see farther in the dark." },
  { id: "bell", name: "🔔 Bell", price: 4, who: "sheep", what: "Ring the alarm one more time." },
  { id: "paws", name: "🐾 Quick paws", price: 3, who: "wolf", what: "Wait only 40 seconds between scatters (instead of 1 minute)." },
  { id: "cloak", name: "🧥 Sheep's clothing", price: 4, who: "wolf", what: "For 20 seconds your name shows as someone else's." },
  { id: "blackout", name: "🌑 Blackout", price: 5, who: "wolf", what: "The sheep's lights flicker and go out for 15 seconds. You can still see!" },
  { id: "snare", name: "🪤 Snare", price: 3, who: "wolf", what: "Set a trap at a work spot. The next sheep who uses it is stuck for 10 seconds (everyone can see)." },
  { id: "playdead", name: "🎭 Play dead", price: 4, who: "wolf", what: "Later, press the action button on an empty spot to lie down like you're asleep (30 seconds). A sheep who reports you gets scattered!" },
];

export type WolfPhase = "join" | "play" | "meeting" | "vote" | "result" | "done";
export interface Sleeper { n: string; m: number; x: number; y: number; s: string; body: boolean }
export interface WolfGame {
  id: string;
  /** students the teacher took out of the game (left class, etc.): not counted, sent back */
  kicked?: Record<string, boolean>;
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
  /** when the game really starts (everyone is spread out, then a countdown) */
  starts: number;
  /** students can call a meeting (alarm, report) from then on */
  meetOk?: number;
  /** the hedge maze: hiding place number -> the job hidden there this game */
  maze?: Record<string, string>;
  /** a wolf's Blackout: the sheep's lights flicker from `at`, are out until `until` */
  dark?: { id: string; at: number; until: number } | null;
  /** the last scatter just won it for the wolves (game over in a moment) */
  ending?: boolean;
  /** wolves playing dead: they look asleep; whoever reports one gets scattered */
  fakes?: Record<string, Sleeper & { until: number }>;
  /** 🪤 snares at work spots (spot -> who set it, until when); sheep stuck in one (uid -> until) */
  snares?: Record<string, { by: string; until: number }>;
  stuck?: Record<string, number>;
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
  /** Blackouts bought (each one turns the sheep's lights off once) */
  blackout: { seq: number };
  /** a wolf lying down to play dead (the market's 🎭) */
  fake?: { seq: number };
  /** a wolf set a 🪤 snare at this work spot */
  snare?: { seq: number; spot: string };
  /** a sheep walked into a snare at this work spot */
  trip?: { seq: number; spot: string };
  /** a ghost wolf's flicker (every HAUNT_EVERY right answers) */
  haunt?: { seq: number };
  /** questions answered right / answered (shown at the end) */
  score: { r: number; n: number };
  /** helping jobs done after their own 4 (each adds one to the class bar) */
  help: number;
}
export const emptyActs = (n: string): WolfActs => ({ ok: true, n, tasks: {}, tag: { seq: 0, to: "" }, report: { seq: 0, body: "" }, alarm: { seq: 0 }, vote: { meeting: "", to: "" }, bells: 0, quick: false, blackout: { seq: 0 }, haunt: { seq: 0 }, score: { r: 0, n: 0 }, help: 0 });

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
