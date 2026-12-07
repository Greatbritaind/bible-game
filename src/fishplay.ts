// Fishers of Men (students): each student's own game runs here (bait, money, backpack, gear,
// tickets), on top of the fishing maps. The rules are in fish.ts; the teacher's page keeps the clock.
import type { ClassPlay } from "./mp";
import { mixAnswers } from "./mix";
import { ALL_MONS, GEAR, OLD_WAIT_MS, PACKS, SPOTS, TOP_BONUS, TRASH, emptyActs, money, rollCatch, sellPrice, type FishActs, type FishGame, type Mon } from "./fish";

const $ = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const mk = <K extends keyof HTMLElementTagNameMap>(tag: K, cls = "", text = "") => {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text) e.textContent = text;
  return e;
};

/** a Pokémon's picture (from public/fishmons.png: 64x64 each, in ALL_MONS order) */
export function monPic(id: string, px = 64) {
  const d = mk("i", "fish-mon");
  const i = Math.max(0, ALL_MONS.indexOf(id));
  d.style.width = d.style.height = `${px}px`;
  d.style.backgroundImage = "url(fishmons.png)";
  d.style.backgroundSize = `${ALL_MONS.length * px}px ${px}px`;
  d.style.backgroundPosition = `${-i * px}px 0`;
  return d;
}

