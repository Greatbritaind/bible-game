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
  { map: 149, name: "Bethsaida", ticket: 60, mons: [m("GOLDEEN", "Goldeen", 3, 0), m("POLIWAG", "Poliwag", 3, 0), m("KRABBY", "Krabby", 6, 1), m("HORSEA", "Horsea", 6, 1), m("SHELLDER", "Shellder", 6, 1), m("SLOWPOKE", "Slowpoke", 15, 2)] },
  { map: 150, name: "Magdala", ticket: 300, mons: [m("KRABBY", "Krabby", 6, 0), m("HORSEA", "Horsea", 6, 0), m("SHELLDER", "Shellder", 6, 0), m("STARYU", "Staryu", 12, 1), m("CHINCHOU", "Chinchou", 12, 1), m("REMORAID", "Remoraid", 12, 1), m("SEAKING", "Seaking", 30, 2), m("CORSOLA", "Corsola", 30, 2)] },
  { map: 151, name: "Gennesaret", ticket: 1200, mons: [m("STARYU", "Staryu", 12, 0), m("CHINCHOU", "Chinchou", 12, 0), m("REMORAID", "Remoraid", 12, 0), m("KINGLER", "Kingler", 30, 1), m("SEADRA", "Seadra", 30, 1), m("QWILFISH", "Qwilfish", 30, 1), m("STARMIE", "Starmie", 80, 2), m("LANTURN", "Lanturn", 80, 2)] },
  { map: 152, name: "The Deep", ticket: 4000, mons: [m("KINGLER", "Kingler", 30, 0), m("SEADRA", "Seadra", 30, 0), m("FEEBAS", "Feebas", 40, 0), m("GYARADOS", "Gyarados", 100, 1), m("DRATINI", "Dratini", 100, 1), m("LAPRAS", "Lapras", 250, 2), m("DRAGONAIR", "Dragonair", 250, 2)] },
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

// ---- gear
export const PACKS = [{ n: 10, price: 0, name: "Small backpack" }, { n: 25, price: 40, name: "Medium backpack" }, { n: 60, price: 250, name: "Large backpack" }, { n: 150, price: 1000, name: "Huge backpack" }];
export const RODS = [
  { name: "Old Rod", price: 0, what: "Slow, and sometimes you pull up trash." },
  { name: "Good Rod", price: 100, what: "Catch right away. No more trash!" },
  { name: "Super Rod", price: 1500, what: "Right away, no trash, no cheap Pokémon, and rare ones 3 times as often." },
];
export const BAITS = [{ plus: 0, price: 0 }, { plus: 1, price: 100 }, { plus: 2, price: 800 }];
/** the Old Rod: 1 in 5 casts is trash, and the wait before the bite */
export const TRASH_CHANCE = 0.2;
export const OLD_WAIT_MS: [number, number] = [2000, 4000];

/** what a cast brings up (rod 0 Old, 1 Good, 2 Super) */
export function rollCatch(map: number, rod: number, r = Math.random): Mon | null {
  if (rod === 0 && r() < TRASH_CHANCE) return null;
  let mons = spotOf(map).mons;
  if (rod >= 2) { const low = Math.min(...mons.map((x) => x.price)); const better = mons.filter((x) => x.price > low); if (better.length) mons = better; }
  const rare = rod >= 2 ? 0.15 : 0.05;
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
  rod: number;
  baitLv: number;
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
export const emptyActs = (n: string, o: FishOpts): FishActs => ({ ok: true, n, bait: 0, money: o.start, earned: 0, pack: [], packLv: 0, rod: 0, baitLv: 0, tickets: [148], spot: 148, r: 0, q: 0, caught: 0, best: null, miss: {}, paid: 0 });

export const sellPrice = (base: number, o: FishOpts) => Math.max(1, Math.round(base * (o.price || 1)));
export const money = (n: number) => `$${Math.round(n).toLocaleString()}`;
