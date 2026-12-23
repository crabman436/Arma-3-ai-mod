// lookouts (setting "lookouts", AIC_fnc_lookoutCycle / lookoutWatch): three men on high
// ground outside the place, an early alarm, home again when the enemy is close
private _id = "LOOKOUT";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 250;
setDate [2035, 6, 21, 12, 0];
private _c = [west, [["lookouts", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
// (the enemy lives on dry land)
private _foeDir = [_pos, [500, 650, 800, 1000, 1200, 1400, 2000], 30, 30] call AIC_T_dryDir;
if (_foeDir < 0) then { _foeDir = [_pos, [500, 800, 1200, 1400], 30] call AIC_T_dryDir; };
if (_foeDir < 0) exitWith { [_id, "sea all round the town"] call AIC_T_skip; };
private _foePlace = [_c, _pos getPos [3500, _foeDir], "Foe", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_foePlace set ["owner", east];
private _squads = [90, 270] apply { [west, [_pos getPos [60, _x], 40] call AIC_fnc_roadPos, 8] call AIC_T_squad };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder; (_gd get hashValue _x) set ["home", _objId]; } forEach _squads;
// one man of each squad mans a gun (noted as AIC_fnc_garrisonBuildings does it)
private _guns = _squads apply {
    // (on a clear spot, not in a house: a squad that has just lost a man sends nobody out)
    private _gunAt = (getPosATL leader _x) findEmptyPosition [8, 80, "B_HMG_01_high_F"];
    if (_gunAt isEqualTo []) then { _gunAt = (getPosATL leader _x) getPos [15, 90]; };
    private _gun = createVehicle ["B_HMG_01_high_F", _gunAt, [], 0, "NONE"];
    private _man = (units _x) select 1;
    _man moveInGunner _gun;
    _man setVariable ["AIC_gunnerOf", _gun];
    _gun setVariable ["AIC_gunner", _man];
    [_gun, _man, _x, _x getVariable ["AIC_orderToken", 0]]
};
sleep 1;
private _fnc_manned = {
    { _x params ["_gun", "_man", "_squad", "_token"]; (gunner _gun) isEqualTo _man && { (group _man) isEqualTo _squad } && { (_squad getVariable ["AIC_orderToken", 0]) == _token } } count _guns
};
[_id, (_guns findIf { !alive (_x select 1) || { (gunner (_x select 0)) isNotEqualTo (_x select 1) } }) < 0 && { (_squads apply { { alive _x } count units _x }) isEqualTo [8, 8] }, format ["setup: a man at each gun, nobody hurt (alive %1, squads %2)", _guns apply { alive (_x select 1) }, _squads apply { { alive _x } count units _x }]] call AIC_T_check;
// (on the march, as they are when they have only just been sent here)
{ [_x, true] call AIC_fnc_setMarch } forEach _squads;
private _n = [_c] call AIC_fnc_lookoutCycle;
private _g = (_c getOrDefault ["lookouts", createHashMap]) getOrDefault [_objId, grpNull];
[_id, _n == 1 && { !isNull _g } && { count units _g == 3 }, format ["three men go out (%1 team, %2 men, squads now %3)", _n, count units _g, _squads apply { count units _x }]] call AIC_T_check;
if (isNull _g) exitWith {};
private _sent = ((_c get "groupData") getOrDefault [hashValue _g, createHashMap]) getOrDefault ["sentOut", []];
[_id, (_sent param [0, 0]) > 0 && { (_sent param [1, ""]) isEqualTo _objId }, format ["the commander knows them as men of that squad (%1)", _sent]] call AIC_T_check;
private _manned = call _fnc_manned;
[_id, _manned == 2, format ["the men at the guns stay there, no squad got a new order (%1 of 2)", _manned]] call AIC_T_check;
[_id, ((units _g) findIf { !(_x checkAIFeature "AUTOCOMBAT") }) < 0 && { !((_guns select 0 select 1) checkAIFeature "AUTOCOMBAT") }, "those who go are off the march, the others still on it"] call AIC_T_check;
{ [_x, false] call AIC_fnc_setMarch } forEach _squads;
{ _x params ["_gun", "_man"]; moveOut _man; _man setVariable ["AIC_gunnerOf", nil]; deleteVehicle _gun } forEach _guns;
private _rec = _gd get hashValue _g;
private _spot = _rec get "taskPos";
private _above = (getTerrainHeightASL _spot) - (getTerrainHeightASL _pos);
// how much of the ground on the enemy's side can be seen from a place, 0..1
private _fnc_sees = {
    params ["_ex", "_ey"];
    private _eye = [_ex, _ey, (getTerrainHeightASL [_ex, _ey]) + 1];
    private _n = 0;
    private _all = 0;
    {
        private _d = _x;
        {
            private _p = _pos getPos [_d, _foeDir + _x];
            if (surfaceIsWater _p) then { continue };
            _all = _all + 1;
            if !(terrainIntersectASL [_eye, [_p select 0, _p select 1, (getTerrainHeightASL _p) + 1.5]]) then { _n = _n + 1; };
        } forEach [-60, -40, -20, 0, 20, 40, 60];
    } forEach [800, 1000, 1200, 1400];
    _n / (_all max 1)
};
private _seesThere = _spot call _fnc_sees;
private _seesTown = (_pos getPos [_r, _foeDir]) call _fnc_sees;
[_id, (_spot distance2D _pos) > _r + 100 && { _seesThere > _seesTown }, format ["to a place %1 m from the middle, %2 m above it, bearing %3 (enemy at %6), that sees %4 of the ground on his side (the edge of town %5)", round (_spot distance2D _pos), round _above, round (_pos getDir _spot), _seesThere toFixed 2, _seesTown toFixed 2, _foeDir]] call AIC_T_check;
[_id, ([_c] call AIC_fnc_lookoutCycle) == 1, "one team for each place"] call AIC_T_check;
private _fnc_cycle = { [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; [_c] call AIC_fnc_teamCycle; };
private _t = time;
// (650 to 900 m to walk: the first 60 and the last 120)
[_id, [_g, _spot, 120, 60, 120] call AIC_T_shortcut, "they set out for it"] call AIC_T_check;
waitUntil { sleep 5; call _fnc_cycle; ((units _g) findIf { alive _x && { (_x distance2D _spot) > 25 || { (stance _x) != "PRONE" } } }) < 0 || { time - _t > 700 } };
[_id, ((units _g) findIf { (_x distance2D _spot) > 25 || { (stance _x) != "PRONE" } }) < 0, format ["in place and lying down after %1 s (%2)", round (time - _t), (units _g) apply { [round (_x distance2D _spot), stance _x] }]] call AIC_T_check;
// (as if they had been out for longer than a team stays a team)
{ if ((_y getOrDefault ["teamId", 0]) > 0) then { _y set ["teamTime", time - 5000]; }; } forEach _gd;
[_c] call AIC_fnc_teamCycle;
AIC_T_lookFired = 0;
{ _x addEventHandler ["Fired", { AIC_T_lookFired = AIC_T_lookFired + 1 }]; } forEach units _g;

// a squad comes from the enemy's place, walking
private _dir = _pos getDir _spot;
private _foe = [east, _spot getPos [750, _dir], 6] call AIC_T_squad;
_foe setBehaviour "SAFE";
_foe setCombatMode "BLUE";
_foe setSpeedMode "LIMITED";
{ _x disableAI "TARGET"; _x disableAI "AUTOTARGET"; _x allowDamage false; } forEach units _foe;
private _wp = _foe addWaypoint [_pos, 0];
_t = time;
waitUntil { sleep 2; (_obj getOrDefault ["alarmTime", -1e6]) > _t || { time - _t > 420 } };
private _dist = (leader _foe) distance2D _pos;
private _toSpot = (leader _foe) distance2D _spot;
[_id, (_obj getOrDefault ["alarmTime", -1e6]) > _t && { _dist > _r + 300 }, format ["they raise the alarm after %1 s, the enemy still %2 m from the middle and %3 m from them", round (time - _t), round _dist, round _toSpot]] call AIC_T_check;
[_id, AIC_T_lookFired == 0, format ["without a shot (%1)", AIC_T_lookFired]] call AIC_T_check;
// (they stay while he is far; most of the rest of his way he need not walk)
[_id, ((_gd getOrDefault [hashValue _g, createHashMap]) getOrDefault ["task", ""]) isEqualTo "LOOKOUT" || { _toSpot < 200 }, format ["they stay out there while he is %1 m away", round _toSpot]] call AIC_T_check;
if (_toSpot > 260) then { [_foe, _spot getPos [230, _spot getDir leader _foe]] call AIC_T_put };
_t = time;
waitUntil { sleep 3; ((_gd getOrDefault [hashValue _g, createHashMap]) getOrDefault ["task", ""]) != "LOOKOUT" || { time - _t > 420 } };
[_id, ((_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"), format ["home when he is close (%1 m, %2 s later, task %3)", round ((leader _foe) distance2D _spot), round (time - _t), _rec getOrDefault ["task", ""]]] call AIC_T_check;
{ deleteVehicle _x; } forEach units _foe;
_c set ["knownEnemies", []];
_t = time;
waitUntil { sleep 5; call _fnc_cycle; isNull _g || { ((leader _g) distance2D _pos) < _r } || { time - _t > 500 } };
[_id, isNull _g || { ((leader _g) distance2D _pos) < _r }, format ["they are back in the place after %1 s", round (time - _t)]] call AIC_T_check;
[_id, ([_c] call AIC_fnc_lookoutCycle) == 0, "the next team goes out later"] call AIC_T_check;
_t = time;
waitUntil { sleep 5; call _fnc_cycle; (_squads findIf { ({ alive _x } count units _x) < 8 }) < 0 || { time - _t > 300 } };
[_id, (_squads findIf { ({ alive _x } count units _x) < 8 }) < 0, format ["and join their squad again after %1 s (%2)", round (time - _t), _squads apply { count units _x }]] call AIC_T_check;
