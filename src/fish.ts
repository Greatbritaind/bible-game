// Fishers of Men: a class game like Gimkit's Fishtopia ("Follow me, and I will make you fishers of
// men", Matthew 4:19). Shared by the teacher's page (fishhost.ts keeps the clock and the leaderboard)
// and the students' page (fishplay.ts runs each student's own game).
//
//  - Everyone goes to Capernaum Shore (map 148). Answer questions at the question stand for bait.
//  - Face the water and press the action button: each cast uses 1 bait. The Old Rod is slow and
//    sometimes brings up trash; a better rod is instant.
//  - Pokémon go in the backpack; sell them at the fish market (only on Capernaum Shore).
//  - Money buys gear at the shop and boat tickets to the other spots (better Pokémon).
//  - Walled off from the real game: nothing from here goes out, and every game starts from zero.
//
// The database (no new rules needed):
//  - events/fish: the game, written by the teacher's page (settings, clock, leaderboard, class stats).
//  - answers/fa_<id>/<uid>: each student's own game (bait, money, gear...), so a reload picks up where
//    they were. The teacher's page reads all of them for the projector.
import type { GCQuestion as GCQ } from "./mp";

/** Capernaum Shore and the four other spots (tools/rmxp/fish_maps.rb) */
export const FISH_MAP = 148;
export const FISH_MAPS = [148, 149, 150, 151, 152];

export type Tier = 0 | 1 | 2;   // common, uncommon, rare
export interface Mon { id: string; name: string; price: number; tier: Tier }
export interface Spot { map: number; name: string; ticket: number; mons: Mon[] }
const m = (id: string, name: string, price: number, tier: Tier): Mon => ({ id, name, price, tier });
export const SPOTS: Spot[] = [
  { map: 148, name: "Capernaum Shore", ticket: 0, mons: [m("MAGIKARP", "Magikarp", 1, 0), m("GOLDEEN", "Goldeen", 3, 1), m("POLIWAG", "Poliwag", 3, 1), m("PSYDUCK", "Psyduck", 8, 2)] },
  { map: 149, name: "Bethsaida", ticket: 10, mons: [m("GOLDEEN", "Goldeen", 3, 0), m("POLIWAG", "Poliwag", 3, 0), m("KRABBY", "Krabby", 6, 1), m("HORSEA", "Horsea", 6, 1), m("SHELLDER", "Shellder", 6, 1), m("SLOWPOKE", "Slowpoke", 15, 2)] },
  { map: 150, name: "Magdala", ticket: 85, mons: [m("KRABBY", "Krabby", 6, 0), m("HORSEA", "Horsea", 6, 0), m("SHELLDER", "Shellder", 6, 0), m("STARYU", "Staryu", 12, 1), m("CHINCHOU", "Chinchou", 12, 1), m("REMORAID", "Remoraid", 12, 1), m("SEAKING", "Seaking", 30, 2), m("CORSOLA", "Corsola", 30, 2)] },
  { map: 151, name: "Gennesaret Cave", ticket: 250, mons: [m("STARYU", "Staryu", 12, 0), m("CHINCHOU", "Chinchou", 12, 0), m("REMORAID", "Remoraid", 12, 0), m("KINGLER", "Kingler", 30, 1), m("SEADRA", "Seadra", 30, 1), m("QWILFISH", "Qwilfish", 30, 1), m("STARMIE", "Starmie", 80, 2), m("LANTURN", "Lanturn", 80, 2)] },
  { map: 152, name: "The Deep", ticket: 1000, mons: [m("KINGLER", "Kingler", 30, 0), m("SEADRA", "Seadra", 30, 0), m("FEEBAS", "Feebas", 40, 0), m("GYARADOS", "Gyarados", 100, 1), m("DRATINI", "Dratini", 100, 1), m("LAPRAS", "Lapras", 250, 2), m("DRAGONAIR", "Dragonair", 250, 2)] },
];
export const spotOf = (map: number) => SPOTS.find((s) => s.map === map) ?? SPOTS[0];
/** every Pokémon that can be caught (the pictures in public/fishmons.png, in this order) */
export const ALL_MONS: string[] = [...new Set(SPOTS.flatMap((s) => s.mons.map((x) => x.id)))];

export const TRASH = [
  { e: "👡", name: "an old sandal" },
  { e: "🏺", name: "a broken pot" },
  { e: "🌿", name: "a tangle of weeds" },
  { e: "🧺", name: "a soggy basket" },
];

