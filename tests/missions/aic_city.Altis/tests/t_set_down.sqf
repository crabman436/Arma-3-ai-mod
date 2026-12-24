// squads set down for an attack go on towards it, not back after the vehicle that brought them
// (AIC_fnc_transportCycle, AIC_fnc_orderAssault): two in trucks that drive home, one with an APC,
// half a squad on a tank, all for the same assault. It looks on until two minutes after the assault has
// begun: the same must hold when everybody is told to go in
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SETDOWN";
private _place = [14039, 18730, 0];
private _hq = [14566, 16654, 0];
{
    _x params ["_n", "_p", "_r"];
    private _m = createMarker [_n, _p];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
} forEach [["aic_base_west", _hq, 400]];
independent setFriend [west, 0];
west setFriend [independent, 0];
private _c = [west, [["useAir", false], ["useArtillery", false], ["useAirlift", false], ["dynamicSquads", false], ["tanksWithInfantry", true], ["cacheDistance", 0], ["manageDynSim", false], ["useRecon", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _place, "Athira", 300, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", independent];
_obj set ["ownerTime", time];
private _objId = _obj get "id";
private _road = [14330, 17150, 0];
private _rides = [];
{
    _x params ["_cls", "_n"];
    private _r = [_road getPos [70 * _forEachIndex, 180], 200] call AIC_fnc_roadPos;
    ([_cls, _r] call AIC_T_veh) params ["_v", "_g"];
    private _sq = [west, _v getPos [12, (getDir _v) + 90], _n] call AIC_T_squad;
    _rides pushBack [_v, _g, _sq];
} forEach [["B_Truck_01_transport_F", 8], ["B_Truck_01_transport_F", 8], ["B_APC_Wheeled_01_cannon_F", 8], ["B_MBT_01_cannon_F", 5]];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    _x params ["_v", "_g", "_sq"];
    // (to the assembly area, as AIC_fnc_issueOrder sends a ride for an attack: set down nearer to the place,
    // the squad would rightly go out to its assembly area first)
    private _dest = ([_c, _sq, _place, _objId] call AIC_fnc_assaultFor) getOrDefault ["stage", []];
    if (_dest isEqualTo []) then { _dest = _place };
    private _ok = [_c, _g, _sq, _dest, "ATTACK", _place, _objId] call AIC_fnc_orderTransport;
    [_id, _ok, format ["ride %1 (%2) ordered, %3 m to its drop", _forEachIndex + 1, typeOf _v, round (_v distance2D ((_g call _fnc_rec) getOrDefault ["dropPos", _v]))]] call AIC_T_check;
} forEach _rides;

// [set down at (s), where, m from the place then, farthest m from the place later, m after 150 s]
private _down = _rides apply { [-1, [], 0, 0, -1] };
// [m from the place when the assault began (or he got out, if that was later), farthest m since]
private _in = _rides apply { [-1, 0] };
private _go = -1;
private _t = time;
private _cycle = -100;
private _log = -100;
waitUntil {
    sleep 2;
    if (time - _cycle > 12) then {
        _cycle = time;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_transportCycle;
        [_c] call AIC_fnc_freeVehicles;
        [_c] call AIC_fnc_monitorOrders;
        [_c] call AIC_fnc_assaultCycle;
    };
    if (_go < 0 && { (((_c getOrDefault ["assaults", createHashMap]) getOrDefault [_objId, createHashMap]) getOrDefault ["state", ""]) isEqualTo "GO" }) then { _go = time - _t };
    private _say = time - _log > 15;
    if (_say) then { _log = time };
    {
        _x params ["_v", "_g", "_sq"];
        private _d = _down select _forEachIndex;
        private _rec = _sq call _fnc_rec;
        private _l = leader _sq;
        if ((_d select 0) < 0 && { (_rec getOrDefault ["task", ""]) isEqualTo "ATTACK" }) then {
            _d set [0, time - _t]; _d set [1, getPosATL _l]; _d set [2, _l distance2D _place]; _d set [3, _l distance2D _place];
        };
        if ((_d select 0) >= 0 && { (_d select 4) < 0 }) then {
            _d set [3, (_d select 3) max (_l distance2D _place)];
            if (time - _t > (_d select 0) + 150) then { _d set [4, _l distance2D _place] };
        };
        if (_go >= 0 && { (_d select 0) >= 0 } && { alive _l }) then {
            private _i = _in select _forEachIndex;
            if ((_i select 0) < 0) then { _i set [0, _l distance2D _place] };
            _i set [1, (_i select 1) max (_l distance2D _place)];
        };
        if (_say) then {
            diag_log text format ["AIC_TEST|%1|INFO|t=%2 squad %3 %4 %5: at %6, %7 m from the place, %8 m from where it got out, vehicle %9 m from it at %10 km/h (%11), wp %12 of %13 %14 at %15, goes to %16, belongs to %17, stage %18, lane %19", _id, round (time - _t), _forEachIndex + 1,
                _rec getOrDefault ["task", ""], _rec getOrDefault ["transportPhase", ""], (getPosATL _l) apply { round _x }, round (_l distance2D _place),
                if ((_d select 1) isEqualTo []) then { "-" } else { round (_l distance2D (_d select 1)) }, round (_v distance2D _l), round (speed _v), (_g call _fnc_rec) getOrDefault ["task", ""],
                currentWaypoint _sq, count (waypoints _sq), waypointType [_sq, currentWaypoint _sq], (waypointPosition [_sq, currentWaypoint _sq]) apply { round _x },
                (expectedDestination _l) select [0, 2], typeOf (assignedVehicle _l), (_rec getOrDefault ["stagePos", []]) apply { round _x },
                [_rec getOrDefault ["assaultLane", "-"], _rec getOrDefault ["assaultAxis", "-"], _rec getOrDefault ["assaultRow", "-"]]];
        };
    } forEach _rides;
    private _all = (_down findIf { (_x select 4) < 0 }) < 0;
    (_all && { _go >= 0 } && { time - _t > _go + 120 }) || { !_all && { time - _t > 420 } } || { _go < 0 && { time - _t > 780 } } || { time - _t > 900 }
};
{
    _x params ["_when", "_where", "_dist", "_far", "_end"];
    private _n = _forEachIndex + 1;
    [_id, _when >= 0, format ["squad %1 is set down (after %2 s, %3 m from the place)", _n, round _when, round _dist]] call AIC_T_check;
    if (_when < 0) then { continue };
    [_id, _far < _dist + 200, format ["squad %1 does not go back (%2 m from the place at most, %3 m at the end)", _n, round _far, round _end]] call AIC_T_check;
    if (_go < 0) then { continue };
    (_in select _forEachIndex) params ["_from", "_most"];
    [_id, _from >= 0 && { _most < _from + 200 }, format ["squad %1 does not go back when the assault begins either (after %2 s, %3 m from the place then, %4 m at most)", _n, round _go, round _from, round _most]] call AIC_T_check;
} forEach _down;
// (when it begins is not what this test is about: said, so that nobody takes the checks before it for more than they are)
if (_go < 0) then { [_id, "the assault did not begin within the time of this test: what the squads do then was not seen"] call AIC_T_skip; };