export function setupFish(play: ClassPlay, voice: { say: (t: string) => void }, label: (t: string) => string) {
  // ---- on screen: bait (top left), money and backpack (top right), the clock, the prompt box
  const hud = mk("div", "fish-hud");
  hud.hidden = true;
  const baitEl = mk("div", "fish-pill fish-bait");
  const moneyEl = mk("div", "fish-pill fish-money");
  const timeEl = mk("div", "fish-pill fish-time");
  hud.append(baitEl, timeEl, moneyEl);
  const prompt = mk("div", "fish-prompt");
  prompt.hidden = true;
  const card = mk("div", "wolf-card fish-card");
  card.hidden = true;
  const toastEl = mk("div", "fish-toast");
  toastEl.hidden = true;
  // (the catch, shown for a moment when the rod comes in by itself)
  const catchEl = mk("div", "fish-catch");
  catchEl.hidden = true;
  let catchTimer = 0;
  document.body.append(hud, prompt, card, toastEl, catchEl);

  let gid = "";
  let acts: FishActs | null = null;
  let casting = false;
  let pending: Mon | null | undefined;
  let cardOpen = false;
  let cardClose: (() => void) | null = null;
  let toastTimer = 0;
  let saveTimer = 0;
  let overFor = "";
  const g = () => play.fish;
  const opts = () => g()?.opts;
  const capacity = () => PACKS[acts?.packLv ?? 0].n;
  const baitPer = () => opts()?.bait ?? 2;
  const has = (id: string) => !!acts?.gear.includes(id);
  const price = (base: number) => sellPrice(base, opts()!, acts?.gear ?? []);
  const save = () => {
    clearTimeout(saveTimer);
    saveTimer = window.setTimeout(() => { if (gid && acts) void play.fishSave(gid, acts); }, 400);
  };
  const toast = (t: string, ms = 3500) => {
    toastEl.textContent = t;
    toastEl.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => (toastEl.hidden = true), ms);
    voice.say(t.replace(/[^\p{L}\p{N}\s!.,'?$]/gu, ""));
  };
  const focusGame = () => $<HTMLCanvasElement>("screen")?.focus();
  const inGame = () => !!acts && !!g() && g()!.state === "play" && g()!.id === gid && play.fishOn();
  const key = () => (navigator.getGamepads?.() ?? []).some((p) => p && p.connected) ? "A" : "Enter";

  async function startGame(f: FishGame) {
    gid = f.id;
    acts = emptyActs(play.myName, f.opts);
    casting = false;
    rodOut = false;
    play.fishStop();
    pending = undefined;
    // came back after a reload: pick up where they were
    const old = await play.fishLoad(f.id);
    if (gid !== f.id) return;
    if (old && typeof old === "object") acts = { ...emptyActs(play.myName, f.opts), ...old, pack: Array.isArray(old.pack) ? old.pack : [], tickets: Array.isArray(old.tickets) ? old.tickets : [148], gear: Array.isArray(old.gear) ? old.gear : [], miss: old.miss ?? {} };
    acts.n = play.myName;
    // (no character screen in Fishers: everyone fishes as their own trainer, the only look with a
    // fishing animation)
    play.fishRun(acts.gear.includes("run"));
    save();
    render();
  }

  // ---- the question stand: one question after another; right answers give bait
  let lastQ = -1;
  function pickQ(n: number) {
    const missed = Object.keys(acts?.miss ?? {}).map(Number).filter((x) => x !== lastQ && x < n);
    lastQ = missed.length && Math.random() < 0.4 ? missed[Math.floor(Math.random() * missed.length)] : n > 1 ? (() => { let i; do i = Math.floor(Math.random() * n); while (i === lastQ); return i; })() : 0;
    return lastQ;
  }
  function stand() {
    const f = g();
    if (!f || !acts || !f.qs.length) { play.gcClosed(false); return; }
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const next = () => {
      if (!cardOpen || !acts) return;
      const qi = pickQ(f.qs.length);
      const q = mixAnswers(f.qs[qi]);
      const list = mk("div", "wolf-card-answers");
      const msg = mk("p", "wolf-card-msg", `Each right answer gives ${baitPer()} bait. You have 🪱 ${acts.bait}.`);
      q.c.forEach((c, i) => {
        const b = mk("button", `wolf-ans wa${i}`, label(c));
        b.type = "button";
        b.onclick = () => {
          if (!acts) return;
          list.querySelectorAll("button").forEach((y) => ((y as HTMLButtonElement).disabled = true));
          acts.q++;
          if (i === q.a) {
            b.classList.add("right");
            acts.r++;
            acts.bait += baitPer();
            const coins = opts()?.coins ?? 0;
            if (coins > 0) { play.payCoins(coins); acts.paid += coins; }
            msg.textContent = `✔ Right! +${baitPer()} bait (🪱 ${acts.bait})`;
            voice.say("Right!");
            save();
            render();
            setTimeout(next, 900);
          } else {
            b.classList.add("wrong");
            acts.miss[String(qi)] = (acts.miss[String(qi)] ?? 0) + 1;
            save();
            const good = list.querySelectorAll("button")[q.a];
            if (good) { good.classList.add("answer"); good.textContent = `✔ ${good.textContent}`; }
            msg.textContent = `✗ Not quite. The answer is: ${label(q.c[q.a])}.`;
            voice.say(`Not quite. The answer is ${label(q.c[q.a])}.`);
            const wait = (opts()?.wait ?? 5) * 1000;
            const goOn = () => {
              x.disabled = false;
              const ok = mk("button", "pack-ok", "Next question");
              ok.type = "button";
              ok.onclick = next;
              card.append(ok);
              ok.focus();
            };
            if (wait > 0) {
              // a short wait (so the right answer gets read), with a bar that fills up
              x.disabled = true;
              const bar = mk("div", "wolf-wait");
              const fill = mk("i");
              fill.style.animationDuration = `${wait}ms`;
              bar.append(fill);
              card.append(bar);
              setTimeout(() => { if (!bar.isConnected) return; bar.remove(); goOn(); }, wait);
            } else goOn();
          }
        };
        list.append(b);
      });
      card.replaceChildren(x, mk("p", "wolf-card-title", "❓ Question stand"), mk("p", "wolf-card-q", q.q), list, msg, mk("p", "wolf-card-keys", "⌨ Press 1–4 to answer"));
      voice.say(`${q.q} ... ${q.c.map((c) => label(c)).join(". ")}`);
    };
    next();
    card.hidden = false;
  }

  // ---- the fish market: sell the whole backpack (rate < 1: the Magdala fish salter, who buys on the
  // island so they don't have to sail back, but pays less than Capernaum's market)
  const SALTER_RATE = 0.8;
  function market(rate = 1) {
    if (!acts) { play.gcClosed(false); return; }
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const draw = () => {
      if (!acts) return;
      const o = opts()!;
      const groups = new Map<string, { n: number; p: number }>();
      for (const it of acts.pack) { const k = groups.get(it.id) ?? { n: 0, p: 0 }; k.n++; k.p += Math.round(sellPrice(it.p, o, acts.gear) * rate); groups.set(it.id, k); }
      const total = [...groups.values()].reduce((s, v) => s + v.p, 0);
      const list = mk("div", "fish-sell");
      for (const [id, v] of groups) {
        const row = mk("div", "fish-sell-row");
        const nm = SPOTS.flatMap((s) => s.mons).find((mm) => mm.id === id)?.name ?? id;
        row.append(monPic(id, 40), mk("b", "", `${nm} × ${v.n}`), mk("em", "", money(v.p)));
        list.append(row);
      }
      // Selling takes a 2-second hold (Enter, or the mouse held down on the button) with a bar that
      // fills up: let go early and nothing is sold. No selling a whole backpack by an accidental tap.
      const sell = mk("button", "fish-go hold");
      sell.type = "button";
      sell.disabled = !total;
      const bar = mk("span", "fish-hold-bar");
      sell.append(bar, mk("span", "fish-hold-text", total ? `💰 Hold Enter to sell all for ${money(total)}` : "Nothing to sell yet"));
      const finish = () => {
        if (!acts || !cardOpen || card.hidden) return;
        acts.money += total;
        acts.earned += total;
        acts.pack = [];
        save();
        close();
        toast(`💰 Sold for ${money(total)}! You have ${money(acts.money)}.`);
      };
      let t0 = 0, raf = 0;
      const tick = () => {
        const f = Math.min(1, (performance.now() - t0) / 2000);
        bar.style.width = `${f * 100}%`;
        if (f < 1) { raf = requestAnimationFrame(tick); return; }
        raf = 0;
        finish();
      };
      const start = () => { if (sell.disabled || raf) return; t0 = performance.now(); raf = requestAnimationFrame(tick); };
      const cancel = () => { if (!raf) return; cancelAnimationFrame(raf); raf = 0; bar.style.width = "0"; };
      sell.addEventListener("holdstart", start);
      sell.addEventListener("holdend", cancel);
      sell.onpointerdown = (e) => { e.preventDefault(); start(); };
      sell.onpointerup = cancel;
      sell.onpointerleave = cancel;
      sell.onpointercancel = cancel;
      card.replaceChildren(x, mk("p", "wolf-card-title", rate < 1 ? "🧂 Fish salter" : "🐟 Fish market"), mk("p", "wolf-card-q", `Your backpack: ${acts.pack.length}/${capacity()}`), list, sell,
        mk("p", "wolf-card-msg", total ? (rate < 1 ? "He pays less than the market at Capernaum. Keep holding until the bar is full." : "Keep holding until the bar is full.") : "Catch Pokémon at the water, then bring them here."));
      sell.focus();
    };
    draw();
    card.hidden = false;
    voice.say(rate < 1 ? "The fish salter." : "The fish market.");
  }

  // ---- the gear shop: the next backpack, rod and bait each
  function shop() {
    if (!acts) { play.gcClosed(false); return; }
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const item = (name: string, what: string, price: number | null, buy: () => void) => {
      const b = mk("button", "wolf-item");
      b.type = "button";
      b.append(mk("b", "", name), mk("span", "", what), mk("em", "", price === null ? "✔ Yours" : money(price)));
      b.disabled = price === null || (acts?.money ?? 0) < price;
      b.onclick = () => {
        if (!acts || price === null || acts.money < price) return;
        acts.money -= price;
        buy();
        save();
        voice.say(`Bought the ${name}!`);
        render();
        draw();
      };
      return b;
    };
    const draw = () => {
      if (!acts) return;
      const a = acts;
      const list = mk("div", "wolf-shop");
      const np = PACKS[a.packLv + 1];
      list.append(item(np ? `🎒 ${np.name}` : `🎒 ${PACKS[a.packLv].name}`, np ? `Holds ${np.n} Pokémon (now ${PACKS[a.packLv].n}).` : `Holds ${PACKS[a.packLv].n} Pokémon.`, np ? np.price : null, () => { a.packLv++; }));
      for (const gr of GEAR) list.append(item(`${gr.e} ${gr.name}`, gr.what, a.gear.includes(gr.id) ? null : gr.price, () => { a.gear.push(gr.id); if (gr.id === "run") play.fishRun(true); }));
      card.replaceChildren(x, mk("p", "wolf-card-title", "🛒 Gear shop"), mk("p", "wolf-card-q", `You have ${money(a.money)}`), list,
        mk("p", "wolf-card-msg", `Backpack: holds ${PACKS[a.packLv].n}`));
    };
    draw();
    card.hidden = false;
    voice.say("The gear shop.");
  }

  // ---- the dock: boat tickets and rides
  function dock() {
    if (!acts) { play.gcClosed(false); return; }
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const draw = () => {
      if (!acts) return;
      const a = acts;
      const here = play.map;
      const list = mk("div", "wolf-shop");
      SPOTS.slice(0, (opts()?.spots ?? 4) + 1).forEach((s) => {
        const b = mk("button", "wolf-item");
        b.type = "button";
        const has = a.tickets.includes(s.map);
        const best = s.mons.reduce((t, mm) => (mm.price > t.price ? mm : t), s.mons[0]);
        b.append(mk("b", "", `⛵ ${s.name}`), mk("span", "", s.map === 148 ? "The fish market and gear shop are here." : `Up to ${best.name} (${money(price(best.price))})`),
          mk("em", "", s.map === here ? "You're here" : has ? "Go" : money(s.ticket)));
        b.disabled = s.map === here || (!has && a.money < s.ticket);
        b.onclick = () => {
          if (s.map === here) return;
          if (!has) {
            if (a.money < s.ticket) return;
            a.money -= s.ticket;
            a.tickets.push(s.map);
            save();
            render();
          }
          close();
          toast(`⛵ Sailing to ${s.name}...`, 2500);
          play.fishTravel(s.map);
        };
        list.append(b);
      });
      card.replaceChildren(x, mk("p", "wolf-card-title", "⛵ The dock"), mk("p", "wolf-card-q", `You have ${money(a.money)}`), list,
        mk("p", "wolf-card-msg", "A ticket is yours for the whole game. The fish market is only at Capernaum Shore!"));
    };
    draw();
    card.hidden = false;
    voice.say("The dock. Where do you want to go?");
  }

  // ---- a boat to one shore ("Boat to Magdala"): buy the ticket (once) and go
  const boatSpot = (what: string) => SPOTS.find((x) => x.name.toLowerCase() === what.slice(5).trim().toLowerCase());
  function boat(what: string) {
    const s = boatSpot(what);
    if (!acts || !s) { play.gcClosed(false); return; }
    const a = acts;
    const open = SPOTS.indexOf(s) <= (opts()?.spots ?? 4);
    cardOpen = true;
    const close = () => { cardOpen = false; card.hidden = true; cardClose = null; play.gcClosed(false); focusGame(); render(); };
    cardClose = close;
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = close;
    const has = a.tickets.includes(s.map);
    const best = s.mons.reduce((t, mm) => (mm.price > t.price ? mm : t), s.mons[0]);
    const go = mk("button", "fish-go", !open ? "Closed today" : has ? `⛵ Sail to ${s.name}` : `⛵ Buy a ticket and go · ${money(s.ticket)}`);
    go.type = "button";
    go.disabled = !open || (!has && a.money < s.ticket);
    go.onclick = () => {
      if (!has) {
        if (a.money < s.ticket) return;
        a.money -= s.ticket;
        a.tickets.push(s.map);
        save();
      }
      close();
      toast(`⛵ Sailing to ${s.name}...`, 2500);
      play.fishTravel(s.map);
    };
    card.replaceChildren(x, mk("p", "wolf-card-title", `⛵ The boat to ${s.name}`),
      mk("p", "wolf-card-q", has ? "You have a ticket!" : `Ticket: ${money(s.ticket)} · You have ${money(a.money)}`),
      mk("p", "wolf-card-msg", !open ? "Your teacher closed this shore for today." : `Pokémon there are worth up to ${money(price(best.price))} (${best.name}). Remember: you sell them back here!`), go);
    card.hidden = false;
    go.focus();
    voice.say(`The boat to ${s.name}.`);
  }

  // ---- casting: the page decides the catch; the game plays the rod
  // Fishing (Britain, Dec 7): Enter casts (the game plays the rod going out), a wait, then a box
  // says what they got, with Fish again (the line stays in the water: no new cast) or Stop (the rod
  // comes in). No "!".
  let rodOut = false;
  const JAR_CHANCE = 0.06;
  /** why they can't cast right now ("" = they can) */
  const cantCast = () => !acts ? "The game is over." : acts.bait <= 0 ? "You're out of bait. Answer questions at the stand ❓"
    : acts.pack.length >= capacity() ? "Your backpack is full. Take your catch to the fish market at Capernaum Shore 🐟" : "";
  function cast() {
    if (!acts || casting || !inGame()) return;
    const no = cantCast();
    if (no) { toast(no); if (rodOut) reelIn(); return; }
    acts.bait--;
    casting = true;
    rodOut = true;
    pending = rollCatch(play.map, has("rod"));
    const wait = has("fast") ? 150 : OLD_WAIT_MS[0] + Math.random() * (OLD_WAIT_MS[1] - OLD_WAIT_MS[0]);
    save();
    render();
    play.fishCast(Math.round(wait), true);
    // (in case the game never answers)
    window.setTimeout(() => { if (casting) landed(); }, wait + 4000);
  }
  function reelIn() {
    rodOut = false;
    play.fishStop();
    render();
  }
  function landed() {
    if (!casting) return;
    casting = false;
    const got = pending;
    pending = undefined;
    if (got === undefined || !acts || !inGame()) { reelIn(); return; }
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    const body = mk("div", "fish-got");
    if (got === null) {
      const t = TRASH[Math.floor(Math.random() * TRASH.length)];
      body.append(mk("span", "fish-trash", t.e), mk("b", "", `You pulled up ${t.name}.`), mk("span", "", "It's trash. Better luck next time!"));
      voice.say(`You pulled up ${t.name}.`);
    } else {
      const p = price(got.price);
      acts.pack.push({ id: got.id, p: got.price });
      acts.caught++;
      if (!acts.best || got.price > acts.best.p) acts.best = { id: got.id, p: got.price };
      body.append(monPic(got.id, 96), mk("b", "", `${got.tier === 2 ? "✨ " : ""}You caught a ${got.name}!`), mk("span", "", `Worth ${money(p)} · Backpack ${acts.pack.length}/${capacity()}`));
      voice.say(`You caught a ${got.name}!`);
      save();
    }
    // rare find: a jar of old coins (worth twice this spot's best fish)
    if (Math.random() < JAR_CHANCE) {
      const spot = SPOTS.find((x) => x.map === play.map) ?? SPOTS[0];
      const v = price(Math.max(...spot.mons.map((mm) => mm.price)) * 2);
      acts.money += v;
      acts.earned += v;
      body.append(mk("span", "fish-jar", `🏺 Rare find! A jar of old coins: +${money(v)}`));
      voice.say(`Rare find! A jar of old coins!`);
      save();
    }
    const no = cantCast();
    if (no) {
      // out of bait or a full backpack: the rod comes in by itself, and the catch shows for a moment
      reelIn();
      catchEl.replaceChildren(...body.childNodes, mk("span", "fish-catch-why", no.replace(/ [^ ]*$/u, "")));
      catchEl.classList.remove("go");
      catchEl.hidden = false;
      void catchEl.offsetWidth;
      catchEl.classList.add("go");
      clearTimeout(catchTimer);
      catchTimer = window.setTimeout(() => (catchEl.hidden = true), 3500);
      render();
      return;
    }
    const again = mk("button", "fish-go", "🎣 Fish again");
    again.type = "button";
    again.disabled = !!no;
    const stop = mk("button", "fish-stop", "Stop");
    stop.type = "button";
    let done = false;
    const finish = (more: boolean) => {
      if (done) return;
      done = true;
      cardOpen = false;
      cardClose = null;
      card.hidden = true;
      focusGame();
      if (more) cast(); else reelIn();
      render();
    };
    again.onclick = () => finish(true);
    stop.onclick = () => finish(false);
    x.onclick = () => finish(false);
    const btns = mk("div", "fish-got-btns");
    btns.append(again, stop);
    cardOpen = true;
    cardClose = () => finish(false);
    card.replaceChildren(x, mk("p", "wolf-card-title", "🎣 Fishing"), body, btns,
      mk("p", "wolf-card-msg", no || `🪱 Bait left: ${acts.bait}`));
    card.hidden = false;
    (no ? stop : again).focus();
    render();
  }

  play.onFishUse = (what) => {
    if (!inGame()) { if (what !== "water") play.gcClosed(false); return; }
    if (what === "water") cast();
    else if (what === "stand") stand();
    else if (what === "market") market();
    else if (what === "salter") market(SALTER_RATE);
    else if (what === "shop") shop();
    else if (what === "dock") dock();
    else if (what.startsWith("boat:")) boat(what);
    else play.gcClosed(false);
  };
  play.onFishLanded = () => landed();
  play.onFishNear = () => render();
  play.onFishArrive = (map) => {
    if (!acts) return;
    acts.spot = map;
    if (!acts.tickets.includes(map)) acts.tickets.push(map);
    save();
    render();
  };
  play.closers.push(() => { if (!card.hidden && cardClose) cardClose(); });

  // ---- the end: everyone's money, the top 3 bonus
  function gameOver(f: FishGame) {
    if (overFor === f.id || !acts) return;
    overFor = f.id;
    if (cardOpen && cardClose) cardClose();
    const place = f.top.indexOf(play.uid);
    const paidKey = `fishTop:${f.id}`;
    let already = false;
    try { already = sessionStorage.getItem(paidKey) === "1"; sessionStorage.setItem(paidKey, "1"); } catch { /* ignore */ }
    if (place >= 0 && !already) play.payCoins(TOP_BONUS[place]);
    const rank = f.board.findIndex((r) => r.u === play.uid);
    const x = mk("button", "wolf-card-x", "✕");
    x.type = "button";
    x.onclick = () => { card.hidden = true; focusGame(); };
    const podium = mk("div", "fish-podium");
    f.top.forEach((u, i) => {
      const r = f.board.find((y) => y.u === u);
      podium.append(mk("p", `fish-place p${i}`, `${["🥇", "🥈", "🥉"][i]} ${r?.n ?? "?"} · ${money(r?.e ?? 0)}`));
    });
    card.replaceChildren(x, mk("p", "wolf-card-title", "🎣 Fishers of Men"), mk("p", "wolf-card-q", "Time's up!"), podium,
      mk("p", "wolf-card-msg", `You earned ${money(acts.earned)}${rank >= 0 ? ` (#${rank + 1} of ${f.board.length})` : ""} and caught ${acts.caught} Pokémon.${place >= 0 ? ` Top 3 bonus: +${TOP_BONUS[place]} coins!` : ""}`),
      mk("p", "corners-note", "Everyone goes back to the Bet Midrash in a moment."));
    card.hidden = false;
    voice.say(place >= 0 ? `Time's up! You came in number ${place + 1}!` : "Time's up!");
    window.setTimeout(() => { if (overFor === f.id) card.hidden = true; }, 11000);
  }

  // ---- drawing
  function render() {
    const f = g();
    const on = !!f && f.state === "play" && play.fishOn() && !!acts && f.id === gid;
    if (on) document.body.classList.add("in-class-game");
    else if (!play.wolves || play.wolves.state === "done") document.body.classList.remove("in-class-game");
    hud.hidden = !on;
    if (!on || !acts) { prompt.hidden = true; return; }
    baitEl.textContent = `🪱 Bait: ${acts.bait}`;
    moneyEl.replaceChildren(mk("b", "", `💰 ${money(acts.money)}`), mk("small", "", `🎒 ${acts.pack.length}/${capacity()}`));
    const left = f.ends ? Math.max(0, Math.ceil((f.ends - play.now()) / 1000)) : -1;
    timeEl.hidden = left < 0;
    timeEl.textContent = left >= 0 ? `⏱ ${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}` : "";
    timeEl.classList.toggle("low", left >= 0 && left <= 60);
    // the prompt box
    const near = play.fishNear;
    let text = "";
    let off = false;
    if (near === "water") {
      if (casting) { text = "Fishing..."; off = true; }
      else if (acts.bait <= 0) { text = "Out of bait: answer questions at the stand"; off = true; }
      else if (acts.pack.length >= capacity()) { text = "Backpack full: sell at the fish market"; off = true; }
      else text = "Cast your rod";
    } else if (near === "stand") text = "Answer questions for bait";
    else if (near === "market") {
      const total = acts.pack.reduce((s, it) => s + sellPrice(it.p, f.opts, acts!.gear), 0);
      text = acts.pack.length ? `Sell ${acts.pack.length} for ${money(total)}` : "Fish market (nothing to sell yet)";
    } else if (near === "salter") {
      const total = acts.pack.reduce((s, it) => s + Math.round(sellPrice(it.p, f.opts, acts!.gear) * SALTER_RATE), 0);
      text = acts.pack.length ? `Fish salter: sell ${acts.pack.length} for ${money(total)}` : "Fish salter (nothing to sell yet)";
    } else if (near === "shop") text = "Gear shop";
    else if (near === "dock") text = "Take the boat";
    else if (near.startsWith("boat:")) {
      const s2 = boatSpot(near);
      if (s2) text = acts.tickets.includes(s2.map) ? `Sail to ${s2.name}` : `Boat to ${s2.name} (ticket ${money(s2.ticket)})`;
    }
    prompt.hidden = !text || cardOpen;
    if (text) {
      prompt.classList.toggle("off", off);
      prompt.replaceChildren(mk("span", "fish-key", off ? "✋" : key()), mk("span", "fish-prompt-txt", off ? text : ""));
      if (!off) { const t = prompt.lastChild as HTMLElement; t.replaceChildren(mk("small", "", `Press ${key()}`), mk("b", "", text)); }
    }
  }

  play.onFish = () => {
    const f = g();
    if (f && f.state === "play" && f.id !== gid && play.fishLate !== f.id) void startGame(f);
    if (f && f.state === "done" && f.id === gid) gameOver(f);
    if (play.fishLate && f && play.fishLate === f.id && f.state === "play" && !toastEl.textContent?.includes("already")) toast("Fishers of Men already started. Watch the projector!", 6000);
    render();
  };
  setInterval(() => { if (!hud.hidden) render(); }, 1000);
}
