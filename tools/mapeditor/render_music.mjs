// Music previews for the Map Editor: renders the first seconds of a MIDI song to WAV with the game soundfont.
// Usage (from the repo root): node tools/mapeditor/render_music.mjs game/soundfont.sf2 SONG.mid OUT.wav 32  → then ffmpeg to OUT_DIR/music/<safe name>.mp3
import fs from "fs";
import path from "path";
import { SpessaSynthProcessor, SpessaSynthSequencer, SoundBankLoader, BasicMIDI } from "spessasynth_core";
const [sfPath, midPath, outWav, secs] = process.argv.slice(2);
const SR = 32000;
const sf = fs.readFileSync(sfPath);
const synth = new SpessaSynthProcessor(SR, { enableEventSystem: false });
synth.soundBankManager.addSoundBank(SoundBankLoader.fromArrayBuffer(sf.buffer.slice(sf.byteOffset, sf.byteOffset + sf.byteLength)), "main");
await synth.processorInitialized;
const seq = new SpessaSynthSequencer(synth);
const mb = fs.readFileSync(midPath);
seq.loadNewSongList([BasicMIDI.fromArrayBuffer(mb.buffer.slice(mb.byteOffset, mb.byteOffset + mb.byteLength))]);
seq.play();
const total = Math.floor(SR * Number(secs));
const L = new Float32Array(total), R = new Float32Array(total);
const B = 128;
for (let i = 0; i < total; i += B) { seq.processTick(); synth.process(L, R, i, Math.min(B, total - i)); }
const buf = Buffer.alloc(44 + total * 4);
buf.write("RIFF", 0); buf.writeUInt32LE(36 + total * 4, 4); buf.write("WAVEfmt ", 8); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(2, 22); buf.writeUInt32LE(SR, 24); buf.writeUInt32LE(SR * 4, 28); buf.writeUInt16LE(4, 32); buf.writeUInt16LE(16, 34); buf.write("data", 36); buf.writeUInt32LE(total * 4, 40);
for (let i = 0; i < total; i++) { buf.writeInt16LE(Math.max(-32768, Math.min(32767, Math.round(L[i] * 32767))), 44 + i * 4); buf.writeInt16LE(Math.max(-32768, Math.min(32767, Math.round(R[i] * 32767))), 46 + i * 4); }
fs.writeFileSync(outWav, buf);
