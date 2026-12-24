/*
 * Name: AIC_fnc_manGun
 * Description:
 *   Sends a man to an empty static weapon of a place we hold: one of an
 *   infantry squad on DEFEND there, the man on foot nearest to the gun, no
 *   leader, sentry or player, and at most half of a squad on guns. The squad
 *   with the fewest men at guns first (setting "keepGunsManned"), so that not all the
 *   guns fall silent when one squad breaks; a stored squad (AIC_fnc_cacheGroup)
 *   is brought back only when no other has a man. He is noted as
 *   AIC_fnc_garrisonBuildings does it ("AIC_gunnerOf", "AIC_gunner",
 *   "AIC_garrisonPos") and AIC_fnc_monitorGarrison watches him walk there. A man of a
 *   parked squad (nobody near) is put into the seat.
 *   While an enemy is known near the place (setting "takeOver") a man at a post that faces
 *   him stays at it, unless the gun faces him too.
 *   A squad the mission maker holds ("AIC_hold") gives only a man within AIC_GUN_POST m of the gun.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective record of the place
 *   2: OBJECT  - the static weapon
 *   3: BOOL    - (optional) put him into the seat when no player can see it, default false
 *   4: NUMBER  - (optional) how far (m) from the gun he may be, default 1e6 (anywhere in the place)
 *   5: BOOL    - (optional) it is quiet: no stored squad is brought back for it, none that is being
 *                handed to or from a headless client is asked, nobody who is off duty (AIC_fnc_lifeWatch)
 *                or treats a wounded man is called, and a man of a parked squad is put into the seat only
 *                when no player sees him or the gun (else the squad wakes and he walks), default false
 *
 * Returns:
 *   OBJECT - the man, objNull = nobody can be spared
 *
 * Example:
 *   private _man = [_cmd, _obj, _gun] call AIC_fnc_manGun;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_obj", createHashMap, [createHashMap]], ["_static", objNull, [objNull]], ["_seat", false, [false]], ["_far", 1e6, [0]], ["_quiet", false, [false]]];

private _c = _obj getOrDefault ["pos", []];
if (!isServer || {count _c < 2} || {!alive _static} || {!(([_cmd, "garrisonManStatics"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {objNull};
private _reach = (((_obj getOrDefault ["radius", 250]) min 200) max 30) + 50;
_far = _far min _reach;
private _even = ([_cmd, "keepGunsManned"] call AIC_fnc_getSetting) isEqualTo true;

// the squads there: [stored, men at guns, index]
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap};
private _order = [];
{
    private _grp = _x getOrDefault ["group", grpNull];
    if (isNull _grp || {(_x getOrDefault ["task", ""]) isNotEqualTo "DEFEND"} || {(_x getOrDefault ["type", ""]) isNotEqualTo "INF"}
        // (a squad that holds out in its houses does not leave them for a gun)
        // (nor does one that only waits there for its next job, AIC_fnc_settleIn, take one)
        || {"holdOut" in _x} || {(_x getOrDefault ["rests", -1]) > time} || {_quiet && {(_x getOrDefault ["cache", []]) isNotEqualTo [] || {_grp getVariable ["AIC_resettle", false]}}}) then {continue};
    private _tp = _x getOrDefault ["taskPos", []];
    if (!(_tp isEqualType []) || {count _tp < 2} || {(_tp distance2D _c) > _reach}) then {continue};
    private _leader = [_grp] call AIC_fnc_groupLeader;
    if (isNull _leader || {(_leader distance2D _c) > (_reach * 1.5)}) then {continue};
    // (told to hold, group variable "AIC_hold": only a gun at its post)
    private _hold = _x getOrDefault ["holdPost", []];
    if (_hold isNotEqualTo [] && {(_hold distance2D _static) > AIC_HOLD_RADIUS}) then {continue};
    private _at = {alive _x && {alive (_x getVariable ["AIC_gunnerOf", objNull])}} count units _grp;
    _order pushBack [parseNumber ((_x getOrDefault ["cache", []]) isNotEqualTo []), [0, _at] select _even, _forEachIndex];
} forEach _records;
_order sort true;

private _man = objNull;
// (the side of the place he is on, -1: nobody is known within AIC_THREAT_RADIUS m)
private _foe = -1;
if (([_cmd, "takeOver"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _from = [_cmd, _c] call AIC_fnc_nearestThreat;
    if (_from isNotEqualTo [] && {(_from distance2D _c) < AIC_THREAT_RADIUS}) then {_foe = _c getDir _from};
};
private _fnc_faces = {_foe >= 0 && {(abs ((((_c getDir _this) - _foe + 540) % 360) - 180)) <= 60}};
if (_static call _fnc_faces) then {_foe = -1};
private _byRole = ([_cmd, "rolePosts"] call AIC_fnc_getSetting) isEqualTo true;
{
    private _rec = _records select (_x select 2);
    private _grp = _rec get "group";
    private _leader = [_grp] call AIC_fnc_groupLeader;
    private _cache = _rec getOrDefault ["cache", []];
    private _near = if ((_grp getVariable ["AIC_hold", false]) isEqualTo true) then {_far min AIC_GUN_POST} else {_far};
    if (_cache isNotEqualTo []) then {
        // (somebody near enough who is no sentry and does not face the enemy)
        if ((_cache findIf {((_x select 2) distance2D _static) <= _near && {!(["AIC_sentry", true] in (_x select 8))} && {!((_x select 2) call _fnc_faces)}}) < 0) then {continue};
        [_cmd, _grp] call AIC_fnc_uncacheGroup;
    };
    private _all = (units _grp) select {alive _x};
    // (a gunner whose gun is gone is a rifleman again)
    if (({alive (_x getVariable ["AIC_gunnerOf", objNull])} count _all) >= floor ((count _all) / 2)) then {continue};
    private _free = _all select {
        isNull objectParent _x && {!isPlayer _x} && {_x isNotEqualTo _leader}
        && {(_x distance2D _static) <= _near} && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}
        && {!(_x getVariable ["AIC_sentry", false])} && {!alive (_x getVariable ["AIC_gunnerOf", objNull])}
        && {!_quiet || {isNil {_x getVariable "AIC_lifePost"} && {!(_x getVariable ["AIC_helping", false])}}}
        && {(_x getVariable ["AIC_garrisonSpot", []]) isEqualTo [] || {!(_x call _fnc_faces)}}
    };
    if (_free isEqualTo []) then {continue};
    // the nearest man, a rifleman before one with a launcher, a machine gun or
    // the medic's bag when he is not AIC_GUN_ROLE m farther away ([distance,
    // index]: two at the same distance must never make sort compare the units)
    private _byDist = [];
    {
        private _more = if (_byRole && {([_x] call AIC_fnc_manRole) in ["LAUNCHER", "MG", "MEDIC"]}) then {AIC_GUN_ROLE} else {0};
        _byDist pushBack [(_x distance _static) + _more, _forEachIndex];
    } forEach _free;
    _byDist sort true;
    _man = _free select ((_byDist select 0) select 1);
    _man setVariable ["AIC_gunnerOf", _static];
    _man setVariable ["AIC_buildingPos", nil];
    _man setVariable ["AIC_garrisonSpot", nil];
    _static setVariable ["AIC_gunner", _man];
    _static setVariable ["AIC_emptyAt", nil];
    // (a parked squad wakes by itself beside a player, the flag stays: where it is quiet he may be there)
    private _sits = if (_quiet) then {
        dynamicSimulationEnabled _grp && {[[getPosATL _man, getPosATL _static]] call AIC_fnc_unseen}
    } else {
        dynamicSimulationEnabled _grp || {_seat && {[[getPosATL _man]] call AIC_fnc_unseen}}
    };
    if (_quiet && {!_sits}) then {[_cmd, _grp, false] call AIC_fnc_setGroupSim};
    if (_sits) then {
        // parked, nobody near: assign and seat directly so he stays on wake
        _man setVariable ["AIC_garrisonPos", nil];
        [_man, "assignAsGunner", _static] call AIC_fnc_do;
        [[_man], "allowGetIn", true] call AIC_fnc_do;
        [_man, "moveInGunner", _static] call AIC_fnc_do;
    } else {
        _man setVariable ["AIC_garrisonPos", getPosATL _static];
        _rec set ["garrisonDone", false];
        _rec set ["garrisonTime", time];
        _rec set ["garrisonWalk", (_rec getOrDefault ["garrisonWalk", 120]) max (90 + (_man distance2D _static))];
        [_grp, true] call AIC_fnc_garrisonPath;
        [_man, "assignAsGunner", _static] call AIC_fnc_do;
        [[_man], "allowGetIn", true] call AIC_fnc_do;
        [[_man], "orderGetIn", true] call AIC_fnc_do;
    };
    break;
} forEach _order;
_man
