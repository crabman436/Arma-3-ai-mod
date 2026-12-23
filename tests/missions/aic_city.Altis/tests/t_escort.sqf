// an armed vehicle goes with a supply convoy (setting "convoyEscorts", AIC_fnc_escortFor /
// escortWatch): it drives ahead, and in an ambush it fights while the truck turns round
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
private _n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 0, "no convoy goes that way again without an escort"] call AIC_T_check;
private _spots = [_c] call AIC_fnc_dangerSpot;
_t = time;
waitUntil { sleep 3; scriptDone (_c getOrDefault ["routeJob", scriptNull]) || { time - _t > 200 } };
([_c, _main get "pos", _front get "pos", _spots] call AIC_fnc_safeRoute) params ["_state", "_via", "_length"];
[_id, _state isEqualTo "VIA", format ["the commander finds another road after %1 s (%2 %3, %4 m)", round (time - _t), _state, _via apply { mapGridPosition _x }, round _length]] call AIC_T_check;
_n = [_c] call AIC_fnc_convoyCycle;
private _errand = _tRec getOrDefault ["errand", createHashMap];
[_id, _n == 1 && { (_errand getOrDefault ["via", []]) isEqualTo _via }, format ["and the truck takes it (%1 under way)", _n]] call AIC_T_check;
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
_n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 0, format ["the danger is at the base itself: no road round it, no convoy (%1 s)", round (time - _t)]] call AIC_T_check;
_c set ["dangerSpots", []];
_n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 1, format ["once the danger is forgotten the truck goes again (%1)", _n]] call AIC_T_check;