// ---- gear (prices from Gimkit's Fishtopia)
export const PACKS = [{ n: 10, price: 0, name: "Small backpack" }, { n: 25, price: 20, name: "Medium backpack" }, { n: 60, price: 60, name: "Large backpack" }];
export interface Gear { id: "fast" | "rod" | "cash" | "run"; e: string; name: string; price: number; what: string }
export const GEAR: Gear[] = [
  { id: "fast", e: "⚡", name: "No wait", price: 40, what: "Fish instantly. No more waiting for a bite." },
  { id: "rod", e: "🎣", name: "Expert Rod", price: 75, what: "No more trash, no more cheap Pokémon, and rare ones 3 times as often." },
  { id: "cash", e: "💵", name: "Cash multiplier", price: 70, what: "Everything you sell is worth 1.3 times as much." },
  { id: "run", e: "👟", name: "Auto run", price: 30, what: "Walk faster everywhere." },
];
export const CASH_MULT = 1.3;
/** without "No wait": 1 in 5 casts is trash (until the Expert Rod), and the wait before the bite */
export const TRASH_CHANCE = 0.2;
export const OLD_WAIT_MS: [number, number] = [2000, 4000];

/** what a cast brings up (expert: the Expert Rod) */
export function rollCatch(map: number, expert: boolean, r = Math.random): Mon | null {
  if (!expert && r() < TRASH_CHANCE) return null;
  let mons = spotOf(map).mons;
  if (expert) { const low = Math.min(...mons.map((x) => x.price)); const better = mons.filter((x) => x.price > low); if (better.length) mons = better; }
  const rare = expert ? 0.15 : 0.05;
  const odds: Record<Tier, number> = { 0: 0.7, 1: 0.25, 2: rare };
  // the tiers this spot has (with the Super Rod the commons may be gone): pick a tier, then one of them
  const tiers = ([0, 1, 2] as Tier[]).filter((t) => mons.some((x) => x.tier === t));
  const total = tiers.reduce((s: number, t) => s + odds[t], 0);
  let x = r() * total;
  let tier: Tier = tiers[tiers.length - 1];
  for (const t of tiers) { if (x < odds[t]) { tier = t; break; } x -= odds[t]; }
  const list = mons.filter((y) => y.tier === tier);
  return list[Math.floor(r() * list.length)] ?? mons[0];
}

// ---- the teacher's settings
export interface FishOpts {
  /** minutes (0: no timer, the teacher ends it) */
  min: number;
  bait: number;
  /** seconds to wait after a wrong answer */
  wait: number;
  /** what Pokémon sell for: 0.5 slow, 1 normal, 2 fast */
  price: number;
  start: number;
  /** the farthest spot open (index into SPOTS) */
  spots: number;
  late: boolean;
  /** Game Corner coins per right answer */
  coins: number;
}
export const DEFAULT_OPTS: FishOpts = { min: 20, bait: 2, wait: 5, price: 1, start: 0, spots: 4, late: true, coins: 3 };
export const TOP_BONUS = [30, 20, 10];

export interface FishRow { u: string; n: string; e: number; spot: number; best: string }
export interface FishGame {
  id: string;
  state: "play" | "done";
  map: number;
  qs: GCQ[];
  opts: FishOpts;
  /** when it started, when it ends (0: no timer) */
  start: number;
  ends: number;
  /** the leaderboard (by money earned), worked out by the teacher's page */
  board: FishRow[];
  /** students the teacher took out of the game: sent back, off the board */
  kicked?: Record<string, boolean>;
  stats: { asked: number; right: number; caught: number; rare: { n: string; mon: string; price: number } | null };
  /** the questions missed most (question text, times missed) */
  missed: { q: string; w: number }[];
  /** at the end: the top 3 (uids), for the bonus */
  top: string[];
}

/** each student's own game (saved so a reload picks up where they were) */
export interface FishActs {
  ok: true;
  n: string;
  bait: number;
  money: number;
  earned: number;
  pack: { id: string; p: number }[];
  packLv: number;
  /** gear bought (GEAR ids) */
  gear: string[];
  tickets: number[];
  spot: number;
  /** questions answered right / answered, Pokémon caught */
  r: number;
  q: number;
  caught: number;
  best: { id: string; p: number } | null;
  /** question number -> times missed */
  miss: Record<string, number>;
  /** Game Corner coins already paid (so a reload doesn't pay twice) */
  paid: number;
}
export const emptyActs = (n: string, o: FishOpts): FishActs => ({ ok: true, n, bait: 0, money: o.start, earned: 0, pack: [], packLv: 0, gear: [], tickets: [148], spot: 148, r: 0, q: 0, caught: 0, best: null, miss: {}, paid: 0 });

export const sellPrice = (base: number, o: FishOpts, gear: string[] = []) => Math.max(1, Math.round(base * (o.price || 1) * (gear.includes("cash") ? CASH_MULT : 1)));
export const money = (n: number) => `$${Math.round(n).toLocaleString()}`;
