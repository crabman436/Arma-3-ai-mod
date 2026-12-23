// enemy mines on a road (setting "clearMines", AIC_fnc_mineCycle, mineHold, clearMines):
// a truck stops short of them, a squad's engineer clears them, the truck drives on
private _id = "CLEAR";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 300;
// a piece of road outside the town with road on both sides of it
private _way = [];
private _i = -1;
{
    private _from = [_pos getPos [250, _x], 200] call AIC_fnc_roadPos;
    private _far = [_pos getPos [1500, _x], 300] call AIC_fnc_roadPos;
    if (surfaceIsWater _from || { surfaceIsWater _far } || { (_far distance2D _pos) < 1000 }) then { continue; };
    private _agent = calculatePath ["wheeled_APC", "safe", _from, _far];
    AIC_T_path = [];
    // (it comes twice, the second time with little more than the end of the way)
    _agent addEventHandler ["PathCalculated", { params ["", "_path"]; if (count _path > count AIC_T_path) then { AIC_T_path = _path }; }];
    private _t = time;
    waitUntil { sleep 0.5; count AIC_T_path >= 10 || { time - _t > 8 } };
    _way = AIC_T_path apply { [_x select 0, _x select 1, 0] };
    _i = _way findIf { (_x distance2D _pos) > _r + 250 && { isOnRoad _x } };
    diag_log text format ["AIC_TEST|CLEAR|INFO|bearing %1: a way of %2 points from %3 to %4, on a road outside from point %5 on", _x, count _way, _from, _far, _i];
    if (_i >= 0 && { _i < count _way - 5 }) then { break; };
    _i = -1;
} forEach [0, 45, 90, 135, 180, 225, 270, 315];
if (_i < 0) exitWith { [_id, "no way out of the town with a road on it"] call AIC_T_skip; };
private _mid = _way select _i;
private _beyond = _way select ((_i + 40) min (count _way - 1));
private _before = _way select 0;

