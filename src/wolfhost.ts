// Wolves Among the Sheep: the teacher's page runs the game (see wolves.ts for the rules).
// It hands out the sealed roles, counts tasks, checks scatters, runs meetings and votes, and
// decides who wins. The database calls come in through HostDB so this can be tested on its own.
import { every } from "./ticker";
import type { GCQuestion as GCQ } from "./mp";
import { hideMazeJobs, MEET_GAP_MS, BAR_EACH, BLACKOUT_FLICKER_MS, BLACKOUT_MS, HAUNT_DARK_MS, PLAYDEAD_MS, SNARE_LIFE_MS, SNARE_STUCK_MS, COUNTDOWN_MS, HELP_MAX, QUICK_COOLDOWN_MS, SCATTER_COOLDOWN_MS, TASKS_EACH, WOLF_MAPS, cleanName, nameOk, seal, unseal, type Sleeper, type WolfActs, type WolfGame } from "./wolves";

export interface HostDB {
  set(path: string, v: unknown): Promise<void>;
  get(path: string): Promise<unknown>;
  on(path: string, cb: (v: unknown) => void): () => void;
  now(): number;
}
type Spot = { m?: number; x?: number; y?: number; s?: string; n?: string; t?: number };
export interface WolfOpts {
  map: number;
  qs: GCQ[];
  /** 0: about 1 wolf for every 7 students */
  wolves: number;
  talkS: number;
  voteS: number;
  /** students in class right now (to start as soon as everyone has arrived) */
  expected: () => number;
  name: (uid: string) => string;
}
const JOIN_MS = 60000;        // the longest the class waits for everyone to arrive and pick a name
const RESULT_MS = 9000;       // how long the vote result stays up (voted out... was a... WOLF!)
const CALM_MS = 15000;        // no scattering right after a meeting
const SPRITE = "";            // (the sleeper's picture comes from their spot on the map)

export class WolfHost {
  g: WolfGame;
  roles: Record<string, "sheep" | "wolf"> = {};
  log: string[] = [];
  /** questions each student answered right / answered */
  scores: Record<string, { r: number; n: number }> = {};
  private keys: Record<string, string> = {};
  private seen: Record<string, { tag: number; report: number; alarm: number; tasks: Set<string>; help: number; dark: number; haunt?: number; fake?: number; snare?: number; trip?: number }> = {};
  private votes: Record<string, string> = {};
  private alarmsUsed = new Map<string, number>();
  private lastScatter: Record<string, number> = {};
  /** where each student is (the village and each house are separate maps) */
  /** where each student is (the latest of all the Wolves maps) */
  spots: Record<string, Spot> = {};
  private byMap: Record<number, Record<string, Spot>> = {};
  private stops: (() => void)[] = [];
  private timer: () => void = () => {};
  private busy = false;
  /** the last scatter won it for the wolves: a few seconds for it to sink in before GAME OVER */
  private ending = false;
  onChange: () => void = () => {};

