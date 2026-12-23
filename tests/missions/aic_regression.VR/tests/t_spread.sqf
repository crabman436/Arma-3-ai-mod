// squads that bunch up spread out (AIC_fnc_spreadCycle, setting "spreadGroups")
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SPREAD";
private _c = [west, [["manageDynSim", false], ["useTransport", false], ["spreadGroups", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _crowd = [[0, 0], [25, 0], [0, 25]] apply { [west, _x call AIC_T_at, 4] call AIC_T_squad };
private _alone = [west, [1200, 0] call AIC_T_at, 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _recs = _crowd apply { _gd getOrDefault [hashValue _x, createHashMap] };
[_id, (_recs findIf { (_x getOrDefault ["type", ""]) isNotEqualTo "INF" || { !((_x getOrDefault ["task", ""]) in ["", "IDLE"]) } }) < 0, format ["setup: three squads in one place, nothing to do (%1)", _recs apply { [_x getOrDefault ["type", ""], _x getOrDefault ["task", ""]] }]] call AIC_T_check;
private _fnc_gaps = {
    private _p = _crowd apply { getPosATL leader _x };
    [(_p select 0) distance2D (_p select 1), (_p select 0) distance2D (_p select 2), (_p select 1) distance2D (_p select 2)]
};
private _n = [_c] call AIC_fnc_spreadCycle;
[_id, _n == 0, format ["with the setting off nobody is moved (%1)", _n]] call AIC_T_check;
_set set ["spreadGroups", true];
(_recs select 2) set ["overwatch", true];
_n = [_c] call AIC_fnc_spreadCycle;
[_id, _n == 0, format ["two squads and one on overwatch are no crowd (%1)", _n]] call AIC_T_check;
(_recs select 2) deleteAt "overwatch";
private _before = selectMin (call _fnc_gaps);
_n = [_c] call AIC_fnc_spreadCycle;
private _sent = { "lastSpread" in _x } count _recs;
[_id, _n == 2 && { _sent == 2 } && { !("lastSpread" in (_gd get hashValue _alone)) }, format ["three are: one stays, two go, the squad far away does not (%1 sent)", _n]] call AIC_T_check;
_n = [_c] call AIC_fnc_spreadCycle;
[_id, _n == 0, format ["they are not sent again at once (%1)", _n]] call AIC_T_check;
private _t = time;
waitUntil { sleep 1; selectMin (call _fnc_gaps) > AIC_CROWD_RADIUS || { time - _t > 120 } };
[_id, selectMin (call _fnc_gaps) > AIC_CROWD_RADIUS, format ["after %1 s they are %2 m apart (%3 m before)", round (time - _t), (call _fnc_gaps) apply { round _x }, round _before]] call AIC_T_check;
