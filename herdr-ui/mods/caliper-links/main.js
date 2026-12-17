import { View, div } from "gpui-kit";
import { Button, Editor, EditorState, h_flex, v_flex } from "gpui-base";
import { checking, closeOverlay, focused, panes, props, readTextFile, settings, shared, spaces, terminals, theme } from "herdr";
import { previewPath } from "./paths.js";

function valid(p) {
  const space = spaces().find(s => s.active), focus = focused();
  if (!space || space.id !== p.space || space.machine !== p.machine || focus?.space !== p.space) return false;
  const address = p.worker ? p.session : p.terminal;
  const all = panes(), tabs = new Set(space.tabs.map(t => t.id));
  const pane = all.find(x => x.terminal === address && tabs.has(x.tab));
  const sameHost = id => typeof id === "string" && (id.includes("/") ? id.split("/")[0] : null) === p.machine;
  if (!pane || pane.cwd !== p.cwd || !sameHost(address)) return false;
  if (!p.worker) return Boolean(p.path && previewPath(p.path, p.cwd) === p.path);
  const local = id => p.machine && id.startsWith(`${p.machine}/`) ? id.slice(p.machine.length + 1) : id;
  const live = terminals().filter(t => {
    const label = t.labels?.["herdr.space"], tab = t.labels?.["herdr.tab"];
    return t.state === "live" && sameHost(t.address) && (t.machine === undefined || t.machine === p.machine) &&
      (label == null || label === local(space.id)) && (tab == null || space.tabs.some(x => local(x.id) === tab)) &&
      !all.some(x => x.terminal === t.address && !tabs.has(x.tab));
  });
  const child = live.find(t => t.address === p.worker && t.parent === address);
  const brief = child?.labels?.["caliper.brief"], selected = focus.shown || focus.terminal;
  return typeof brief === "string" && live.some(t => t.address === address && !t.parent) &&
    (selected === address || live.some(t => t.address === selected && t.parent === address)) &&
    brief.replace(/\\/g, "/") === p.path && previewPath(p.path, p.gitDir, true) === p.path;
}

export function lineRange(text, line) {
  let start = 0;
  for (let n = 1; n < line; n++) {
    start = text.indexOf("\n", start) + 1;
    if (!start) return null;
  }
  const end = text.indexOf("\n", start);
  return { start, end: end < 0 ? text.length : end };
}

export default class CaliperPreview extends View {
  init(_props, cx) {
    const p = this.request = props() || {};
    if (checking() || !p.path || !valid(p)) { this.failed = true; return; }
    cx.spawn(async cx => {
      try {
        const raw = await readTextFile(p.path, { on: p.machine });
        if (this.request !== p) return;
        if (!valid(p) || JSON.stringify(p) !== JSON.stringify(props())) { this.failed = true; return; }
        if (typeof raw !== "string" || raw.includes("\0")) { this.failed = true; return; }
        const value = raw.replace(/\r\n/g, "\n"), t = theme();
        const ext = p.path.split(".").pop().toLowerCase();
        const language = ({ md: "markdown", js: "javascript", ts: "typescript", py: "python", rs: "rust" })[ext] || ext;
        this.code = EditorState.new({ value, language, readonly: true, soft_wrap: ext === "md",
          syntax: { keyword: t.ansi5, string: t.ansi2, comment: t.dim, function: t.ansi4, type: t.ansi3, number: t.ansi1, constant: t.ansi6 } });
        if (p.line > 1) {
          const range = lineRange(value, p.line);
          if (range) this.code.set_selected_range(range);
          else this.outside = true;
        }
      } catch {
        this.failed = true;
      } finally {
        if (this.request === p) cx.notify();
      }
    });
  }

  close() {
    this.request = null;
    this.code?.release();
    this.code = null;
  }

  render() {
    const t = theme(), zh = shared("caliper.lang") !== "en", p = props() || {};
    if (this.request && (JSON.stringify(this.request) !== JSON.stringify(p) || !valid(p))) this.close();
    const failed = this.failed || !this.request;
    const path = failed ? "" : p.path;
    const split = path.lastIndexOf("/") + 1;
    const title = failed ? (zh ? "无法预览此文件" : "Preview unavailable") : path.slice(split);
    const heading = h_flex().flex_1().min_w(0).overflow_hidden().items_center().gap(6)
      .tooltip(path || title)
      .child(div().min_w(0).truncate().child(title));
    if (!failed && p.line > 1) heading.child(div().flex_none().child(`:${p.line}`));
    if (split) heading.child(div().flex_1().min_w(0).truncate().text_size(12).text_color(t.muted).child(path.slice(0, split)));
    const font = settings();
    return v_flex().size_full().min_h(0).bg(t.background).text_size(13).text_color(t.foreground)
      .child(h_flex().h(40).flex_none().bg(t.chrome).items_center().px(10).gap(8)
        .child(heading)
        .child(div().flex_none().text_size(12).text_color(t.muted).child(zh ? "只读" : "Read only"))
        .child(Button.new("close").flex_none().px(7).py(4).rounded(5).hover(s => s.bg(t.hover)).cursor_pointer()
          .on_mouse_down("left", (_e, cx) => cx.stop_propagation())
          .on_click(() => { if (p.overlay) closeOverlay(p.overlay); }).child(zh ? "关闭" : "Close")))
      .when(Boolean(this.outside && !failed), el => el.child(div().text_color(t.muted).child(zh ? "行号超出范围" : "Line out of range")))
      .when(!failed, el => el.child(this.code ? Editor.new(this.code).font_family(font.font_family).text_size(font.font_size).flex_1().min_h(0)
        : div().p(12).text_color(t.muted).child(zh ? "加载中…" : "Loading…")));
  }
}
