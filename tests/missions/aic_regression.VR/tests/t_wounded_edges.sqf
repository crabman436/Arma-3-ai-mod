// wounded men and prisoners whom something came between: their squad leaves command, the driver of
// their truck is killed, their squad gets a new order, they were on the march; the nearest man is busy with mines
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WOUNDEDGE";
private _c = [west, [
    ["woundedCare", true], ["surrender", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["useArtillery", false], ["manageDynSim", false]
]] call AIC_T_cmd;
private _at = [1200, 0] call AIC_T_at;
private _released = [west, _at, 4] call AIC_T_squad;
private _squad = [west, _at getPos [200, 90], 6] call AIC_T_squad;
(["B_Truck_01_transport_F", _at getPos [60, 180]] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_entry = { params ["_u"]; private _l = _c getOrDefault ["wounded", []]; private _i = _l findIf { (_x get "unit") isEqualTo _u }; if (_i < 0) then { createHashMap } else { _l select _i } };
private _fnc_hit = {
    params ["_u"];
    _u setVariable ["AIC_fate", [time, true]];
    private _r = [_u, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
    // (nothing returned: the engine carries on with the hit that kills him)
    if (isNil "_r") then { _u setDamage 1 };
};

// --- a squad that is not commanded any more --------------------------------------------------
private _a = (units _released) select 1;
private _b = (units _released) select 2;
_released setVariable ["AIC_exclude", true, true];
// (one goes down in the moment between leaving command and the next look at the squads)
_gd deleteAt (hashValue _released);
[_a] call _fnc_hit;
sleep 1;
[_id, !alive _a || { count ([_a] call _fnc_entry) > 0 }, format ["nobody lies unconscious without anybody looking after him (%1)", lifeState _a]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_woundedCycle;
_released setVariable ["AIC_exclude", false, true];
[_c] call AIC_fnc_registerGroups;
_released setVariable ["AIC_exclude", true, true];
[_c] call AIC_fnc_registerGroups;
[_b] call _fnc_hit;
sleep 1;
[_id, !alive _b, format ["a squad out of command: a hit that kills does (%1)", lifeState _b]] call AIC_T_check;
_released setVariable ["AIC_exclude", false, true];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_woundedCycle;
private _d = (units _released) select { alive _x && { _x isNotEqualTo leader _released } };
if (_d isNotEqualTo []) then {
    [_d select 0] call _fnc_hit;
    sleep 1;
    [_id, lifeState (_d select 0) == "INCAPACITATED" && { count ([_d select 0] call _fnc_entry) > 0 }, "commanded again, its men are looked after again"] call AIC_T_check;
};

// --- wounded on the march --------------------------------------------------------------------
private _men = (units _squad) - [leader _squad];
private _m = _men select 0;
[_squad, true] call AIC_fnc_setMarch;
sleep 0.5;
private _off = !(_m checkAIFeature "AUTOCOMBAT");
[_m] call _fnc_hit;
sleep 1;
[_squad, false] call AIC_fnc_setMarch;
private _up = [_c, [_m] call _fnc_entry, 0] call AIC_fnc_manUp;
sleep 0.5;
[_id, _off && _up && { _m checkAIFeature "AUTOCOMBAT" }, format ["a man wounded on the march fights as usual once he is up (%1 before)", ["on", "off"] select _off]] call AIC_T_check;

// --- the man next to him takes up mines: another one helps ----------------------------------------
private _team = [west, _at getPos [600, 90], 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_woundedCycle;
(units _team) params ["", "_clears", "_hurt", "_covers"];
_hurt setPosATL (_at getPos [620, 90]);
_clears setPosATL (_at getPos [625, 90]);
_covers setPosATL (_at getPos [660, 90]);
private _tr = _gd get (hashValue _team);
{ _tr set _x } forEach [["task", "CLEAR"], ["clearMan", _clears]];
[_hurt] call _fnc_hit;
sleep 1;
_tr set ["lastHit", -1e6];
[_c] call AIC_fnc_woundedCycle;
private _who = (units _team) select { _x getVariable ["AIC_helping", false] };
[_id, _who isEqualTo [_covers], format ["the man who takes up mines, %1 m away, goes on with it, one %2 m away helps (%3 of the team went)", round (_clears distance2D _hurt), round (_covers distance2D _hurt), count _who]] call AIC_T_check;

// --- the driver of the truck with the wounded is killed -----------------------------------------
private _w = _men select 1;
[_w] call _fnc_hit;
sleep 1;
_w moveInCargo _truck;
private _e = [_w] call _fnc_entry;
{ _e set _x } forEach [["state", "ABOARD"], ["truck", _truck], ["since", time]];
{ deleteVehicle _x } forEach (units _tg);
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _t = time;
waitUntil { sleep 1; [_c] call AIC_fnc_woundedCycle; isNull objectParent _w || { time - _t > 15 } };
[_id, isNull objectParent _w && { alive _w } && { (_e get "state") in ["BLEED", "STABLE", "TREAT"] }, format ["a wounded man does not stay in a truck nobody drives (%1)", _e get "state"]] call AIC_T_check;

// prisoners neither
private _pow = createGroup [east, true];
_pow setVariable ["AIC_exclude", true, true];
private _p = _pow createUnit ["O_Soldier_F", _at getPos [70, 180], [], 0, "NONE"];
_p setVariable ["AIC_prisoner", true];
[_p, "surrender", true] call AIC_fnc_do;
sleep 1;
_p enableAI "MOVE";
_p moveInCargo _truck;
private _pe = createHashMapFromArray [["group", _pow], ["side", east], ["captor", west], ["pos", getPosATL _truck], ["since", time], ["state", "ABOARD"], ["truck", _truck]];
_c set ["prisoners", [_pe]];
_t = time;
waitUntil { sleep 1; [_c] call AIC_fnc_surrenderCycle; isNull objectParent _p || { time - _t > 15 } };
[_id, isNull objectParent _p && { (_pe get "state") == "WAIT" }, format ["nor does a prisoner (%1)", _pe get "state"]] call AIC_T_check;

// --- freed, a man is no loss of the next operation ------------------------------------------------
private _rescue = [east, _p getPos [12, 0], 2] call AIC_T_squad;
{ deleteVehicle _x } forEach (units _released);
sleep 1;
{ if ((_x distance2D _p) < 300 && { (side group _x) isEqualTo west }) then { _x setPosATL (_at getPos [900, 90]) } } forEach allUnits;
sleep 1;
[_c] call AIC_fnc_surrenderCycle;
[_id, (_pe get "state") == "FREE" && { !(_p getVariable ["AIC_prisoner", false]) }, format ["a freed prisoner does not count as one any more (%1)", _pe get "state"]] call AIC_T_check;
