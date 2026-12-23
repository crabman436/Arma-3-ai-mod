// surrender (AIC_fnc_surrenderCycle): a broken squad gives up only when it is surrounded by a much
// stronger enemy and its rifles are empty; nobody shoots the prisoners; the captor's truck brings
// them to his base, or their own side frees them
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SURRENDER";
private _set = [
    ["surrender", true], ["squadAmmo", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["useArtillery", false]
];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
private _base = [_e, [1500, 0] call AIC_T_at, "SuBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", east];
_base set ["isBase", true];
private _at = [600, 0] call AIC_T_at;
private _squad = [west, _at, 5] call AIC_T_squad;
(["O_Truck_02_transport_F", [1450, 40] call AIC_T_at] call AIC_T_veh) params ["_truck", "_tg"];
private _guards = [];
{ _guards pushBack ([east, _at getPos [150, _x], 8] call AIC_T_squad) } forEach [0, 120, 240];
// (they hold their fire until he has given up: this is about the decision)
{ _x setCombatMode "BLUE"; { _x disableAI "TARGET"; _x disableAI "AUTOTARGET"; _x disableAI "MOVE" } forEach units _x } forEach (_guards + [_squad]);
sleep 1;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach [_c, _e];
private _rec = (_c get "groupData") get hashValue _squad;
private _men = units _squad;
[_squad] call AIC_fnc_squadAmmo; // (what they carry now is their full load)
private _fnc_enemies = {
    params ["_dirs"];
    _c set ["knownEnemies", _dirs apply { createHashMapFromArray [["pos", _at getPos [150, _x]], ["power", 10], ["lastSeen", time], ["type", "INF"], ["side", east]] }];
};
// twice, so that it has lasted long enough: how many squads gave up
private _fnc_two = {
    _rec deleteAt "giveUpSince";
    private _n = [_c] call AIC_fnc_surrenderCycle;
    if ("giveUpSince" in _rec) then { _rec set ["giveUpSince", time - AIC_SURRENDER_TIME - 1] };
    _n + ([_c] call AIC_fnc_surrenderCycle)
};

// --- one thing missing each time --------------------------------------------------------------
_rec set ["brokenUntil", time + 600];
[[0, 120, 240]] call _fnc_enemies;
[_id, (call _fnc_two) == 0, "with ammunition left they fight on"] call AIC_T_check;
{ private _u = _x; { _u removeMagazine _x } forEach (magazines _u); _u setAmmo [primaryWeapon _u, 0]; } forEach _men;
[_id, ([_squad] call AIC_fnc_squadAmmo) < AIC_AMMO_OUT, format ["setup: their rifles are empty (%1)", [_squad] call AIC_fnc_squadAmmo]] call AIC_T_check;
[[0, 60, 90]] call _fnc_enemies;
[_id, (call _fnc_two) == 0, "with a way out they do not give up"] call AIC_T_check;
[[0, 120, 240]] call _fnc_enemies;
_rec set ["brokenUntil", -1];
[_id, (call _fnc_two) == 0, "nor while they are not broken"] call AIC_T_check;
_rec set ["brokenUntil", time + 600];
_squad setVariable ["AIC_hold", true];
[_id, (call _fnc_two) == 0, "nor a squad told to hold"] call AIC_T_check;
_squad setVariable ["AIC_hold", nil];

// --- all of it: they do -----------------------------------------------------------------------
_rec deleteAt "giveUpSince";
[_id, ([_c] call AIC_fnc_surrenderCycle) == 0 && { "giveUpSince" in _rec }, "surrounded, broken and out of ammunition: not at once"] call AIC_T_check;
_rec set ["giveUpSince", time - AIC_SURRENDER_TIME - 1];
private _n = [_c] call AIC_fnc_surrenderCycle;
sleep 6;
private _poses = _men apply { animationState _x };
[_id, _n == 1 && { (_men findIf { !captive _x || { !alive _x } || { (weapons _x) isNotEqualTo [] } }) < 0 }, format ["then they give up: %1 men without weapons", count _men]] call AIC_T_check;
[_id, (_poses findIf { !("ssur" in toLowerANSI _x) }) < 0, format ["with their hands up (%1)", _poses select 0]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_id, !((group (_men select 0)) in (_c get "groups")) && { (_c getOrDefault ["surrendered", 0]) == 5 }, "nobody commands them any more, they count as losses"] call AIC_T_check;
[_id, count (_e getOrDefault ["prisoners", []]) == 1, "the enemy has them as his prisoners"] call AIC_T_check;

// --- nobody shoots at them ----------------------------------------------------------------------
{ _x setCombatMode "RED"; { _x enableAI "TARGET"; _x enableAI "AUTOTARGET" } forEach units _x; _x reveal [_men select 0, 4] } forEach _guards;
sleep 30;
[_id, ({ alive _x } count _men) == 5, format ["%1 of 5 alive with 24 armed enemies round them for 30 s", { alive _x } count _men]] call AIC_T_check;

// --- the truck fetches them ---------------------------------------------------------------------
private _p = (_e get "prisoners") select 0;
_p set ["since", time - 100];
private _t0 = time;
private _aboard = -1;
waitUntil {
    sleep 3;
    [_e] call AIC_fnc_updateGroups;
    [_e] call AIC_fnc_surrenderCycle;
    [_e] call AIC_fnc_freeVehicles;
    if (_aboard < 0 && { (_men findIf { isNull objectParent _x }) < 0 }) then { _aboard = time };
    time - _t0 > 400 || { (_e getOrDefault ["prisonersTaken", 0]) > 0 }
};
if ((_e getOrDefault ["prisonersTaken", 0]) == 0) then {
    {
        private _g = _y get "group";
        private _v = vehicle (leader _g);
        if (_v isKindOf "Truck_F") then {
            diag_log text format ["AIC_TEST|%1|INFO|%2 at %3, %4 m from the base: task %5, waypoint %6 of %7, driver %8, stuck %9, aboard %10", _id, typeOf _v, (getPosATL _v) apply { round _x }, round (_v distance2D ((_e get "objectives") select 0 get "pos")), _y getOrDefault ["task", "-"], currentWaypoint _g, count (waypoints _g), (expectedDestination (driver _v)) select [1, 2], _v getVariable ["AIC_jam", []], count (crew _v)];
        };
    } forEach (_e get "groupData");
};
sleep 1; // (what is deleted is gone in the next frame)
[_id, _aboard >= 0, format ["a truck of his takes them aboard after %1 s", round (_aboard - _t0)]] call AIC_T_check;
[_id, (_e getOrDefault ["prisonersTaken", 0]) == 5 && { ({ !isNull _x } count _men) == 0 } && { alive _truck }, format ["they are at his base after %1 s (%2 brought in, %3 still there, truck %4)", round (time - _t0), _e getOrDefault ["prisonersTaken", 0], { !isNull _x } count _men, alive _truck]] call AIC_T_check;

// --- freed by their own side ----------------------------------------------------------------------
{ { deleteVehicle _x } forEach units _x } forEach _guards;
private _second = [west, _at, 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_rec = (_c get "groupData") get hashValue _second;
[_second] call AIC_fnc_squadAmmo;
private _others = units _second;
{ private _u = _x; { _u removeMagazine _x } forEach (magazines _u); _u setAmmo [primaryWeapon _u, 0]; } forEach _others;
_rec set ["brokenUntil", time + 600];
[[0, 120, 240]] call _fnc_enemies;
_n = call _fnc_two;
sleep 5;
private _rescue = [west, _at getPos [200, 270], 6] call AIC_T_squad;
[_e] call AIC_fnc_surrenderCycle;
[_id, _n == 1 && { (_others findIf { !captive _x }) < 0 }, "a second squad gives up, its friends are 200 m away"] call AIC_T_check;
{ _x setPosATL ((_at getPos [25, random 360]) vectorAdd [0, 0, 0]) } forEach units _rescue;
sleep 1;
[_e] call AIC_fnc_surrenderCycle;
sleep 5;
[_id, (_others findIf { captive _x || { !((group _x) isEqualTo _rescue) } || { (primaryWeapon _x) isEqualTo "" } }) < 0, format ["they get there: %1 men are free, armed and in their squad", { (group _x) isEqualTo _rescue } count _others]] call AIC_T_check;
private _from = _others apply { getPosATL _x };
private _ldr = leader _rescue;
private _ldrFrom = getPosATL _ldr;
[_rescue] call AIC_fnc_clearWaypoints;
_rescue move (_at getPos [300, 270]);
sleep 45;
private _way = (_others apply { _x distance2D (_from select (_others find _x)) });
[_id, selectMin _way > 40, format ["and walk with it (%1 m in 45 s, their leader %2 m, %3)", _way apply { round _x }, round (_ldr distance2D _ldrFrom), animationState (_others select 0)]] call AIC_T_check;
