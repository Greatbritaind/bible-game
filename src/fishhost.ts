// Fishers of Men: the teacher's page keeps the clock and works out the leaderboard and class stats
// from what each student's page saves (see fish.ts). Each student runs their own fishing.
import { every } from "./ticker";
import type { GCQuestion as GCQ } from "./mp";
import type { HostDB } from "./wolfhost";
import { FISH_MAP, SPOTS, spotOf, type FishActs, type FishGame, type FishOpts, type FishRow } from "./fish";

export class FishHost {
  g: FishGame;
  acts: Record<string, FishActs> = {};
  private stops: (() => void)[] = [];
  private timer: () => void = () => {};
  private sent = "";
  private lastWrite = 0;
  onChange: () => void = () => {};

  constructor(private db: HostDB, private code: string, qs: GCQ[], opts: FishOpts) {
    const now = db.now();
    this.g = {
      id: now.toString(36), state: "play", map: FISH_MAP, qs, opts, start: now, ends: opts.min > 0 ? now + opts.min * 60000 : 0,
      board: [], stats: { asked: 0, right: 0, caught: 0, rare: null }, missed: [], top: [],
    };
  }
  /** the teacher's page was reopened during a game: carry on with it */
  static resume(db: HostDB, code: string, saved: FishGame): FishHost {
    const h = new FishHost(db, code, saved.qs, saved.opts);
    const { k: _k, t: _t, dur: _d, ...g } = saved as FishGame & { k?: string; t?: number; dur?: number };
    h.g = { ...h.g, ...g };
    return h;
  }
  private base = () => `sessions/${this.code}`;
  private write = () => this.db.set(`${this.base()}/events/fish`, { k: "fish", t: this.db.now(), dur: 3 * 3600000, ...this.g }).catch((e) => console.error("fish", e));

  async start() {
    this.stops.push(this.db.on(`${this.base()}/answers/fa_${this.g.id}`, (v) => {
      this.acts = (v ?? {}) as Record<string, FishActs>;
      this.onChange();
    }));
    this.timer = every(() => void this.tick(), 1000);
    await this.write();
  }
  stop() { this.stops.forEach((f) => f()); this.stops = []; this.timer(); }

  nm = (u: string) => String(this.acts[u]?.n ?? "?");
  /** the teacher takes a student out of the game: off the board, and their page sends them back */
  async kick(u: string) {
    if (this.g.state === "done" || this.g.kicked?.[u]) return;
    this.g.kicked = { ...(this.g.kicked ?? {}), [u]: true };
    this.work();
    await this.write();
    this.onChange();
  }

  /** the leaderboard and class stats from everyone's saved games */
  private work() {
    const rows: FishRow[] = [];
    let asked = 0, right = 0, caught = 0;
    let rare: FishGame["stats"]["rare"] = null;
    const missedBy: Record<number, number> = {};
    for (const [u, a] of Object.entries(this.acts)) {
      if (!a || typeof a !== "object" || this.g.kicked?.[u]) continue;
      const spot = Math.max(0, SPOTS.findIndex((s) => s.map === Number(a.spot)));
      const best = a.best && typeof a.best === "object" ? a.best : null;
      rows.push({ u, n: String(a.n ?? "?").slice(0, 20), e: Number(a.earned) || 0, spot, best: best ? String(best.id) : "" });
      asked += Number(a.q) || 0;
      right += Number(a.r) || 0;
      caught += Number(a.caught) || 0;
      if (best && (!rare || Number(best.p) > rare.price)) rare = { n: String(a.n ?? "?").slice(0, 20), mon: String(best.id), price: Number(best.p) || 0 };
      for (const [qi, w] of Object.entries(a.miss ?? {})) missedBy[Number(qi)] = (missedBy[Number(qi)] ?? 0) + (Number(w) || 0);
    }
    rows.sort((a, b) => b.e - a.e || a.n.localeCompare(b.n));
    this.g.board = rows;
    this.g.stats = { asked, right, caught, rare };
    this.g.missed = Object.entries(missedBy).filter(([qi]) => this.g.qs[Number(qi)]).sort((a, b) => b[1] - a[1]).slice(0, 3)
      .map(([qi, w]) => ({ q: this.g.qs[Number(qi)].q, w }));
  }

  private async tick() {
    const now = this.db.now();
    if (this.g.state === "play" && this.g.ends && now >= this.g.ends) { await this.end(); return; }
    this.work();
    // (written when something changed, at most every 2 seconds)
    const key = JSON.stringify([this.g.board, this.g.stats, this.g.missed]);
    if (key !== this.sent && now - this.lastWrite >= 2000) {
      this.sent = key;
      this.lastWrite = now;
      await this.write();
    }
    this.onChange();
  }

  async end() {
    if (this.g.state === "done") return;
    this.work();
    this.g.state = "done";
    this.g.top = this.g.board.filter((r) => r.e > 0).slice(0, 3).map((r) => r.u);
    this.g.ends = this.db.now();
    await this.write();
    this.onChange();
  }

  /** the teacher clicked the timer: one more minute */
  async addMinute() {
    if (this.g.state !== "play" || !this.g.ends) return false;
    this.g.ends = Math.max(this.g.ends, this.db.now()) + 60000;
    await this.write();
    this.onChange();
    return true;
  }

  /** for the teacher's list */
  where = (u: string) => spotOf(Number(this.acts[u]?.spot)).name;
}
