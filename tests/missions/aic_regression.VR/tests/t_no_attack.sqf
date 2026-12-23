// a commander who attacks nothing: the mission maker is told why (AIC_fnc_checkAttack)
private _id = "NOATTACK";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
private _fnc_ask = { AIC_ns set ["notes", []]; private _r = [_this] call AIC_fnc_checkAttack; [_r, +(AIC_ns get "notes")] };
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["manageGarrisons", false], ["useRecon", false], ["aggression", 0.5]]] call AIC_T_cmd;
private _squad = [west, [0, 0] call AIC_T_at, 3] call AIC_T_squad;
sleep 0.5;
(_c call _fnc_ask) params ["_r", "_notes"];
[_id, _r isEqualTo "" && { _notes isEqualTo [] }, "no place of the enemy: nothing is said"] call AIC_T_check;

// three men and a place with a squad in it
private _o = [_c, [1500, 0] call AIC_T_at, "NaTown", 200, 3, "MARKER"] call AIC_fnc_addObjective;
private _foes = [east, [1500, 0] call AIC_T_at, 8] call AIC_T_squad;
_o set ["owner", east];
[_c] call AIC_fnc_commanderCycle;
private _weak = _c getOrDefault ["tooWeak", []];
private _stance = _c get "stance";
[_id, ((_c get "plan") findIf { (_x get "task") isEqualTo "ATTACK" && { (_x get "objective") isNotEqualTo "" } }) < 0, format ["setup: three men do not attack it (%1, %2)", _stance, _weak]] call AIC_T_check;

// each of the two reasons, with numbers of our own
_c set ["stance", "BALANCED"];
_c set ["tooWeak", [9.6, "NaTown", 2.4, 12]];
(_c call _fnc_ask) params ["_r2", "_n2"];
[_id, _r2 isEqualTo "WEAK" && { count _n2 == 1 } && { (["NaTown", "about 12", "spare 2", "more troops"] findIf { ((_n2 select 0) find _x) < 0 }) < 0 } && { ((_n2 select 0) find "garrisons") < 0 }, format ["too weak: the place and the numbers (%1)", _n2]] call AIC_T_check;
[_c, "manageGarrisons", true] call AIC_fnc_setSetting;
(_c call _fnc_ask) params ["_r3", "_n3"];
[_id, _r3 isEqualTo "WEAK" && { ((_n3 param [0, ""]) find "Manage garrisons") >= 0 }, "with garrisons: that they hold men back is said too"] call AIC_T_check;
_c set ["stance", "DEFENSIVE"];
(_c call _fnc_ask) params ["_r4", "_n4"];
[_id, _r4 isEqualTo "STANCE" && { count _n4 == 1 } && { ((_n4 select 0) find "defensive") >= 0 }, format ["on the defensive: %1", _n4]] call AIC_T_check;
_c set ["advice", createHashMapFromArray [["posture", createHashMapFromArray [["value", "defensive"], ["confidence", 1]]]]];
(_c call _fnc_ask) params ["_rJ", "_nJ"];
[_id, _rJ isEqualTo "STANCE" && { ((_nJ param [0, ""]) find "Jev") >= 0 } && { ((_nJ param [0, ""]) find "would be enough") < 0 }, "with the staff officer's advice: no number for the aggression"] call AIC_T_check;
_c set ["advice", createHashMap];
_c set ["stance", "BALANCED"];
_c deleteAt "tooWeak";
(_c call _fnc_ask) params ["_r5", "_n5"];
[_id, _r5 isEqualTo "" && { _n5 isEqualTo [] }, "neither of the two: nothing is said"] call AIC_T_check;
_c set ["stance", "DEFENSIVE"];
[_c, "defendOnly", true] call AIC_fnc_setSetting;
(_c call _fnc_ask) params ["_r6", "_n6"];
[_id, _r6 isEqualTo "" && { _n6 isEqualTo [] }, "defence only: he does what he is told to"] call AIC_T_check;

AIC_ns set ["notes", _keptNotes];
{ deleteVehicle _x; } forEach ((units _squad) + (units _foes));
[west] call AIC_fnc_removeCommander;
