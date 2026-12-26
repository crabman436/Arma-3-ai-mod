// situation "play_start" (tests/situations): the small battle of aic_play.Stratis before the first cycle, three
// squads a side (F35). With "garrisonsFitArmy" off every place wants its full garrison and nobody goes anywhere;
// with it on both generals send somebody at a place in their first cycle
call compile preprocessFileLineNumbers "situation.sqf";
private _id = "SITSTART";
// per side: the groups sent to a place (to attack it or to look at it)
private _fnc_goers = {
    params ["_rows"];
    ["WEST", "EAST"] apply { private _s = _x; _rows select { (_x select 0) isEqualTo _s && { (_x select 3) in ["ATTACK", "RECON"] } } }
};
private _fnc_run = {
    params ["_fit"];
    private _sit = ["play_start"] call AIC_T_sitBuild;
    if (count _sit == 0) exitWith { [] };
    private _rows = [_sit, 1, [["garrisonsFitArmy", _fit]]] call AIC_T_sitPlan;
    diag_log text format ["AIC_TEST|%1|RESULT|fit %2|%3", _id, _fit, [_rows] call AIC_T_sitText];
    _rows
};
private _off = [false] call _fnc_run;
if (_off isEqualTo []) exitWith { [_id, false, "setup: the situation play_start is built"] call AIC_T_check };
private _offGo = [_off] call _fnc_goers;
[_id, (_offGo findIf { _x isNotEqualTo [] }) < 0, format ["setting off: nobody is sent to any place (%1)", _offGo apply { count _x }]] call AIC_T_check;
call AIC_T_cleanup;
private _onGo = [[true] call _fnc_run] call _fnc_goers;
[_id, (_onGo findIf { _x isEqualTo [] }) < 0, format ["setting on: both sides send somebody (west %1, east %2)", count (_onGo select 0), count (_onGo select 1)]] call AIC_T_check;
