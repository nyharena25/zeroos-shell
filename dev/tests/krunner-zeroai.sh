# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# ZeroAI KRunner runner (zeroos-krunner-zeroai.md, OS-76): the plugin file is installed, D-Bus
# starts the runner on the first call, the matching rule holds (V-SH51), choosing the match starts
# no process (V-SH52), and KRunner itself loads the plugin and calls it. Needs
# `just build-helpers` first. Whether the match is drawn in KRunner's window stays a manual check:
# the window is not captured by screenshots of the headless session.
set -u
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
runner() {
  dbus-send --session --print-reply --reply-timeout=10000 --dest=org.zeroos.ZeroAIRunner /runner "$@" 2>&1
}
matches() { runner org.kde.krunner1.Match "string:$1" | grep -c 'string "zeroai-unavailable"'; }

if [[ -f "${XDG_DATA_HOME:-$HOME/.local/share}/krunner/dbusplugins/org.zeroos.zeroai-runner.desktop" ]]; then
  pass "plugin file installed in krunner/dbusplugins"
else
  fail "plugin file missing (run just build-helpers, then the smoke test)"
  exit 0
fi

# KRunner first: nothing else has called the runner yet, so if it is running afterwards, KRunner
# loaded the plugin file and called Match itself.
dbus-send --session --print-reply --reply-timeout=15000 --dest=org.kde.krunner /App \
  org.kde.krunner.App.query "string:zero test" >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x zeroos-krunner- >/dev/null && break; sleep 1; done
if pgrep -x zeroos-krunner- >/dev/null; then
  pass "KRunner loaded the plugin and started the runner over D-Bus"
else
  fail "KRunner did not call the runner"
fi

declare -A want=([zero test]=1 [Zero hello world]=1 [zero]=0 [firefox]=0)
for q in "zero test" "Zero hello world" "zero" "firefox"; do
  got=$(matches "$q")
  [[ "$got" == "${want[$q]}" ]] && pass "V-SH51: '$q' gives ${want[$q]} match" || fail "V-SH51: '$q' gives $got, want ${want[$q]}"
done

pid=$(pgrep -n -x zeroos-krunner-)
if [[ -n "$pid" ]]; then
  pass "D-Bus started the runner (pid $pid)"
  reply=$(runner org.kde.krunner1.Run string:zeroai-unavailable string:)
  sleep 1
  if grep -q "^Error" <<<"$reply"; then
    fail "V-SH52: Run returned an error: $reply"
  elif [[ -n "$(pgrep -P "$pid")" ]]; then
    fail "V-SH52: Run started a process: $(pgrep -a -P "$pid")"
  else
    pass "V-SH52: Run returns, no error, no process started"
  fi
else
  fail "runner process not found after the Match calls"
fi

# Neither process notices the nested bus going away: stop them so they do not outlive the session.
pkill -x zeroos-krunner-; pkill -x krunner
