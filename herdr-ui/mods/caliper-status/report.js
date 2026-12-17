import { View } from "gpui-kit";
import { checking, exec, focused, layout, panes, readTextFile, spaces, terminals, window } from "herdr";
import { parseReport, reportPath, selectContext } from "./summary.js";

export function current() {
  return selectContext(spaces(), focused(), panes(), terminals());
}

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children || []) {
    const match = find(child, id);
    if (match) return match;
  }
}

export function drawerOpen() {
  const panel = find(layout(), "panel");
  return panel && !panel.hidden && find(panel, "panel-body")?.active === "caliper";
}

// Hidden blocks stay alive. Discard late results even after a round trip to the same key.
export class ReportView extends View {
  visible() { return drawerOpen(); }

  snapshot(ctx, cx) {
    if (checking() || !ctx?.cwd || !this.visible() || window()?.visible === false) {
      this.close();
      return null;
    }
    if (this.source?.key !== ctx.key) {
      this.close();
      this.source = { key: ctx.key, dir: null, report: null };
      this.load(ctx, cx);
    }
    const r = this.source.report;
    return r && Date.now() < Date.parse(r.updatedAt) + 1800000 ? r : null;
  }

  load(ctx, cx) {
    const source = this.source;
    const active = () => {
      if (source !== this.source) return false;
      if (this.visible() && window()?.visible !== false && current()?.key === ctx.key) return true;
      this.close();
      return false;
    };
    cx.spawn(async cx => {
      const { cwd, on, localSession } = ctx;
      const before = source.dir;
      let report = null;
      try {
        if (!source.dir) {
          const git = await exec("git", ["rev-parse", "--absolute-git-dir"], { cwd, on, timeout: 5000 });
          if (!active() || git.code !== 0) return;
          const dir = git.stdout.replace(/\r?\n$/, "");
          if (!reportPath(dir, localSession)) return;
          source.dir = dir.replace(/\\/g, "/").replace(/\/$/, "");
        }
        const text = await readTextFile(reportPath(source.dir, localSession), { on });
        report = parseReport(text, localSession);
      } catch {
        // A missing repository, unavailable host or unreadable report has no evidence.
      }
      if (!active()) return;
      const changed = before !== source.dir || JSON.stringify(report) !== JSON.stringify(source.report);
      source.report = report;
      if (changed) cx.notify();
      if (!source.dir) return;
      const remaining = report ? Date.parse(report.updatedAt) + 1800000 - Date.now() : Infinity;
      source.timer = cx.timer.after(Math.max(1, Math.min(15000, remaining)), cx => {
        if (!active()) return;
        if (remaining <= 15000) cx.notify();
        this.load(ctx, cx);
      });
    });
  }

  close() {
    this.source?.timer?.cancel();
    this.source = null;
  }
}
