# One command for every check of zeroos-shell (OS-102, OS-108); CI calls the same targets.
# Run inside the zeroos-dev box.
set shell := ["bash", "-euo", "pipefail", "-c"]

# Base commit for the checks that compare with it; CI passes the pull request's base.
base := env("BASE", "origin/main")

# Run every check, in order; stops at the first failure.
check: metadata qml shellcheck diff-check files secrets

# Every Plasma package metadata.json is valid JSON.
metadata:
    find . -name metadata.json -not -path './build/*' -not -path './.git/*' -print0 | xargs -0 -n1 jq empty
    @echo "metadata: ok"

# QML lint (qmllint from Qt 6; warnings are shown, errors fail).
qml:
    find plasmoids theme -name '*.qml' -print0 | xargs -0 qmllint-qt6

# ShellCheck on every shell script.
shellcheck:
    shellcheck -x -P SCRIPTDIR --severity=warning install.sh dev/*.sh dev/tests/*.sh plasmoids/*/contents/code/*.sh session/zeroos-shell-firstrun ci/*.sh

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
