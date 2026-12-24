// what the players of his side are told (AIC_fnc_report; runner HC=1): the headless client takes over a
// soldier, as in t_player. A message has room for AIC_REPORT_PARTS items and the rest waits its turn: the
// texts are read there. That a sent one stands in the chat is not seen here
// needs: HC=1
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MESSAGES";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _hcs = [] call AIC_T_waitHC;
[_id, _hcs >= 1, format ["%1 headless client(s) connected", _hcs]] call AIC_T_check;
if (_hcs < 1) exitWith {};
private _owner = ([] call AIC_fnc_hcOwners) select 0;
private _hcUnit = (allPlayers select { owner _x == _owner }) param [0, objNull];
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["reportToPlayers", true]]] call AIC_T_cmd;
([["RpTake", east, 0], ["RpLose", west, 1000], ["RpLook", east, 2000], ["RpBeat", east, 3000]] apply {
    _x params ["_name", "_who", "_dy"];
    private _o = [_c, [1500, _dy] call AIC_T_at, _name, 200, 1, "MODULE"] call AIC_fnc_addObjective;
    _o set ["owner", _who];
    _o
}) params ["_take", "_lose", "_look", "_beat"];
_c set ["stance", "BALANCED"];
private _squad = [west, [0, 0] call AIC_T_at, 1] call AIC_T_squad;
private _man = leader _squad;
_man allowDamage false;
sleep 0.5;
private _fnc_last = { _c getOrDefault ["lastReport", createHashMap] };
// (long enough after the last message)
private _fnc_say = { (call _fnc_last) set ["time", time - AIC_REPORT_THROTTLE - 1]; [_c] call AIC_fnc_report };
private _fnc_rest = { (call _fnc_last) getOrDefault ["pending", []] };
private _fnc_at = { mapGridPosition (_this get "pos") };

[_id, !([_c] call AIC_fnc_report) && { "owners" in (call _fnc_last) }, "no player on his side: nothing is sent, he only keeps the state"] call AIC_T_check;
_squad setGroupOwner _owner;
private _t = time;
waitUntil { sleep 0.2; owner _man == _owner || { time - _t > 20 } };
[_man] remoteExec ["selectPlayer", _owner];
_t = time;
// (he is looked for in the list of players)
waitUntil { sleep 0.2; (isPlayer _man && { _man in allPlayers }) || { time - _t > 20 } };
[_id, isPlayer _man && { _man in allPlayers }, "setup: the client is this soldier now"] call AIC_T_check;

_c deleteAt "lastReport";
[_id, [_c] call AIC_fnc_report && { !(call _fnc_say) }, "he says that he has taken command, and then nothing as long as nothing is new"] call AIC_T_check;

_c set ["stance", "OFFENSIVE"];
_take set ["owner", west];
_lose set ["owner", east];
_look set ["reconTime", time];
_look set ["reconContacts", 2];
_beat set ["failedUntil", time + 600];
_beat set ["failReason", "losses"];
_c set ["convoyLost", [time, _lose get "id"]];
(call _fnc_last) set ["time", time];
[_id, !([_c] call AIC_fnc_report), "a lot has happened, but he has just spoken: not yet"] call AIC_T_check;
private _sent = call _fnc_say;
private _rest = call _fnc_rest;
[_id, _sent && { _rest isEqualTo ["We lost the convoy to RpLose", "Assault on RpBeat called off - losses are too high", "Recon of RpLook: 2 contacts"] },
    format ["then it is all there: three items go out (posture, a town taken, one lost), three wait (%1)", _rest]] call AIC_T_check;

_take set ["owner", sideUnknown];
_lose set ["owner", west];
_sent = call _fnc_say;
_rest = call _fnc_rest;
[_id, _sent && { _rest isEqualTo [format ["RpTake (%1) contested", _take call _fnc_at], format ["RpLose (%1) captured", _lose call _fnc_at]] }, format ["what waited goes first; one town is fought over, one retaken (%1)", _rest]] call AIC_T_check;

_c set ["stance", "BALANCED"];
_take set ["owner", west];
_sent = call _fnc_say;
_rest = call _fnc_rest;
[_id, _sent && { _rest isEqualTo [format ["RpTake (%1) held, the enemy is thrown out", _take call _fnc_at]] }, format ["it was his before: held, not captured (%1)", _rest]] call AIC_T_check;
[_id, call _fnc_say && { (call _fnc_rest) isEqualTo [] } && { !(call _fnc_say) }, "the last one goes out, and nothing is said twice"] call AIC_T_check;

(_c get "settings") set ["reportToPlayers", false];
_take set ["owner", east];
[_id, !(call _fnc_say), "switched off: silent"] call AIC_T_check;
(_c get "settings") set ["reportToPlayers", true];
[_id, call _fnc_say, "and on again: he says it"] call AIC_T_check;

[_hcUnit] remoteExec ["selectPlayer", _owner];
_t = time;
waitUntil { sleep 0.2; !isPlayer _man || { time - _t > 20 } };
[_id, !isPlayer _man, "the client is a headless client again"] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _squad);
[west] call AIC_fnc_removeCommander;
