// Reads the trainer's name out of a save file (Ruby Marshal data) without starting the game, so the
// start-screen lobby can show who's waiting. Only walks the data; nothing is run.

type Val = null | boolean | number | string | Val[] | RObj | Map<Val, Val>;
interface RObj { cls: string; iv: Record<string, Val> }

class Reader {
  private i = 2; // skip the version bytes (4, 8)
  private syms: string[] = [];
  private objs: Val[] = [];
  private utf8 = new TextDecoder();
  constructor(private b: Uint8Array) {}

  private byte() {
    if (this.i >= this.b.length) throw new Error("end of data");
    return this.b[this.i++];
  }
  private int(): number {
    const c = (this.byte() << 24) >> 24; // signed
    if (c === 0) return 0;
    if (c >= 5) return c - 5;
    if (c <= -5) return c + 5;
    let n = 0;
    const len = Math.abs(c);
    for (let k = 0; k < len; k++) n |= this.byte() << (8 * k);
    return c > 0 ? n >>> 0 : n - 2 ** (8 * len);
  }
  private bytes() {
    const n = this.int();
    const s = this.b.subarray(this.i, this.i + n);
    this.i += n;
    return s;
  }
  private sym(): string {
    const t = String.fromCharCode(this.byte());
    if (t === ":") { const s = this.utf8.decode(this.bytes()); this.syms.push(s); return s; }
    if (t === ";") return this.syms[this.int()] ?? "";
    throw new Error("expected a symbol");
  }
  private keep<T extends Val>(v: T): T { this.objs.push(v); return v; }

  read(): Val {
    const t = String.fromCharCode(this.byte());
    switch (t) {
      case "0": return null;
      case "T": return true;
      case "F": return false;
      case "i": return this.int();
      case ":": this.i--; return this.sym();
      case ";": this.i--; return this.sym();
      case "@": return this.objs[this.int()] ?? null;
      case "I": {
        const v = this.read();
        const n = this.int();
        for (let k = 0; k < n; k++) { this.sym(); this.read(); }
        return v;
      }
      case '"': return this.keep(this.utf8.decode(this.bytes()));
      case "f": return this.keep(parseFloat(new TextDecoder("latin1").decode(this.bytes())) || 0);
      case "l": { this.byte(); const n = this.int(); this.i += n * 2; return this.keep(0); }
      case "/": { const s = this.utf8.decode(this.bytes()); this.byte(); return this.keep(s); }
      case "c": case "m": case "M": return this.keep(this.utf8.decode(this.bytes()));
      case "[": {
        const a: Val[] = this.keep([] as Val[]);
        const n = this.int();
        for (let k = 0; k < n; k++) a.push(this.read());
        return a;
      }
      case "{": case "}": {
        const h = this.keep(new Map<Val, Val>());
        const n = this.int();
        for (let k = 0; k < n; k++) { const key = this.read(); h.set(key, this.read()); }
        if (t === "}") this.read();
        return h;
      }
      case "o": case "S": {
        const o: RObj = { cls: "", iv: {} };
        this.keep(o);
        o.cls = this.sym();
        const n = this.int();
        for (let k = 0; k < n; k++) { const key = this.sym(); o.iv[key] = this.read(); }
        return o;
      }
      case "u": { const cls = this.sym(); this.bytes(); return this.keep({ cls, iv: {} }); }
      case "U": { const o: RObj = { cls: "", iv: {} }; this.keep(o); o.cls = this.sym(); o.iv.data = this.read(); return o; }
      case "e": case "C": case "d": { this.sym(); return this.read(); }
      default: throw new Error("unknown Marshal type " + t);
    }
  }
}

export interface SaveInfo {
  name: string;
  /** "boy" or "girl" (the player's character) */
  look: "boy" | "girl";
  /** outfit being worn (0 = everyday clothes) */
  outfit: number;
  /** outfits bought from the Tailor */
  owned: number[];
}

/** What the start screen needs from a save file, or null if there's no save or it can't be read. */
export function saveInfo(save: Uint8Array | null): SaveInfo | null {
  if (!save || save[0] !== 4 || save[1] !== 8) return null;
  try {
    const top = new Reader(save).read();
    const player = top instanceof Map ? top.get("player") : null;
    if (player && typeof player === "object" && "iv" in player) {
      const iv = (player as RObj).iv;
      const n = iv["@name"];
      const owned = Array.isArray(iv["@rtj_outfits"]) ? (iv["@rtj_outfits"] as Val[]).filter((x): x is number => typeof x === "number") : [];
      return {
        name: typeof n === "string" ? n.trim().slice(0, 20) : "",
        look: iv["@character_ID"] === 2 ? "girl" : "boy",
        outfit: typeof iv["@outfit"] === "number" ? (iv["@outfit"] as number) : 0,
        owned,
      };
    }
  } catch (e) {
    console.warn("save: couldn't read", e);
  }
  return null;
}

/** The player's name in a save file, or "" if it can't be found. */
export function trainerName(save: Uint8Array | null): string {
  return saveInfo(save)?.name ?? "";
}
