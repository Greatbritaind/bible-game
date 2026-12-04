// Mixes up the answers of a question every time it is asked, so the right one isn't always in the same
// place (question sets are often written with the right answer first). Answers like "All of the above"
// or "Both A and B" stay where they are, because they only make sense in their spot.
export interface MixQ { q: string; c: string[]; a: number }
const STAYS = /\b(all|none) of (the )?(above|these|them)\b|^both\b|^neither\b|\b[A-D] and [A-D]\b/i;
export function mixAnswers<T extends MixQ>(q: T): T {
  const free = q.c.map((_, i) => i).filter((i) => !STAYS.test(q.c[i]));
  const moved = [...free];
  for (let i = moved.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [moved[i], moved[j]] = [moved[j], moved[i]];
  }
  const order = q.c.map((_, i) => i); // order[newSpot] = old index
  free.forEach((spot, k) => (order[spot] = moved[k]));
  return { ...q, c: order.map((i) => q.c[i]), a: order.indexOf(q.a) };
}
