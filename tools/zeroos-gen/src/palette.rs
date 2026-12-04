//! The four theme palettes of the owner's desktop design (spaces-design/styles.css, 2026-12-04;
//! zeroos-theme.md section 17, OS-211, OS-223), the single colour source of every theme file.

/// One theme's colours, each a `#rrggbb` string.
///
/// `void`: window background; `surface`: panels and views; `elevated`: buttons and tooltips;
/// `deep`: alternate rows; `hover`: alternate views; `ink`, `muted`: text; `accent`, `accent_hi`,
/// `visited`: violet (sky blue on Arctic Slate) for focus, hover and links; `select`,
/// `on_select`: selection background and its text, chosen from the design's own colours so the
/// pair reaches WCAG AA (V-SH63: white on #8b5cf6 is 4.23:1, on #7c3aed 5.70:1); `neg`, `neu`,
/// `pos`: rose, amber, emerald.
#[allow(missing_docs)]
pub struct Palette {
    pub name: &'static str,
    pub void: &'static str,
    pub deep: &'static str,
    pub surface: &'static str,
    pub elevated: &'static str,
    pub hover: &'static str,
    pub ink: &'static str,
    pub muted: &'static str,
    pub accent: &'static str,
    pub accent_hi: &'static str,
    pub visited: &'static str,
    pub neg: &'static str,
    pub neu: &'static str,
    pub pos: &'static str,
    pub select: &'static str,
    pub on_select: &'static str,
}

/// The themes in their fixed order, keyed by the suffix of their file names (`ZeroOS<key>`).
pub const THEMES: [(&str, Palette); 4] = [
    (
        "Carbon",
        Palette {
            name: "ZeroOS Carbon Dusk",
            void: "#0a0b0f",
            deep: "#0f1117",
            surface: "#13161e",
            elevated: "#181c26",
            hover: "#1f2431",
            ink: "#f1f3f8",
            muted: "#8a91a4",
            accent: "#8b5cf6",
            accent_hi: "#a78bfa",
            visited: "#c4b5fd",
            neg: "#f87171",
            neu: "#fbbf24",
            pos: "#34d399",
            select: "#7c3aed",
            on_select: "#ffffff",
        },
    ),
    (
        "Light",
        Palette {
            name: "ZeroOS Alabaster",
            void: "#eceef3",
            deep: "#e4e7ee",
            surface: "#ffffff",
            elevated: "#f8f9fc",
            hover: "#eef0f6",
            ink: "#111827",
            muted: "#5b6476",
            accent: "#7c3aed",
            accent_hi: "#6d28d9",
            visited: "#5b21b6",
            neg: "#dc2626",
            neu: "#b45309",
            pos: "#047857",
            select: "#7c3aed",
            on_select: "#ffffff",
        },
    ),
    (
        "Nord",
        Palette {
            name: "ZeroOS Arctic Slate",
            void: "#0c121b",
            deep: "#101824",
            surface: "#141e2c",
            elevated: "#1a2638",
            hover: "#213046",
            ink: "#eef4fb",
            muted: "#8496af",
            accent: "#38bdf8",
            accent_hi: "#7dd3fc",
            visited: "#bae6fd",
            neg: "#f87171",
            neu: "#fbbf24",
            pos: "#34d399",
            select: "#38bdf8",
            on_select: "#0c121b",
        },
    ),
    (
        "Violet",
        Palette {
            name: "ZeroOS Obsidian Violet",
            void: "#0c0b14",
            deep: "#11101c",
            surface: "#181628",
            elevated: "#1b1930",
            hover: "#211f3a",
            ink: "#f1f3f8",
            muted: "#8a91a4",
            accent: "#8b5cf6",
            accent_hi: "#a78bfa",
            visited: "#c4b5fd",
            neg: "#f87171",
            neu: "#fbbf24",
            pos: "#34d399",
            select: "#7c3aed",
            on_select: "#ffffff",
        },
    ),
];

/// The red, green and blue bytes of a `#rrggbb` string.
pub fn rgb(hex: &str) -> [u8; 3] {
    let h = hex.trim_start_matches('#');
    let byte = |i: usize| u8::from_str_radix(&h[i..i + 2], 16).unwrap_or(0);
    [byte(0), byte(2), byte(4)]
}

/// The `r,g,b` form KDE configuration files use.
pub fn triple(hex: &str) -> String {
    let [r, g, b] = rgb(hex);
    format!("{r},{g},{b}")
}

/// Rounds half to even, as Python's `round` does, so generated colours match the committed ones.
pub fn round_half_even(v: f64) -> f64 {
    let floor = v.floor();
    let diff = v - floor;
    let up = diff > 0.5 || (diff == 0.5 && floor % 2.0 != 0.0);
    if up { floor + 1.0 } else { floor }
}

/// Mixes two `#rrggbb` colours: `t` = 0 gives `a`, 1 gives `b`.
pub fn blend(a: &str, b: &str, t: f64) -> String {
    let (ca, cb) = (rgb(a), rgb(b));
    let mut out = String::from("#");
    for i in 0..3 {
        let (x, y) = (f64::from(ca[i]), f64::from(cb[i]));
        out.push_str(&format!("{:02x}", round_half_even(x + (y - x) * t) as u8));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rounding_matches_python() {
        assert_eq!(round_half_even(2.5), 2.0);
        assert_eq!(round_half_even(3.5), 4.0);
        assert_eq!(round_half_even(2.4), 2.0);
        assert_eq!(round_half_even(2.6), 3.0);
    }

    #[test]
    fn blend_and_triple() {
        assert_eq!(blend("#000000", "#ffffff", 0.5), "#808080");
        assert_eq!(triple("#0a0b0f"), "10,11,15");
    }
}
