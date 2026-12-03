// Shared by the teacher's page and the projector window: Four Corners corners on the Cana Game
// The Cana Game Corner (map 124) and the Four Corners room (map 136): each quarter of the room's
// floor is an answer. Keep in step with FC_MAP / CORNERS in src/ruby/multiplayer.rb (what students see).
export const GC_MAP = 124;
export const FC_MAP = 136;
export const CORNERS: [number, number, number, number][] = [[3, 4, 8, 7], [10, 4, 15, 7], [3, 9, 8, 12], [10, 9, 15, 12]];
export const CORNER_LABELS = ["🟥 Red", "🟦 Blue", "🟩 Green", "🟨 Yellow"];
/** Which corner a tile is in (-1: none). */
export function cornerOf(x: number, y: number): number {
  return CORNERS.findIndex(([x1, y1, x2, y2]) => x >= x1 && x <= x2 && y >= y1 && y <= y2);
}
/** Picture answers are written [name|label]; show the label (or the name). */
export function answerText(t: string): string {
  const m = /^\[([a-z0-9_]+)(?:\|([^\]]+))?\]$/i.exec(t.trim());
  return m ? (m[2]?.trim() || m[1]) : t;
}