  constructor(private db: HostDB, private code: string, private o: WolfOpts) {
    this.g = {
      id: db.now().toString(36), state: "join", map: o.map, qs: o.qs, sealed: {}, names: {}, taken: {}, asleep: {},
      tasksDone: 0, tasksGoal: 0, ends: db.now() + JOIN_MS, meeting: null, result: null, winner: "", wolves: [], calm: 0, starts: 0, maze: hideMazeJobs(),
    };
  }
  /** The teacher's page was reopened in the middle of a game: pick it back up from the database
   * (the roles come back from the sealed ones and the students' keys; what everyone already did
   * counts as seen, so nothing happens twice). */
  static async resume(db: HostDB, code: string, o: WolfOpts, saved: WolfGame): Promise<WolfHost> {
    const h = new WolfHost(db, code, o);
    const { k: _k, t: _t, dur: _d, ...g } = saved as WolfGame & { k?: string; t?: number; dur?: number };
    h.g = { ...h.g, ...g, sealed: g.sealed ?? {}, names: g.names ?? {}, taken: g.taken ?? {}, asleep: g.asleep ?? {} };
    const keys = ((await db.get(`sessions/${code}/answers/wk_${h.g.id}`)) ?? {}) as Record<string, { key?: string }>;
    for (const [u, x] of Object.entries(keys)) if (x?.key) h.keys[u] = String(x.key);
    for (const [u, sealed] of Object.entries(h.g.sealed)) {
      if (!h.keys[u]) continue;
      const text = await unseal(h.keys[u], String(sealed));
      if (text === "sheep") h.roles[u] = "sheep";
      else if (text.startsWith("wolf")) h.roles[u] = "wolf";
    }
    const acts = ((await db.get(`sessions/${code}/answers/wa_${h.g.id}`)) ?? {}) as Record<string, WolfActs>;
    for (const u of Object.keys(h.roles)) {
      const a = acts[u];
      h.seen[u] = {
        tag: a?.tag?.seq ?? 0, report: a?.report?.seq ?? 0, alarm: a?.alarm?.seq ?? 0, tasks: new Set(Object.keys(a?.tasks ?? {})),
        help: a?.help ?? 0, dark: a?.blackout?.seq ?? 0, haunt: a?.haunt?.seq ?? 0, fake: a?.fake?.seq ?? 0, snare: a?.snare?.seq ?? 0, trip: a?.trip?.seq ?? 0,
      };
      if (a?.alarm?.seq) h.alarmsUsed.set(u, Number(a.alarm.seq) | 0);
      if (a?.score) h.scores[u] = { r: Number(a.score.r) | 0, n: Number(a.score.n) | 0 };
      if (h.g.state === "vote" && h.g.meeting && a?.vote?.meeting === h.g.meeting.id) h.votes[u] = String(a.vote.to);
    }
    h.say("(The teacher's page was reopened: the game picked back up.)");
    return h;
  }
  private base = () => `sessions/${this.code}`;
  private write = () => this.db.set(`${this.base()}/events/wolves`, { k: "wolves", t: this.db.now(), dur: 3 * 3600000, ...this.g }).catch((e) => console.error("wolves", e));
  private say(t: string) { this.log.unshift(t); this.log = this.log.slice(0, 30); }

  async start() {
    this.stops.push(this.db.on(`${this.base()}/answers/wk_${this.g.id}`, (v) => {
      let changed = false;
      for (const [uid, x] of Object.entries((v ?? {}) as Record<string, { key?: string; n?: string }>)) {
        if (!x?.key) continue;
        this.keys[uid] = String(x.key);
        // joined after the roles were handed out: a sheep
        if (this.g.state !== "join" && this.g.state !== "done" && !this.roles[uid]) { void this.lateSheep(uid, String(x.n ?? "")); continue; }
        // names: picked in the join step, first come first served (no two alike)
        const want = cleanName(String(x.n ?? ""));
        if (this.g.state !== "join" || !nameOk(want) || this.g.names[uid] === want) continue;
        const clash = Object.entries(this.g.names).some(([u, n]) => u !== uid && n.toLowerCase() === want.toLowerCase());
        if (clash) { if (this.g.taken[uid] !== want) { this.g.taken[uid] = want; changed = true; } }
        else { this.g.names[uid] = want; delete this.g.taken[uid]; changed = true; }
      }
      if (changed) void this.write();
      this.onChange();
    }));
    this.stops.push(this.db.on(`${this.base()}/answers/wa_${this.g.id}`, (v) => { void this.onActs((v ?? {}) as Record<string, WolfActs>); }));
    const maps = WOLF_MAPS.includes(this.o.map) ? WOLF_MAPS : [this.o.map];
    for (const m of maps) this.stops.push(this.db.on(`${this.base()}/maps/${m}`, (v) => {
      this.byMap[m] = (v ?? {}) as Record<string, Spot>;
      const all: Record<string, Spot> = {};
      for (const [mm, list] of Object.entries(this.byMap)) for (const [u, p] of Object.entries(list)) if (p && (!all[u] || (Number(p.t) || 0) >= (Number(all[u].t) || 0))) all[u] = { ...p, m: Number(mm) };
      this.spots = all;
      this.onChange();
    }));
    this.timer = every(() => void this.tick(), 500);   // (keeps time even in a background tab)
    await this.write();
  }
  stop() { this.stops.forEach((f) => f()); this.stops = []; this.timer(); }

  // ---- who's where
  here = () => Object.keys(this.spots);
  awake = (uid: string) => !!this.roles[uid] && !this.g.asleep[uid] && !this.g.kicked?.[uid];
  count(role: "sheep" | "wolf") { return Object.keys(this.roles).filter((u) => this.roles[u] === role && this.awake(u)).length; }
  private near(a: string, b: string, d: number) {
    const p = this.spots[a], q = this.spots[b];
    if (!p || !q || p.m !== q.m) return false;
    return Math.abs(Number(p.x) - Number(q.x)) + Math.abs(Number(p.y) - Number(q.y)) <= d;
  }
  private nearSpot(a: string, m: number, x: number, y: number, d: number) {
    const p = this.spots[a];
    return !!p && p.m === m && Math.abs(Number(p.x) - x) + Math.abs(Number(p.y) - y) <= d;
  }

