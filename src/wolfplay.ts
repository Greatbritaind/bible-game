import { mixAnswers } from "./mix";
// Wolves Among the Sheep (students): the role card, the task questions, scattering, meetings and
// voting. The rules and the database layout are in wolves.ts; the teacher's page runs the game.
import type { ClassPlay } from "./mp";
import { escapeCloses, makeMinimizable } from "./boxes";
import { WOLF_SKINS } from "./wolfskins";
import { Locker, PACK_PRICE, lookName, lookPic, showPack } from "./locker";
import { ALARM_CHARGE, BLACKOUT_FLICKER_MS, CHARGE_NEEDED, HAUNT_EVERY, HELP_MAX, LONG_STEPS, QUICK_COOLDOWN_MS, STATIONS, isLong, jobsFor, cleanName, nameOk, SCATTER_COOLDOWN_MS, SHOP, TASKS_EACH, emptyActs, newKey, unseal, type ShopItem, type WolfActs, type WolfGame } from "./wolves";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const RIGHT_COINS = 3;
const WIN_COINS = 25;

export function setupWolves(play: ClassPlay, voice: { say: (t: string) => void }, label: (t: string) => string) {
  // ---- the box at the top of the screen (like Four Corners) and the question card
  const box = document.createElement("div");
  box.id = "wolves";
  box.className = "corners wolves";
  box.hidden = true;
  box.setAttribute("aria-live", "polite");
  document.body.append(box);
  const boxFold = makeMinimizable(box);
  escapeCloses();
  // meetings open the box again if it was folded up
  let folded = "";
  // the job list (top left, like Among Us)
  const jobsBox = document.createElement("div");
  jobsBox.className = "wolf-jobs";
  makeMinimizable(jobsBox);
  jobsBox.hidden = true;
  document.body.append(jobsBox);
  const count = document.createElement("div");
  count.className = "wolf-count";
  count.hidden = true;
  document.body.append(count);
  const card = document.createElement("div");
  card.className = "wolf-card";
  card.hidden = true;
  document.body.append(card);

  // ---- this game (reset when a new one starts)
  let gid = "";
  let key = "";
  let role: "" | "sheep" | "wolf" | "late" = "";
  let mates: string[] = [];     // the other wolves (uids), for a wolf
  let acts: WolfActs = emptyActs("");
  let charge = 0;
  let coolUntil = 0;
  let alarmsLeft = 1;
  let alarmCharge = 0;       // right answers since the last meeting (the alarm needs ALARM_CHARGE)
  let chargedFor = "";
  let stars = 0;                            // one for every right answer; spent at the market
  let owned = new Set<ShopItem>();
  let lookSent = "";
  let scatters = 0;
  let haunt = 0;
  let playDead = 0;  // 🎭 bought and not used yet
  let snaresHave = 0; // 🪤 bought and not set yet
  let stuckSeen = new Set<string>();     // a ghost wolf's right answers toward the next flicker
  let myJobs: string[] = [];
  let marksSent = "";
  let summaryFor = "";
  let news = "";
  let newsTimer = 0;
  let newsQuiet = false;
  let secret = "";
  let secretTimer = 0;
  let pulseUntil = 0;
  /** "Who am I?": the secret part of the box shows until this time (then hides again) */
  let peekUntil = 0;
  let peekTimer = 0;
  const PEEK_MS = 5000;
  let spoken = "";
  const paid = new Set<string>();

  const me = () => play.uid;
  const w = () => play.wolves;
  const name = (uid: string) => w()?.names[uid] ?? "Someone";
  const awake = (g: WolfGame, uid: string) => !!g.sealed[uid] && !g.asleep[uid];
  const myTasks = () => Object.keys(acts.tasks).length;
  const save = () => { if (gid) void play.wolfActs(gid, acts); };
  /** quiet: a wolf's secret (shown inside "Who am I?", never read out loud) */
  const tell = (t: string, quiet = false) => {
    // a secret goes in its own place (inside Who am I?, which glows for a moment), so the box on
    // screen keeps showing ordinary news
    if (quiet) {
      secret = t;
      pulseUntil = Date.now() + 4000;
      clearTimeout(secretTimer);
      secretTimer = window.setTimeout(() => { secret = ""; render(); }, 8000);
      window.setTimeout(render, 4100);
      render();
      return;
    }
    news = t;
    newsQuiet = false;
    clearTimeout(newsTimer);
    newsTimer = window.setTimeout(() => { news = ""; render(); }, 6000);
    if (!quiet) voice.say(t.replace(/[^\p{L}\p{N}\s!.,'?]/gu, ""));
    render();
  };
  const say = (k: string, t: string) => { if (spoken !== k) { spoken = k; voice.say(t); } };
  const pay = (k: string, n: number) => { if (!paid.has(k)) { paid.add(k); play.payCoins(n); } };

  async function startGame(g: WolfGame) {
    gid = g.id;
    key = (() => { try { return sessionStorage.getItem(`wolfKey:${g.id}`) ?? ""; } catch { return ""; } })() || newKey();
    try { sessionStorage.setItem(`wolfKey:${g.id}`, key); } catch { /* ignore */ }
    role = "";
    mates = [];
    acts = emptyActs(play.myName);
    charge = 0;
    coolUntil = 0;
    alarmsLeft = 1;
    stars = 0;
    scatters = 0;
    haunt = 0;
    playDead = 0;
    snaresHave = 0;
    stuckSeen = new Set();
    alarmCharge = 0;
    myJobs = jobsFor(g.id, me());
    missed = [];
    lastQ = -1;
    helpedAt.clear();
    owned = new Set();
    if (summaryFor && summaryFor !== g.id) { card.hidden = true; summaryFor = ""; }
    for (const k of Object.keys(workDone)) delete workDone[k];
    stopWork("");
    // the same name all class long (picked once; kept for every game in this class session)
    const kept = keptName();
    asked = kept;
    nameIn.value = "";
    nameMsg.textContent = kept ? "Checking..." : "";
    locker.refresh();
    // came back after a reload: what they already did this game still counts (jobs done, score...)
    const old = await play.wolfActsGet(g.id);
    if (old && gid === g.id && typeof old === "object") {
      acts = { ...emptyActs(play.myName), ...old, tasks: { ...(old.tasks ?? {}) } };
      // (the long job parts and the helping spots aren't kept: those start over)
    }
    await play.wolfKey(g.id, key, kept);
  }

  // ---- picking a name for this game (no two alike; the teacher's page checks)
  let asked = "";
  /** helping (after their own 4 jobs): each work spot once, so nobody repeats the same job */
  const helpedAt = new Set<string>();
  /** closes the card that is up (locker, question or market) */
  let cardClose: (() => void) | null = null;
  /** the game they pressed "Done" on the lobby screen for */
  let lobbyDone = (() => { try { return sessionStorage.getItem("wolfLobbyDone") ?? ""; } catch { return ""; } })();
  /** the name picked earlier in this class session (kept for every game) */
  const keptName = () => { if (play.realName) return play.realName.slice(0, 12); try { const v = JSON.parse(sessionStorage.getItem("wolfName2") ?? "null"); return v && v.code === play.classCode ? String(v.n ?? "") : ""; } catch { return ""; } };
  let nameView = "";
  const nameIn = Object.assign(document.createElement("input"), { type: "text", maxLength: 12, placeholder: "Your name", className: "wolf-name-in", autocomplete: "off", spellcheck: false });
  const nameGo = Object.assign(document.createElement("button"), { type: "button", className: "wolf-vote", textContent: "OK" });
  const nameMsg = Object.assign(document.createElement("p"), { className: "corners-note" });
  const nameForm = document.createElement("form");
  nameForm.className = "wolf-name";
  nameForm.append(nameIn, nameGo);
  const pickName = (e?: Event) => {
    e?.preventDefault();
    const n = cleanName(nameIn.value);
    if (!n) return;
    if (!nameOk(n)) { nameMsg.textContent = "Use 2 to 12 letters or numbers."; return; }
    asked = n;
    try { sessionStorage.setItem("wolfName2", JSON.stringify({ code: play.classCode, n })); } catch { /* ignore */ }
    nameMsg.textContent = "Checking...";
    void play.wolfKey(gid, key, n);
    $<HTMLCanvasElement>("screen")?.focus();
  };
  nameForm.onsubmit = pickName;

  // ---- picking how you look: the looks in your locker (open packs to get more)
  // (kept on this computer; the game uses it only in the class games: see wolf_skin in multiplayer.rb)
  let skin = (() => { try { const v = localStorage.getItem("classLook") ?? ""; return WOLF_SKINS.includes(v) ? v : ""; } catch { return ""; } })();
  let skinSent: string | null = null;
  const locker = new Locker(play);
  const skinGrid = document.createElement("div");
  skinGrid.className = "wolf-skins";
  const packRow = document.createElement("div");
  packRow.className = "wolf-packs";
  const setSkin = (s2: string) => {
    skin = s2;
    try { localStorage.setItem("classLook", skin); } catch { /* ignore */ }
    play.wolfSkin(skin);
    skinSent = skin;
    skinGrid.querySelectorAll<HTMLElement>(".wolf-skin").forEach((x) => x.classList.toggle("on", (x.dataset.s ?? "") === skin));
  };
  function buildLooks() {
    if (skin && locker.coins >= 0 && !locker.has(skin)) setSkin("");
    const mine = Object.assign(document.createElement("button"), { type: "button", className: "wolf-skin me", textContent: "Me" });
    mine.dataset.s = "";
    mine.title = "Your own look";
    mine.onclick = () => { setSkin(""); $<HTMLCanvasElement>("screen")?.focus(); };
    const list: HTMLElement[] = [mine];
    // yours first, then the ones still to find
    for (const s2 of [...WOLF_SKINS.filter((x) => locker.has(x)), ...WOLF_SKINS.filter((x) => !locker.has(x))]) {
      const b = Object.assign(document.createElement("button"), { type: "button", className: "wolf-skin" });
      b.dataset.s = s2;
      lookPic(b, s2);
      if (locker.has(s2)) {
        b.title = lookName(s2);
        b.onclick = () => { setSkin(skin === s2 ? "" : s2); $<HTMLCanvasElement>("screen")?.focus(); };
      } else {
        b.classList.add("locked");
        b.disabled = true;
        b.title = "Not found yet: open character packs!";
      }
      list.push(b);
    }
    skinGrid.replaceChildren(...list);
    skinGrid.querySelectorAll<HTMLElement>(".wolf-skin").forEach((x) => x.classList.toggle("on", (x.dataset.s ?? "") === skin));
    const open = Object.assign(document.createElement("button"), { type: "button", className: "wolf-vote pack-btn", textContent: `🎁 Open a character pack · ${PACK_PRICE} 🪙` });
    open.disabled = locker.coins >= 0 && locker.coins < PACK_PRICE;
    open.onclick = async () => {
      open.disabled = true;
      const r = await locker.buy();
      if (typeof r === "string") { tell(r === "coins" ? "Not enough coins. Answer questions in class games to earn more!" : "The pack didn't open. Try again."); buildLooks(); return; }
      showPack(r.got, r.dupes, () => { $<HTMLCanvasElement>("screen")?.focus(); });
      voice.say("You opened a pack!");
    };
    packRow.replaceChildren(open, Object.assign(document.createElement("span"), { textContent: `${locker.coins >= 0 ? `You have ${locker.coins} 🪙 · ` : ""}${locker.count()}/${WOLF_SKINS.length} characters` }));
  }
  // (picked on a Fishers / Four Corners lobby screen: the same look here)
  window.addEventListener("classlook", (e) => {
    skin = String((e as CustomEvent).detail ?? "");
    skinSent = skin;
    skinGrid.querySelectorAll<HTMLElement>(".wolf-skin").forEach((x) => x.classList.toggle("on", (x.dataset.s ?? "") === skin));
  });
  locker.onChange = buildLooks;
  buildLooks();
  // tell the game who I play as (again after joining or reloading)
  window.setInterval(() => { if (play.joined && skinSent !== skin) { skinSent = skin; play.wolfSkin(skin); locker.refresh(); } }, 1500);
  // Characters (from the pause menu in the class games): the locker
  play.onLockerOpen = () => {
    // not in the middle of a game (only in the lobby before it starts)
    const g0 = w();
    if (g0 && g0.state !== "join" && g0.state !== "done") { tell("You can change your character before the next game starts."); play.gcClosed(false); return; }
    locker.refresh();
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const x = Object.assign(document.createElement("button"), { type: "button", className: "wolf-card-x", textContent: "✕" });
    const close = () => { card.hidden = true; card.classList.remove("locker"); nameView = ""; play.gcClosed(false); $<HTMLCanvasElement>("screen")?.focus(); render(); };
    cardClose = close;
    x.onclick = close;
    const done = Object.assign(document.createElement("button"), { type: "button", className: "pack-ok", textContent: "Done" });
    done.onclick = close;
    card.replaceChildren(x, p("wolf-card-title", "🧑 Characters"), p("wolf-card-q", "Who do you want to play as?"),
      p("wolf-card-msg", "Your characters are used in the class games. Open a character pack to find new people!"), skinGrid, packRow, done);
    card.classList.add("locker");
    card.hidden = false;
  };
  nameGo.onclick = pickName;
  let learning = false;
  async function learnRole(g: WolfGame) {
    if (learning) return;
    const sealed = g.sealed[me()];
    if (!sealed) { if (g.state !== "join") role = "late"; return; }
    // (joined late: the teacher's page makes them a sheep in a moment)
    learning = true;
    const text = await unseal(key, sealed);
    learning = false;
    if (text === "sheep") role = "sheep";
    else if (text.startsWith("wolf")) { role = "wolf"; mates = text.split("|")[1]?.split(",").filter(Boolean) ?? []; }
    else role = "late";   // (couldn't open it: a new key after a reload)
    // (the role is never read out loud: classmates sit close. "Who am I?" shows it.)
    say(`role${g.id}`, "Your secret role is ready. Click Who am I to see it.");
    render();
  }

  // ---- the question card (task stations)
  let cardOpen = false;
  /** after a wrong answer, wait this long before moving on */
  const WRONG_WAIT_MS = 4500;
  /** questions this student missed: they come back later in the game */
  let missed: number[] = [];
  let lastQ = -1;
  function pickQ(n: number) {
    const again = missed.filter((x) => x !== lastQ);
    lastQ = again.length && Math.random() < 0.6 ? again[0] : n > 1 ? (() => { let i; do i = Math.floor(Math.random() * n); while (i === lastQ); return i; })() : 0;
    return lastQ;
  }
  /** inline: a question in the middle of a long job (the game keeps running; done(right) after) */
  function ask(station: string, inline?: (right: boolean, answered: boolean) => void) {
    const g = w();
    if (!g || g.state !== "play" || !role || role === "late" || play.now() < g.starts) { play.gcClosed(false); return; }
    // after their own 4 jobs, sheep keep helping: every job adds one more to the class bar
    const helping = role === "sheep" && myTasks() >= TASKS_EACH;
    if (!inline && helping && (acts.help ?? 0) >= HELP_MAX) { tell("✔ You've helped a lot! Keep watching for wolves."); play.gcClosed(false); return; }
    if (!inline && helping && (helpedAt.has(station) || acts.tasks[station])) { tell("✔ You already did this one. Help at a different ❗ spot!"); play.gcClosed(false); return; }
    if (!inline && role === "sheep" && !helping && !myJobs.includes(station)) {
      tell(`That's not one of your jobs. Look at your list (the ❗ marks show where to go).`); play.gcClosed(false); return;
    }
    if (!inline && role === "sheep" && isLong(station) && (!acts.tasks[station] || helping)) { play.gcClosed(false); startWork(station); return; }
    if (!inline && !helping && role === "sheep" && acts.tasks[station]) { tell("✔ You already did this one. Find another work spot!"); play.gcClosed(false); return; }
    if (!g.qs.length) { play.gcClosed(false); return; }
    // 🪤 a snare at this spot (set by a wolf): this sheep is stuck for a bit, but still answers
    const sn = g.snares?.[station];
    if (sn && role === "sheep" && !g.asleep[me()] && sn.by !== me() && play.now() < sn.until) {
      acts.trip = { seq: (acts.trip?.seq ?? 0) + 1, spot: station };
      save();
      play.emote(1);
      tell("🪤 You stepped in a snare! You can't move for 10 seconds.");
    }
    cardOpen = true;
    const qi = pickQ(g.qs.length);
    const q = mixAnswers(g.qs[qi]);
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const head = p("wolf-card-title", `🛠️ ${station || "Task"}${inline ? ` · ${workDone[station] ?? 0}/${LONG_STEPS}` : ""}`);
    const quest = p("wolf-card-q", q.q);
    const list = document.createElement("div");
    list.className = "wolf-card-answers";
    const msg = p("wolf-card-msg", inline ? `Each right answer moves the job forward. ${LONG_STEPS} to finish!` : "Answer right to finish this task.");
    let right = false;
    let answered = false;
    const close = () => { cardOpen = false; card.hidden = true; if (inline) inline(right, answered); else play.gcClosed(false); $<HTMLCanvasElement>("screen")?.focus(); render(); };
    cardClose = close;
    q.c.forEach((c, i) => {
      const b = Object.assign(document.createElement("button"), { type: "button", className: `wolf-ans wa${i}`, textContent: label(c) });
      b.onclick = () => {
        list.querySelectorAll("button").forEach((x) => ((x as HTMLButtonElement).disabled = true));
        answered = true;
        acts.score = { r: acts.score.r + (i === q.a ? 1 : 0), n: acts.score.n + 1 };
        if (role === "wolf" || i !== q.a) save();
        if (i === q.a) {
          b.classList.add("right");
          right = true;
          pay(`${gid}:${station}:${Date.now()}`, RIGHT_COINS);
          stars++;
          alarmCharge++;
          if (inline) msg.textContent = `✔ Right! ${Math.min(LONG_STEPS, (workDone[station] ?? 0) + 1)}/${LONG_STEPS} +1 ⭐`;
          else if (role === "wolf" && g.asleep[me()]) {
            // a wolf who was voted out: every few right answers, the sheep's lights flicker
            haunt++;
            if (haunt >= HAUNT_EVERY) {
              haunt = 0;
              acts.haunt = { seq: (acts.haunt?.seq ?? 0) + 1 };
              save();
              tell("👻 You made the sheep's lights flicker!", true);
            }
            msg.textContent = "✔ Right! +1 ⭐";
          } else if (role === "wolf") {
            charge = Math.min(CHARGE_NEEDED, charge + 1);
            msg.textContent = "✔ Right! +1 ⭐";   // (the charge shows in "Who am I?")
          } else if (helping) {
            acts.help = (acts.help ?? 0) + 1;
            helpedAt.add(station);
            save();
            msg.textContent = "✔ Right! You helped the class bar. +1 ⭐";
          } else {
            acts.tasks[station] = true;
            save();
            msg.textContent = `✔ Right! Task done (${myTasks()}/${TASKS_EACH}). +1 ⭐`;
          }
          missed = missed.filter((x) => x !== qi);
          voice.say("Right!");
          setTimeout(close, inline ? 900 : 1200);
        } else {
          b.classList.add("wrong");
          // show the right answer (and ask this one again later in the game)
          const good = list.querySelectorAll("button")[q.a];
          if (good) { good.classList.add("answer"); good.textContent = `✔ ${good.textContent}`; }
          if (!missed.includes(qi)) missed.push(qi);
          msg.textContent = `✗ Not quite. The answer is: ${label(q.c[q.a])}.${inline ? ` This job needs ${LONG_STEPS} right answers (${workDone[station] ?? 0}/${LONG_STEPS} so far).` : " Try this spot again!"}`;
          voice.say(`Not quite. The answer is ${label(q.c[q.a])}.`);
          // a short wait so the right answer gets read, with a bar that fills up first
          x.disabled = true;
          const bar = Object.assign(document.createElement("div"), { className: "wolf-wait" });
          const fill = document.createElement("i");
          fill.style.animationDuration = `${WRONG_WAIT_MS}ms`;
          bar.append(fill);
          card.append(bar);
          setTimeout(() => {
            if (card.hidden || !bar.isConnected) return;
            x.disabled = false;
            const ok = Object.assign(document.createElement("button"), { type: "button", className: "pack-ok", textContent: "Got it" });
            ok.onclick = close;
            bar.replaceWith(ok);
            ok.focus();
          }, WRONG_WAIT_MS);
        }
      };
      list.append(b);
    });
    const x = Object.assign(document.createElement("button"), { type: "button", className: "wolf-card-x", textContent: "✕" });
    x.onclick = close;
    // a wolf with a 🪤: set it here instead of answering
    const extra: HTMLElement[] = [];
    if (role === "wolf" && snaresHave > 0 && !g.asleep[me()] && !inline) {
      const set = Object.assign(document.createElement("button"), { type: "button", className: "wolf-snare", textContent: "🪤 Set a snare" });
      set.onclick = () => {
        snaresHave--;
        acts.snare = { seq: (acts.snare?.seq ?? 0) + 1, spot: station };
        save();
        close();
        tell(`🪤 Snare set at ${station}. The next sheep here gets stuck!`, true);
      };
      extra.push(set);
    }
    card.replaceChildren(x, head, quest, list, msg, ...extra, p("wolf-card-keys", "⌨ Press 1–4 to answer"));
    card.hidden = false;
    voice.say(`${q.q} ... ${q.c.map((c) => label(c)).join(". ")}`);
  }
  play.onWolfTask = (station) => ask(station);
  // the teacher is moving everyone: close whatever card is up (and a pack being opened)
  play.closers.push(() => {
    document.querySelector<HTMLButtonElement>(".wolf-pack .pack-ok")?.click();
    if (!card.hidden && cardClose) cardClose();
  });
  if (/[?&]debug/.test(location.search)) (window as unknown as { __wolfAsk: typeof ask }).__wolfAsk = ask;

  // ---- long jobs: questions one after another; each right answer moves the job forward.
  // Walk away (or close the card) and the progress waits for you.
  const workDone: Record<string, number> = {};    // right answers so far on each long job (this game)
  let work: { station: string; at: string } | null = null;
  const workBar = document.createElement("div");
  workBar.className = "wolf-work";
  workBar.hidden = true;
  document.body.append(workBar);
  function startWork(station: string) {
    workDone[station] ??= 0;
    work = { station, at: play.spot() };
    drawWork();
    nextQ();
  }
  function nextQ() {
    if (!work) return;
    const st = work.station;
    ask(st, (right, answered) => {
      if (!work || work.station !== st) return;
      if (!answered) { stopWork(`⏸️ Paused: ${st} (${workDone[st]}/${LONG_STEPS}). Come back to finish it!`); return; }
      if (right) workDone[st] = (workDone[st] ?? 0) + 1;
      if (workDone[st] >= LONG_STEPS) {
        workDone[st] = 0;
        if (!acts.tasks[st] && myTasks() < TASKS_EACH) { acts.tasks[st] = true; tell(`✔ Done: ${st} (${myTasks()}/${TASKS_EACH})`); }
        else { acts.help = (acts.help ?? 0) + 1; helpedAt.add(st); tell(`✔ Done: ${st}. You helped the class bar!`); }
        save();
        stopWork("");
        voice.say("Job done!");
        return;
      }
      drawWork();
      nextQ();
    });
  }
  function stopWork(why: string) {
    if (!work) return;
    work = null;
    play.setWork(0);
    if (cardOpen) { cardOpen = false; card.hidden = true; }
    workBar.hidden = true;
    if (why) tell(why);
    render();
  }
  function drawWork() {
    if (!work) return;
    const n = workDone[work.station] ?? 0;
    const pct = (n / LONG_STEPS) * 100;
    const t = document.createElement("b");
    t.textContent = `🛠️ ${work.station} ${n}/${LONG_STEPS}`;
    const f = document.createElement("span");
    f.style.width = `${pct}%`;
    workBar.replaceChildren(f, t);
    workBar.hidden = false;
    play.setWork(Math.max(5, pct));
  }
  // walking away (or a meeting) stops the job
  window.setInterval(() => {
    if (!work) return;
    const g = w();
    if (!g || g.state !== "play") { stopWork(""); return; }
    if (play.spot() !== work.at) stopWork(`⏸️ You walked away: ${work.station} (${workDone[work.station]}/${LONG_STEPS}). Come back to finish it!`);
  }, 250);

  // ---- action button on a classmate (scatter / say hi) or on someone asleep (call a meeting)
  play.onWolfAct = (target, body) => {
    const g = w();
    if (!g || g.state !== "play" || !role || role === "late") return;
    if (g.asleep[me()]) { if (body) tell("👻 Ghosts can't call meetings."); return; }
    // a wolf with 🎭 Play dead, nothing in front: lie down right here
    if (!target) {
      if (role === "wolf" && playDead > 0 && !g.fakes?.[me()] && play.now() >= g.starts && !play.wolfNear) {
        playDead--;
        acts.fake = { seq: (acts.fake?.seq ?? 0) + 1 };
        save();
        tell("🎭 You're playing dead. Hold still! A sheep who reports you gets scattered.", true);
      }
      return;
    }
    if (body) {
      if (!g.asleep[target]?.body && !g.fakes?.[target]) return;
      // (finding someone asleep always calls a meeting: the 2-minute wait is only for the alarm)
      acts.report = { seq: acts.report.seq + 1, body: target };
      save();
      tell(`📢 You found ${name(target)} asleep! Meeting!`);
      return;
    }
    if (role !== "wolf") { tell(`👋 Hi, ${name(target)}!`); return; }
    if (mates.includes(target)) { tell(`🐺 ${name(target)} is a wolf too!`, true); return; }
    if (!awake(g, target)) return;
    const now = play.now();
    if (now < g.calm || now < coolUntil || charge < CHARGE_NEEDED) tell(`👋 Hi, ${name(target)}!`);
    if (now < g.calm || now < coolUntil) { tell(`⏳ Wait ${Math.ceil((Math.max(g.calm, coolUntil) - now) / 1000)} seconds before you scatter again.`, true); return; }
    if (charge < CHARGE_NEEDED) { tell(`⚡ Not charged yet (${charge}/${CHARGE_NEEDED}). Answer questions at the work spots!`, true); return; }
    charge = 0;
    coolUntil = now + (owned.has("paws") ? QUICK_COOLDOWN_MS : SCATTER_COOLDOWN_MS);
    acts.tag = { seq: acts.tag.seq + 1, to: target };
    scatters++;
    play.wolfPounce();
    save();
    tell(`🐺 You scattered ${name(target)}!`, true);
  };
  play.onWolfAlarm = () => {
    const g = w();
    if (!g || g.state !== "play" || !role || role === "late") return;
    if (g.asleep[me()]) { tell("👻 Ghosts can't ring the alarm."); return; }
    if (play.now() < (g.meetOk ?? 0)) { tell(`⏳ Too soon for another meeting. Try again in ${Math.ceil(((g.meetOk ?? 0) - play.now()) / 1000)} seconds.`); return; }
    if (alarmCharge < ALARM_CHARGE) { tell(`📢 Charge up first: answer ${ALARM_CHARGE - alarmCharge} more question${ALARM_CHARGE - alarmCharge === 1 ? "" : "s"} right to ring the alarm.`); return; }
    if (alarmsLeft <= 0) { tell(owned.has("bell") ? "You've used all your alarms this game." : "You already rang the alarm this game. (A 🔔 Bell from the market gives you one more.)"); return; }
    alarmsLeft--;
    alarmCharge = 0;
    acts.alarm = { seq: acts.alarm.seq + 1 };
    save();
    tell("📢 You rang the alarm! Meeting!");
  };
  // ---- the market tent: spend ⭐ stars
  function shop() {
    const g = w();
    if (!g || g.state !== "play" || !role || role === "late" || play.now() < g.starts) { tell("The market is closed right now."); play.gcClosed(false); return; }
    cardOpen = true;
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const close = () => { cardOpen = false; card.hidden = true; play.gcClosed(false); $<HTMLCanvasElement>("screen")?.focus(); render(); };
    cardClose = close;
    const draw = () => {
      const list = document.createElement("div");
      list.className = "wolf-shop";
      for (const it of SHOP.filter((x) => x.who === "all" || x.who === role)) {
        const again = it.id === "cloak" || it.id === "blackout" || it.id === "playdead" || it.id === "snare" || (it.id === "bell" && !owned.has("bell"));
        const have = owned.has(it.id) && !again;
        const b = Object.assign(document.createElement("button"), { type: "button", className: "wolf-item" });
        b.append(Object.assign(document.createElement("b"), { textContent: it.name }), Object.assign(document.createElement("span"), { textContent: it.what }),
          Object.assign(document.createElement("em"), { textContent: have ? "✔ Yours" : `${it.price} ⭐` }));
        b.disabled = have || stars < it.price || (it.id === "cloak" && !!g.asleep[me()]) || (it.id === "blackout" && !!g.dark && play.now() < g.dark.until);
        b.onclick = () => buy(it.id, it.price);
        list.append(b);
      }
      const x = Object.assign(document.createElement("button"), { type: "button", className: "wolf-card-x", textContent: "✕" });
      x.onclick = close;
      card.replaceChildren(x, p("wolf-card-title", "⛺ The market"), p("wolf-card-q", `You have ${stars} ⭐`), list,
        p("wolf-card-msg", stars ? "Pick something to buy." : "Answer questions at the work spots to earn ⭐ stars."));
    };
    const buy = (id: ShopItem, price: number) => {
      if (stars < price) return;
      stars -= price;
      if (id === "cloak") {
        const gg = w();
        const others = gg ? Object.keys(gg.sealed).filter((u) => u !== me() && awake(gg, u) && !mates.includes(u)) : [];
        const who = others[Math.floor(Math.random() * others.length)];
        if (who) { play.disguiseAs(name(who), 20000); tell(`🧥 For 20 seconds you look like ${name(who)}!`, true); }
      } else if (id === "snare") {
        snaresHave++;
        tell("🪤 Bought! At a work spot, press 🪤 Set a snare.", true);
      } else if (id === "playdead") {
        playDead++;
        tell("🎭 Bought! Press the action button on an empty spot to play dead.", true);
      } else if (id === "blackout") {
        acts.blackout = { seq: (acts.blackout?.seq ?? 0) + 1 };
        save();
        tell("🌑 Lights out! The sheep can't see for 15 seconds. You still can.", true);
      } else {
        if (id === "bell") { alarmsLeft++; acts.bells++; save(); }
        if (id === "paws") { acts.quick = true; save(); }
        owned.add(id);
        tell(`Bought: ${SHOP.find((x) => x.id === id)?.name ?? ""}`);
      }
      look();
      draw();
    };
    draw();
    card.hidden = false;
    voice.say("The market. Spend your stars.");
  }
  play.onWolfShop = () => shop();

  // ---- scattered! (after the game knocks you over: a scary picture, then you're a ghost)
  const scare = document.createElement("div");
  scare.className = "wolf-scare";
  scare.hidden = true;
  document.body.append(scare);
  play.onWolfScared = () => {
    if (work) stopWork("");
    if (cardOpen) { cardOpen = false; card.hidden = true; }
    scare.replaceChildren(Object.assign(document.createElement("div"), { className: "wolf-scare-wolf", textContent: "🐺" }),
      Object.assign(document.createElement("p"), { className: "wolf-scare-big", textContent: "SCATTERED!" }),
      Object.assign(document.createElement("p"), { className: "wolf-scare-small", textContent: "A wolf got you. You're a ghost now." }));
    scare.hidden = false;
    scare.classList.remove("go");
    void scare.offsetWidth;
    scare.classList.add("go");
    voice.say("Scattered! A wolf got you.");
    window.setTimeout(() => { scare.hidden = true; }, 2600);
  };

  // ---- GAME OVER: the screen goes dark, the words zoom in, then the summary
  const over = document.createElement("div");
  over.className = "wolf-over";
  over.hidden = true;
  document.body.append(over);
  function gameOver(g: WolfGame, then: () => void) {
    over.replaceChildren(Object.assign(document.createElement("p"), { className: "wolf-over-big", textContent: "GAME OVER" }),
      Object.assign(document.createElement("p"), { className: "wolf-over-small", textContent: g.winner === "wolves" ? "🐺 The wolves win!" : g.winner === "sheep" ? "🐑 The sheep win!" : "" }));
    over.hidden = false;
    over.classList.remove("go", "out");
    void over.offsetWidth;
    over.classList.add("go");
    voice.say(`Game over! ${g.winner === "wolves" ? "The wolves win!" : g.winner === "sheep" ? "The sheep win!" : ""}`);
    window.setTimeout(() => over.classList.add("out"), 3600);
    window.setTimeout(() => { over.hidden = true; then(); }, 4300);
  }

  // ---- the night: how far I can see (bigger with a lantern or as a ghost), running shoes
  function look() {
    const g = w();
    const dark = !!g && g.state === "play" && !!role;
    const r = !dark ? 0 : g!.asleep[me()] ? 6 : owned.has("lantern") ? 5 : 3;
    const shoes = !!g && g.state !== "done" && owned.has("shoes");
    // a wolf's Blackout: the sheep's lights flicker, then go out. The wolves' screens flicker and dim
    // a little too (so a wolf's screen doesn't stand out), but they can still see.
    const now = play.now();
    const bo = dark && g!.dark && now < g!.dark.until ? g!.dark : null;
    const k = `${r}|${shoes}|${bo?.id ?? ""}`;
    if (k === lookSent) return;
    lookSent = k;
    if (bo) {
      const flick = Math.max(0, bo.at + BLACKOUT_FLICKER_MS - now);
      if (role === "wolf") play.wolfLook(r, shoes, flick, Math.max(0, bo.until - now), 2);
      else { play.wolfLook(r, shoes, flick, Math.max(0, bo.until - now)); tell("💡 Your light is flickering..."); }
    } else play.wolfLook(r, shoes);
  }

  // ---- the end: who won, who was on each team, and how I did
  function summary(g: WolfGame) {
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const won = (g.winner === "sheep" && role === "sheep") || (g.winner === "wolves" && role === "wolf");
    const all = Object.keys(g.sealed);
    const team = (ids: string[], cls: string, title: string) => {
      const d = document.createElement("div");
      d.className = `wolf-team ${cls}`;
      d.append(Object.assign(document.createElement("b"), { textContent: title }));
      const ul = document.createElement("ul");
      for (const u of ids.sort((a, b) => name(a).localeCompare(name(b)))) {
        ul.append(Object.assign(document.createElement("li"), { textContent: `${name(u)}${u === me() ? " (you)" : ""}${g.asleep[u] ? (g.asleep[u].body ? " 💤" : " 🚪") : ""}` }));
      }
      d.append(ul);
      return d;
    };
    const teams = document.createElement("div");
    teams.className = "wolf-teams";
    teams.append(team(all.filter((u) => g.wolves.includes(u)), "wolves", "🐺 Wolves"), team(all.filter((u) => !g.wolves.includes(u)), "sheep", "🐑 Sheep"));
    const sc = acts.score;
    const mine = role === "late" ? "You watched this game." :
      `You were a ${role === "wolf" ? "🐺 wolf" : "🐑 sheep"}. ${won ? `Your team won! +${WIN_COINS} 🪙` : "Your team didn't win this time."}`;
    const stats = [`Questions: ${sc.r} right out of ${sc.n}`, role === "sheep" ? `Tasks done: ${myTasks()}/${TASKS_EACH}` : role === "wolf" ? `Sheep scattered: ${scatters}` : "", `Coins earned: ${sc.r * RIGHT_COINS + (won ? WIN_COINS : 0)} 🪙`].filter(Boolean);
    const x = Object.assign(document.createElement("button"), { type: "button", className: "wolf-card-x", textContent: "✕" });
    x.onclick = () => { card.hidden = true; $<HTMLCanvasElement>("screen")?.focus(); };
    const list = document.createElement("ul");
    list.className = "wolf-stats";
    stats.forEach((t) => list.append(Object.assign(document.createElement("li"), { textContent: t })));
    window.setTimeout(() => { if (summaryFor === g.id && !card.hidden && card.contains(x)) x.click(); }, 30000);   // (goes away by itself too)
    card.replaceChildren(x, p("wolf-card-title", "Game over"), p("wolf-card-q", g.winner === "wolves" ? "🐺 The wolves win!" : g.winner === "sheep" ? "🐑 The sheep win!" : "The game ended."),
      p("wolf-card-msg", mine), list, teams);
    card.hidden = false;
  }

  /** in a class game: no downloading the save (hidden while it's on) */
  function inGame(on: boolean) { document.body.classList.toggle("in-class-game", on); }

  // ---- the job list and the ❗ marks over the work spots still to do
  function drawJobs(g: WolfGame) {
    const on = g.state !== "join" && g.state !== "done" && (role === "sheep" || role === "wolf") && myJobs.length > 0;
    jobsBox.hidden = !on;
    const helping = role === "sheep" && myTasks() >= TASKS_EACH;
    const marks = !on ? [] : role === "wolf" ? myJobs : helping ? STATIONS.map((s) => s.name).filter((n) => !acts.tasks[n] && !helpedAt.has(n)) : myJobs.filter((j) => !acts.tasks[j]);
    const mk = JSON.stringify(marks);
    if (mk !== marksSent) { marksSent = mk; play.wolfMarks(marks); }
    if (!on) return;
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const L: HTMLElement[] = [p("wolf-jobs-title", "📋 Your jobs")];
    const ul = document.createElement("ul");
    for (const j of myJobs) {
      const st = STATIONS.find((s) => s.name === j)!;
      const done = role === "sheep" && !!acts.tasks[j];
      const part = st.long ? (workDone[j] ?? 0) : 0;
      const li = document.createElement("li");
      li.className = done ? "done" : part ? "part" : "";
      li.textContent = `${done ? "✔ " : st.long ? "⏳ " : ""}${st.place}: ${j}${st.long && !done && role === "sheep" ? ` (${part}/${LONG_STEPS})` : ""}`;
      ul.append(li);
    }
    L.push(ul);
    if (helping) L.push(p("wolf-jobs-note", `✔ All done! Now help at any ❗ spot to fill the class bar (helped ${acts.help ?? 0}).`));
    else L.push(p("wolf-jobs-note", "Go to a ❗ and press the action button. ⏳ = long job (4 questions)."));
    jobsBox.replaceChildren(...L);
  }

  function vote(to: string) {
    const g = w();
    if (!g || g.state !== "vote" || !g.meeting || !awake(g, me())) return;
    if (acts.vote.meeting === g.meeting.id) return;   // (a vote is final once it's in)
    acts.vote = { meeting: g.meeting.id, to };
    save();
    render();
  }

  // ---- the vote result, big on everyone's screen: "X was voted out." ... "X was a..." ... "WOLF!"
  const reveal = document.createElement("div");
  reveal.className = "wolf-reveal";
  let revealFor = "";
  let revealTimers: number[] = [];
  let revealGame = "";
  let revealAt = 0;
  let revealGone = 0;
  let revealLater = 0;
  function revealVote(id: string, r: WolfGame["result"]) {
    if (revealFor === id || !r) return;
    revealFor = id;
    revealGame = id.split(":")[0];
    revealAt = Date.now();
    revealTimers.forEach(clearTimeout);
    revealTimers = [];
    clearTimeout(revealGone);
    const line = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    reveal.className = "wolf-reveal";
    if (r.skipped) {
      reveal.replaceChildren(line("wolf-reveal-big", "🤷 Nobody was voted out."));
      voice.say("Nobody was voted out.");
    } else {
      reveal.replaceChildren(line("wolf-reveal-big", `${r.name} was voted out.`));
      voice.say(`${r.name} was voted out.`);
      revealTimers.push(window.setTimeout(() => {
        reveal.append(line("wolf-reveal-small", `${r.name} was a...`));
        voice.say(`${r.name} was a`);
      }, 2200));
      revealTimers.push(window.setTimeout(() => {
        reveal.append(line(`wolf-reveal-what ${r.wolf ? "wolf" : "sheep"}`, r.wolf ? "🐺 WOLF!" : "🐑 SHEEP"));
        voice.say(r.wolf ? "Wolf!" : "Sheep.");
      }, 4600));
    }
    document.body.append(reveal);
    requestAnimationFrame(() => reveal.classList.add("show"));
  }
  function revealDone() {
    if (!reveal.isConnected || reveal.classList.contains("out")) return;
    revealTimers.forEach(clearTimeout);
    revealTimers = [];
    reveal.classList.add("out");
    clearTimeout(revealGone);
    revealGone = window.setTimeout(() => { reveal.remove(); reveal.className = "wolf-reveal"; }, 500);
  }
  /** the vote reveal never sticks around: it goes when the game moves on, ends (after it's had
   * time to show), a new game starts, or the student is sent back */
  function revealCheck(g: WolfGame | null) {
    if (!reveal.isConnected) return;
    if (!g || g.id !== revealGame || (g.state !== "result" && g.state !== "done")) return revealDone();
    if (g.state === "done") {
      const left = revealAt + 7000 - Date.now();
      if (left <= 0) revealDone(); else { clearTimeout(revealLater); revealLater = window.setTimeout(() => revealCheck(w()), left + 50); }
    }
  }

  // ---- the teacher watching: what's going on (no role, no jobs, the lights stay on)
  function watchView(g: WolfGame) {
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const now = play.now();
    const secs = (t: number) => Math.max(0, Math.ceil((t - now) / 1000));
    inGame(g.state !== "done");
    jobsBox.hidden = true;
    if (marksSent !== "[]") { marksSent = "[]"; play.wolfMarks([]); }
    if (lookSent !== "0|false") { lookSent = "0|false"; play.wolfLook(0, false); }
    box.hidden = false;
    box.classList.remove("lobby");
    box.classList.toggle("side", g.state !== "result");
    const pct = g.tasksGoal ? Math.min(100, Math.round((g.tasksDone / g.tasksGoal) * 100)) : 0;
    const bar = document.createElement("div");
    bar.className = "wolf-bar";
    const fill = document.createElement("span");
    fill.style.width = `${pct}%`;
    bar.append(fill, Object.assign(document.createElement("b"), { textContent: `Sheep's tasks ${pct}%` }));
    const L: HTMLElement[] = [p("corners-title", "🐺🐑 Wolves Among the Sheep"), p("corners-q", "👀 Teacher view")];
    if (g.state === "join") L.push(p("corners-note", "Students are picking names and characters."));
    else if (g.state === "meeting") L.push(p("corners-q", `📢 Meeting! ${g.meeting?.why ?? ""}`), p("corners-time", `Voting in ${secs(g.meeting?.talkEnds ?? 0)}s`));
    else if (g.state === "vote") L.push(p("corners-time", `🗳️ Voting · ${secs(g.meeting?.voteEnds ?? 0)}s left`));
    else if (g.state === "result") { L.push(p("corners-q", g.result?.skipped ? "🤷 Nobody was sent out." : `${g.result?.name ?? ""} was voted out.`)); revealVote(`${g.id}:${g.meeting?.id ?? ""}`, g.result); }
    else if (g.state === "done") L.push(p("corners-q", g.winner ? `Game over: the ${g.winner} win!` : "Game over."));
    else L.push(p("corners-note", "The game is on."));
    L.push(bar);
    box.replaceChildren(...L);
  }

  // ---- the box
  function render() {
    const g = w();
    revealCheck(g && play.joined ? g : null);
    if (!g || !play.joined || !g.map) { inGame(false); box.hidden = true; card.hidden = true; count.hidden = true; jobsBox.hidden = true; if (marksSent !== "[]") { marksSent = "[]"; play.wolfMarks([]); } play.setGameName(""); if (lookSent && lookSent !== "0|false") { lookSent = ""; play.wolfLook(0, false); lookSent = "0|false"; } return; }
    // 🪤 someone got stuck in a snare: everyone hears about it
    for (const u of Object.keys(g.stuck ?? {})) {
      if (stuckSeen.has(u)) continue;
      stuckSeen.add(u);
      if (u !== me() && g.state === "play") setTimeout(() => tell(`🪤 ${name(u)} is stuck in a snare!`), 0);
    }
    if (play.watching) { watchView(g); return; }
    if (g.id !== gid) { void startGame(g); }
    if (g.state !== "join" && (!role || (role === "late" && g.sealed[me()]))) void learnRole(g);
    play.setGameName(g.state !== "done" && g.names[me()] ? g.names[me()] : "");
    if (g.state === "done" && cardOpen) { card.hidden = true; cardOpen = false; play.gcClosed(false); }
    if (g.state === "done" && summaryFor !== g.id && role) { summaryFor = g.id; if (work) stopWork(""); gameOver(g, () => { if (w()?.id === g.id) summary(g); }); }
    // after a game: no box (GAME OVER and the summary card say who won); the winners get paid
    if (g.state === "done") {
      const won = (g.winner === "sheep" && role === "sheep") || (g.winner === "wolves" && role === "wolf");
      if (won) pay(`${g.id}:win`, WIN_COINS);
      box.hidden = true; inGame(false); count.hidden = true; workBar.hidden = true;
      look();          // (the lights come back on)
      drawJobs(g);     // (the list and the ! marks go)
      return;
    }
    box.hidden = false;
    const L: HTMLElement[] = [];
    const p = (cls: string, t: string) => Object.assign(document.createElement("p"), { className: cls, textContent: t });
    const now = play.now();
    const secs = (t: number) => Math.max(0, Math.ceil((t - now) / 1000));
    const ghost = !!g.asleep[me()];
    L.push(p("corners-title", "🐺🐑 Wolves Among the Sheep"));
    inGame(true);
    const bar = () => {
      const pct = g.tasksGoal ? Math.min(100, Math.round((g.tasksDone / g.tasksGoal) * 100)) : 0;
      const wrap = document.createElement("div");
      wrap.className = "wolf-bar";
      const fill = document.createElement("span");
      fill.style.width = `${pct}%`;
      wrap.append(fill, Object.assign(document.createElement("b"), { textContent: `Sheep's tasks ${pct}%` }));
      return wrap;
    };
    // the lobby: a big screen to pick a name and a character; walking around comes after "Done"
    const lobby = g.state === "join" && lobbyDone !== g.id;
    box.classList.toggle("lobby", lobby);
    play.setWolfLobby(lobby);
    if (g.state === "join" && !g.names[me()]) {
      // pick a name (kept on screen while they type: only rebuilt when something changes)
      const clash = g.taken?.[me()];
      const view = `${g.id}|${clash ?? ""}|${asked}`;
      if (view === nameView && box.contains(nameForm)) return;
      nameView = view;
      if (clash && clash === asked) { nameMsg.textContent = `Someone already has "${clash}". Pick another name.`; nameIn.value = ""; }
      else if (!asked) nameMsg.textContent = "Click the box and type. No two players can have the same name.";
      L.push(p("corners-q", "Step 1: Pick a name for this game"), nameForm, nameMsg);
      say(`name${g.id}`, "Wolves Among the Sheep! Type a name for this game.");
      box.replaceChildren(...L);
      if (document.activeElement !== nameIn) setTimeout(() => nameIn.focus(), 50);
      return;
    } else if (g.state === "join" && lobby) {
      const view = `${g.id}|named|${g.names[me()]}`;
      if (view === nameView && box.contains(skinGrid)) return;
      nameView = view;
      const done = Object.assign(document.createElement("button"), { type: "button", className: "pack-ok lobby-done", textContent: "Done ✔" });
      done.onclick = () => {
        lobbyDone = g.id;
        try { sessionStorage.setItem("wolfLobbyDone", g.id); } catch { /* ignore */ }
        nameView = "";
        $<HTMLCanvasElement>("screen")?.focus();
        render();
      };
      L.push(p("corners-q", `You're ${g.names[me()]}!`), p("corners-q", "Step 2: Pick your character"), p("corners-note", "Pick who you'll look like (or open a character pack). Then press Done to walk around while everyone joins."), skinGrid, packRow, done);
      say(`join${g.id}`, "Pick your character, then press Done.");
      box.replaceChildren(...L);
      setTimeout(() => done.focus(), 50);
      return;
    } else if (g.state === "join") {
      const view = `${g.id}|ready|${g.names[me()]}`;
      if (view === nameView && box.contains(box.querySelector(".corners-q"))) return;
      nameView = view;
      L.push(p("corners-q", `You're ${g.names[me()]}. Get ready!`), p("corners-note", "Walk around while everyone joins. Your secret role is coming! (Change your character any time in the menu: Characters.)"));
      box.replaceChildren(...L);
      return;
    } else if (role === "late") {
      L.push(p("corners-q", "You joined in the middle of a game."), p("corners-note", "Watch this one. You'll get a role in the next game!"), bar());
    } else if (g.state === "meeting" || g.state === "vote") {
      const m = g.meeting;
      L.push(p("corners-q", `📢 Meeting! ${m?.why ?? ""}`));
      if (g.state === "meeting") {
        L.push(p("corners-note", "Talk it over out loud: who's acting like a wolf? Where was everyone?"), p("corners-time", `Voting in ${secs(m?.talkEnds ?? 0)}s`));
        say(`meet${m?.id}`, `Meeting! ${m?.why ?? ""}`);
      } else {
        L.push(p("corners-time", `🗳️ Vote! ${secs(m?.voteEnds ?? 0)}s left`));
        if (!awake(g, me())) L.push(p("corners-note", "👻 Ghosts don't vote. Watch what happens!"));
        else {
          const grid = document.createElement("div");
          grid.className = "wolf-votes";
          const mine = acts.vote.meeting === m?.id ? acts.vote.to : null;
          const opts = Object.keys(g.sealed).filter((u) => awake(g, u) && u !== me()).sort((a, b) => name(a).localeCompare(name(b)));
          for (const u of [...opts, "skip"]) {
            const b = Object.assign(document.createElement("button"), { type: "button", className: `wolf-vote${mine === u ? " on" : ""}${u === "skip" ? " skip" : ""}`, textContent: u === "skip" ? "Skip (not sure)" : name(u), disabled: !!mine });
            b.onclick = () => vote(u);
            grid.append(b);
          }
          L.push(grid, p("corners-note", mine ? `✔ Your vote is in: ${mine === "skip" ? "skip" : name(mine)}. Waiting for everyone...` : "Who do you think is a wolf? You only get one vote!"));
          say(`vote${m?.id}`, "Vote! Who do you think is a wolf?");
        }
      }
    } else if (g.state === "result") {
      const r = g.result;
      L.push(p("corners-q", r?.skipped ? "🤷 Nobody was sent out." : `${r?.name ?? ""} was voted out.`));
      revealVote(`${g.id}:${g.meeting?.id ?? ""}`, r);
    } else if (role === "sheep" || role === "wolf") {
      // The role stays hidden (classmates sit right next to each other): "Who am I?" shows it for a few seconds.
      const peek = now < peekUntil;
      const who = Object.assign(document.createElement("button"), { type: "button", className: `wolf-whoami${peek ? " on" : ""}${!peek && Date.now() < pulseUntil ? " pulse" : ""}`, textContent: peek ? "🙈 Hide" : "❓ Who am I?" });
      who.onclick = () => {
        peekUntil = peek ? 0 : play.now() + PEEK_MS;
        clearTimeout(peekTimer);
        if (!peek) peekTimer = window.setTimeout(() => { peekUntil = 0; render(); }, PEEK_MS + 50);
        render();
        $<HTMLCanvasElement>("screen")?.focus();
      };
      L.push(who);
      if (peek) {
        const sec = document.createElement("div");
        sec.className = "wolf-secret";
        const q = (cls: string, t: string) => sec.append(p(cls, t));
        if (role === "sheep") {
          q("corners-q", ghost ? "👻 You're asleep (a ghost sheep)" : "🐑 You're a SHEEP");
          q("corners-note", ghost ? "Keep doing tasks to help the sheep win!" : "Do the jobs on your list. Find someone asleep? Face them and press the action button.");
          q("corners-time", `Your tasks: ${myTasks()}/${TASKS_EACH}${myTasks() >= TASKS_EACH ? ` · helping ${acts.help ?? 0}` : ""}`);
        } else {
          q("corners-q", ghost ? "👻🐺 You're a ghost wolf" : "🐺 You're a WOLF (secret!)");
          if (ghost) {
            q("corners-note", `You were voted out, but you can still help the wolves! Answer questions at the work spots: every ${HAUNT_EVERY} right answers make the sheep's lights flicker.`);
            q("corners-time", `👻 ${haunt}/${HAUNT_EVERY}`);
          }
          if (!ghost) {
            const wait = Math.max(g.calm, coolUntil) - now;
            q("corners-note", `Your jobs are pretend: answer ${CHARGE_NEEDED} questions right at them to charge ⚡. Then walk up to a sheep and press Enter (the box says "Say hi": that's your scatter).`);
            q("corners-time", `⚡ ${charge}/${CHARGE_NEEDED}${wait > 0 ? ` · ⏳ ${Math.ceil(wait / 1000)}s` : charge >= CHARGE_NEEDED ? " · Ready!" : ""}`);
            if (mates.length) q("corners-note", `Other wolves: ${mates.map(name).join(", ")}`);
            if (g.fakes?.[me()]) q("corners-note", `🎭 Playing dead: ${Math.max(0, Math.ceil((g.fakes[me()].until - now) / 1000))}s`);
            else if (playDead) q("corners-note", `🎭 Play dead ready (${playDead}): press the action button on an empty spot.`);
            if (snaresHave) q("corners-note", `🪤 Snares to set: ${snaresHave}. At a work spot, press 🪤 Set a snare.`);
          }
        }
        if (secret) q("corners-news", secret);
        L.push(sec);
      }
      L.push(p("corners-time", `⭐ ${stars} · 📢 ${Math.min(alarmCharge, ALARM_CHARGE)}/${ALARM_CHARGE}`), bar());
    } else {
      L.push(p("corners-q", "Opening your secret role..."));
    }
    if (news && !newsQuiet) L.push(p("corners-news", news));
    box.replaceChildren(...L);
    look();
    drawJobs(g);
    inGame(true);
    if (g.state !== "result") revealDone();
    box.hidden = box.hidden || (g.state === "result" && reveal.isConnected);
    // while playing, the box sits off to the side (in the black space beside the 4:3 game); meetings bring it back to the middle
    box.classList.toggle("side", g.state === "play");
    if ((g.state === "meeting" || g.state === "vote" || g.state === "result") && folded !== `${g.id}:${g.state}:${g.meeting?.id ?? ""}`) { folded = `${g.id}:${g.state}:${g.meeting?.id ?? ""}`; boxFold.set(false); }
    if (g.state === "meeting" && g.meeting && chargedFor !== g.meeting.id) { chargedFor = g.meeting.id; alarmCharge = 0; }   // (charge up again after every meeting)
    // the countdown once everyone is spread out
    const left = g.state === "play" ? g.starts - now : -9999;
    const ct = left > 3000 ? "Get ready..." : left > 0 ? String(Math.ceil(left / 1000)) : left > -1200 ? "Go!" : "";
    count.hidden = !ct;
    if (count.textContent !== ct) { count.textContent = ct; if (ct && ct !== "Get ready...") voice.say(ct); }
  }
  // ---- the prompt box (like Fishers of Men): what the action button does right here
  const promptEl = document.createElement("div");
  promptEl.className = "fish-prompt";
  promptEl.hidden = true;
  document.body.append(promptEl);
  const keyName = () => (navigator.getGamepads?.() ?? []).some((x) => x && x.connected) ? "A" : "Enter";
  let promptKey = "";
  function drawPrompt() {
    const g = w();
    const near = play.wolfNear;
    let text = "";
    let off = false;
    if (g && g.state === "play" && role && role !== "late" && !cardOpen && !work && play.now() >= g.starts) {
      const ghost = !!g.asleep[me()];
      const helping = role === "sheep" && myTasks() >= TASKS_EACH;
      if (near === "body") {
        if (ghost) { text = "Ghosts can't call meetings"; off = true; } else text = "Report: call a meeting";
      } else if (near.startsWith("task:")) {
        const st = near.slice(5);
        if (role === "wolf") text = `Do your job: ${st}`;
        else if (helping) { if (acts.tasks[st] || helpedAt.has(st)) { text = "You already helped here"; off = true; } else text = `Help out: ${st}`; }
        else if (!myJobs.includes(st)) { text = "Not one of your jobs"; off = true; }
        else if (acts.tasks[st]) { text = `Done: ${st} ✔`; off = true; }
        else text = `Do your job: ${st}`;
      } else if (near === "well") text = "The well: draw water or ring the alarm";
      else if (near === "shop") text = "Market tent: spend your ⭐";
      else if (near === "player" && !ghost) text = "Say hi 👋";   // (the same for everyone: a wolf's press scatters when ready)
    }
    const k = `${text}|${off}`;
    promptEl.hidden = !text;
    if (k === promptKey) return;
    promptKey = k;
    if (!text) return;
    promptEl.classList.toggle("off", off);
    const key = Object.assign(document.createElement("span"), { className: "fish-key", textContent: off ? "✋" : keyName() });
    const t = Object.assign(document.createElement("span"), { className: "fish-prompt-txt" });
    if (off) t.textContent = text;
    else t.append(Object.assign(document.createElement("small"), { textContent: `Press ${keyName()}` }), Object.assign(document.createElement("b"), { textContent: text }));
    promptEl.replaceChildren(key, t);
  }
  play.onWolfNear = drawPrompt;

  play.onWolves = () => { render(); drawPrompt(); };
  window.setInterval(() => { if (w() && w()!.state !== "done") { render(); drawPrompt(); } else if (!promptEl.hidden) drawPrompt(); }, 250);
}
