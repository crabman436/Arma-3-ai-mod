// an armed vehicle goes with a supply convoy (setting "convoyEscorts", AIC_fnc_escortFor /
// escortWatch): it drives ahead, and in an ambush it fights while the truck turns round. The next
// convoy keeps away from that place, also where the road (AIC_fnc_roadLine) is far from the straight line
private _id = "ESCORT";
private _from = [14600, 16760, 0];
private _to = [16780, 12600, 0];
private _c = [west, [["limitedSupplies", true], ["convoyEscorts", true], ["manageDynSim", false], ["useTransport", false], ["useAir", false], ["useHeadlessClients", false], ["useQRF", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_base = {
    params ["_name", "_at"];
    private _o = [_c, _at, _name, 250, 1, "BASE"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["isBase", true]];
    _o
};
private _main = ["EscMain", _from] call _fnc_base;
private _front = ["EscFront", _to] call _fnc_base;
_c set ["mainBase", _main get "id"];
private _fnc_onRoad = { [_from getPos [_this, 200], 150] call AIC_fnc_roadPos };
([ "B_Truck_01_transport_F", 40 call _fnc_onRoad] call AIC_T_veh) params ["_truck", "_tGrp"];
(["B_MRAP_01_hmg_F", 90 call _fnc_onRoad] call AIC_T_veh) params ["_armed", "_eGrp"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_convoyCycle;
(_front get "stock") set ["ammo", 0];
[_c] call AIC_fnc_convoyCycle;
private _tRec = _tGrp call _fnc_rec;
private _eRec = _eGrp call _fnc_rec;
[_id, count (_tRec getOrDefault ["errand", createHashMap]) > 0 && { (_eRec getOrDefault ["task", ""]) isEqualTo "ESCORT" },
    format ["the armed car goes with the convoy (truck %1, car %2 %3)", _tRec getOrDefault ["task", ""], _eRec getOrDefault ["type", ""], _eRec getOrDefault ["task", ""]]] call AIC_T_check;

private _fnc_cycle = { [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_gatherIntel; [_c] call AIC_fnc_convoyCycle; [_c] call AIC_fnc_monitorOrders; };
// on the road: how far apart, who is in front
private _apart = [];
private _ahead = 0;
private _t = time;
waitUntil {
    sleep 5;
    if (floor (time - _t) % 20 < 5) then { call _fnc_cycle };
    if ((_truck distance2D _from) > 500) then {
        _apart pushBack (_truck distance2D _armed);
        if ((_armed distance2D _to) < (_truck distance2D _to)) then { _ahead = _ahead + 1 };
    };
    (_truck distance2D _from) > 1700 || { time - _t > 420 } || { count (_tRec getOrDefault ["errand", createHashMap]) == 0 }
};
_apart sort true;
[_id, (_truck distance2D _from) > 1700, format ["under way: %1 m from the base after %2 s", round (_truck distance2D _from), round (time - _t)]] call AIC_T_check;
[_id, _apart isNotEqualTo [] && { (_apart select floor (count _apart / 2)) < 150 } && { _ahead > 0.7 * count _apart },
    format ["the car drives ahead (%1 of %2 times), %3 m apart in the middle, %4 m at most", _ahead, count _apart, if (_apart isEqualTo []) then { -1 } else { round (_apart select floor (count _apart / 2)) }, if (_apart isEqualTo []) then { -1 } else { round (_apart select -1) }]] call AIC_T_check;

// one enemy seen far off the road is no ambush
_c set ["knownEnemies", [createHashMapFromArray [["pos", _armed getPos [1400, getDir _armed + 90]], ["lastSeen", time], ["type", "INF"], ["power", 1], ["group", grpNull]]]];
_eRec set ["lastEngaged", time + 1];
sleep 12;
[_id, count (_tRec getOrDefault ["errand", createHashMap]) > 0 && { ([_c] call AIC_fnc_dangerSpot) isEqualTo [] }, "an enemy seen far away does not turn them round"] call AIC_T_check;
_c set ["knownEnemies", []];

// an ambush ahead of them
private _spot = _armed getPos [220, getDir _armed];
private _lair = [_spot, 100, "2*hills + trees - houses", 0, _spot] call AIC_fnc_bestPlace;
if (_lair isEqualTo []) then { _lair = _spot };
// (what is looked at is what the commander does with the truck: nobody shoots its driver before it
// can turn round. The car can be hit as always)
private _spared = [_truck] + crew _truck;
{ _x allowDamage false } forEach _spared;
private _foe = [east, _lair, 4] call AIC_T_squad;
{ _x setSkill 0.2; } forEach (units _foe);
_foe reveal [_armed, 4];
_foe setCombatMode "RED";
_t = time;
private _seen = false;
private _fightAt = [];
waitUntil {
    sleep 3;
    call _fnc_cycle;
    if ((_eRec getOrDefault ["lastEngaged", -1e6]) > _t || { (_tRec getOrDefault ["lastEngaged", -1e6]) > _t }) then { _seen = true };
    // (in the same round: the truck may turn round at once, and the loop ends)
    if (_seen && { _fightAt isEqualTo [] }) then { _fightAt = getPosATL _armed };
    (_seen && { count (_tRec getOrDefault ["errand", createHashMap]) == 0 }) || { time - _t > 150 }
};
[_id, _seen && { alive _truck } && { (_tRec getOrDefault ["task", ""]) isEqualTo "RTB" }, format ["attacked (%1): the truck turns round (%2) after %3 s", _seen, _tRec getOrDefault ["task", ""], round (time - _t)]] call AIC_T_check;
[_id, (_eRec getOrDefault ["task", ""]) isEqualTo "ESCORT" && { ([_c] call AIC_fnc_dangerSpot) isNotEqualTo [] }, format ["the car stays with it, the place is remembered (%1)", ([_c] call AIC_fnc_dangerSpot) apply { _x apply { round _x } }]] call AIC_T_check;
sleep 15;
[_id, _fightAt isNotEqualTo [] && { (_armed distance2D _fightAt) < 200 }, format ["it stops and fights there (%1 m on)", if (_fightAt isEqualTo []) then { -1 } else { round (_armed distance2D _fightAt) }]] call AIC_T_check;
{ _x setDamage 1; } forEach (units _foe);
{ _x allowDamage true } forEach _spared;
_c set ["knownEnemies", []];
// (nothing is lacking until both are home: no new convoy meanwhile)
(_front get "stock") set ["ammo", 1e3];
_t = time;
waitUntil { sleep 5; call _fnc_cycle; (_truck distance2D _from) < 350 && { (_armed distance2D _from) < 400 } && { !((_eRec getOrDefault ["task", ""]) isEqualTo "ESCORT") } || { time - _t > 400 } };
[_id, (_truck distance2D _from) < 350 && { !((_eRec getOrDefault ["task", ""]) isEqualTo "ESCORT") }, format ["both are home after %1 s: truck %2 m, car %3 m from the base, car's task %4", round (time - _t), round (_truck distance2D _from), round (_armed distance2D _from), _eRec getOrDefault ["task", ""]]] call AIC_T_check;

// without one that road is not used again, another one is
(_front get "stock") set ["ammo", 0];
deleteVehicleCrew _armed;
deleteVehicle _armed;
_c set ["knownEnemies", []];
_c set ["threats", []];
_c set ["threatGridTime", -1];
[_tRec, true] call AIC_fnc_setIdle;
[_c] call AIC_fnc_updateGroups;
private _spots = [_c] call AIC_fnc_dangerSpot;
// (as the commander asks: once per cycle, until it knows the road and a way round)
private _n = 0;
_t = time;
waitUntil { _n = [_c] call AIC_fnc_convoyCycle; _n > 0 || { time - _t > 200 } || { sleep 3; false } };
private _took = round (time - _t);
([_c, _main get "pos", _front get "pos", _spots] call AIC_fnc_safeRoute) params ["_state", "_via", "_length"];
private _road = [_c, _main get "pos", _front get "pos", false] call AIC_fnc_roadLine;
// (m from the straight line between the bases)
private _fnc_off = { private _a = (_from getDir _this) - (_from getDir _to); abs ((_from distance2D _this) * sin _a) };
diag_log text format ["AIC_TEST|%1|INFO|the place is %2 m from the straight line and %3 m from the road (%4 points); road search %5 %6, %7 m", _id, _spots apply { round (_x call _fnc_off) },
    _spots apply { private _s = _x; round (selectMin ([1e9] + (_road apply { _x distance2D _s }))) }, count _road, _state, _via apply { mapGridPosition _x }, round _length];
private _errand = _tRec getOrDefault ["errand", createHashMap];
[_id, _n == 1 && { _via isNotEqualTo [] } && { (_errand getOrDefault ["via", []]) isEqualTo _via },
    format ["without an escort no convoy goes that way again, but by another road after %1 s (%2 under way, by way of %3)", _took, _n, (_errand getOrDefault ["via", []]) apply { mapGridPosition _x }]] call AIC_T_check;
private _near = 1e9;
_t = time;
waitUntil {
    sleep 2;
    { _near = _near min (_truck distance2D _x); } forEach _spots;
    if (floor (time - _t) % 20 < 2) then { call _fnc_cycle };
    (_truck distance2D (_front get "pos")) < 250 || { time - _t > 900 } || { !canMove _truck }
};
[_id, (_truck distance2D (_front get "pos")) < 250 && { _near > 400 }, format ["it gets there after %1 s and never comes nearer than %2 m to the place (%3 m from the base)", round (time - _t), round _near, round (_truck distance2D (_front get "pos"))]] call AIC_T_check;
// no way round: it stays, and it is the danger that keeps it back, nothing else
[_tRec, true] call AIC_fnc_setIdle;
_tRec deleteAt "errand";
_truck setPosATL ([_from getPos [40, 200], 150] call AIC_fnc_roadPos);
_c set ["routes", createHashMap];
_c set ["dangerSpots", [[[(_front get "pos") select 0, (_front get "pos") select 1, 0], time]]];
(_front get "stock") set ["ammo", 0];
sleep 2;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_convoyCycle;
_t = time;
waitUntil { sleep 3; scriptDone (_c getOrDefault ["routeJob", scriptNull]) || { time - _t > 300 } };
_c deleteAt "roadsCut";
_n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 0 && { (_front get "id") in (_c getOrDefault ["roadsCut", createHashMap]) }, format ["the danger is at the base itself: no road round it, no convoy (%1 s)", round (time - _t)]] call AIC_T_check;
_c set ["dangerSpots", []];
_n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 1, format ["once the danger is forgotten the truck goes again (%1)", _n]] call AIC_T_check;

// enemies count along the road, not along the straight line (here without "convoyEscorts": no way round)
(_c get "settings") set ["convoyEscorts", false];
private _fnc_goes = {
    [_tRec, true] call AIC_fnc_setIdle;
    _tRec deleteAt "errand";
    _c deleteAt "roadsCut";
    (_front get "stock") set ["ammo", 0];
    _c set ["knownEnemies", [createHashMapFromArray [["pos", _this], ["lastSeen", time], ["type", "INF"], ["power", 1], ["group", grpNull]]]];
    _c set ["threatGridTime", -1];
    [[_c] call AIC_fnc_convoyCycle, (_front get "id") in (_c getOrDefault ["roadsCut", createHashMap])]
};
private _bend = [];
private _off = 0;
{ private _m = _x call _fnc_off; if (_m > _off) then { _off = _m; _bend = +_x } } forEach _road;
private _away = [];
private _clear = 0;
for "_m" from 1000 to ((_from distance2D _to) - 1000) step 100 do {
    private _p = _from getPos [_m, _from getDir _to];
    private _d = selectMin (_road apply { _x distance2D _p });
    if (_d > _clear) then { _clear = _d; _away = _p };
};
if (_off < 600 || { _clear < 600 }) then { [_id, format ["the road does not bend enough here (%1 m, %2 m)", round _off, round _clear]] call AIC_T_skip } else {
    (_bend call _fnc_goes) params ["_n1", "_cut1"];
    (_away call _fnc_goes) params ["_n2", "_cut2"];
    [_id, _n1 == 0 && _cut1, format ["an enemy on the road, %1 m from the straight line: no convoy (%2, road cut %3)", round _off, _n1, _cut1]] call AIC_T_check;
    [_id, _n2 == 1 && !_cut2, format ["an enemy on the straight line, %1 m from the road: it goes (%2, road cut %3)", round _clear, _n2, _cut2]] call AIC_T_check;
};

// (a measurement: over how many km the engine still knows a road, and where its answer ends. For longer
// ways AIC_fnc_roadLine has to do with the straight line)
private _far = [[9200, 21700, 0], [17000, 12800, 0], [20900, 16900, 0], [12700, 14300, 0], [8600, 15800, 0], [25500, 21300, 0]] apply { [[_x, 400] call AIC_fnc_roadPos, []] };
{
    _x params ["_goal", "_box"];
    private _agent = calculatePath ["wheeled_APC", "SAFE", _from, _goal];
    if (isNull _agent) then { continue };
    _agent setVariable ["AIC_T_box", _box];
    _agent addEventHandler ["PathCalculated", { params ["_agent", "_path"]; (_agent getVariable ["AIC_T_box", []]) pushBack [count _path, _path select -1] }];
} forEach _far;
sleep 25;
diag_log text format ["AIC_TEST|%1|INFO|engine's road, [km to go, [points, m between its end and the goal] each time it answers]: %2", _id,
    _far apply { _x params ["_goal", "_box"]; [((_from distance2D _goal) / 1000) toFixed 1, _box apply { [_x select 0, round ((_x select 1) distance2D _goal)] }] }];
