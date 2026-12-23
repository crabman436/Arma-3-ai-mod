// R03: planes sent on close air support (AIC_fnc_tasksAir) against a parked
// enemy APC, engine off. Their guided weapons need a warm target within the
// object view distance (800 m on a dedicated server by default): a vehicle the
// ground forces see is marked for them, and the distance raised while they are
// near it (AIC_fnc_airReveal). Four kinds of plane, each with an APC of its own.
// (Whether one attack run hits varies)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "CASVEHICLE";
private _wait = missionNamespace getVariable ["AIC_T_CASWAIT", 260];
private _c = [west, [["useAir", true], ["jevEnabled", false], ["reportToPlayers", false]]] call AIC_T_cmd;
private _viewWas = getObjectViewDistance select 0;
private _lanes = [];
private _contacts = [];
{
    private _spot = [-3000 + 2000 * _forEachIndex, 1500] call AIC_T_at;
    private _apc = createVehicle ["O_APC_Wheeled_02_rcws_v2_F", _spot, [], 0, "NONE"];
    private _eg = createGroup [east, true];
    private _d = _eg createUnit ["O_crew_F", _spot, [], 5, "NONE"];
    _d moveInDriver _apc;
    _d disableAI "ALL";
    _eg setCombatMode "BLUE";
    _apc engineOn false;
    _apc setVehicleTIPars [0, 0, 0];
    private _plane = createVehicle [_x, [(_spot select 0), (_spot select 1) - 4500, 500], [], 0, "FLY"];
    _plane setPosATL [(_spot select 0), (_spot select 1) - 4500, 500];
    _plane setDir 0;
    _plane setVelocityModelSpace [0, 130, 0];
    createVehicleCrew _plane;
    private _pg = group driver _plane;
    if (side _pg isNotEqualTo west) then { private _n = createGroup [west, true]; (units _pg) joinSilent _n; _pg = _n; };
    _plane setVariable ["AIC_T_shots", createHashMap];
    _plane addEventHandler ["Fired", {
        params ["_u", "_weapon"];
        private _h = _u getVariable "AIC_T_shots";
        _h set [_weapon, (_h getOrDefault [_weapon, 0]) + 1];
    }];
    _contacts pushBack (createHashMapFromArray [
        ["pos", getPosATL _apc], ["group", _eg], ["type", "MECH"], ["power", 8], ["lastSeen", time], ["known", [_apc]]
    ]);
    _lanes pushBack [_x, _plane, _pg, _apc, _spot];
} forEach ["B_Plane_CAS_01_dynamicLoadout_F", "O_Plane_CAS_02_dynamicLoadout_F", "I_Plane_Fighter_04_F", "I_Plane_Fighter_03_dynamicLoadout_F"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
_c set ["knownEnemies", _contacts];
{ _x params ["", "", "_pg", "", "_spot"]; [_c, _pg, _spot, "CAS"] call AIC_fnc_tasksAir; } forEach _lanes;
private _t = time;
private _again = 0;
waitUntil {
    sleep 2;
    // the ground forces go on seeing the APCs; an aircraft back from its run gets the next one
    { _x set ["lastSeen", time]; } forEach _contacts;
    if (time - _again > 10) then {
        _again = time;
        {
            _x params ["", "_plane", "_pg", "_apc", "_spot"];
            if (alive _plane && { alive _apc } && { (currentWaypoint _pg) >= (_pg getVariable ["AIC_airLoiterWp", 1e6]) }) then { [_c, _pg, _spot, "CAS"] call AIC_fnc_tasksAir; };
        } forEach _lanes;
    };
    (_lanes findIf { alive (_x select 3) }) < 0 || { time - _t > _wait }
};
{
    _x params ["_cls", "_plane", "", "_apc"];
    diag_log text format ["AIC_TEST|%1|INFO|%2", _id, format ["%1: APC %2, damage %3; fired %4; view distance %5", _cls, ["destroyed", "alive"] select (alive _apc), (damage _apc) toFixed 2, _plane getVariable ["AIC_T_shots", "?"], viewDistance]];
} forEach _lanes;
private _dead = { !alive (_x select 3) || { !canMove (_x select 3) } || { (damage (_x select 3)) > 0.5 } } count _lanes;
[_id, _dead >= 2, format ["%1 of 4 kinds of plane put their parked APC out of action in %2 s", _dead, round (time - _t)]] call AIC_T_check;
{ deleteVehicleCrew (_x select 1); deleteVehicle (_x select 1); deleteVehicleCrew (_x select 3); deleteVehicle (_x select 3); } forEach _lanes;
private _t2 = time;
waitUntil { sleep 1; (getObjectViewDistance select 0) == _viewWas || { time - _t2 > AIC_CAS_VIEW_KEEP + 15 } };
[_id, (getObjectViewDistance select 0) == _viewWas, format ["the object view distance is back at %1 m (it was %2)", round (getObjectViewDistance select 0), round _viewWas]] call AIC_T_check;