  // ---- the clock
  private async tick() {
    if (this.busy) return;
    const now = this.db.now();
    const g = this.g;
    this.busy = true;
    try {
      // old snares go away, and the stuck get free
      for (const [k, v] of Object.entries(g.snares ?? {})) if (now >= v.until || g.state === "done") { delete g.snares![k]; await this.write(); }
      for (const [k, t] of Object.entries(g.stuck ?? {})) if (now >= t || g.state === "done") { delete g.stuck![k]; await this.write(); }
      // playing dead ends after a while, when the wolf gets up and moves, or outside of play
      for (const [u, f] of Object.entries(g.fakes ?? {})) {
        const p = this.spots[u];
        if (g.state !== "play" || now >= f.until || !this.awake(u) || (p && (Number(p.m) !== f.m || Math.abs(Number(p.x) - f.x) + Math.abs(Number(p.y) - f.y) > 1))) {
          delete g.fakes![u];
          await this.write();
        }
      }
      if (g.state === "join") {
        const ready = Object.keys(this.keys).filter((u) => this.spots[u] && this.g.names[u] && !this.g.kicked?.[u]);
        const all = ready.length >= Math.max(3, this.o.expected());
        if (ready.length >= 3 && (now >= g.ends || (all && now >= g.ends - JOIN_MS + 5000))) await this.deal(ready);
        else if (now >= g.ends + 60000 && ready.length < 3) { this.say("Not enough students joined (it needs 3 or more)."); await this.finish(""); }
      }
      // anyone who was here but not ready when the roles were handed out (no name yet, still
      // walking in...) or whose key came in later: a sheep, with jobs like everyone else
      if (g.state !== "join" && g.state !== "done") {
        for (const u of Object.keys(this.keys)) if (!this.roles[u]) await this.lateSheep(u, this.g.names[u] ?? "");
      }
      if (g.state === "join") {
        // (handled above)
      } else if (g.state === "meeting" && g.meeting && now >= g.meeting.talkEnds) {
        g.state = "vote";
        await this.write();
      } else if (g.state === "vote" && g.meeting) {
        const voters = Object.keys(this.roles).filter((u) => this.awake(u));
        if (now >= g.meeting.voteEnds || voters.every((u) => this.votes[u])) await this.tally();
      } else if (g.state === "result" && now >= g.ends) {
        if (!(await this.checkWin())) { g.state = "play"; g.result = null; g.calm = now + CALM_MS; g.meetOk = now + MEET_GAP_MS; await this.write(); }
      }
    } finally { this.busy = false; }
    this.onChange();
  }

  // ---- roles
  private async deal(players: string[]) {
    const n = players.length;
    const wolvesN = Math.max(1, Math.min(Math.floor((n - 1) / 2), this.o.wolves || Math.round(n / 6) || 1));
    const shuffled = [...players].sort(() => Math.random() - 0.5);
    const wolves = shuffled.slice(0, wolvesN);
    for (const u of players) this.roles[u] = wolves.includes(u) ? "wolf" : "sheep";
    for (const u of players) {
      if (!this.g.names[u]) this.g.names[u] = this.o.name(u);
      this.g.sealed[u] = await seal(this.keys[u], this.roles[u] === "wolf" ? `wolf|${wolves.filter((x) => x !== u).join(",")}` : "sheep");
      this.seen[u] = { tag: 0, report: 0, alarm: 0, tasks: new Set(), help: 0, dark: 0 };
    }
    this.g.tasksGoal = (n - wolvesN) * BAR_EACH;
    this.g.state = "play";
    this.g.starts = this.db.now() + COUNTDOWN_MS;
    this.g.calm = this.g.starts + CALM_MS;
    this.g.meetOk = this.g.starts + 30000;
    this.say(`Roles handed out: ${n} players, ${wolvesN} ${wolvesN > 1 ? "wolves" : "wolf"} (${wolves.map(this.nm).join(", ")}).`);
    await this.write();
  }
  nm = (u: string) => this.g.names[u] || this.o.name(u);

