// Jev SQF suite: jevToJSON, jevCallback, jevAnswers, jevState and jevAdvisor hooks
#include "\z\aic\addons\main\script_component.hpp"

private _id = "JEV";
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };

// save jev state to restore cleanly at end
private _jev = AIC_ns getOrDefault ["jev", createHashMap];
private _savedAvailable = _jev getOrDefault ["available", false];
private _savedReason = _jev getOrDefault ["reason", ""];
private _savedProbe = _jev getOrDefault ["probeTime", -1e6];
private _savedNext = _jev getOrDefault ["nextId", 1];
private _rawPending = _jev getOrDefault ["pending", createHashMap];
private _savedPending = if (_rawPending isEqualType createHashMap) then { [_rawPending] call AIC_T_deepCopy } else { _rawPending };
private _rawAnswered = _jev getOrDefault ["answered", createHashMap];
private _savedAnswered = if (_rawAnswered isEqualType createHashMap) then { [_rawAnswered] call AIC_T_deepCopy } else { _rawAnswered };
private _rawStats = _jev getOrDefault ["stats", createHashMap];
private _savedStats = if (_rawStats isEqualType createHashMap) then { [_rawStats] call AIC_T_deepCopy } else { _rawStats };
private _hasAskTimes = "askTimes" in _jev;
private _rawAskTimes = _jev getOrDefault ["askTimes", []];
private _savedAskTimes = if (_rawAskTimes isEqualType []) then { [_rawAskTimes] call AIC_T_deepCopy } else { _rawAskTimes };
private _hasLastError = "lastError" in _jev;
private _rawLastError = _jev getOrDefault ["lastError", []];
private _savedLastError = if (_rawLastError isEqualType [] || { _rawLastError isEqualType createHashMap }) then { [_rawLastError] call AIC_T_deepCopy } else { _rawLastError };
private _hasFailLogTime = "failLogTime" in _jev;
private _savedFailLogTime = _jev getOrDefault ["failLogTime", -1e6];
private _savedRetry = _jev getOrDefault ["retry", -1];
private _hasLastEnemyPow = "lastEnemyPow_WEST" in _jev;
private _rawLastEnemyPow = _jev getOrDefault ["lastEnemyPow_WEST", []];
private _savedLastEnemyPow = if (_rawLastEnemyPow isEqualType [] || { _rawLastEnemyPow isEqualType createHashMap }) then { [_rawLastEnemyPow] call AIC_T_deepCopy } else { _rawLastEnemyPow };

// ---------------------------------------------------------------- jevToJSON
[_id, ([nil] call AIC_fnc_jevToJSON) isEqualTo "null", "jevToJSON: nil -> null"] call AIC_T_check;
[_id, ([true] call AIC_fnc_jevToJSON) isEqualTo "true" && { ([false] call AIC_fnc_jevToJSON) isEqualTo "false" }, "jevToJSON: booleans"] call AIC_T_check;
[_id, ([12345678] call AIC_fnc_jevToJSON) isEqualTo "12345678" && { ([1e-05] call AIC_fnc_jevToJSON) isEqualTo "0.00001" } && { ([-4.25] call AIC_fnc_jevToJSON) isEqualTo "-4.25" },
    "jevToJSON: integers, small decimals and negatives"] call AIC_T_check;
