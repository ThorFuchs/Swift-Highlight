#!/usr/bin/env python3
"""Generate Sources/HighlightKit/Palettes/BuiltInPalettes.swift from highlight.js styles.

Reads CSS from the pinned highlight.js checkout (HIGHLIGHTJS_DIR, commit
08cb242e7d4aee787114eb04cc7ab18314d82f92) and reduces each style to a
CodeRole palette: for every role, the first scope in ROLE_SCOPES that the
style colours supplies the role's style. Re-run after changing the role
mapping or the style list; the output is deterministic.
"""
import os
import re
import subprocess
import sys
from pathlib import Path

PINNED = "08cb242e7d4aee787114eb04cc7ab18314d82f92"
# (Swift name, palette name, CSS file, is dark)
STYLES = [
    ("githubLight", "github-light", "github.css", False),
    ("githubDark", "github-dark", "github-dark.css", True),
    ("githubDarkDimmed", "github-dark-dimmed", "github-dark-dimmed.css", True),
    ("atomOneLight", "atom-one-light", "atom-one-light.css", False),
    ("atomOneDark", "atom-one-dark", "atom-one-dark.css", True),
    ("a11yLight", "a11y-light", "a11y-light.css", False),
    ("a11yDark", "a11y-dark", "a11y-dark.css", True),
    ("nord", "nord", "nord.css", True),
    ("stackOverflowLight", "stackoverflow-light", "stackoverflow-light.css", False),
    ("stackOverflowDark", "stackoverflow-dark", "stackoverflow-dark.css", True),
    ("vs", "vs", "vs.css", False),
    ("vs2015", "vs2015", "vs2015.css", True),
    ("xcode", "xcode", "xcode.css", False),
]
# Preferred source scopes per role, most specific first.
ROLE_SCOPES = [
    ("keyword", ["keyword", "doctag", "template-tag"]),
    ("string", ["string", "char.escape", "meta.string"]),
    ("comment", ["comment"]),
    ("number", ["number"]),
    ("literal", ["literal"]),
    ("type", ["type", "title.class", "built_in"]),
    ("function", ["title.function", "title.function.invoke", "title"]),
    ("title", ["title"]),
    ("variable", ["variable", "template-variable"]),
    ("constant", ["variable.constant", "literal"]),
    ("attribute", ["attr", "attribute", "property"]),
    ("tag", ["tag", "name", "selector-tag"]),
    ("meta", ["meta"]),
    ("operator", ["operator"]),
    ("punctuation", ["punctuation"]),
    ("regexp", ["regexp"]),
    ("symbol", ["symbol"]),
    ("addition", ["addition"]),
    ("deletion", ["deletion"]),
    ("section", ["section"]),
    ("emphasis", ["emphasis"]),
    ("strong", ["strong"]),
    ("link", ["link"]),
    ("quote", ["quote"]),
]
NAMED = {"white": "#ffffff", "black": "#000000", "red": "#ff0000", "green": "#008000", "blue": "#0000ff",
         "navy": "#000080", "gray": "#808080", "grey": "#808080", "purple": "#800080", "teal": "#008080",
         "maroon": "#800000", "olive": "#808000", "silver": "#c0c0c0", "orange": "#ffa500"}


def color(value):
    value = value.strip().lower().replace("!important", "").strip()
    if value in NAMED:
        return NAMED[value]
    m = re.fullmatch(r"#([0-9a-f]{3}|[0-9a-f]{6})", value)
    if m:
        h = m.group(1)
        return "#" + ("".join(c * 2 for c in h) if len(h) == 3 else h)
    m = re.fullmatch(r"rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)", value)
    if m:
        r, g, b = (int(m.group(i)) for i in (1, 2, 3))
        a = m.group(4)
        out = "#%02x%02x%02x" % (r, g, b)
        if a is not None and float(a) < 1:
            out += "%02x" % round(float(a) * 255)
        return out
    return None


def selector_scope(selector):
    selector = selector.strip()
    if selector == ".hljs":
        return ""
    parts = selector.split()
    if len(parts) == 2 and parts[0] == ".hljs-meta":
        parts = [".hljs-meta." + parts[1].removeprefix(".hljs-")]
    if len(parts) != 1 or not parts[0].startswith(".hljs-"):
        return None
    classes = parts[0].split(".")[1:]
    first = classes[0].removeprefix("hljs-")
    rest = [c.rstrip("_") for c in classes[1:]]
    if any(c.startswith("hljs-") for c in rest):
        return None
    return ".".join([first] + rest)


