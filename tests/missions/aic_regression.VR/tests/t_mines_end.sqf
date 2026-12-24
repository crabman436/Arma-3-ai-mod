// the engineer of an ambush lays its mines one after the other (AIC_fnc_layMines), a minute or more. When his
// squad gets another order, leaves command (AIC_fnc_letGo) or opens fire (AIC_fnc_ambushWatch) he stops: he
// was seen to go on alone and to stay behind at the last mine
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MINES_END";
private _c = [west, [
    ["jevEnabled", false], ["useTransport", false], ["useAir", false], ["useHeadlessClients", false], ["useMorale", false],
    ["orderDelay", 0], ["cacheDistance", 0], ["manageGarrisons", false], ["manageDynSim", false]
]] call AIC_T_cmd;
private _place = [_c, [1500, 0] call AIC_T_at, "MinesPlace", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_place set ["owner", west];
private _objId = _place get "id";

// three squads of an ambush, each 40 m from its road and far from the others: one gets an order, one leaves command,
// one opens fire
private _all = [-600, 0, 600] apply {
    private _at = [0, _x] call AIC_T_at;
    private _g = [west, _at, 5] call AIC_T_squad;
    [_g, (units _g) select 3, _at getPos [40, 0], _at]
};
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { (_c get "groupData") getOrDefault [hashValue _this, createHashMap] };
{
    _x params ["_g", "_man", "_road", "_at"];
    (_g call _fnc_rec) set ["task", "AMBUSH"];
    { _x setVariable ["AIC_ambushPos", _at getPos [3 * _forEachIndex, 90]] } forEach units _g;
    [_c, _objId, _road, 90, _man] spawn AIC_fnc_layMines;
} forEach _all;
private _fnc_mines = {
    params ["_road"];
    private _f = ((_c getOrDefault ["minefields", []]) select { ((_x get "pos") distance2D _road) < 5 }) param [0, createHashMap];
    count (_f getOrDefault ["mines", []])
};
private _t0 = time;
waitUntil { sleep 0.5; (_all findIf { [_x select 2] call _fnc_mines < 1 }) < 0 || { time - _t0 > 90 } };
private _first = _all apply { [_x select 2] call _fnc_mines };
[_id, (_first findIf { _x < 1 || { _x >= AIC_MINES } }) < 0 && { (_all findIf { !((_x select 1) getVariable ["AIC_laying", false]) }) < 0 }, format ["setup: each lays his mines (%1 after %2 s)", _first, round (time - _t0)]] call AIC_T_check;

(_all select 0) params ["_g1", "_m1"];
(_all select 1) params ["_g2", "_m2"];
(_all select 2) params ["_g3", "_m3", "_road3", "_at3"];
[_c, _g1, "DEFEND", [-900, -600] call AIC_T_at, "", true] call AIC_fnc_issueOrder;
[_g2 call _fnc_rec, _g2] call AIC_fnc_letGo;
_m3 setVariable ["AIC_laying", nil];
sleep 75;
private _last = _all apply { [_x select 2] call _fnc_mines };
[_id, _last isEqualTo _first, format ["no more mines after that (%1, before %2)", _last, _first]] call AIC_T_check;
[_id, (_all findIf { (_x select 1) getVariable ["AIC_laying", false] }) < 0, "none of them is taken for a man who lays mines any more"] call AIC_T_check;
private _fnc_gap = { params ["_g", "_m"]; round (_m distance2D leader _g) };
private _gone = round ((leader _g1) distance2D ((_all select 0) select 3));
[_id, alive _m1 && { _gone > 60 } && { ([_g1, _m1] call _fnc_gap) < 50 }, format ["with another order he goes with his squad (it is %1 m away, he %2 m from its leader)", _gone, [_g1, _m1] call _fnc_gap]] call AIC_T_check;
[_id, alive _m2 && { ([_g2, _m2] call _fnc_gap) < 30 }, format ["let go he comes back to his leader (%1 m)", [_g2, _m2] call _fnc_gap]] call AIC_T_check;
private _to = _at3 getPos [9, 90];
[_id, alive _m3 && { (_m3 distance2D _to) < 6 }, format ["in a fight he goes to his place in the ambush (%1 m from it, %2 m from the road)", round (_m3 distance2D _to), round (_m3 distance2D _road3)]] call AIC_T_check;

// a commander that is switched off opens no road any more: its mines go with it, and come back with it
private _own = ((_c get "minefields") apply { count (_x get "mines") });
private _lie = { count (allMines select { mineActive _x }) };
private _before = call _lie;
_c set ["enabled", false];
sleep 4;
private _off = call _lie;
_c set ["enabled", true];
[_c] call AIC_fnc_ambushCycle;
sleep 4;
private _on = call _lie;
[_id, _before >= 3 && { _off == 0 } && { _on == _before }, format ["switched off the commander takes up its mines, switched on again it lays them (%1 lay there, %2, %3; fields %4)", _before, _off, _on, _own]] call AIC_T_check;
_c set ["minefields", []];
{ deleteVehicle _x } forEach allMines;