private _c = [west, [["clearMines", true], ["dynamicSquads", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
// a minefield of the mission's own, known from the start
private _old = createMine ["ATMine", (_pos getPos [120, 90]), [], 0];
west revealMine _old;
[_id, ([_c] call AIC_fnc_mineCycle) == 0, "mines known from the start are left alone"] call AIC_T_check;

private _squad = [west, [_pos getPos [200, _pos getDir _mid], 80] call AIC_fnc_roadPos, 8] call AIC_T_squad;
private _engineer = (units _squad) select 3;
_engineer setUnitTrait ["engineer", true];
_engineer setUnitTrait ["explosiveSpecialist", true];
(["B_Truck_01_transport_F", _before] call AIC_T_veh) params ["_truck", "_truckG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _squad, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
// one of them mans a gun (noted as AIC_fnc_garrisonBuildings does it)
// (on a clear spot: set down blindly 15 m east of the leader it seems to have killed the man, and a
// squad that has just lost one sends nobody for 90 s; the setup check below would say so)
private _gunAt = (getPosATL leader _squad) findEmptyPosition [8, 80, "B_HMG_01_high_F"];
if (_gunAt isEqualTo []) then { _gunAt = (getPosATL leader _squad) getPos [15, 90]; };
private _gun = createVehicle ["B_HMG_01_high_F", _gunAt, [], 0, "NONE"];
private _gunner = (units _squad) select 1;
_gunner moveInGunner _gun;
_gunner setVariable ["AIC_gunnerOf", _gun];
_gun setVariable ["AIC_gunner", _gunner];
sleep 1;
private _token = _squad getVariable ["AIC_orderToken", 0];
private _quiet = time - ((_gd getOrDefault [hashValue _squad, createHashMap]) getOrDefault ["lastEngaged", -1e6]);
[_id, alive _gunner && { (gunner _gun) isEqualTo _gunner } && { ({ alive _x } count units _squad) == 8 } && { _quiet > 90 }, format ["setup: a man at the gun, nobody hurt (alive %1, %2 of 8 men, under fire %3 s ago)", alive _gunner, { alive _x } count units _squad, round (_quiet min 9999)]] call AIC_T_check;

private _dir = _mid getDir (_way select (_i + 1));
private _mines = [-6, 0, 6] apply { createMine ["ATMine", _mid getPos [_x, _dir], [], 0] };
[_id, ([_c] call AIC_fnc_mineCycle) == 0, "nobody has seen them: nobody does anything"] call AIC_T_check;
west revealMine (_mines select 1);
[_id, ([_c] call AIC_fnc_mineCycle) == 1, "one is seen: a mined spot"] call AIC_T_check;
private _spot = (_c get "mineSpots") param [0, createHashMap];
private _team = _spot getOrDefault ["team", grpNull];
[_id, !isNull _team && { _engineer in units _team } && { count units _team == 3 } && { ((_gd getOrDefault [hashValue _squad, createHashMap]) getOrDefault ["task", ""]) isEqualTo "DEFEND" }, format ["the engineer and two men set out, the squad stays (%1 men)", count units _team]] call AIC_T_check;
[_id, (gunner _gun) isEqualTo _gunner && { (group _gunner) isEqualTo _squad } && { (_squad getVariable ["AIC_orderToken", 0]) == _token }, "the man at the gun stays there, his squad got no new order"] call AIC_T_check;
moveOut _gunner;
_gunner setVariable ["AIC_gunnerOf", nil];
deleteVehicle _gun;

private _wp = _truckG addWaypoint [_beyond, 0];
_truckG setBehaviour "SAFE";
private _near = 1e9;
private _heldAt = -1;
private _t = time;
private _cycle = time;
waitUntil {
    sleep 1;
    private _left = { !isNull _x && { mineActive _x } } count _mines;
    if (_left > 0) then { _near = _near min (_truck distance2D _mid); };
    if (_heldAt < 0 && { !isNil { _truck getVariable "AIC_mineHeld" } }) then {
        _heldAt = _truck distance2D _mid;
        // let go by another script it stands again at once, and an enemy only seen does not send it on
        _truck forceSpeed -1;
        private _truckRec = _gd getOrDefault [hashValue _truckG, createHashMap];
        if (count _truckRec > 0) then { _truckRec set ["lastEngaged", time]; };
    };
    if (time - _cycle > 20) then { _cycle = time; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_mineCycle; [_c] call AIC_fnc_freeVehicles; [_c] call AIC_fnc_monitorOrders; };
    _left == 0 || { time - _t > 420 } || { !alive _truck }
};
[_id, _heldAt > 25 && { _near > 20 } && { alive _truck }, format ["the truck stops short of them (held at %1 m, never nearer than %2 m)", round _heldAt, round _near]] call AIC_T_check;
[_id, ({ !isNull _x && { mineActive _x } } count _mines) == 0, format ["all three are cleared after %1 s, also the two nobody had seen (%2 left)", round (time - _t), { !isNull _x && { mineActive _x } } count _mines]] call AIC_T_check;
[_id, !isNull _old && { mineActive _old }, "the mission's own mine is still there"] call AIC_T_check;
_t = time;
waitUntil { sleep 1; (_truck distance2D _beyond) < 60 || { time - _t > 180 } };
[_id, (_truck distance2D _beyond) < 60 && { alive _truck } && { canMove _truck }, format ["the truck drives on over the spot (%1 m from its goal after %2 s)", round (_truck distance2D _beyond), round (time - _t)]] call AIC_T_check;
[_c] call AIC_fnc_mineCycle;
[_id, (_c getOrDefault ["mineSpots", []]) isEqualTo [] && { !((_gd getOrDefault [hashValue _team, createHashMap]) getOrDefault ["task", ""] isEqualTo "CLEAR") } && { { alive _x } count units _team == 3 || { isNull _team } }, format ["the spot is forgotten, the men go back (%1)", (_gd getOrDefault [hashValue _team, createHashMap]) getOrDefault ["task", ""]]] call AIC_T_check;

// a vehicle runs onto one: the others around it are seen then
private _road = _way select ((_i + 25) min (count _way - 1));
private _two = [0, 9] apply { createMine ["ATMine", (_road getPos [_x, _dir]) getPos [3, _dir + 90], [], 0] };
_truck setVariable ["AIC_side", west];
_truck setPosATL _road;
_truck setVehicleLock "UNLOCKED";
_truck setHitPointDamage ["HitLFWheel", 1]; _truck setHitPointDamage ["HitLF2Wheel", 1]; _truck setHitPointDamage ["HitRFWheel", 1]; _truck setHitPointDamage ["HitRF2Wheel", 1];
_truck setHitPointDamage ["HitEngine", 1];
sleep 2;
[_c] call AIC_fnc_mineCycle;
[_id, !canMove _truck && { (_two findIf { _x in (detectedMines west) }) >= 0 }, format ["men of a vehicle left standing among mines find the others (can move: %1)", canMove _truck]] call AIC_T_check;
{ deleteVehicle _x; } forEach (_two + [_old]);
