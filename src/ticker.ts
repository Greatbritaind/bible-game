// A steady clock for the teacher's page. Browsers slow down timers in a tab that's in the
// background (down to once a minute), which made game steps (like voting opening) run late when
// the teacher was looking at another window. A timer in a worker keeps its pace.
export function every(fn: () => void, ms: number): () => void {
  try {
    const src = `let t=0;onmessage=(e)=>{clearInterval(t);if(e.data>0)t=setInterval(()=>postMessage(0),e.data)}`;
    const url = URL.createObjectURL(new Blob([src], { type: "text/javascript" }));
    const w = new Worker(url);
    w.onmessage = () => fn();
    w.postMessage(ms);
    return () => { w.postMessage(0); w.terminate(); URL.revokeObjectURL(url); };
  } catch {
    const id = window.setInterval(fn, ms);   // (no workers: the usual timer)
    return () => window.clearInterval(id);
  }
}
