/*
    Function: AIC_fnc_jevAsk

    Description:
        Asks the Jev decision model a batch of questions about a state
        (server only). Builds the API body {"model","state","questions"}
        with AIC_fnc_jevToJSON and hands it to the "aic_jev" extension,
        which posts it on a worker thread; the answers come back through
        AIC_fnc_jevCallback and are read with [tag] call AIC_fnc_jevAnswers.
        A pending record {"tag","time","assault","asks"} is kept in AIC_ns
        "jev" "pending" under the request id (a number; passed to the
        extension as a string). "asks" is what may come back: question id ->
        [type, the keys of a choice or the highest level of a score]
        (AIC_fnc_jevCallback takes nothing else). Returns -1 without side effects when Jev is
        unavailable (AIC_fnc_jevInit is called lazily, re-probing at most
        every AIC_JEV_REPROBE s), when the tag or questions are empty, or
        when the rate guard trips: at most "jevMaxPerMinute" requests per
        minute on the server, whatever the number of commanders.
        Pending requests older than AIC_JEV_PENDING_TIMEOUT s (the
        extension itself times out after 10 s plus one retry) are dropped
        and counted as failed here, so a lost callback can't leak records.
        The send counts as failed unless the array form of callExtension
        ([result, extension return code, engine error code]) gives exactly
        "queued" with both codes 0; a non-zero code or "error:nokey" also
        marks Jev unavailable immediately (both codes in "reason"). Backoff:
        every failure (unsent, unanswered, or failed in AIC_fnc_jevCallback)
        adds to "failStreak", a success resets it; after AIC_JEV_FAIL_STREAK
        failures in a row Jev is marked unavailable ("reason", "probeTime"),
        so the re-probe retries once per AIC_JEV_REPROBE s instead of every
        cycle. Stats ("asked", "failed", "failStreak", "tokens" - an
        estimate of a quarter of the body's characters) live in AIC_ns
        "jev" "stats". Failures are logged at most once per
        AIC_JEV_LOG_THROTTLE s.

    Parameters:
        0: STRING  - tag the answers are stored under, e.g. "advisor_EAST"
        1: STRING, ARRAY or HASHMAP - state the questions are about
        2: HASHMAP - question id -> question HashMap in the API shape
                     (see CONTRACT.md, "Jev extension")
        3: STRING  - (optional) model, default the "jevModel" setting

    Returns:
        NUMBER - request id (> 0), or -1 when nothing was sent

    Example:
        private _q = createHashMapFromArray [
            ["ambush", createHashMapFromArray [["type", "noul"], ["instructions", "Is this a good ambush site?"]]]
        ];
        private _id = ["myTag", "narrow valley road, forest both sides", _q] call AIC_fnc_jevAsk;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_tag", "", [""]],
    ["_state", "", ["", [], createHashMap]],
    ["_questions", createHashMap, [createHashMap]],
    ["_model", "", [""]]
];

if (!isServer) exitWith { -1 };
if (_tag isEqualTo "" || { count _questions == 0 }) exitWith { -1 };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _jev = AIC_ns getOrDefault ["jev", createHashMap];
if (!(_jev isEqualType createHashMap) || { count _jev == 0 }) then {
    call AIC_fnc_preInit;
    _jev = AIC_ns get "jev";
};

// --- availability: probe lazily, and again now and then while unavailable
// (a key may be set at runtime, the extension may have been loaded late)
if !(_jev getOrDefault ["available", false]) then {
    if (diag_tickTime - (_jev getOrDefault ["probeTime", -1e6]) >= AIC_JEV_REPROBE) then {
        [] call AIC_fnc_jevInit;
    };
};
if !(_jev getOrDefault ["available", false]) exitWith { -1 };

private _stats = _jev get "stats";
if (isNil "_stats" || { !(_stats isEqualType createHashMap) }) then {
    _stats = createHashMap;
    _jev set ["stats", _stats];
};
private _pending = _jev get "pending";
if (isNil "_pending" || { !(_pending isEqualType createHashMap) }) then {
    _pending = createHashMap;
    _jev set ["pending", _pending];
};
private _logFailure = {
    params ["_msg", "_args"];
    private _now = diag_tickTime;
    if (_now - (_jev getOrDefault ["failLogTime", -1e6]) >= AIC_JEV_LOG_THROTTLE) then {
        _jev set ["failLogTime", _now];
        [_msg, _args] call AIC_fnc_log;
    };
};
// a failed request: counted, and after AIC_JEV_FAIL_STREAK in a row Jev is
// marked unavailable until the next re-probe (same rule in AIC_fnc_jevCallback;
// the streak is only reset by a success, so after a re-probe one more failure
// backs off again)
private _fnc_failed = {
    params ["_why"];
    _stats set ["failed", (_stats getOrDefault ["failed", 0]) + 1];
    private _streak = (_stats getOrDefault ["failStreak", 0]) + 1;
    _stats set ["failStreak", _streak];
    if (_streak >= AIC_JEV_FAIL_STREAK && { (_jev getOrDefault ["available", false]) isEqualTo true }) then {
        _jev set ["available", false];
        _jev set ["reason", format ["%1 failed requests in a row, last: %2", _streak, _why]];
        _jev set ["probeTime", diag_tickTime];
        ["Jev unavailable: %1", [_jev get "reason"]] call AIC_fnc_log;
    };
};

private _maxPerMinute = ([createHashMap, "jevMaxPerMinute"] call AIC_fnc_getSetting) max 1;
private _timedOutLogs = [];
private _rateLimited = false;
private _rateCount = 0;
private _availAfterSweep = true;

// --- requests the extension never answered + fast rate-guard pre-check (atomic)
isNil {
    private _timeoutNow = diag_tickTime;
    {
        private _rec = _pending get _x;
        if (!isNil "_rec" && { _timeoutNow - (_rec getOrDefault ["time", _timeoutNow]) > AIC_JEV_PENDING_TIMEOUT }) then {
            private _deleted = _pending deleteAt _x;
            if (!isNil "_deleted") then {
                [format ["no answer within %1 s", AIC_JEV_PENDING_TIMEOUT]] call _fnc_failed;
                _timedOutLogs pushBack [_x, _deleted getOrDefault ["tag", "?"]];
            };
        };
    } forEach keys _pending;
    _availAfterSweep = (_jev getOrDefault ["available", false]) isEqualTo true;
    if (_availAfterSweep) then {
        private _rawAsk = _jev getOrDefault ["askTimes", []];
        if !(_rawAsk isEqualType []) then { _rawAsk = []; };
        private _askTimes = _rawAsk select { _x isEqualType 0 && { _timeoutNow - _x < 60 } };
        _jev set ["askTimes", _askTimes];
        _rateCount = count _askTimes;
        if (_rateCount >= _maxPerMinute) then { _rateLimited = true; };
    };
};
{
    ["Jev: request %1 (%2) got no answer within %3 s", [_x select 0, _x select 1, AIC_JEV_PENDING_TIMEOUT]] call _logFailure;
} forEach _timedOutLogs;
// a streak of timeouts may just have marked Jev unavailable
if (!_availAfterSweep) exitWith { -1 };
if (_rateLimited) exitWith {
    ["Jev: rate guard, %1 requests in the last minute (jevMaxPerMinute), '%2' not asked", [_rateCount, _tag]] call _logFailure;
    -1
};

// --- body (serialized outside isNil so string work never holds the critical section)
if (_model isEqualTo "") then { _model = [createHashMap, "jevModel"] call AIC_fnc_getSetting; };
private _body = createHashMapFromArray [
    ["model", _model],
    ["state", _state],
    ["questions", _questions]
];
private _json = [_body] call AIC_fnc_jevToJSON;

private _assaultId = "";
if (_state isEqualType createHashMap) then {
    _assaultId = _state getOrDefault ["assault_id", ""];
    if !(_assaultId isEqualType "") then { _assaultId = ""; };
};

// what may come back (AIC_fnc_jevCallback): the ids asked, their type, and
// the keys of a choice or the highest level of a score
private _asks = createHashMap;
{
    if !(_y isEqualType createHashMap) then { continue };
    private _type = _y getOrDefault ["type", ""];
    private _criteria = _y getOrDefault ["criteria", 0];
    _asks set [_x, [_type, switch (true) do {
        case (_type isEqualTo "choice" && { _criteria isEqualType createHashMap }): { keys _criteria };
        case (_type isEqualTo "score" && { _criteria isEqualType [] }): { (count _criteria) - 1 };
        default { [] };
    }]];
} forEach _questions;

// --- send critical section: re-check availability & rate guard, allocate id,
// insert pending record BEFORE callExtension, and update counters atomically
private _sentId = -1;
private _sendFailMsg = "";
private _sendFailId = -1;
private _sendRateMsg = "";
private _becameUnavail = false;
private _becameUnavailWhy = "";
isNil {
    if !((_jev getOrDefault ["available", false]) isEqualTo true) exitWith {};
    private _now = diag_tickTime;
    private _rawAsk = _jev getOrDefault ["askTimes", []];
    if !(_rawAsk isEqualType []) then { _rawAsk = []; };
    private _askTimes = _rawAsk select { _x isEqualType 0 && { _now - _x < 60 } };
    _jev set ["askTimes", _askTimes];
    if (count _askTimes >= _maxPerMinute) exitWith {
        _sendRateMsg = format ["Jev: rate guard, %1 requests in the last minute (jevMaxPerMinute), '%2' not asked", count _askTimes, _tag];
    };

    private _id = _jev getOrDefault ["nextId", 1];
    if (!(_id isEqualType 0) || { _id < 1 }) then { _id = 1; };
    _jev set ["nextId", _id + 1];

    _pending set [_id, createHashMapFromArray [
        ["tag", _tag],
        ["time", _now],
        ["assault", _assaultId],
        ["asks", _asks]
    ]];

    // the array form returns [result, extension return code, engine error code]
    private _result = AIC_JEV_EXT callExtension ["ask", [_id toFixed 0, _model, _json]];
    private _text = "";
    private _retCode = -1;
    private _errCode = -1;
    if (_result isEqualType []) then {
        _result params [["_resText", "", [""]], ["_resRet", 0, [0]], ["_resErr", 0, [0]]];
        _text = _resText;
        _retCode = _resRet;
        _errCode = _resErr;
    };

    if (_errCode != 0 || { _retCode != 0 } || { _text isNotEqualTo "queued" }) exitWith {
        _pending deleteAt _id;
        private _why = format ["'ask' answered '%1' (callExtension error %2, extension return code %3)", _text, _errCode, _retCode];
        [_why] call _fnc_failed;
        if (_errCode != 0 || { _retCode != 0 } || { _text isEqualTo "error:nokey" }) then {
            // the extension went away, refused the call, or has no API key: re-probe after AIC_JEV_REPROBE s
            private _wasAvailable = (_jev getOrDefault ["available", false]) isEqualTo true;
            _jev set ["available", false];
            _jev set ["reason", _why];
            _jev set ["probeTime", diag_tickTime];
            if (_wasAvailable) then {
                _becameUnavail = true;
                _becameUnavailWhy = _why;
            };
        };
        _sendFailId = _id;
        _sendFailMsg = _why;
    };

    _askTimes pushBack _now;
    _jev set ["askTimes", _askTimes];
    _stats set ["asked", (_stats getOrDefault ["asked", 0]) + 1];
    _stats set ["tokens", (_stats getOrDefault ["tokens", 0]) + ceil (count _json / 4)];
    _sentId = _id;
};

if (_sendRateMsg isNotEqualTo "") exitWith {
    [_sendRateMsg, []] call _logFailure;
    -1
};
if (_becameUnavail) then {
    ["Jev unavailable: %1", [_becameUnavailWhy]] call AIC_fnc_log;
};
if (_sendFailMsg isNotEqualTo "") exitWith {
    ["Jev: request %1 (%2) not sent: %3", [_sendFailId, _tag, _sendFailMsg]] call _logFailure;
    -1
};
if (_sentId < 0) exitWith { -1 };

if (AIC_ns getOrDefault ["debug", false] isEqualTo true) then {
    ["Jev: request %1 '%2' sent, %3 questions, %4 chars", [_sentId, _tag, count _questions, count _json]] call AIC_fnc_log;
};

_sentId
