//! The four Aurorae window decorations of theme version 2 (zeroos-theme.md section 17.1, OS-213,
//! OS-223): a 34 px titlebar, 10 px rounded corners, the application icon on the left (KWin's
//! menu button) and minimise, maximise and close on the right, drawn as geometric glyphs.
//!
//! One decoration per global theme, `ZeroOSCarbon`, `ZeroOSLight`, `ZeroOSNord`, `ZeroOSViolet`,
//! in `theme/aurorae/`. Files of one decoration (the names KWin's Aurorae engine reads, checked
//! in Plasma 6.8.3): `<name>rc` (layout), `decoration.svg` (frame elements with the prefixes
//! decoration, decoration-inactive, decoration-maximized, decoration-maximized-inactive), one SVG
//! per button (close, minimize, maximize, restore) with the prefixes active, hover, pressed,
//! inactive, and `metadata.desktop`.

use crate::palette::{Palette, THEMES, blend, triple};
use std::fs;
use std::io;
use std::path::Path;

/// Corner radius, px (owner's design, section 1).
const RADIUS: i32 = 10;
/// Titlebar height, px.
const TITLE: i32 = 34;
/// Button size, px.
const BUTTON: i32 = 22;
/// Visible border, px.
const EDGE: i32 = 1;

/// Collects the SVG groups of one nine-part frame.
struct Frame {
    prefix: &'static str,
    fill: String,
    out: Vec<String>,
}

impl Frame {
    /// One part: a transparent rectangle that fixes its bounding box (how the frame engine
    /// measures the part), then its drawing.
    fn part(&mut self, name: &str, x: i32, y: i32, w: i32, h: i32, body: String) {
        self.out.push(format!(
            "<g id=\"{}-{name}\"><rect x=\"{x}\" y=\"{y}\" width=\"{w}\" height=\"{h}\" fill=\"{}\" fill-opacity=\"0\"/>{body}</g>",
            self.prefix, self.fill
        ));
    }
}

