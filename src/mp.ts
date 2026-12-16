// Class sessions (multiplayer), the page side. The teacher starts a session on host.html and gets a
// 4-digit code; students type it in ☰ → Class. While joined:
//  - the game thread sends where the player is ("map|x|y|dir|graphic|name|place"); this file shares
//    it and writes the classmates on the same map into shared memory (see ruby/multiplayer.rb);
//  - teacher announcements show on the page; teacher events (gifts, bonus time, rare swarms, Bible
//    questions), emotes and trade steps go to the game through the "class inbox" (JSON lines).
// Classmates are only pictures: nothing about their games changes ours, except a trade both agree to.
//
// Trades are fair: each side's Pokémon goes into an escrow record first, and neither game can read
// the other's Pokémon until both are in (firebase-rules.json enforces this on the server).
import { CTL, MP_CAPACITY, MPI_CAPACITY, type SharedBuffers } from "./shared";

export interface Other { id: string; n: string; x: number; y: number; d: number; s: string; e?: number; es?: number; t?: number; wk?: number }
type Json = Record<string, unknown>;
import { MEET_MAP, WOLF_MAPS, spawnFor, type WolfGame, type WolfActs } from "./wolves";
import { DEFAULT_OPTS, FISH_MAPS, type FishActs, type FishGame } from "./fish";
import { DEFAULT_OPTS as EGYPT_OPTS, EGYPT_TOWN, type EgyptActs, type EgyptGame } from "./egypt";

/** The little database API both servers provide. */
export interface DB {
  uid: string;
  /** signed in with a school Google account: their name from Google ("" if not) */
  google?: string;
  get(path: string): Promise<unknown>;
  set(path: string, v: unknown): Promise<void>;
  update(path: string, v: Json): Promise<void>;
  remove(path: string): Promise<void>;
  /** Sets the value only if the current one passes the test (atomic on the server). */
  swapIf(path: string, ok: (cur: unknown) => boolean, v: unknown): Promise<boolean>;
  onValue(path: string, cb: (v: unknown) => void): () => void;
  removeOnDisconnect(path: string): void;
  keepOnDisconnect(path: string): void;
  now(): number;
  stamp(): unknown; // server time when written
  newKey(path: string): string;
  /** Keep the connection open (in a class) or let it go (no class). A tab in the background for a
   *  minute also lets it go: the free plan only allows 100 connections at once, and tabs stay open
   *  in a student's next class. */
  setOnline(on: boolean): void;
  /** Called when the connection comes back after being dropped. */
  onReconnect(cb: () => void): void;
}

async function firebaseDB(code: string): Promise<DB> {
  const [{ initializeApp, getApps }, auth, db, cfg] = await Promise.all([
    import("firebase/app"),
    import("firebase/auth"),
    import("firebase/database"),
    import("./firebase-config"),
  ]);
// A failed WebSocket (a crowded server, a Wi-Fi blip) makes Firebase remember it and use long
  // polling from then on, which school networks block, so the page never connects. Always use WebSockets.
  try { localStorage.removeItem("firebase:previous_websocket_failure"); } catch { /* ignore */ }
  db.forceWebSockets();
  const conf = cfg.configFor(code);
  const app = getApps().find((x) => x.name === conf.projectId) ?? initializeApp(conf, conf.projectId);
  // a student who signed in with their school Google account (signin.html) stays signed in: use that;
  // everyone else gets an anonymous id for this Chromebook
  const a = auth.getAuth(app);
  await a.authStateReady();
  const cred = a.currentUser && !a.currentUser.isAnonymous ? { user: a.currentUser } : await auth.signInAnonymously(a);
  const google = cred.user.isAnonymous ? "" : String(cred.user.displayName ?? cred.user.email?.split("@")[0] ?? "").trim().slice(0, 20);
  const d = db.getDatabase(app);
  let skew = 0;
  db.onValue(db.ref(d, ".info/serverTimeOffset"), (s) => (skew = Number(s.val()) || 0));
  const r = (p: string) => db.ref(d, p);
  // online only while wanted (in a class) and the tab isn't sitting in the background
  let wanted = true, away = false, online = true, awayTimer = 0;
  const apply = () => {
    const want = wanted && !away;
    if (want === online) return;
    online = want;
    if (want) db.goOnline(d); else db.goOffline(d);
  };
  document.addEventListener("visibilitychange", () => {
    clearTimeout(awayTimer);
    if (document.hidden) awayTimer = window.setTimeout(() => { away = true; apply(); }, 60000);
    else { away = false; apply(); }
  });
  // "remove when I disconnect" is used up by each disconnect: set it again on every reconnect
  const onDrop = new Set<string>();
  const reconnects: (() => void)[] = [];
  let dropped = false;
  db.onValue(db.ref(d, ".info/connected"), (s) => {
    if (s.val() !== true) { dropped = true; return; }
    for (const p of onDrop) void db.onDisconnect(r(p)).remove();
    if (dropped) { dropped = false; reconnects.forEach((cb) => cb()); }
  });
  return {
    uid: cred.user.uid,
    google,
    // (db.get gives up with "Client is offline" when the connection is slow to come up; a one-time
    // listener waits for it instead)
    get: (p) => new Promise((res, rej) => {
      const off = db.onValue(r(p), (s) => { off(); res(s.val()); }, (e) => rej(e), { onlyOnce: true });
    }),
    set: (p, v) => db.set(r(p), v),
    update: (p, v) => db.update(r(p), v),
    remove: (p) => db.remove(r(p)),
    swapIf: async (p, ok, v) => {
      const res = await db.runTransaction(r(p), (cur) => (ok(cur) ? v : undefined));
      return res.committed;
    },
    onValue: (p, cb) => db.onValue(r(p), (s) => cb(s.val())),
    removeOnDisconnect: (p) => { onDrop.add(p); void db.onDisconnect(r(p)).remove(); },
    keepOnDisconnect: (p) => { onDrop.delete(p); void db.onDisconnect(r(p)).cancel(); },
    now: () => Date.now() + skew,
    stamp: () => db.serverTimestamp(),
    newKey: (p) => db.push(r(p)).key!,
    setOnline: (on) => { wanted = on; apply(); },
    onReconnect: (cb) => { reconnects.push(cb); },
  };
}

/** Test-only database: tabs of one browser share a copy through a BroadcastChannel (?debug&mptest). */
function localDB(): DB {
  const uid = "u" + Math.random().toString(36).slice(2, 9);
  const ch = new BroadcastChannel("rtj-mp-db");
  let root: Json = {};
  const subs = new Set<{ path: string; cb: (v: unknown) => void; last: string }>();
  const parts = (p: string) => p.split("/").filter(Boolean);
  const read = (p: string) => parts(p).reduce<unknown>((o, k) => (o && typeof o === "object" ? (o as Json)[k] : undefined), root);
  const write = (p: string, v: unknown) => {
    const ks = parts(p);
    let o = root;
    for (const k of ks.slice(0, -1)) o = (o[k] && typeof o[k] === "object" ? o[k] : (o[k] = {})) as Json;
    if (v === null || v === undefined) delete o[ks[ks.length - 1]];
    else o[ks[ks.length - 1]] = JSON.parse(JSON.stringify(v));
  };
  const fire = () => {
    for (const s of subs) {
      const v = read(s.path) ?? null;
      const j = JSON.stringify(v);
      if (j !== s.last) { s.last = j; s.cb(v); }
    }
  };
  const apply = (p: string, v: unknown, local: boolean) => {
    write(p, v);
    if (local) ch.postMessage({ p, v });
    fire();
  };
  ch.onmessage = (e) => {
    const m = e.data;
    if (m.hello) ch.postMessage({ snapshot: root });
    else if (m.snapshot) { if (!Object.keys(root).length) { root = m.snapshot; fire(); } }
    else apply(m.p, m.v, false);
  };
  ch.postMessage({ hello: true });
  (window as unknown as { __mpdb: unknown }).__mpdb = { set: (p: string, v: unknown) => apply(p, v, true), read };
  window.addEventListener("beforeunload", () => {
    for (const p of gone) ch.postMessage({ p, v: null });
  });
  const gone = new Set<string>();
  return {
    uid,
    get: async (p) => read(p) ?? null,
    set: async (p, v) => apply(p, v, true),
    update: async (p, v) => { for (const [k, x] of Object.entries(v)) apply(p + "/" + k, x, true); },
    remove: async (p) => apply(p, null, true),
    swapIf: async (p, ok, v) => { if (!ok(read(p) ?? null)) return false; apply(p, v, true); return true; },
    onValue: (p, cb) => { const s = { path: p, cb, last: "\u0000" }; subs.add(s); queueMicrotask(fire); return () => subs.delete(s); },
    removeOnDisconnect: (p) => gone.add(p),
    keepOnDisconnect: (p) => gone.delete(p),
    now: () => Date.now(),
    stamp: () => Date.now(),
    newKey: () => "t" + Date.now().toString(36) + Math.random().toString(36).slice(2, 6),
    setOnline: () => {},
    onReconnect: () => {},
  };
}

const sharedDB = new Map<string, Promise<DB>>();
/** One database connection per page and class hour (the code's first digit picks the project),
 *  shared by the start-screen lobby and the class session. */
export function connectDB(test: boolean, code: string): Promise<DB> {
  const key = test ? "test" : String(code)[0] ?? "";
  let p = sharedDB.get(key);
  if (!p) {
    p = test ? Promise.resolve(localDB()) : firebaseDB(code);
    sharedDB.set(key, p);
    p.catch(() => sharedDB.delete(key));
  }
  return p;
}

