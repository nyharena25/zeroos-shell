//! Colour schemes and Plasma style colours of theme version 2 (zeroos-theme.md section 17,
//! OS-211, OS-223), and their contrast check (V-SH63).
//!
//! Applications get the darker window background; the Plasma style (panels, popups) gets the
//! surface colour so floating panels stand off the wallpaper. Carbon Dusk is also written under
//! the version 1 names (`ZeroOS.colors`, `desktoptheme/ZeroOS`), the alias that existing settings
//! and the image use.

use crate::palette::{Palette, THEMES, rgb, triple};
use std::fs;
use std::io;
use std::path::Path;

/// KDE colour roles of one palette, each a `#rrggbb` string.
struct Roles {
    window: &'static str,
    window_alt: &'static str,
    view: &'static str,
    view_alt: &'static str,
    button: &'static str,
    button_alt: &'static str,
    header: &'static str,
    tooltip: &'static str,
    compl: &'static str,
    text: &'static str,
    muted: &'static str,
    accent: &'static str,
    accent_hi: &'static str,
    visited: &'static str,
    neg: &'static str,
    neu: &'static str,
    pos: &'static str,
    select: &'static str,
    on_select: &'static str,
}

impl Roles {
    /// Maps a palette to roles; `plasma` lifts surfaces for panels and popups.
    fn of(p: &Palette, plasma: bool) -> Roles {
        Roles {
            window: if plasma { p.surface } else { p.void },
            window_alt: p.deep,
            view: if plasma { p.elevated } else { p.surface },
            view_alt: p.hover,
            button: p.elevated,
            button_alt: p.hover,
            header: p.surface,
            tooltip: p.elevated,
            compl: if plasma { p.surface } else { p.deep },
            text: p.ink,
            muted: p.muted,
            accent: p.accent,
            accent_hi: p.accent_hi,
            visited: p.visited,
            neg: p.neg,
            neu: p.neu,
            pos: p.pos,
            select: p.select,
            on_select: p.on_select,
        }
    }

    /// The colour of a role by its name, as the contrast table names them.
    fn get(&self, name: &str) -> &'static str {
        match name {
            "window" => self.window,
            "view" => self.view,
            "button" => self.button,
            "tooltip" => self.tooltip,
            "text" => self.text,
            "muted" => self.muted,
            "select" => self.select,
            "on_select" => self.on_select,
            _ => "#000000",
        }
    }
}

/// One `[Colors:*]` group: twelve keys, sorted by name as KDE writes them.
fn group(r: &Roles, bg: &str, bgalt: &str, fg: &str, inactive: &str) -> Vec<String> {
    let mut kv = [
        ("BackgroundNormal", triple(bg)),
        ("BackgroundAlternate", triple(bgalt)),
        ("DecorationFocus", triple(r.accent)),
        ("DecorationHover", triple(r.accent_hi)),
        ("ForegroundNormal", triple(fg)),
        ("ForegroundInactive", triple(inactive)),
        ("ForegroundActive", triple(r.accent_hi)),
        ("ForegroundLink", triple(r.accent_hi)),
        ("ForegroundVisited", triple(r.visited)),
        ("ForegroundNegative", triple(r.neg)),
        ("ForegroundNeutral", triple(r.neu)),
        ("ForegroundPositive", triple(r.pos)),
    ];
    kv.sort_by(|a, b| a.0.cmp(b.0));
    kv.iter().map(|(k, v)| format!("{k}={v}")).collect()
}

