//! `zeroos-gen`: the generators of zeroos-shell.
//!
//! One program with four subcommands, replacing the earlier Python tools (AGENTS.md section 3
//! item 5, OS-55):
//!
//! - `colors REPO_ROOT` writes the four colour schemes and Plasma style colours, then checks
//!   contrast; `colors --check` only checks (V-SH63). Exit 1 when a text pair is below 4.5:1.
//! - `aurorae REPO_ROOT` writes the four Aurorae window decorations.
//! - `wallpaper OUT.png [WIDTH HEIGHT]` writes the wallpaper (2560 x 1440 by default).
//! - `avatar MODEL.vrm OUT_DIR [BALSAM]` converts Zero's rigged model into a poseable Qt Quick 3D
//!   component (zeroos-spacedesk.md section 18.2, OS-255).
//!
//! The theme files are committed and may be edited by hand afterwards (OS-67); run the theme
//! subcommands only to regenerate them from the palettes.

mod aurorae;
mod avatar;
mod colors;
mod palette;
mod wallpaper;

use std::process::ExitCode;

/// Usage text printed for a missing or unknown subcommand.
const USAGE: &str = "usage: zeroos-gen colors (REPO_ROOT | --check)
       zeroos-gen aurorae REPO_ROOT
       zeroos-gen wallpaper OUT.png [WIDTH HEIGHT]
       zeroos-gen avatar MODEL.vrm OUT_DIR [BALSAM]";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let result = match args.first().map(String::as_str) {
        Some("colors") if args.len() == 2 => colors::run(&args[1]),
        Some("aurorae") if args.len() == 2 => aurorae::run(&args[1]),
        Some("wallpaper") if args.len() == 2 || args.len() == 4 => wallpaper::run(&args[1..]),
        Some("avatar") if args.len() == 3 || args.len() == 4 => avatar::run(&args[1..]),
        _ => {
            eprintln!("{USAGE}");
            return ExitCode::from(2);
        }
    };
    match result {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(err) => {
            eprintln!("zeroos-gen: {err}");
            ExitCode::FAILURE
        }
    }
}