const STALE_MS = 2 * 60 * 1000; // ignore anyone who hasn't been heard from in 2 minutes
export interface Announcement { text: string; save: boolean }

// Game Corner quiz rounds. The teacher writes the round to events/gc and the leaderboard to
// events/gcb (fixed keys, updated in place); each student writes their score to answers/gc_<round>/<uid>.
export interface GCQuestion { q: string; c: string[]; a: number }
/** classic: everyone for themselves; feed: the whole class feeds 5,000 together; boats: two teams */
export type GCMode = "classic" | "feed" | "boats";
export interface GCRound {
  id: string; state: "live" | "done"; title: string; qs: GCQuestion[]; start: number; ends: number;
  mode: GCMode;
  /** feed: people fed per right answer (the teacher's page sets it from the class size) */
  per: number;
  goal: number;
  /** boats: uid -> team 0 or 1 (late arrivals: see teamOf) */
  teams: Record<string, number>;
}
export interface GCBoard {
  id: string; top: { n: string; pts: number }[]; ranks: Record<string, number>; count: number;
  /** feed: people fed so far */
  total: number;
  /** boats: each boat's catch */
  teamTotals: [number, number];
  /** boats: a storm slowing one boat until a time */
  storm: { team: number; until: number } | null;
}
export interface GCScore { n: string; pts: number; r: number; w: number; qs: Record<string, [number, number]>; team?: number; storms?: number }
export const BOAT_NAMES = ["Peter & Andrew's boat", "James & John's boat"];
/** a student's boat: what the teacher's page assigned, or (joined later) by their id */
export function teamOf(r: GCRound, uid: string): number {
  if (r.teams[uid] === 0 || r.teams[uid] === 1) return r.teams[uid];
  let h = 0;
  for (const ch of uid) h = (h * 31 + ch.charCodeAt(0)) | 0;
  return Math.abs(h) % 2;
}

/** Four Corners: the teacher's question; students walk to a corner of the Game Corner. */
export interface Corners {
  id: string;
  /** when the next question comes by itself (0: the teacher paused it) */
  next: number;
  /** right answers so far, per student */
  scores: Record<string, number>;
  state: "lobby" | "ask" | "result" | "done";
  qn: number;
  q: string;
  c: string[];
  a: number;
  ends: number;
  /** still in (null: everyone) */
  alive: Record<string, boolean> | null;
  right: string[];
  winners: string[];
  winnerNames: string[];
}

export class ClassPlay {
  private ctl: Int32Array;
  private buf: Uint16Array;
  private ibuf: Uint16Array;
  private db: DB | null = null;
  private connecting: Promise<DB> | null = null;
  private code = "";
  /** the map the player is on (-1: not shared yet) */
  map = -1;
  private last: Omit<Other, "id"> | null = null;
  private pendingMove = 0;
  private count = 0;
  private stops: (() => void)[] = [];
  private stopMap: (() => void) | null = null;
  private stopInbox: (() => void) | null = null;
  private beat = 0;
  private joinedAt = 0;
  private emoteSeq = 0;
  // class inbox for the game: messages stay until the game says it handled them
  private inbox: { id: number; line: string }[] = [];
  private nextMsg = 1;
  private pushedEvents = new Set<string>();
  private seenAnnounce = "";
  private tradeWatch = new Map<string, () => void>();
  private profile: { b: number; dx: number; lv: number; tt: string; tm: string } | null = null;
  onChange: () => void = () => {};
  /** the class join went through (the start screen's code) */
  onJoinedOnce: () => void = () => {};
  onEnded: () => void = () => {};
  onAnnounce: (a: Announcement) => void = () => {};
  /** The teacher pressed Pause everyone (true) or Resume (false). */
  onPause: (on: boolean) => void = () => {};
  /** the teacher's "Everyone to their seat" (the id of the one this student followed) */
  private sitId = "";
  private parchOpen = true;
  private paused = false;
  /** the teacher released the class (null: not heard yet) */
  private free: boolean | null = null;
  gcRound: GCRound | null = null;
  gcBoard: GCBoard | null = null;
  onGC: () => void = () => {};
  onGCOpen: () => void = () => {};
  /** the outfit the player is saving for (from the game, when a parchment opens) */
  gcGoal: { name: string; price: number; have: number } | null = null;
  onGCSolo: () => void = () => this.gcClosed(false, { won: 0, played: false });

  constructor(shared: SharedBuffers, private test: boolean) {
    this.ctl = new Int32Array(shared.control);
    this.buf = new Uint16Array(shared.mp);
    this.ibuf = new Uint16Array(shared.mpi);
  }

  /** the teacher's "Watch as a student" (?watch=CODE): invisible, never counted */
  watching = false;
  /** watching: who to follow ("" = look around freely), and where everyone is */
  watchUid = "";
  watchAll: Record<string, { m: number; x: number; y: number; n: string }> = {};
  onWatch: () => void = () => {};
  private watchSent = "";
  /** start following a student (or "" to look around) */
  follow(uid: string) { this.watchUid = uid; this.watchSent = ""; this.sendWatch(); this.onWatch(); }
  private sendWatch() {
    const t = this.watchUid ? this.watchAll[this.watchUid] : null;
    const key = t ? `${this.watchUid}|${t.m}|${t.x}|${t.y}` : "free";
    if (key === this.watchSent) return;
    this.watchSent = key;
    this.send(t ? { k: "watch", uid: this.watchUid, map: t.m, x: t.x, y: t.y } : { k: "watch", uid: "" });
  }
  private watchStart(db: DB, code: string) {
    // everyone's spot on every map, and their names
    let names: Record<string, string> = {};
    let maps: Record<string, Record<string, { x?: number; y?: number; t?: number }>> = {};
    const work = () => {
      const all: typeof this.watchAll = {};
      for (const [m, list] of Object.entries(maps)) for (const [u, p] of Object.entries(list ?? {})) {
        if (!p || typeof p.x !== "number" || !names[u]) continue;
        all[u] = { m: Number(m), x: Number(p.x), y: Number(p.y), n: names[u] };
      }
      this.watchAll = all;
      // (someone changing maps is missing for a moment: keep following them)
      if (this.watchUid && !all[this.watchUid] && !names[this.watchUid]) this.watchUid = "";
      this.sendWatch();
      this.onWatch();
    };
    this.stops.push(db.onValue(`sessions/${code}/who`, (v) => {
      names = {};
      for (const [u, w] of Object.entries((v ?? {}) as Record<string, { n?: string }>)) names[u] = String(w?.n ?? "?");
      work();
    }));
    this.stops.push(db.onValue(`sessions/${code}/maps`, (v) => { maps = (v ?? {}) as typeof maps; work(); }));
  }

  // ---- Save backups (saves/<uid>/a and b, taking turns, plus info): every save in class goes up,
  // at most once a minute. The teacher's page can send one back to a new Chromebook (events/restore).
  private backupSlot: "a" | "b" | "" = "";
  private backupAt = 0;
  private backupLater = 0;
  private backupData: Uint8Array | null = null;
  onRestore: (data: Uint8Array) => void = () => {};
  private restoredId = (() => { try { return localStorage.getItem("restoredId") ?? ""; } catch { return ""; } })();
  backup(data: Uint8Array) {
    if (this.watching || !this.code || !this.db) return;
    this.backupData = data;
    const wait = this.backupAt + 60000 - Date.now();
    if (wait > 0) { if (!this.backupLater) this.backupLater = window.setTimeout(() => { this.backupLater = 0; if (this.backupData) this.backup(this.backupData); }, wait); return; }
    void this.sendBackup();
  }
  private async sendBackup() {
    const db = this.db, data = this.backupData;
    if (!db || !data) return;
    this.backupData = null;
    this.backupAt = Date.now();
    try {
      if (!this.backupSlot) {
        const info = (await db.get(`saves/${db.uid}/info`)) as { slot?: string } | null;
        this.backupSlot = info?.slot === "a" ? "a" : "b";
      }
      const slot = this.backupSlot === "a" ? "b" : "a";   // (the other one: the last good copy stays)
      let bin = "";
      for (let i = 0; i < data.length; i += 0x8000) bin += String.fromCharCode(...data.subarray(i, i + 0x8000));
      const n = (this.realName || this.last?.n || "Player").slice(0, 20);
      const at = Date.now();
      await db.set(`saves/${db.uid}/${slot}`, { n, at, d: btoa(bin) });
      await db.set(`saves/${db.uid}/info`, { n, at, slot });
      this.backupSlot = slot;
    } catch (e) { console.warn("class: save backup", e); }
  }
  /** signed in with Google: a newer copy of their game in the class's Firebase (from another
   * Chromebook) than the one on this computer? (when this computer last saved: localStorage saveAt) */
  onCloudNewer: (at: number, take: () => void) => void = () => {};
  private async cloudCheck(db: DB) {
    if (!db.google || this.watching) return;
    try {
      const info = (await db.get(`saves/${db.uid}/info`)) as { at?: number; slot?: string } | null;
      const here = Number((() => { try { return localStorage.getItem("saveAt") ?? "0"; } catch { return "0"; } })());
      if (!info?.at || info.at <= here + 120000) return;
      const slot = info.slot === "b" ? "b" : "a";
      this.onCloudNewer(info.at, () => void this.restoreCheck({ id: `own${info.at}`, to: db.uid, from: db.uid, slot }));
    } catch (e) { console.warn("class: cloud check", e); }
  }
  private async restoreCheck(r: Json | null) {
    const db = this.db;
    if (!db || !r || r.to !== db.uid || !r.id || String(r.id) === this.restoredId) return;
    this.restoredId = String(r.id);
    try { localStorage.setItem("restoredId", this.restoredId); } catch { /* ignore */ }
    try {
      const v = (await db.get(`saves/${String(r.from)}/${r.slot === "b" ? "b" : "a"}`)) as { d?: string } | null;
      if (!v?.d) return;
      const bin = atob(v.d);
      this.onRestore(Uint8Array.from(bin, (c) => c.charCodeAt(0)));
    } catch (e) { console.warn("class: restore", e); }
  }

