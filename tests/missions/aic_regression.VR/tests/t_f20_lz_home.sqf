// F20: a helicopter that cannot land at its drop LZ. The first two times the
// LZ moves, each time away from every LZ that did not work; the third time it
// brings everybody aboard home instead of hanging there for good. (Nobody has
// to fly: it is put in the air over its LZ with the clock run down)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "F20";
// (the clocks below are set back by up to AIC_LZ_HOME s: a time before the start of the mission counts as not set)
waitUntil { sleep 1; time > AIC_LZ_HOME + 10 };
private _c = [west, [["useParadrop", false], ["useAirlift", false], ["useFastRope", false], ["heliTransportDistance", 1000], ["transportMinDistance", 1000]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _base = [0, -800] call AIC_T_at;
private _town = [0, 2400] call AIC_T_at;
private _baseObj = [_c, _base, "F20Base", 200, 1, "BASE"] call AIC_fnc_addObjective;
_baseObj set ["owner", west];
_baseObj set ["isBase", true];
private _obj = [_c, _town, "F20Town", 150, 1, "MARKER"] call AIC_fnc_addObjective;
private _h = ["B_Heli_Transport_03_F", _base getPos [60, 90]] call AIC_T_veh;
private _heli = _h select 0;
private _sq1 = [west, _base getPos [150, 0], 6] call AIC_T_squad;
private _sq2 = [west, (_base getPos [150, 0]) getPos [30, 90], 6] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _sq1, "DEFEND", _town, _obj get "id", true] call AIC_fnc_issueOrder;
[_c, _sq2, "DEFEND", _town, _obj get "id", true] call AIC_fnc_issueOrder;
private _r1 = _gd get hashValue _sq1;
private _r2 = _gd get hashValue _sq2;
private _tg = _r1 getOrDefault ["transport", grpNull];
if (isNull _tg || { (_r2 getOrDefault ["transport", grpNull]) isNotEqualTo _tg }) exitWith {
    [_id, false, format ["setup: both squads on one helicopter (%1, %2)", _r1 getOrDefault ["task", ""], _r2 getOrDefault ["task", ""]]] call AIC_T_check;
};
private _tr = _gd get hashValue _tg;

// everybody aboard, on the way
{ _x moveInCargo _heli; } forEach ((units _sq1) + (units _sq2));
{ _x set ["transportPhase", "RIDE"]; _x set ["phaseTime", time]; } forEach [_r1, _r2];
// over its LZ, 20 m up, the clock run down
private _fnc_hang = {
    params ["_age"];
    private _d = _tr get "dropPos";
    _heli engineOn true;
    _heli setPosATL [(_d select 0) + 20, _d select 1, 20];
    _heli setVelocity [0, 0, 0];
    _r1 set ["nearDropTime", time - _age];
    [_c] call AIC_fnc_transportCycle;
};
// (the engine calls it on the ground until it has simulated a step in the air)
_heli engineOn true;
private _up = time;
waitUntil {
    _heli setPosATL [((_tr get "dropPos") select 0) + 20, (_tr get "dropPos") select 1, 20];
    _heli setVelocity [0, 0, 0];
    sleep 0.1;
    !([_heli] call AIC_fnc_isLanded) || { time - _up > 10 }
};
[_id, !([_heli] call AIC_fnc_isLanded), format ["setup: in the air over its LZ after %1 s", (time - _up) toFixed 1]] call AIC_T_check;
{ _x set ["transportPhase", "RIDE"]; _x set ["phaseTime", time]; } forEach [_r1, _r2];
private _lzs = [+(_tr get "dropPos")];
{
    [125] call _fnc_hang;
    _lzs pushBack +(_tr get "dropPos");
    private _n = _lzs select -1;
    private _apart = selectMin ((_lzs select [0, count _lzs - 1]) apply { _x distance2D _n });
    [_id, _apart >= ([20, AIC_LZ_BAD_RADIUS] select (_forEachIndex > 0)), format ["cannot land: LZ %1, %2 m from every LZ before", _forEachIndex + 2, round _apart]] call AIC_T_check;
} forEach [0, 1];
[_id, ((_r1 get "final") get "objective") isEqualTo (_obj get "id"), "until then the squads still go to their town"] call AIC_T_check;

// no third one
[125] call _fnc_hang;
[_id, (_tr get "dropPos") isEqualTo (_lzs select -1), "no more than two others"] call AIC_T_check;
[AIC_LZ_HOME + 5] call _fnc_hang;
private _home = _tr get "dropPos";
// (home is where it took the squads aboard, or a landing place within 400 m of that)
private _from = _tr get "pickupPos";
[_id, (_from distance2D _base) < 500 && { (_home distance2D _from) <= 410 }, format ["then it goes home (%1 m from the base, %2 m from where it took them aboard)", round (_home distance2D _base), round (_home distance2D _from)]] call AIC_T_check;
{
    private _f = _x get "final";
    [_id, (_f getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_f getOrDefault ["objective", ""]) isEqualTo (_baseObj get "id") }, format ["squad %1 goes with it, to defend the base (%2 '%3')", _forEachIndex + 1, _f getOrDefault ["task", ""], _f getOrDefault ["objective", ""]]] call AIC_T_check;
} forEach [_r1, _r2];
private _iU = _tr getOrDefault ["wpUnload", -1];
[_id, _iU >= 0 && { ((waypointPosition [_tg, _iU]) distance2D _home) < 5 } && { (currentWaypoint _tg) <= _iU }, "its unload waypoint is there"] call AIC_T_check;
[_id, ({ (objectParent _x) isEqualTo _heli } count ((units _sq1) + (units _sq2))) == 12, "nobody was left behind"] call AIC_T_check;

// no landing at home either: the ride is given up, not started afresh for ever
{ [_x] call _fnc_hang; } forEach [125, 125, AIC_LZ_HOME + 5];
[_id, (_r1 getOrDefault ["aborting", false]) isEqualTo true, format ["it cannot land at home either: the ride is given up (task %1)", _r1 getOrDefault ["task", ""]]] call AIC_T_check;

{ deleteVehicle _x; } forEach ((units _sq1) + (units _sq2) + (crew _heli));
deleteVehicle _heli;
