/*
    Function: AIC_fnc_jevCallback

    Description:
        Receives an answer of the "aic_jev" extension from the
        "ExtensionCallback" mission event handler installed by
        AIC_fnc_jevInit (unscheduled, so it only parses and stores).
        _data is a string that parseSimpleArray reads as
        [id, ok (bool), payload]. The pending record of that id (see
        AIC_fnc_jevAsk) names the tag; on success payload is an array of
        [qid, type, value, confidence, probsArray] entries that are stored
        in AIC_ns "jev" "answered" under the tag as a HashMap
            qid -> {"type", "value", "confidence", "probs" (HashMap key -> p)}
        What comes back is not trusted: only questions that were asked count
        (pending "asks"), with an answer of their type, a choice only when it
        is one of the keys offered, a probability from 0 to 1, a score within
        its levels. Data longer than AIC_JEV_DATA_MAX characters is not read.
        Stored with them are "_time" (diag_tickTime of the answer), "_asked" (diag_tickTime when
        the request was sent, preventing stale out-of-order overwrites),
        "_latency" (s since asked) and "_assault" (the "assault" of the
        pending record, or "assault_id" of "state" when that is a HashMap,
        else "").
        A new HashMap replaces the previous answers of the tag, so a reader
        holding the old one is never changed under its feet. On failure
        payload is the error message; it is kept in "lastError"
        ([diag_tickTime, id, tag, message]) and logged at most once per
        AIC_JEV_LOG_THROTTLE s. Malformed data is dropped (and counted as
        failed) without throwing. Stats: "answered" / "failed" /
        "failStreak" (failures in a row: reset by a stored answer; at
        AIC_JEV_FAIL_STREAK Jev is marked unavailable until the next
        re-probe, see AIC_fnc_jevAsk).

    Parameters:
        0: STRING - extension name (only "aic_jev" is handled)
        1: STRING - function name (only "answer" is handled)
        2: STRING - data, an SQF array literal

    Returns:
        BOOL - true when an answer was stored

    Example:
        addMissionEventHandler ["ExtensionCallback", { _this call AIC_fnc_jevCallback }];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_name", "", [""]], ["_function", "", [""]], ["_data", "", [""]]];

if (!isServer) exitWith { false };
if (_name isNotEqualTo AIC_JEV_EXT || { _function isNotEqualTo "answer" }) exitWith { false };
if (isNil "AIC_ns") exitWith { false };
private _jev = AIC_ns getOrDefault ["jev", createHashMap];
if (!(_jev isEqualType createHashMap) || { count _jev == 0 }) exitWith { false };

private _stats = _jev get "stats";
if (isNil "_stats" || { !(_stats isEqualType createHashMap) }) then {
    _stats = createHashMap;
    _jev set ["stats", _stats];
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
// marked unavailable until the next re-probe (same rule as in AIC_fnc_jevAsk)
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

// --- far longer than any answer: not parsed here, on the game thread
if (count _data > AIC_JEV_DATA_MAX) exitWith {
    // (the request it belongs to is over: "[id," or "[""id"",")
    private _open = _jev getOrDefault ["pending", createHashMap];
    private _head = (_data select [0, 24]) splitString "[]"", ";
    if (_open isEqualType createHashMap && { _head isNotEqualTo [] }) then { _open deleteAt (parseNumber (_head select 0)); };
    ["answer too long"] call _fnc_failed;
    ["Jev: answer of %1 characters not read (limit %2)", [count _data, AIC_JEV_DATA_MAX]] call _logFailure;
    false
};

// --- parse: anything but [id, bool, payload] is malformed
private _parsed = [];
// (parseSimpleArray raises a script error on text that is no array)
if ((_data select [0, 1]) isEqualTo "[" && { (_data select [(count _data) - 1, 1]) isEqualTo "]" }) then { _parsed = parseSimpleArray _data; };
if (!(_parsed isEqualType []) || { count _parsed < 3 }) exitWith {
    ["malformed callback data"] call _fnc_failed;
    ["Jev: malformed callback data (%1 chars)", [count _data]] call _logFailure;
    false
};
_parsed params [["_rawId", "", ["", 0]], ["_ok", false, [false]], "_payload"];
// lazy: parseNumber only takes a string, and the array form would evaluate
// it for a numeric id too (a public-API caller may hand one back unquoted).
// Match exact positive integers so trailing garbage like "1abc" cannot collide.
private _id = -1;
if (_rawId isEqualType "") then {
    private _n = parseNumber _rawId;
    if (_n > 0 && { finite _n } && { (_n toFixed 0) isEqualTo _rawId }) then {
        _id = _n;
    };
} else {
    if (_rawId > 0 && { finite _rawId } && { _rawId == floor _rawId }) then {
        _id = _rawId;
    };
};

// --- the request this answers (dropped by jevAsk when it took too long)
private _pending = _jev get "pending";
if (isNil "_pending" || { !(_pending isEqualType createHashMap) }) exitWith {
    ["Jev: answer for unknown request %1 ignored", [_rawId]] call _logFailure;
    false
};
private _req = _pending get _id;
if (isNil "_req") exitWith {
    ["Jev: answer for unknown request %1 ignored", [_rawId]] call _logFailure;
    false
};
_pending deleteAt _id;
private _now = diag_tickTime;
private _tag = _req getOrDefault ["tag", ""];
private _asked = _req getOrDefault ["time", _now];

// --- failure: the extension passes the HTTP status and detail as the payload
if (!_ok || { isNil "_payload" } || { !(_payload isEqualType []) }) exitWith {
    private _msg = if (!isNil "_payload" && { _payload isEqualType "" }) then { _payload } else { "no payload" };
    [_msg] call _fnc_failed;
    _jev set ["lastError", [_now, _id, _tag, _msg]];
    ["Jev: request %1 (%2) failed: %3", [_id, _tag, _msg]] call _logFailure;
    false
};

// --- answers (a record without "asks" takes any)
private _asks = _req getOrDefault ["asks", createHashMap];
if !(_asks isEqualType createHashMap) then { _asks = createHashMap; };
private _answers = createHashMap;
{
    if !(_x isEqualType []) then { continue };
    _x params [["_qid", "", [""]], ["_type", "", [""]], "_value", ["_confidence", 0, [0]], ["_probs", [], [[]]]];
    if (_qid isEqualTo "" || { isNil "_value" }) then { continue };
    if (count _asks > 0) then {
        (_asks getOrDefault [_qid, ["", []]]) params ["_want", "_range"];
        private _fits = _type isEqualTo _want && {
            switch (_type) do {
                case "noul": { _value isEqualType 0 && { finite _value } && { _value >= 0 } && { _value <= 1 } };
                case "choice": { _value isEqualType "" && { _range isEqualTo [] || { _value in _range } } };
                case "score": { _value isEqualType 0 && { finite _value } && { _value >= 0 } && { !(_range isEqualType 0) || { _value <= _range } } };
                default { false };
            }
        };
        if (!_fits) then { continue };
    };
    private _probMap = createHashMap;
    {
        if (_x isEqualType [] && { count _x >= 2 }) then {
            _x params ["_key", ["_p", 0, [0]]];
            if (!isNil "_key") then {
                _probMap set [[str _key, _key] select (_key isEqualType ""), _p];
            };
        };
    } forEach _probs;
    _answers set [_qid, createHashMapFromArray [
        ["type", _type],
        ["value", _value],
        ["confidence", _confidence],
        ["probs", _probMap]
    ]];
} forEach _payload;

if (count _answers == 0) exitWith {
    ["answer without usable answers"] call _fnc_failed;
    _jev set ["lastError", [_now, _id, _tag, "answer without usable answers"]];
    ["Jev: request %1 (%2) answered without usable answers", [_id, _tag]] call _logFailure;
    false
};

_answers set ["_time", _now];
_answers set ["_asked", _asked];
_answers set ["_latency", (_now - _asked) max 0];
// the assault the questions were about travels with the request (jevAsk keeps
// "assault" in the pending record), so a late answer names the right assault
private _assault = _req getOrDefault ["assault", ""];
if !(_assault isEqualType "") then { _assault = ""; };
if (_assault isEqualTo "") then {
    private _reqState = _req getOrDefault ["state", createHashMap];
    if (_reqState isEqualType createHashMap) then {
        _assault = _reqState getOrDefault ["assault_id", ""];
        if !(_assault isEqualType "") then { _assault = ""; };
    };
};
_answers set ["_assault", _assault];

private _answered = _jev get "answered";
if (isNil "_answered" || { !(_answered isEqualType createHashMap) }) then {
    _answered = createHashMap;
    _jev set ["answered", _answered];
};
private _prevAns = _answered getOrDefault [_tag, createHashMap];
private _prevAsked = if (_prevAns isEqualType createHashMap) then { _prevAns getOrDefault ["_asked", -1e6] } else { -1e6 };
private _stored = false;
if (!(_prevAsked isEqualType 0) || { _asked >= _prevAsked }) then {
    _answered set [_tag, _answers];
    _stats set ["answered", (_stats getOrDefault ["answered", 0]) + 1];
    _stats set ["failStreak", 0];
    _stored = true;
};

_stored
