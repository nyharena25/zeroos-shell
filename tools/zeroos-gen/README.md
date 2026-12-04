# zeroos-gen: the shell's generators

One Rust program for the files zeroos-shell generates, replacing the earlier Python tools: the
project allows Python only inside ZeroAI's sandboxed workers (AGENTS.md section 3 item 5, OS-55;
`just languages` checks it, V-45). Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

| Subcommand | Writes | Notes |
|---|---|---|
| `colors REPO_ROOT` | `theme/color-schemes/*.colors`, `theme/desktoptheme/*/colors` | Then checks every text pair against WCAG AA (V-SH63); `colors --check` only checks; exit 1 below 4.5:1 |
| `aurorae REPO_ROOT` | `theme/aurorae/ZeroOS*/` | 34 px titlebar, 10 px corners, − □ × glyphs (zeroos-theme section 17.1) |
| `wallpaper OUT.png [W H]` | The wallpaper | Python's Mersenne Twister (seed 7) for the dither, so the pixels equal the committed image |
| `avatar MODEL.vrm OUT_DIR [BALSAM]` | `ZeroAvatar.qml`, `meshes/`, `maps/` | Qt's balsam, then one `pose_<Joint>` property per driven joint (zeroos-spacedesk section 18.2); `install.sh` runs it |

The palettes live in `src/palette.rs`, the single colour source. The theme files are committed
and may be edited by hand (OS-67); regenerate them only on purpose. Built by `just build-helpers`
(binary `target/release/zeroos-gen`) and checked by `just helpers` (rustfmt, clippy, tests,
rustdoc, cargo-deny). On 2026-12-05 its output matched the Python tools': the 38 theme files byte
for byte, the contrast report line for line, the wallpaper pixel for pixel (only the PNG
compression differs), and the avatar QML except its comment line.
