#!/usr/bin/env bash
# Runs the AIC test missions on a local Arma 3 dedicated server (Windows,
# Git Bash) and reports the results from the RPT.
#
#   tests/run-arma-tests.sh                      # all default missions below
#   MISSIONS=aic_scenarios.Stratis SOAK=240 tests/run-arma-tests.sh
#   MISSIONS=aic_stress.Altis SOAK=600 GROUPS_PER_SIDE=80 tests/run-arma-tests.sh   (load test)
#   MISSIONS=aic_battle.Altis SOAK=2700 tests/run-arma-tests.sh   (113 against 102 groups at Kavala)
#   HC=2 MISSIONS=aic_stress.Altis tests/run-arma-tests.sh   (with 2 headless clients)
#   ONLY=t_hc HC=1 MISSIONS=aic_regression.VR tests/run-arma-tests.sh   (only matching test files; several: t_hc,t_army)
#   MODS="@CBA_A3;@ace" ONLY=t_fastrope MISSIONS=aic_scenarios.Stratis tests/run-arma-tests.sh
#       (other mods loaded as well: folder names under <ARMA>/!Workshop or <ARMA>, ";"-separated)
#
# Missions (tests/missions/*): aic_regression.VR (unit checks of the real
# functions + a soak with two live commanders), aic_scenarios.Stratis
# (paradrop flight, fast-rope, hot LZ, fortification), aic_city.Altis
# (large-town and airfield layered garrisons), and aic_airlift.Tanoa
# (inter-airfield plane airlift). Every test with its minutes: tests/README.md;
# which ones a change needs: python tests/choose-tests.py. tests/missions/common/harness.sqf is
# copied into each.
#
# What it touches outside the repo: <ARMA>/MPMissions/<mission> (copied fresh
# every run). The mod is staged in .hemttout/arma-test, the server profile and
# RPTs live there too. HC=N (default 0) also starts N headless clients on
# this PC (each mission has three slots; their RPTs are checked too). Exit
# code 0 only when every check passed (SKIPs are allowed), ONLY= matched at
# least one test if set, and no RPT holds a script error. When the engine crashes,
# its dump and the RPT are kept in .hemttout/crashes.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
ARMA="${ARMA:-/d/SteamLibrary/steamapps/common/Arma 3}"
SOAK="${SOAK:-240}"
# per mission; a run ends as soon as its tests are done (all of Stratis: over 40 min)
TIMEOUT="${TIMEOUT:-5400}"
MISSIONS="${MISSIONS:-aic_regression.VR aic_scenarios.Stratis aic_city.Altis aic_airlift.Tanoa}"
HC="${HC:-0}"
STAGE="$REPO/.hemttout/arma-test"
# extra mods, by folder name (<ARMA>/!Workshop/<name> or <ARMA>/<name>)
MODLIST=""
IFS=';' read -ra _MODS <<< "${MODS:-}"
for M in "${_MODS[@]}"; do
    [ -z "$M" ] && continue
    if [ -d "$ARMA/!Workshop/$M" ]; then MODLIST="$MODLIST;$(cygpath -w "$ARMA/!Workshop/$M")"
    elif [ -d "$ARMA/$M" ]; then MODLIST="$MODLIST;$(cygpath -w "$ARMA/$M")"
    else echo "mod $M not found under $ARMA" >&2; exit 2; fi
done

[ -x "$ARMA/arma3server_x64.exe" ] || { echo "no arma3server_x64.exe in $ARMA" >&2; exit 2; }
if tasklist //FI "IMAGENAME eq arma3server_x64.exe" 2>/dev/null | grep -i "arma3server_x64.exe" >/dev/null; then
    echo "an Arma 3 dedicated server is already running; stop it first" >&2; exit 2
fi

echo "== check"
(cd "$REPO" && hemtt check >/dev/null 2>&1) || { (cd "$REPO" && hemtt check); exit 2; }
echo "== build"
(cd "$REPO" && hemtt build >/dev/null 2>&1) || { (cd "$REPO" && hemtt build); exit 2; }

echo "== stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/@aic_test"
cp -r "$REPO/.hemttout/build/." "$STAGE/@aic_test/"
if [ -d "$REPO/extension/aic_jev/dist" ]; then
    shopt -s nullglob
    _EXT_FILES=("$REPO/extension/aic_jev/dist/"*)
    shopt -u nullglob
    if [ "${#_EXT_FILES[@]}" -gt 0 ]; then
        cp -r "${_EXT_FILES[@]}" "$STAGE/@aic_test/"
    fi
