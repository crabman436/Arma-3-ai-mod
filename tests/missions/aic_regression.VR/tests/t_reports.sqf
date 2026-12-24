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
// (each of the two reports has its time, AIC_REPORT_MIN to AIC_REPORT_MAX s from now: checked, then
// both are due in 6 s)
private _fnc_owed = { params ["_c", "_g", "_foe"]; (((_c get "groupData") getOrDefault [hashValue _g, createHashMap]) getOrDefault ["reports", createHashMap]) getOrDefault [hashValue _foe, []] };
private _owed = [0, 1] apply { [_c, _own select _x, _foes select _x] call _fnc_owed };
private _delays = _owed apply { (_x param [1, -1e6]) - time };
[_id, (_delays findIf { _x < AIC_REPORT_MIN - 1 || { _x > AIC_REPORT_MAX + 1 } }) < 0, format ["the reports are on their way for %1 s", _delays apply { round _x }]] call AIC_T_check;
{ if (count _x > 1) then { _x set [1, time + 6] } } forEach _owed;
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
    time - _t > 14
};
[_id, _at >= 5.5, format ["it reaches him after %1 s", round _at]] call AIC_T_check;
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

// --- a scout whose own report is still on its way ----------------------------------------------------
// shot at: his look proves nothing (not "nobody there"); left in peace: he stays until the report is in
{ { deleteVehicle _x } forEach (units _x) } forEach (_own2 + _foes2);
[west] call AIC_fnc_removeCommander;
sleep 1;
// (his arrival lies AIC_RECON_DWELL s back, and a time below 0 would mean that he is not there yet: the
// same function with a stay of 15 s; without it the test waits as long as he does)
private _dwell = 15;
private _fnc_orders = ["\z\aic\addons\main\functions\orders\fn_monitorOrders.sqf", format ["(time - _arrive) >= %1", AIC_RECON_DWELL], format ["(time - _arrive) >= %1", _dwell]] call AIC_T_quickFnc;
if (_fnc_orders isEqualTo {}) then { _fnc_orders = AIC_fnc_monitorOrders; _dwell = AIC_RECON_DWELL };
diag_log text format ["AIC_TEST|%1|INFO|a scout stays %2 s", _id, _dwell];
waitUntil { sleep 1; time > _dwell + 10 };
([true, [[2500, 0], [-2500, 0]]] call _fnc_setup) params ["_c3", "_own3", "_foes3"];
private _gd3 = _c3 get "groupData";
private _jobs = [0, 1] apply {
    private _obj = [_c3, getPosATL leader (_foes3 select _x), format ["Scouted%1", _x], 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _obj set ["owner", east];
    private _rec = _gd3 get hashValue (_own3 select _x);
    private _spot = getPosATL leader (_own3 select _x);
    { _rec set _x } forEach [
        ["task", "RECON"], ["objective", _obj get "id"], ["taskPos", _obj get "pos"], ["taskTime", time], ["reconPos", _spot], ["reconStart", time - 1],
        ["reconArrive", [time, time - _dwell - 5] select _x], ["lastPos", _spot], ["lastMoveTime", time], ["lastHit", -1e6]
    ];
    [_obj, _rec]
};
(_jobs select 0) params ["_hotObj", "_hotRec"];
(_jobs select 1) params ["_calmObj", "_calmRec"];
[_own3, _foes3] call _fnc_see;
sleep 1;
[_c3] call AIC_fnc_gatherIntel;
_hotRec set ["lastHit", time];
// (his report is due in 8 s)
private _late = [_c3, _own3 select 1, _foes3 select 1] call _fnc_owed;
if (count _late > 1) then { _late set [1, time + 8] };
[_c3] call _fnc_orders;
[_id, (_hotRec get "task") != "RECON" && { (_hotObj getOrDefault ["reconContacts", 99]) == -1 } && { "reconTime" in _hotObj },
    format ["a scout shot at before his report is in: nothing certain (reconContacts %1)", _hotObj getOrDefault ["reconContacts", "none"]]] call AIC_T_check;
private _stays = (_calmRec get "task") == "RECON";
private _t3 = time;
waitUntil {
    sleep 3;
    [_own3, _foes3] call _fnc_see;
    [_c3] call AIC_fnc_gatherIntel;
    [_c3] call _fnc_orders;
    (_calmRec get "task") != "RECON" || { time - _t3 > (AIC_REPORT_MAX + 15) }
};
[_id, _stays && { (_calmRec get "task") != "RECON" } && { (_calmObj getOrDefault ["reconContacts", 0]) >= 1 },
    format ["one whose time is up waits for his report (%1 s): %2 contacts", round (time - _t3), _calmObj getOrDefault ["reconContacts", 0]]] call AIC_T_check;
