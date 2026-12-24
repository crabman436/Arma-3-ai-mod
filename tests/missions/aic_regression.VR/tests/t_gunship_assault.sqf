// attack helicopters work for the assault that goes in (setting "gunshipsWithAssault", AIC_fnc_assaultsToSupport):
// in six battles they flew to a stronger enemy some km away while the squads went in, or stayed at the base
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GUNASSAULT";
private _town = [0, 2500] call AIC_T_at;
private _other = [3000, 2500] call AIC_T_at;
private _c = [west, [
    ["useAir", true], ["useArtillery", false], ["airCooldown", 0], ["useTransport", false], ["jevEnabled", false], ["useMorale", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
// (in the air from the start: with its engine off it would fall down like a stone in the last part, from 100 m)
private _heli = createVehicle ["B_Heli_Attack_01_dynamicLoadout_F", [0, 0] call AIC_T_at, [], 0, "FLY"];
private _hg = createVehicleCrew _heli;
_heli allowDamage false;
{ _x allowDamage false } forEach (crew _heli);
private _squad = [west, _town getPos [120, 180], 4] call AIC_T_squad;
{ _x disableAI "ALL" } forEach units _squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _hg, createHashMap];
[_id, (_rec getOrDefault ["type", ""]) isEqualTo "HELI", "setup: the gunship is registered"] call AIC_T_check;
private _obj = [_c, _town, "GunAssault", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";

private _fnc_contact = {
    params ["_p", "_power", ["_err", 5], ["_men", []]];
    createHashMapFromArray [["pos", _p], ["group", grpNull], ["type", "INF"], ["power", _power], ["lastSeen", time], ["err", _err], ["known", _men]]
};
// one support cycle with the gunship free: where is it sent ("" = nowhere)
private _fnc_sent = {
    params ["_clusters"];
    [_hg] call AIC_fnc_clearWaypoints;
    _hg setVariable ["AIC_airLoiterWp", -1];
    _rec set ["task", "IDLE"];
    _rec set ["taskPos", []];
    _heli setFuel 1;
    { _c set [_x, -1e6] } forEach ["lastAirTime", "noStrikeLog"];
    private _threats = _clusters apply {
        private _contacts = _x apply { _x call _fnc_contact };
        private _power = 0;
        { _power = _power + (_x get "power") } forEach _contacts;
        createHashMapFromArray [["pos", (_contacts select 0) get "pos"], ["power", _power], ["count", count _contacts], ["contacts", _contacts]]
    };
    private _known = [];
    { _known append (_x get "contacts") } forEach _threats;
    _c set ["knownEnemies", _known];
    _c set ["threats", _threats];
    [_c] call AIC_fnc_supportCycle;
    if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPORT") then { _rec get "taskPos" } else { [] }
};
private _fnc_name = {
    params ["_p"];
    if (_p isEqualTo []) exitWith { "stays" };
    private _names = [["the assault, clear of our men", _far], ["the assault, beside our men", _near], ["elsewhere", _other]] select { ((_x select 1) distance2D _p) < 5 };
    if (_names isEqualTo []) then { str _p } else { (_names select 0) select 0 }
};
// two enemies in the town: the stronger one 120 m from our squad, the weaker one 340 m from it; a stronger one elsewhere
private _near = +_town;
private _far = _town getPos [230, 20];
private _both = [[[_other, 12]], [[_near, 4], [_far, 3]]];
private _beside = [[[_other, 12]], [[_near, 4]]];
private _fnc_go = {
    params ["_age"];
    _c set ["assaults", createHashMapFromArray [[_oid, createHashMapFromArray [["id", _oid], ["pos", _town], ["state", "GO"], ["goTime", time - _age], ["time", time - _age], ["dir", 180], ["stage", []], ["roles", createHashMap]]]]];
};
[10] call _fnc_go;
_set set ["gunshipsWithAssault", false];
private _off = [[_both] call _fnc_sent] call _fnc_name;
_set set ["gunshipsWithAssault", true];
private _on = [[_both] call _fnc_sent] call _fnc_name;
[_id, _off isEqualTo "elsewhere" && { _on isEqualTo "the assault, clear of our men" }, format ["an assault goes in, a stronger enemy is 3 km away: off '%1', on '%2'", _off, _on]] call AIC_T_check;

private _kept = [[_beside] call _fnc_sent] call _fnc_name;
[AIC_CAS_ASSAULT_WAIT + 20] call _fnc_go;
private _later = [[_beside] call _fnc_sent] call _fnc_name;
[_id, _kept isEqualTo "stays" && { _later isEqualTo "elsewhere" }, format ["all enemies there beside our men: at first it '%1', after %2 s it goes '%3'", _kept, AIC_CAS_ASSAULT_WAIT, _later]] call AIC_T_check;

// the place he was reported at is off by so much: the margin grows with it
[10] call _fnc_go;
private _mid = _town getPos [180, 20];
private _errs = [5, 140] apply { ([[[[_near, 4], [_mid, 3, _x]]]] call _fnc_sent) isNotEqualTo [] };
[_id, _errs isEqualTo [true, false], format ["one %1 m from our men, known to 5 m and to 140 m: flown %2", round (_mid distance2D (leader _squad)), _errs]] call AIC_T_check;
_errs = [5, 140] apply { ([[[[_mid, 3, _x]]]] call _fnc_sent) isNotEqualTo [] };
[_id, _errs isEqualTo [true, false], format ["the same with nobody else there: flown %1", _errs]] call AIC_T_check;
// (a gunship low over its target is not one of our men there, for itself)
private _pad = getPosATL _heli;
_heli setPosATL (_mid vectorAdd [0, 0, 30]);
// (nearEntities may know it there from the next frame on only)
sleep 0.1;
private _seen = [[west, _mid, 100] call AIC_fnc_nearestOwn, [west, _mid, 100, _hg] call AIC_fnc_nearestOwn];
_heli setVelocity [0, 0, 0];
_heli setVectorUp [0, 0, 1];
_heli setPosATL _pad;
[_id, (_seen select 0) < 100 && { (_seen select 1) == 1e6 }, format ["the gunship 30 m over its target: %1 m, and %2 when it asks itself", round (_seen select 0), _seen select 1]] call AIC_T_check;

// before it goes in: from the call for the preparatory fire on, not while the squads still gather
private _a = (_c get "assaults") get _oid;
_a set ["state", "STAGE"];
_a deleteAt "goTime";
private _gather = [[_both] call _fnc_sent] call _fnc_name;
_a set ["prepTime", time];
private _prep = [[_both] call _fnc_sent] call _fnc_name;
[_id, _gather isEqualTo "elsewhere" && { _prep isEqualTo "the assault, clear of our men" }, format ["while the squads gather '%1', with the preparatory fire '%2'", _gather, _prep]] call AIC_T_check;

// one of our places is attacked meanwhile: helicopters may go there
[10] call _fnc_go;
private _ours = [_c, _other getPos [100, 0], "GunOurs", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_ours set ["owner", west];
private _help = [[_beside] call _fnc_sent] call _fnc_name;
{ _ours set _x } forEach [["owner", sideUnknown], ["prevOwner", west]];
private _fought = [[_beside] call _fnc_sent] call _fnc_name;
_ours set ["prevOwner", east];
private _theirs = [[_beside] call _fnc_sent] call _fnc_name;
[_id, [_help, _fought, _theirs] isEqualTo ["elsewhere", "elsewhere", "stays"], format ["the enemy elsewhere stands at a place of ours '%1', at one fought over that was ours '%2', that was theirs '%3'", _help, _fought, _theirs]] call AIC_T_check;
_ours set ["prevOwner", sideUnknown];

// our men go in while the gunship is on its way: with them within AIC_CAS_BREAK_OFF m of the enemy it breaks off, with
// rockets already fired within AIC_CAS_BREAK_OFF_ROCKETS m
private _foes = [east, _far, 3] call AIC_T_squad;
// (all three on one spot: it breaks off only when our men are near every one of them)
{ _x disableAI "ALL"; _x allowDamage false; _x setPosATL (_far vectorAdd [_forEachIndex, 0, 0]) } forEach units _foes;
{ _x allowDamage false } forEach units _squad;
private _home = (units _squad) apply { getPosATL _x };
private _sad = -1;
private _fnc_walk = { // [m from the enemy our men come to, rockets fired] -> [setup is right, it has broken off, after s]
    params ["_m", ["_rockets", false]];
    { _x setPosATL (_home select _forEachIndex) } forEach units _squad;
    // (so far out that it is still on its way to its position when they come: the attack cannot end by itself)
    _heli setDir 0;
    _heli setPosATL ((_far getPos [1700, 180]) vectorAdd [0, 0, 100]);
    _heli engineOn true;
    _heli setVelocityModelSpace [0, 30, 0];
    [10] call _fnc_go;
    private _sent = [[[_far, 3, 5, units _foes]]];
    _sent = [_sent] call _fnc_sent;
    _sad = ((waypoints _hg) findIf { (waypointType _x) isEqualTo "SAD" });
    sleep 5;
    private _before = currentWaypoint _hg;
    private _ok = _sent isNotEqualTo [] && { _sad >= 0 } && { _before <= _sad } && { !isTouchingGround _heli } && { !isNull objectParent (leader _hg) };
    if (_rockets) then { (_heli getVariable ["AIC_strike", []]) set [5, true] };
    { _x setPosATL (_far getPos [_m, 180 + 5 * _forEachIndex]) } forEach units _squad;
    private _t = time;
    waitUntil { sleep 0.5; currentWaypoint _hg > _sad || { time - _t > 12 } };
    [_ok, currentWaypoint _hg > _sad, round (time - _t)]
};
private _walks = [[60], [140], [180, true], [180]] apply { _x call _fnc_walk };
[_id, (_walks findIf { !(_x select 0) }) < 0, format ["setup: each time sent, in the air and still on its way when our men come ([right, broken off, after s]: %1)", _walks]] call AIC_T_check;
[_id, (_walks select [0, 2]) findIf { !(_x select 1) || { (_x select 2) >= 8 } } < 0, format ["our men come within 60 m and within 140 m of them: it breaks off (%1)", _walks select [0, 2]]] call AIC_T_check;
[_id, !((_walks select 3) select 1) && { (_walks select 2) select 1 } && { ((_walks select 2) select 2) < 8 }, format ["within 180 m: it goes on (%1), but not once it has fired rockets (%2)", _walks select 3, _walks select 2]] call AIC_T_check;

// every burst of the strike is noted, with the m from our men to the enemy it is meant for; nothing after its end
// (it is still on its way, our men are 180 m from them)
private _gun = (_heli weaponsTurret [0]) param [0, ""];
_heli setVariable ["AIC_T_shots", 0];
private _count = _heli addEventHandler ["Fired", { params ["_v", "_weapon"]; if (_weapon isEqualTo ((_v weaponsTurret [0]) param [0, ""])) then { _v setVariable ["AIC_T_shots", (_v getVariable "AIC_T_shots") + 1] } }];
private _fnc_burst = { // -> shots of the gun
    _heli setVariable ["AIC_T_shots", 0];
    private _t = time;
    waitUntil { [_heli, _gun, [0]] call BIS_fnc_fire; sleep 0.2; (_heli getVariable "AIC_T_shots") > 0 || { time - _t > 5 } };
    _heli getVariable "AIC_T_shots"
};
private _t0 = time;
private _shots = call _fnc_burst;
private _strike = +((_heli getVariable ["AIC_strike", []]) select [3, 5]);
_strike params [["_last", -1], ["_with", ""], "", "", ["_own", -1]];
private _real = selectMin ((units _squad) apply { _x distance2D _far });
[_id, _shots > 0 && { _last >= _t0 } && { _with isEqualTo _gun } && { abs (_own - _real) < 10 }, format ["%1 shots of '%2': noted '%3', our men %4 m from the enemy (really %5)", _shots, _gun, _with, round _own, round _real]] call AIC_T_check;
_rec set ["task", "IDLE"];
sleep 4;
_last = (_heli getVariable ["AIC_strike", []]) param [3, -1];
_shots = call _fnc_burst;
[_id, _shots > 0 && { ((_heli getVariable ["AIC_strike", []]) param [3, -2]) == _last }, format ["the strike is over: %1 shots more, none is noted", _shots]] call AIC_T_check;
_heli removeEventHandler ["Fired", _count];
_c set ["assaults", createHashMap];
[_hg] call AIC_fnc_clearWaypoints;
