# One command for every check of zeroos-shell (OS-102, OS-108); CI calls the same targets.
# Run inside the zeroos-dev box.
set shell := ["bash", "-euo", "pipefail", "-c"]

# Base commit for the checks that compare with it; CI passes the pull request's base.
base := env("BASE", "origin/main")

# Run every check, in order; stops at the first failure.
check: metadata qml shellcheck helpers diff-check files secrets

# Rust services under helpers/ and krunner/ (OS-64, OS-68), with the rustup toolchain in
# ~/.cargo/bin: rustfmt, clippy with warnings as errors, tests, the documentation gate
# (missing_docs denied, rustdoc warnings fail) and cargo-deny licences.
helpers:
    export PATH="$HOME/.cargo/bin:$PATH"; for d in helpers/*/ krunner/; do echo "== $d"; (cd "$d" && cargo fmt --check && cargo clippy --all-targets --locked -- -D warnings && cargo test --locked && RUSTDOCFLAGS="-D warnings" cargo doc --no-deps --locked && cargo deny check licenses); done

# Release build of every helper, for install.sh (the image builds them the same way).
build-helpers:
    export PATH="$HOME/.cargo/bin:$PATH"; for d in helpers/*/ krunner/; do (cd "$d" && cargo build --release --locked); done

# Every Plasma package metadata.json is valid JSON.
metadata:
    find . -name metadata.json -not -path './build/*' -not -path './.git/*' -print0 | xargs -0 -n1 jq empty
    @echo "metadata: ok"

# QML lint (qmllint from Qt 6; warnings are shown, errors fail).
qml:
    find plasmoids theme -name '*.qml' -print0 | xargs -0 qmllint-qt6

# ShellCheck on every shell script.
shellcheck:
    shellcheck -x -P SCRIPTDIR --severity=warning install.sh dev/*.sh dev/tests/*.sh session/zeroos-shell-firstrun ci/*.sh

# Trailing spaces and conflict markers since the base commit (OS-99).
diff-check:
    git diff --check {{base}}

# Forbidden files since the base commit (OS-98).
files:
    ci/check-files.sh {{base}}

# Secrets in the commits since the base commit (OS-98).
secrets:
    gitleaks git --config .gitleaks.toml --log-opts="{{base}}..HEAD" .

# Nested Plasma session smoke tests, local only (OS-108); output goes to build/smoke/.
smoke:
    dev/smoke.sh