fi
W() { cygpath -w "$1"; }

STATUS=0
TOTAL_RUNS=0
PID=""
HPIDS=""
# Ends process $1 (a number of Git Bash), but only if Windows says that it is a game of this run: arma3server_x64.exe with
# this run's profile folder and port in its command line. A number may belong to another program by now. PowerShell
# holds the process open while it looks, so that its number cannot go to another one in between. Anything else, or
# no answer: nothing is ended, and the log says so. Returns 0 when the process is ended or gone, 1 when it was left alone
end_game() {
    local WP_ SAID_="" TRY_
    WP_="$(cat "/proc/$1/winpid" 2>/dev/null || true)"
    if [ -z "$WP_" ]; then echo "== process $1 is gone already, nothing ended"; return 0; fi
    for TRY_ in 1 2; do
        SAID_="$(AIC_END_PID="$WP_" AIC_END_DIR="$(W "$PROFILE")" AIC_END_PORT="-port=2402" powershell.exe -NoProfile -NonInteractive -Command '
            $h = Get-Process -Id $env:AIC_END_PID -ErrorAction SilentlyContinue
            if (-not $h) { "gone already, nothing ended"; exit }
            try { $null = $h.Handle } catch { "cannot be opened, left alone"; exit }
            $p = Get-CimInstance Win32_Process -Filter "ProcessId=$($env:AIC_END_PID)" -ErrorAction SilentlyContinue
            if (-not $p -or -not $p.CommandLine) { "its command line cannot be read, left alone"; exit }
            $dir = $env:AIC_END_DIR -and $p.CommandLine.IndexOf($env:AIC_END_DIR, [StringComparison]::OrdinalIgnoreCase) -ge 0
            $port = ($p.CommandLine + " ") -match ([regex]::Escape($env:AIC_END_PORT) + "[\s\x22]")
            if ($p.Name -ne "arma3server_x64.exe" -or -not $dir -or -not $port) { "$($p.Name) is not a game of this run (folder $dir, port $port), left alone"; exit }
            try { $h.Kill(); $null = $h.WaitForExit(10000); "ended" } catch { "could not be ended, left alone" }
        ' 2>/dev/null | tr -d '\r' | head -1 || true)"
        if [ -n "$SAID_" ]; then break; fi
    done
    echo "== process $1 (Windows $WP_): ${SAID_:-no answer, left alone}"
    case "$SAID_" in ended|gone*) return 0 ;; *) return 1 ;; esac
}
# ends headless client process $1 and forgets its number once it is ended or gone
end_client() {
    local P_ LEFT_=""
    end_game "$1" || return 1
    wait "$1" 2>/dev/null || true
    for P_ in $HPIDS; do
        if [ "$P_" != "$1" ]; then LEFT_="${LEFT_:+$LEFT_ }$P_"; fi
    done
    HPIDS="$LEFT_"
}
cleanup_procs() {
    for P in $HPIDS $PID; do
        [ -z "$P" ] && continue
        end_game "$P" || true
    done
    HPIDS=""
    PID=""
}
trap cleanup_procs EXIT
trap 'cleanup_procs; exit 130' INT
trap 'cleanup_procs; exit 143' TERM
# escape ONLY for inclusion in an SQF double-quoted string literal
ONLY_SQF="${ONLY:-}"
ONLY_SQF="${ONLY_SQF//\"/\"\"}"
ONLY_SQF="${ONLY_SQF//$'\r'/}"
ONLY_SQF="${ONLY_SQF//$'\n'/}"
for MISSION in $MISSIONS; do
    echo
    echo "######## $MISSION"
    PROFILE="$STAGE/profile-$MISSION"
    mkdir -p "$PROFILE" "$ARMA/MPMissions"
    rm -rf "$ARMA/MPMissions/$MISSION"
    cp -r "$REPO/tests/missions/$MISSION" "$ARMA/MPMissions/"
    cp "$REPO/tests/missions/common/"*.sqf "$ARMA/MPMissions/$MISSION/"
    # saved battle situations, which any mission may build up again (common/situation.sqf)
    if ls "$REPO/tests/situations/"*.sqf >/dev/null 2>&1; then
        mkdir -p "$ARMA/MPMissions/$MISSION/situations"
        cp "$REPO/tests/situations/"*.sqf "$ARMA/MPMissions/$MISSION/situations/"
    fi
    # soak length and (stress mission) groups per side for this run
    printf '\nAIC_T_SOAK = %s;\nAIC_T_GROUPS = %s;\nAIC_T_ROUNDS = %s;\nAIC_T_HC = %s;\nAIC_T_ONLY = "%s";\n' "$SOAK" "${GROUPS_PER_SIDE:-80}" "${ROUNDS:-1}" "$HC" "$ONLY_SQF" > "$ARMA/MPMissions/$MISSION/init.sqf"
    cat > "$STAGE/server-$MISSION.cfg" <<CFG
