// where players can come back into the battle (AIC_fnc_respawnCycle). No player on the test
// server: only the list of the game's own respawn menu is looked at
private _id = "PRESPAWN";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _town = [_c, [1500, 0] call AIC_T_at, "PrTown", 200, 1, "MODULE"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _hq = [_c, "BASE_HQ"] call AIC_fnc_getObjective;
private _before = count ([west] call BIS_fnc_getRespawnPositions);
private _fnc_near = { params ["_obj"]; private _p = _obj get "pos"; (([west] call BIS_fnc_getRespawnPositions) findIf { _x isEqualType [] && { (_x distance2D _p) < 100 } }) >= 0 };

[_id, ([_c] call AIC_fnc_respawnCycle) == 0 && { count ([west] call BIS_fnc_getRespawnPositions) == _before }, "off, as it comes: none"] call AIC_T_check;
[_c, "playerRespawn", 1] call AIC_fnc_setSetting;
private _n = [_c] call AIC_fnc_respawnCycle;
[_id, _n >= 1 && { [_hq] call _fnc_near } && { !([_town] call _fnc_near) }, format ["1: the base, not the town (%1)", _n]] call AIC_T_check;
[_c, "playerRespawn", 2] call AIC_fnc_setSetting;
private _m = [_c] call AIC_fnc_respawnCycle;
[_id, _m == _n + 1 && { [_town] call _fnc_near } && { ([_c] call AIC_fnc_respawnCycle) == _m } && { count ([west] call BIS_fnc_getRespawnPositions) == _before + _m }, format ["2: the town too, and each only once (%1)", _m]] call AIC_T_check;
_town set ["owner", sideUnknown];
[_c] call AIC_fnc_respawnCycle;
[_id, !([_town] call _fnc_near) && { [_hq] call _fnc_near }, "the town is fought over: not there any more"] call AIC_T_check;
[west] call AIC_fnc_removeCommander;
[_id, count ([west] call BIS_fnc_getRespawnPositions) == _before, "the commander is gone: so are his places"] call AIC_T_check;
AIC_ns set ["notes", _keptNotes];
