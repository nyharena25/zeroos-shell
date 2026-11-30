# zeroos-krunner-zeroai

The ZeroAI runner of KRunner, ZeroOS's intent surface. Design:
`ZeroOS/docs/os/components/zeroos-krunner-zeroai.md` (OS-68, OS-76, AG-35, AG-132).

## What it does

Start a KRunner query with `zero` and at least one more word, in any letter case
(`zero summarise my notes`, `Zero hello`), and one result appears: **ZeroAI unavailable**,
"Zero's core arrives in phase P2". Choosing it does nothing. Every other query (`firefox`,
`zero` alone, `zeroes`) gets no result from this runner, so KRunner's own runners answer as usual:
applications, Spaces, settings, files.

The runner reads the query only to test that prefix, keeps nothing, runs no command and has no
network. From P2 it will forward queries to Zero; that is version 2 of its design.

## D-Bus interface

KRunner's D-Bus runner interface `org.kde.krunner1` (V-SH50), as `org.zeroos.ZeroAIRunner` at
`/runner`:

| Method | Signature | Behaviour before P2 |
|---|---|---|
| `Match` | `s → a(sssida{sv})` | One match `(zeroai-unavailable, ZeroAI unavailable, zeroai-logo, 50, 1.0, {subtext, actions: []})` for a query addressed to Zero, none otherwise |
| `Actions` | `→ a(sss)` | No actions |
| `Run` | `ss →` | Nothing |
| `Teardown` | `→` | Nothing (nothing is kept) |
| `SetActivationToken` | `s →` | Nothing |

KRunner finds it through `data/org.zeroos.zeroai-runner.desktop`, installed in
`share/krunner/dbusplugins/`.

## Running it

D-Bus starts it on KRunner's first call (`data/org.zeroos.ZeroAIRunner.service`) and it exits after
5 minutes without a call. In the image the activation goes through the sandboxed user unit
`data/zeroos-krunner-zeroai.service` (no network, read-only system, home folders hidden with only
the bus socket bound in, 32 MB; V-SH53). `install.sh` installs the unit only when
`SYSTEMD_USER_DIR` is set; otherwise it drops the activation file's `SystemdService` line so the
session bus starts the binary directly, as in the nested test session. The binary takes no options
and exits 1 on a bus error, including its session bus going away (checked every 30 s).

## Development

Inside the `zeroos-dev` box, from the repository root:

```bash
just helpers                       # rustfmt, clippy -D warnings, tests, doc gate, cargo-deny
just build-helpers                 # release build; ./install.sh picks it up
TESTS=krunner-zeroai dev/smoke.sh  # nested session: plugin, matching rule, Run, KRunner's call
```

By hand:

```bash
busctl --user call org.zeroos.ZeroAIRunner /runner org.kde.krunner1 Match s "zero test"
```

Dependency (V-SH54): `zbus` 5 (MIT). Licence: Apache-2.0.