  /** a student who joins mid-game is a sheep (their name: the one they asked for, if it's free) */
  private async lateSheep(u: string, asked: string) {
    if (this.roles[u] || !this.keys[u] || this.g.kicked?.[u]) return;
    this.roles[u] = "sheep";
    const taken = (n: string) => Object.entries(this.g.names).some(([v, x]) => v !== u && x.toLowerCase() === n.toLowerCase());
    let n = cleanName(asked);
    if (!nameOk(n)) n = cleanName(this.o.name(u)) || "Sheep";
    for (let i = 2; taken(n); i++) n = `${cleanName(asked) || cleanName(this.o.name(u)) || "Sheep"}`.slice(0, 10) + i;
    this.g.names[u] = n;
    this.g.sealed[u] = await seal(this.keys[u], "sheep");
    this.seen[u] = { tag: 0, report: 0, alarm: 0, tasks: new Set(), help: 0, dark: 0 };
    this.g.tasksGoal += BAR_EACH;
    this.say(`🐑 ${n} joined late: a sheep.`);
    await this.write();
    this.onChange();
  }

  // ---- what the students did
  private async onActs(all: Record<string, WolfActs>) {
    const g = this.g;
    if (this.ending) return;
    let changed = false;
    let scattered = false;
    for (const [u, a] of Object.entries(all)) {
      const s = this.seen[u];
      if (a?.score) this.scores[u] = { r: Number(a.score.r) | 0, n: Number(a.score.n) | 0 };
      if (!s || !a) continue;
      // tasks (sheep only, even as ghosts; wolves' "tasks" only charge them up)
      if (this.roles[u] === "sheep") for (const st of Object.keys(a.tasks ?? {})) {
        if (s.tasks.has(st) || s.tasks.size >= TASKS_EACH) continue;
        s.tasks.add(st);
        g.tasksDone++;
        changed = true;
      }
      // helping after their own 4
      if (this.roles[u] === "sheep") {
        const h = Math.min(HELP_MAX, Number(a.help) | 0);
        if (s.tasks.size >= TASKS_EACH && h > s.help) { g.tasksDone += h - s.help; s.help = h; changed = true; }
      }
      if (g.state === "play") {
        // a scatter
        if ((a.tag?.seq ?? 0) > s.tag) {
          s.tag = a.tag.seq;
          const to = String(a.tag.to);
          const now = this.db.now();
          if (this.roles[u] === "wolf" && this.awake(u) && this.roles[to] === "sheep" && this.awake(to) && now >= g.calm
              && now - (this.lastScatter[u] ?? 0) >= (a.quick ? QUICK_COOLDOWN_MS : SCATTER_COOLDOWN_MS) - 2000 && this.near(u, to, 2)) {
            this.lastScatter[u] = now;
            const p = this.spots[to] ?? {};
            g.asleep[to] = { n: this.nm(to), m: Number(p.m) | 0, x: Number(p.x) | 0, y: Number(p.y) | 0, s: String(p.s ?? SPRITE), body: true } as Sleeper;
            this.say(`🐺 ${this.nm(u)} scattered ${this.nm(to)}.`);
            changed = true;
            scattered = true;
          }
        }
        // a Blackout (a wolf bought it at the market)
        if ((a.blackout?.seq ?? 0) > s.dark) {
          s.dark = a.blackout.seq;
          const now = this.db.now();
          if (this.roles[u] === "wolf" && this.awake(u) && !(g.dark && now < g.dark.until)) {
            g.dark = { id: now.toString(36), at: now, until: now + BLACKOUT_FLICKER_MS + BLACKOUT_MS };
            this.say(`🌑 ${this.nm(u)} turned out the lights.`);
            changed = true;
          }
        }
        // a wolf who was voted out: their right answers make the sheep's lights flicker
        if ((a.haunt?.seq ?? 0) > (s.haunt ?? 0)) {
          s.haunt = a.haunt!.seq;
          const now = this.db.now();
          if (this.roles[u] === "wolf" && !this.awake(u) && !(g.dark && now < g.dark.until)) {
            g.dark = { id: now.toString(36), at: now, until: now + BLACKOUT_FLICKER_MS + HAUNT_DARK_MS };
            this.say(`👻 ${this.nm(u)} (a ghost wolf) made the lights flicker.`);
            changed = true;
          }
        }
        // a wolf lies down to play dead (the market's 🎭): where they stand, for a while
        if ((a.fake?.seq ?? 0) > (s.fake ?? 0)) {
          s.fake = a.fake!.seq;
          const p = this.spots[u];
          if (this.roles[u] === "wolf" && this.awake(u) && p && !g.fakes?.[u]) {
            g.fakes = { ...(g.fakes ?? {}), [u]: { n: this.nm(u), m: Number(p.m) | 0, x: Number(p.x) | 0, y: Number(p.y) | 0, s: String(p.s ?? SPRITE), body: true, until: this.db.now() + PLAYDEAD_MS } };
            this.say(`🎭 ${this.nm(u)} is playing dead.`);
            changed = true;
          }
        }
        // 🪤 a wolf sets a snare at a work spot (one each: a new one replaces their old one)
        if ((a.snare?.seq ?? 0) > (s.snare ?? 0)) {
          s.snare = a.snare!.seq;
          const spot = String(a.snare!.spot ?? "").slice(0, 60);
          if (this.roles[u] === "wolf" && this.awake(u) && spot) {
            const sn = { ...(g.snares ?? {}) };
            for (const [k, v] of Object.entries(sn)) if (v.by === u) delete sn[k];
            sn[spot] = { by: u, until: this.db.now() + SNARE_LIFE_MS };
            g.snares = sn;
            this.say(`🪤 ${this.nm(u)} set a snare at ${spot}.`);
            changed = true;
          }
        }
        // ...and a sheep walks into it: stuck for a bit (everyone sees)
        if ((a.trip?.seq ?? 0) > (s.trip ?? 0)) {
          s.trip = a.trip!.seq;
          const spot = String(a.trip!.spot ?? "");
          const sn = g.snares?.[spot];
          if (sn && this.roles[u] === "sheep" && this.awake(u) && this.db.now() < sn.until) {
            delete g.snares![spot];
            g.stuck = { ...(g.stuck ?? {}), [u]: this.db.now() + SNARE_STUCK_MS };
            this.say(`🪤 ${this.nm(u)} stepped in ${this.nm(sn.by)}'s snare at ${spot}.`);
            changed = true;
          }
        }
        // found someone asleep
        if ((a.report?.seq ?? 0) > s.report) {
          s.report = a.report.seq;
          // ...a wolf playing dead: the sheep who came to report gets scattered (no meeting)
          const f = g.fakes?.[String(a.report.body)];
          if (f && this.awake(u) && this.roles[u] === "sheep" && this.nearSpot(u, f.m, f.x, f.y, 3)) {
            const wolfU = String(a.report.body);
            const p = this.spots[u] ?? {};
            g.asleep[u] = { n: this.nm(u), m: Number(p.m) | 0, x: Number(p.x) | 0, y: Number(p.y) | 0, s: String(p.s ?? SPRITE), body: true } as Sleeper;
            delete g.fakes![wolfU];
            this.lastScatter[wolfU] = this.db.now();
            this.say(`🎭 ${this.nm(wolfU)} played dead and scattered ${this.nm(u)}.`);
            changed = true;
            scattered = true;
            continue;
          }
          const b = g.asleep[String(a.report.body)];
          if (this.awake(u) && b?.body && this.nearSpot(u, b.m, b.x, b.y, 3)) { await this.meeting(`${this.nm(u)} found ${b.n} asleep!`); return; }
        }
        // the alarm
        if ((a.alarm?.seq ?? 0) > s.alarm) {
          s.alarm = a.alarm.seq;
          const used = this.alarmsUsed.get(u) ?? 0;
          if (this.awake(u) && this.db.now() >= (g.meetOk ?? 0) - 2000 && used < 1 + Math.min(3, Number(a.bells) | 0)) { this.alarmsUsed.set(u, used + 1); await this.meeting(`${this.nm(u)} rang the alarm!`); return; }
        }
      } else {
        s.tag = Math.max(s.tag, a.tag?.seq ?? 0);
        s.report = Math.max(s.report, a.report?.seq ?? 0);
        s.alarm = Math.max(s.alarm, a.alarm?.seq ?? 0);
        s.dark = Math.max(s.dark, a.blackout?.seq ?? 0);
      }
      // a vote
      if (g.state === "vote" && g.meeting && a.vote?.meeting === g.meeting.id && this.awake(u) && !this.votes[u]) this.votes[u] = String(a.vote.to);   // (the first vote counts: no changing it)
    }
    if (changed && scattered && this.count("wolf") > 0 && this.count("wolf") >= this.count("sheep")) {
      this.ending = true;
      g.ending = true;
      await this.write();
      window.setTimeout(() => void this.checkWin(), 6000);
    } else if (changed && !(await this.checkWin())) await this.write();
    this.onChange();
  }

