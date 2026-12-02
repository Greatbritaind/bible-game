// The start screen's class code check. A student types the code from the teacher's page; if that
// class is running, the game opens right away. Until the teacher releases the class (events/free),
// everyone waits in the Cana Game Corner inside the game (see ruby/multiplayer.rb: hold and free).
import { connectDB } from "./mp";

export type ClassCheck = { r: "ok"; free: boolean } | { r: "nocode" } | { r: "error" };

export async function checkClass(code: string, test: boolean): Promise<ClassCheck> {
  code = code.replace(/\D/g, "");
  if (code.length !== 4) return { r: "nocode" };
  try {
    const db = await connectDB(test);
    if (test && code === "0000") return { r: "nocode" };
    const exp = Number(await db.get(`sessions/${code}/expires`)) || (test ? db.now() + 3600000 : 0);
    if (!(exp > db.now())) return { r: "nocode" };
    const free = !!(await db.get(`sessions/${code}/events/free`));
    try { localStorage.setItem("classCode", JSON.stringify({ code, at: Date.now() })); } catch { /* private window */ }
    return { r: "ok", free };
  } catch (e) {
    console.warn("class check failed", e);
    return { r: "error" };
  }
}

/** The class code from the last 3 hours (a reload goes back in without typing it again). */
export function recentClassCode(): string {
  try {
    const v = JSON.parse(localStorage.getItem("classCode") ?? "null");
    if (v && Date.now() - v.at < 3 * 60 * 60 * 1000) return String(v.code);
  } catch { /* ignore */ }
  return "";
}
