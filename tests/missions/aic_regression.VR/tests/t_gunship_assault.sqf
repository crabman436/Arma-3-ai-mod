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
(["B_Heli_Attack_01_dynamicLoadout_F", [0, 0] call AIC_T_at] call AIC_T_veh) params ["_heli", "_hg"];
_heli allowDamage false;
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
    params ["_p", "_power"];
    createHashMapFromArray [["pos", _p], ["group", grpNull], ["type", "INF"], ["power", _power], ["lastSeen", time], ["err", 5], ["known", []]]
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
[_id, _help isEqualTo "elsewhere", format ["the enemy elsewhere stands at one of our places: '%1'", _help]] call AIC_T_check;
_c set ["assaults", createHashMap];
[_hg] call AIC_fnc_clearWaypoints;
