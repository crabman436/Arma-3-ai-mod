// men left behind by a ride (AIC_fnc_transportCycle): boarding has stalled for three minutes. With
// at least half of the squad aboard the truck goes, and the men still outside become a group of their
// own, with the squad's flags, home and order, and a team of the squad (AIC_fnc_teamCycle puts them
// together again), each with its share of the squad's numbers; with fewer aboard the whole squad walks.
// The clock of the stalled boarding is set back here, and the men outside are kept where they stand
#include "\z\aic\addons\main\script_component.hpp"
private _id = "STRAGGLERS";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _towns = (nearestLocations [_af, ["NameVillage", "NameCity"], 6000]) apply { private _p = locationPosition _x; [_p select 0, _p select 1, 0] };
private _i = _towns findIf { (_x distance2D _af) > 1500 && { !surfaceIsWater _x } };
if (_i < 0) exitWith { [_id, "no village 1.5 to 6 km from the airfield"] call AIC_T_skip };
private _to = _towns select _i;

private _c = [west, [["useTransport", true], ["dynamicSquads", true], ["useHeadlessClients", false], ["jevEnabled", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _place = [_c, _to, "Village", 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_place set ["owner", west];
private _placeId = _place get "id";

// three trucks, each with a squad of six beside it
private _flags = ["AIC_noDynSim", "AIC_noCache", "AIC_keep", "AIC_noHC"];
private _spots = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 14]) apply { _x select 0 };
private _rides = [];
{
    // [has the squad the flags, its order, who stays outside (0 = the leader), its team]
    _x params ["_flagged", "_task", "_outIdx", "_team"];
    private _p = (_spots param [_forEachIndex, _af]) findEmptyPosition [0, 45, "B_Truck_01_covered_F"];
    if (_p isEqualTo []) then { _p = _af getPos [150 + 60 * _forEachIndex, 45] };
    (["B_Truck_01_covered_F", _p] call AIC_T_veh) params ["_v", "_tG"];
    _v setVehiclePosition [_p, [], 0, "NONE"];
    private _g = [west, _p getPos [30, 0], 6] call AIC_T_squad;
    if (_flagged) then { { _g setVariable [_x, true] } forEach _flags };
    private _out = _outIdx apply { (units _g) select _x };
    { _x disableAI "PATH" } forEach _out;
    _rides pushBack [_g, _tG, _v, _task, (units _g) - _out, _out, _team];
} forEach [
    [true, "DEFEND", [4, 5], 41],
    [false, "REINFORCE", [0, 5], 0],
    [false, "DEFEND", [2, 3, 4, 5], 0]
];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _ordered = 0;
{
    _x params ["_g", "_tG", "_v", "_task", "_in", "", "_team"];
    private _r = _g call _fnc_rec;
    _r set ["home", _baseId];
    _r set ["teamId", _team];
    if ([_c, _tG, _g, _to, _task, _to, _placeId] call AIC_fnc_orderTransport) then { _ordered = _ordered + 1 };
    { _x assignAsCargo _v; _x moveInCargo _v } forEach _in;
} forEach _rides;
private _fnc_aboard = { params ["_g", "", "_v"]; { (objectParent _x) isEqualTo _v } count units _g };
private _t0 = time;
waitUntil { sleep 0.1; (_rides apply { _x call _fnc_aboard }) isEqualTo [4, 4, 2] || { time - _t0 > 10 } };
private _aboard = _rides apply { _x call _fnc_aboard };
private _phases = _rides apply { ((_x select 0) call _fnc_rec) getOrDefault ["transportPhase", ""] };
[_id, _ordered == 3 && { _aboard isEqualTo [4, 4, 2] } && { _phases isEqualTo ["PICKUP", "PICKUP", "PICKUP"] },
    format ["setup: three squads of six are boarding (%1 rides ordered, aboard %2, phases %3)", _ordered, _aboard, _phases]] call AIC_T_check;
if (_aboard isNotEqualTo [4, 4, 2]) exitWith {};

// --- the boarding has stalled for more than 180 s ------------------------------
{
    private _r = (_x select 0) call _fnc_rec;
    _r set ["getInFallback", true];
    _r set ["getInFallbackTime", time - 181];
} forEach _rides;
private _before = +(_c get "groups");
_t0 = time;
[_c] call AIC_fnc_transportCycle;
private _new = (_c get "groups") - _before;
[_id, count _new == 2, format ["two of the three squads leave men behind (%1 new groups)", count _new]] call AIC_T_check;
sleep 1;
{
    _x params ["_g", "", "", "_task", "_in", "_out", "_team"];
    private _name = ["squad with flags", "squad without flags, its leader outside"] select _forEachIndex;
    private _s = group (_out select 0);
    private _r = _s call _fnc_rec;
    [_id, _s isNotEqualTo _g && { _s in _new } && { count units _s == 2 } && { (_out - units _s) isEqualTo [] } && { count units _g == 4 } && { (_in - units _g) isEqualTo [] },
        format ["%1: the 2 men outside are a group of their own, the 4 aboard stay the squad (%2 and %3 men)", _name, count units _s, count units _g]] call AIC_T_check;
    private _want = _forEachIndex == 0;
    private _had = _flags apply { _g getVariable [_x, false] };
    private _has = _flags apply { _s getVariable [_x, false] };
    [_id, _had isEqualTo (_flags apply { _want }) && { _has isEqualTo _had }, format ["%1: the new group has the squad's %2 (%3, squad %4)", _name, _flags, _has, _had]] call AIC_T_check;
    private _rec = _g call _fnc_rec;
    private _ids = [_rec, _r] apply { _x getOrDefault ["teamId", 0] };
    [_id, (_ids select 0) > 0 && { (_ids select 0) == (_ids select 1) } && { _team == 0 || { (_ids select 0) == _team } } && { _rec getOrDefault ["rejoin", false] } && { _r getOrDefault ["rejoin", false] },
        format ["%1: the two are teams of one squad (teams %2, before %3)", _name, _ids, _team]] call AIC_T_check;
    private _sizes = [_rec, _r] apply { _x getOrDefault ["initialSize", 0] };
    [_id, _sizes isEqualTo [4, 2], format ["%1: each counts as the men it has, nobody passes for dead (%2)", _name, _sizes]] call AIC_T_check;
    [_id, (_r getOrDefault ["home", ""]) isEqualTo _baseId && { (_r getOrDefault ["rideAbortTime", -1]) >= _t0 }
        && { ({ _x isEqualTo _s } count (_c get "groups")) == 1 } && { _s getVariable ["AIC_ehAttached", false] },
        format ["%1: its record has the squad's home, no new ride for a while (home '%2', ride called off %3 s ago), its events are handled (%4)",
            _name, _r getOrDefault ["home", ""], round (time - (_r getOrDefault ["rideAbortTime", -1])), _s getVariable ["AIC_ehAttached", false]]] call AIC_T_check;
    [_id, (_r getOrDefault ["task", ""]) isEqualTo _task && { (_r getOrDefault ["objective", ""]) isEqualTo _placeId } && { ((_r getOrDefault ["taskPos", [0, 0, 0]]) distance2D _to) < 1 }
        && { (waypoints _s) findIf { ((waypointPosition _x) distance2D _to) < 400 } >= 0 },
        format ["%1: it has the squad's order, on foot (%2 at '%3', %4 waypoints)", _name, _r getOrDefault ["task", ""], _r getOrDefault ["objective", ""], count waypoints _s]] call AIC_T_check;
    [_id, (_out findIf { !isNull objectParent _x || { !isNull assignedVehicle _x } }) < 0, format ["%1: they no longer want to board", _name]] call AIC_T_check;
    // (seen again after the next look round: a record made anew would have lost it)
    _r set ["testMark", true];
} forEach (_rides select [0, 2]);

// fewer than half aboard: nobody is split off, the squad goes on foot
(_rides select 2) params ["_g3"];
private _r3 = _g3 call _fnc_rec;
[_id, count units _g3 == 6 && { (_r3 getOrDefault ["task", ""]) isEqualTo "DEFEND" } && { (_r3 getOrDefault ["objective", ""]) isEqualTo _placeId } && { (_r3 getOrDefault ["rideAbortTime", -1]) >= _t0 },
    format ["with 2 of 6 aboard the ride is called off and the squad stays together (%1 men, task %2)", count units _g3, _r3 getOrDefault ["task", ""]]] call AIC_T_check;

// --- the next cycle ------------------------------------------------------------
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_id, (_new findIf { !((_x call _fnc_rec) getOrDefault ["testMark", false]) || { !(((_x call _fnc_rec) getOrDefault ["task", ""]) in ["DEFEND", "REINFORCE"]) } }) < 0,
    "the new groups keep their records and orders"] call AIC_T_check;
private _strong = (_rides select [0, 2]) apply { ((_x select 0) call _fnc_rec) getOrDefault ["strength", 0] };
[_id, (_strong findIf { _x < 0.95 }) < 0, format ["the squads that left men behind are not taken for shot down (strength %1)", _strong apply { _x toFixed 2 }]] call AIC_T_check;
[_c] call AIC_fnc_transportCycle;
{
    _x params ["_g", "_tG", "_v"];
    private _phase = (_g call _fnc_rec) getOrDefault ["transportPhase", ""];
    private _load = (_tG call _fnc_rec) getOrDefault ["wpLoad", -1];
    private _n = _x call _fnc_aboard;
    [_id, _phase isEqualTo "RIDE" && { _n == 4 } && { count units _g == 4 } && { _load >= 0 } && { currentWaypoint _tG > _load },
        format ["truck %1 leaves with the others (phase %2, %3 of %4 aboard, waypoint %5, LOAD %6)", _forEachIndex + 1, _phase, _n, count units _g, currentWaypoint _tG, _load]] call AIC_T_check;
} forEach (_rides select [0, 2]);
