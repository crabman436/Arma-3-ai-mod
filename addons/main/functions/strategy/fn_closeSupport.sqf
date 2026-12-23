/*
 * Name: AIC_fnc_closeSupport
 * Description:
 *   Tanks and infantry together (setting "tanksWithInfantry"; called by
 *   AIC_fnc_assaultCycle every cycle for an assault on a built-up place that
 *   goes in). Every armoured vehicle group with the role "SUPPORT" gets a
 *   squad with the role "ASSAULT" to go in with: the one with the fewest
 *   vehicles so far, then the nearest. Of a pair (AIC_fnc_armourPair) the
 *   second one goes with the squad of the first. AIC_fnc_followWatch keeps it
 *   behind that squad. When its squad is gone it gets another one; with no squad
 *   left it goes back out to an overwatch position (role "SBF").
 *   Assault "pairs": hashValue vehicle group -> squad.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the assault
 *   2: ARRAY   - records of its groups on ATTACK
 *
 * Returns:
 *   NUMBER - vehicle groups that go in with a squad
 *
 * Example:
 *   [_cmd, _assault, _attacking] call AIC_fnc_closeSupport;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_assault", createHashMap, [createHashMap]],
    ["_attacking", [], [[]]]
];

private _roles = _assault getOrDefault ["roles", createHashMap];
if (!isServer || {!(_roles isEqualType createHashMap)}) exitWith {0};
private _support = _attacking select {(_roles getOrDefault [hashValue (_x get "group"), ""]) isEqualTo "SUPPORT"};
if (_support isEqualTo []) exitWith {0};

private _squads = (_attacking select {
    (_x getOrDefault ["type", ""]) isEqualTo "INF"
    && {(_roles getOrDefault [hashValue (_x get "group"), ""]) in ["ASSAULT", ""]}
    && {({alive _x && {isNull objectParent _x}} count (units (_x get "group"))) >= AIC_FOLLOW_MEN}
}) apply {_x get "group"};
private _pairs = _assault getOrDefault ["pairs", createHashMap];
_assault set ["pairs", _pairs];
private _load = _squads apply {
    private _s = _x;
    {(_pairs getOrDefault [hashValue (_x get "group"), grpNull]) isEqualTo _s} count _support
};

private _n = 0;
{
    private _rec = _x;
    private _g = _rec get "group";
    private _key = hashValue _g;
    private _squad = _pairs getOrDefault [_key, grpNull];
    ([_assault, _g, _rec] call AIC_fnc_armourPair) params [["_pair", createHashMap], ["_other", grpNull], "", ["_second", false]];
    private _theirs = _pairs getOrDefault [hashValue _other, grpNull];
    if (!isNull _other && {_theirs in _squads} && {_second || {!(_squad in _squads)}}) then {_squad = _theirs};
    if (isNull _squad || {!(_squad in _squads)}) then {
        _squad = grpNull;
        private _best = 1e9;
        private _pick = -1;
        {
            private _cost = ((leader _g) distance2D (leader _x)) + 1000 * (_load select _forEachIndex);
            if (_cost < _best) then {_best = _cost; _pick = _forEachIndex};
        } forEach _squads;
        if (_pick >= 0) then {
            _squad = _squads select _pick;
            _load set [_pick, (_load select _pick) + 1];
        };
    };
    if (isNull _squad) then {
        // nobody left to go in with: back out, fire from there
        _pairs deleteAt _key;
        _roles set [_key, "SBF"];
        // (it stays outside again: AIC_fnc_orderAssault asks for this)
        _assault set ["hasInf", true];
        [_cmd, _g, "ATTACK", _assault get "pos", _assault get "id", true] call AIC_fnc_issueOrder;
        ["%1: %2 has no infantry left at '%3' and pulls back to fire from outside", [
            _cmd getOrDefault ["side", sideUnknown], groupId _g, _assault getOrDefault ["id", ""]
        ]] call AIC_fnc_log;
    } else {
        _pairs set [_key, _squad];
        _n = _n + 1;
        _g setVariable ["AIC_follow", [_squad, _assault get "pos", _rec, false, [], _pair]];
        if !(_g getVariable ["AIC_followWatch", false]) then {
            _g setVariable ["AIC_followWatch", true];
            [_g] spawn AIC_fnc_followWatch;
        };
    };
} forEach _support;

_n
