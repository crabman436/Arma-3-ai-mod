// real players (runner HC=N): the headless client takes over a soldier
// (selectPlayer), the server then sees a player in him. F01: no CAS on top of
// him; F10: a marching squad he joins is released; F11: his group is not
// split; F12: a helicopter he flies is no longer served by a supply truck; and
// a squad whose player has gone is left alone for a while (he may be back)
// needs: HC=1
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PLAYER";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};
private _owner = ([] call AIC_fnc_hcOwners) select 0;
private _hcUnit = (allPlayers select { owner _x == _owner }) param [0, objNull];

// the client becomes _unit / is itself again
private _fnc_take = {
    params ["_unit"];
    (group _unit) setGroupOwner _owner;
    private _t = time;
    waitUntil { sleep 0.2; owner _unit == _owner || { time - _t > 20 } };
    [_unit] remoteExec ["selectPlayer", _owner];
    _t = time;
    waitUntil { sleep 0.2; isPlayer _unit || { time - _t > 20 } };
    isPlayer _unit
};
private _fnc_back = {
    params ["_unit"];
    [_hcUnit] remoteExec ["selectPlayer", _owner];
    private _t = time;
    waitUntil { sleep 0.2; !isPlayer _unit || { time - _t > 20 } };
};

private _c = [west, [
    ["useAir", true], ["useArtillery", false], ["airCooldown", 0], ["useTransport", false], ["useHeadlessClients", false],
    ["useSupplyTrucks", true], ["manageGarrisons", false], ["jevEnabled", false], ["orderDelay", 0], ["casSkill", 1]
]] call AIC_T_cmd;

// ---------------------------------------------------------------- F12: he takes the helicopter being repaired
(["B_Heli_Light_01_F", [0, 0] call AIC_T_at] call AIC_T_veh) params ["_heli", "_hg"];
private _tg = (["B_Truck_01_Repair_F", [15, 0] call AIC_T_at] call AIC_T_veh) select 1;
_heli setDamage 0.5;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _tRec = _gd get (hashValue _tg);
[_c] call AIC_fnc_supplyCycle;
[_c] call AIC_fnc_supplyCycle;
[_id, (_tRec getOrDefault ["task", ""]) == "SUPPLY" && { (_tRec getOrDefault ["supplyTarget", objNull]) isEqualTo _heli } && { (_tRec getOrDefault ["supplyArrive", -1]) >= 0 },
    "F12 setup: the truck works on the helicopter"] call AIC_T_check;
private _pilot = driver _heli;
private _ok = [_pilot] call _fnc_take;
[_id, _ok && { isPlayer (effectiveCommander _heli) } && { [_heli] call AIC_fnc_isLanded }, format ["F12 setup: a player has the landed helicopter (%1)", effectiveCommander _heli]] call AIC_T_check;
_tRec set ["supplyArrive", time - AIC_SUPPLY_WORK_TIME - 5];
private _served = [_c] call AIC_fnc_supplyCycle;
[_id, _served == 0 && { (_tRec getOrDefault ["task", ""]) != "SUPPLY" } && { (damage _heli) > 0.4 },
    format ["F12: the job ends without service (served %1, task %2, damage %3)", _served, _tRec getOrDefault ["task", ""], (damage _heli) toFixed 2]] call AIC_T_check;
[_c] call AIC_fnc_supplyCycle;
[_id, (_tRec getOrDefault ["task", ""]) != "SUPPLY", "F12: nor is a new one started for him"] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_id, !((hashValue _hg) in _gd), "his group is not under command"] call AIC_T_check;
[_pilot] call _fnc_back;

// ---------------------------------------------------------------- F01: he stands near a CAS target
private _tgt = [0, 3000] call AIC_T_at;
(["B_Plane_CAS_01_dynamicLoadout_F", [0, -800] call AIC_T_at] call AIC_T_veh) params ["_plane", "_pg"];
private _eg = [east, _tgt, 4] call AIC_T_squad;
private _pl = [west, _tgt getPos [120, 90], 1] call AIC_T_squad;
{ _x setCombatMode "BLUE"; { _x disableAI "ALL"; _x allowDamage false; } forEach units _x; } forEach [_eg, _pl];
_plane allowDamage false;
sleep 1;
private _him = leader _pl;
_ok = [_him] call _fnc_take;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _pRec = _gd getOrDefault [hashValue _pg, createHashMap];
private _fnc_strike = {
    private _contact = createHashMapFromArray [
        ["pos", _tgt], ["group", _eg], ["type", "INF"], ["power", 4], ["lastSeen", time], ["known", units _eg]
    ];
    _c set ["knownEnemies", [_contact]];
    _c set ["threats", [createHashMapFromArray [["pos", _tgt], ["power", 4], ["count", 1], ["contacts", [_contact]]]]];
    _c set ["lastAirTime", -1e6];
    ([_c] call AIC_fnc_supportCycle) param [1, false]
};
private _calm = (leader _pg) skill "courage";
private _near = call _fnc_strike;
[_id, _ok && { isPlayer _him } && { !_near } && { (_pRec getOrDefault ["task", ""]) == "IDLE" }, format ["F01: a player 120 m from the target holds CAS back (player %1, flown %2)", isPlayer _him, _near]] call AIC_T_check;
[_him] call _fnc_back;
{ deleteVehicle _x; } forEach units _pl;
sleep 0.5;
private _clear = call _fnc_strike;
[_id, _clear, format ["F01: with him gone it is flown (%1)", _clear]] call AIC_T_check;
private _skill = (leader _pg) skill "courage";
[_id, _calm < 0.95 && { _skill > 0.95 }, format ["the pilot is as good as the setting ""casSkill"" says (%1, before %2)", _skill toFixed 2, _calm toFixed 2]] call AIC_T_check;

