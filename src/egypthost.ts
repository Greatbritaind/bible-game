// Escape to Egypt: the teacher's page runs the game (see egypt.ts for the rules). It keeps the
// clock, counts the jobs, runs the jail (caught, freed), moves the game from step to step and keeps
// the class points. Each student's page asks their questions; the game spots them.
import { every } from "./ticker";
import type { GCQuestion as GCQ } from "./mp";
import type { HostDB } from "./wolfhost";
import { CHAOS_GAP, CLOUD_MS, SEARCH_MS, SPRINT_MS, SPRINT_X, level, type FxKind, COUNTDOWN_MS, EGYPT_HOUSE, EGYPT_MAPS, EGYPT_TOWN, EXIT, HELP_MAX, HOUSES, ITEMS, JAIL_DOOR, START_POINTS, myJobs, type EgyptActs, type EgyptGame, type EgyptOpts } from "./egypt";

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
  private seen: Record<string, { caught: number; rescue: number; breakout: number; family: number; pebble?: number }> = {};
  /** the escape: how far the family got (0..1, the best so far) */
  private escBest = 0;
  private escFrom = 0;
  private stops: (() => void)[] = [];
  private timer: () => void = () => {};
  private sent = "";
  onChange: () => void = () => {};

  constructor(private db: HostDB, private code: string, qs: GCQ[], opts: EgyptOpts, private expected: () => number = () => 0) {
    const now = db.now();
    this.g = {
      id: now.toString(36), state: "join", qs, opts, starts: now + JOIN_MS, ends: 0, names: {}, looks: {}, jail: {}, jailProg: {}, back: {}, safe: {},
      leader: "", house: Math.floor(Math.random() * HOUSES), pairs: {}, fx: { speed: 1, sprint: 0, search: 0, cloud: 0, extra: false, rain: !!opts.rain, auto: opts.chaos !== false, last: null }, pace: null, noise: null, progress: 0, points: START_POINTS, jobsDone: 0, jobsGoal: 0, inHouse: 0, here: 0, caught: 0, winner: "", news: [],
    };
  }
  /** the teacher's page was reopened during a game: carry on (what everyone already did counts as seen) */
  static async resume(db: HostDB, code: string, saved: EgyptGame): Promise<EgyptHost> {
    const h = new EgyptHost(db, code, saved.qs ?? [], saved.opts);
    const { k: _k, t: _t, dur: _d, ...g } = saved as EgyptGame & { k?: string; t?: number; dur?: number };
    h.g = { ...h.g, ...g, names: g.names ?? {}, looks: g.looks ?? {}, jail: g.jail ?? {}, jailProg: g.jailProg ?? {}, pairs: g.pairs ?? {}, fx: { ...h.g.fx, ...(g.fx ?? {}) }, pace: g.pace ?? null, back: g.back ?? {}, safe: g.safe ?? {}, news: Array.isArray(g.news) ? g.news : [] };
    const acts = ((await db.get(`sessions/${code}/answers/ea_${h.g.id}`)) ?? {}) as Record<string, EgyptActs>;
    for (const [u, a] of Object.entries(acts)) h.seen[u] = { caught: Number(a?.caught?.seq) | 0, rescue: Number(a?.rescue?.seq) | 0, breakout: Number(a?.breakout?.seq) | 0, family: Number(a?.family?.seq) | 0, pebble: Number(a?.pebble?.seq) | 0 };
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
  players = () => Object.keys(this.acts).filter((u) => this.acts[u]?.ok && !this.g.kicked?.[u]);
  /** ...and on the maps right now */
  present = () => this.players().filter((u) => this.spots[u] || this.db.now() - (this.lastSeen[u] ?? 0) < GONE_MS);
  private near(u: string, m: number, x: number, y: number, d: number) {
    const p = this.spots[u];
    return !!p && Number(p.m) === m && Math.abs(Number(p.x) - x) + Math.abs(Number(p.y) - y) <= d;
  }
  jobsOf = (u: string) => myJobs(this.g, u);
  /** hand-off partners: pairs of students (each pair gets an item to pass); a late joiner is paired
   *  with whoever is left over */
  private pairUp() {
    const g = this.g;
    if (g.opts.each < 2) return;
    const free = this.players().filter((u) => !g.pairs[u]).sort(() => Math.random() - 0.5);
    while (free.length >= 2) {
      const a = free.pop()!, b = free.pop()!;
      const item = Math.floor(Math.random() * ITEMS.length);
      g.pairs[a] = { to: b, item, give: true };
      g.pairs[b] = { to: a, item, give: false };
    }
  }

  // ---- what the students did
  private onActs(all: Record<string, EgyptActs>) {
    this.acts = all;
    const g = this.g;
    const now = this.db.now();
    for (const [u, a] of Object.entries(all)) {
      if (!a?.ok) continue;
      if (a.n && g.names[u] !== String(a.n).slice(0, 20)) g.names[u] = String(a.n).slice(0, 20);
      if (typeof a.look === "string" && g.looks[u] !== a.look) g.looks[u] = a.look.slice(0, 64);
      const s = (this.seen[u] ??= { caught: 0, rescue: 0, breakout: 0, family: 0, pebble: 0 });
      // the family was seen (on the leader's screen): back to the house, and points lost
      const f = Number(a.family?.seq) | 0;
      if (f > s.family) {
        s.family = f;
        if (g.state === "escape" && now >= g.starts && u === g.leader && !g.safe[u]) {
          g.back[u] = (g.back[u] ?? 0) + 1;
          g.caught++;
          g.points = Math.max(0, g.points - g.opts.penalty);
          this.say(`🚨 A soldier saw the family! Back to the house. −${g.opts.penalty} points`);
        }
      }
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
      // 3 right answers at the gate: one friend out, picked at random (no favorites)
      const r = Number(a.rescue?.seq) | 0;
      if (r > s.rescue) {
        const n = r - s.rescue;
        s.rescue = r;
        for (let i = 0; i < n; i++) {
          const inside = Object.keys(g.jail);
          if (!inside.length || g.jail[u] || g.state === "done" || !this.near(u, EGYPT_TOWN, JAIL_DOOR[0], JAIL_DOOR[1], 3)) break;
          const out = inside[Math.floor(Math.random() * inside.length)];
          delete g.jail[out];
          delete g.jailProg[out];
          this.say(`🔓 ${this.nm(u)} picked the lock! ${this.nm(out)} is free.`);
        }
      }
      // a pebble landed: the soldiers near it look that way (on every screen)
      const pb = Number(a.pebble?.seq) | 0;
      if (pb > (s.pebble ?? 0)) {
        s.pebble = pb;
        if (this.live() && now >= g.starts && !g.jail[u]) g.noise = { id: now, x: Number(a.pebble.x) | 0, y: Number(a.pebble.y) | 0 };
      }
      // the teacher's number of right answers from inside: broke out (the student's page counts them)
      const b = Number(a.breakout?.seq) | 0;
      if (b > s.breakout) {
        s.breakout = b;
        if (g.jail[u]) { delete g.jail[u]; delete g.jailProg[u]; this.say(`💪 ${this.nm(u)} broke out of jail!`); }
      }
      // how close each one inside is to breaking out (the projector shows it)
      if (g.jail[u]) {
        const p = Number(a.breakFor) === g.jail[u] ? Number(a.breakR) | 0 : 0;
        if ((g.jailProg[u] ?? 0) !== p) g.jailProg[u] = p;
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
        this.pairUp();
        g.starts = now + COUNTDOWN_MS;
        g.pace = { at: g.starts, steps: 0, rate: this.rate(g.starts) };
        g.fx.next = g.starts + 25000;
        g.ends = g.starts + g.opts.min * 60000;
        this.say(`🌙 The night begins. ${this.players().length} students. Do your jobs without being seen!`);
      } else if (now >= g.starts + 60000 && !ready.length) {
        this.say("Nobody joined.", false);
        await this.finish("");
        return;
      }
    } else {
      if (now >= g.ends) { await this.finish("time"); return; }
      if (g.state === "jobs") this.pairUp();
      // a sprint ran out: back to walking
      if (g.pace && Math.abs(g.pace.rate - this.rate(now)) > 0.001) this.rebase(now);
      // random chaos
      if (g.fx.auto && now >= g.starts && now >= (g.fx.next ?? 0)) {
        g.fx.next = now + CHAOS_GAP[0] + Math.random() * (CHAOS_GAP[1] - CHAOS_GAP[0]);
        const r = Math.random();
        this.chaos(r < 0.5 ? "sprint" : r < 0.75 ? "search" : "cloud", false);
      }
      this.count();
      const here = this.present();
      const inHouse = here.filter((u) => Number(this.spots[u]?.m) === EGYPT_HOUSE);
      g.here = here.length;
      g.inHouse = inHouse.length;
      if (g.state === "jobs" && g.jobsDone >= g.jobsGoal && this.players().length) {
        g.state = "gather";
        g.jail = {};
        g.jailProg = {};
        this.say("✅ The family is ready! Find their house: look for the ❗ over the door. Everyone inside!");
      } else if (g.state === "gather" && here.length && inHouse.length >= here.length) {
        g.state = "escape";
        g.jail = {};
        g.jailProg = {};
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
        // how far the family has come: the leader's best step toward the road out (for the end screen)
        const lp = this.spots[g.leader];
        if (lp && Number(lp.m) === EGYPT_TOWN && now >= g.starts) {
          const d = Math.abs(Number(lp.x) - 22) + Math.max(0, EXIT.y - Number(lp.y));
          if (!this.escFrom) this.escFrom = Math.max(1, d);
          this.escBest = Math.max(this.escBest, Math.min(1, 1 - d / this.escFrom));
        }
        if (here.length && here.every((u) => g.safe[u])) { await this.finish("family"); return; }
        // the leader left class: someone else leads
        if (!here.includes(g.leader) && here.length) {
          g.leader = here.find((u) => !g.safe[u]) ?? here[0];
          this.say(`${this.nm(g.leader)} leads the family now.`);
        }
      }
    }
    if (g.state !== "join") g.progress = this.progressNow();
    await this.save();
    this.onChange();
  }

  /** how far the class got (0-100): the jobs are the first half, everyone in the house 60, the road out the rest */
  private progressNow() {
    const g = this.g;
    if (g.state === "jobs") return Math.round(50 * Math.min(1, g.jobsDone / Math.max(1, g.jobsGoal)));
    if (g.state === "gather") return Math.round(50 + 10 * Math.min(1, g.inHouse / Math.max(1, g.here)));
    if (g.state === "escape") return Math.round(60 + 40 * this.escBest);
    return g.progress;
  }
  async finish(winner: "" | "family" | "time") {
    const g = this.g;
    if (g.state === "done") return;
    g.progress = winner === "family" ? 100 : this.progressNow();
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
  // ---- the soldiers' walk: steps a second (the level's pace, the teacher's speed, a sprint)
  private rate(now: number) {
    const fx = this.g.fx;
    return (1000 / level(this.g.opts.level).tick) * (fx.speed || 1) * (now < fx.sprint ? SPRINT_X : 1);
  }
  /** a new pace from now (the steps so far kept, so nobody jumps) */
  private rebase(now: number) {
    const p = this.g.pace;
    if (!p) return;
    this.g.pace = { at: now, steps: p.steps + ((now - p.at) / 1000) * p.rate, rate: this.rate(now) };
  }
  private live = () => this.g.state === "jobs" || this.g.state === "gather" || this.g.state === "escape";
  /** the teacher's buttons (and random chaos): a sprint, a search party, clouds, more soldiers */
  async chaos(kind: FxKind, save = true) {
    const g = this.g;
    if (!this.live()) return;
    const now = this.db.now();
    if (kind === "sprint") { g.fx.sprint = now + SPRINT_MS; this.rebase(now); }
    if (kind === "search") g.fx.search = now + SEARCH_MS;
    if (kind === "cloud") g.fx.cloud = now + CLOUD_MS;
    if (kind === "extra" || kind === "calm") g.fx.extra = kind === "extra";
    g.fx.last = { id: now, kind };
    this.say(kind === "sprint" ? "⚠️ The soldiers are running!" : kind === "search" ? "🔦 A search party is out!" : kind === "cloud" ? "☁️ Clouds cover the moon." : kind === "extra" ? "⚔️ More soldiers are coming!" : "The extra soldiers went back to the palace.");
    if (save) { await this.save(true); this.onChange(); }
  }
  async setSpeed(m: number) {
    this.g.fx.speed = m;
    this.rebase(this.db.now());
    await this.save(true);
    this.onChange();
  }
  /** how many right answers break someone out of jail (changes for everyone inside right away) */
  async setBreakout(n: number) {
    this.g.opts = { ...this.g.opts, breakout: Math.max(1, Math.min(100, n)) };
    this.say(`🔒 Breaking out of jail now takes ${this.g.opts.breakout} right answers.`, false);
    await this.save(true);
    this.onChange();
  }
  async setRain(on: boolean) {
    this.g.fx.rain = on;
    this.say(on ? "🌧️ Heavy rain! The soldiers can't see as far." : "The rain stopped.", false);
    await this.save(true);
    this.onChange();
  }
  async setAuto(on: boolean) {
    this.g.fx.auto = on;
    this.g.fx.next = this.db.now() + 15000;
    await this.save(true);
    this.onChange();
  }

  /** the teacher takes a student out (they left class...): their jobs come off the bar, they don't
   *  count for the house or the road, a hand-off partner gets a regular job instead, and their page
   *  sends them back */
  async kick(u: string) {
    const g = this.g;
    if (g.state === "done" || g.kicked?.[u]) return;
    g.kicked = { ...(g.kicked ?? {}), [u]: true };
    const p = g.pairs[u];
    if (p) { delete g.pairs[p.to]; delete g.pairs[u]; }
    delete g.jail[u];
    delete g.jailProg[u];
    delete g.safe[u];
    if (g.leader === u) g.leader = this.present().find((x) => !g.safe[x]) ?? "";
    this.say(`🚪 ${this.nm(u)} was taken out of the game.`, false);
    this.count();
    await this.save(true);
    this.onChange();
  }

  /** the teacher frees everyone in jail */
  async freeAll() {
    if (!Object.keys(this.g.jail).length) return;
    this.g.jail = {};
    this.g.jailProg = {};
    this.say("🔓 Your teacher opened the jail.");
    await this.save(true);
    this.onChange();
  }
}
