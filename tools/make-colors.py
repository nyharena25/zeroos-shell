#!/usr/bin/env python3
"""Write the four ZeroOS colour schemes and Plasma style colours, and check their contrast.

Theme version 2 (ZeroOS zeroos-theme.md section 17, OS-211, OS-223): Carbon Dusk (default),
Alabaster (light), Arctic Slate and Obsidian Violet, with the palettes of the owner's desktop
design. Applications get the darker window background; the Plasma style (panels, popups) gets
the surface colour so floating panels stand off the wallpaper. Carbon Dusk is also written under
the version 1 names (ZeroOS.colors, desktoptheme/ZeroOS), the alias that existing settings and
the image use.

The written files are committed and may be edited by hand afterwards (OS-67); run this only to
regenerate them from the palettes.

Usage:
    make-colors.py REPO_ROOT          write every file, then check contrast
    make-colors.py --check            only check contrast (V-SH63); exit 1 if a pair fails
"""
import os
import sys


def hexrgb(h):
    """Return an (r, g, b) tuple for a '#rrggbb' string."""
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# One palette per theme, from the owner's design (spaces-design/styles.css, 2026-12-04).
# void: window background; surface: panels and views; elevated: buttons and tooltips;
# deep: alternate rows; hover: alternate views; ink, muted: text; accent, accent_hi, visited:
# violet (sky blue on Arctic Slate) for focus, hover and links; select, on_select: selection
# background and its text, chosen from the design's own colours so the pair reaches WCAG AA
# (V-SH63: white on #8b5cf6 is 4.23:1, on #7c3aed 5.70:1); neg, neu, pos: rose, amber, emerald.
THEMES = {
    "Carbon": dict(name="ZeroOS Carbon Dusk", void="#0a0b0f", deep="#0f1117", surface="#13161e",
                   elevated="#181c26", hover="#1f2431", ink="#f1f3f8", muted="#8a91a4",
                   accent="#8b5cf6", accent_hi="#a78bfa", visited="#c4b5fd", neg="#f87171",
                   neu="#fbbf24", pos="#34d399", select="#7c3aed", on_select="#ffffff"),
    "Light": dict(name="ZeroOS Alabaster", void="#eceef3", deep="#e4e7ee", surface="#ffffff",
                  elevated="#f8f9fc", hover="#eef0f6", ink="#111827", muted="#5b6476",
                  accent="#7c3aed", accent_hi="#6d28d9", visited="#5b21b6", neg="#dc2626",
                  neu="#b45309", pos="#047857", select="#7c3aed", on_select="#ffffff"),
    "Nord": dict(name="ZeroOS Arctic Slate", void="#0c121b", deep="#101824", surface="#141e2c",
                 elevated="#1a2638", hover="#213046", ink="#eef4fb", muted="#8496af",
                 accent="#38bdf8", accent_hi="#7dd3fc", visited="#bae6fd", neg="#f87171",
                 neu="#fbbf24", pos="#34d399", select="#38bdf8", on_select="#0c121b"),
    "Violet": dict(name="ZeroOS Obsidian Violet", void="#0c0b14", deep="#11101c", surface="#181628",
                   elevated="#1b1930", hover="#211f3a", ink="#f1f3f8", muted="#8a91a4",
                   accent="#8b5cf6", accent_hi="#a78bfa", visited="#c4b5fd", neg="#f87171",
                   neu="#fbbf24", pos="#34d399", select="#7c3aed", on_select="#ffffff"),
}


def roles(p, plasma):
    """Map palette p to KDE colour roles; plasma=True lifts surfaces for panels and popups."""
    return dict(window=p["surface"] if plasma else p["void"], window_alt=p["deep"],
                view=p["elevated"] if plasma else p["surface"], view_alt=p["hover"],
                button=p["elevated"], button_alt=p["hover"], header=p["surface"],
                tooltip=p["elevated"], compl=p["surface"] if plasma else p["deep"],
                text=p["ink"], muted=p["muted"], accent=p["accent"], accent_hi=p["accent_hi"],
                visited=p["visited"], neg=p["neg"], neu=p["neu"], pos=p["pos"],
                select=p["select"], on_select=p["on_select"])