def parse(css):
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    styles = {}
    for selectors, body in re.findall(r"([^{}]+)\{([^{}]*)\}", css):
        decls = {}
        for decl in body.split(";"):
            if ":" in decl:
                key, value = decl.split(":", 1)
                decls[key.strip().lower()] = value.strip()
        style = {}
        if "color" in decls and color(decls["color"]):
            style["color"] = color(decls["color"])
        bg = decls.get("background-color") or decls.get("background")
        if bg and color(bg):
            style["background"] = color(bg)
        if decls.get("font-weight") in ("bold", "700", "600", "bolder"):
            style["bold"] = True
        if decls.get("font-style") == "italic":
            style["italic"] = True
        if "underline" in decls.get("text-decoration", ""):
            style["underline"] = True
        for selector in selectors.split(","):
            scope = selector_scope(selector)
            if scope is None:
                continue
            merged = dict(styles.get(scope, {}))
            merged.update(style)
            styles[scope] = merged
    return styles


def swift_color(hexvalue):
    digits = hexvalue[1:]
    if len(digits) == 8:
        r, g, b, a = (int(digits[i:i + 2], 16) for i in (0, 2, 4, 6))
        return f"CodeColor(red: {r}, green: {g}, blue: {b}, alpha: {a})"
    return f"CodeColor(rgb: 0x{digits.upper()})"


def swift_style(style):
    args = []
    if "color" in style:
        args.append(f"color: {swift_color(style['color'])}")
    if "background" in style:
        args.append(f"background: {swift_color(style['background'])}")
    for trait in ("bold", "italic", "underline"):
        if style.get(trait):
            args.append(f"{trait}: true")
    return "CodeStyle(" + ", ".join(args) + ")"


def main():
    root = Path(__file__).resolve().parent.parent
    reference = Path(os.environ["HIGHLIGHTJS_DIR"]).resolve()
    revision = subprocess.check_output(["git", "-C", str(reference), "rev-parse", "HEAD"], text=True).strip()
    if revision != PINNED:
        sys.exit(f"wrong highlight.js revision: {revision}")
    out = [
        "// Generated by Scripts/generate-palettes.py from highlight.js 11.11.1",
        f"// ({PINNED}) src/styles. Do not edit by hand.",
        "import Foundation",
        "",
        "extension CodePalette {",
    ]
    names = []
    for swift_name, name, filename, dark in STYLES:
        styles = parse((reference / "src/styles" / filename).read_text(encoding="utf-8"))
        base = styles.get("", {})
        fg = base.get("color") or ("#ffffff" if dark else "#000000")
        bg = base.get("background") or ("#000000" if dark else "#ffffff")
        roles = []
        for role, scopes in ROLE_SCOPES:
            for scope in scopes:
                style = styles.get(scope)
                if style and any(k in style for k in ("color", "background", "bold", "italic", "underline")):
                    roles.append((role, style))
                    break
        out.append(f"    /// The `{filename.removesuffix('.css')}` highlight.js style as a role palette.")
        out.append(f"    public static let {swift_name} = CodePalette(")
        out.append(f'        name: "{name}",')
        out.append(f"        isDark: {'true' if dark else 'false'},")
        out.append(f"        foreground: {swift_color(fg)},")
        out.append(f"        background: {swift_color(bg)},")
        out.append("        roles: [")
        for role, style in roles:
            out.append(f"            .{'`operator`' if role == 'operator' else role}: {swift_style(style)},")
        out.append("        ]")
        out.append("    )")
        out.append("")
        names.append(swift_name)
    out.append("    /// Every built-in palette, in a stable order.")
    out.append("    public static let builtIn: [CodePalette] = [")
    for n in names:
        out.append(f"        {n},")
    out.append("    ]")
    out.append("}")
    out.append("")
    target = root / "Sources/HighlightKit/Palettes/BuiltInPalettes.swift"
    target.parent.mkdir(exist_ok=True)
    target.write_text("\n".join(out), encoding="utf-8")
    print(f"wrote {len(names)} palettes to {target.relative_to(root)}")


if __name__ == "__main__":
    main()
