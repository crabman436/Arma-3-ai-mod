// the guns of a place under attack stay manned (setting "keepGunsManned", AIC_fnc_manGuns / AIC_fnc_manGun):
// two squads hold a town with two machine guns, the first one mans both. A third gun gets a man of the
// other squad. An enemy comes up behind both squads: the one without a gun turns round, not the first one, whose
// guns a new order would empty (AIC_fnc_garrisonStandTo). When the first squad is ordered away the other one takes its guns over; a gunner who is shot is
// replaced. Not when it is quiet, and not with the setting off. When a second one is shot at the same gun nobody
// goes there (setting "gunLossPause", AIC_fnc_deadlyGun) until the man who shot them is dead. A gunner who goes
// down on his way is replaced, and a squad that is held ("AIC_hold") gives nobody to a gun far from its men.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GUNMEN";
private _c = [west, [
    ["keepGunsManned", true], ["gunLossPause", 300], ["useArtillery", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0], ["manageDynSim", false], ["replanOnContact", false], ["dynamicSquads", false],
    ["fortifyObjectives", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [0, -2000] call AIC_T_at;
private _obj = [_c, _pos, "GmTown", 100, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", west], ["urban", false]];
private _oid = _obj get "id";
private _guns = [0, 180] apply { createVehicle ["B_HMG_01_high_F", _pos getPos [30, _x], [], 0, "CAN_COLLIDE"] };
private _first = [west, _pos getPos [15, 90], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_go = { [_c, _this, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder; (_this call _fnc_rec) set ["home", _oid] };
private _fnc_settle = {
    private _t0 = time;
    waitUntil { sleep 4; [_c] call AIC_fnc_monitorOrders; (_this findIf { !((_x call _fnc_rec) getOrDefault ["garrisonDone", false]) }) < 0 || { time - _t0 > 150 } };
};
_first call _fnc_go;
[_first] call _fnc_settle;
private _fnc_by = { { alive gunner _x && { (group gunner _x) isEqualTo _this } } count _guns };
[_id, (_first call _fnc_by) == 2, format ["the squad mans both guns (%1)", _first call _fnc_by]] call AIC_T_check;
// (without them every wait below would last to its end, about 8 minutes, and say nothing new)
if ((_first call _fnc_by) != 2) exitWith { { deleteVehicle _x } forEach _guns };
private _second = [west, _pos getPos [15, 270], 12] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_second call _fnc_go;
[_second] call _fnc_settle;

// cycles until all guns are manned by living men, s at most -> s it took, -1 = not
private _fnc_wait = {
    params ["_max"];
    private _t0 = time;
    private _next = 0;
    private _fnc_all = { (_guns findIf { !alive gunner _x }) < 0 };
    waitUntil {
        sleep 1;
        if (time >= _next) then { _next = time + 5; [_c] call AIC_fnc_manGuns; [_c] call AIC_fnc_monitorOrders };
        call _fnc_all || { time - _t0 > _max }
    };
    if (call _fnc_all) then { round (time - _t0) } else { -1 }
};

// --- an enemy behind both: who turns round (setting "keepPosts") ---------------------------------------------
private _entries = [_first, _second] apply { [_x, _x call _fnc_rec] };
private _sec = (_first call _fnc_rec) getOrDefault ["defendSector", -1];
{ (_x select 1) set ["defendSector", _sec]; (_x select 1) set ["defendSectorObj", _oid] } forEach _entries;
private _fnc_orders = { [_first, _second] apply { _x getVariable ["AIC_orderToken", 0] } };
private _was = call _fnc_orders;
_c set ["threats", [createHashMapFromArray [["pos", _pos getPos [600, _sec + 180]], ["power", 8], ["count", 6], ["radius", 20], ["contacts", []]]]];
private _status = [_c] call AIC_fnc_garrisonStatus;
// (AIC_T_cmd has it off, and the other rows of this test are without it)
_set set ["keepPosts", true];
[_c, _entries, _status, createHashMapFromArray [[_oid, _obj]], createHashMap, west, ["INF", "MOTOR", "MECH", "ARMOR"], false] call AIC_fnc_garrisonStandTo;
_set set ["keepPosts", false];
private _now = call _fnc_orders;
[_id, _sec >= 0 && { (_now select 1) isNotEqualTo (_was select 1) }, format ["an enemy behind both squads: the one without a gun turns round (sector %1 -> %2)", round _sec,
    round ((_second call _fnc_rec) getOrDefault ["defendSector", -1])]] call AIC_T_check;
[_id, (_now select 0) isEqualTo (_was select 0) && { (_first call _fnc_by) == 2 }, format ["and the one at the guns gets no new order (%1 of 2 manned)", _first call _fnc_by]] call AIC_T_check;
_c set ["threats", []];
{ _obj deleteAt _x } forEach ["alertTime", "threatSide"];
{ private _r = _x select 1; { _r deleteAt _x } forEach ["standTo", "standToFrom", "standToTime"] } forEach _entries;
[_second] call _fnc_settle;

// --- a new gun: the squad that has nobody at a gun ----------------------------------------------------------
_guns pushBack createVehicle ["B_HMG_01_high_F", _pos getPos [30, 90], [], 0, "CAN_COLLIDE"];
private _man = [_c, _obj, _guns select 2] call AIC_fnc_manGun;
[_id, (group _man) isEqualTo _second, "the man for a third gun comes from the squad that has none at the guns"] call AIC_T_check;
private _s = [100] call _fnc_wait;
[_id, _s >= 0 && { (gunner (_guns select 2)) isEqualTo _man }, format ["and mans it (%1 s)", _s]] call AIC_T_check;

// --- the first squad goes -----------------------------------------------------------------------------------
[_c, _first, "RETREAT", _pos getPos [900, 180], "", true] call AIC_fnc_issueOrder;
sleep 6;
[_id, (_first call _fnc_by) == 0, "the first squad leaves its guns"] call AIC_T_check;
_s = [40] call _fnc_wait;
[_id, _s < 0, "quiet: nobody is sent to them"] call AIC_T_check;
_obj set ["alertTime", time];
_s = [130] call _fnc_wait;
[_id, _s >= 0 && { (_second call _fnc_by) == 3 }, format ["in an alarm the other squad takes them over (%1 s, %2 of 3)", _s, _second call _fnc_by]] call AIC_T_check;
[_id, ({ alive (_x getVariable ["AIC_gunnerOf", objNull]) } count units _second) <= 6, "with no more than half of its men"] call AIC_T_check;

// --- a squad that is held ---------------------------------------------------------------------------------
private _spot = [];
{
    private _p = _pos getPos _x;
    if (((units _second) findIf { (_x distance2D _p) < (AIC_GUN_POST + 10) }) < 0) exitWith { _spot = _p };
} forEach [[100, 45], [100, 135], [100, 225], [100, 315], [120, 0], [120, 90], [120, 180], [120, 270], [140, 45], [140, 135], [140, 225], [140, 315]];
if (_spot isEqualTo []) then {
    [_id, false, "no place for a gun away from the squad"] call AIC_T_check;
} else {
    private _away = createVehicle ["B_HMG_01_high_F", _spot, [], 0, "CAN_COLLIDE"];
    _second setVariable ["AIC_hold", true];
    _man = [_c, _obj, _away] call AIC_fnc_manGun;
    [_id, isNull _man, format ["a squad that is held gives nobody to a gun %1 m from its nearest man", round selectMin ((units _second) apply { _x distance2D _away })]] call AIC_T_check;
    _second setVariable ["AIC_hold", nil];
    _man = [_c, _obj, _away] call AIC_fnc_manGun;
    [_id, _man in units _second, "the same squad does when it is not held"] call AIC_T_check;
    deleteVehicle _away;
};

// --- a gunner falls ----------------------------------------------------------------------------------------
_obj set ["alertTime", time];
// (hidden: he is only the name behind the shots)
private _foe = leader ([east, _pos getPos [400, 0], 1] call AIC_T_squad);
_foe hideObjectGlobal true;
(gunner (_guns select 0)) setDamage [1, true, _foe, _foe];
private _t = time;
_s = [130] call _fnc_wait;
[_id, _s >= AIC_GUN_WAIT, format ["a gunner is shot: the next one is there after %1 s, not before %2 s", round (time - _t), AIC_GUN_WAIT]] call AIC_T_check;

// --- a second one at the same gun ---------------------------------------------------------------------------
private _gun = _guns select 0;
private _fnc_contact = {
    params ["_who", "_p"];
    [createHashMapFromArray [["group", group _who], ["pos", _p], ["lastSeen", time], ["known", [_who]], ["power", 1], ["type", "INF"], ["airborne", false]]]
};
private _fnc_shot = { [_c, _gun] call AIC_fnc_deadlyGun };
[_id, !(call _fnc_shot), "one man shot at a gun: it is not left alone"] call AIC_T_check;
_obj set ["alertTime", time];
(gunner _gun) setDamage [1, true, _foe, _foe];
sleep 1;
private _losses = _gun getVariable ["AIC_gunLosses", []];
[_id, count _losses == 2 && { (_losses findIf { (_x select 2) isNotEqualTo _foe }) < 0 }, format ["two men noted at the gun, and who shot them (%1)", _losses]] call AIC_T_check;
_c set ["knownEnemies", [_foe, getPosATL _foe] call _fnc_contact];
_s = [60] call _fnc_wait;
[_id, _s < 0 && { call _fnc_shot } && { isNull (_gun getVariable ["AIC_gunner", objNull]) || { !alive (_gun getVariable ["AIC_gunner", objNull]) } }, "a second one shot at it: nobody is sent for 60 s"] call AIC_T_check;
_foe setDamage 1;
_c set ["knownEnemies", []];
sleep 1;
[_id, !(call _fnc_shot), "the man who shot them is dead: over at once"] call AIC_T_check;
_obj set ["alertTime", time];
_s = [130] call _fnc_wait;
[_id, _s >= 0, format ["and the next one is there after %1 s", _s]] call AIC_T_check;

// --- when a gun is left alone, case by case: losses [s ago, side, who shot, known, m he shot from (0)], contacts, last hit of the squad s ago ----
private _foe2 = leader ([east, _pos getPos [400, 180], 1] call AIC_T_squad);
_foe2 hideObjectGlobal true;
private _here = _pos getPos [400, 180];
{
    _x params ["_what", "_wanted", "_list", "_seen", "_hit", ["_pause", 300]];
    _set set ["gunLossPause", _pause];
    _gun setVariable ["AIC_gunLosses", _list apply { [time - (_x select 0), _x select 1, _x select 2, objNull, _x select 3, _x param [4, 0]] }];
    _c set ["knownEnemies", if (_seen isEqualTo []) then { [] } else { [_foe2, _seen] call _fnc_contact }];
    { _y set ["lastHit", time - _hit] } forEach _gd;
    private _is = call _fnc_shot;
    [_id, _is isEqualTo _wanted, format ["%1: %2", _what, ["men are sent", "left alone"] select _is]] call AIC_T_check;
} forEach [
    ["two within five minutes", true, [[60, west, objNull, false], [5, west, objNull, false]], [], 5],
    ["two more than five minutes apart", false, [[330, west, objNull, false], [5, west, objNull, false]], [], 5],
    ["one of them was an enemy's man", false, [[60, east, objNull, false], [5, west, objNull, false]], [], 5],
    ["the last one more than five minutes ago", false, [[320, west, objNull, false], [310, west, objNull, false]], _here, 5],
    ["the same with a pause of ten minutes", true, [[320, west, objNull, false], [310, west, objNull, false]], _here, 5, 600],
    ["setting 0", false, [[60, west, objNull, false], [5, west, objNull, false]], _here, 5, 0],
    ["the one who shot lives", true, [[60, west, _foe2, true], [5, west, _foe2, true]], _here, 5],
    ["he is dead, but nobody ever saw him", true, [[60, west, _foe, false], [5, west, _foe, false]], [], 5],
    ["he was seen since, 1200 m away", false, [[60, west, _foe2, true], [5, west, _foe2, true]], _pos getPos [1200, 180], 5],
    ["he shot from 1200 m and is still seen there", true, [[60, west, _foe2, true, 1200], [5, west, _foe2, true, 1200]], _pos getPos [1200, 180], 5],
    ["he shot from 1200 m and is seen at 1600 m", false, [[60, west, _foe2, true, 1200], [5, west, _foe2, true, 1200]], _pos getPos [1600, 180], 5],
    ["he shot from 1200 m two minutes ago and is still seen there", true, [[200, west, _foe2, true, 1200], [150, west, _foe2, true, 1200]], _pos getPos [1200, 180], 150],
    ["nobody seen or hit for two minutes: the attack is over", false, [[200, west, objNull, false], [150, west, objNull, false]], [], 150],
    ["an enemy still seen", true, [[200, west, objNull, false], [150, west, objNull, false]], _here, 150],
    ["the squad still under fire", true, [[200, west, objNull, false], [150, west, objNull, false]], [], 5]
];
_gun setVariable ["AIC_gunLosses", [[time - 60, east, objNull, objNull, false, 0], [time - 5, east, objNull, objNull, false, 0]]];
call _fnc_shot;
[_id, count (_gun getVariable ["AIC_gunLosses", []]) == 2, "the enemy's losses stay on the gun when we ask"] call AIC_T_check;
_set set ["gunLossPause", 300];
_c set ["knownEnemies", []];
{ _x setVariable ["AIC_gunLosses", nil] } forEach _guns;
{ deleteVehicle _x } forEach [_foe, _foe2];

// --- a man the mission maker put into a gun --------------------------------------------------------------------
private _own = createVehicle ["B_HMG_01_high_F", _pos getPos [60, 0], [], 0, "CAN_COLLIDE"];
private _alone = [west, _pos getPos [62, 0], 1] call AIC_T_squad;
(leader _alone) moveInGunner _own;
[_c] call AIC_fnc_registerGroups;
sleep 1;
(leader _alone) setDamage 1;
sleep 1;
[_id, count (_own getVariable ["AIC_gunLosses", []]) == 1, "a gunner nobody sent there counts too"] call AIC_T_check;
{ _own deleteVehicleCrew _x } forEach crew _own;
deleteVehicle _own;

// --- a gunner goes down on his way ---------------------------------------------------------------------------
_obj set ["alertTime", time];
_gun = _guns select 2;
(gunner _gun) setDamage 1;
_t = time;
waitUntil { sleep 1; [_c] call AIC_fnc_manGuns; alive (_gun getVariable ["AIC_gunner", objNull]) || { time - _t > 60 } };
_man = _gun getVariable ["AIC_gunner", objNull];
[_id, alive _man && { isNull objectParent _man }, "another man is on his way to the third gun"] call AIC_T_check;
if (alive _man) then {
    isNil { [_man] call AIC_fnc_manDown; true };
    [_id, isNull (_gun getVariable ["AIC_gunner", objNull]) && { isNull (_man getVariable ["AIC_gunnerOf", objNull]) }, "he goes down badly wounded: the gun is not his any more"] call AIC_T_check;
    // (he may have been close to it)
    _gun setVariable ["AIC_gunLosses", nil];
    _obj set ["alertTime", time];
    _s = [130] call _fnc_wait;
    [_id, _s >= 0 && { alive _man } && { (gunner _gun) isNotEqualTo _man }, format ["and somebody else mans it (%1 s)", _s]] call AIC_T_check;
    deleteVehicle _man;
};
_set set ["keepGunsManned", false];
_obj set ["alertTime", time];
(gunner (_guns select 0)) setDamage 1;
_s = [60] call _fnc_wait;
[_id, _s < 0, "setting off: the gun stays empty"] call AIC_T_check;
{ deleteVehicle _x } forEach _guns;
