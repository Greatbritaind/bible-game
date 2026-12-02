// The start screen's class code check. A student types the code from the teacher's page; if that
// class is running, the game opens right away. Until the teacher releases the class (events/free),
// everyone waits in the Cana Game Corner inside the game (see ruby/multiplayer.rb: hold and free).
import { connectDB } from "./mp";

export type ClassCheck = { r: "ok"; free: boolean } | { r: "nocode" } | { r: "error"; why: string } | { r: "slow" };

/** How long the start screen waits for the class database before letting the student in anyway */
const CHECK_MS = 8000;

export async function checkClass(code: string, test: boolean): Promise<ClassCheck> {
  code = code.replace(/\D/g, "");
  if (code.length !== 4) return { r: "nocode" };
  // The database can hang without failing (a blocked or crowded connection): don't leave the
  // student stuck on "Checking the code…" forever.
  let timer = 0;
  const slow = new Promise<ClassCheck>((res) => { timer = window.setTimeout(() => res({ r: "slow" }), CHECK_MS); });
  const res = await Promise.race([check(code, test), slow]);
  window.clearTimeout(timer);
  if (res.r === "slow") {
    console.warn("class check timed out");
    try { localStorage.setItem("classCode", JSON.stringify({ code, at: Date.now() })); } catch { /* private window */ }
  }
  return res;
}

async function check(code: string, test: boolean): Promise<ClassCheck> {
  try {
    const db = await connectDB(test, code);
    if (test && code === "0000") return { r: "nocode" };
    const exp = Number(await db.get(`sessions/${code}/expires`)) || (test ? db.now() + 3600000 : 0);
    if (!(exp > db.now())) { db.setOnline(false); return { r: "nocode" }; }
    const free = !!(await db.get(`sessions/${code}/events/free`));
    try { localStorage.setItem("classCode", JSON.stringify({ code, at: Date.now() })); } catch { /* private window */ }
    return { r: "ok", free };
  } catch (e) {
    console.warn("class check failed", e);
    const err = e as { code?: string; message?: string };
    const why = String(err?.code || err?.message || e).slice(0, 80);
    // an old copy of the page asking for a file a newer version replaced: load the new version once
    if (/dynamically imported module|Importing a module script failed|Failed to fetch/i.test(why)) {
      try {
        if (!sessionStorage.getItem("reloadedForUpdate")) {
          sessionStorage.setItem("reloadedForUpdate", "1");
          location.reload();
        }
      } catch { /* ignore */ }
    }
    return { r: "error", why };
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
