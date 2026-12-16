// Escape to Egypt: the teacher's page runs the game (see egypt.ts for the rules). It keeps the
// clock, counts the jobs, runs the jail (caught, freed), moves the game from step to step and keeps
// the class points. Each student's page asks their questions; the game spots them.
import { every } from "./ticker";
import type { GCQuestion as GCQ } from "./mp";
import type { HostDB } from "./wolfhost";
import { COUNTDOWN_MS, EGYPT_HOUSE, EGYPT_MAPS, EGYPT_TOWN, EXIT, HELP_MAX, JAIL_DOOR, JAIL_MAX_MS, START_POINTS, jobsFor, type EgyptActs, type EgyptGame, type EgyptOpts } from "./egypt";

type Spot = { m?: number; x?: number; y?: number; s?: string; n?: string; t?: number };
const JOIN_MS = 45000;      // the longest the class waits on the character screen
const GONE_MS = 20000;      // not seen on the maps this long: not counted for the house or the road

export class EgyptHost {
  g: EgyptGame;
  acts: Record<string, EgyptActs> = {};
  spots: Record<string, Spot> = {};
  log: string[] = [];
  private byMap: Record<number, Record<string, Spot>> = {};
  private lastSeen: Record<string, number> = {};
  private seen: Record<string, { caught: number; rescue: number }> = {};
  private stops: (() => void)[] = [];
  private timer: () => void = () => {};
  private sent = "";
  onChange: () => void = () => {};

  constructor(private db: HostDB, private code: string, qs: GCQ[], opts: EgyptOpts, private expected: () => number = () => 0) {
    const now = db.now();
    this.g = {
      id: now.toString(36), state: "join", qs, opts, starts: now + JOIN_MS, ends: 0, names: {}, looks: {}, jail: {}, back: {}, safe: {},
      leader: "", points: START_POINTS, jobsDone: 0, jobsGoal: 0, inHouse: 0, here: 0, caught: 0, winner: "", news: [],
    };
  }
  /** the teacher's page was reopened during a game: carry on (what everyone already did counts as seen) */
  static async resume(db: HostDB, code: string, saved: EgyptGame): Promise<EgyptHost> {
    const h = new EgyptHost(db, code, saved.qs ?? [], saved.opts);
    const { k: _k, t: _t, dur: _d, ...g } = saved as EgyptGame & { k?: string; t?: number; dur?: number };
    h.g = { ...h.g, ...g, names: g.names ?? {}, looks: g.looks ?? {}, jail: g.jail ?? {}, back: g.back ?? {}, safe: g.safe ?? {}, news: Array.isArray(g.news) ? g.news : [] };
    const acts = ((await db.get(`sessions/${code}/answers/ea_${h.g.id}`)) ?? {}) as Record<string, EgyptActs>;
    for (const [u, a] of Object.entries(acts)) h.seen[u] = { caught: Number(a?.caught?.seq) | 0, rescue: Number(a?.rescue?.seq) | 0 };
    h.say("(The teacher's page was reopened: the game picked back up.)");
    return h;
  }
  private base = () => `sessions/${this.code}`;
  private write = () => this.db.set(`${this.base()}/events/egypt`, { k: "egypt", t: this.db.now(), dur: 3 * 3600000, ...this.g }).catch((e) => console.error("egypt", e));
  private say(t: string, news = true) {
    this.log.unshift(t);
    this.log = this.log.slice(0, 40);
    if (news) this.g.news = [[this.db.now(), t] as [number, string], ...this.g.news].slice(0, 5);
  }
  nm = (u: string) => this.g.names[u] || String(this.acts[u]?.n ?? "?");

