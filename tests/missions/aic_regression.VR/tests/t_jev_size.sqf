// what the staff (AIC_fnc_jevAdvisor) is told in a very large battle: 90 groups a side, 40 objectives with long
// names. The size does not grow with the battle, and the operation, the fronts and the store are in it.
// Nothing is sent: the rate guard is full before anything is asked
#include "\z\aic\addons\main\script_component.hpp"

private _id = "JEVSIZE";
private _c = [west, [["jevEnabled", true], ["useRecon", false], ["limitedSupplies", true], ["cacheDistance", 0], ["aggression", 0.5]]] call AIC_T_cmd;
private _groups = [];
for "_i" from 0 to 89 do { _groups pushBack ([west, [-1500 + 20 * (_i % 15), 20 * floor (_i / 15)] call AIC_T_at, 1] call AIC_T_squad); };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_id, count (_c get "groupData") >= 90, format ["%1 groups under command", count (_c get "groupData")]] call AIC_T_check;

private _ids = [];
for "_i" from 0 to 39 do {
    private _o = [_c, [200 * (_i % 8), 400 + 300 * floor (_i / 8)] call AIC_T_at, format [["Harbour quarter of Neochori %1", "The old harbour quarter of Neochori and its warehouses %1"] select (_i == 0), _i], 80, 1 + _i % 5, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x; } forEach [["owner", [east, west] select (_i % 4 == 0)], ["estPower", 120], ["score", 1000 - _i], ["urban", true], ["posture", ["ATTACK", "HOLD", "GIVE"] select (_i % 3)]];
    _ids pushBack (_o get "id");
};
private _enemies = [];
for "_i" from 0 to 89 do {
    _enemies pushBack createHashMapFromArray [["group", grpNull], ["pos", [150 * (_i % 10), 400 + 150 * floor (_i / 10)] call AIC_T_at], ["err", 0],
        ["type", ["INF", "MOTOR", "MECH", "ARMOR", "STATIC", "ARTY"] select (_i % 6)], ["power", 12], ["lastSeen", time - _i]];
};
_c set ["knownEnemies", _enemies];
_c set ["enemyPower", 1080];
[_c] call AIC_fnc_clusterThreats;
private _main = _ids select 0;
_c set ["operation", createHashMapFromArray [["n", 3], ["main", _main], ["supports", _ids select [1, 6]], ["start", time - 600], ["lossShare", 0.35], ["reserveTo", ""], ["next", _ids select 7]]];
_c set ["garrisons", createHashMapFromArray [[_ids select 2, createHashMapFromArray [["secondLine", 20], ["present", 0], ["desired", 20]]]]];
_c set ["wounded", [createHashMap, createHashMap]];

private _state = createHashMap;
private _ms = 0;
isNil {
    private _t = diag_tickTime;
    _state = [_c] call AIC_fnc_jevState;
    _ms = 1000 * (diag_tickTime - _t);
};
private _objs = _state getOrDefault ["objs", []];
private _op = _state getOrDefault ["operation", "none"];
if !(_op isEqualType createHashMap) then { _op = createHashMap; };
[_id, (_op getOrDefault ["main", ""]) isEqualTo _main && { count (_op getOrDefault ["supports", []]) == 4 } && { (_op getOrDefault ["losses", ""]) isEqualTo "heavy" }
    && { (_op getOrDefault ["reserve", ""]) isEqualTo "kept" } && { "next" in _op }, format ["the operation is in it (%1)", _op]] call AIC_T_check;
[_id, count _objs == 8 && { (_objs findIf { (_x getOrDefault ["front", ""]) isEqualTo "give up" }) >= 0 } && { ({ "second_line" in _x } count _objs) == 1 }
    && { (_objs findIf { count (_x get "name") > 40 }) < 0 }, format ["eight places, with their front orders and the second line (%1)", _objs apply { [_x getOrDefault ["front", "-"], "second_line" in _x] }]] call AIC_T_check;
[_id, (_state getOrDefault ["supplies", ""]) in ["full", "half", "low", "empty"] && { (_state getOrDefault ["wounded", -1]) == 2 } && { (_state getOrDefault ["odds", ""]) isNotEqualTo "" },
    format ["store '%1', %2 wounded, odds '%3'", _state getOrDefault ["supplies", ""], _state getOrDefault ["wounded", -1], _state getOrDefault ["odds", ""]]] call AIC_T_check;

private _hq = [_c, _c getOrDefault ["mainBase", AIC_BASE_ID]] call AIC_fnc_getObjective;
if (count _hq > 0) then {
    private _was = _hq getOrDefault ["owner", west];
    _hq set ["owner", east];
    private _lost = ([_c] call AIC_fnc_jevState) getOrDefault ["supplies", ""];
    _hq set ["owner", _was];
    [_id, _lost isEqualTo "empty", format ["the main base is lost: its store is not ours ('%1')", _lost]] call AIC_T_check;
};

// the advisor builds its questions over it; the full rate guard keeps them here
private _jev = AIC_ns get "jev";
private _keys = ["available", "askTimes", "probeTime"];
private _kept = createHashMap;
{ if (_x in _jev) then { _kept set [_x, _jev get _x]; }; } forEach _keys;
private _open = count (_jev getOrDefault ["pending", createHashMap]);
private _full = [];
for "_k" from 1 to (([createHashMap, "jevMaxPerMinute"] call AIC_fnc_getSetting) max 1) do { _full pushBack diag_tickTime; };
_jev set ["askTimes", _full];
_jev set ["available", true];
[_c] call AIC_fnc_jevAdvisor;
[_id, count (_jev getOrDefault ["pending", createHashMap]) <= _open && { "lastAdviceAsked" in _c }, "the questions were built and nothing was sent"] call AIC_T_check;
private _sState = count ([_state] call AIC_fnc_jevToJSON);
private _sAsk = count ([_jev getOrDefault ["advisorQuestions", createHashMap]] call AIC_fnc_jevToJSON);
{ if (_x in _kept) then { _jev set [_x, _kept get _x]; } else { _jev deleteAt _x; }; } forEach _keys;
[_id, _sState < 7000 && { _sAsk > 1000 } && { _sAsk < 6000 }, format ["%1 characters of state (less than 7000) and %2 of questions (less than 6000)", _sState, _sAsk]] call AIC_T_check;
[_id, _ms < 100, format ["the state of 90 groups takes %1 ms", _ms toFixed 1]] call AIC_T_check;
