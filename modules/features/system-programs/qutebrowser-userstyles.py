#!/usr/bin/env python3
# Convert RebbelPigman/catppuccin-mocha-userstyles (Stylus UserCSS, LESS)
# into qutebrowser Greasemonkey userscripts.
#
# argv: <catppuccin-mocha-userstyles src dir> <catppuccin-userstyles src dir> <outdir>
#
# Each individual/*.user.css becomes catppuccin-<site>.user.js in outdir,
# one per source file, @match/@include covering every @-moz-document
# selector in that file. Runtime picks the matching block(s) and injects
# a <style> per block at document-start.
#
# stylus-catppuccin-mocha.user.css is Stylus extension UI only: skipped.
# Any file whose @import is not the pinned catppuccin/userstyles lib
# (discord.com pulls a theme.css from a different repo) is skipped with
# a warning on stderr rather than guessed at.

import json
import re
import subprocess
import sys
from pathlib import Path

SKIP_FILES = {"stylus-catppuccin-mocha.user.css"}
LIB_IMPORT_RE = re.compile(
    r'@import\s+"https://userstyles\.catppuccin\.com/(lib/[^"]+)"\s*;'
)
REMOTE_IMPORT_RE = re.compile(r"@import\s+(?:url\()?[\"']?https?://")
META_RE = re.compile(r"/\*\s*==UserStyle==(.*?)==/UserStyle==\s*\*/", re.S)
VAR_SELECT_RE = re.compile(
    r'@var\s+select\s+(\w+)\s+"[^"]*"\s*\[([^\]]*)\]'
)
VAR_CHECKBOX_RE = re.compile(r'@var\s+checkbox\s+(\w+)\s+"[^"]*"\s+(\d+)')
NAME_RE = re.compile(r"@name\s+(.+)")


def site_slug(filename: str) -> str:
    return filename.removesuffix("-catppuccin-mocha.user.css")


def parse_metadata(text: str):
    m = META_RE.search(text)
    if not m:
        raise ValueError("no ==UserStyle== block")
    meta = m.group(1)
    body = text[m.end():]
    name_m = NAME_RE.search(meta)
    name = name_m.group(1).strip() if name_m else None
    is_less = bool(re.search(r"@preprocessor\s+less", meta))

    assigns: dict[str, str] = {}
    for var_name, options in VAR_SELECT_RE.findall(meta):
        default_key = None
        for raw in re.findall(r'"([^"]*)"', f"[{options}]"):
            if ":" not in raw:
                continue
            key, label = raw.split(":", 1)
            if label.rstrip().endswith("*"):
                default_key = key.strip()
        if default_key is not None:
            assigns[var_name] = default_key
    for var_name, default_val in VAR_CHECKBOX_RE.findall(meta):
        assigns[var_name] = default_val

    # Mocha everywhere, whatever Stylus had starred.
    assigns["lightFlavor"] = "mocha"
    assigns["darkFlavor"] = "mocha"

    return name, is_less, assigns, body


def rewrite_import(body: str, userstyles_lib_dir: Path) -> str:
    def repl(m: re.Match) -> str:
        rel = m.group(1)
        target = userstyles_lib_dir / rel
        return f'@import "{target}";'

    rewritten = LIB_IMPORT_RE.sub(repl, body)
    if REMOTE_IMPORT_RE.search(rewritten):
        raise ValueError("remote @import left after rewrite (not the pinned lib)")
    return rewritten


def compile_less(body: str, assigns: dict[str, str], lessc: str) -> str:
    preamble = "".join(f"@{k}: {v};\n" for k, v in assigns.items())
    src = preamble + body
    proc = subprocess.run(
        [lessc, "-"],
        input=src,
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise ValueError(f"lessc failed: {proc.stderr.strip()}")
    return proc.stdout


def split_moz_documents(css: str):
    """Yield (selector_list_str, block_css) for each top-level @-moz-document."""
    blocks = []
    for m in re.finditer(r"@-moz-document\s+", css):
        start = m.end()
        brace = css.index("{", start)
        selectors = css[start:brace].strip()
        depth = 1
        i = brace + 1
        while depth:
            if css[i] == "{":
                depth += 1
            elif css[i] == "}":
                depth -= 1
            i += 1
        blocks.append((selectors, css[brace + 1 : i - 1]))
    return blocks


def unescape_css_string(raw: str) -> str:
    return re.sub(r"\\(.)", r"\1", raw)


def parse_selectors(selector_list: str):
    """Split a top-level comma list of domain()/url-prefix()/url()/regexp()."""
    parts = []
    depth = 0
    cur = ""
    for ch in selector_list:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur.strip())
            cur = ""
        else:
            cur += ch
    if cur.strip():
        parts.append(cur.strip())

    out = []
    for part in parts:
        m = re.match(r'(domain|url-prefix|url|regexp)\(\s*"((?:\\.|[^"\\])*)"\s*\)', part)
        if not m:
            raise ValueError(f"unrecognized @-moz-document selector: {part}")
        kind, raw = m.groups()
        out.append((kind, unescape_css_string(raw)))
    return out


