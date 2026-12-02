// The start-screen lobby: a student types the class code from the teacher's page, shows up in the
// teacher's list (with the trainer name from their save), and waits. The teacher's Start button
// writes events/start; then everyone's game opens (and joins the class session).
import { connectDB, type DB } from "./mp";

export type LobbyResult = "ok" | "nocode" | "error";

export class Lobby {
  private stops: (() => void)[] = [];
  code = "";
  started = false;
  onStart: () => void = () => {};
  onEnded: () => void = () => {};
  /** Names of everyone waiting (the teacher's list), for the lobby screen. */
  onWho: (names: string[]) => void = () => {};

  constructor(private test: boolean) {}

  async enter(code: string, name: string): Promise<LobbyResult> {
    code = code.replace(/\D/g, "");
    if (code.length !== 4) return "nocode";
    let db: DB;
    try {
      db = await connectDB(this.test);
    } catch (e) {
      console.warn("lobby: could not connect", e);
      return "error";
    }
    if (this.test && code === "0000") return "nocode";
    try {
      const exp = Number(await db.get(`sessions/${code}/expires`)) || (this.test ? db.now() + 3600000 : 0);
      if (!(exp > db.now())) return "nocode";
      const s = `sessions/${code}`;
      db.removeOnDisconnect(`${s}/who/${db.uid}`);
      await db.set(`${s}/who/${db.uid}`, { n: name, p: "Waiting to start" });
    } catch (e) {
      console.warn("lobby: join failed", e);
      return "error";
    }
    this.code = code;
    try { localStorage.setItem("classCode", JSON.stringify({ code, at: Date.now() })); } catch { /* private window */ }
    const s = `sessions/${code}`;
    this.stops.push(
      db.onValue(`${s}/events/start`, (v) => {
        if (v && !this.started) { this.started = true; this.onStart(); }
      }),
      db.onValue(`${s}/expires`, (v) => {
        if (this.test && !v) return;
        if (!v || !(Number(v) > db.now())) { this.stop(); this.onEnded(); }
      }),
      db.onValue(`${s}/who`, (v) => {
        const who = (v ?? {}) as Record<string, { n?: string }>;
        this.onWho(Object.values(who).map((w) => String(w.n ?? "")).filter(Boolean).sort((a, b) => a.localeCompare(b)));
      }),
    );
    return "ok";
  }

  /** Stop listening (the game's class session takes over, or the session ended). */
  stop() {
    this.stops.forEach((f) => f());
    this.stops = [];
  }
}

/** The class code from the last 3 hours (a reload rejoins without typing it again). */
export function recentClassCode(): string {
  try {
    const v = JSON.parse(localStorage.getItem("classCode") ?? "null");
    if (v && Date.now() - v.at < 3 * 60 * 60 * 1000) return String(v.code);
  } catch { /* ignore */ }
  return "";
}
