// squads stored while nobody is near (AIC_fnc_cacheGroup: only the leader stands there) are still
// whole squads: their men hold the place, are not replaced as dead, get ammunition, keep their
// vehicle, their trade and their rooms, man guns and vehicles, clear mines and take their team back
#include "\z\aic\addons\main\script_component.hpp"

private _id = "STORED";
private _c = [west, [
    ["cacheDistance", 600], ["squadAmmo", true], ["clearMines", true], ["supplyPoints", false],
    ["useTransport", false], ["useAir", false], ["useHeadlessClients", false], ["jevEnabled", false]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_cache = { (_this call _fnc_rec) getOrDefault ["cache", []] };
private _fnc_place = {
    params ["_at", "_name", ["_base", false]];
    private _o = [_c, _at call AIC_T_at, _name, 200, 3, ["MARKER", "BASE"] select _base, _base, 0] call AIC_fnc_addObjective;
    _o set ["owner", west];
    _o
};
// (all of them more than 600 m apart: whatever comes to one place wakes nobody at the next)
private _depot = [[-2500, 0], "Depot", true] call _fnc_place;
private _town = [[2500, 0], "Town"] call _fnc_place;
private _village = [[2500, 2500], "Village"] call _fnc_place;
private _far = [[-2500, 2500], "Far"] call _fnc_place;
private _farm = [[-2500, -2500], "Farm"] call _fnc_place;
private _hill = [[2500, -2500], "Hill"] call _fnc_place;
private _fnc_squad = {
    params ["_obj", "_dir", "_n"];
    [west, (_obj get "pos") getPos [40, _dir], _n] call AIC_T_squad
};
private _town1 = [_town, 0, 6] call _fnc_squad;
private _town2 = [_town, 180, 6] call _fnc_squad;
private _worn = [_depot, 0, 6] call _fnc_squad;
private _whole = [_depot, 120, 6] call _fnc_squad;
private _big = [_depot, 240, 9] call _fnc_squad;
private _empty = [_far, 0, 6] call _fnc_squad;
private _house1 = [_village, 0, 6] call _fnc_squad;
private _house2 = [_village, 180, 6] call _fnc_squad;
private _sappers = [_farm, 0, 8] call _fnc_squad;
private _pair = [_hill, 0, 8] call _fnc_squad;
private _owners = [west, [-2500, 1000] call AIC_T_at, 4] call AIC_T_squad;
_owners createUnit ["B_medic_F", [-2500, 1000] call AIC_T_at, [], 5, "FORM"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_mineCycle; // (what lies there now is none of its business)
// a squad at its post in a place
private _fnc_post = {
    params ["_g", "_obj"];
    private _r = _g call _fnc_rec;
    { _r set _x } forEach [["task", "DEFEND"], ["taskPos", +(_obj get "pos")], ["objective", _obj get "id"], ["home", _obj get "id"], ["taskTime", time]];
};
// parked and stored, as the cycles do it after a few quiet minutes
private _fnc_store = {
    {
        [_c, _x, true] call AIC_fnc_setGroupSim;
        private _r = _x call _fnc_rec;
        _r set ["garrisonDone", true];
        _r set ["cacheSeen", time - 1000];
    } forEach _this;
    [_c] call AIC_fnc_cacheCycle;
    sleep 0.5;
    (_this findIf { count units _x != 1 || { (_x call _fnc_cache) isEqualTo [] } }) < 0
};
{ [_x, _town] call _fnc_post } forEach [_town1, _town2];
[_sappers, _farm] call _fnc_post;
[_pair, _hill] call _fnc_post;

// --- who holds the place ----------------------------------------------------------------------------
private _ok = [_town1, _town2] call _fnc_store;
private _owner = sideUnknown;
isNil {
    // (looked at once, before anybody can fire)
    private _foes = [east, (_town get "pos") getPos [120, 90], 5] call AIC_T_squad;
    [_c] call AIC_fnc_updateObjectives;
    _owner = _town get "owner";
    { deleteVehicle _x } forEach units _foes;
};
sleep 1;
[_id, _ok && { _owner isEqualTo west }, format ["twelve stored men hold their town against five who land in it (stored %1, owner %2)", _ok, _owner]] call AIC_T_check;
_town set ["owner", west];

// --- a gun is dug in there ----------------------------------------------------------------------------
private _gunPos = (_town get "pos") getPos [60, 90];
private _fort = createHashMapFromArray [["side", west], ["items", [["STATIC", "B_HMG_01_high_F", _gunPos, 90, ""]]], ["next", 0], ["objects", []], ["service", []], ["kind", "TOWN"], ["done", false]];
_town set ["fort", _fort];
_town set ["fortHeldSince", time - 1000];
_c set ["fortifyTime", -1e6];
_ok = [_town1, _town2] call _fnc_store;
[_c] call AIC_fnc_fortifyCycle;
sleep 1;
private _gun = (_fort get "objects") param [0, objNull];
private _awake = { (_x call _fnc_cache) isEqualTo [] } count [_town1, _town2];
[_id, _ok && { alive _gun } && { alive gunner _gun } && { (group gunner _gun) in [_town1, _town2] } && { _awake == 1 },
    format ["one of two stored squads comes back and mans a new gun (stored %1, gun %2, gunner %3, squads back %4)", _ok, typeOf _gun, gunner _gun, _awake]] call AIC_T_check;

// --- losses ---------------------------------------------------------------------------------------------
private _depotId = _depot get "id";
{ deleteVehicle _x } forEach ((units _worn) select [4, 2]);
sleep 0.5;
_ok = [_worn, _whole, _big] call _fnc_store;
private _made = [_c, _worn, _depotId] call AIC_fnc_refillGroup;
sleep 0.5;
[_id, _ok && { _made == 2 } && { ({ alive _x } count units _worn) == 6 } && { (_worn call _fnc_cache) isEqualTo [] },
    format ["a stored squad of 4 of 6 gets the 2 men it lacks (stored %1, %2 made, now %3)", _ok, _made, { alive _x } count units _worn]] call AIC_T_check;
private _r = _whole call _fnc_rec;
_r set ["refillDue", [_depotId, time]];
[_c] call AIC_fnc_recoverCycle;
[_id, !("refillDue" in _r) && { count (_whole call _fnc_cache) == 5 } && { count units _whole == 1 },
    format ["a stored squad that is whole waits for nobody (still due: %1, %2 stored)", "refillDue" in _r, count (_whole call _fnc_cache)]] call AIC_T_check;

// --- ammunition ------------------------------------------------------------------------------------------
[_c] call AIC_fnc_squadAmmoCycle;
{
    private _u = _x;
    private _own = (compatibleMagazines [primaryWeapon _u, "this"]) apply { toLowerANSI _x };
    { _u removeMagazine _x } forEach (((magazines _u) select { (toLowerANSI _x) in _own }) select [1]);
} forEach units _empty;
(_empty call _fnc_rec) deleteAt "ammoAt";
[_c] call AIC_fnc_squadAmmoCycle;
private _left = (_empty call _fnc_rec) getOrDefault ["ammo", 1];
_ok = [_empty] call _fnc_store;
_far set ["isBase", true]; // (now there is a store beside it)
[_c] call AIC_fnc_squadAmmoCycle;
_far set ["isBase", false];
sleep 0.5;
private _now = [_empty] call AIC_fnc_squadAmmo;
[_id, _ok && { _left < 0.5 } && { count units _empty == 6 } && { _now > 0.95 },
    format ["a stored squad with little ammunition is filled up at a base (stored %1, from %2 to %3, %4 men)", _ok, _left toFixed 2, _now toFixed 2, count units _empty]] call AIC_T_check;

// --- their vehicle and what they can do --------------------------------------------------------------------
private _depotPos = _depot get "pos";
private _car = createVehicle ["B_MRAP_01_hmg_F", _depotPos getPos [150, 0], [], 0, "NONE"];
private _stray = createVehicle ["B_MRAP_01_hmg_F", _depotPos getPos [150, 90], [], 0, "NONE"];
private _men = (units _owners) select { typeOf _x != "B_medic_F" && { _x isNotEqualTo leader _owners } };
(_men select 0) setVariable ["AIC_ownVehicle", _car];
(_men select 1) setUnitTrait ["engineer", true];
{ _x setUnitTrait ["medic", false] } forEach units _owners;
_ok = [_owners, _whole, _big] call _fnc_store;
_c set ["motorPool", createHashMapFromArray ([_car, _stray] apply { [hashValue _x, [_x, time - 1000]] })];
[_c] call AIC_fnc_towCycle;
private _taken = (_c getOrDefault ["workshop", []]) apply { _x get "veh" };
[_id, _ok && { !(_car in _taken) } && { _stray in _taken }, format ["the car of a stored squad is left to it, the one nobody owns gets a crew (stored %1, taken: its car %2, the other %3)", _ok, _car in _taken, _stray in _taken]] call AIC_T_check;
[_c, _owners, false] call AIC_fnc_setGroupSim;
sleep 0.5;
private _own = { (_x getVariable ["AIC_ownVehicle", objNull]) isEqualTo _car } count units _owners;
private _trades = ["engineer", "medic"] apply { private _t = _x; { _x getUnitTrait _t } count units _owners };
[_id, count units _owners == 5 && { _own == 1 } && { _trades isEqualTo [1, 0] }, format ["back again one of them still has it, and they can do what they could (%1 men, vehicle %2, engineers and medics %3)", count units _owners, _own, _trades]] call AIC_T_check;

// --- a crew out of a stored squad ----------------------------------------------------------------------------
private _fnc_job = { ((_c getOrDefault ["workshop", []]) select { (_x get "veh") isEqualTo _stray }) param [0, createHashMap] };
(call _fnc_job) set ["since", time - 1000];
[_c] call AIC_fnc_towCycle;
sleep 0.5;
private _crew = (call _fnc_job) getOrDefault ["men", []];
[_id, _crew isNotEqualTo [] && { count units _big == 9 - count _crew } && { (_big call _fnc_cache) isEqualTo [] },
    format ["the biggest squad gives it one though it was stored (%1 men go, %2 stay)", count _crew, count units _big]] call AIC_T_check;

// --- rooms ---------------------------------------------------------------------------------------------------
private _at = _village get "pos";
private _house = createVehicle ["Land_i_House_Big_02_V1_F", _at, [], 0, "CAN_COLLIDE"];
sleep 1;
private _fnc_rooms = { ((units _this) apply { _x getVariable ["AIC_buildingPos", []] }) select { _x isNotEqualTo [] } };
[_house1, _at, 60, [], false] call AIC_fnc_garrisonBuildings;
private _rooms1 = _house1 call _fnc_rooms;
_ok = [_house1] call _fnc_store;
// (a few times over: each time other rooms than before)
private _rooms2 = [];
for "_i" from 1 to 5 do {
    [_house2, _at, 60, [], false] call AIC_fnc_garrisonBuildings;
    { _rooms2 pushBackUnique _x } forEach (_house2 call _fnc_rooms);
};
private _both = { _x in _rooms1 } count _rooms2;
[_id, _ok && { count _rooms1 >= 2 } && { _both == 0 }, format ["another squad leaves the rooms of a stored one alone (stored %1, %2 and %3 of %4 rooms, %5 taken twice)", _ok, count _rooms1, count _rooms2, count (_house buildingPos -1), _both]] call AIC_T_check;
[_c, _house1, false] call AIC_fnc_setGroupSim;
sleep 0.5;
private _kept = { _x params ["_p", "_u"]; alive _u && { (group _u) isEqualTo _house1 } && { (_u getVariable ["AIC_buildingPos", []]) isEqualTo _p } } count (_house getVariable ["AIC_claims", []]);
[_id, _kept == count _rooms1 && { _kept > 0 }, format ["and has them again when it is back (%1 of %2)", _kept, count _rooms1]] call AIC_T_check;

// --- mines ------------------------------------------------------------------------------------------------------
((units _sappers) select 4) setUnitTrait ["engineer", true];
_ok = [_sappers] call _fnc_store;
private _mine = createMine ["ATMine", (_farm get "pos") getPos [150, 0], [], 0];
west revealMine _mine;
private _spots = [_c] call AIC_fnc_mineCycle;
sleep 0.5;
private _team = ((_c getOrDefault ["mineSpots", []]) param [0, createHashMap]) getOrDefault ["team", grpNull];
[_id, _ok && { _spots == 1 } && { count units _team == 3 } && { ((units _team) findIf { _x getUnitTrait "engineer" }) >= 0 } && { count units _sappers == 5 },
    format ["the engineer of a stored squad goes to clear a mine with two men (stored %1, %2 mined spots, %3 men go, %4 stay)", _ok, _spots, count units _team, count units _sappers]] call AIC_T_check;
deleteVehicle _mine;

// --- men who were sent out come home -------------------------------------------------------------------------------
private _half = ([_c, _pair, 2] call AIC_fnc_splitGroup) param [0, grpNull];
if (isNull _half) exitWith { [_id, false, "setup: a squad of eight was not split"] call AIC_T_check };
private _rP = _pair call _fnc_rec;
private _rH = _half call _fnc_rec;
_rH set ["task", "LOOKOUT"];
[_c] call AIC_fnc_teamCycle;
[_half, _hill] call _fnc_post;
// on their way back, for longer than a team stays a team
private _fnc_to = {
    params ["_dist"];
    private _p = (getPosATL leader _pair) getPos [_dist, 180];
    { _x setPosATL [(_p select 0) + 2 * _forEachIndex, _p select 1, 0] } forEach units _half;
};
[1500] call _fnc_to;
_half setVariable ["AIC_marching", true];
{ _x set ["teamTime", time - 5000] } forEach [_rP, _rH];
[_c] call AIC_fnc_teamCycle;
private _ids = [_rP, _rH] apply { _x getOrDefault ["teamId", 0] };
[_id, (_ids select 0) > 0 && { (_ids select 0) == (_ids select 1) }, format ["men sent out belong to their squad until they are back, however long it takes (teams %1)", _ids]] call AIC_T_check;
_half setVariable ["AIC_marching", nil];
[250] call _fnc_to;
_ok = [_pair, _half] call _fnc_store;
{ _x set ["teamTime", time - AIC_TEAM_MIN_APART - 10] } forEach [_rP, _rH];
[_c] call AIC_fnc_teamCycle;
sleep 1;
private _n = [_pair, _half] apply { { alive _x } count units _x };
[_id, _ok && { selectMax _n == 8 }, format ["both halves stored at posts 250 m apart in the same place: one squad again (stored %1, men %2)", _ok, _n]] call AIC_T_check;
deleteVehicle _house;
