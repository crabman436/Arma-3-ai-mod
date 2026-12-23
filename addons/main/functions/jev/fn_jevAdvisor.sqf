/*
    Function: AIC_fnc_jevAdvisor

    Description:
        The commander's staff officer (server only): commander cycle step
        before AIC_fnc_determineStance (and so before AIC_fnc_scoreObjectives
        and AIC_fnc_allocateForces, which read its advice).
        1. With "jevEnabled" off, the jev functions missing, or Jev
           unavailable (no extension / key, AIC_ns "jev" "available"), the
           commander's "advice" is cleared and nothing is asked: every hook
           then runs its scripted heuristics unchanged. While unavailable,
           AIC_fnc_jevInit re-probes every "retry" s, so a
           key set later ("setKey") or a late-loaded extension is picked up.
        2. Before the old advice is replaced, what the general did with it
           is kept in "adviceLast" (posture advised and stance taken, main
           effort advised and whether it was attacked, hold / commit / abort
           decisions), which AIC_fnc_jevState reports back to the model.
        3. The latest answers for tag "advisor_<side>" (AIC_fnc_jevAnswers,
           at most twice the ask interval plus 60 s old) become "advice":
           a HashMap qid -> {"type", "value", "confidence", "probs"}, only
           entries with confidence >= "jevMinConfidence" (nouls use
           abs(2p - 1)); plus "_time" (answer time) and "_assault" (the
           assault id the questions were about, carried with the request
           and read from the answers, see AIC_fnc_jevCallback).
           "adviceTime" is set.
           Hooks add "hold_reason" / "hold_target" (allocateForces),
           "commit" and "abort" (assaultCycle) to it.
        4. Every "jevInterval" s (0 = "loopInterval") the next batch is
           asked with AIC_fnc_jevState as the state: posture (choice),
           attack_now, break_off, commit_reserve, prep_fires, intel_stale
           (nouls), risk (score 0..3) and, with at least two candidate
           objectives, main_effort (choice over the best five objective ids).
           break_off is only asked about an assault that has lost
           AIC_ADVICE_BREAK_LOSS of its force or has been in its stage for
           AIC_ASSAULT_STALL s, and never while it waits at its assembly
           area for the night ("night_hold") without a loss: an attack that
           goes to plan is not called off. commit_reserve is about the
           assault's own RESERVE groups (state "assault" "roles" /
           "reserve"), intel_stale weighs the scouts already out (state
           "scouts", objective "recon" / "scout").
           "lastAdviceAsked" and "adviceAssault" (informational: the
           assault id of the last batch asked) are set.
        The answers are never waited for: they are consumed on the next
        cycle. With AIC_ns "debug" one line per new batch is logged.

    Parameters:
        0: HASHMAP - commander

    Returns:
        BOOL - true if a new batch of answers was taken into "advice"

    Example:
        [_cmd] call AIC_fnc_jevAdvisor;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith { false };
if (count _cmd == 0) exitWith { false };

private _fnc_clear = {
    _cmd set ["advice", createHashMap];
    _cmd deleteAt "adviceTime";
    false
};

if !(([_cmd, "jevEnabled"] call AIC_fnc_getSetting) isEqualTo true) exitWith { call _fnc_clear };
// a build without the jev category still runs the scripted general
if (isNil "AIC_fnc_jevAsk" || { isNil "AIC_fnc_jevAnswers" } || { isNil "AIC_fnc_jevState" }) exitWith { call _fnc_clear };
if (isNil "AIC_ns") exitWith { call _fnc_clear };

private _jev = AIC_ns getOrDefault ["jev", createHashMap];
if (!(_jev isEqualType createHashMap) || { count _jev == 0 }) then {
    if (!isNil "AIC_fnc_jevInit") then { call AIC_fnc_jevInit; };
    _jev = AIC_ns getOrDefault ["jev", createHashMap];
};
// a savegame loaded after the game was started again: the clock began anew, times
// kept from before lie in the future and what was asked is never answered
if (_jev isEqualType createHashMap) then {
    if (diag_tickTime < (_jev getOrDefault ["clock", 0])) then {
        { _jev deleteAt _x; } forEach ["failLogTime", "askTimes", "probeTime", "retry"];
        { _jev set _x; } forEach [["available", false], ["pending", createHashMap], ["answered", createHashMap], ["nextId", 1 + floor diag_tickTime]];
    };
    _jev set ["clock", diag_tickTime];
};
if ((_cmd getOrDefault ["lastAdviceAsked", -1e6]) > diag_tickTime) then { _cmd deleteAt "lastAdviceAsked"; };

// while unavailable, re-probe every "retry" s, so a key set
// later (setKey) or a late-loaded extension is picked up
if (
    _jev isEqualType createHashMap
    && { !((_jev getOrDefault ["available", false]) isEqualTo true) }
    && { diag_tickTime - (_jev getOrDefault ["probeTime", -1e6]) >= (_jev getOrDefault ["retry", AIC_JEV_REPROBE]) }
    && { !isNil "AIC_fnc_jevInit" }
) then {
    call AIC_fnc_jevInit;
    _jev = AIC_ns getOrDefault ["jev", createHashMap];
};
if (!(_jev isEqualType createHashMap) || { !((_jev getOrDefault ["available", false]) isEqualTo true) }) exitWith { call _fnc_clear };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _tag = format ["advisor_%1", _side];
private _debug = AIC_ns getOrDefault ["debug", false] isEqualTo true;

private _interval = [_cmd, "jevInterval"] call AIC_fnc_getSetting;
if (_interval <= 0) then { _interval = [_cmd, "loopInterval"] call AIC_fnc_getSetting; };
_interval = _interval max 1;
private _minConf = (([_cmd, "jevMinConfidence"] call AIC_fnc_getSetting) max 0) min 1;

// ------------------------------------------------------------------ what became of the last advice
private _old = _cmd getOrDefault ["advice", createHashMap];
if !(_old isEqualType createHashMap) then { _old = createHashMap; };
private _fnc_value = {
    params ["_map", "_qid", "_default"];
    private _rec = _map getOrDefault [_qid, createHashMap];
    if !(_rec isEqualType createHashMap) exitWith { _default };
    private _v = _rec getOrDefault ["value", _default];
    if !(_v isEqualType _default) exitWith { _default };
    _v
};
if (count _old > 0) then {
    private _mainEffort = [_old, "main_effort", ""] call _fnc_value;
    private _plan = _cmd getOrDefault ["plan", []];
    if !(_plan isEqualType []) then { _plan = []; };
    private _meOwn = false;
    if (_mainEffort != "") then {
        private _meObj = [_cmd, _mainEffort] call AIC_fnc_getObjective;
        if (count _meObj > 0) then {
            private _meOwner = _meObj getOrDefault ["owner", sideUnknown];
            _meOwn = (_meOwner isEqualTo _side)
                || { _meOwner isEqualTo sideUnknown && { (_meObj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side } };
        };
    };
    private _attacked = _mainEffort != "" && {
        (_plan findIf {
            _x isEqualType createHashMap
            && { (_x getOrDefault ["objective", ""]) isEqualTo _mainEffort }
            && {
                private _t = _x getOrDefault ["task", ""];
                if (_meOwn) then { _t in ["DEFEND", "REINFORCE", "ATTACK"] } else { _t isEqualTo "ATTACK" }
            }
        }) >= 0
    };
    private _oldTime = _old getOrDefault ["_time", -1];
    private _prevLast = _cmd getOrDefault ["adviceLast", createHashMap];
    private _sameBatch = _prevLast isEqualType createHashMap && { (_prevLast getOrDefault ["_time", -2]) isEqualTo _oldTime };
    private _heldVal = _old getOrDefault ["hold_reason", ""];
    if (_sameBatch && { _heldVal isEqualTo "" }) then { _heldVal = _prevLast getOrDefault ["held", ""]; };
    private _commitVal = ((_old getOrDefault ["commit", false]) isEqualTo true)
        || { _sameBatch && { (_prevLast getOrDefault ["reserve_committed", false]) isEqualTo true } };
    private _abortVal = _old getOrDefault ["abort", ""];
    if (_sameBatch && { _abortVal isEqualTo "" }) then { _abortVal = _prevLast getOrDefault ["aborted", ""]; };
    _cmd set ["adviceLast", createHashMapFromArray [
        ["_time", _oldTime],
        ["posture", [_old, "posture", ""] call _fnc_value],
        ["stance", _cmd getOrDefault ["stance", "BALANCED"]],
        ["main_effort", _mainEffort],
        ["main_effort_attacked", _attacked],
        ["held", _heldVal],
        ["reserve_committed", _commitVal],
        ["aborted", _abortVal]
    ]];
};

// ------------------------------------------------------------------ consume the answers
private _answers = [_tag, _interval * 2 + 60] call AIC_fnc_jevAnswers;
if !(_answers isEqualType createHashMap) then { _answers = createHashMap; };
private _advice = createHashMap;
private _isNew = false;
if (count _answers > 0) then {
    {
        if ((_x select [0, 1]) isEqualTo "_" || { !(_y isEqualType createHashMap) }) then { continue };
        private _value = _y getOrDefault ["value", 0];
        private _conf = _y getOrDefault ["confidence", 0];
        if !(_conf isEqualType 0) then { _conf = 0; };
        if ((_y getOrDefault ["type", ""]) isEqualTo "noul" && { _value isEqualType 0 }) then { _conf = abs (2 * _value - 1); };
        if (_conf < _minConf) then { continue };
        private _rec = +_y;
        _rec set ["confidence", _conf];
        _advice set [_x, _rec];
    } forEach _answers;
    private _answerTime = _answers getOrDefault ["_time", diag_tickTime];
    _isNew = _answerTime isNotEqualTo (_old getOrDefault ["_time", -1]);
    if (!_isNew) then {
        {
            if (_x in _old) then { _advice set [_x, _old get _x]; };
        } forEach ["hold_reason", "hold_target", "commit", "abort"];
    };
    _advice set ["_time", _answerTime];
    // the assault id travels with the request (jevCallback), so an answer
    // consumed a cycle late still names the assault it was about
    private _assault = _answers getOrDefault ["_assault", ""];
    if !(_assault isEqualType "") then { _assault = ""; };
    _advice set ["_assault", _assault];
    _cmd set ["adviceTime", _answerTime];
} else {
    _cmd deleteAt "adviceTime";
};
_cmd set ["advice", _advice];

if (_debug && { _isNew }) then {
    private _fnc_show = {
        params ["_qid"];
        private _rec = _advice getOrDefault [_qid, createHashMap];
        if (count _rec == 0) exitWith { "-" };
        private _v = _rec getOrDefault ["value", "?"];
        if (_v isEqualType 0) then { _v = (round (_v * 100)) / 100; };
        format ["%1(%2)", _v, (round ((_rec getOrDefault ["confidence", 0]) * 100)) / 100]
    };
    ["%1 Jev advice: posture %2, attack_now %3, break_off %4, commit_reserve %5, main_effort %6, risk %7, prep_fires %8, intel_stale %9 (%10 ms)", [
        _side, ["posture"] call _fnc_show, ["attack_now"] call _fnc_show, ["break_off"] call _fnc_show,
        ["commit_reserve"] call _fnc_show, ["main_effort"] call _fnc_show, ["risk"] call _fnc_show,
        ["prep_fires"] call _fnc_show, ["intel_stale"] call _fnc_show,
        round (1000 * (_answers getOrDefault ["_latency", 0]))
    ]] call AIC_fnc_log;
};

// ------------------------------------------------------------------ ask the next batch
if ((diag_tickTime - (_cmd getOrDefault ["lastAdviceAsked", -1e6])) < ((_interval - 1.5) max 1)) exitWith { _isNew };

private _state = [_cmd] call AIC_fnc_jevState;
if (!(_state isEqualType createHashMap) || { count _state == 0 }) exitWith { _isNew };

private _tpl = _jev getOrDefault ["advisorQuestions", createHashMap];
if !(_tpl isEqualType createHashMap && { count _tpl > 0 }) then {
    private _fnc_noul = {
        params ["_question", "_yes", "_no"];
        createHashMapFromArray [
            ["type", "noul"],
            ["instructions", _question],
            ["criteria", createHashMapFromArray [["true", _yes], ["false", _no]]]
        ]
    };

    _tpl = createHashMapFromArray [
        ["posture", createHashMapFromArray [
            ["type", "choice"],
            ["instructions", "Which posture should the commander adopt now? Weigh 'odds', 'baseline_stance', 'opp_trend', 'operation', 'supplies', 'threats_ca', 'at', 'cas_ready' and 'cap_ready'."],
            ["criteria", createHashMapFromArray [
                ["offensive", "Seize initiative, press attacks, accept risk: 'odds' superior, fresh picture, intact reserve, 'supplies' not low, combined-arms match ('at' vs 'threats_ca.arm', 'cas_ready'/'cap_ready' vs AA/air)"],
                ["balanced", "Economy of force: hold key terrain, attack locally where odds and combined arms favour us"],
                ["defensive", "Consolidate & reorganize, dig in, counter-attack only weak probes: outmatched vs 'enemy_est', bleeding, blind, or uncountered 'threats_ca' armor/air"]
            ]]
        ]],
        ["attack_now", [
            "Given 'assault' ('odds', 'in_place', 'staging_reason', 'urban', 'aa') or, without one, the overall 'odds', and 'operation', 'threats_ca', 'at', 'cas_ready', 'cap_ready', intel freshness, daylight and 'opp_trend', should the planned main attack step off or continue now?",
            "Attack now: 'odds' superior, most of the force in place, AT/air cover matches 'threats_ca', picture is fresh, delaying lets enemy reinforce",
            "Wait: force still gathering, 'odds' even or inferior, heavy losses in 'operation', lacking AT or AA-safe air support, blind, or battered"
        ] call _fnc_noul],
        ["break_off", [
            "Has the current attack reached its culminating point (losses, stalled stage, enemy reinforcement, heavy 'urban'/'aa' resistance) so a competent commander should disengage and regroup?",
            "Call it off: unsustainable attrition for no gain, stalled past staging time, or defenders outgrow attackers",
            "Keep going: losses bearable and assault retains combat power or a fresh wave to carry the objective"
        ] call _fnc_noul],
        ["commit_reserve", [
            "Should the current assault commit its own RESERVE groups held at the assembly area (state 'assault': 'roles', 'reserve', 'urban', 'aa') behind the assault force now?",
            "Commit it: assault is in contact, assault elements worn down or objective within reach, delaying wastes the moment",
            "Keep it back: assault not yet in contact, succeeding without it, no reserve held, or needed for consolidation/setback"
        ] call _fnc_noul],
        ["risk", createHashMapFromArray [
            ["type", "score"],
            ["instructions", "How risky is the current plan given 'enemy_est', 'threats_ca', 'at', 'cas_ready', 'cap_ready', and assault 'urban'/'aa'?"],
            ["criteria", [
                "Safe: overwhelming odds, fresh intel, reserve intact, threats countered",
                "Acceptable: favourable odds with known margin and adequate AT/support",
                "Risky: thin margin, stale picture, growing 'opp_trend', uncountered armor/AA/air in 'threats_ca', or small reserve",
                "Reckless: outmatched vs 'enemy_est', blind, or exhausted force committed past culminating point"
            ]]
        ]],
        ["prep_fires", [
            "Should artillery deliver HE preparatory fires on the main objective before the assault steps off? Check 'arty_ready' and assault 'urban'/'aa' first.",
            "Fire prep: 'arty_ready' is true, known defenders or 'urban'/'aa' strongpoints occupy the objective, assault is staging, and danger-close clear (no own troops inside)",
            "No prep fires: 'arty_ready' is false, no worthwhile targets known, no assault staging, or danger-close not clear"
        ] call _fnc_noul],
        ["intel_stale", [
            "Is the enemy picture an unconfirmed estimate too stale or thin to commit forces on? Weigh 'scouts' out/ordered and per-objective 'recon' age (9999 never) and 'scout'.",
            "Unconfirmed estimate: contacts old, sparse, or absent and objectives not recently reconned; strength and positions are guesswork",
            "Confirmed enough: recent contacts or objective recon give a usable picture (scouts already out will refresh it)"
        ] call _fnc_noul]
    ];
    _jev set ["advisorQuestions", _tpl];
};

private _questions = +_tpl;

// prune questions that cannot apply to the current tactical state
private _assaultState = _state getOrDefault ["assault", "none"];
if (_assaultState isEqualTo "none") then {
    _questions deleteAt "break_off";
    _questions deleteAt "commit_reserve";
    _questions deleteAt "prep_fires";
} else {
    if (_assaultState isEqualType createHashMap) then {
        if ((_assaultState getOrDefault ["reserve", "none"]) isNotEqualTo "held") then {
            _questions deleteAt "commit_reserve";
        };
        private _prepOk = (_assaultState getOrDefault ["state", ""]) isEqualTo "STAGE"
            && { (_state getOrDefault ["arty_ready", false]) isEqualTo true };
        if (_prepOk && { !isNil "AIC_fnc_artyGuns" }) then {
            private _aId = _assaultState getOrDefault ["obj", ""];
            private _aObj = if (_aId isEqualType "" && { _aId isNotEqualTo "" }) then { [_cmd, _aId] call AIC_fnc_getObjective } else { createHashMap };
            private _aPos = _aObj getOrDefault ["pos", []];
            if (_aPos isEqualType [] && { count _aPos >= 2 }) then {
                private _gd = _cmd getOrDefault ["groupData", createHashMap];
                _prepOk = ((_cmd getOrDefault ["groups", []]) findIf {
                    private _gRec = if (_gd isEqualType createHashMap) then { _gd getOrDefault [hashValue _x, createHashMap] } else { createHashMap };
                    !isNull _x
                        && { (_gRec getOrDefault ["type", ""]) isEqualTo "ARTY" }
                        && { !((_gRec getOrDefault ["task", "IDLE"]) in ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB"]) }
                        && { ([_x, true, "HE", _aPos] call AIC_fnc_artyGuns) isNotEqualTo [] }
                }) >= 0;
            };
        };
        if (!_prepOk) then {
            _questions deleteAt "prep_fires";
        };
        // an attack with few losses that is on time, or a deliberate night hold
        // without any, is no failing attack: do not ask whether to call it off
        // (assaultCycle aborts on break_off only)
        private _lost = _assaultState getOrDefault ["lost", createHashMap];
        if !(_lost isEqualType createHashMap) then { _lost = createHashMap; };
        private _dead = _lost getOrDefault ["u", 0];
        private _noLoss = (_dead + (_lost getOrDefault ["g", 0])) == 0;
        private _bled = _dead > 0 && { _dead >= (AIC_ADVICE_BREAK_LOSS * (_dead + (_assaultState getOrDefault ["attackers", 0]))) };
        private _late = (_assaultState getOrDefault ["in_stage", 0]) >= AIC_ASSAULT_STALL;
        if ((!_bled && { !_late }) || { _noLoss && { (_assaultState getOrDefault ["night_hold", false]) isEqualTo true } }) then {
            _questions deleteAt "break_off";
        };
    };
};

// the main effort is chosen among actionable best-scored objectives, by id
private _cands = (_state getOrDefault ["objs", []]) select {
    _x isEqualType createHashMap
        && { (_x getOrDefault ["id", ""]) != "" }
        && {
            private _own = _x getOrDefault ["own", "none"];
            _own in ["enemy", "none"] || { _own isEqualTo "us" && { (_x getOrDefault ["enemy", 0]) > 0 } }
        }
};
_cands = _cands select [0, 5];
if (count _cands >= 2) then {
    private _criteria = createHashMap;
    private _operation = _state getOrDefault ["operation", "none"];
    if !(_operation isEqualType createHashMap) then { _operation = createHashMap; };
    private _opMain = _operation getOrDefault ["main", ""];
    private _opSupports = _operation getOrDefault ["supports", []];
    private _opNext = _operation getOrDefault ["next", ""];
    {
        private _uTxt = ["", ", urban"] select ((_x getOrDefault ["urban", false]) isEqualTo true);
        private _rAge = _x getOrDefault ["recon", 9999];
        private _rTxt = if (_rAge >= 9999) then { "never" } else { format ["%1s", _rAge] };
        private _id = _x get "id";
        private _oTxt = switch (true) do {
            case (_opMain isEqualTo _id): { ", main attack of the operation" };
            case (_id in _opSupports): { ", supporting attack of the operation" };
            case (_opNext isEqualTo _id): { ", attacked next" };
            default { "" };
        };
        if ("front" in _x) then { _oTxt = _oTxt + ", front order: " + (_x get "front"); };
        if ("second_line" in _x) then { _oTxt = _oTxt + ", next place behind one we lost"; };
        _criteria set [_id, format ["%1: held by %2, priority %3%9, recon %10, %4 km from HQ bearing %5, enemy power %6 nearby, our power %7 there and %8 on the way%11",
            _x getOrDefault ["name", _x get "id"], _x getOrDefault ["own", "none"], _x getOrDefault ["pri", 1],
            _x getOrDefault ["km", 0], _x getOrDefault ["brg", 0], _x getOrDefault ["enemy", 0],
            _x getOrDefault ["ours", 0], _x getOrDefault ["coming", 0], _uTxt, _rTxt, _oTxt]];
    } forEach _cands;
    _questions set ["main_effort", createHashMapFromArray [
        ["type", "choice"],
        ["instructions", "Which objective should be the main effort: the one the commander concentrates its attacks or its defence on next?"],
        ["criteria", _criteria]
    ]];
};

_cmd set ["adviceAssault", _state getOrDefault ["assault_id", ""]];
_cmd set ["lastAdviceAsked", diag_tickTime];
private _id = [_tag, _state, _questions, [_cmd, "jevModel"] call AIC_fnc_getSetting] call AIC_fnc_jevAsk;
if (_id < 0 && { _debug }) then {
    ["%1 Jev advice: batch not sent (see the Jev log lines)", [_side]] call AIC_fnc_log;
};

_isNew
