// Sign in with a school Google account (when the site's access.json says "google": true).
// The sign-in itself happens on signin.html: the game page is cross-origin isolated (for the game
// thread), and Google's sign-in window can't talk back to a page like that. Both pages are on the
// same site, so the sign-in is remembered and the game page (mp.ts) picks it up.
export async function googleSignedIn(code: string): Promise<boolean> {
  try {
    const [{ initializeApp, getApps }, auth, cfg] = await Promise.all([import("firebase/app"), import("firebase/auth"), import("./firebase-config")]);
    const conf = cfg.configFor(code);
    const app = getApps().find((x) => x.name === conf.projectId) ?? initializeApp(conf, conf.projectId);
    const a = auth.getAuth(app);
    await a.authStateReady();
    return !!a.currentUser && !a.currentUser.isAnonymous;
  } catch {
    return false;
  }
}
/** the sign-in page; it comes back here after */
export const signInUrl = (code: string) => `signin.html?code=${encodeURIComponent(code)}&back=${encodeURIComponent(location.pathname.split("/").pop() || "./")}`;