/// The text of a KDE colour scheme with its id and display name.
fn render(r: &Roles, scheme_id: &str, name: &str) -> String {
    let sections: [(&str, Vec<String>); 8] = [
        (
            "Colors:Button",
            group(r, r.button, r.button_alt, r.text, r.muted),
        ),
        (
            "Colors:Complementary",
            group(r, r.compl, r.window, r.text, r.muted),
        ),
        (
            "Colors:Header",
            group(r, r.header, r.window_alt, r.text, r.muted),
        ),
        (
            "Colors:Header][Inactive",
            group(r, r.header, r.window_alt, r.text, r.muted),
        ),
        (
            "Colors:Selection",
            group(r, r.select, r.accent_hi, r.on_select, r.on_select),
        ),
        (
            "Colors:Tooltip",
            group(r, r.tooltip, r.window_alt, r.text, r.muted),
        ),
        ("Colors:View", group(r, r.view, r.view_alt, r.text, r.muted)),
        (
            "Colors:Window",
            group(r, r.window, r.window_alt, r.text, r.muted),
        ),
    ];
    let mut out: Vec<String> = Vec::new();
    for (section, kv) in sections {
        out.push(format!("[{section}]"));
        out.extend(kv);
        out.push(String::new());
    }
    out.extend([
        "[General]".to_string(),
        format!("ColorScheme={scheme_id}"),
        format!("Name={name}"),
        "shadeSortColumn=true".to_string(),
        String::new(),
        "[KDE]".to_string(),
        "contrast=4".to_string(),
        String::new(),
        "[WM]".to_string(),
        format!("activeBackground={}", triple(r.header)),
        format!("activeBlend={}", triple(r.text)),
        format!("activeForeground={}", triple(r.text)),
        format!("inactiveBackground={}", triple(r.window)),
        format!("inactiveBlend={}", triple(r.muted)),
        format!("inactiveForeground={}", triple(r.muted)),
        String::new(),
    ]);
    out.join("\n")
}

/// WCAG 2 relative luminance of a colour.
fn luminance(hex: &str) -> f64 {
    let ch = |v: u8| {
        let v = f64::from(v) / 255.0;
        if v <= 0.03928 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    };
    let [r, g, b] = rgb(hex);
    0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
}

/// WCAG 2 contrast ratio between two colours.
pub fn contrast(a: &str, b: &str) -> f64 {
    let (la, lb) = (luminance(a), luminance(b));
    let (hi, lo) = if la >= lb { (la, lb) } else { (lb, la) };
    (hi + 0.05) / (lo + 0.05)
}

/// Prints the contrast of every text pair (V-SH63); returns the number below 4.5:1.
fn check() -> usize {
    let pairs = [
        ("text", "window"),
        ("text", "view"),
        ("text", "button"),
        ("text", "tooltip"),
        ("muted", "window"),
        ("muted", "view"),
        ("on_select", "select"),
    ];
    let mut failures = 0;
    for (theme, p) in &THEMES {
        for plasma in [false, true] {
            let r = Roles::of(p, plasma);
            for (fg, bg) in pairs {
                let ratio = contrast(r.get(fg), r.get(bg));
                let ok = ratio >= 4.5;
                failures += usize::from(!ok);
                let verdict = if ok { "PASS" } else { "FAIL" };
                let place = if plasma { "plasma" } else { "apps" };
                println!("{verdict} {theme:6} {place:6} {fg:9} on {bg:7} {ratio:5.2}:1");
            }
        }
    }
    failures
}

/// Writes every scheme under `root` (or only checks with `--check`); true when contrast passes.
pub fn run(root: &str) -> io::Result<bool> {
    if root != "--check" {
        for (theme, p) in &THEMES {
            let scheme = format!("ZeroOS{theme}");
            let mut targets = vec![
                (
                    format!("theme/color-schemes/{scheme}.colors"),
                    false,
                    scheme.clone(),
                    p.name,
                ),
                (
                    format!("theme/desktoptheme/{scheme}/colors"),
                    true,
                    scheme.clone(),
                    p.name,
                ),
            ];
            if *theme == "Carbon" {
                // The version 1 names, kept as the alias of Carbon Dusk.
                targets.push((
                    "theme/color-schemes/ZeroOS.colors".into(),
                    false,
                    "ZeroOS".into(),
                    "ZeroOS",
                ));
                targets.push((
                    "theme/desktoptheme/ZeroOS/colors".into(),
                    true,
                    "ZeroOS".into(),
                    "ZeroOS",
                ));
            }
            for (rel, plasma, id, name) in targets {
                let path = Path::new(root).join(rel);
                if let Some(dir) = path.parent() {
                    fs::create_dir_all(dir)?;
                }
                fs::write(path, render(&Roles::of(p, plasma), &id, name))?;
            }
        }
    }
    Ok(check() == 0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn white_on_violet_contrast() {
        assert!((contrast("#ffffff", "#7c3aed") - 5.70).abs() < 0.01);
        assert!(contrast("#ffffff", "#8b5cf6") < 4.5);
    }
}
