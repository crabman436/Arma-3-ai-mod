#include "\z\aic\addons\main\script_component.hpp"
// squads a player leads with the game's High Command (setting "leaveHighCommand", AIC_fnc_highCommand). No
// player on a test server: a man in "AIC_watchers" counts as one
private _id = "HIGHCMD";
private _kept = missionNamespace getVariable ["AIC_watchers", []];
private _boss = leader ([west, [-200, 0] call AIC_T_at, 1] call AIC_T_squad);
(group _boss) setVariable ["AIC_exclude", true];
missionNamespace setVariable ["AIC_watchers", [_boss]];
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _a = [west, [0, 0] call AIC_T_at, 3] call AIC_T_squad;
private _b = [west, [100, 0] call AIC_T_at, 3] call AIC_T_squad;
sleep 0.5;
private _fnc_has = {
    [_c] call AIC_fnc_registerGroups;
    [_a, _b] apply { _x in (_c get "groups") }
};
private _r = call _fnc_has;
[_id, _r isEqualTo [true, true], format ["setup: the commander has both %1", _r]] call AIC_T_check;

// (one of its men stands at his post in a garrison)
private _guard = (units _a) select 1;
doStop _guard;
_guard setVariable ["AIC_garrisonPos", getPosATL _guard];
_guard setVariable ["AIC_garrisonHalt", getPosATL _guard];
_boss hcSetGroup [_a, "", "teamred"];
sleep 0.5;
[_id, (hcLeader _a) isEqualTo _boss && { isNull (hcLeader _b) }, format ["setup: one is given to him with High Command (%1)", hcLeader _a]] call AIC_T_check;
_r = call _fnc_has;
[_id, _r isEqualTo [false, true], format ["that one is left to him %1", _r]] call AIC_T_check;
private _post = getPosATL _guard;
_a addWaypoint [[0, 150] call AIC_T_at, 0];
private _t = time;
waitUntil { sleep 1; (_guard distance2D _post) > 20 || { time - _t > 60 } };
[_id, isNil { _guard getVariable "AIC_garrisonPos" } && { isNil { _guard getVariable "AIC_garrisonHalt" } } && { (_guard distance2D _post) > 20 }, format ["the man at his post comes along to the player's waypoint (%1 m after %2 s)", round (_guard distance2D _post), round (time - _t)]] call AIC_T_check;
// (the driver and his squad in one group, as the editor's motorized groups: nobody takes the passengers away)
private _truck = createVehicle ["B_Truck_01_transport_F", [0, 30] call AIC_T_at, [], 0, "NONE"];
{ if (_forEachIndex == 0) then { _x moveInDriver _truck; } else { _x moveInCargo _truck; }; } forEach (units _a);
sleep 0.5;
private _in = { (objectParent _x) isEqualTo _truck } count (units _a);
[_c] call AIC_fnc_registerGroups;
[_id, _in == 3 && { count (units _a) == 3 }, format ["in a truck of its own it stays whole (%1 aboard, %2 in the squad)", _in, count (units _a)]] call AIC_T_check;
{ moveOut _x; } forEach (units _a);
deleteVehicle _truck;
sleep 0.5;
[_id, (([_c] call AIC_fnc_playerEyes) findIf { (_x select 0) isEqualTo _a }) >= 0, "what it sees still counts"] call AIC_T_check;

(_c get "settings") set ["leaveHighCommand", false];
_r = call _fnc_has;
(_c get "settings") set ["leaveHighCommand", true];
[_id, _r isEqualTo [true, true], format ["setting off: both %1", _r]] call AIC_T_check;

// the module without a Subordinate gives him everything: nothing is left to him alone, and the mission maker is told
private _module = createVehicle ["Land_HelipadEmpty_F", [-300, 0] call AIC_T_at, [], 0, "NONE"];
_module setVariable ["addAllGroups", true];
_boss setVariable ["BIS_HC_scope", _module];
_boss hcSetGroup [_b, "", "teamred"];
_r = call _fnc_has;
[_id, _r isEqualTo [true, true], format ["the module alone: the commander keeps both %1", _r]] call AIC_T_check;
private _notes = +(AIC_ns getOrDefault ["notes", []]);
[_c, true] call AIC_fnc_checkMission;
private _told = (AIC_ns getOrDefault ["notes", []]) - _notes;
[_id, (_told findIf { "High Command - Subordinate" in _x }) >= 0, format ["and a note says what to do (%1)", _told]] call AIC_T_check;
_boss setVariable ["BIS_HC_scope", nil];
deleteVehicle _module;

// no longer his: the commander has it again
_r = call _fnc_has;
hcRemoveAllGroups _boss;
sleep 0.5;
private _r2 = call _fnc_has;
[_id, _r isEqualTo [false, false] && { _r2 isEqualTo [true, true] }, format ["both given to him by hand, then taken from him: the commander's again (%1, %2)", _r, _r2]] call AIC_T_check;

// no check, nobody knows the answer: does the server hear of it when a script on a player's machine gives him
// a squad? (HC=1: the headless client stands in for that machine)
if ((missionNamespace getVariable ["AIC_T_HC", 0]) >= 1 && { ([] call AIC_T_waitHC) >= 1 }) then {
    [[_boss, _b], { params ["_m", "_g"]; _m hcSetGroup [_g, "", "teamred"]; }] remoteExec ["call", ([] call AIC_fnc_hcOwners) select 0];
    sleep 3;
    ["t_high_command: hcSetGroup on another machine, the server's hcLeader after 3 s: %1", [hcLeader _b]] call AIC_fnc_log;
    hcRemoveAllGroups _boss;
};

// he dies: his squad waits for him as one he was in himself (setting "playerSquadWait"), not for ever
_boss hcSetGroup [_b, "", "teamred"];
sleep 0.5;
call _fnc_has;
_boss setDamage 1;
missionNamespace setVariable ["AIC_watchers", []]; // (his body is no player's any more once he is back)
sleep 0.5;
_r = call _fnc_has;
_b setVariable ["AIC_hcMan", [_boss, time - AIC_PLAYER_WAIT_MAX - 1]];
_r2 = call _fnc_has;
[_id, _r isEqualTo [true, false] && { _r2 isEqualTo [true, true] }, format ["he is dead: the squad waits for him, then it is the commander's (%1, %2)", _r, _r2]] call AIC_T_check;

missionNamespace setVariable ["AIC_watchers", _kept];
[west] call AIC_fnc_removeCommander;
{ deleteVehicle _x; } forEach ((units _a) + (units _b) + [_boss]);
