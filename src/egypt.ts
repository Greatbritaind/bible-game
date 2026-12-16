// Escape to Egypt: a class game for review days (Matthew 2:13-15). Shared by the teacher's page
// (egypthost.ts runs it) and the students' page (egyptplay.ts).
//
//  - Everyone goes to Bethlehem at night (map 168). Herod's soldiers walk the streets with torches.
//    A soldier who sees you (a straight line in front of him, like a trainer) or who you walk right
//    up to takes you to the jail yard.
//  - 1. Jobs: each student has a few jobs around town to get the family ready (fill the waterskins,
//    buy bread...). A job is a review question: answer it right to do it. The class bar fills up.
//    Jail (Britain, Dec 15): a friend at the gate frees one person (picked at random, no favorites)
//    for every 3 right answers; someone inside can break out alone with 30 right answers at the gate.
//  - 2. When the bar is full, everyone meets in the family's house (map 169).
//  - 3. When everyone is inside, the escape: the family follows one student (the leader) and the
//    whole class walks them out the south road. Anyone spotted now goes back to the family's door
//    and the class loses points.
//  - Time runs out first: "The family hid. Try again tomorrow!"
//
// The database (no new rules needed):
//  - events/egypt: the game, written by the teacher's page (everyone can read it).
//  - answers/ea_<id>/<uid>: what each student did (jobs, caught, rescues, answers), so a reload
//    picks up where they were. The teacher's page reads all of them.
import type { GCQuestion as GCQ } from "./mp";

export const EGYPT_TOWN = 168;
export const EGYPT_HOUSE = 169;
export const EGYPT_MAPS = [EGYPT_TOWN, EGYPT_HOUSE];
/** the jail gate (students stand next to it to free the others) and the road out (rows from y) */
export const JAIL_DOOR: [number, number] = [32, 18];
export const EXIT = { x1: 20, x2: 25, y: 36 };

/** the jobs (map events "Task: <name>"), each with where it is */
export const JOBS: { name: string; e: string; place: string }[] = [
  { name: "Fill the waterskins", e: "💧", place: "the well" },
  { name: "Buy bread", e: "🍞", place: "the market (top)" },
  { name: "Buy dates and figs", e: "🌴", place: "the market (top)" },
  { name: "Feed the donkey", e: "🫏", place: "the donkey pen" },
  { name: "Pack the blankets", e: "🧺", place: "by the houses, east" },
  { name: "Get oil for the lamp", e: "🪔", place: "the tent by the south road" },
  { name: "Fix a sandal strap", e: "👡", place: "the sandal maker, southeast" },
  { name: "Hide the gifts", e: "🎁", place: "the jar by the south houses" },
];
export const jobInfo = (name: string) => JOBS.find((j) => j.name === name);
/** the hand-off job (Britain, Dec 15): two classmates meet up; each answers a question to pass the
 *  item (each one's own job is done when they answer right next to the other) */
export const HANDOFF = "handoff";
export const ITEMS: { e: string; name: string }[] = [
  { e: "🍞", name: "the bread" }, { e: "💧", name: "a waterskin" }, { e: "🧺", name: "a blanket" },
  { e: "🪔", name: "the lamp" }, { e: "🌴", name: "the figs" }, { e: "👡", name: "the sandals" },
];
export interface Pair { to: string; item: number; give: boolean }
/** this student's jobs in this game: the jobs around town, and the hand-off if they have a partner */
export function myJobs(g: { id: string; opts: { each: number }; pairs?: Record<string, Pair> }, uid: string): string[] {
  const p = g.pairs?.[uid];
  const n = Math.max(1, g.opts.each - (p ? 1 : 0));
  return p ? [...jobsFor(g.id, uid, n), HANDOFF] : jobsFor(g.id, uid, n);
}
/** the hand-off job's words ("Give the bread to Zena" / "Get the bread from Eli") */
export function handoffText(p: Pair, name: string) {
  const it = ITEMS[p.item % ITEMS.length];
  return `${it.e} ${p.give ? `Give ${it.name} to ${name}` : `Get ${it.name} from ${name}`}`;
}
/** the family's house: one of these doors, a different one each game (tools/rmxp/egypt_town.rb) */
export const HOUSES = 7;
/** this student's jobs (the same on every screen) */
export function jobsFor(gameId: string, uid: string, n: number): string[] {
  let seed = 11;
  for (const c of gameId + uid) seed = (seed * 31 + c.charCodeAt(0)) >>> 0;
  const rnd = () => ((seed = (seed * 1103515245 + 12345) >>> 0) / 4294967296);
  return JOBS.map((j) => [rnd(), j.name] as const).sort((a, b) => a[0] - b[0]).slice(0, Math.max(1, Math.min(JOBS.length, n))).map((x) => x[1]);
}
/** after their own jobs, a student can help with more (each adds one to the class bar) */
export const HELP_MAX = 4;
/** the countdown before the soldiers start walking */
export const COUNTDOWN_MS = 5000;
/** right answers at the gate to let one friend out (picked at random), and to break out alone */
export const RESCUE_RIGHT = 3;
export const BREAKOUT_RIGHT = 30;   // (the default: the teacher picks it, opts.breakout)
/** the coins for getting the family out (each student) */
export const WIN_COINS = 20;

