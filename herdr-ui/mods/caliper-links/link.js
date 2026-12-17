import { openOverlay } from "herdr";
import { previewPath } from "./paths.js";

export function handleLink(click) {
  const { link, source } = click || {};
  if (link?.kind !== "file" || !source?.terminal || !source.space || source.machine === undefined) return "pass";
  // Herdr supplies verified file paths and parses diagnostic suffixes itself.
  const path = previewPath(link.path, source.cwd);
  if (!path) return "pass";
  const line = Number.isSafeInteger(link.line) && link.line > 0 ? link.line : 1;
  openOverlay({ kind: "window", mod: "caliper-links", key: "caliper-preview", width: 720, height: 540,
    props: { path, line, space: source.space, machine: source.machine, cwd: source.cwd, terminal: source.terminal } });
  return "handled";
}
