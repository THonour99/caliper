import { div, svg } from "gpui-kit";
import { Button, h_flex } from "gpui-base";
import { layoutOptions, run, shared, theme } from "herdr";
import { current, drawerOpen, ReportView } from "./report.js";

function reportTime(iso) {
  const date = new Date(iso);
  const pad = n => String(n).padStart(2, "0");
  return `${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

export default class CaliperStatus extends ReportView {
  visible() { return layoutOptions().caliper_status !== "hide"; }

  render(cx) {
    const t = theme(), zh = shared("caliper.lang") !== "en", open = drawerOpen();
    const ctx = current(), report = this.snapshot(ctx, cx);
    const workers = ctx?.workers || [];
    const states = zh ? { blocked: "阻塞", working: "运行中", done: "已完成", idle: "空闲", unknown: "未知" }
      : { blocked: "blocked", working: "working", done: "done", idle: "idle", unknown: "unknown" };
    const blocked = ctx?.lead.status === "blocked" && (workers.length > 0 || Boolean(report));
    const info = h_flex().flex_1().min_w(0).overflow_hidden().items_center().gap(10);
    const indicator = (status, label) => h_flex().flex_none().items_center().gap(5)
      .child(div().size(6).rounded(3).bg(t[status] || t.dim))
      .child(label);
    if (blocked) info.child(indicator("blocked", zh ? "主控阻塞" : "Coordinator blocked"));
    for (const [status, label] of Object.entries(states)) {
      const n = workers.filter(w => w.status === status).length;
      if (n) info.child(indicator(status, `${label} ${n}`));
    }
    if (report) {
      if (blocked || workers.length) info.child(div().flex_none().w(1).h(12).bg(t.selected));
      if (report.stage) info.child(div().min_w(0).truncate().text_color(t.foreground).tooltip(report.stage).child(report.stage));
      const goal = report.goal || report.runId;
      info.child(div().flex_1().min_w(0).truncate().tooltip(goal).child(goal))
        .child(div().min_w(0).truncate().tooltip(report.updatedAt)
          .child(`${zh ? "上报" : "Reported"} ${reportTime(report.updatedAt)}`));
    }
    return h_flex().size_full().items_center().gap(10).px(10).bg(t.chrome).text_size(12).text_color(t.muted)
      .child(info)
      .child(Button.new("summary").flex_none().flex().items_center().px(7).py(4).gap(6).rounded(5).cursor_pointer()
        .tooltip(zh ? "Caliper 摘要" : "Caliper summary")
        .when(Boolean(open), el => el.bg(t.selected).text_color(t.foreground))
        .hover(el => el.bg(t.hover).text_color(t.foreground))
        .on_click(() => {
          if (drawerOpen()) run("layout.hide", { id: "panel" });
          else {
            run("layout.select", { stack: "panel-body", child: "caliper" });
            run("layout.show", { id: "panel" });
          }
        })
        .child(svg("mods/workspace-chrome/panel-right.svg").size(13))
        .child("Caliper"));
  }
}