hostname = "aic-tests";
password = "aic-local-only";
serverCommandPassword = "aic-local-only";
maxPlayers = 4;
persistent = 1;
autoSelectMission = true;
verifySignatures = 0;
kickDuplicate = 0;
headlessClients[] = {"127.0.0.1"};
localClient[] = {"127.0.0.1"};
class Missions { class Test { template = "$MISSION"; difficulty = "Regular"; }; };
CFG

    echo "== server (soak ${SOAK}s, timeout ${TIMEOUT}s)"
    "$ARMA/arma3server_x64.exe" -port=2402 -name=aic -autoInit -showScriptErrors \
        "-config=$(W "$STAGE/server-$MISSION.cfg")" "-profiles=$(W "$PROFILE")" "-mod=$(W "$STAGE/@aic_test")$MODLIST" >/dev/null 2>&1 &
    PID=$!
    # headless clients, once the server has loaded the mission
    HPIDS=""
    if [ "$HC" -gt 0 ]; then
        sleep 20
        for i in $(seq 1 "$HC"); do
            mkdir -p "$PROFILE-hc$i"
            # one at a time, each until it is in the mission (its loop logs
            # "hcLoop:"): a client that connects while another still loads
            # the map gives up; such a client gets one more try
            HSTATE=""
            for TRY in 1 2; do
                if [ "$TRY" -gt 1 ]; then
                    shopt -s nullglob
                    for PREV_RPT in "$PROFILE-hc$i"/*.rpt; do
                        mv "$PREV_RPT" "${PREV_RPT}.try$((TRY - 1))" || true
                    done
                    shopt -u nullglob
                else
                    rm -f "$PROFILE-hc$i"/*.rpt "$PROFILE-hc$i"/*.rpt.try*
                fi
                "$ARMA/arma3server_x64.exe" -client -connect=127.0.0.1 -port=2402 -password=aic-local-only "-name=hc$i" \
                    "-profiles=$(W "$PROFILE-hc$i")" "-mod=$(W "$STAGE/@aic_test")$MODLIST" >/dev/null 2>&1 &
                HP=$!
                HPIDS="$HPIDS $HP"
                HSTATE=""
                for n in $(seq 1 60); do
                    sleep 3
                    H="$(ls -t "$PROFILE-hc$i"/*.rpt 2>/dev/null | head -1 || true)"
                    if [ -n "$H" ] && grep -aq "hcLoop:" "$H"; then HSTATE=in; break; fi
                    if [ -n "$H" ] && grep -aq "giving up" "$H"; then HSTATE=gaveup; break; fi
                    if ! kill -0 "$HP" 2>/dev/null; then HSTATE=gone; break; fi
                done
                echo "== headless client $i (try $TRY): ${HSTATE:-timed out}"
                if [ "$HSTATE" = in ]; then break; fi
                end_client "$HP" || true
                sleep 1
            done
            if [ "$HSTATE" != in ]; then
                echo "headless client $i failed to join mission (state: ${HSTATE:-timed out})" >&2
                if [ "$STATUS" -eq 0 ]; then STATUS=1; fi
            fi
        done
    fi

    rpt() { ls -t "$PROFILE"/*.rpt 2>/dev/null | head -1; }
    START=$(date +%s)
    while :; do
        R="$(rpt || true)"
        if [ -n "$R" ] && grep -aq "AIC_TEST|DONE" "$R"; then break; fi
        if ! kill -0 "$PID" 2>/dev/null; then echo "server exited early" >&2; break; fi
        if [ $(( $(date +%s) - START )) -gt "$TIMEOUT" ]; then echo "timed out" >&2; break; fi
        sleep 5
    done
    sleep 2
    # only the server this run started
    cleanup_procs
    sleep 3

    R="$(rpt || true)"
    if [ -z "$R" ]; then echo "no RPT written" >&2; STATUS=2; continue; fi
    cp "$R" "$STAGE/last-$MISSION.rpt"
    # the engine crashed: its dump (some 35 MB) says what it was doing; $STAGE is wiped by the next run
    for D in "$PROFILE"/*.mdmp "$PROFILE"-hc*/*.mdmp; do
        [ -f "$D" ] || continue
        mkdir -p "$REPO/.hemttout/crashes"
        cp "$D" "$R" "$REPO/.hemttout/crashes/"
        echo "== the engine crashed, dump and RPT kept: $REPO/.hemttout/crashes/$(basename "$D")"
        if [ "$STATUS" -eq 0 ]; then STATUS=1; fi
    done
    echo "== results ($STAGE/last-$MISSION.rpt)"
    grep -a "AIC_TEST|" "$R" | sed 's/^[0-9: ]*//' | grep -av "AIC_TEST|SOAKSTAT\|AIC_TEST|RUN|" || true
    if grep -aq "AIC_TEST|SOAKSTAT" "$R"; then
        echo "== soak stats"
        grep -a "AIC_TEST|SOAKSTAT" "$R" | sed 's/^[0-9: ]*//' | cut -c1-260 || true
    fi
    echo "== script errors"
    RPTS=("$R")
    if [ "$HC" -gt 0 ]; then
        for i in $(seq 1 "$HC"); do
            H="$(ls -t "$PROFILE-hc$i"/*.rpt 2>/dev/null | head -1 || true)"
            if [ -n "$H" ]; then
                cp "$H" "$STAGE/last-$MISSION-hc$i.rpt"
                RPTS+=("$H")
            else
                echo "headless client $i wrote no RPT" >&2
                if [ "$STATUS" -eq 0 ]; then STATUS=1; fi
            fi
        done
    fi
    # (the engine writes the "downloadable content that has been deleted" line at
    # every dedicated-server start, with or without the mod: not an error of ours;
    # nor is a display of one of the game's own vehicles, "unable to compile MFD condition",
    # with the three lines before it, as in tests/aic_results.py)
    ERR=$(for F in "${RPTS[@]}"; do LC_ALL=C awk -v Q="'" '
        { if (match($0, "unable to compile MFD condition " Q)) {
            x = substr($0, RSTART + RLENGTH); sub(Q "[^" Q "]*$", "", x)
            if (index(l3, "Error in expression <" x ">")) { l3 = ""; l2 = ""; l1 = ""; $0 = "" } }
          if (NR > 3) print l3
          l3 = l2; l2 = l1; l1 = $0 }
        END { if (NR > 2) print l3; if (NR > 1) print l2; if (NR > 0) print l1 }' "$F" | sed "/Warning Message: You cannot play\/edit this mission; it is dependent on downloadable content that has been deleted/s/.*//" | grep -a -n -A6 "Error in expression\|Error position\|Error Undefined\|Error Generic\|Error Type\|Error Missing\|Error Zero divisor\|Error Invalid number\|Error Foreign\|Error Local variable\|Error Reserved variable\|Error Bad vehicle type\|Error Not enough elements\|Warning Message:\|Preprocessor failed" | sed "s|^|$(basename "$F"): |" || true; done)
    if [ -n "$ERR" ]; then printf '%s\n' "$ERR" | head -120 || true; if [ "$STATUS" -eq 0 ]; then STATUS=1; fi; else echo "none"; fi
    FAILS=$(grep -ac "AIC_TEST|.*|FAIL|" "$R" || true)
    # (the battle watcher, common/watch.sqf, has ended a battle: a run that was cut short is no pass)
    ALARMS=$(grep -ac "AIC_TEST|WATCH|ALARM|" "$R" || true)
    if [ "$ALARMS" -gt 0 ]; then echo "== the battle watcher rang"; grep -a "AIC_TEST|WATCH|ALARM|" "$R" || true; fi
    DONE=$(grep -ac "AIC_TEST|DONE" "$R" || true)
    RUNS=$(grep -ac "AIC_TEST|RUN|" "$R" || true)
    TOTAL_RUNS=$((TOTAL_RUNS + RUNS))
    if [ "$DONE" -lt 1 ] || [ "$FAILS" -gt 0 ] || [ "$ALARMS" -gt 0 ]; then
        if [ "$STATUS" -eq 0 ]; then STATUS=1; fi
    fi
done
if [ -n "${ONLY:-}" ] && [ "$TOTAL_RUNS" -lt 1 ]; then
    echo "ONLY=${ONLY} matched 0 tests across missions ($MISSIONS)" >&2
    if [ "$STATUS" -eq 0 ]; then STATUS=1; fi
fi
exit $STATUS
