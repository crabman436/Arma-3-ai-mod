// a squad leader asks the commander's guns for fire (AIC_fnc_playerFire). No player on the test
// server: the leader of an AI squad stands in for him
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PFIRE";
(["B_Mortar_01_F", [0, -1000] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
(["B_Mortar_01_F", [20, -1000] call AIC_T_at] call AIC_T_veh) params ["_mortar2", "_mortarG2"]; // (as far from _to as the first)
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useArtillery", true], ["gunsMove", false], ["playerFire", 180]]] call AIC_T_cmd;
private _squad = [west, [0, 300] call AIC_T_at, 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _lead = leader _squad;
private _to = [10, 900] call AIC_T_at;
private _fnc_free = { { _x setVariable ["AIC_gunBusy", -1]; } forEach [_mortar, _mortar2]; { _x setVariable ["AIC_gunsMoving", nil]; } forEach [_mortarG, _mortarG2]; _squad setVariable ["AIC_fireNext", nil]; };

private _cfg = configFile >> "CfgCommunicationMenu";
[_id, (["AIC_FireHE", "AIC_FireSmoke"] findIf { !isClass (_cfg >> _x) || { getText (_cfg >> _x >> "enable") isNotEqualTo "cursorOnGround" } || { !fileExists getText (_cfg >> _x >> "icon") } || { !fileExists getText (_cfg >> _x >> "cursor") } }) < 0, "both menu entries are there, with their pictures"] call AIC_T_check;
private _why = [(units _squad) select 1, _to, "HE"] call AIC_fnc_playerFire;
[_id, _why isNotEqualTo "", format ["not the leader: %1", _why]] call AIC_T_check;
_why = [_lead, [0, 300 + AIC_PLAYER_FIRE_RANGE + 200] call AIC_T_at, "HE"] call AIC_fnc_playerFire;
[_id, "far" in _why, format ["too far from the squad: %1", _why]] call AIC_T_check;
_why = [_lead, [0, 360] call AIC_T_at, "HE"] call AIC_fnc_playerFire;
[_id, "own men" in _why && { isNil { _squad getVariable "AIC_fireNext" } }, format ["on his own squad: %1, and that costs no turn", _why]] call AIC_T_check;
private _before = count (_c getOrDefault ["heLog", []]);
_why = [_lead, _to, "HE"] call AIC_fnc_playerFire;
[_id, _why isEqualTo "" && { count (_c getOrDefault ["heLog", []]) == _before + 1 }, format ["the mortar fires, and it counts among his rounds (%1)", _why]] call AIC_T_check;
_why = [_lead, _to, "HE"] call AIC_fnc_playerFire;
[_id, "wait" in _why, format ["at once again: %1", _why]] call AIC_T_check;
_squad setVariable ["AIC_fireNext", nil];
_why = [_lead, _to, "HE"] call AIC_fnc_playerFire;
[_id, _why isEqualTo "", format ["the first mortar still fires: the second one does it (%1)", _why]] call AIC_T_check;
_squad setVariable ["AIC_fireNext", nil];
_why = [_lead, _to, "HE"] call AIC_fnc_playerFire;
[_id, "no gun" in _why, format ["both still fire: %1", _why]] call AIC_T_check;
call _fnc_free;
_why = [_lead, _to, "SMOKE"] call AIC_fnc_playerFire;
[_id, _why isEqualTo "", format ["smoke (%1)", _why]] call AIC_T_check;
call _fnc_free;
[_c, "playerFire", 0] call AIC_fnc_setSetting;
_why = [_lead, _to, "HE"] call AIC_fnc_playerFire;
[_id, "nobody" in _why, format ["switched off: %1", _why]] call AIC_T_check;
[_id, allPlayers isNotEqualTo [] || { ([_c] call AIC_fnc_playerMenuCycle) isEqualTo [] }, "no player: nobody gets the menu"] call AIC_T_check;
// who is told, with made-up connections 901 and 902 and two units
private _other = (units _squad) select 1;
private _fnc_told = { params ["_owner", "_unit", "_can"]; [_c, false, [[_owner, _unit, [[], ["AIC_FireHE"]] select _can]]] call AIC_fnc_playerMenuCycle };
private _told = [[901, _lead, false], [901, _lead, true], [901, _lead, true], [901, _other, true], [902, _other, true], [901, _other, false]] apply { _x call _fnc_told };
[_id, _told isEqualTo [[], [[901, ["AIC_FireHE"]]], [], [[901, ["AIC_FireHE"]]], [[902, ["AIC_FireHE"]]], [[901, []]]], format ["told once, again for a new unit and for a new connection, and when it ends: %1", _told]] call AIC_T_check;
{ (AIC_ns get "playerMenus") deleteAt _x; } forEach [901, 902];
{ deleteVehicle _x; } forEach ((units _squad) + (units _mortarG) + (units _mortarG2) + [_mortar, _mortar2]);
[west] call AIC_fnc_removeCommander;
