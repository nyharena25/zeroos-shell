# Instructions for AI agents working on zeroos-shell

The full rules are `../ZeroOS/AGENTS.md` in the sibling checkout of the ZeroOS design repository; they win on any conflict with this file. This file is the short version for this repository (OS-107).

## What this repository is

The ZeroOS desktop shell on KDE Plasma (OS-38): global theme, plasmoids, KWin scripts, Spaces, the KRunner runner. It is private until it matches its approved design documents (OS-103), then public under Apache-2.0. The target tree is `../ZeroOS/docs/project-tree.md`, section 7; the designs are the shell components of `../ZeroOS/docs/os/components/` (OS-70, OS-72 to OS-76).

## Before you change anything

- The code written on 2026-11-22 is a frozen scaffold (OS-46), committed unchanged on `agent/claude/shell-scaffold`. It is aligned with its approved designs, change by change; if the code shows a design is wrong, stop and change the design first.
- Every component ships with its documentation (`../ZeroOS/AGENTS.md` section 11). QML and JavaScript have no doc-comment linter yet: until one is chosen, every property, signal and function gets a JSDoc-style comment, checked in review.
- Images that ship inside a package (wallpapers, logos, icons) live here beside their package (OS-104).

## Checks

Inside the `zeroos-dev` box (`../ZeroOS/tools/dev/distrobox.ini`):

```bash
just check
```

It runs, as CI does: metadata validation, qmllint, ShellCheck, `git diff --check`, the forbidden-file guard and gitleaks. `just smoke` runs the nested Plasma session tests (OS-108); paste their output in your delivery report, since CI does not run them. Mark any step you could not run `NOT RUN` with the reason.

## Git

- Branches: `agent/<agent>/<area>` or `fix/<agent>/<ticket>`; no `develop` branch.
- Conventional Commits; add files by name, never `git add -A`; `build/` stays ignored.
- Never commit `.env` files, keys, tokens, passwords, archives, or files over 5 MB.
- Push or merge only when the owner asks.
