import { div, svg } from "gpui-kit";
import { Button, h_flex, v_flex } from "gpui-base";
import { theme, shared, setShared, run, openOverlay, agents } from "herdr";
import { current, ReportView } from "./report.js";

const icon = (name, size = 14) => svg(`mods/workspace-chrome/${name}.svg`).size(size);
const line = (gap = 6) => h_flex().items_center().min_w(0).gap(gap);
const dot = color => div().flex_none().size(6).rounded_full().bg(color);
const muted = (t, text) => div().text_size(12).text_color(t.muted).child(text);
const clipped = text => div().flex_1().min_w(0).truncate().tooltip(text).child(text);

function button(id, label, action, t) {
  return Button.new(id).flex().items_center().gap(4).px(6).py(4).rounded(5).cursor_pointer()
    .text_size(12).text_color(t.muted).hover(s => s.bg(t.hover).text_color(t.foreground))
    .on_click(action).child(label);
}

function section(t, title, detail) {
  return line(8).flex_none().pt(5).pb(4)
    .child(div().font_semibold().child(title))
    .child(div().flex_1().h(1).bg(t.border))
    .child(muted(t, detail));
}

function task(t, report, zh) {
  const date = new Date(report.updatedAt);
  const time = [date.getHours(), date.getMinutes()].map(n => String(n).padStart(2, "0")).join(":");
  const meta = line().text_size(12);
  if (report.stage) meta.child(div().min_w(0).truncate().text_color(t.accent).font_semibold()
    .tooltip(report.stage).child(report.stage));
  meta.child(report.goal ? clipped(report.runId).text_color(t.muted) : div().flex_1())
    .child(line(4).flex_none().text_color(t.muted).tooltip(report.updatedAt)
      .child(icon("clock", 12)).child(`${zh ? "上报" : "Reported"} ${time}`));
  return v_flex().flex_none().gap(8).pb(8)
    .child(meta).child(div().text_size(17).font_semibold().child(report.goal || report.runId));
}

function review(t, result, zh) {
  const row = line(10).flex_none().child(muted(t, zh ? "审查" : "Review"))
    .child(clipped(result.verdict).font_semibold());
  for (const [key, count, color] of [["P0", result.p0, t.blocked], ["P1", result.p1, t.working]]) {
    row.child(line(5).flex_none().child(muted(t, key))
      .child(div().font_semibold().text_color(count ? color : t.muted).child(String(count))));
  }
  return row;
}

function gate(t, g, zh) {
  const code = g.code === null ? (zh ? "未报告退出码" : "No exit code") : `${zh ? "退出码" : "Exit"} ${g.code}`;
  const color = g.code === null ? t.muted : g.code === 0 ? t.done : t.blocked;
  const row = v_flex().flex_none().gap(4).py(4)
    .child(line(8).child(clipped(g.name)).child(dot(color)).child(div().flex_none().text_size(12).text_color(color).child(code)));
  if (g.evidence) row.child(muted(t, g.evidence));
  return row;
}

export default class CaliperDeck extends ReportView {
  brief(path) {
    if (!this.source?.dir || typeof path !== "string") return null;
    const normalized = path.replace(/\\/g, "/");
    const root = `${this.source.dir}/caliper-briefs/`;
    return normalized.startsWith(root) && /^[\w.-]+\.md$/i.test(normalized.slice(root.length)) ? normalized : null;
  }