/// The SVG groups of one frame.
///
/// Corners are RADIUS x RADIUS (rounded, with a 1 px outline following the curve) or 1 x 1
/// square (maximized); edges carry the 1 px outline; the centre is the fill. The frame is drawn
/// behind the whole window and KWin draws the client inside the borders, so only the titlebar,
/// the corners and the outline stay visible.
fn frame(prefix: &'static str, fill: &str, line: &str, rounded: bool) -> String {
    let ox = match prefix {
        "decoration" => 0,
        "decoration-inactive" => 40,
        "decoration-maximized" => 80,
        _ => 120,
    };
    let r = if rounded { RADIUS } else { 1 };
    let edge = if rounded { line } else { fill };
    let mut f = Frame {
        prefix,
        fill: fill.to_string(),
        out: Vec::new(),
    };

    // Quarter disc of radius r in the outline colour, then radius r-1 in the fill colour.
    let corner = |f: &mut Frame,
                  name: &str,
                  x: i32,
                  y: i32,
                  cx: i32,
                  cy: i32,
                  a: (i32, i32),
                  b: (i32, i32)| {
        if !rounded {
            f.part(
                name,
                x,
                y,
                1,
                1,
                format!("<rect x=\"{x}\" y=\"{y}\" width=\"1\" height=\"1\" fill=\"{fill}\"/>"),
            );
            return;
        }
        let k = f64::from(r - EDGE) / f64::from(r);
        let (cxf, cyf) = (f64::from(cx), f64::from(cy));
        let ia = (
            cxf + (f64::from(a.0) - cxf) * k,
            cyf + (f64::from(a.1) - cyf) * k,
        );
        let ib = (
            cxf + (f64::from(b.0) - cxf) * k,
            cyf + (f64::from(b.1) - cyf) * k,
        );
        let ri = r - EDGE;
        f.part(name, x, y, r, r, format!(
            "<path d=\"M{cx},{cy} L{},{} A{r},{r} 0 0 1 {},{} Z\" fill=\"{line}\"/><path d=\"M{cx},{cy} L{:.3},{:.3} A{ri},{ri} 0 0 1 {:.3},{:.3} Z\" fill=\"{fill}\"/>",
            a.0, a.1, b.0, b.1, ia.0, ia.1, ib.0, ib.1
        ));
    };

    let s = r + 1; // spacing between corner boxes
    corner(&mut f, "topleft", ox, 0, ox + r, r, (ox, r), (ox + r, 0));
    corner(
        &mut f,
        "topright",
        ox + s,
        0,
        ox + s,
        r,
        (ox + s, 0),
        (ox + s + r, r),
    );
    corner(
        &mut f,
        "bottomright",
        ox + s,
        s,
        ox + s,
        s,
        (ox + s + r, s),
        (ox + s, s + r),
    );
    corner(
        &mut f,
        "bottomleft",
        ox,
        s,
        ox + r,
        s,
        (ox + r, s + r),
        (ox, s),
    );
    let y = 60;
    f.part("top", ox, y, 1, r, format!(
        "<rect x=\"{ox}\" y=\"{y}\" width=\"1\" height=\"{r}\" fill=\"{fill}\"/><rect x=\"{ox}\" y=\"{y}\" width=\"1\" height=\"{EDGE}\" fill=\"{edge}\"/>"));
    f.part("bottom", ox + 2, y, 1, r, format!(
        "<rect x=\"{}\" y=\"{y}\" width=\"1\" height=\"{r}\" fill=\"{fill}\"/><rect x=\"{}\" y=\"{}\" width=\"1\" height=\"{EDGE}\" fill=\"{edge}\"/>",
        ox + 2, ox + 2, y + r - EDGE));
    f.part("left", ox, y + 20, r, 1, format!(
        "<rect x=\"{ox}\" y=\"{}\" width=\"{r}\" height=\"1\" fill=\"{fill}\"/><rect x=\"{ox}\" y=\"{}\" width=\"{EDGE}\" height=\"1\" fill=\"{edge}\"/>",
        y + 20, y + 20));
    f.part("right", ox, y + 24, r, 1, format!(
        "<rect x=\"{ox}\" y=\"{}\" width=\"{r}\" height=\"1\" fill=\"{fill}\"/><rect x=\"{}\" y=\"{}\" width=\"{EDGE}\" height=\"1\" fill=\"{edge}\"/>",
        y + 24, ox + r - EDGE, y + 24));
    f.part(
        "center",
        ox,
        y + 28,
        1,
        1,
        format!(
            "<rect x=\"{ox}\" y=\"{}\" width=\"1\" height=\"1\" fill=\"{fill}\"/>",
            y + 28
        ),
    );
    f.out.join("\n")
}

/// `decoration.svg`: active, inactive and maximized frames.
fn decoration_svg(p: &Palette) -> String {
    let line = blend(p.surface, p.ink, 0.16); // the design's border-medium on a surface
    let line_inactive = blend(p.void, p.ink, 0.09); // its border-subtle
    let parts = [
        frame("decoration", p.surface, &line, true),
        frame("decoration-inactive", p.void, &line_inactive, true),
        frame("decoration-maximized", p.surface, &line, false),
        frame(
            "decoration-maximized-inactive",
            p.void,
            &line_inactive,
            false,
        ),
    ];
    format!(
        "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"160\" height=\"100\" viewBox=\"0 0 160 100\">\n{}\n</svg>\n",
        parts.join("\n")
    )
}

/// Button kinds, in the order their files are written.
const KINDS: [&str; 4] = ["minimize", "maximize", "restore", "close"];

