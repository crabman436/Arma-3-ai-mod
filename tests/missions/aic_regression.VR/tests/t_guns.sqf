// guns that move (AIC_fnc_moveGuns, AIC_fnc_counterBattery): a mortar and a self-propelled gun
// change position once their rounds are away and can fire again from there; the enemy's guns
// locate the place they fired from and shell it
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GUNS";
(["B_Mortar_01_F", [0, -1000] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
(["B_MBT_01_arty_F", [1200, -1200] call AIC_T_at] call AIC_T_veh) params ["_spg", "_spgG"];
(["O_Mortar_01_F", [0, 1200] call AIC_T_at] call AIC_T_veh) params ["_theirs", "_theirsG"];
sleep 1;
private _set = [["gunsMove", true], ["useArtillery", true], ["jevEnabled", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false]];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach [_c, _e];
private _gd = _c get "groupData";
private _rec = _gd get hashValue _mortarG;
[_id, (_rec get "type") isEqualTo "ARTY" && { ((_gd get hashValue _spgG) get "type") isEqualTo "ARTY" }, "setup: a mortar and a self-propelled gun"] call AIC_T_check;

private _from = getPosATL _mortar;
private _spgFrom = getPosATL _spg;
private _rounds = [_mortar] call AIC_fnc_gunRounds;
private _t0 = time;
private _ok = [_c, _mortarG, [300, 1000] call AIC_T_at, 3] call AIC_fnc_fireMission;
private _ok2 = [_c, _spgG, [600, 1800] call AIC_T_at, 2] call AIC_fnc_fireMission;
[_id, _ok && _ok2 && { count (_e getOrDefault ["gunReports", []]) == 2 }, format ["both fire, the enemy hears two batteries (%1)", count (_e getOrDefault ["gunReports", []])]] call AIC_T_check;
[_id, !([_e] call AIC_fnc_counterBattery), "he has not located them yet"] call AIC_T_check;

// the mortar on its way: carried, still a gun crew for the planner
private _down = false;
private _type = "";
private _carried = [];
waitUntil {
    sleep 1;
    if (isObjectHidden _mortar && { !_down }) then {
        _down = true;
        [_c] call AIC_fnc_updateGroups;
        _type = _rec get "type";
        _carried = +(_mortarG getVariable ["AIC_gunsCarried", []]);
    };
    time - _t0 > 240 || { _down && { !(_mortarG getVariable ["AIC_gunsMoving", false]) } }
};
private _took = round (time - _t0);
private _moved = _mortar distance2D _from;
[_id, _carried isEqualTo [_mortar] && { isNil { _mortarG getVariable "AIC_gunsCarried" } }, format ["an assault can tell that it is being carried, and no longer once it stands (%1)", _carried]] call AIC_T_check;
[_id, _down && { _type isEqualTo "ARTY" }, format ["it is taken down after the last round, the crew stays a gun crew (%1)", _type]] call AIC_T_check;
[_id, _moved > 70 && { !isObjectHidden _mortar } && { simulationEnabled _mortar } && { (gunner _mortar) in units _mortarG },
    format ["and stands %1 m further on after %2 s, its gunner at it (%3)", round _moved, _took, gunner _mortar]] call AIC_T_check;
[_id, ([_mortar] call AIC_fnc_gunRounds) == _rounds - 3 && { backpack (gunner _mortar) isEqualTo "" }, format ["with the rounds it had left (%1 of %2)", [_mortar] call AIC_fnc_gunRounds, _rounds]] call AIC_T_check;
[_id, [_c, _mortarG, [300, 1000] call AIC_T_at, 1] call AIC_fnc_fireMission, "it can fire from there"] call AIC_T_check;

waitUntil { sleep 1; time - _t0 > 240 || { !(_spgG getVariable ["AIC_gunsMoving", false]) } };
[_id, (_spg distance2D _spgFrom) > 250 && { !(_spgG getVariable ["AIC_gunsMoving", false]) } && { ([_spgG, true, "HE"] call AIC_fnc_artyGuns) isNotEqualTo [] },
    format ["the vehicle drove %1 m in %2 s and is ready", round (_spg distance2D _spgFrom), round (time - _t0)]] call AIC_T_check;

// --- the answer ------------------------------------------------------------------------------
private _reports = _e getOrDefault ["gunReports", []];
private _at = (_reports select 0) select 0;
// (the older report is of a place 600 m off: the newest is answered)
_e set ["gunReports", [[_at vectorAdd [600, 0, 0], time - AIC_GUN_LOCATE - 40], [_at, time - AIC_GUN_LOCATE - 1]]];
private _shot = [_e] call AIC_fnc_counterBattery;
private _aim = ((_e get "groupData") get hashValue _theirsG) getOrDefault ["taskPos", [0, 0, 0]];
[_id, _shot && { count (_e get "gunReports") == 1 } && { (_aim distance2D _from) <= AIC_GUN_LOCATE_OFF + 5 } && { (_aim distance2D _mortar) > 40 },
    format ["the enemy's mortar shells the place it fired from (%1 m off, %2 m from where it is now)", round (_aim distance2D _from), round (_aim distance2D _mortar)]] call AIC_T_check;
_e set ["gunReports", [[_at, time - AIC_GUN_REPORT_MAX - 1]]];
_e set ["lastAnswer", -1e6];
[_id, !([_e] call AIC_fnc_counterBattery) && { (_e get "gunReports") isEqualTo [] }, "an old report is worth nothing"] call AIC_T_check;

// --- what it takes while it waits for the rest of a smoke screen --------------------------------
private _t1 = time;
waitUntil { sleep 1; time - _t1 > 240 || { !(_mortarG getVariable ["AIC_gunsMoving", false]) } };
private _there = [300, 1000] call AIC_T_at;
_mortar setVariable ["AIC_gunBusy", -1];
_c set ["smokeRequests", [[[_there], time, "_defSmoke_test", true]]];
_rounds = [_mortar] call AIC_fnc_gunRounds;
private _first = [_c, _mortarG, _there, 1] call AIC_fnc_fireMission;
_t1 = time;
waitUntil { sleep 1; time - _t1 > 60 || { ([_mortar] call AIC_fnc_gunRounds) < _rounds } };
sleep 4;
_mortar setVariable ["AIC_gunBusy", -1];
private _waits = !isObjectHidden _mortar && { _mortarG getVariable ["AIC_gunsMoving", false] };
private _he = ([_mortarG, true, "HE"] call AIC_fnc_artyGuns) isEqualTo [] && { !([_c, _mortarG, _there, 6] call AIC_fnc_fireMission) };
[_id, _first && _waits && _he, format ["about to move, it waits for the rest of a smoke screen and takes no other mission (%1)", [_first, _waits, _he]]] call AIC_T_check;
_rounds = [_mortar] call AIC_fnc_gunRounds;
private _smoke = [_c, _mortarG, _there, AIC_SMOKE_ROUNDS, "SMOKE"] call AIC_fnc_fireMission;
// (as AIC_fnc_supportCycle does for a squad that broke: laid in full, the assaults' cooldown as it was)
_c set ["smokeRequests", []];
_c set ["lastSmokeTime", -1e6];
_t1 = time;
waitUntil { sleep 0.5; time - _t1 > 150 || { isObjectHidden _mortar } || { !(_mortarG getVariable ["AIC_gunsMoving", false]) } };
private _n = _rounds - ([_mortar] call AIC_fnc_gunRounds);
[_id, _smoke && { _n == AIC_SMOKE_ROUNDS } && { isObjectHidden _mortar }, format ["it lays the screen to the end and goes then (%1 of %2 rounds, taken down after %3 s)", _n, AIC_SMOKE_ROUNDS, round (time - _t1)]] call AIC_T_check;

// --- told to hold ------------------------------------------------------------------------------
_t0 = time;
waitUntil { sleep 1; time - _t0 > 400 || { !(_spgG getVariable ["AIC_gunsMoving", false]) } };
_spg setVariable ["AIC_gunBusy", -1];
_spgG setVariable ["AIC_hold", true];
private _heldFires = [_c, _spgG, [600, 1800] call AIC_T_at, 1] call AIC_fnc_fireMission;
sleep 2;
[_id, _heldFires && { !(_spgG getVariable ["AIC_gunsMoving", false]) }, "a battery with AIC_hold fires and stays where it was placed"] call AIC_T_check;
_spgG setVariable ["AIC_hold", nil];

// --- off -------------------------------------------------------------------------------------
_t0 = time;
{ (_x get "settings") set ["gunsMove", false]; _x deleteAt "gunReports" } forEach [_c, _e];
waitUntil { sleep 1; time - _t0 > 400 || { !(_mortarG getVariable ["AIC_gunsMoving", false]) } };
{ _x setVariable ["AIC_gunBusy", -1] } forEach [_spg, _mortar];
private _again = [_c, _spgG, [600, 1800] call AIC_T_at, 1] call AIC_fnc_fireMission;
sleep 2;
[_id, _again && { !(_spgG getVariable ["AIC_gunsMoving", false]) } && { !("gunReports" in _e) }, "setting off: it stays, nobody hears it"] call AIC_T_check;
