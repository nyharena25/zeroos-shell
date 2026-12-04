#!/usr/bin/env python3
"""Write the four ZeroOS Aurorae window decorations from the theme palettes.

Theme version 2 (ZeroOS zeroos-theme.md section 17.1, OS-213, OS-223): a 34 px titlebar, 10 px
rounded corners, the application icon on the left (KWin's menu button) and minimise, maximise
and close on the right, drawn as geometric glyphs. One decoration per global theme, named
ZeroOSCarbon, ZeroOSLight, ZeroOSNord and ZeroOSViolet, in theme/aurorae/. KWin selects one
with [org.kde.kdecoration2] library=org.kde.kwin.aurorae, theme=__aurorae__svg__<name>.

Files of one decoration (the names KWin's Aurorae engine reads, checked in its QML and plugin
in Plasma 6.8.3): <name>rc (layout), decoration.svg (frame elements with the prefixes
decoration, decoration-inactive, decoration-maximized, decoration-maximized-inactive), one SVG
per button (close, minimize, maximize, restore) with the prefixes active, hover, pressed,
inactive, and metadata.desktop.

The written files are committed and may be edited by hand afterwards (OS-67).
Usage: make-aurorae.py REPO_ROOT
"""
import importlib.util
import os
import sys

RADIUS = 10       # corner radius, px (owner's design, section 1)
TITLE = 34        # titlebar height, px
BUTTON = 22       # button size, px
EDGE = 1          # visible border, px


def load_palettes(root):
    """Return the THEMES palettes of tools/make-colors.py, the single colour source."""
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("make_colors", os.path.join(root, "tools/make-colors.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.THEMES


def blend(a, b, t):
    """Mix two '#rrggbb' colours: t=0 gives a, t=1 gives b."""
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ca, cb))


def frame(prefix, fill, line, rounded):
    """Return the SVG groups of one nine-part frame.

    Corners are RADIUS×RADIUS (rounded, with a 1 px outline following the curve) or 1×1 square
    (maximized); edges carry the 1 px outline; the centre is the fill. The frame is drawn behind
    the whole window and KWin draws the client inside the borders, so only the titlebar, the
    corners and the outline stay visible. Each group starts with a transparent rectangle that
    fixes its bounding box, which is how the frame engine measures the part.
    """
    ox = {"decoration": 0, "decoration-inactive": 40, "decoration-maximized": 80,
          "decoration-maximized-inactive": 120}[prefix]
    r = RADIUS if rounded else 1
    edge = line if rounded else fill
    out = []

    def part(name, x, y, w, h, body):
        out.append(f'<g id="{prefix}-{name}"><rect x="{x}" y="{y}" width="{w}" height="{h}" '
                   f'fill="{fill}" fill-opacity="0"/>{body}</g>')

    def corner(name, x, y, cx, cy, a, b):
        # Quarter disc of radius r in the outline colour, then radius r-1 in the fill colour.
        if not rounded:
            part(name, x, y, 1, 1, f'<rect x="{x}" y="{y}" width="1" height="1" fill="{fill}"/>')
            return
        k = (r - EDGE) / r
        ia = (cx + (a[0] - cx) * k, cy + (a[1] - cy) * k)
        ib = (cx + (b[0] - cx) * k, cy + (b[1] - cy) * k)
        part(name, x, y, r, r,
             f'<path d="M{cx},{cy} L{a[0]},{a[1]} A{r},{r} 0 0 1 {b[0]},{b[1]} Z" fill="{line}"/>'
             f'<path d="M{cx},{cy} L{ia[0]:.3f},{ia[1]:.3f} A{r - EDGE},{r - EDGE} 0 0 1 '
             f'{ib[0]:.3f},{ib[1]:.3f} Z" fill="{fill}"/>')

    s = r + 1   # spacing between corner boxes
    corner("topleft", ox, 0, ox + r, r, (ox, r), (ox + r, 0))
    corner("topright", ox + s, 0, ox + s, r, (ox + s, 0), (ox + s + r, r))
    corner("bottomright", ox + s, s, ox + s, s, (ox + s + r, s), (ox + s, s + r))
    corner("bottomleft", ox, s, ox + r, s, (ox + r, s + r), (ox, s))
    y = 60
    part("top", ox, y, 1, r, f'<rect x="{ox}" y="{y}" width="1" height="{r}" fill="{fill}"/>'
         f'<rect x="{ox}" y="{y}" width="1" height="{EDGE}" fill="{edge}"/>')
    part("bottom", ox + 2, y, 1, r, f'<rect x="{ox + 2}" y="{y}" width="1" height="{r}" fill="{fill}"/>'
         f'<rect x="{ox + 2}" y="{y + r - EDGE}" width="1" height="{EDGE}" fill="{edge}"/>')
    part("left", ox, y + 20, r, 1, f'<rect x="{ox}" y="{y + 20}" width="{r}" height="1" fill="{fill}"/>'
         f'<rect x="{ox}" y="{y + 20}" width="{EDGE}" height="1" fill="{edge}"/>')
    part("right", ox, y + 24, r, 1, f'<rect x="{ox}" y="{y + 24}" width="{r}" height="1" fill="{fill}"/>'
         f'<rect x="{ox + r - EDGE}" y="{y + 24}" width="{EDGE}" height="1" fill="{edge}"/>')
    part("center", ox, y + 28, 1, 1, f'<rect x="{ox}" y="{y + 28}" width="1" height="1" fill="{fill}"/>')
    return "\n".join(out)