/** how hard the soldiers are: how far they see ahead (tiles, 3 wide), the light around them (tiles:
 *  anyone in it is seen), how fast they walk (ms a step) */
export const LEVELS: Record<string, { range: number; near: number; tick: number; beat: number; name: string }> = {
  easy: { range: 5, near: 2, tick: 600, beat: 1.0, name: "Easy" },
  normal: { range: 6, near: 2.5, tick: 450, beat: 0.7, name: "Normal" },
  hard: { range: 7, near: 3, tick: 340, beat: 0.5, name: "Hard" },
};
/** (beat: seconds a soldier shows "?" before "!": get out of sight in time and you're not caught) */
/** pebbles each student can throw in a game (the D key): soldiers near where it lands look that way */
export const PEBBLES = 3;
/** heavy rain (the teacher's switch): the soldiers see this many tiles less ahead */
export const RAIN_SIGHT = 2;

// ---- the soldiers' patrols (the same as tools/rmxp/egypt_town.rb PATROLS and EXTRA: keep them
// matched), for the projector's map. A loop through the corners; at each corner a look around.
export const PATROLS: [number, number][][] = [
  [[6, 10], [40, 10]],
  [[40, 20], [5, 20]],
  [[5, 29], [40, 29]],
  [[22, 5], [22, 34]],
  [[13, 11], [13, 28]],
  [[26, 12], [38, 12], [38, 19], [26, 19]],
];
export const EXTRA_PATROLS: [number, number][][] = [
  [[25, 5], [34, 5], [34, 9], [25, 9]],
  [[25, 27], [40, 27]],
  [[17, 35], [28, 35]],
];
/** every step of a patrol: [x, y] (the same as patrol_ticks in multiplayer.rb) */
export function patrolTicks(pts: [number, number][]): [number, number][] {
  const out: [number, number][] = [];
  pts.forEach(([x1, y1], i) => {
    const [x2, y2] = pts[(i + 1) % pts.length];
    for (let k = 0; k < 6; k++) out.push([x1, y1]);
    let x = x1, y = y1;
    while (!(x === x2 && y === y2)) {
      x += Math.sign(x2 - x);
      if (x === x2 || y1 !== y2) y += Math.sign(y2 - y);
      if (!(x === x2 && y === y2)) out.push([x, y]);
    }
  });
  return out;
}
/** the town's size (tiles) and the projector's picture of it */
export const TOWN_W = 46;
export const TOWN_H = 40;
export const level = (k: string) => LEVELS[k] ?? LEVELS.normal;

// ---- the teacher's chaos (Britain, Dec 15: "as chaotic and scary as the wolves game")
/** the soldiers' walking speed the teacher picks (times the level's speed) */
export const SPEEDS: { m: number; name: string }[] = [{ m: 0.7, name: "🐢 Slow" }, { m: 1, name: "🚶 Normal" }, { m: 1.4, name: "🏃 Fast" }, { m: 1.8, name: "⚡ Very fast" }];
/** a sprint: this much faster, this long; a search party: they see farther; clouds: it's darker */
export const SPRINT_X = 2.2;
export const SPRINT_MS = 15000;
export const SEARCH_MS = 20000;
export const CLOUD_MS = 15000;
/** random chaos: something happens every this long (ms, random between) */
export const CHAOS_GAP: [number, number] = [30000, 70000];
export type FxKind = "sprint" | "search" | "cloud" | "extra" | "calm";
export interface EgyptFx {
  /** walking speed (times normal) */
  speed: number;
  /** effects on until then */
  sprint: number;
  search: number;
  cloud: number;
  /** 3 more soldiers walking (one guards the south road) */
  extra: boolean;
  /** heavy rain */
  rain?: boolean;
  /** random chaos on */
  auto: boolean;
  /** the latest effect (the students' screens flash and warn) */
  last: { id: number; kind: FxKind } | null;
  /** (random chaos: when the next thing happens) */
  next?: number;
}
/** the soldiers' walk, the same on every screen: steps taken at time `at`, and steps a second since */
export interface Pace { at: number; steps: number; rate: number }
export const FX_TEXT: Record<FxKind, string> = {
  sprint: "⚠️ The soldiers are RUNNING! Hide!",
  search: "🔦 A search party! The soldiers see farther!",
  cloud: "☁️ Clouds cover the moon... it's darker!",
  extra: "⚔️ More soldiers are coming! One guards the south road!",
  calm: "The extra soldiers went back to the palace.",
};
/** how far each student sees in the dark (tiles) */
export const LIGHT = 3;