  // ---- meetings
  async meeting(why: string) {
    const g = this.g;
    if (g.state !== "play" || this.ending) return;
    const now = this.db.now();
    g.meeting = { id: now.toString(36), why, talkEnds: now + this.o.talkS * 1000, voteEnds: now + (this.o.talkS + this.o.voteS) * 1000 };
    g.state = "meeting";
    this.votes = {};
    for (const s of Object.values(g.asleep)) s.body = false;   // everyone's seen them now
    g.dark = null;                                              // (the lights come back on)
    this.say(`📢 ${why}`);
    await this.write();
    this.onChange();
  }
  private async tally() {
    const g = this.g;
    const count: Record<string, number> = {};
    for (const [u, to] of Object.entries(this.votes)) if (this.awake(u) && (to === "skip" || this.awake(to))) count[to] = (count[to] ?? 0) + 1;
    const ranked = Object.entries(count).sort((a, b) => b[1] - a[1]);
    const top = ranked[0];
    const tie = ranked.length > 1 && ranked[1][1] === top?.[1];
    if (!top || top[0] === "skip" || tie) {
      g.result = { out: "", name: "", wolf: false, skipped: true };
      this.say(`🗳️ Nobody was sent out (${top ? (tie ? "a tie" : "most skipped") : "no votes"}).`);
    } else {
      const out = top[0];
      const p = this.spots[out] ?? {};
      g.asleep[out] = { n: this.nm(out), m: Number(p.m) | 0, x: Number(p.x) | 0, y: Number(p.y) | 0, s: String(p.s ?? ""), body: false };
      g.result = { out, name: this.nm(out), wolf: this.roles[out] === "wolf", skipped: false };
      this.say(`🗳️ ${this.nm(out)} was sent out (${top[1]} votes). ${this.roles[out] === "wolf" ? "A wolf!" : "Not a wolf."}`);
    }
    g.state = "result";
    g.ends = this.db.now() + RESULT_MS;
    await this.write();
  }