  /** the real name the teacher picked for this student ("" if none) */
  realName = "";
  get joined() { return !!this.code; }
  get classCode() { return this.code; }
  get here() { return this.count; }
  get uid() { return this.db?.uid ?? ""; }
  get myName() { return this.last?.n ?? "Player"; }
  now() { return this.db ? this.db.now() : Date.now(); }

  private dbKey = "";
  private connect(code = this.code): Promise<DB> {
    const key = this.test ? "test" : String(code)[0] ?? "";
    if (key !== this.dbKey) { this.db?.setOnline(false); this.db = null; this.connecting = null; this.dbKey = key; }
    if (this.db) return Promise.resolve(this.db);
    this.connecting ??= connectDB(this.test, code).then((real) => {
      // the teacher watching: reads everything, writes nothing (no one sees them, nothing counts)
      const d: DB = !this.watching ? real : {
        ...real,
        set: async () => {}, update: async () => {}, remove: async () => {}, swapIf: async () => false,
        removeOnDisconnect: () => {}, keepOnDisconnect: () => {},
      };
      this.db = d;
      // back from the background: put this player back on the map (the server took them off)
      d.onReconnect(() => { if (this.code && this.lastState) { this.map = -1; this.gameState(this.lastState); } });
      this.watchInbox();
      return d;
    });
    this.connecting.catch(() => (this.connecting = null));
    return this.connecting;
  }

  async join(code: string): Promise<"ok" | "nocode" | "error"> {
    code = code.replace(/\D/g, "");
    if (code.length !== 4) return "nocode";
    let db: DB;
    try {
      db = await this.connect(code);
    } catch (e) {
      console.warn("class: could not connect", e);
      return "error";
    }
    if (this.test && code === "0000") return "nocode";
    db.setOnline(true);
    try {
      const exp = Number(this.test ? db.now() + 3600000 : await db.get(`sessions/${code}/expires`));
      if (!(exp > db.now())) return "nocode";
    } catch (e) {
      console.warn("class: join failed", e);
      return "error";
    }
    this.code = code;
    this.map = -1;
    this.last = null;
    this.joinedAt = db.now();
    const s = `sessions/${code}`;
    db.removeOnDisconnect(`${s}/who/${db.uid}`);
    if (this.watching) this.watchStart(db, code);
    void this.cloudCheck(db);
    this.stops.push(
      db.onValue(`${s}/expires`, (v) => {
        if (this.test && !v) return; // test sessions have no end time unless a test sets one
        const exp = Number(v);
        if (!v || !(exp > db.now())) { this.leave(); this.onEnded(); }
      }),
      db.onValue(`${s}/announce`, (v) => this.announce(v as Json | null)),
      db.onValue(`${s}/events`, (v) => this.events((v ?? {}) as Record<string, Json>)),
    );
    this.beat = window.setInterval(() => {
      if (this.map >= 0) void db.update(`${s}/maps/${this.map}/${db.uid}`, { t: db.stamp() }).catch(() => {});
    }, 30000);
    Atomics.store(this.ctl, CTL.MP_ON, 1);
    try { localStorage.setItem("classCode", JSON.stringify({ code, at: Date.now() })); } catch { /* private window */ }
    this.onChange();
    this.onJoinedOnce();
    return "ok";
  }

  leave() {
    const db = this.db;
    clearInterval(this.beat);
    this.stops.forEach((f) => f());
    this.stops = [];
    this.stopMap?.();
    this.stopMap = null;
    if (db && this.code) {
      const s = `sessions/${this.code}`;
      if (this.map >= 0) { db.keepOnDisconnect(`${s}/maps/${this.map}/${db.uid}`); void db.remove(`${s}/maps/${this.map}/${db.uid}`).catch(() => {}); }
      db.keepOnDisconnect(`${s}/who/${db.uid}`);
      void db.remove(`${s}/who/${db.uid}`).catch(() => {});
    }
    this.code = "";
    this.map = -1;
    this.count = 0;
    this.free = null;
    if (this.paused) { this.paused = false; this.onPause(false); }
    Atomics.store(this.ctl, CTL.MP_ON, 0);
    this.write([]);
    try { localStorage.removeItem("classCode"); } catch { /* private window */ }
    this.onChange();
    // out of the class: let the connection go (after the removals above reach the server)
    if (db) window.setTimeout(() => { if (!this.code) db.setOnline(false); }, 3000);
  }

  /** The code from last time, if the player joined a class in the last 3 hours (reloads rejoin). */
  savedCode(): string {
    try {
      const v = JSON.parse(localStorage.getItem("classCode") ?? "null");
      if (v && Date.now() - v.at < 3 * 60 * 60 * 1000) return String(v.code);
    } catch { /* ignore */ }
    return "";
  }