def decoration_svg(p):
    """Return decoration.svg for palette p: active, inactive and maximized frames."""
    line = blend(p["surface"], p["ink"], 0.16)          # the design's border-medium on a surface
    line_inactive = blend(p["void"], p["ink"], 0.09)    # its border-subtle
    parts = [frame("decoration", p["surface"], line, True),
             frame("decoration-inactive", p["void"], line_inactive, True),
             frame("decoration-maximized", p["surface"], line, False),
             frame("decoration-maximized-inactive", p["void"], line_inactive, False)]
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100">\n'
            + "\n".join(parts) + "\n</svg>\n")


# Button glyphs in a 22×22 box, 1.4 px strokes: the design's − □ × and a restore glyph.
GLYPHS = {
    "minimize": '<path d="M7,11 H15" stroke="{ink}" stroke-width="1.4" stroke-linecap="round" fill="none"/>',
    "maximize": '<rect x="7" y="7" width="8" height="8" rx="1" stroke="{ink}" stroke-width="1.4" fill="none"/>',
    "restore": ('<rect x="6.5" y="8.5" width="7" height="7" rx="1" stroke="{ink}" stroke-width="1.4" fill="none"/>'
                '<path d="M9,6.5 H14.5 A1,1 0 0 1 15.5,7.5 V13" stroke="{ink}" stroke-width="1.4" fill="none"/>'),
    "close": ('<path d="M7.5,7.5 L14.5,14.5 M14.5,7.5 L7.5,14.5" stroke="{ink}" stroke-width="1.4" '
              'stroke-linecap="round" fill="none"/>'),
}


def button_svg(kind, p):
    """Return one button's SVG for palette p, its four states side by side."""
    close = kind == "close"
    states = [("active", None, p["ink"]),
              ("hover", p["neg"] if close else blend(p["surface"], p["ink"], 0.12),
               "#ffffff" if close else p["ink"]),
              ("pressed", blend(p["neg"], p["void"], 0.25) if close else blend(p["surface"], p["ink"], 0.2),
               "#ffffff" if close else p["ink"]),
              ("inactive", None, p["muted"])]
    out = []
    for i, (state, bg, ink) in enumerate(states):
        disc = f'<circle cx="11" cy="11" r="10" fill="{bg}"/>' if bg else ""
        out.append(f'<g id="{state}-center" transform="translate({i * (BUTTON + 4)},0)">'
                   f'<rect width="{BUTTON}" height="{BUTTON}" fill="{p["surface"]}" fill-opacity="0"/>'
                   f'{disc}{GLYPHS[kind].format(ink=ink)}</g>')
    width = 4 * (BUTTON + 4)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{BUTTON}" '
            f'viewBox="0 0 {width} {BUTTON}">\n' + "\n".join(out) + "\n</svg>\n")


def rc(p):
    """Return the <name>rc layout file for palette p."""
    def c(h):
        return ",".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5))
    margin = (TITLE - BUTTON) // 2
    return f"""[General]
ActiveTextColor={c(p["ink"])}
InactiveTextColor={c(p["muted"])}
UseTextShadow=false
TitleAlignment=Left
TitleVerticalAlignment=Center
Animation=0

[Layout]
BorderLeft={EDGE}
BorderRight={EDGE}
BorderBottom={EDGE}
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=10
TitleEdgeRight=8
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=10
TitleEdgeRightMaximized=8
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight={TITLE}
ButtonWidth={BUTTON}
ButtonHeight={BUTTON}
ButtonSpacing=4
ButtonMarginTop={margin}
ButtonMarginTopMaximized={margin}
ExplicitButtonSpacer=8
PaddingTop=0
PaddingBottom=0
PaddingLeft=0
PaddingRight=0
"""


def metadata(theme_id, p):
    """Return metadata.desktop, which System Settings uses to list the decoration."""
    return f"""[Desktop Entry]
Name={p["name"]}
Comment=ZeroOS window decoration (zeroos-theme version 2)
X-KDE-PluginInfo-Author=ZeroOS
X-KDE-PluginInfo-Name={theme_id}
X-KDE-PluginInfo-Version=0.2
X-KDE-PluginInfo-License=Apache-2.0
"""


def main():
    """Write every decoration under REPO_ROOT/theme/aurorae/."""
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    root = sys.argv[1]
    for theme, p in load_palettes(root).items():
        theme_id = f"ZeroOS{theme}"
        d = os.path.join(root, "theme/aurorae", theme_id)
        os.makedirs(d, exist_ok=True)
        files = {"decoration.svg": decoration_svg(p), f"{theme_id}rc": rc(p),
                 "metadata.desktop": metadata(theme_id, p)}
        for kind in GLYPHS:
            files[f"{kind}.svg"] = button_svg(kind, p)
        for name, text in files.items():
            with open(os.path.join(d, name), "w", encoding="utf-8") as f:
                f.write(text)
        print(f"wrote {d}")


if __name__ == "__main__":
    main()