  // ---- the end
  /** the teacher takes a student out (they left class...): a sheep's unfinished share of the work
   *  comes off the bar, they can't vote or be voted for, and their page sends them back */
  async kick(u: string) {
    const g = this.g;
    if (g.state === "done" || g.kicked?.[u]) return;
    g.kicked = { ...(g.kicked ?? {}), [u]: true };
    const s = this.seen[u];
    if (this.roles[u] === "sheep" && g.tasksGoal) g.tasksGoal = Math.max(g.tasksDone, g.tasksGoal - Math.max(0, BAR_EACH - Math.min(BAR_EACH, s?.tasks.size ?? 0)));
    delete this.votes[u];
    this.say(`🚪 ${this.nm(u)} was taken out of the game.`);
    await this.write();
    if (g.state !== "join") await this.checkWin();
    this.onChange();
  }

  private async checkWin(): Promise<boolean> {
    const g = this.g;
    if (g.state === "join" || g.state === "done") return false;
    if (this.count("wolf") === 0) { this.say("🐑 Every wolf is out: the sheep win!"); await this.finish("sheep"); return true; }
    if (g.tasksGoal && g.tasksDone >= g.tasksGoal) { this.say("🐑 The tasks are done: the sheep win!"); await this.finish("sheep"); return true; }
    if (this.count("wolf") >= this.count("sheep")) { this.say("🐺 The wolves are as many as the sheep: the wolves win!"); await this.finish("wolves"); return true; }
    return false;
  }
  async finish(winner: "" | "sheep" | "wolves") {
    const g = this.g;
    g.state = "done";
    g.winner = winner;
    g.wolves = Object.keys(this.roles).filter((u) => this.roles[u] === "wolf");
    g.meeting = null;
    await this.write();
    this.timer();
    this.onChange();
  }
  /** the teacher ends it: the side that's ahead wins (most tasks done: sheep) */
  async end() {
    if (this.g.state === "done") return;
    await this.finish(this.g.state === "join" ? "" : this.g.tasksDone * 2 >= this.g.tasksGoal ? "sheep" : "wolves");
  }
}
