// F16 (runner HC=N): a group handed to a headless client in the middle of a
// long move is back on the march there; a new order in between is respected
private _id = "F16";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};

private _g = [west, [0, -1500] call AIC_T_at, 6] call AIC_T_squad;
private _g2 = [west, [300, -1500] call AIC_T_at, 6] call AIC_T_squad;
private _c = [west, [["orderDelay", 0]]] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
private _dest = [0, 1500] call AIC_T_at;
{ [_c, _x, "REINFORCE", _dest, ""] call AIC_fnc_issueOrder; } forEach [_g, _g2];
[_id, (_g getVariable ["AIC_marching", false]) && { _g2 getVariable ["AIC_marching", false] }, "setup: both squads march"] call AIC_T_check;
private _moved = [_c] call AIC_fnc_hcBalance;
private _t = time;
waitUntil { sleep 0.5; (!local _g && { !local _g2 }) || { time - _t > 30 } };
[_id, !local _g && { !local _g2 }, format ["both handed over (%1)", _moved]] call AIC_T_check;
if (local _g || { local _g2 }) exitWith {};
// the second one goes idle before the next cycle: it stays off the march
[_g2, false] call AIC_fnc_setMarch;
[_c] call AIC_fnc_hcBalance;
[_id, (_g getVariable ["AIC_marching", false]) isEqualTo true, "the next cycle puts the first squad back on the march"] call AIC_T_check;
[_id, !(_g2 getVariable ["AIC_marching", false]), "the one taken off it meanwhile stays off"] call AIC_T_check;
// on the client itself: AUTOCOMBAT is off for its men (asked there, answered by a public variable)
AIC_T_hcAuto = nil;
sleep 2;
[[_g], {
    params ["_grp"];
    AIC_T_hcAuto = (units _grp) apply { [local _x, _x checkAIFeature "AUTOCOMBAT"] };
    publicVariableServer "AIC_T_hcAuto";
}] remoteExec ["call", groupOwner _g];
_t = time;
waitUntil { sleep 0.5; !isNil "AIC_T_hcAuto" || { time - _t > 20 } };
private _auto = if (isNil "AIC_T_hcAuto") then { [] } else { AIC_T_hcAuto };
[_id, _auto isNotEqualTo [] && { (_auto findIf { _x isNotEqualTo [true, false] }) < 0 }, format ["automatic combat mode is off on the client ([local, AUTOCOMBAT]: %1)", _auto]] call AIC_T_check;
AIC_T_hcAuto = nil;

// F10: released there (AIC_exclude), its men get automatic combat back from
// their owner, and no order follows
_g setVariable ["AIC_exclude", true];
private _wps = count waypoints _g;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_monitorOrders;
[_c] call AIC_fnc_hcBalance;
sleep 2;
[[_g], {
    params ["_grp"];
    AIC_T_hcAuto = (units _grp) apply { [local _x, _x checkAIFeature "AUTOCOMBAT"] };
    publicVariableServer "AIC_T_hcAuto";
}] remoteExec ["call", groupOwner _g];
_t = time;
waitUntil { sleep 0.5; !isNil "AIC_T_hcAuto" || { time - _t > 20 } };
_auto = if (isNil "AIC_T_hcAuto") then { [] } else { AIC_T_hcAuto };
[_id, !((hashValue _g) in (_c get "groupData")) && { !(_g getVariable ["AIC_marching", false]) } && { _auto isNotEqualTo [] } && { (_auto findIf { _x isNotEqualTo [true, true] }) < 0 },
    format ["F10: released on the client it is off the march there ([local, AUTOCOMBAT]: %1)", _auto]] call AIC_T_check;
[_id, count waypoints _g <= _wps, "F10: and gets no more orders"] call AIC_T_check;
AIC_T_hcAuto = nil;
