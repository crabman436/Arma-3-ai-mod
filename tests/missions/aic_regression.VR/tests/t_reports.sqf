// late and rough reports (AIC_fnc_gatherIntel, setting "lateReports"): the commander hears of an
// enemy some time after a squad has seen him, roughly; never when the squad died first; at once
// from the squad at the HQ; old reports weigh less
#include "\z\aic\addons\main\script_component.hpp"

private _id = "REPORTS";
private _fnc_setup = {
    params ["_late", "_ats"];
    private _c = [west, [["lateReports", _late], ["jevEnabled", false], ["useHeadlessClients", false], ["manageGarrisons", false]]] call AIC_T_cmd;
    private _own = _ats apply { [west, _x call AIC_T_at, 4] call AIC_T_squad };
    private _foes = _ats apply { [east, (_x call AIC_T_at) vectorAdd [0, 400, 0], 6] call AIC_T_squad };
    { { _x disableAI "ALL"; _x allowDamage false; } forEach (units _x); } forEach (_own + _foes);
    sleep 0.5;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c, _own, _foes]
};
private _fnc_see = { params ["_own", "_foes"]; { private _f = _foes select _forEachIndex; private _o = _x; { _o reveal [_x, 4] } forEach (units _f); } forEach _own; };
private _fnc_knows = { params ["_c", "_g"]; (_c get "knownEnemies") findIf { (_x get "group") isEqualTo _g } };

// --- far from the HQ: later; the squad that dies first says nothing; at the HQ at once --------
([true, [[2500, 0], [-2500, 0], [100, 0]]] call _fnc_setup) params ["_c", "_own", "_foes"];
[_own, _foes] call _fnc_see;
sleep 1;
[_c] call AIC_fnc_gatherIntel;
[_id, ([_c, _foes select 0] call _fnc_knows) < 0 && { ([_c, _foes select 1] call _fnc_knows) < 0 }, "a sighting far from the HQ is not known at once"] call AIC_T_check;
[_id, ([_c, _foes select 2] call _fnc_knows) >= 0, "one by the squad at the HQ is"] call AIC_T_check;
{ _x allowDamage true; _x setDamage 1; } forEach (units (_own select 1));
private _t = time;
private _at = -1;
waitUntil {
    sleep 3;
    [_own, _foes] call _fnc_see;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_gatherIntel;
    if (_at < 0 && { ([_c, _foes select 0] call _fnc_knows) >= 0 }) then { _at = time - _t; };
    time - _t > (AIC_REPORT_MAX + 10)
};
[_id, _at >= (AIC_REPORT_MIN - 4) && { _at <= (AIC_REPORT_MAX + 4) }, format ["it reaches him after %1 s", round _at]] call AIC_T_check;
[_id, ([_c, _foes select 1] call _fnc_knows) < 0, "nobody hears what the squad saw that died first"] call AIC_T_check;
private _i = [_c, _foes select 0] call _fnc_knows;
if (_i >= 0) then {
    private _r = (_c get "knownEnemies") select _i;
    private _off = (_r get "pos") distance2D (_r get "seenPos");
    [_id, _off > 0 && { _off <= AIC_REPORT_OFF } && { (_r get "err") >= _off - 0.1 }, format ["the position is %1 m off", round _off]] call AIC_T_check;
    private _true = [_foes select 0] call AIC_fnc_groupPower;
    [_id, abs ((_r get "power") - _true) <= (_true * AIC_REPORT_ROUGH + 1), format ["strength %1, really %2", (_r get "power") toFixed 1, _true toFixed 1]] call AIC_T_check;
    // nobody sees them any more: the report fades
    private _was = _r get "powerSeen";
    (_own select 0) call { { deleteVehicle _x } forEach (units _this) };
    _r set ["lastSeen", time - 290];
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_gatherIntel;
    [_id, (_r get "power") < (_was * 0.55 max 1.01), format ["an old report weighs %1 of %2", (_r get "power") toFixed 1, _was toFixed 1]] call AIC_T_check;
};
{ { deleteVehicle _x } forEach (units _x) } forEach (_own + _foes);
[west] call AIC_fnc_removeCommander;
sleep 1;

// --- off: at once and exact -----------------------------------------------------------------------
([false, [[2500, 1500]]] call _fnc_setup) params ["_c2", "_own2", "_foes2"];
[_own2, _foes2] call _fnc_see;
sleep 1;
[_c2] call AIC_fnc_gatherIntel;
private _j = [_c2, _foes2 select 0] call _fnc_knows;
[_id, _j >= 0 && { (((_c2 get "knownEnemies") select _j) get "pos") distance2D (((_c2 get "knownEnemies") select _j) get "seenPos") < 0.1 }, "setting off: known at once, where it was seen"] call AIC_T_check;