  member(ctx, w, t, zh) {
    const id = w.address, lead = id === ctx.session, tags = w.labels || {};
    const labels = zh ? { blocked: "阻塞", working: "运行中", idle: "空闲", done: "已完成", unknown: "未知" }
      : { blocked: "Blocked", working: "Working", idle: "Idle", done: "Done", unknown: "Unknown" };
    const name = lead ? (zh ? "主控" : "Coordinator") : w.name || w.program?.name || id;
    const meta = [tags["caliper.role"], tags["caliper.tier"], id].filter(Boolean).join("  ·  ");
    const color = t[w.status] || t.dim;
    const row = v_flex().flex_none().gap(2).py(4);
    row.child(line(8).id(`go-${id}`).py(4).rounded(5).cursor_pointer()
      .hover(s => s.bg(t.hover)).tooltip(`${zh ? "查看窗口" : "View terminal"} · ${name}`)
      .on_click(() => {
        const live = current();
        if (live?.key !== ctx.key || (!lead && !live.workers.some(x => x.address === id))) return;
        if (agents().some(a => a.address === id && a.space === ctx.space)) run("agent.focus", { terminal: id });
        else run("terminal.peek", { terminal: id });
      })
      .child(dot(color)).child(clipped(name).font_semibold())
      .child(div().flex_none().text_size(12).text_color(w.status === "blocked" ? color : t.muted).child(labels[w.status]))
      .child(muted(t, "↗")));
    const paths = String(tags["caliper.whitelist"] || "").split(",").map(s => s.trim()).filter(Boolean);
    const expanded = this.expanded.has(id);
    const brief = !lead && this.brief(tags["caliper.brief"]);
    const actions = line(3).pl(14).child(clipped(meta).text_size(12).text_color(t.muted));
    if (paths.length) actions.child(button(`scope-${id}`, icon(expanded ? "chevron-down" : "chevron-right", 12), (_e, cx) => {
      if (expanded) this.expanded.delete(id);
      else this.expanded.add(id);
      cx.notify();
    }, t).flex_none().child(zh ? `${paths.length} 个文件` : `${paths.length} ${paths.length === 1 ? "file" : "files"}`));
    if (brief) actions.child(button(`brief-${id}`, icon("file-text", 13), () => {
      const live = current();
      if (live?.key !== ctx.key || !live.workers.some(x => x.address === id && this.brief(x.labels?.["caliper.brief"]) === brief)) return;
      openOverlay({ kind: "window", mod: "caliper-links", key: "caliper-preview", width: 720, height: 540,
        props: { path: brief, machine: ctx.on, space: ctx.space, session: ctx.session, cwd: ctx.cwd, worker: id, gitDir: this.source.dir } });
    }, t).flex_none().child(zh ? "简报" : "Brief"));
    row.child(actions);
    if (expanded && paths.length) row.child(v_flex().ml(14).mt(4).px(10).py(8).gap(5).rounded(6).bg(t.chrome)
      .children(paths.map(path => muted(t, path))));
    return row;
  }

  render(cx) {
    const t = theme(), zh = shared("caliper.lang") !== "en";
    const ctx = current(), r = this.snapshot(ctx, cx);
    if (this.key !== ctx?.key) {
      this.key = ctx?.key;
      this.expanded = new Set();
    }
    const content = v_flex().id("summary").flex_1().min_h(0).overflow_y_scrollbar().p(16).gap(9);
    if (r) content.child(task(t, r, zh));
    if (ctx && (r || ctx.workers.length)) {
      const rows = ctx.lead.status === "blocked" ? [ctx.lead, ...ctx.workers] : [...ctx.workers, ctx.lead];
      content.child(section(t, zh ? "协作窗口" : "Terminals", String(rows.length)));
      for (const w of rows) content.child(this.member(ctx, w, t, zh));
    } else {
      content.child(v_flex().pt(24).gap(8).items_center().text_color(t.muted)
        .child(icon("layers", 24))
        .child(div().font_semibold().text_color(t.foreground).child(zh ? "暂无协作记录" : "No collaboration yet"))
        .child(muted(t, zh ? "本会话的子窗口和报告会显示在这里" : "Child terminals and reports appear here.")));
    }
    if (r?.review || r?.gates?.length) {
      const count = r.gates?.length || 0;
      const detail = zh ? `验收 ${count} 项` : `${count} ${count === 1 ? "check" : "checks"}`;
      content.child(section(t, zh ? "最近报告" : "Latest report", count ? detail : ""));
      const report = v_flex().flex_none().gap(10).px(12).py(12).rounded(8).bg(t.chrome);
      if (r.review) report.child(review(t, r.review, zh));
      if (r.review && count) report.child(div().h(1).bg(t.border));
      for (const g of r.gates || []) report.child(gate(t, g, zh));
      content.child(report);
    }
    return v_flex().size_full().min_h(0).text_size(13).bg(t.background).text_color(t.foreground)
      .child(line(8).px(14).h(44).flex_none().border_b(1).border_color(t.border)
        .child(line(2).children([8, 14, 6, 10].map(h => div().w(2).h(h).rounded(1).bg(t.accent))))
        .child(div().flex_1().truncate().font_semibold().child(zh ? "Caliper 摘要" : "Caliper summary"))
        .child(button("language", zh ? "EN" : "中文", () => setShared("caliper.lang", zh ? "en" : "zh"), t))
        .child(button("close", icon("x"), () => run("layout.hide", { id: "panel" }), t).tooltip(zh ? "关闭" : "Close")))
      .child(content);
  }
}