/// A button glyph in a 22 x 22 box, 1.4 px strokes: the design's − □ × and a restore glyph.
fn glyph(kind: &str, ink: &str) -> String {
    match kind {
        "minimize" => format!(
            "<path d=\"M7,11 H15\" stroke=\"{ink}\" stroke-width=\"1.4\" stroke-linecap=\"round\" fill=\"none\"/>"
        ),
        "maximize" => format!(
            "<rect x=\"7\" y=\"7\" width=\"8\" height=\"8\" rx=\"1\" stroke=\"{ink}\" stroke-width=\"1.4\" fill=\"none\"/>"
        ),
        "restore" => format!(
            "<rect x=\"6.5\" y=\"8.5\" width=\"7\" height=\"7\" rx=\"1\" stroke=\"{ink}\" stroke-width=\"1.4\" fill=\"none\"/><path d=\"M9,6.5 H14.5 A1,1 0 0 1 15.5,7.5 V13\" stroke=\"{ink}\" stroke-width=\"1.4\" fill=\"none\"/>"
        ),
        _ => format!(
            "<path d=\"M7.5,7.5 L14.5,14.5 M14.5,7.5 L7.5,14.5\" stroke=\"{ink}\" stroke-width=\"1.4\" stroke-linecap=\"round\" fill=\"none\"/>"
        ),
    }
}

/// One button's SVG, its four states side by side.
fn button_svg(kind: &str, p: &Palette) -> String {
    let close = kind == "close";
    let states: [(&str, Option<String>, String); 4] = [
        ("active", None, p.ink.to_string()),
        (
            "hover",
            Some(if close {
                p.neg.to_string()
            } else {
                blend(p.surface, p.ink, 0.12)
            }),
            if close {
                "#ffffff".into()
            } else {
                p.ink.to_string()
            },
        ),
        (
            "pressed",
            Some(if close {
                blend(p.neg, p.void, 0.25)
            } else {
                blend(p.surface, p.ink, 0.2)
            }),
            if close {
                "#ffffff".into()
            } else {
                p.ink.to_string()
            },
        ),
        ("inactive", None, p.muted.to_string()),
    ];
    let mut out = Vec::new();
    for (i, (state, bg, ink)) in states.iter().enumerate() {
        let disc = bg
            .as_ref()
            .map(|c| format!("<circle cx=\"11\" cy=\"11\" r=\"10\" fill=\"{c}\"/>"))
            .unwrap_or_default();
        out.push(format!(
            "<g id=\"{state}-center\" transform=\"translate({},0)\"><rect width=\"{BUTTON}\" height=\"{BUTTON}\" fill=\"{}\" fill-opacity=\"0\"/>{disc}{}</g>",
            i as i32 * (BUTTON + 4), p.surface, glyph(kind, ink)
        ));
    }
    let width = 4 * (BUTTON + 4);
    format!(
        "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{width}\" height=\"{BUTTON}\" viewBox=\"0 0 {width} {BUTTON}\">\n{}\n</svg>\n",
        out.join("\n")
    )
}

/// The `<name>rc` layout file.
fn rc(p: &Palette) -> String {
    let margin = (TITLE - BUTTON) / 2;
    format!(
        "[General]
ActiveTextColor={}
InactiveTextColor={}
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
",
        triple(p.ink),
        triple(p.muted)
    )
}

/// `metadata.desktop`, which System Settings uses to list the decoration.
fn metadata(theme_id: &str, p: &Palette) -> String {
    format!(
        "[Desktop Entry]
Name={}
Comment=ZeroOS window decoration (zeroos-theme version 2)
X-KDE-PluginInfo-Author=ZeroOS
X-KDE-PluginInfo-Name={theme_id}
X-KDE-PluginInfo-Version=0.2
X-KDE-PluginInfo-License=Apache-2.0
",
        p.name
    )
}

/// Writes every decoration under `root/theme/aurorae/`.
pub fn run(root: &str) -> io::Result<bool> {
    for (theme, p) in &THEMES {
        let theme_id = format!("ZeroOS{theme}");
        let dir = Path::new(root).join("theme/aurorae").join(&theme_id);
        fs::create_dir_all(&dir)?;
        fs::write(dir.join("decoration.svg"), decoration_svg(p))?;
        fs::write(dir.join(format!("{theme_id}rc")), rc(p))?;
        fs::write(dir.join("metadata.desktop"), metadata(&theme_id, p))?;
        for kind in KINDS {
            fs::write(dir.join(format!("{kind}.svg")), button_svg(kind, p))?;
        }
        println!("wrote {}", dir.display());
    }
    Ok(true)
}