// ---------------------------------------------------------------- F10: he joins a squad on the march
private _sq = [west, [-1500, -1500] call AIC_T_at, 4] call AIC_T_squad;
private _join = [west, [-1500, -1520] call AIC_T_at, 1] call AIC_T_squad;
_join setVariable ["AIC_exclude", true];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c, _sq, "REINFORCE", [-1500, 1500] call AIC_T_at, ""] call AIC_fnc_issueOrder;
[_id, (_sq getVariable ["AIC_marching", false]) && { !((leader _sq) checkAIFeature "AUTOCOMBAT") }, "F10 setup: the squad marches"] call AIC_T_check;
private _new = leader _join;
_ok = [_new] call _fnc_take;
[_new] joinSilent _sq;
private _t = time;
waitUntil { sleep 0.2; group _new isEqualTo _sq || { time - _t > 10 } };
private _wps = count waypoints _sq;
[_c] call AIC_fnc_registerGroups;
sleep 1;
private _ai = (units _sq) - [_new];
[_id, _ok && { isPlayer _new } && { group _new isEqualTo _sq } && { !((hashValue _sq) in _gd) }, "F10: with a player in it the squad is released"] call AIC_T_check;
[_id, !(_sq getVariable ["AIC_marching", false]) && { count _ai == 4 } && { (_ai findIf { !(_x checkAIFeature "AUTOCOMBAT") }) < 0 }, "F10: and has its automatic combat back"] call AIC_T_check;
[_c] call AIC_fnc_monitorOrders;
[_id, count waypoints _sq <= _wps && { !((hashValue _sq) in _gd) }, "F10: it gets no more orders"] call AIC_T_check;
// (a mission maker who wants such squads commanded: only the squads a player leads are left alone then)
(_c get "settings") set ["excludePlayerGroups", false];
// (a player was seen in it a second ago, as the setting was still on: that keeps it free for "playerSquadWait" s)
_sq setVariable ["AIC_playerAt", nil];
[_c] call AIC_fnc_registerGroups;
private _in = (hashValue _sq) in _gd;
(_c get "settings") set ["excludePlayerGroups", true];
[_c] call AIC_fnc_registerGroups;
[_id, _in && { !((hashValue _sq) in _gd) }, format ["""excludePlayerGroups"" off: it is commanded, on again: released (%1, a player leads it %2)", _in, isPlayer (leader _sq)]] call AIC_T_check;

// ---------------------------------------------------------------- F11: a truck crew and its passengers with him among them
private _was = count units _sq;
private _v = createVehicle ["B_Truck_01_transport_F", (getPosATL leader _sq) vectorAdd [15, 0, 0], [], 0, "NONE"];
(_ai select 0) moveInDriver _v;
{ _x moveInCargo _v; } forEach (_ai select [1, 3]);
sleep 1;
[_id, ({ (objectParent _x) isEqualTo _v } count _ai) == 4, "F11 setup: a driver and three passengers in a truck"] call AIC_T_check;
[_c, [_sq]] call AIC_fnc_splitPassengers;
[_id, count units _sq == _was, format ["F11: a group with a player is not split (%1 of %2 men)", count units _sq, _was]] call AIC_T_check;
[_new] call _fnc_back;
[_new] joinSilent _join;
sleep 1;
[_c, [_sq]] call AIC_fnc_splitPassengers;
sleep 0.5;
[_id, count units _sq < _was - 1, format ["F11: without him it is (%1 men left with the truck)", count units _sq]] call AIC_T_check;

// ---------------------------------------------------------------- his squad is still his while he waits for his respawn
private _his = [west, [1500, -1500] call AIC_T_at, 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _was2 = (hashValue _his) in _gd;
private _chief = leader _his;
_ok = [_chief] call _fnc_take;
[_c] call AIC_fnc_registerGroups;
[_id, _was2 && { _ok } && { !((hashValue _his) in _gd) }, "a squad a player takes over is released"] call AIC_T_check;
[_chief] call _fnc_back;
_his setGroupOwner 2;
_t = time;
waitUntil { sleep 0.2; local _his || { time - _t > 20 } };
[_c] call AIC_fnc_registerGroups;
[_id, local _his && { !isPlayer _chief } && { !((hashValue _his) in _gd) }, "right after he has gone nobody takes it"] call AIC_T_check;
_his setVariable ["AIC_playerAt", time - 121 - (getMissionConfigValue ["respawnDelay", 0])];
[_c] call AIC_fnc_registerGroups;
[_id, (hashValue _his) in _gd, "two minutes later the general commands it"] call AIC_T_check;
[_id, ([] call AIC_fnc_hcOwners) isNotEqualTo [], "the client is a headless client again"] call AIC_T_check;
