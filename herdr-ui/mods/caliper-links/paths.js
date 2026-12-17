// No realpath API is available. Accept only normalized, absolute paths under the source folder.
export function previewPath(path, cwd, brief = false) {
  if (typeof path !== "string" || typeof cwd !== "string") return null;
  const clean = value => {
    if (/[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]/.test(value)) return null;
    if (value.startsWith("/") && value.includes("\\")) return null;
    const p = value.replace(/\\/g, "/").replace(/\/$/, "");
    if (!/^(?:[a-z]:)?\/[^/]/i.test(p) || p.slice(2).includes(":")) return null;
    if (p.split("/").some(part => /[. ]$/.test(part) || /^(?:con|prn|aux|nul|com\d|lpt\d)(?:\.|$)/i.test(part))) return null;
    return p;
  };
  const file = clean(path), root = clean(cwd);
  if (!file || !root || !file.startsWith(root + "/")) return null;
  const relative = file.slice(root.length + 1);
  if (brief) return /^caliper-briefs\/[\w.-]+\.md$/i.test(relative) ? file : null;
  if (/(?:^|\/)\.(?:git|ssh|aws|gnupg|env)(?:[./]|$)/i.test(file) || /\/caliper-runs\//i.test(file)) return null;
  return /\.(md|ps1|sh|py|js|ts|tsx|jsx|json|yml|yaml|c|h|cpp|hpp|rs|go|toml|txt)$/i.test(file) ? file : null;
}