def matcher_annotations(kind: str, value: str):
    if kind == "domain":
        return [f"// @match        *://{value}/*", f"// @match        *://*.{value}/*"]
    if kind == "url-prefix":
        return [f"// @match        {value}*"]
    if kind == "url":
        return [f"// @match        {value}"]
    if kind == "regexp":
        return [f"// @include      /{value}/"]
    raise ValueError(kind)


def matcher_js_test(kind: str, value: str) -> str:
    if kind == "domain":
        v = json.dumps(value)
        return f"function (host, href) {{ return host === {v} || host.endsWith('.' + {v}); }}"
    if kind == "url-prefix":
        v = json.dumps(value)
        return f"function (host, href) {{ return href.indexOf({v}) === 0; }}"
    if kind == "url":
        v = json.dumps(value)
        return f"function (host, href) {{ return href === {v}; }}"
    if kind == "regexp":
        pattern = value.replace("/", "\\/")
        return f"function (host, href) {{ return /{pattern}/.test(href); }}"
    raise ValueError(kind)


def build_userscript(name: str, slug: str, blocks) -> str:
    match_lines: list[str] = []
    seen = set()
    for selectors, _css in blocks:
        for kind, value in selectors:
            for line in matcher_annotations(kind, value):
                if line not in seen:
                    seen.add(line)
                    match_lines.append(line)

    header = [
        "// ==UserScript==",
        f"// @name         Catppuccin Mocha \u2014 {name or slug}",
        "// @namespace    denix-qutebrowser",
        "// @version      1.0.0",
        "// @description  Generated from RebbelPigman/catppuccin-mocha-userstyles. Do not edit by hand.",
        *match_lines,
        "// @run-at       document-start",
        "// @grant        none",
        "// ==/UserScript==",
    ]

    entries = []
    for selectors, css in blocks:
        tests = " || ".join(
            f"({matcher_js_test(kind, value)})(host, href)" for kind, value in selectors
        )
        entries.append(
            "    {\n"
            f"      test: function (host, href) {{ return {tests}; }},\n"
            f"      css: {json.dumps(css)}\n"
            "    }"
        )

    body = (
        "(function () {\n"
        '  "use strict";\n'
        "  var blocks = [\n" + ",\n".join(entries) + "\n  ];\n"
        "  var inject = function () {\n"
        "    var host = location.hostname, href = location.href;\n"
        "    blocks.forEach(function (b) {\n"
        "      if (!b.test(host, href)) return;\n"
        '      var style = document.createElement("style");\n'
        "      style.textContent = b.css;\n"
        "      (document.documentElement || document.head).appendChild(style);\n"
        "    });\n"
        "  };\n"
        "  inject();\n"
        "})();\n"
    )

    return "\n".join(header) + "\n" + body


def main():
    mocha_src, userstyles_src, outdir = sys.argv[1:4]
    lessc = sys.argv[4] if len(sys.argv) > 4 else "lessc"

    mocha_src = Path(mocha_src)
    userstyles_lib_dir = Path(userstyles_src)
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    individual = mocha_src / "individual"
    produced = 0
    for path in sorted(individual.glob("*.user.css")):
        if path.name in SKIP_FILES:
            print(f"skip {path.name}: Stylus extension UI only", file=sys.stderr)
            continue

        slug = site_slug(path.name)
        text = path.read_text()
        try:
            name, is_less, assigns, body = parse_metadata(text)
            if is_less:
                body = rewrite_import(body, userstyles_lib_dir)
                compiled = compile_less(body, assigns, lessc)
            else:
                compiled = body
            if REMOTE_IMPORT_RE.search(compiled):
                raise ValueError("remote @import left after rewrite (not the pinned lib)")
            blocks_raw = split_moz_documents(compiled)
            if not blocks_raw:
                raise ValueError("no @-moz-document block found")
            blocks = [(parse_selectors(sel), css) for sel, css in blocks_raw]
        except ValueError as exc:
            print(f"skip {path.name}: {exc}", file=sys.stderr)
            continue

        script = build_userscript(name, slug, blocks)
        out_path = outdir / f"catppuccin-{slug}.user.js"
        out_path.write_text(script)
        produced += 1

    if produced == 0:
        print("no userscripts produced", file=sys.stderr)
        sys.exit(1)
    print(f"wrote {produced} userscripts to {outdir}", file=sys.stderr)


if __name__ == "__main__":
    main()
