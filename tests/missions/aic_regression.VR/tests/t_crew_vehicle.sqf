// a vehicle without a crew at a base (AIC_fnc_towCycle, workshop) goes to a crew that has lost its own
// (record "crewLost") and waits there: the tank to tank men, the gunship to pilots, the truck to
// the driver, and no squad gives men for it. One on its way to the base is waited for, not for ever.
// Without such a crew a squad gives the men as before, but none for an aircraft
#include "\z\aic\addons\main\script_component.hpp"
private _id = "CREWVEH";
private _basePos = [-2500, 0] call AIC_T_at;
private _m = createMarker ["aic_base_west", _basePos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
_m setMarkerText "Depot";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _baseId = [_c, _basePos] call AIC_fnc_nearestBase;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_at = { _basePos getPos _this };
private _fnc_men = { { alive _x } count units _this };
private _kinds = ["B_MBT_01_cannon_F", "B_Heli_Attack_01_dynamicLoadout_F", "B_Truck_01_transport_F"];
private _names = ["tank", "gunship", "truck"];

// --- three crews at the base lose their vehicles, a squad of twelve is there too ---------------------------
private _lost = [];
{ _lost pushBack ([_x, [150, 60 * _forEachIndex] call _fnc_at] call AIC_T_veh) } forEach _kinds;
private _squad = [west, [40, 200] call _fnc_at, 12] call AIC_T_squad;
private _crews = _lost apply { _x select 1 };
{ { _x allowDamage false } forEach units _x } forEach (_crews + [_squad]);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle;
[_id, _baseId isNotEqualTo "" && { (_crews findIf { ((_x call _fnc_rec) getOrDefault ["crewMen", false]) isNotEqualTo true }) < 0 }
    && { (_crews apply { (_x call _fnc_rec) getOrDefault ["crewAir", false] }) isEqualTo [false, true, false] },
    format ["setup: three crews, the second one pilots (%1)", _crews apply { [(_x call _fnc_rec) getOrDefault ["crewMen", "-"], (_x call _fnc_rec) getOrDefault ["crewAir", "-"]] }]] call AIC_T_check;
{ { moveOut _x; unassignVehicle _x } forEach units _x } forEach _crews;
sleep 2;
{ deleteVehicle (_x select 0) } forEach _lost;
{ { _x setPosATL ([60, 90 + random 90] call _fnc_at) } forEach units _x } forEach _crews;
sleep 1;
[_c] call AIC_fnc_updateGroups;
private _fnc_waits = { { (_x call _fnc_rec) set ["crewLost", time - 600] } forEach _this };
_crews call _fnc_waits;

private _fnc_empty = { // an empty one of the pool, for a quarter of an hour
    params ["_kind", "_p"];
    private _v = createVehicle [_kind, _p, [], 0, "NONE"];
    (_c getOrDefault ["motorPool", createHashMap, true]) set [hashValue _v, [_v, time - 1000]];
    _v
};
private _fnc_job = { ((_c getOrDefault ["workshop", []]) select { (_x get "veh") isEqualTo _this }) param [0, createHashMap] };
private _fnc_done = { // it has been there for so long, and nobody was asked yet
    params ["_v", ["_ago", 200]];
    private _w = _v call _fnc_job;
    if (count _w > 0) then { _w set ["since", time - _ago]; _w set ["asked", -1e6] };
};
private _new = [];
{ _new pushBack ([_x, [160, 180 + 50 * _forEachIndex] call _fnc_at] call _fnc_empty) } forEach _kinds;
sleep 1;
[_c] call AIC_fnc_towCycle;
[_id, (_new findIf { count (_x call _fnc_job) == 0 }) < 0, format ["empty vehicles at the base go through the workshop (%1)", _new apply { count (_x call _fnc_job) > 0 }]] call AIC_T_check;
{ [_x] call _fnc_done } forEach _new;
_crews call _fnc_waits;
[_c] call AIC_fnc_towCycle;
{
    private _men = (_x call _fnc_job) getOrDefault ["men", []];
    private _g = _crews select _forEachIndex;
    [_id, _men isNotEqualTo [] && { (_men findIf { !(_x in units _g) }) < 0 } && { ((_g call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "TOW" },
        format ["the %1 goes to the crew that has lost one (%2 men of %3, its task %4)", _names select _forEachIndex, count _men, groupId _g, (_g call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
} forEach _new;
[_id, _squad call _fnc_men == 12, format ["and the squad keeps its men (%1)", _squad call _fnc_men]] call AIC_T_check;
private _t = time;
private _fnc_manned = { params ["_v", "_g"]; alive driver _v && { (group driver _v) isEqualTo _g } && { count (_v call _fnc_job) == 0 } };
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_towCycle;
    // (each man walks by himself, the last one of a crew may be half a minute behind its driver)
    time - _t > 180 || { ([0, 1, 2] findIf {
        private _v = _new select _x;
        !([_v, _crews select _x] call _fnc_manned) || { (units (_crews select _x)) findIf { alive _x && { (objectParent _x) isNotEqualTo _v } } >= 0 }
    }) < 0 }
};
sleep 5;
[_c] call AIC_fnc_updateGroups;
{
    private _g = _crews select _forEachIndex;
    private _r = _g call _fnc_rec;
    private _broken = round (((_r getOrDefault ["brokenUntil", -1]) - time) max 0);
    [_id, [_x, _g] call _fnc_manned && { !("crewLost" in _r) } && { !((_r getOrDefault ["task", ""]) in ["", "TOW"]) } && { _broken == 0 } && { (units _g) findIf { alive _x && { (objectParent _x) isNotEqualTo (_new select (_crews find _g)) } } < 0 },
        format ["they man the %1 after %2 s and are in the plans again (aboard %3 of %4, task %5, type %6, broken for %7 s)", _names select _forEachIndex, round (time - _t),
            { alive _x } count crew _x, _g call _fnc_men, _r getOrDefault ["task", ""], _r getOrDefault ["type", ""], _broken]] call AIC_T_check;
} forEach _new;

// --- a crew that is still on its way -------------------------------------------------------------------------
private _late = [_kinds select 0, [900, 90] call _fnc_at] call AIC_T_veh;
private _lateG = _late select 1;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle;
{ moveOut _x; unassignVehicle _x } forEach units _lateG;
sleep 2;
deleteVehicle (_late select 0);
private _r = _lateG call _fnc_rec;
{ _r set _x } forEach [["crewLost", time - 600], ["task", "DEFEND"], ["objective", ""], ["recover", createHashMapFromArray [["phase", "WALK"], ["spot", getPosATL leader _lateG], ["base", _baseId], ["place", ""], ["time", time]]]];
private _tank = [_kinds select 0, [160, 340] call _fnc_at] call _fnc_empty;
private _tank2 = [_kinds select 0, [160, 320] call _fnc_at] call _fnc_empty;
sleep 1;
[_c] call AIC_fnc_towCycle;
{ [_x] call _fnc_done } forEach [_tank, _tank2];
[_c] call AIC_fnc_towCycle;
private _given = [_tank, _tank2] apply { count ((_x call _fnc_job) getOrDefault ["men", []]) };
[_id, count (_tank call _fnc_job) > 0 && { ({ _x == 0 } count _given) == 1 } && { _squad call _fnc_men == 12 - (selectMax _given) },
    format ["one of two tanks waits for the crew that is on its way, the other one gets its men from the squad (%1, %2 stay)", _given, _squad call _fnc_men]] call AIC_T_check;
private _waits = [_tank, _tank2] select (_given find 0);
private _more = [west, [40, 160] call _fnc_at, 12] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ _r set _x } forEach [["crewLost", time - 600]];
[_waits, 2000] call _fnc_done;
[_c] call AIC_fnc_towCycle;
private _men = (_waits call _fnc_job) getOrDefault ["men", []];
[_id, _men isNotEqualTo [] && { (_men findIf { _x in units _lateG }) < 0 } && { _more call _fnc_men == 12 - count _men },
    format ["but not for ever: a squad gives %1 men, %2 stay", count _men, _more call _fnc_men]] call AIC_T_check;

// --- a player got out of it ------------------------------------------------------------------------------------
// (the server of this test has no player: a man outside the general's command stands for one)
private _own = [west, [40, 120] call _fnc_at, 1] call AIC_T_squad;
_own setVariable ["AIC_exclude", true];
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
private _his = [_kinds select 0, [160, 60] call _fnc_at] call _fnc_empty;
_his setVariable ["AIC_playerUsed", leader _own];
[_c] call AIC_fnc_towCycle;
private _kept = count (_his call _fnc_job) == 0;
_his setHitPointDamage ["hitLTrack", 1];
_his setHitPointDamage ["hitRTrack", 1];
sleep 1;
[_c] call AIC_fnc_towCycle;
[_id, _kept && { !canMove _his } && { count (_his call _fnc_job) > 0 }, format ["a tank a player drove last is left where it stands (%1) unless it cannot move (%2)", _kept, count (_his call _fnc_job) > 0]] call AIC_T_check;
private _his2 = [_kinds select 0, [160, 90] call _fnc_at] call _fnc_empty;
_his2 setVariable ["AIC_playerUsed", leader _more];
sleep 1;
[_c] call AIC_fnc_towCycle;
[_id, count (_his2 call _fnc_job) > 0, "and is taken as before when that player has left and his man is under command"] call AIC_T_check;

// --- nobody waits -----------------------------------------------------------------------------------------------
{ deleteVehicle _x } forEach units _lateG;
private _heli = [_kinds select 1, [160, 20] call _fnc_at] call _fnc_empty;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle;
[_id, count (_heli call _fnc_job) == 0, "without pilots a gunship stays empty, no riflemen for it"] call AIC_T_check;
