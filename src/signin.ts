// signin.html: sign in with a school Google account for one class hour's Firebase project, then go
// back to the game (see gsignin.ts). This page is not cross-origin isolated (coi-serviceworker skips it).
import "./signin.css";
import { initializeApp, getApps } from "firebase/app";
import { getAuth, GoogleAuthProvider, signInWithPopup } from "firebase/auth";
import { configFor } from "./firebase-config";

const q = new URLSearchParams(location.search);
const code = (q.get("code") ?? "").replace(/\D/g, "");
const back = (() => { const b = q.get("back") ?? "./"; return /^[\w.\-?=&%]*$/.test(b) ? b || "./" : "./"; })();
const $ = (id: string) => document.getElementById(id)!;
$("si-back").setAttribute("href", back);
const msg = $("si-msg");
const go = $("si-go") as HTMLButtonElement;

if (!/^\d{4}$/.test(code)) {
  msg.textContent = "Open the game and type your class code first.";
  go.hidden = true;
} else {
  const conf = configFor(code);
  const app = getApps().find((x) => x.name === conf.projectId) ?? initializeApp(conf, conf.projectId);
  const auth = getAuth(app);
  void auth.authStateReady().then(() => {
    if (auth.currentUser && !auth.currentUser.isAnonymous) {
      msg.textContent = `You're signed in as ${auth.currentUser.displayName ?? auth.currentUser.email}. Going back to the game…`;
      go.hidden = true;
      setTimeout(() => location.replace(back), 1200);
    }
  });
  go.onclick = async () => {
    go.disabled = true;
    msg.textContent = "A Google window is opening…";
    try {
      const provider = new GoogleAuthProvider();
      provider.setCustomParameters({ prompt: "select_account" });
      const r = await signInWithPopup(auth, provider);
      msg.textContent = `Welcome, ${r.user.displayName ?? r.user.email}! Going back to the game…`;
      setTimeout(() => location.replace(back), 1200);
    } catch (e) {
      const c = String((e as { code?: string }).code ?? "");
      msg.textContent = c.includes("popup-blocked") ? "The Google window was blocked. Allow pop-ups for this site, then try again."
        : c.includes("popup-closed") || c.includes("cancelled") ? "Sign-in was closed before it finished. Try again."
        : c.includes("unauthorized-domain") || c.includes("operation-not-allowed") ? "Google sign-in isn't turned on for this class yet. Tell your teacher."
        : `Sign-in didn't work (${c || (e as Error).message}). Tell your teacher.`;
      go.disabled = false;
    }
  };
}
