// The small battle as a player starts it: in the first 90 s nobody dies and nothing is wrecked by what the mod puts
// up itself (a gun set up inside a house blew up 5 s after the start and killed its gunner), every gun stands upright
// where it was planned, and guns are manned. Then the rule for putting things down (AIC_fnc_hullRoom), on open ground.
// Run it alone (ONLY=t_nothing): it needs the commanders the modules start.
private _id = "BOOM";
if (time > 60) exitWith { [_id, "only at the start of the mission: run with ONLY=t_nothing"] call AIC_T_skip };
private _t0 = time;
AIC_BOOM_dead = [];
private _deathLog = addMissionEventHandler ["EntityKilled", {
    params ["_dead", "_killer", "_by"];
    if !(_dead isKindOf "CAManBase" || { _dead isKindOf "LandVehicle" } || { _dead isKindOf "Air" }) exitWith {};
    private _src = if (isNull _by) then { _killer } else { _by };
    if (isNull _src || { (vehicle _src) isEqualTo (vehicle _dead) }) then {
        AIC_BOOM_dead pushBack [round (time - (_thisArgs select 0)), typeOf _dead, mapGridPosition _dead];
    };
}, [_t0]];

waitUntil { sleep 1; time - _t0 >= 90 };
removeMissionEventHandler ["EntityKilled", _deathLog];
private _cmds = [west, east] apply { [_x] call AIC_fnc_getCommander };
[_id, (_cmds findIf { count _x == 0 }) < 0, "the modules started both commanders"] call AIC_T_check;
if ((_cmds findIf { count _x == 0 }) >= 0) exitWith {};

[_id, AIC_BOOM_dead isEqualTo [], format ["nobody died and nothing was wrecked by itself (s, class, grid: %1)", AIC_BOOM_dead]] call AIC_T_check;
private _hurt = vehicles select { !(_x isKindOf "Logic") && { _x isKindOf "LandVehicle" } && { !alive _x || { (damage _x) > 0.1 } } };
[_id, _hurt isEqualTo [], format ["no gun or vehicle is damaged (%1)", _hurt apply { [typeOf _x, mapGridPosition _x, (damage _x) toFixed 2] }]] call AIC_T_check;

private _planned = [];
{
    {
        _planned append (((_x getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]) select { (_x select 0) isEqualTo "STATIC" } apply { _x select 2 });
    } forEach (_x get "objectives");
} forEach _cmds;
{
    _x params ["_side", "_cmd"];
    private _guns = (allMissionObjects "StaticWeapon") select { (_x getVariable ["AIC_fortSide", sideUnknown]) isEqualTo _side };
    private _bad = _guns select {
        private _g = _x;
        !alive _g || { ((vectorUp _g) select 2) < 0.8 } || { (_planned findIf { (_g distance2D _x) < 1.5 }) < 0 }
    };
    [_id, count _guns >= 4 && { _bad isEqualTo [] }, format ["%1: %2 guns put up, all alive, upright and where they were planned (bad: %3)", _side, count _guns,
        _bad apply { [typeOf _x, mapGridPosition _x, alive _x, ((vectorUp _x) select 2) toFixed 2] }]] call AIC_T_check;
    if (([_cmd, "garrisonManStatics"] call AIC_fnc_getSetting) isEqualTo true) then {
        private _given = _guns select { !isNull (_x getVariable ["AIC_gunner", objNull]) };
        private _lost = _given select { !alive (_x getVariable ["AIC_gunner", objNull]) };
        [_id, ({ alive gunner _x } count _guns) >= 1 && { _lost isEqualTo [] }, format ["%1: guns are manned (%2 manned, %3 with a man named, %4 of them dead)", _side, { alive gunner _x } count _guns, count _given, count _lost]] call AIC_T_check;
    };
} forEach [[west, _cmds select 0], [east, _cmds select 1]];

// ---------------------------------------------------------------- the rule, on the open ground of the air field
private _spot = [2300, 5550, 0];
private _fnc_put = {
    params ["_cls", "_p"];
    private _o = createVehicle [_cls, _p, [], 0, "CAN_COLLIDE"];
    _o setPosATL _p;
    _o
};
private _solid = { [[1, 1], _this, 0, [], "SOLID"] call AIC_fnc_hullRoom };
[_id, _spot call _solid, "a gun may stand on open ground"] call AIC_T_check;
private _house = ["Land_i_House_Small_03_V1_F", _spot vectorAdd [60, 0, 0]] call _fnc_put;
[_id, !((_spot vectorAdd [64, 0, 0]) call _solid), "not inside a house, 4 m from its middle"] call AIC_T_check;
private _wall = ["Land_BagFence_Long_F", _spot] call _fnc_put;
[_id, !(_spot call _solid), "not in sandbags"] call AIC_T_check;
private _gun = ["O_HMG_01_high_F", _spot vectorAdd [30, 0, 0]] call _fnc_put;
sleep 1;
private _bags = ["Land_BagFence_Short_F", getPosATL _gun] call _fnc_put;
[_id, !([_bags, getPosATL _bags, 0, [], "GUNS"] call AIC_fnc_hullRoom), "no sandbags into a gun"] call AIC_T_check;
_bags setPosATL ((getPosATL _gun) vectorAdd [0, 3, 0]);
[_id, [_bags, getPosATL _bags, 0, [], "GUNS"] call AIC_fnc_hullRoom, "sandbags 3 m from it are fine"] call AIC_T_check;
{ deleteVehicle _x } forEach [_house, _wall, _gun, _bags];
