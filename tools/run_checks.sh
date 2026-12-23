#!/bin/sh
# Runs every regression check. Exits non-zero if any check fails.
# Usage: sh tools/run_checks.sh   (needs lua5.3, texlua or LUA=...; python3)
# Set QUICK=1 to skip the long gameplay scenarios.
set -u
cd "$(dirname "$0")/.."
if [ -z "${LUA:-}" ]; then
    for candidate in lua5.3 texlua lua luajit; do
        if command -v "$candidate" >/dev/null 2>&1; then LUA=$candidate; break; fi
    done
fi
: "${LUA:?No Lua interpreter found. Set LUA=...}"
out=$(mktemp -d)
failed=""

run() {
    name=$1; shift
    log="$out/$name.log"
    if "$@" >"$log" 2>&1 && ! grep -q "FAIL" "$log"; then
        echo "ok    $name"
    else
        echo "FAIL  $name"
        tail -n 5 "$log" | sed 's/^/      /'
        failed="$failed $name"
    fi
}

for t in storage tour_model season_story season_book daily_history local_cup \
         controller campaign audio_pool spin_drift; do
    run "$t" "$LUA" "tests/$t.lua"
done
run perf "$LUA" tests/perf.lua .
run visibility "$LUA" tests/visibility.lua .
run solver sh -c "\"$LUA\" tests/compare.lua . > \"$out/solver.txt\" && python3 tests/check.py \"$out/solver.txt\""

scenarios="score_flow simple_menus coach regressions handheld_hud controls checkpoints arcade_flow clubroom road
handheld results guide season_menu season_flow daily_flow campaign_flow
campaign_targets campaign_marker range_art atmosphere tour_flow"
if [ -z "${QUICK:-}" ]; then
    scenarios="$scenarios tour debrief features workshop targets modes goals parts
shop handload wind delay versus duel netver prs props season share"
fi
for s in $scenarios; do
    mkdir -p "$out/$s"
    run "$s" "$LUA" tests/headless.lua . "$out/$s" "$s"
done

if [ -n "$failed" ]; then
    echo "Failed:$failed"
    exit 1
fi
echo "All checks passed."
