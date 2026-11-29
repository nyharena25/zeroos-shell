#!/usr/bin/env python3
"""Write the ZeroOS colour scheme and the Plasma style's colours from one palette.

Applications get the darker surfaces; the Plasma style (panels, popups) gets a lighter navy so
floating panels stand off the near-black wallpaper, as in the reference images.
Usage: make-colors.py REPO_ROOT
"""
import os
import sys

BASE = dict(
    window=(17, 16, 28), window_alt=(22, 21, 36), view=(14, 13, 24), view_alt=(19, 18, 31),
    button=(27, 25, 48), button_alt=(33, 31, 58), header=(19, 18, 31), tooltip=(24, 22, 40),
    compl=(12, 11, 20), text=(232, 230, 243), muted=(156, 152, 180), accent=(139, 92, 246),
    accent_hi=(167, 139, 250), visited=(196, 181, 253), neg=(248, 113, 113),
    neu=(251, 191, 36), pos=(52, 211, 153), on_accent=(255, 255, 255),
)
# Panels and popups: lifted navy surfaces.
PLASMA = dict(BASE, window=(25, 23, 42), window_alt=(31, 29, 52), view=(21, 20, 36),
              view_alt=(27, 25, 46), compl=(25, 23, 42), tooltip=(31, 29, 52), header=(25, 23, 42))


def render(p):
    c = lambda k: ",".join(map(str, p[k]))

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
        "Colors:Selection": group("accent", "accent_hi", fg="on_accent", inactive="on_accent"),
        "Colors:Tooltip": group("tooltip", "window_alt"),
        "Colors:View": group("view", "view_alt"),
        "Colors:Window": group("window", "window_alt"),
    }
    out = []
    for name, kv in sections.items():
        out.append(f"[{name}]")
        out += [f"{k}={v}" for k, v in sorted(kv.items())]
        out.append("")
    out += ["[General]", "ColorScheme=ZeroOS", "Name=ZeroOS", "shadeSortColumn=true", "",
            "[KDE]", "contrast=4", "",
            "[WM]", f"activeBackground={c('header')}", f"activeBlend={c('text')}",
            f"activeForeground={c('text')}", f"inactiveBackground={c('window')}",
            f"inactiveBlend={c('muted')}", f"inactiveForeground={c('muted')}", ""]
    return "\n".join(out)


def main():
    root = sys.argv[1]
    targets = {
        os.path.join(root, "theme/color-schemes/ZeroOS.colors"): BASE,
        os.path.join(root, "theme/desktoptheme/ZeroOS/colors"): PLASMA,
    }
    for path, palette in targets.items():
        with open(path, "w", encoding="utf-8") as f:
            f.write(render(palette))


if __name__ == "__main__":
    main()