  async start() {
    this.stops.push(this.db.on(`${this.base()}/answers/ea_${this.g.id}`, (v) => { this.onActs((v ?? {}) as Record<string, EgyptActs>); }));
    for (const m of EGYPT_MAPS) this.stops.push(this.db.on(`${this.base()}/maps/${m}`, (v) => {
      this.byMap[m] = (v ?? {}) as Record<string, Spot>;
      const all: Record<string, Spot> = {};
      for (const [mm, list] of Object.entries(this.byMap)) for (const [u, p] of Object.entries(list)) if (p && (!all[u] || (Number(p.t) || 0) >= (Number(all[u].t) || 0))) all[u] = { ...p, m: Number(mm) };
      const now = this.db.now();
      for (const u of Object.keys(all)) this.lastSeen[u] = now;
      this.spots = all;
      this.onChange();
    }));
    this.timer = every(() => void this.tick(), 500);
    await this.write();
  }
  stop() { this.stops.forEach((f) => f()); this.stops = []; this.timer(); }

  /** everyone in the game (a page that saved what they did) */
  players = () => Object.keys(this.acts).filter((u) => this.acts[u]?.ok);
  /** ...and on the maps right now */
  present = () => this.players().filter((u) => this.spots[u] || this.db.now() - (this.lastSeen[u] ?? 0) < GONE_MS);
  private near(u: string, m: number, x: number, y: number, d: number) {
    const p = this.spots[u];
    return !!p && Number(p.m) === m && Math.abs(Number(p.x) - x) + Math.abs(Number(p.y) - y) <= d;
  }
  jobsOf = (u: string) => jobsFor(this.g.id, u, this.g.opts.each);

  // ---- what the students did
  private onActs(all: Record<string, EgyptActs>) {
    this.acts = all;
    const g = this.g;
    const now = this.db.now();
    for (const [u, a] of Object.entries(all)) {
      if (!a?.ok) continue;
      if (a.n && g.names[u] !== String(a.n).slice(0, 20)) g.names[u] = String(a.n).slice(0, 20);
      if (typeof a.look === "string" && g.looks[u] !== a.look) g.looks[u] = a.look.slice(0, 64);
      const s = (this.seen[u] ??= { caught: 0, rescue: 0 });
      // spotted by a soldier
      const c = Number(a.caught?.seq) | 0;
      if (c > s.caught) {
        s.caught = c;
        const on = now >= g.starts;
        if (on && (g.state === "jobs" || g.state === "gather") && !g.jail[u]) {
          g.jail[u] = now;
          g.caught++;
          this.say(`🚨 A soldier caught ${this.nm(u)}! (jail)`);
        } else if (on && g.state === "escape" && !g.safe[u]) {
          g.back[u] = (g.back[u] ?? 0) + 1;
          g.caught++;
          g.points = Math.max(0, g.points - g.opts.penalty);
          this.say(`🚨 A soldier saw ${this.nm(u)}! Back to the house. −${g.opts.penalty} points`);
        }
      }
      // picked the jail's lock (a right answer at the gate): everyone inside is free
      const r = Number(a.rescue?.seq) | 0;
      if (r > s.rescue) {
        s.rescue = r;
        const inside = Object.keys(g.jail);
        if (inside.length && !g.jail[u] && g.state !== "done" && this.near(u, EGYPT_TOWN, JAIL_DOOR[0], JAIL_DOOR[1], 3)) {
          g.jail = {};
          this.say(`🔓 ${this.nm(u)} opened the jail! Free: ${inside.map(this.nm).join(", ")}`);
        }
      }
    }
    this.count();
    void this.save();
    this.onChange();
  }

  /** the class bar: everyone's own jobs plus their helping ones */
  private count() {
    const g = this.g;
    let done = 0;
    const ps = this.players();
    for (const u of ps) {
      const a = this.acts[u];
      const mine = this.jobsOf(u);
      const own = mine.filter((j) => a?.done?.[j]).length;
      done += own + (own >= mine.length ? Math.min(HELP_MAX, Number(a?.help) | 0) : 0);
    }
    g.jobsDone = done;
    g.jobsGoal = Math.max(1, ps.length) * g.opts.each;
  }

  private async save(force = false) {
    const { news: _n, ...rest } = this.g;
    const key = JSON.stringify([rest, this.g.news[0]?.[0]]);
    if (!force && key === this.sent) return;
    this.sent = key;
    await this.write();
  }