  // ---------------------------------------------------------------- where everyone is
  /** From the game thread: "map|x|y|dir|graphic|name|place" */
  private lastState = "";
  gameState(state: string) {
    const db = this.db;
    this.lastState = state;
    if (!this.code || !db) return;
    const [m, x, y, d, s, n, place] = state.split("|");
    const map = Number(m);
    const me = { n: this.disguised() || this.gameName || this.realName || (n ?? ""), x: Number(x), y: Number(y), d: Number(d), s: s ?? "" };
    const base = `sessions/${this.code}`;
    if (map !== this.map) {
      if (this.map >= 0) { db.keepOnDisconnect(`${base}/maps/${this.map}/${db.uid}`); void db.remove(`${base}/maps/${this.map}/${db.uid}`).catch(() => {}); }
      this.map = map;
      const path = `${base}/maps/${map}/${db.uid}`;
      db.removeOnDisconnect(path);
      void db.set(path, { ...me, t: db.stamp() }).catch((e) => console.warn("class: could not share position", e));
      void db.update(`${base}/who/${db.uid}`, { n: this.realName || (n ?? ""), g: db.google ? 1 : 0, p: place ?? "", t: db.stamp(), ...(this.profile ?? {}) }).catch(() => {});
      this.stopMap?.();
      this.stopMap = db.onValue(`${base}/maps/${map}`, (v) => {
        const all = (v ?? {}) as Record<string, Omit<Other, "id">>;
        const now = db.now();
        this.checkFx(all as unknown as Record<string, Json>, db.uid, now);
        this.write(Object.entries(all)
          .filter(([id, o]) => id !== db.uid && o && typeof o.x === "number" && (!o.t || now - o.t < STALE_MS))
          .map(([id, o]) => ({ id, ...o })));
      });
      this.last = me;
      return;
    }
    this.last = me;
    if (!this.pendingMove) {
      this.pendingMove = window.setTimeout(() => {
        this.pendingMove = 0;
        if (this.last && this.code && this.map >= 0) {
          const l = this.last;
          void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { x: l.x, y: l.y, d: l.d, s: l.s }).catch(() => {});
        }
      }, 120);
    }
  }

  /** Classmates on this map, one per line: uid|name|x|y|dir|emoteSeq|emote|graphic|work (0-100, Wolves long jobs) */
  private rawOthers: Other[] = [];
  private write(others: Other[]) {
    this.rawOthers = others;
    // Wolves Among the Sheep: sleeping students are ghosts, only other ghosts see them walk
    const w = this.wolves;
    if (w && w.state !== "done" && !w.asleep[this.uid]) others = others.filter((o) => !w.asleep[o.id] && !w.fakes?.[o.id]);
    this.others = others;
    const clean = (v: unknown) => String(v ?? "").replace(/[|\n\r]/g, " ");
    const text = others.slice(0, 40)
      .map((o) => [o.id, clean(o.n).slice(0, 16), o.x | 0, o.y | 0, o.d | 0, (o.es ?? 0) | 0, (o.e ?? 0) | 0, clean(o.s).slice(0, 64), Math.max(0, Math.min(100, Number(o.wk) | 0))].join("|"))
      .join("\n");
    const n = Math.min(text.length, MP_CAPACITY);
    for (let i = 0; i < n; i++) this.buf[i] = text.charCodeAt(i);
    Atomics.store(this.ctl, CTL.MP_LEN, n);
    Atomics.add(this.ctl, CTL.MP_SEQ, 1);
    if (others.length !== this.count) {
      this.count = others.length;
      this.onChange();
    }
  }

  // ---------------------------------------------------------------- emotes
  emote(e: number) {
    const db = this.db;
    if (!db || !this.code || this.map < 0) return;
    this.emoteSeq++;
    void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { e, es: this.emoteSeq }).catch(() => {});
    this.send({ k: "emote", e });
  }

  // ---------------------------------------------------------------- the class inbox
  private send(msg: Json) {
    this.inbox.push({ id: this.nextMsg, line: JSON.stringify({ id: this.nextMsg, ...msg }) });
    this.nextMsg++;
    this.flushInbox();
  }

  private flushInbox() {
    let text = this.inbox.map((m) => m.line).join("\n");
    if (text.length > MPI_CAPACITY) text = text.slice(0, MPI_CAPACITY);
    for (let i = 0; i < text.length; i++) this.ibuf[i] = text.charCodeAt(i);
    Atomics.store(this.ctl, CTL.MPI_LEN, text.length);
    Atomics.add(this.ctl, CTL.MPI_SEQ, 1);
  }

  // ---------------------------------------------------------------- teacher announcements and events
  private announce(a: Json | null) {
    if (!a || !this.db) return;
    const id = String(a.id ?? "");
    if (!id || id === this.seenAnnounce) return;
    this.seenAnnounce = id;
    if (Number(a.t) < this.joinedAt - 60000) return; // old news from before you joined
    this.onAnnounce({ text: String(a.text ?? "").slice(0, 300), save: !!a.save });
    if (a.save) Atomics.store(this.ctl, CTL.SAVE_NOW, 1);
  }

  private events(all: Record<string, Json>) {
    const db = this.db;
    if (!db) return;
    this.gameCorner(all.gc ?? null, all.gcb ?? null);
    this.cornersState(all.corners ?? null);
    this.wolvesState(all.wolves ?? null);
    this.fishState(all.fish ?? null);
    this.egyptParse(all.egypt ?? null);
    void this.restoreCheck((all.restore ?? null) as Json | null);
    // the teacher's real name for this student (picked on the teacher's page): used everywhere
    const rn = String(((all.names?.list ?? {}) as Record<string, Json>)[db.uid] ?? db.google ?? "").slice(0, 20);
    if (rn !== this.realName) {
      this.realName = rn;
      if (this.lastState) { this.map = -1; this.gameState(this.lastState); }   // (shows it right away)
    }
    // the teacher's question sets, for practicing at the parchments
    const sl = all.sets?.list;
    const setsKey = JSON.stringify(sl ?? null);
    const setsChanged = setsKey !== this.setsKey;
    this.setsKey = setsKey;
    this.practiceSets = Array.isArray(sl) ? (sl as Json[]).map((x) => ({
      title: String(x.title ?? "Questions").slice(0, 60),
      qs: (Array.isArray(x.qs) ? x.qs as Json[] : []).map((q) => ({ q: String(q.q ?? ""), c: Array.isArray(q.c) ? q.c.map(String).slice(0, 4) : [], a: Number(q.a) | 0 }))
        .filter((q) => q.q && q.c.length >= 2 && q.a >= 0 && q.a < q.c.length),
    })).filter((x) => x.qs.length) : [];
    if (setsChanged) this.onSets();
    const paused = !!all.pause?.on;
    if (paused !== this.paused) { this.paused = paused; this.onPause(paused); }
    // "Everyone to their seat" (each student gets their own seat) and the parchments switch
    const sit = all.sit as Json | undefined;
    if (sit && sit.id) {
      const on = !!sit.on;
      if (on && this.sitId !== String(sit.id)) {
        this.sitId = String(sit.id);
        const seats = (sit.seats ?? {}) as Record<string, number>;
        let seat = Number(seats[db.uid]);
        if (!Number.isFinite(seat)) { seat = 0; for (const ch of db.uid) seat = (seat * 31 + ch.charCodeAt(0)) % 997; }
        this.send({ k: "sit", on: true, seat });
      } else if (!on && this.sitId) {
        this.sitId = "";
        this.send({ k: "sit", on: false });
      }
    }
    const parchOpen = (all.parch as Json | undefined)?.open !== false;
    if (parchOpen !== this.parchOpen) { this.parchOpen = parchOpen; this.send({ k: "parch", open: parchOpen }); }
    // until the teacher releases the class, everyone waits in the Game Corner (ruby: hold / free)
    const free = !!all.free;
    // Joining (or rejoining after a reload) always starts in the Game Corner; if the class is already
    // let go, the door is open right away and takes them back to where their save was.
    if (this.free === null) {
      this.free = free;
      this.send({ k: "hold", free });   // one message: the game keeps only the latest hold/free
    } else if (free !== this.free) { this.free = free; this.send({ k: free ? "free" : "hold" }); }
    // A class game is on (a quiz round, the boat race, Feed the 5,000, Four Corners): anyone who
    // joined after the teacher's "send everyone" (or missed it) goes to the Game Corner too. Once
    // per game; the game skips it if they're already there.
    const r = this.gcRound;
    // (Four Corners has its own room: see cornersState)
    const go = r && r.state === "live" && !(r.ends && r.ends < db.now()) ? `go:${r.id}` : "";
    if (go && !this.pushedEvents.has(go)) {
      this.pushedEvents.add(go);
      this.send({ k: "gc_go", ev: go, rem: 0 });
    }
    for (const [id, ev] of Object.entries(all)) {
      if (id === "gc" || id === "gcb" || id === "free" || id === "pause" || id === "sit" || id === "parch" || id === "corners" || id === "wolves" || id === "fish" || id === "egypt" || id === "sets" || id === "names" || id === "restore") continue; // class state, handled above
      if (this.pushedEvents.has(id) || !ev) continue;
      this.pushedEvents.add(id);
      // sent to some students only (the teacher's "Send…" next to a name): not me
      if (ev.who && typeof ev.who === "object" && !Object.values(ev.who as Json).map(String).includes(this.uid)) continue;
      const rem = Number(ev.t) + Number(ev.dur ?? 0) - db.now();
      const k = String(ev.k);
      if (k !== "gift" && !(rem > 0)) continue; // timed events that already ended
      this.send({ ...ev, k, ev: id, rem: Math.max(0, rem | 0) });
    }
  }

  // ---------------------------------------------------------------- Game Corner
  private gameCorner(gc: Json | null, gcb: Json | null) {
    const round: GCRound | null = gc && Array.isArray(gc.qs) && gc.qs.length ? {
      id: String(gc.id ?? ""),
      state: gc.state === "done" ? "done" : "live",
      title: String(gc.title ?? "").slice(0, 80),
      qs: (gc.qs as Json[]).map((q) => ({ q: String(q.q ?? ""), c: Array.isArray(q.c) ? q.c.map(String).slice(0, 4) : [], a: Number(q.a) | 0 }))
        .filter((q) => q.q && q.c.length >= 2 && q.a >= 0 && q.a < q.c.length),
      start: Number(gc.start) || 0,
      ends: Number(gc.ends) || 0,
      mode: gc.mode === "feed" || gc.mode === "boats" ? gc.mode : "classic",
      per: Number(gc.per) || 10,
      goal: Number(gc.goal) || 5000,
      teams: (gc.teams && typeof gc.teams === "object" ? gc.teams : {}) as Record<string, number>,
    } : null;
    const board: GCBoard | null = gcb ? {
      id: String(gcb.id ?? ""),
      top: Array.isArray(gcb.top) ? (gcb.top as Json[]).map((t) => ({ n: String(t.n ?? ""), pts: Number(t.pts) | 0 })) : [],
      ranks: (gcb.ranks && typeof gcb.ranks === "object" ? gcb.ranks : {}) as Record<string, number>,
      count: Number(gcb.count) | 0,
      total: Number(gcb.total) || 0,
      teamTotals: Array.isArray(gcb.teamTotals) ? [Number(gcb.teamTotals[0]) || 0, Number(gcb.teamTotals[1]) || 0] : [0, 0],
      storm: gcb.storm && typeof gcb.storm === "object" ? { team: Number((gcb.storm as Json).team) | 0, until: Number((gcb.storm as Json).until) || 0 } : null,
    } : null;
    const changed = JSON.stringify([round, board]) !== JSON.stringify([this.gcRound, this.gcBoard]);
    this.gcRound = round && round.qs.length ? round : null;
    this.gcBoard = board;
    if (changed) this.onGC();
  }

  // ---------------------------------------------------------------- Four Corners
  corners: Corners | null = null;
  /** the teacher's question sets (during a class session) */
  practiceSets: { title: string; qs: GCQuestion[] }[] = [];
  private setsKey = "";
  /** the teacher's sets arrived or changed (the page then sends this student's progress) */
  onSets: () => void = () => {};
  onCorners: () => void = () => {};
  private cornersShown = "";
  private cornersState(v: Json | null) {
    const c: Corners | null = v && v.id ? {
      id: String(v.id),
      state: (["lobby", "ask", "result", "done"].includes(String(v.state)) ? v.state : "lobby") as Corners["state"],
      qn: Number(v.qn) | 0,
      q: String(v.q ?? "").slice(0, 200),
      c: Array.isArray(v.c) ? (v.c as unknown[]).map(String).slice(0, 4) : [],
      a: Number(v.a) | 0,
      ends: Number(v.ends) || 0,
      next: Number(v.next) || 0,
      scores: v.scores && typeof v.scores === "object" ? v.scores as Record<string, number> : {},
      alive: v.alive && typeof v.alive === "object" ? v.alive as Record<string, boolean> : null,
      right: Array.isArray(v.right) ? (v.right as unknown[]).map(String) : [],
      winners: Array.isArray(v.winners) ? (v.winners as unknown[]).map(String) : [],
      winnerNames: Array.isArray(v.winnerNames) ? (v.winnerNames as unknown[]).map((x) => String(x).slice(0, 20)) : [],
    } : null;
    const key = JSON.stringify(c);
    if (key === this.cornersShown) return;
    this.cornersShown = key;
    this.corners = c;
    // the game moves everyone to the Four Corners room, and back to the Game Corner a little after
    // it's over (so they can read the "game over" box first)
    if (c && c.state !== "done") {
      clearTimeout(this.fcBackTimer);
      this.fcBackTimer = 0;
      if (this.fcIn !== c.id) { this.fcIn = c.id; this.send({ k: "fc_go" }); }
    } else if (this.fcIn && !this.fcBackTimer) {
      this.fcBackTimer = window.setTimeout(() => {
        this.fcBackTimer = 0;
        if (this.corners && this.corners.state !== "done") return;
        this.fcIn = "";
        this.send({ k: "fc_back" });
      }, c ? 9000 : 1000);
    }
    // the game draws the colored corners on the Game Corner floor while a question is up
    this.send({ k: "zones", on: !!c && c.state === "ask", n: c ? c.c.length : 0 });
    this.onCorners();
  }
  private fcIn = "";
  private fcBackTimer = 0;

  // ---- Four Corners power-ups: a student puts { to, k, n, t } in their own spot on the map
  // (maps/<map>/<uid>/fx); the student it's aimed at sees it in the map listener.
  private fxSeq = 0;
  private fxSeen: Record<string, number> = {};
  private others: Other[] = [];
  /** a power-up aimed at me: (kind, who sent it) */
  onFx: (kind: string, from: string) => void = () => {};
  /** Classmates on my map right now */
  peers(): { id: string; n: string }[] {
    return this.others.map((o) => ({ id: o.id, n: String(o.n || "Player") }));
  }
  sendFx(to: string, kind: string) {
    const db = this.db;
    if (!db || !this.code || this.map < 0) return;
    this.fxSeq++;
    void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { fx: { to, k: kind, n: Date.now() * 10 + (this.fxSeq % 10), t: db.stamp() } }).catch(() => {});
  }
  /** slow or freeze the player in the game for a few seconds */
  applyFx(kind: string, secs: number) {
    this.send({ k: "fx", kind, s: secs });
  }
  private checkFx(all: Record<string, Json>, me: string, now: number) {
    for (const [id, o] of Object.entries(all)) {
      const fx = o?.fx as Json | undefined;
      if (id === me || !fx || fx.to !== me) continue;
      const n = Number(fx.n) || 0;
      if (this.fxSeen[id] === n) continue;
      const first = !(id in this.fxSeen);
      this.fxSeen[id] = n;
      if (first && !(Number(fx.t) && now - Number(fx.t) < 8000)) continue;   // an old one from before I got here
      this.onFx(String(fx.k), String(o.n || "Someone"));
    }
  }

  // ---------------------------------------------------------------- Wolves Among the Sheep
  /** Sheep's clothing: classmates see this name instead of mine for a while */
  private disguise = { n: "", until: 0, timer: 0 };
  private disguised = () => (this.disguise.until > Date.now() ? this.disguise.n : "");
  disguiseAs(name: string, ms: number) {
    const db = this.db;
    clearTimeout(this.disguise.timer);
    this.disguise = { n: name.slice(0, 16), until: Date.now() + ms, timer: 0 };
    const real = () => this.gameName || (this.lastState.split("|")[5] ?? this.myName);
    const put = (nm: string) => { if (db && this.code && this.map >= 0) void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { n: nm }).catch(() => {}); };
    put(this.disguise.n);
    this.disguise.timer = window.setTimeout(() => { this.disguise.until = 0; put(real()); }, ms);
  }
  /** the night on the wolves map: how far I can see (tiles; 0: no dark) and running shoes */
  wolfLook(light: number, shoes: boolean, flickerMs = 0, outMs = 0, outLight = 0) { this.send({ k: "wolf_light", r: light, shoes, flick: flickerMs, out: outMs, outr: outLight }); }
  /** Wolves long jobs: how far along my job is (0: not working), shown over my head */
  private workSent = -1;
  setWork(pct: number) {
    const v = Math.max(0, Math.min(100, Math.round(pct)));
    const db = this.db;
    if (v === this.workSent || !db || !this.code || this.map < 0) return;
    this.workSent = v;
    void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { wk: v || null }).catch(() => {});
  }
  /** where I am: "map,x,y" */
  spot() { const [m, x, y] = this.lastState.split("|"); return `${m},${x},${y}`; }
  /** the locker (looks collected from packs, kept in the save file) */
  onLocker: (m: { skins: string[]; coins: number; res: string }) => void = () => {};
  lockerGet() { this.send({ k: "locker_get" }); }
  /** Characters in the pause menu (class games): the locker card (closes with gcClosed) */
  onLockerOpen: () => void = () => this.gcClosed(false);
  packBuy(price: number, got: string[], refund: number) { this.send({ k: "pack_buy", price, got, refund }); }
  /** Wolves: the work spots to mark with a ❗ (station names) */
  wolfMarks(list: string[]) { this.send({ k: "wolf_marks", list }); }
  /** how I look in Wolves (a character picture from the game; "" = my own) */
  wolfSkin(s: string) { this.send({ k: "wolf_skin", s }); }
  /** the name I picked for a class game (Wolves): shown over my head instead of my save's name */
  private gameName = "";
  setGameName(name: string) {
    if (name === this.gameName) return;
    this.gameName = name.slice(0, 16);
    const db = this.db;
    if (db && this.code && this.map >= 0 && !this.disguised()) {
      void db.update(`sessions/${this.code}/maps/${this.map}/${db.uid}`, { n: this.gameName || (this.lastState.split("|")[5] ?? this.myName) }).catch(() => {});
    }
  }
  private wolfStuckTimer = 0;
  wolves: WolfGame | null = null;
  onWolves: () => void = () => {};
  /** the game asks for a task question at a station (the card closes with gcClosed) */
  onWolfTask: (station: string) => void = () => {};
  /** what's in front in the Bet Midrash (for its prompt box: roomprompt.ts) */
  onGcNear: (what: string) => void = () => {};
  /** what the action button would do here on the wolves map (for the prompt box) */
  wolfNear = "";
  onWolfNear: () => void = () => {};
  /** the teacher is moving everyone: every card on the page closes (each module adds its own) */
  closers: (() => void)[] = [];
  /** action button facing a classmate (uid) or a sleeping classmate (body: true) */
  onWolfAct: (target: string, body: boolean) => void = () => {};
  onWolfAlarm: () => void = () => {};
  /** the market tent on the wolves map (the card closes with gcClosed) */
  onWolfShop: () => void = () => {};
  /** I was just scattered (the game has knocked me over): the scary picture */
  onWolfScared: () => void = () => {};
  /** my pounce (the game hops and shakes) */
  wolfPounce() { this.send({ k: "wolf_pounce" }); }
  private wolfIn = "";
  private wolfBackTimer = 0;
  private wolfSent = "";
  private wolfSpread = "";
  private wolfMet = false;
  private wolfRaw: Json | null = null;
  private wolfStartTimer = 0;
  /** the lobby screen for Fishers / Four Corners (charpick.ts) is up: they can't walk yet */
  lobbyFreeze(on: boolean) { this.send({ k: "lobby_freeze", on }); }
  /** the big "pick your name and character" screen is up (Wolves lobby): they can't walk yet */
  private wolfLobby = false;
  setWolfLobby(on: boolean) {
    if (on === this.wolfLobby) return;
    this.wolfLobby = on;
    this.send({ k: "wolf_freeze", on });
    this.wolfSent = "";   // (the next update works the freeze out again)
  }
  private wolvesState(v: Json | null) {
    this.wolfRaw = v;
    // taken out by the teacher: this page leaves the game (back to the Bet Midrash)
    const kicked = (v?.kicked && typeof v.kicked === "object" ? v.kicked : {}) as Record<string, boolean>;
    if (v && kicked[this.uid]) v = null;
    const w: WolfGame | null = v && v.id ? {
      id: String(v.id),
      state: (["join", "play", "meeting", "vote", "result", "done"].includes(String(v.state)) ? v.state : "join") as WolfGame["state"],
      map: Number(v.map) | 0,
      qs: (Array.isArray(v.qs) ? v.qs as Json[] : []).map((q) => ({ q: String(q.q ?? ""), c: Array.isArray(q.c) ? q.c.map(String).slice(0, 4) : [], a: Number(q.a) | 0 }))
        .filter((q) => q.q && q.c.length >= 2 && q.a >= 0 && q.a < q.c.length),
      sealed: (v.sealed && typeof v.sealed === "object" ? v.sealed : {}) as Record<string, string>,
      names: (v.names && typeof v.names === "object" ? v.names : {}) as Record<string, string>,
      taken: (v.taken && typeof v.taken === "object" ? v.taken : {}) as Record<string, string>,
      asleep: { ...Object.fromEntries(Object.keys(kicked).map((u) => [u, { n: "", m: 0, x: 0, y: 0, s: "", body: false }])), ...(v.asleep && typeof v.asleep === "object" ? v.asleep : {}) } as WolfGame["asleep"],
      kicked,
      fakes: (v.fakes && typeof v.fakes === "object" ? v.fakes : {}) as NonNullable<WolfGame["fakes"]>,
      snares: (v.snares && typeof v.snares === "object" ? v.snares : {}) as NonNullable<WolfGame["snares"]>,
      stuck: (v.stuck && typeof v.stuck === "object" ? v.stuck : {}) as NonNullable<WolfGame["stuck"]>,
      tasksDone: Number(v.tasksDone) | 0,
      tasksGoal: Number(v.tasksGoal) | 0,
      ends: Number(v.ends) || 0,
      meeting: v.meeting && typeof v.meeting === "object" ? v.meeting as WolfGame["meeting"] : null,
      result: v.result && typeof v.result === "object" ? v.result as WolfGame["result"] : null,
      winner: v.winner === "sheep" || v.winner === "wolves" ? v.winner : "",
      wolves: Array.isArray(v.wolves) ? (v.wolves as unknown[]).map(String) : [],
      calm: Number(v.calm) || 0,
      starts: Number(v.starts) || 0,
      meetOk: Number(v.meetOk) || 0,
      ending: v.ending === true,
      maze: v.maze && typeof v.maze === "object" ? Object.fromEntries(Object.entries(v.maze as Json).map(([k, x]) => [k, String(x)])) : {},
      dark: v.dark && typeof v.dark === "object" ? { id: String((v.dark as Json).id ?? ""), at: Number((v.dark as Json).at) || 0, until: Number((v.dark as Json).until) || 0 } : null,
    } : null;
    const hideWas = JSON.stringify([Object.keys(this.wolves?.asleep ?? {}), Object.keys(this.wolves?.fakes ?? {})]);
    this.wolves = w;
    if (JSON.stringify([Object.keys(w?.asleep ?? {}), Object.keys(w?.fakes ?? {})]) !== hideWas) this.write(this.rawOthers);   // hide (or show) the sleeping ones
    // the game: go to the map, sleep, gather for meetings, back to the Game Corner after
    if (w && w.state !== "done" && w.map > 0) {
      clearTimeout(this.wolfBackTimer);
      this.wolfBackTimer = 0;
      if (this.wolfIn !== w.id) { this.wolfIn = w.id; this.wolfSent = ""; this.send({ k: "wolf_go", map: w.map, maps: WOLF_MAPS.includes(w.map) ? WOLF_MAPS : [w.map], meet: WOLF_MAPS.includes(w.map) ? MEET_MAP : w.map }); }
      const me = w.asleep[this.uid];
      const bodies = [...Object.entries(w.asleep).filter(([id, z]) => z.body && id !== this.uid), ...Object.entries(w.fakes ?? {}).filter(([id]) => id !== this.uid)]
        .map(([id, z]) => ({ uid: id, n: z.n, m: Number(z.m) || w.map, x: z.x, y: z.y, s: z.s }));
      // the join step is a lobby (walk around); then everyone is spread out and waits for the countdown
      const counting = w.state === "play" && this.now() < w.starts;
      const frozen = counting || w.state === "meeting" || w.state === "vote" || w.state === "result" || this.wolfLobby || !!w.fakes?.[this.uid] || (w.stuck?.[this.uid] ?? 0) > this.now();
      // stuck in a snare: free again when it runs out (even if nothing else changes by then)
      const stuckFor = (w.stuck?.[this.uid] ?? 0) - this.now();
      if (stuckFor > 0) { clearTimeout(this.wolfStuckTimer); this.wolfStuckTimer = window.setTimeout(() => this.wolvesState(this.wolfRaw), stuckFor + 50); }
      if (counting) {
        clearTimeout(this.wolfStartTimer);
        this.wolfStartTimer = window.setTimeout(() => this.wolvesState(this.wolfRaw), w.starts - this.now() + 50);
      }
      if (w.state !== "join" && w.sealed[this.uid] && this.wolfSpread !== w.id) {
        this.wolfSpread = w.id;
        const [x, y] = spawnFor(w.id, Object.keys(w.sealed), this.uid);
        this.send({ k: "wolf_scatter", x, y });
      }
      // (sent out by a vote: only once play goes on, so a vote that ends the game makes no ghost)
      const sleeping = me && (me.body || w.state === "play") ? 1 : 0;
      const key = JSON.stringify([sleeping, bodies, frozen, w.state === "meeting" ? w.meeting?.id : "", w.maze]);
      if (key !== this.wolfSent) {
        const was = this.wolfSent ? JSON.parse(this.wolfSent) : [0, [], false, ""];
        this.wolfSent = key;
        if (sleeping && !was[0]) this.send({ k: "wolf_sleep", body: me!.body, last: !!w.ending });
        if (JSON.stringify(w.maze) !== JSON.stringify(was[4])) this.send({ k: "wolf_maze", spots: w.maze ?? {} });
        this.send({ k: "wolf_bodies", list: bodies });
        this.send({ k: "wolf_freeze", on: frozen });
        if (w.state === "meeting" && w.meeting && was[3] !== w.meeting.id) {
          const seats = Object.keys(w.sealed).sort();
          this.send({ k: "wolf_meet", i: Math.max(0, seats.indexOf(this.uid)), of: seats.length });
          this.wolfMet = true;
        }
        // after the vote: everyone back where they were
        if (w.state === "play" && this.wolfMet) { this.wolfMet = false; this.send({ k: "wolf_unmeet" }); }
      }
    } else if (this.wolfIn && !this.wolfBackTimer) {
      if (w?.state === "done") this.send({ k: "wolf_over" });
      this.wolfBackTimer = window.setTimeout(() => {
        this.wolfBackTimer = 0;
        if (this.wolves && this.wolves.state !== "done") return;
        this.wolfIn = "";
        this.wolfSent = "";
        this.wolfLobby = false;
        this.send({ k: "wolf_freeze", on: false });
        this.send({ k: "wolf_bodies", list: [] });
        this.send({ k: "wolf_back" });
      }, w ? 12000 : 1000);
    }
    this.onWolves();
  }
  // ---------------------------------------------------------------- Escape to Egypt (egypt.ts)
  egypt: EgyptGame | null = null;
  onEgypt: () => void = () => {};
  /** the action button at a job ("Task: <job>" on the map) / the jail gate (cards close with gcClosed) */
  onEgyptTask: (station: string) => void = () => this.gcClosed(false);
  onEgyptJail: () => void = () => this.gcClosed(false);
  /** a soldier just saw me (the game shows the "!") */
  onEgyptCaught: (family: boolean) => void = () => {};
  /** the pebble button on the page (the same as the D key) */
  egyptThrow() { this.send({ k: "egypt_throw" }); }
  /** a pebble thrown (the D key) landed there */
  onEgyptPebble: (x: number, y: number) => void = () => {};
  /** the action button facing a classmate (a hand-off; the card closes with gcClosed) */
  onEgyptMeet: (target: string) => void = () => this.gcClosed(false);
  /** a short note from the game (a shut door...): shown as a toast, never a message box */
  onEgyptSay: (text: string) => void = () => {};
  /** what the action button would do here (for the prompt box) */
  egyptNear = "";
  onEgyptNear: () => void = () => {};
  private egyptIn = "";
  private egyptBackTimer = 0;
  /** on the Bethlehem maps (this page's part of the game is on) */
  egyptOn = () => !!this.egyptIn;
  private egyptParse(v: Json | null) {
    if (v && v.kicked && typeof v.kicked === "object" && (v.kicked as Json)[this.uid]) v = null;   // (taken out by the teacher)
    const o = (v?.opts ?? {}) as Json;
    const obj = <T>(x: unknown) => (x && typeof x === "object" ? x : {}) as T;
    const e: EgyptGame | null = v && v.id ? {
      id: String(v.id),
      state: (["join", "jobs", "gather", "escape", "done"].includes(String(v.state)) ? v.state : "join") as EgyptGame["state"],
      qs: (Array.isArray(v.qs) ? v.qs as Json[] : []).map((q) => ({ q: String(q.q ?? ""), c: Array.isArray(q.c) ? q.c.map(String).slice(0, 4) : [], a: Number(q.a) | 0 }))
        .filter((q) => q.q && q.c.length >= 2 && q.a >= 0 && q.a < q.c.length),
      opts: {
        min: Number(o.min) || EGYPT_OPTS.min, each: Math.max(1, Math.min(8, Number(o.each) || EGYPT_OPTS.each)), level: String(o.level ?? EGYPT_OPTS.level),
        penalty: Math.max(0, Number(o.penalty ?? EGYPT_OPTS.penalty)), chaos: o.chaos !== false, rain: o.rain === true, breakout: Number(o.breakout) || undefined, coins: Math.max(0, Math.min(5, Number(o.coins ?? EGYPT_OPTS.coins))), wait: Math.max(0, Math.min(10, Number(o.wait ?? EGYPT_OPTS.wait))),
      },
      starts: Number(v.starts) || 0,
      ends: Number(v.ends) || 0,
      names: obj<Record<string, string>>(v.names),
      looks: obj<Record<string, string>>(v.looks),
      jail: obj<Record<string, number>>(v.jail),
      jailProg: obj<Record<string, number>>(v.jailProg),
      back: obj<Record<string, number>>(v.back),
      safe: obj<Record<string, boolean>>(v.safe),
      leader: String(v.leader ?? ""),
      house: Number(v.house) | 0,
      pairs: obj<EgyptGame["pairs"]>(v.pairs),
      kicked: obj<Record<string, boolean>>(v.kicked),
      fx: { speed: 1, sprint: 0, search: 0, cloud: 0, extra: false, auto: false, last: null, ...obj<Partial<EgyptGame["fx"]>>(v.fx) },
      noise: v.noise && typeof v.noise === "object" ? { id: Number((v.noise as Json).id) || 0, x: Number((v.noise as Json).x) | 0, y: Number((v.noise as Json).y) | 0 } : null,
      progress: Number(v.progress) || 0,
      pace: v.pace && typeof v.pace === "object" ? { at: Number((v.pace as Json).at) || 0, steps: Number((v.pace as Json).steps) || 0, rate: Number((v.pace as Json).rate) || 0 } : null,
      points: Number(v.points) || 0,
      jobsDone: Number(v.jobsDone) | 0,
      jobsGoal: Number(v.jobsGoal) | 0,
      inHouse: Number(v.inHouse) | 0,
      here: Number(v.here) | 0,
      caught: Number(v.caught) | 0,
      winner: v.winner === "family" || v.winner === "time" ? v.winner : "",
      news: Array.isArray(v.news) ? (v.news as unknown[]).filter(Array.isArray).map((x) => [Number((x as unknown[])[0]) || 0, String((x as unknown[])[1] ?? "")] as [number, string]) : [],
    } : null;
    this.egypt = e;
    if (e && e.state !== "done") {
      clearTimeout(this.egyptBackTimer);
      this.egyptBackTimer = 0;
      if (this.egyptIn !== e.id) { this.egyptIn = e.id; this.send({ k: "egypt_go", map: EGYPT_TOWN, now: this.now() }); }
    } else if (this.egyptIn && !this.egyptBackTimer) {
      this.egyptBackTimer = window.setTimeout(() => {
        this.egyptBackTimer = 0;
        if (this.egypt && this.egypt.state !== "done") return;
        this.egyptIn = "";
        this.egyptSent = "";
        this.send({ k: "egypt_back" });
      }, e ? 12000 : 1000);
    }
    this.onEgypt();
  }
  /** what the game needs to know (only sent when it changes) */
  private egyptSent = "";
  egyptTell(st: Json) {
    const key = JSON.stringify(st);
    if (key === this.egyptSent) return;
    this.egyptSent = key;
    this.send({ k: "egypt_state", ...st, now: this.now() });
  }
  async egyptSave(id: string, acts: EgyptActs) {
    const db = this.db;
    if (!db || !this.code) return;
    await db.set(`sessions/${this.code}/answers/ea_${id}/${db.uid}`, acts).catch((e) => console.warn("egypt: save", e));
  }
  async egyptLoad(id: string): Promise<EgyptActs | null> {
    const db = this.db;
    if (!db || !this.code) return null;
    try { return (await db.get(`sessions/${this.code}/answers/ea_${id}/${db.uid}`)) as EgyptActs | null; } catch { return null; }
  }

  // ---------------------------------------------------------------- Fishers of Men (fish.ts)
  fish: FishGame | null = null;
  /** joined after the start with late joining off: this game isn't theirs */
  fishLate = "";
  onFish: () => void = () => {};
  /** the action button next to something (stand, market, shop, dock, water) */
  onFishUse: (what: string) => void = () => {};
  /** what the player is next to (for the prompt box) */
  fishNear = "";
  onFishNear: () => void = () => {};
  /** the rod came back in (the catch shows now) */
  onFishLanded: () => void = () => {};
  /** arrived on a fishing map (after a boat ride) */
  onFishArrive: (map: number) => void = () => {};
  private fishIn = "";
  private fishSeen: Record<string, number> = {};
  private fishBackTimer = 0;
  private fishState(v: Json | null) {
    if (v && v.kicked && typeof v.kicked === "object" && (v.kicked as Json)[this.uid]) v = null;   // (taken out by the teacher)
    const o = (v?.opts ?? {}) as Json;
    const f: FishGame | null = v && v.id ? {
      id: String(v.id),
      state: v.state === "done" ? "done" : "play",
      map: Number(v.map) | 0,
      qs: (Array.isArray(v.qs) ? v.qs as Json[] : []).map((q) => ({ q: String(q.q ?? ""), c: Array.isArray(q.c) ? q.c.map(String).slice(0, 4) : [], a: Number(q.a) | 0 }))
        .filter((q) => q.q && q.c.length >= 2 && q.a >= 0 && q.a < q.c.length),
      opts: {
        min: Number(o.min) || 0, bait: Math.max(1, Math.min(5, Number(o.bait) || DEFAULT_OPTS.bait)), wait: Math.max(0, Math.min(10, Number(o.wait ?? DEFAULT_OPTS.wait))),
        price: Number(o.price) || 1, start: Number(o.start) || 0, spots: Math.max(0, Math.min(4, Number(o.spots ?? 4))), late: o.late !== false, coins: Math.max(0, Math.min(5, Number(o.coins ?? 3))),
      },
      start: Number(v.start) || 0,
      ends: Number(v.ends) || 0,
      board: Array.isArray(v.board) ? v.board as FishGame["board"] : [],
      stats: (v.stats && typeof v.stats === "object" ? v.stats : { asked: 0, right: 0, caught: 0, rare: null }) as FishGame["stats"],
      missed: Array.isArray(v.missed) ? v.missed as FishGame["missed"] : [],
      top: Array.isArray(v.top) ? (v.top as unknown[]).map(String) : [],
    } : null;
    this.fish = f;
    if (f && !this.fishSeen[f.id]) this.fishSeen[f.id] = this.now();
    if (f && f.state === "play" && f.map > 0) {
      // late joining off: someone who first sees the game a minute after it started stays out
      const late = !f.opts.late && this.fishSeen[f.id] - f.start > 60000 && this.fishIn !== f.id;
      this.fishLate = late ? f.id : "";
      clearTimeout(this.fishBackTimer);
      this.fishBackTimer = 0;
      if (!late && this.fishIn !== f.id) { this.fishIn = f.id; this.send({ k: "fish_go", map: f.map, maps: FISH_MAPS }); }
    } else if (this.fishIn && !this.fishBackTimer) {
      this.fishBackTimer = window.setTimeout(() => {
        this.fishBackTimer = 0;
        if (this.fish && this.fish.state !== "done") return;
        this.fishIn = "";
        this.send({ k: "fish_back" });
      }, f ? 12000 : 1000);
    }
    this.onFish();
  }
  /** on the fishing maps (the page's part of the game is on) */
  fishOn = () => !!this.fishIn;
  fishTravel(map: number) { this.send({ k: "fish_travel", map }); }
  /** Auto run (from the gear shop): walk faster on the fishing maps */
  fishRun(on: boolean) { this.send({ k: "fish_run", on }); }
  /** the rod animation: wait ms before the bite, then "!" (got: something on the line) */
  fishCast(wait: number, got: boolean) { this.send({ k: "fish_cast", wait, got }); }
  /** the rod comes in (the end of the fishing animation; they can walk again) */
  fishStop() { this.send({ k: "fish_stop" }); }
  async fishSave(id: string, acts: FishActs) {
    const db = this.db;
    if (!db || !this.code) return;
    await db.set(`sessions/${this.code}/answers/fa_${id}/${db.uid}`, acts).catch((e) => console.warn("fish: save", e));
  }
  async fishLoad(id: string): Promise<FishActs | null> {
    const db = this.db;
    if (!db || !this.code) return null;
    try { return (await db.get(`sessions/${this.code}/answers/fa_${id}/${db.uid}`)) as FishActs | null; } catch { return null; }
  }

  /** this student's secret key for the game (only they and the teacher can read it) */
  async wolfKey(id: string, key: string, name: string) {
    const db = this.db;
    if (!db || !this.code) return;
    await db.set(`sessions/${this.code}/answers/wk_${id}/${db.uid}`, { ok: true, key, n: name.slice(0, 20), t: db.stamp() }).catch((e) => console.warn("wolves: key", e));
  }
  /** what this student did (tasks, scatter, report, alarm, vote): the teacher's page reads it */
  async wolfActs(id: string, acts: WolfActs) {
    const db = this.db;
    if (!db || !this.code) return;
    await db.set(`sessions/${this.code}/answers/wa_${id}/${db.uid}`, acts).catch((e) => console.warn("wolves: acts", e));
  }

  /** what this student already did in this game (after a reload) */
  async wolfActsGet(id: string): Promise<WolfActs | null> {
    const db = this.db;
    if (!db || !this.code) return null;
    try { return (await db.get(`sessions/${this.code}/answers/wa_${id}/${db.uid}`)) as WolfActs | null; } catch { return null; }
  }

  /** I'm still in this Four Corners game. */
  cornersAlive(): boolean {
    const c = this.corners;
    return !!c && (!c.alive || !!c.alive[this.uid]);
  }

  /** Coins earned outside a parchment (class games): straight into the game's coins. */
  payCoins(n: number) {
    if (n > 0) this.send({ k: "coins", n: Math.min(1000, Math.round(n)) });
  }

  /** Saves this student's score for the current round (the teacher's page reads all of them). */
  /** This student's practice progress on the class's sets, for the teacher's class report. */
  async saveProgress(report: Json) {
    const db = this.db;
    if (!db || !this.code) return;
    await db.set(`sessions/${this.code}/answers/progress/${db.uid}`, { ok: true, n: this.myName.slice(0, 20), ...report, t: db.stamp() }).catch((e) => console.warn("class: progress", e));
  }

  async gcScore(roundId: string, score: GCScore) {
    const db = this.db;
    if (!db || !this.code || !roundId) return;
    await db.set(`sessions/${this.code}/answers/gc_${roundId}/${db.uid}`, { ok: true, ...score, t: db.stamp() }).catch((e) => console.warn("class: score", e));
  }

  /** Tells the game the Game Corner card closed (back = take me back to where I was; solo: coins won). */
  gcClosed(back: boolean, solo?: { won: number; played: boolean }) {
    this.send({ k: "gc_closed", back, ...(solo ? { won: solo.won, ...(solo.played ? { played: true } : {}) } : {}) });
  }

  // ---------------------------------------------------------------- messages from the game
  async gameCommand(json: string) {
    let m: Json;
    try { m = JSON.parse(json); } catch { return; }
    const k = String(m.k);
    if (k === "gc_open") {
      const g = m.goal as Json | undefined;
      this.gcGoal = g && Number(g.price) > 0 ? { name: String(g.name ?? "").slice(0, 40), price: Number(g.price) | 0, have: Number(g.have) | 0 } : null;
      if (m.solo) this.onGCSolo();
      // in class: the teacher's round, or free practice for real coins while there isn't one
      else if (this.code) { if (this.gcRound?.state === "live") this.onGCOpen(); else this.onGCSolo(); }
      else this.gcClosed(false);
      return;
    }
    if (k === "close_cards") { for (const f of this.closers) { try { f(); } catch (e) { console.warn("close", e); } } return; }
    if (k === "wolf_task") { this.onWolfTask(String(m.station ?? "").slice(0, 60)); return; }
    if (k === "wolf_act") { this.onWolfAct(String(m.target ?? ""), !!m.body); return; }
    if (k === "wolf_alarm") { this.onWolfAlarm(); return; }
    if (k === "wolf_shop") { this.onWolfShop(); return; }
    if (k === "wolf_scared") { this.onWolfScared(); return; }
    if (k === "fish_use") { this.onFishUse(String(m.what ?? "")); return; }
    if (k === "gc_near") { this.onGcNear(String(m.what ?? "")); return; }
    if (k === "wolf_near") { this.wolfNear = String(m.what ?? ""); this.onWolfNear(); return; }
    if (k === "fish_near") { this.fishNear = String(m.what ?? ""); this.onFishNear(); return; }
    if (k === "fish_landed") { this.onFishLanded(); return; }
    if (k === "fish_arrive") { this.onFishArrive(Number(m.map) | 0); return; }
    if (k === "egypt_task") { this.onEgyptTask(String(m.station ?? "").slice(0, 60)); return; }
    if (k === "egypt_jail") { this.onEgyptJail(); return; }
    if (k === "egypt_caught") { this.onEgyptCaught(m.family === true); return; }
    if (k === "egypt_pebble") { this.onEgyptPebble(Number(m.x) | 0, Number(m.y) | 0); return; }
    if (k === "egypt_meet") { this.onEgyptMeet(String(m.target ?? "")); return; }
    if (k === "egypt_say") { this.onEgyptSay(String(m.text ?? "").slice(0, 200)); return; }
    if (k === "egypt_near") { this.egyptNear = String(m.what ?? ""); this.onEgyptNear(); return; }
    if (k === "locker_open") { this.onLockerOpen(); return; }
    if (k === "locker") {
      this.onLocker({ skins: Array.isArray(m.skins) ? (m.skins as unknown[]).map(String) : [], coins: Number(m.coins) | 0, res: String(m.res ?? "") });
      return;
    }
    if (k === "ack") {
      const upto = Number(m.id);
      this.inbox = this.inbox.filter((x) => x.id > upto);
      this.flushInbox();
      return;
    }
    let db: DB;
    try { db = await this.connect(); } catch { if (k.startsWith("trade")) this.send({ k: "trade_error", ref: m.ref, tid: m.tid }); return; }
    try {
      switch (k) {
        case "answer":
          if (this.code) await db.set(`sessions/${this.code}/answers/${m.ev}/${db.uid}`, { n: String(m.n ?? "").slice(0, 20), ok: !!m.ok, t: db.stamp() });
          break;
        case "profile": {
          // seals, Pokédex, highest level and the team summary, for the teacher and for battles
          const team = Array.isArray(m.team) ? m.team.slice(0, 6) : [];
          this.profile = { b: Number(m.b) | 0, dx: Number(m.dx) | 0, lv: Number(m.lv) | 0, tt: String(m.tt ?? "").slice(0, 40), tm: JSON.stringify(team).slice(0, 6000) };
          if (this.code && this.map >= 0) await db.update(`sessions/${this.code}/who/${db.uid}`, this.profile);
          break;
        }
        case "team_get": {
          if (!this.code) throw new Error("not in a class");
          const w = (await db.get(`sessions/${this.code}/who/${String(m.uid)}`)) as Json | null;
          let team: unknown = [];
          try { team = JSON.parse(String(w?.tm ?? "[]")); } catch { /* bad data: no team */ }
          this.send({ k: "team", ref: m.ref, team, tt: String(w?.tt ?? "") });
          break;
        }
        case "trade_ask": await this.tradeAsk(db, m); break;
        case "trade_offer": await this.tradeOffer(db, m); break;
        case "trade_confirm": await this.tradeConfirm(db, m); break;
        case "trade_decline": await this.tradeStop(db, String(m.tid), "decline"); break;
        case "trade_cancel": await this.tradeStop(db, String(m.tid), "cancel"); break;
        case "trade_check":
          // start the watcher fresh so the game hears the current state again
          this.tradeWatch.get(String(m.tid))?.();
          this.tradeWatch.delete(String(m.tid));
          this.watchTrade(db, String(m.tid), String(m.role));
          break;
        case "trade_done":
          await db.set(`trades/${m.tid}/${m.role === "a" ? "da" : "db"}`, true);
          this.tradeWatch.get(String(m.tid))?.();
          this.tradeWatch.delete(String(m.tid));
          break;
      }
    } catch (e) {
      console.warn("class:", k, e);
      if (k.startsWith("trade")) this.send({ k: "trade_error", ref: m.ref, tid: m.tid });
      if (k === "team_get") this.send({ k: "team", ref: m.ref, team: [], tt: "" });
    }
  }

  // ---------------------------------------------------------------- trades
  // trades/<tid>/meta {a, b, an, bn, st, t}: st goes ask → offered → swap, or to decline/cancel
  // trades/<tid>/oa, ob: what each side offers (shown to the other)   pa, pb: the Pokémon (escrow)
  private async tradeAsk(db: DB, m: Json) {
    if (!this.code) throw new Error("not in a class");
    const tid = db.newKey("trades");
    await db.set(`trades/${tid}`, {
      meta: { a: db.uid, b: String(m.to), an: String(m.me ?? "").slice(0, 20), bn: String(m.toName ?? "").slice(0, 20), st: "ask", t: db.stamp() },
      oa: m.offer ?? {},
    });
    await db.set(`inbox/${m.to}/${tid}`, db.stamp());
    this.send({ k: "trade_started", ref: m.ref, tid });
    this.watchTrade(db, tid, "a");
  }

  private async tradeOffer(db: DB, m: Json) {
    const tid = String(m.tid);
    await db.set(`trades/${tid}/pb`, String(m.pkmn));
    await db.set(`trades/${tid}/ob`, m.offer ?? {});
    const ok = await db.swapIf(`trades/${tid}/meta/st`, (cur) => cur === "ask", "offered");
    if (!ok) this.watchTrade(db, tid, "b"); // the asker gave up: the watcher hands the Pokémon back
    else this.watchTrade(db, tid, "b");
  }

  private async tradeConfirm(db: DB, m: Json) {
    const tid = String(m.tid);
    await db.set(`trades/${tid}/pa`, String(m.pkmn));
    await db.swapIf(`trades/${tid}/meta/st`, (cur) => cur === "offered", "swap");
  }

  private async tradeStop(db: DB, tid: string, st: "decline" | "cancel") {
    await db.swapIf(`trades/${tid}/meta/st`, (cur) => cur === "ask" || cur === "offered", st);
  }

  /** Follows one trade and tells the game every step, including the other Pokémon once both are in. */
  private watchTrade(db: DB, tid: string, role: string) {
    if (this.tradeWatch.has(tid)) return;
    let lastSt = "";
    const stop = db.onValue(`trades/${tid}/meta/st`, async (v) => {
      const st = v == null ? "gone" : String(v);
      if (st === lastSt) return;
      lastSt = st;
      try {
        if (st === "offered" && role === "a") {
          this.send({ k: "trade_state", tid, st, offer: await db.get(`trades/${tid}/ob`) });
        } else if (st === "swap") {
          const pkmn = await db.get(`trades/${tid}/${role === "a" ? "pb" : "pa"}`);
          this.send({ k: "trade_state", tid, st, pkmn: String(pkmn ?? "") });
        } else {
          this.send({ k: "trade_state", tid, st });
        }
      } catch (e) {
        console.warn("class: trade", e);
        this.send({ k: "trade_error", tid });
      }
    });
    this.tradeWatch.set(tid, stop);
  }

  /** Trade requests from classmates */
  private watchInbox() {
    const db = this.db!;
    this.stopInbox?.();
    this.stopInbox = db.onValue(`inbox/${db.uid}`, async (v) => {
      for (const tid of Object.keys((v ?? {}) as Json)) {
        void db.remove(`inbox/${db.uid}/${tid}`).catch(() => {});
        try {
          const meta = (await db.get(`trades/${tid}/meta`)) as Json | null;
          if (!meta || meta.st !== "ask" || meta.b !== db.uid) continue;
          const offer = await db.get(`trades/${tid}/oa`);
          this.send({ k: "trade_ask", tid, from: String(meta.an ?? "A classmate"), fromUid: String(meta.a ?? ""), offer });
          this.watchTrade(db, tid, "b");
        } catch (e) {
          console.warn("class: trade request", e);
        }
      }
    });
  }
}
