// where the headquarters is without a base marker: at the module "Base / staging area" where most
// of his groups stand (setting "hqAtBase"), else in the middle of all his groups
private _id = "HQBASE";
private _logics = createGroup [sideLogic, true];
private _fnc_base = {
    params ["_at", "_isBase"];
    private _l = _logics createUnit ["AIC_ModuleObjective", _at call AIC_T_at, [], 0, "CAN_COLLIDE"];
    { _l setVariable _x; } forEach [["Name", ""], ["Radius", 200], ["Priority", 1], ["Garrison", 0], ["IsBase", _isBase]];
    _l
};
private _bases = [[[2000, 0], true], [[-2000, 0], true], [[0, 1000], false]] apply { _x call _fnc_base };
private _groups = [[2000, 40], [2040, 0], [-2000, 40], [0, 1000], [0, 1040], [40, 1000]] apply { [west, _x call AIC_T_at, 3] call AIC_T_squad };
sleep 0.5;
private _hadMarker = (allMapMarkers findIf { ((toLowerANSI _x) find "aic_base_west") == 0 }) >= 0;
[_id, !_hadMarker, "no base marker on the map"] call AIC_T_check;
private _fnc_hq = {
    params ["_more"];
    private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["loopInterval", 600]] + _more] call AIC_fnc_createCommander;
    terminate (_c getOrDefault ["loopHandle", scriptNull]);
    private _hq = +(_c get "hq");
    private _n = { (_x getOrDefault ["id", ""]) isEqualTo "BASE_HQ" } count (_c get "objectives");
    [west] call AIC_fnc_removeCommander;
    [_hq, _n]
};
([[]] call _fnc_hq) params ["_hq", "_n"];
[_id, (_hq distance2D ([2000, 0] call AIC_T_at)) < 5 && { _n == 1 }, format ["the base with two groups, not the one with one, nor the town with three: %1, %2 headquarters", _hq apply { round _x }, _n]] call AIC_T_check;
private _foes = [[2010, 60], [2060, 10], [1960, 0]] apply { [east, _x call AIC_T_at, 2] call AIC_T_squad };
{ { _x disableAI "ALL"; } forEach (units _x); } forEach (_foes + _groups);
sleep 0.5;
([[]] call _fnc_hq) params ["_hq"];
[_id, (_hq distance2D ([-2000, 0] call AIC_T_at)) < 5, format ["more enemy groups than his at the first base: the other one (%1)", _hq apply { round _x }]] call AIC_T_check;
([[["hqAtBase", false]]] call _fnc_hq) params ["_hq"];
private _mid = [0, 0, 0];
{ _mid = _mid vectorAdd (getPosATL leader _x); } forEach _groups;
_mid = _mid vectorMultiply (1 / count _groups);
[_id, (_hq distance2D _mid) < 20, format ["switched off: the middle of all groups, as before (%1)", _hq apply { round _x }]] call AIC_T_check;
{ { deleteVehicle _x; } forEach (units _x); } forEach (_groups + _foes);
{ deleteVehicle _x; } forEach _bases;
