/*
 * Name: AIC_fnc_errandEnd
 * Description:
 *   Ends a truck's errand (server; AIC_fnc_errandStart): it drives to a
 *   base, or is idle where it stands when there is none. One that got to its
 *   place by another road (errand key "via") takes that road back.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the truck
 *   2: STRING  - (optional) objective id of the base, default "" (the nearest,
 *                also when that base is not ours any more)
 *
 * Returns:
 *   BOOL - true when it drives to a base
 *
 * Example:
 *   [_cmd, _rec, "BASE_HQ"] call AIC_fnc_errandEnd;
 */

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_baseId", "", [""]]];

private _errand = _rec getOrDefault ["errand", createHashMap];
private _via = if ("at" in _errand) then {+(_errand getOrDefault ["via", []])} else {[]};
reverse _via;
_rec deleteAt "errand";
private _grp = _rec getOrDefault ["group", grpNull];
(_cmd getOrDefault ["errandsOut", createHashMap]) deleteAt (hashValue _grp);
private _l = [_grp, false] call AIC_fnc_groupLeader;
if (!isServer || {isNull _l}) exitWith {false};
if ((([_cmd, _baseId] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown]) isNotEqualTo (_cmd getOrDefault ["side", sideUnknown])) then {_baseId = [_cmd, getPosATL _l] call AIC_fnc_nearestBase};
private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
private _pos = _base getOrDefault ["pos", []];
if (count _pos >= 2 && {(_l distance2D _pos) > (_base getOrDefault ["radius", 300])} && {[_cmd, _grp, "RTB", _pos, _baseId, true] call AIC_fnc_issueOrder}) exitWith {
    if (_via isNotEqualTo []) then {
        private _i = (currentWaypoint _grp) max 0;
        {
            private _w = _grp addWaypoint [_x, 0, _i + _forEachIndex];
            _w setWaypointType "MOVE";
            _w setWaypointCompletionRadius 60;
        } forEach _via;
        [_grp, "setCurrentWaypoint", [_grp, _i]] call AIC_fnc_do;
        _rec set ["roadVia", [_grp getVariable ["AIC_orderToken", 0], +_via]];
    };
    true
};
[_rec, true] call AIC_fnc_setIdle;
false