  // ---- the clock
  private async tick() {
    const g = this.g;
    const now = this.db.now();
    if (g.state === "done") return;
    if (g.state === "join") {
      const ready = this.players().filter((u) => this.acts[u]?.ready);
      const all = ready.length > 0 && ready.length >= Math.max(1, this.expected(), this.players().length);
      if (ready.length && (now >= g.starts || all)) {
        g.state = "jobs";
        g.starts = now + COUNTDOWN_MS;
        g.ends = g.starts + g.opts.min * 60000;
        this.say(`🌙 The night begins. ${this.players().length} students. Do your jobs without being seen!`);
      } else if (now >= g.starts + 60000 && !ready.length) {
        this.say("Nobody joined.", false);
        await this.finish("");
        return;
      }
    } else {
      if (now >= g.ends) { await this.finish("time"); return; }
      // the guard falls asleep: nobody stays in jail forever
      for (const [u, t] of Object.entries(g.jail)) if (now - t >= JAIL_MAX_MS) { delete g.jail[u]; this.say(`💤 The guard fell asleep. ${this.nm(u)} slipped out of jail!`); }
      this.count();
      const here = this.present();
      const inHouse = here.filter((u) => Number(this.spots[u]?.m) === EGYPT_HOUSE);
      g.here = here.length;
      g.inHouse = inHouse.length;
      if (g.state === "jobs" && g.jobsDone >= g.jobsGoal && this.players().length) {
        g.state = "gather";
        g.jail = {};
        this.say("✅ The family is ready! Everyone go to the family's house (top left).");
      } else if (g.state === "gather" && here.length && inHouse.length >= here.length) {
        g.state = "escape";
        g.jail = {};
        g.leader = here[Math.floor(Math.random() * here.length)];
        g.starts = now + COUNTDOWN_MS;
        this.say(`🏃 Time to go! ${this.nm(g.leader)} leads the family. Take them down the road to the south!`);
      } else if (g.state === "escape") {
        for (const u of here) {
          const p = this.spots[u];
          if (!g.safe[u] && p && Number(p.m) === EGYPT_TOWN && Number(p.y) >= EXIT.y && Number(p.x) >= EXIT.x1 && Number(p.x) <= EXIT.x2) {
            g.safe[u] = true;
            this.say(`🛤️ ${this.nm(u)} made it out of Bethlehem!`, false);
          }
        }
        // the family is out when the leader is; the class wins when everyone is
        if (here.length && here.every((u) => g.safe[u])) { await this.finish("family"); return; }
        // the leader left class: someone else leads
        if (!here.includes(g.leader) && here.length) {
          g.leader = here.find((u) => !g.safe[u]) ?? here[0];
          this.say(`${this.nm(g.leader)} leads the family now.`);
        }
      }
    }
    await this.save();
    this.onChange();
  }

  async finish(winner: "" | "family" | "time") {
    const g = this.g;
    if (g.state === "done") return;
    g.state = "done";
    g.winner = winner;
    g.ends = this.db.now();
    if (winner === "family") this.say(`🎉 The family got away to Egypt! Class points: ${g.points}`);
    if (winner === "time") this.say("🌅 The sun came up. The family hid. Try again tomorrow!");
    await this.save(true);
    this.timer();
    this.onChange();
  }
  async end() { if (this.g.state !== "done") await this.finish(this.g.state === "join" ? "" : "time"); }
  /** the teacher clicked the timer: one more minute */
  async addMinute() {
    if (this.g.state === "done" || this.g.state === "join") return false;
    this.g.ends = Math.max(this.g.ends, this.db.now()) + 60000;
    await this.save(true);
    this.onChange();
    return true;
  }
  /** the teacher frees everyone in jail */
  async freeAll() {
    if (!Object.keys(this.g.jail).length) return;
    this.g.jail = {};
    this.say("🔓 Your teacher opened the jail.");
    await this.save(true);
    this.onChange();
  }
}
