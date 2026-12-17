const TTL = 30 * 60 * 1000;

const order = ["blocked", "working", "done", "idle", "unknown"];

// A hidden child inherits its parent's space. Explicit conflicting placement wins.
export function selectContext(spaces, focus, panes, terminals) {
  const space = spaces.find(s => s.active);
  if (!space || !space.id || focus?.space !== space.id || !focus.terminal) return null;
  const on = space.machine;
  if (on !== null && (typeof on !== "string" || !on)) return null;
  const prefix = on ? `${on}/` : "";
  const local = id => id.startsWith(prefix) ? id.slice(prefix.length) : id;
  const tabs = new Set(space.tabs.map(t => t.id));
  const places = new Map(panes.map(p => [p.terminal, p]));
  const live = new Map();
  for (const t of terminals) {
    const id = t.address;
    if (t.state !== "live" || typeof id !== "string" || !id.startsWith(prefix) || !/^[^/\\\s\x00-\x1f]+$/.test(local(id))) continue;
    if (t.machine !== undefined && t.machine !== on) continue;
    const pane = places.get(id), label = t.labels?.["herdr.space"], tab = t.labels?.["herdr.tab"];
    if ((pane && !tabs.has(pane.tab)) || (label != null && label !== local(space.id)) ||
        (tab != null && !space.tabs.some(x => local(x.id) === tab))) continue;
    live.set(id, { ...t, status: t.status === "error" ? "blocked" : order.includes(t.status) ? t.status : "unknown" });
  }
  const selected = live.get(focus.shown || focus.terminal);
  if (!selected || !live.has(focus.terminal) || (focus.tab && !tabs.has(focus.tab))) return null;
  const lead = selected.parent ? live.get(selected.parent) : selected;
  const pane = places.get(lead?.address);
  if (!lead || lead.parent || !pane || !tabs.has(pane.tab)) return null;
  const session = lead.address;
  const workers = [...live.values()].filter(t => t.parent === session)
    .sort((a, b) => order.indexOf(a.status) - order.indexOf(b.status));
  const cwd = pane.cwd || (session === focus.terminal && !focus.shown && focus.cwd) || lead.cwd || "";
  const key = JSON.stringify([space.id, on, session, cwd]);
  return { key, space: space.id, on, cwd, session, localSession: local(session), lead, workers };
}

export function reportPath(gitDir, session) {
  if (typeof gitDir !== "string" || !session || /[\x00-\x1f]/.test(gitDir)) return null;
  if (gitDir.startsWith("/") && gitDir.includes("\\")) return null;
  const dir = gitDir.replace(/\\/g, "/").replace(/\/$/, "");
  if (!/^(?:[A-Za-z]:)?\/[^/]/.test(dir) || dir.split("/").includes("..")) return null;
  return `${dir}/caliper-runs/${encodeURIComponent(session)}.json`;
}

function reportTime(value) {
  if (typeof value !== "string" || !/^\d{4}-\d\d-\d\dT(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d+)?(?:Z|[+-](?:[01]\d|2[0-3]):[0-5]\d)$/.test(value)) return NaN;
  const day = value.slice(0, 10);
  const utc = new Date(`${day}T00:00:00Z`);
  return Number.isFinite(+utc) && utc.toISOString().startsWith(day) ? Date.parse(value) : NaN;
}

export function parseReport(text, session, now = Date.now()) {
  if (typeof text !== "string" || !session) return null;
  let r;
  try { r = JSON.parse(text); } catch { return null; }
  if (r?.schema !== 1 || r.session !== session || typeof r.runId !== "string" || !r.runId.trim() ||
      typeof r.goal !== "string" || (r.stage !== undefined && typeof r.stage !== "string")) return null;
  const age = now - reportTime(r.updatedAt);
  if (!(age >= 0 && age < TTL)) return null;
  const count = n => Number.isSafeInteger(n) && n >= 0;
  const { review, gates } = r;
  if (review !== undefined && (typeof review?.verdict !== "string" || !count(review.p0) || !count(review.p1))) return null;
  if (gates !== undefined && (!Array.isArray(gates) || !gates.every(g => typeof g?.name === "string" &&
      (g.code === null || Number.isSafeInteger(g.code)) && (g.evidence === undefined || typeof g.evidence === "string")))) return null;
  return r;
}