export interface EgyptOpts {
  /** minutes for the whole game */
  min: number;
  /** jobs each */
  each: number;
  level: string;
  /** class points lost for each student spotted on the way out */
  penalty: number;
  /** Game Corner coins for each right answer */
  coins: number;
  /** seconds to wait after a wrong answer */
  wait: number;
  /** random chaos from the start */
  chaos: boolean;
  /** heavy rain from the start */
  rain?: boolean;
  /** right answers someone inside the jail needs to break out (the teacher picks; can change live) */
  breakout?: number;
}
export const DEFAULT_OPTS: EgyptOpts = { min: 15, each: 3, level: "normal", penalty: 10, coins: 3, wait: 3, chaos: true, breakout: BREAKOUT_RIGHT };
/** the break-out count this game */
export const breakoutOf = (o: { breakout?: number }) => Math.max(1, Math.min(100, Number(o.breakout) || BREAKOUT_RIGHT));
export const START_POINTS = 100;

export type EgyptPhase = "join" | "jobs" | "gather" | "escape" | "done";
export interface EgyptGame {
  id: string;
  state: EgyptPhase;
  qs: GCQ[];
  opts: EgyptOpts;
  /** join: when the game starts by itself; then the countdown's end (the soldiers start walking) */
  starts: number;
  /** when time runs out */
  ends: number;
  names: Record<string, string>;
  /** each student's look (for the projector's jail) */
  looks: Record<string, string>;
  /** in jail since */
  jail: Record<string, number>;
  /** right answers toward breaking out (only for those in jail) */
  jailProg: Record<string, number>;
  /** times each one was sent back to the family's door (on the way out) */
  back: Record<string, number>;
  /** out the south road */
  safe: Record<string, boolean>;
  /** the student the family follows */
  leader: string;
  /** the family's house this game (0..HOUSES-1) */
  house: number;
  /** hand-off partners */
  pairs: Record<string, Pair>;
  /** students the teacher took out of the game (left class, etc.): their jobs drop out, sent back */
  kicked?: Record<string, boolean>;
  /** the teacher's chaos, and the soldiers' walk */
  fx: EgyptFx;
  pace: Pace | null;
  /** the latest pebble to land (everyone's soldiers near it look that way) */
  noise: { id: number; x: number; y: number } | null;
  /** how far the class got (0-100): jobs to 50, everyone in the house to 60, the road out to 100 */
  progress: number;
  points: number;
  jobsDone: number;
  jobsGoal: number;
  /** students in the house / in the game (for the gather step) */
  inHouse: number;
  here: number;
  /** times anyone was caught (whole game) */
  caught: number;
  winner: "" | "family" | "time";
  /** the latest news (projector, students' toasts): [time, text] */
  news: [number, string][];
}

export interface EgyptActs {
  ok: true;
  n: string;
  look: string;
  /** pressed Done on the character screen */
  ready: boolean;
  /** own jobs done */
  done: Record<string, boolean>;
  /** helping jobs after their own */
  help: number;
  caught: { seq: number };
  /** the leader's screen saw a soldier spot the family */
  family: { seq: number };
  /** every RESCUE_RIGHT right answers at the gate: one more (lets one friend out) */
  rescue: { seq: number };
  /** right answers at the gate toward the next friend let out */
  lock: number;
  /** in jail: right answers toward breaking out, for the stay that began then (jail time) */
  breakR: number;
  breakFor: number;
  breakout: { seq: number };
  /** pebbles thrown (the latest one's landing spot) */
  pebble: { seq: number; x: number; y: number };
  /** questions answered right / answered, and missed (question number -> times) */
  r: number;
  q: number;
  miss: Record<string, number>;
}
export const emptyActs = (n: string): EgyptActs => ({ ok: true, n, look: "", ready: false, done: {}, help: 0, caught: { seq: 0 }, family: { seq: 0 }, rescue: { seq: 0 }, lock: 0, breakR: 0, breakFor: 0, breakout: { seq: 0 }, pebble: { seq: 0, x: 0, y: 0 }, r: 0, q: 0, miss: {} });