def render(r, scheme_id, name):
    """Return the text of a KDE colour scheme for roles r, with id scheme_id and display name."""
    def c(k):
        return ",".join(map(str, hexrgb(r[k])))

    def group(bg, bgalt, fg="text", inactive="muted"):
        return {
            "BackgroundNormal": c(bg), "BackgroundAlternate": c(bgalt),
            "DecorationFocus": c("accent"), "DecorationHover": c("accent_hi"),
            "ForegroundNormal": c(fg), "ForegroundInactive": c(inactive),
            "ForegroundActive": c("accent_hi"), "ForegroundLink": c("accent_hi"),
            "ForegroundVisited": c("visited"), "ForegroundNegative": c("neg"),
            "ForegroundNeutral": c("neu"), "ForegroundPositive": c("pos"),
        }

    sections = {
        "Colors:Button": group("button", "button_alt"),
        "Colors:Complementary": group("compl", "window"),
        "Colors:Header": group("header", "window_alt"),
        "Colors:Header][Inactive": group("header", "window_alt"),
        "Colors:Selection": group("select", "accent_hi", fg="on_select", inactive="on_select"),
        "Colors:Tooltip": group("tooltip", "window_alt"),
        "Colors:View": group("view", "view_alt"),
        "Colors:Window": group("window", "window_alt"),
    }
    out = []
    for section, kv in sections.items():
        out.append(f"[{section}]")
        out += [f"{k}={v}" for k, v in sorted(kv.items())]
        out.append("")
    out += ["[General]", f"ColorScheme={scheme_id}", f"Name={name}", "shadeSortColumn=true", "",
            "[KDE]", "contrast=4", "",
            "[WM]", f"activeBackground={c('header')}", f"activeBlend={c('text')}",
            f"activeForeground={c('text')}", f"inactiveBackground={c('window')}",
            f"inactiveBlend={c('muted')}", f"inactiveForeground={c('muted')}", ""]
    return "\n".join(out)


def luminance(rgb):
    """Return the WCAG 2 relative luminance of an (r, g, b) tuple."""
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(v) for v in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    """Return the WCAG 2 contrast ratio between two '#rrggbb' colours."""
    la, lb = sorted((luminance(hexrgb(a)), luminance(hexrgb(b))), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def check():
    """Print the contrast of every text pair (V-SH63); return the number of pairs below 4.5:1."""
    failures = 0
    pairs = [("text", "window"), ("text", "view"), ("text", "button"), ("text", "tooltip"),
             ("muted", "window"), ("muted", "view"), ("on_select", "select")]
    for theme, p in THEMES.items():
        for plasma in (False, True):
            r = roles(p, plasma)
            for fg, bg in pairs:
                ratio = contrast(r[fg], r[bg])
                ok = ratio >= 4.5
                failures += not ok
                where = "plasma" if plasma else "apps"
                print(f"{'PASS' if ok else 'FAIL'} {theme:6} {where:6} {fg:9} on {bg:7} {ratio:5.2f}:1")
    return failures


def main():
    """Write the files for REPO_ROOT, or only check with --check; exit 1 on a contrast failure."""
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    if args[0] == "--check":
        sys.exit(1 if check() else 0)
    root = args[0]
    for theme, p in THEMES.items():
        scheme = f"ZeroOS{theme}"
        targets = [(f"theme/color-schemes/{scheme}.colors", roles(p, False), scheme, p["name"]),
                   (f"theme/desktoptheme/{scheme}/colors", roles(p, True), scheme, p["name"])]
        if theme == "Carbon":   # the version 1 names, kept as the alias of Carbon Dusk
            targets += [("theme/color-schemes/ZeroOS.colors", roles(p, False), "ZeroOS", "ZeroOS"),
                        ("theme/desktoptheme/ZeroOS/colors", roles(p, True), "ZeroOS", "ZeroOS")]
        for rel, r, sid, name in targets:
            path = os.path.join(root, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(render(r, sid, name))
    sys.exit(1 if check() else 0)


if __name__ == "__main__":
    main()
