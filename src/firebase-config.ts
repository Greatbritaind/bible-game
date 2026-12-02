// The class-session (multiplayer) server: a free Firebase project ("road-to-jerusalem").
// These values only say which project to use; the database rules (firebase-rules.json) are what
// protect it. Players sign in anonymously: no names, emails or passwords are collected.
export const firebaseConfig = {
  apiKey: "AIzaSyB5bXa7gTKmR1cQSodBpMhG9WxHHicJ6ZY",
  authDomain: "road-to-jerusalem.firebaseapp.com",
  databaseURL: "https://road-to-jerusalem-default-rtdb.firebaseio.com",
  projectId: "road-to-jerusalem",
  storageBucket: "road-to-jerusalem.firebasestorage.app",
  messagingSenderId: "1008887862628",
  appId: "1:1008887862628:web:ffcef53a5c6e18b266d671",
};

type FirebaseConfig = typeof firebaseConfig;
const period = (n: number, apiKey: string, sender: string, appId: string): FirebaseConfig => ({
  apiKey, authDomain: `rtj-period-${n}.firebaseapp.com`, databaseURL: `https://rtj-period-${n}-default-rtdb.firebaseio.com`,
  projectId: `rtj-period-${n}`, storageBucket: `rtj-period-${n}.firebasestorage.app`, messagingSenderId: sender, appId,
});
/** Each class hour has its own free project, so one class's open tabs never use up another class's
 *  100 connections. The class code's first digit is the hour; any other first digit uses the
 *  original project (testing, or a class outside these hours). */
export const HOURS: { hour: number; label: string; subject: string; cfg: FirebaseConfig }[] = [
  { hour: 1, label: "1st hour", subject: "New Testament", cfg: period(1, "AIzaSyBjerEwvGw3KAsbNokK_VcQH8vucx9rit8", "358775250754", "1:358775250754:web:5a6a9aa0d42962ac9ff2db") },
  { hour: 2, label: "2nd hour", subject: "Old Testament", cfg: period(2, "AIzaSyDnDrlGFHT5y6anQotSSJZPgXCwxobvkj8", "505175821546", "1:505175821546:web:282c9f42bba84d26b11b93") },
  { hour: 3, label: "3rd hour", subject: "Old Testament", cfg: period(3, "AIzaSyAjL0pVCLlpon43p-ak9p2ePCHeo4jclgs", "584732336962", "1:584732336962:web:78874cf7cbc020f236dedb") },
  { hour: 5, label: "5th hour", subject: "Theology", cfg: period(4, "AIzaSyCCSpmKVCezScISO-oK5lvtKzvOD_Qi-_k", "158099067078", "1:158099067078:web:8caf5072dff6a1b95507c7") },
  { hour: 6, label: "6th hour", subject: "New Testament", cfg: period(5, "AIzaSyBTyQvBjAh-KMg4cBMszPdHXd1XPJf4L34", "791446227455", "1:791446227455:web:528404c31f1d3586d2bfca") },
  { hour: 7, label: "7th hour", subject: "Theology", cfg: period(6, "AIzaSyDKwnkCn552IurGxAl6j32NcQ-clZBCK6U", "497386088024", "1:497386088024:web:fa49aab72d20d1f7988c2d") },
];
/** The project for a class code (by its first digit) */
export function configFor(code: string): FirebaseConfig {
  return HOURS.find((h) => String(h.hour) === String(code)[0])?.cfg ?? firebaseConfig;
}

/** How long a class session lasts after the teacher starts it (same as the password relock). */
export const SESSION_MS = 3 * 60 * 60 * 1000;
