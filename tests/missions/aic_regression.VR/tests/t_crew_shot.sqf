// a crew that worked on its vehicle is called back in and the driver goes down on the way
// (AIC_fnc_crewWatch / crewBack): the vehicle is held for him, and must drive again with the next one
#include "\z\aic\addons\main\script_component.hpp"
private _id = "CREWSHOT";
private _c = [west] call AIC_T_cmd;
private _away = createGroup [west, false];
_away setVariable ["AIC_exclude", true];
private _eyes = [];
missionNamespace setVariable ["AIC_watchers", _eyes];
{
    _x params ["_what", "_shot", "_dy"];
    (["B_MRAP_01_hmg_F", [0, _dy] call AIC_T_at] call AIC_T_veh) params ["_v", "_g"];
    // (somebody looks: the men have to get in by themselves)
    private _eye = createAgent ["C_man_1", _v getPos [18, 45], [], 0, "NONE"];
    _eye enableSimulationGlobal false;
    _eyes pushBack _eye;
    sleep 3;
    _v setDamage 0.3;
    [_c] call AIC_fnc_registerGroups;
    private _drv = driver _v;
    private _script = [_c, _g, [_v], 300, _g getVariable ["AIC_orderToken", 0], _v] spawn AIC_fnc_crewWatch;
    _g setVariable ["AIC_life", _script];
    private _t = time;
    waitUntil { sleep 0.5; isNull objectParent _drv || { time - _t > 30 } };
    sleep 3;
    [_id, isNull objectParent _drv && { alive _drv }, format ["%1: the driver is outside at work", _what]] call AIC_T_check;
    if (_shot) then { _drv disableAI "MOVE" };
    // a new order calls them
    _g setVariable ["AIC_orderToken", (_g getVariable ["AIC_orderToken", 0]) + 1];
    _t = time;
    waitUntil { sleep 0.1; _v getVariable ["AIC_restHeld", false] || { time - _t > 10 } };
    [_id, _v getVariable ["AIC_restHeld", false], format ["%1: the vehicle waits for him", _what]] call AIC_T_check;
    // (as AIC_fnc_groupEvent does with a man who goes down)
    if (_shot) then { [_drv] joinSilent _away };
    _t = time;
    waitUntil { sleep 0.5; scriptDone _script || { time - _t > 60 } };
    [_id, scriptDone _script && { !(_v getVariable ["AIC_restHeld", false]) }, format ["%1: nobody is waited for any more after %2 s", _what, round (time - _t)]] call AIC_T_check;
    if (_shot) then {
        deleteVehicle _drv;
        private _new = _g createUnit ["B_Soldier_F", _v getPos [6, 90], [], 0, "NONE"];
        [_new] joinSilent _g;
        _new moveInDriver _v;
    };
    sleep 1;
    [_id, !isNull driver _v && { alive driver _v }, format ["%1: somebody is at the wheel", _what]] call AIC_T_check;
    _v setDamage 0;
    private _from = getPosATL _v;
    private _wp = _g addWaypoint [_v getPos [400, 0], 0];
    _wp setWaypointType "MOVE";
    _g setCurrentWaypoint _wp;
    _t = time;
    waitUntil { sleep 1; (_v distance2D _from) > 40 || { time - _t > 60 } };
    [_id, (_v distance2D _from) > 40, format ["%1: it drives (%2 m in %3 s)", _what, round (_v distance2D _from), round (time - _t)]] call AIC_T_check;
    deleteVehicleCrew _v;
    { deleteVehicle _x } forEach units _g;
    deleteVehicle _v;
} forEach [["the driver gets in", false, 0], ["the driver is shot down", true, 100]];
missionNamespace setVariable ["AIC_watchers", nil];
{ deleteVehicle _x } forEach _eyes;
deleteGroup _away;