private _esc = ["say ""hi"" \ " + toString [10, 9, 13, 1]] call AIC_fnc_jevToJSON;
[_id, _esc isEqualTo """say \""hi\"" \\ \n\t\r\u0001""", format ["jevToJSON: escaping (%1)", _esc]] call AIC_T_check;
private _arr = [[1, "two", nil, west, [3]]] call AIC_fnc_jevToJSON;
[_id, _arr isEqualTo "[1,""two"",null,null,[3]]", format ["jevToJSON: mixed array (%1)", _arr]] call AIC_T_check;
private _jObj = [createHashMapFromArray [["k", 42], [2, true]]] call AIC_fnc_jevToJSON;
[_id, (_jObj find """k"":42") >= 0 && { (_jObj find """2"":true") >= 0 }, format ["jevToJSON: HashMap (%1)", _jObj]] call AIC_T_check;

// ---------------------------------------------------------------- jevAsk guards (offline)
private _dummyQ = createHashMapFromArray [["q", createHashMapFromArray [["type", "noul"], ["instructions", "ok?"]]]];
_jev set ["available", false];
_jev set ["probeTime", diag_tickTime];
_jev set ["stats", createHashMapFromArray [["asked", 0], ["answered", 0], ["failed", 0], ["failStreak", 0], ["tokens", 0]]];
private _askEmptyTag = ["", "s", _dummyQ] call AIC_fnc_jevAsk;
private _askEmptyQ = ["test_jev_tag", "s", createHashMap] call AIC_fnc_jevAsk;
private _askUnavail = ["test_jev_tag", "s", _dummyQ] call AIC_fnc_jevAsk;
[_id, _askEmptyTag == -1 && { _askEmptyQ == -1 } && { _askUnavail == -1 },
    format ["jevAsk returns -1 for empty tag (%1), empty questions (%2) and unavailable (%3)", _askEmptyTag, _askEmptyQ, _askUnavail]] call AIC_T_check;

// rate guard + pending timeout cleanup without calling callExtension
_jev set ["available", true];
_jev set ["probeTime", diag_tickTime];
private _pending = _jev get "pending";
private _stats = _jev get "stats";
_pending set [9003, createHashMapFromArray [
    ["tag", "stale_tag"],
    ["time", diag_tickTime - AIC_JEV_PENDING_TIMEOUT - 5],
    ["assault", ""]
]];
private _maxPer = ([createHashMap, "jevMaxPerMinute"] call AIC_fnc_getSetting) max 1;
private _fullAskTimes = [];
for "_k" from 1 to _maxPer do { _fullAskTimes pushBack diag_tickTime; };
_jev set ["askTimes", _fullAskTimes];
private _askRate = ["test_jev_tag", "s", _dummyQ] call AIC_fnc_jevAsk;
[_id, _askRate == -1 && { !(9003 in _pending) } && { (_stats getOrDefault ["failed", 0]) == 1 },
    format ["jevAsk drops timed-out pending and enforces rate guard (ret %1, failed %2)", _askRate, _stats getOrDefault ["failed", 0]]] call AIC_T_check;

// ---------------------------------------------------------------- jevCallback & jevAnswers
_jev set ["available", true];
_jev set ["probeTime", diag_tickTime];
_jev set ["askTimes", []];
_jev set ["stats", createHashMapFromArray [["asked", 0], ["answered", 0], ["failed", 0], ["failStreak", 0], ["tokens", 0]]];
_stats = _jev get "stats";

private _ignored = ["other_ext", "answer", "[]"] call AIC_fnc_jevCallback;
private _malformed = ["aic_jev", "answer", "not_an_array"] call AIC_fnc_jevCallback;
[_id, !_ignored && { !_malformed } && { (_stats getOrDefault ["failed", 0]) == 1 } && { (_stats getOrDefault ["failStreak", 0]) == 1 },
    "jevCallback ignores foreign extensions and counts malformed payloads"] call AIC_T_check;

// match fn_jevAsk contract: numeric key in pending, {"tag","time","assault"}, string id in callback
_pending set [9001, createHashMapFromArray [
    ["tag", "test_jev_tag"],
    ["time", diag_tickTime - 1.5],
    ["assault", "OBJ_1"]
]];
private _cbOk = ["aic_jev", "answer", str ["9001", true, [
    ["posture", "choice", "defensive", 0.85, [["offensive", 0.05], ["balanced", 0.1], ["defensive", 0.85]]],
    ["attack_now", "noul", 0.2, 0.6, [["true", 0.2], ["false", 0.8]]],
    ["risk", "score", 2.8, 0.1, []]
]]] call AIC_fnc_jevCallback;
private _ans = ["test_jev_tag", 60] call AIC_fnc_jevAnswers;
private _ansExpired = ["test_jev_tag", -1] call AIC_fnc_jevAnswers;
[_id, _cbOk && { !(9001 in _pending) } && { (_stats getOrDefault ["failStreak", -1]) == 0 } && { (_stats getOrDefault ["answered", 0]) == 1 },
    "jevCallback stores answers, clears pending and resets failStreak"] call AIC_T_check;
[_id, count _ans > 0 && { ((_ans get "posture") get "value") isEqualTo "defensive" } && { (_ans getOrDefault ["_assault", ""]) isEqualTo "OBJ_1" } && { count _ansExpired == 0 },
    "jevAnswers returns fresh tag answers with assault_id and hides expired answers"] call AIC_T_check;

// out-of-order stale response must not overwrite newer _asked answers
_pending set [9004, createHashMapFromArray [
    ["tag", "test_jev_tag"],
    ["time", diag_tickTime - 10],
    ["assault", "OBJ_OLD"]
]];
private _cbStale = ["aic_jev", "answer", str ["9004", true, [
    ["posture", "choice", "offensive", 0.9, [["offensive", 0.9], ["defensive", 0.1]]]
]]] call AIC_fnc_jevCallback;
private _ansAfterStale = ["test_jev_tag", 60] call AIC_fnc_jevAnswers;
[_id, !_cbStale && { !(9004 in _pending) } && { (_stats getOrDefault ["answered", -1]) == 1 } && { ((_ansAfterStale get "posture") get "value") isEqualTo "defensive" } && { (_ansAfterStale getOrDefault ["_assault", ""]) isEqualTo "OBJ_1" },
    "jevCallback ignores stale out-of-order response with older _asked timestamp"] call AIC_T_check;

// what comes back is not trusted: only what was asked, of its type and in range
_pending set [9005, createHashMapFromArray [
    ["tag", "test_jev_untrusted"], ["time", diag_tickTime - 1], ["assault", ""],
    ["asks", createHashMapFromArray [
        ["posture", ["choice", ["offensive", "balanced", "defensive"]]],
        ["main_effort", ["choice", ["OBJ_1", "OBJ_2"]]],
        ["risk", ["score", 3]],
        ["attack_now", ["noul", []]],
        ["break_off", ["noul", []]]
    ]]
]];
["aic_jev", "answer", str ["9005", true, [
    ["posture", "choice", "surrender", 0.9, []],
    ["main_effort", "choice", "OBJ_2", 7, []],
    ["risk", "score", 40, 0.9, []],
    ["attack_now", "choice", "yes", 0.9, []],
    ["break_off", "noul", 0.9, 0.8, []],
    ["hold_target", "choice", "OBJ_1", 1, []],
    ["commit", "noul", 1, 1, []]
]]] call AIC_fnc_jevCallback;
private _sure = ((["test_jev_untrusted", 60] call AIC_fnc_jevAnswers) getOrDefault ["main_effort", createHashMap]) getOrDefault ["confidence", -1];
[_id, _sure == 1, format ["a confidence of 7 counts as 1 (%1)", _sure]] call AIC_T_check;
private _kept = (keys (["test_jev_untrusted", 60] call AIC_fnc_jevAnswers)) select { (_x select [0, 1]) isNotEqualTo "_" };
_kept sort true;
[_id, _kept isEqualTo ["break_off", "main_effort"],
    format ["jevCallback keeps only answers that fit what was asked (%1)", _kept]] call AIC_T_check;

// an answer far too long is not parsed, and its request is over
_pending set [9006, createHashMapFromArray [["tag", "test_jev_untrusted"], ["time", diag_tickTime], ["assault", ""]]];
private _block = "0123456789abcdef";
while { count _block <= AIC_JEV_DATA_MAX } do { _block = _block + _block; };
private _cbLong = ["aic_jev", "answer", "[""9006"",true,[[""posture"",""choice"",""" + _block + """,1,[]]]]"] call AIC_fnc_jevCallback;
[_id, !_cbLong && { !(9006 in _pending) }, format ["jevCallback does not read an answer of %1 characters", count _block]] call AIC_T_check;
(_jev get "answered") deleteAt "test_jev_untrusted";

// failure streak trips availability
_stats set ["failStreak", AIC_JEV_FAIL_STREAK - 1];
_pending set [9002, createHashMapFromArray [["tag", "test_jev_tag"], ["time", diag_tickTime], ["assault", ""]]];
private _cbFail = ["aic_jev", "answer", str ["9002", false, "HTTP 503"]] call AIC_fnc_jevCallback;
[_id, !_cbFail && { !(_jev getOrDefault ["available", true]) } && { (_jev getOrDefault ["lastError", []]) param [3, ""] isEqualTo "HTTP 503" },
    "jevCallback marks Jev unavailable after AIC_JEV_FAIL_STREAK failures"] call AIC_T_check;

// the longer it fails, the rarer it is asked; an answer ends that
private _waits = [];
_stats set ["failStreak", AIC_JEV_FAIL_STREAK - 1];
for "_i" from 1 to 6 do {
    _jev set ["available", true];
    ["HTTP 503"] call AIC_fnc_jevFailed;
    _waits pushBack (_jev getOrDefault ["retry", -1]);
};
[_id, _waits isEqualTo [60, 120, 240, 480, 900, 900], format ["the pauses between two tries grow (%1)", _waits]] call AIC_T_check;
_jev set ["available", true];
_pending set [9007, createHashMapFromArray [["tag", "test_jev_untrusted"], ["time", diag_tickTime], ["assault", ""]]];
["aic_jev", "answer", str ["9007", true, [["risk", "score", 1, 0.9, []]]]] call AIC_fnc_jevCallback;
[_id, !("retry" in _jev) && { (_stats get "failStreak") == 0 }, "an answer ends the pauses"] call AIC_T_check;
(_jev get "answered") deleteAt "test_jev_untrusted";

// a refused key: no second try right after, and nothing the service wrote is kept
_pending set [9008, createHashMapFromArray [["tag", "test_jev_untrusted"], ["time", diag_tickTime], ["assault", ""]]];
["aic_jev", "answer", str ["9008", false, "HTTP 401: invalid key abc-not-a-key"]] call AIC_fnc_jevCallback;
private _kept401 = str [_jev get "lastError", _jev get "reason"];
[_id, !(_jev get "available") && { (_jev getOrDefault ["retry", -1]) == 60 } && { (_kept401 find "401") >= 0 } && { (_kept401 find "abc-not-a-key") < 0 },
    format ["a refused key stops the questions at once, its text is not kept (%1)", _kept401]] call AIC_T_check;
_stats set ["failStreak", 0];
_jev deleteAt "retry";

// ---------------------------------------------------------------- jevState & jevAdvisor hooks
private _c = [west, [
    ["jevEnabled", true], ["jevWeight", 0.6], ["jevMinConfidence", 0.3],
    ["useRecon", false], ["manageGarrisons", false], ["reserveRatio", 0], ["aggression", 0.5]
]] call AIC_T_cmd;
[west, [0, 0] call AIC_T_at, 8] call AIC_T_squad;
[west, [40, 0] call AIC_T_at, 8] call AIC_T_squad;
private _e = [east, [0, 1200] call AIC_T_at, 4] call AIC_T_squad;
sleep 0.5;
private _obj = [_c, [0, 1200] call AIC_T_at, "TargetBase", 200, 2, "BASE", true] call AIC_fnc_addObjective;
_obj set ["owner", east];
_obj set ["estPower", 16];
_obj set ["estTime", time];
private _oid = _obj get "id";

[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_gatherIntel;
// deterministic enemy power (16 == ownPower 16, aggression 0.5 -> BALANCED
// 1.0 before Jev "defensive" pulls it below 0.8 to DEFENSIVE)
_c set ["knownEnemies", [createHashMapFromArray [
    ["group", _e], ["pos", [0, 1200] call AIC_T_at], ["err", 0], ["type", "INF"], ["power", 16], ["lastSeen", time]
]]];
_c set ["enemyPower", 16];
[_c] call AIC_fnc_clusterThreats;
[_c] call AIC_fnc_updateObjectives;
[_c] call AIC_fnc_scoreObjectives;

private _state = [_c] call AIC_fnc_jevState;
[_id, (_state getOrDefault ["side", ""]) isEqualTo "WEST"
    && { count (_state getOrDefault ["objs", []]) >= 1 }
    && { "grp" in _state }
    && { "intel" in _state }
    && { "enemy_est" in _state }
    && { "cap_ready" in _state }
    && { "at" in _state }
    && { "threats_ca" in _state }
    && { "lastEnemyPow" in _c },
    "jevState builds compact commander snapshot with Wave 8 tactical keys"] call AIC_T_check;

// feed advisor_WEST answers directly without hitting extension
_jev set ["available", true];
_jev set ["probeTime", diag_tickTime];
_c set ["lastAdviceAsked", diag_tickTime];
(_jev get "answered") set ["advisor_WEST", +_ans];
(_jev get "answered" get "advisor_WEST") set ["_time", diag_tickTime];

private _advNew = [_c] call AIC_fnc_jevAdvisor;
private _advice = _c get "advice";
[_id, _advNew && { ((_advice get "posture") get "value") isEqualTo "defensive" } && { !("risk" in _advice) },
    "jevAdvisor consumes fresh answers and filters entries below jevMinConfidence"] call AIC_T_check;

[_c] call AIC_fnc_determineStance;
[_id, (_c getOrDefault ["stance", ""]) isEqualTo "DEFENSIVE",
    format ["determineStance follows Jev posture advice (%1)", _c getOrDefault ["stance", ""]]] call AIC_T_check;

private _plan = [_c] call AIC_fnc_allocateForces;
private _atkCount = { (_x get "task") == "ATTACK" } count _plan;
[_id, _atkCount == 0 && { (_advice getOrDefault ["hold_target", ""]) isEqualTo "TargetBase" },
    format ["allocateForces holds new attack on attack_now advice (hold_target '%1')", _advice getOrDefault ["hold_target", ""]]] call AIC_T_check;

// next jevAdvisor cycle records what became of the last advice
[_c] call AIC_fnc_jevAdvisor;
private _last = _c getOrDefault ["adviceLast", createHashMap];
[_id, (_last getOrDefault ["posture", ""]) isEqualTo "defensive" && { (_last getOrDefault ["stance", ""]) isEqualTo "DEFENSIVE" } && { (_last getOrDefault ["held", ""]) isNotEqualTo "" },
    "jevAdvisor records adviceLast summary for next state"] call AIC_T_check;

// a hold ends: after "jevHoldMax" s the planner decides without the staff, later the staff counts again
private _fnc_held = {
    params ["_since"];
    _c set ["advice", createHashMapFromArray [["attack_now", createHashMapFromArray [["type", "noul"], ["value", 0.1], ["confidence", 0.9]]]]];
    if (_since < 0) then { _c deleteAt "adviceHoldSince"; } else { _c set ["adviceHoldSince", time - _since]; };
    _c deleteAt "adviceHoldOver";
    [_c] call AIC_fnc_allocateForces;
    [(_c get "advice") getOrDefault ["hold_target", ""], "adviceHoldOver" in _c, _c getOrDefault ["adviceHoldSince", -1e6]]
};
private _holdNew = [-1] call _fnc_held;
private _holdLong = [901] call _fnc_held;
private _holdAgain = [900 + AIC_ADVICE_HOLD_FREE + 1] call _fnc_held;
(_c get "settings") set ["jevHoldMax", 0];
private _holdEver = [5000] call _fnc_held;
(_c get "settings") set ["jevHoldMax", 900];
[_id, (_holdNew select 0) isEqualTo "TargetBase" && { (time - (_holdNew select 2)) < 5 }, format ["a hold starts its clock with the first attack held back (%1)", _holdNew]] call AIC_T_check;
[_id, (_holdLong select 0) isEqualTo "" && { _holdLong select 1 }, format ["after 900 s the staff's no does not count (%1)", _holdLong]] call AIC_T_check;
[_id, (_holdAgain select 0) isEqualTo "TargetBase" && { (time - (_holdAgain select 2)) < 5 }, format ["%1 s later it counts again, with a new clock (%2)", AIC_ADVICE_HOLD_FREE, _holdAgain]] call AIC_T_check;
[_id, (_holdEver select 0) isEqualTo "TargetBase", format ["jevHoldMax 0: no end (%1)", _holdEver]] call AIC_T_check;

// a savegame in a new session: the clock began anew, nothing from before counts (nothing is asked here)
_c set ["lastAdviceAsked", diag_tickTime];
(_c get "settings") set ["jevInterval", 1e5];
_pending set [9009, createHashMapFromArray [["tag", "advisor_WEST"], ["time", diag_tickTime + 5000], ["assault", ""]]];
_jev set ["askTimes", [diag_tickTime + 5000]];
_jev set ["clock", diag_tickTime + 5000];
[_c] call AIC_fnc_jevAdvisor;
[_id, count (_jev get "pending") == 0 && { count (_jev get "answered") == 0 } && { !("askTimes" in _jev) } && { (_jev get "clock") <= diag_tickTime },
    format ["a clock that began anew: what was asked before is dropped (%1 open)", count (_jev get "pending")]] call AIC_T_check;

// break_off hook in assaultCycle
private _wg = (units ((_c get "groups") select 0));
private _grpW = group (_wg select 0);
[_c, _grpW, "ATTACK", _obj get "pos", _oid, true] call AIC_fnc_issueOrder;
_c set ["advice", createHashMapFromArray [
    ["_assault", _oid],
    ["break_off", createHashMapFromArray [["type", "noul"], ["value", 0.9], ["confidence", 0.8]]]
]];
_c deleteAt "adviceAbortTime";
[_c] call AIC_fnc_assaultCycle;
[_id, !(_oid in (_c getOrDefault ["assaults", createHashMap])) && { (_obj getOrDefault ["failReason", ""]) isEqualTo "advice" },
    format ["assaultCycle aborts assault on break_off advice (failReason '%1')", _obj getOrDefault ["failReason", ""]]] call AIC_T_check;

// restore jev namespace
_jev set ["available", _savedAvailable];
_jev set ["reason", _savedReason];
_jev set ["probeTime", _savedProbe];
if (_savedRetry < 0) then { _jev deleteAt "retry"; } else { _jev set ["retry", _savedRetry]; };
_jev set ["nextId", _savedNext];
_jev set ["pending", _savedPending];
_jev set ["answered", _savedAnswered];
_jev set ["stats", _savedStats];
if (_hasAskTimes) then { _jev set ["askTimes", _savedAskTimes]; } else { _jev deleteAt "askTimes"; };
if (_hasLastError) then { _jev set ["lastError", _savedLastError]; } else { _jev deleteAt "lastError"; };
if (_hasFailLogTime) then { _jev set ["failLogTime", _savedFailLogTime]; } else { _jev deleteAt "failLogTime"; };
if (_hasLastEnemyPow) then { _jev set ["lastEnemyPow_WEST", _savedLastEnemyPow]; } else { _jev deleteAt "lastEnemyPow_WEST"; };
