/*
 * Name: AIC_fnc_hHour
 * Description:
 *   The attacks of an operation start together (setting "hHour"): the main
 *   attack at the hour, the supporting ones AIC_HHOUR_SUPPORT s before it, so
 *   the defenders look the other way. Asked by AIC_fnc_assaultCycle for
 *   an assault that could go in now (enough of it in place, strong enough,
 *   not waiting for the night or a scout).
 *   Such an assault waits for the others of its operation that still gather
 *   (state STAGE and not ready themselves): for the main attack
 *   AIC_HHOUR_WAIT s, for supporting attacks with somebody at their assembly
 *   area AIC_HHOUR_WAIT_MAIN s, both from the time it could have gone in for
 *   the first time (assault "hReady"). One that waits for its rest (setting
 *   "waitForRest", assault "restUntil") is waited for longer: the main attack
 *   until that wait is over, a supporting one AIC_HHOUR_WAIT s. So no attack
 *   waits for good. Has one
 *   of them gone in already (it came under fire), nobody waits. A supporting
 *   attack that comes in a column counts as there if the column will be within
 *   that time (assault "columnsDue", AIC_fnc_columnWatch): all of it arrives at
 *   once, and nobody before that. The same for AIC_HHOUR_DISMOUNT s after it
 *   should have got there: its men get out and walk the last bit.
 *   Then all that are ready get their time (assault "hHour"): as soon as the
 *   guns have fired and the helicopters are there (assault "hNeed", s from
 *   now). An hour once given stays, unless the assault turns out too weak or
 *   has to wait for the night or a scout: AIC_fnc_assaultCycle takes it back
 *   then, with the main attack's those of the supporting ones that still
 *   gather, and all ask again. An assault by itself goes at once, or when
 *   its helicopters are there (AIC_fnc_airHold).
 *   Operation "hHour" keeps the hour of the main attack.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the assault
 *   2: NUMBER  - s it needs before it can start (preparatory fire, flight)
 *
 * Returns:
 *   BOOL - true: it goes in now
 *
 * Example:
 *   if (_goNow && {!([_cmd, _assault, 100] call AIC_fnc_hHour)}) then {_goNow = false};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_assault", createHashMap, [createHashMap]], ["_need", 0, [0]]];

if (count _assault == 0 || {!(([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {true};
private _now = time;
private _id = _assault get "id";
if !("hReady" in _assault) then {_assault set ["hReady", _now]};
_assault set ["hNeed", _need];
_assault set ["hSeen", _now];
if ("hHour" in _assault) exitWith {_now >= (_assault get "hHour")};

private _op = _cmd getOrDefault ["operation", createHashMap];
private _main = _op getOrDefault ["main", ""];
private _ids = [_main] + (_op getOrDefault ["supports", []]);
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
private _others = if (_id in _ids) then {
    ((_ids - [_id]) apply {_assaults getOrDefault [_x, createHashMap]}) select {count _x > 0}
} else {[]};
private _gone = (_others findIf {(_x getOrDefault ["state", ""]) isEqualTo "GO"}) >= 0;
_others = _others select {(_x getOrDefault ["state", ""]) isEqualTo "STAGE"};
// (ready: it could go in as of its last cycle)
private _fresh = AIC_HHOUR_FRESH max (2.5 * ([_cmd, "loopInterval"] call AIC_fnc_getSetting));
private _ready = _others select {(_now - (_x getOrDefault ["hSeen", -1e6])) < _fresh};
private _late = _others select {(_now - (_x getOrDefault ["hSeen", -1e6])) >= _fresh};
private _waited = _now - (_assault get "hReady");
private _wait = !_gone && {(_late findIf {
    // (it has somebody in place and waits for those who are nearly there, AIC_fnc_assaultCycle)
    private _rests = _now < (_x getOrDefault ["restUntil", -1]);
    if ((_x get "id") isEqualTo _main) then {_waited < AIC_HHOUR_WAIT || {_rests}} else {(_waited < AIC_HHOUR_WAIT_MAIN || {_rests && {_waited < AIC_HHOUR_WAIT}}) && {
        (_x getOrDefault ["firstArrive", -1]) >= 0
        || {((values (_x getOrDefault ["columnsDue", createHashMap])) findIf {_x - _now < AIC_HHOUR_WAIT_MAIN - _waited && {_now - _x < AIC_HHOUR_DISMOUNT}}) >= 0}
    }}
}) >= 0};
if (_wait) exitWith {false};

// everybody who is ready gets his time
_ready = ([_assault] + _ready) select {!("hHour" in _x)};
private _withMain = count _ready > 1 && {(_ready findIf {(_x get "id") isEqualTo _main}) >= 0};
private _hour = _now;
{
    private _before = [0, AIC_HHOUR_SUPPORT] select (_withMain && {(_x get "id") isNotEqualTo _main});
    _hour = _hour max (_now + (_x getOrDefault ["hNeed", 0]) + _before);
} forEach _ready;
{
    private _at = _hour - ([0, AIC_HHOUR_SUPPORT] select (_withMain && {(_x get "id") isNotEqualTo _main}));
    _x set ["hHour", _at];
    // (the general is there at the hour, not up to a cycle later)
    if (_at > _now + 1) then {
        [_cmd, _at - _now] spawn {
            params ["_cmd", "_in"];
            sleep _in;
            [_cmd, "an assault starts"] call AIC_fnc_requestReplan;
        };
    };
} forEach _ready;
if (_id in _ids) then {_op set ["hHour", _hour]};
if (_hour > _now + 1) then {
    ["%1: assaults on %2 start in %3 s%4", [
        _cmd getOrDefault ["side", sideUnknown], _ready apply {_x get "id"}, round (_hour - _now),
        if (_withMain) then {format [", the supporting ones %1 s earlier", AIC_HHOUR_SUPPORT]} else {["", format [", after waiting %1 s for the others", round _waited]] select (_waited > 1)}
    ]] call AIC_fnc_log;
};
_now >= (_assault get "hHour")
