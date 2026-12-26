// who gets which place in a garrison (setting "rolePosts", AIC_fnc_manRole): a real squad of eight with
// two machine guns to man, the threat in the east. Riflemen take the guns, a marksman or a rifleman
// stands sentry. Without guns, the threat on four sides in turn: the machine gunner and the man with the
// launcher are the first in their houses, who choose their window, and look nearer to the threat than the others.
// Then a gun is empty beside a machine gunner, with a rifleman 25 m farther away
private _id = "ROLES";
private _date = date;
setDate [2035, 6, 21, 12, 0]; // (at night twice the sentries)
private _loc = (nearestLocations [[14000, 18700, 0], ["NameCity"], 3000]) param [0, locationNull];
if (isNull _loc) exitWith { setDate _date; [_id, "no town there on this map"] call AIC_T_skip };
private _c = locationPosition _loc;
_c = [_c select 0, _c select 1, 0];
private _on = [west, [["cacheDistance", 0], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _fnc_diff = { params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180) };

private _g = [west, _c, 8] call AIC_T_realSquad;
private _roles = (units _g) apply { [_x] call AIC_fnc_manRole };
[_id, _roles isEqualTo ["RIFLE", "RIFLE", "LAUNCHER", "MEDIC", "MG", "RIFLE", "RIFLE", "MARKSMAN"], format ["what the men of a squad are: %1", _roles]] call AIC_T_check;

private _guns = [60, 200] apply {
    private _at = _c getPos [40, _x];
    private _p = _at findEmptyPosition [0, 15, "B_HMG_01_high_F"];
    createVehicle ["B_HMG_01_high_F", if (_p isEqualTo []) then { _at } else { _p }, [], 0, "NONE"]
};
// The order looks up the guns with nearEntities. Wait for both new objects to appear in that query.
private _until = time + 5;
private _nearby = [];
waitUntil {
    sleep 0.1;
    _nearby = _c nearEntities [["StaticWeapon"], 150];
    (_guns findIf { !(_x in _nearby) }) < 0 || { time >= _until }
};
[_id, (_guns findIf { !alive _x || { !isNull gunner _x } || { (_x distance2D _c) > 140 } || { !(_x in _nearby) } }) < 0,
    format ["setup: two empty guns [metres from centre, damage, found] %1", _guns apply { [round (_x distance2D _c), damage _x, _x in _nearby] }]] call AIC_T_check;
private _threat = _c getPos [700, 90];
[_g, _c, 150, _threat, true, 90] call AIC_fnc_garrisonBuildings;
private _fnc_who = {
    params ["_role"];
    private _i = (units _g) findIf { ([_x] call AIC_fnc_manRole) isEqualTo _role };
    (units _g) select _i
};
private _gunners = (units _g) select { alive (_x getVariable ["AIC_gunnerOf", objNull]) };
private _sentries = (units _g) select { _x getVariable ["AIC_sentry", false] };
{
    private _spot = _x getVariable ["AIC_buildingPos", []];
    diag_log text format ["AIC_TEST|%1|INFO|%2: gun %3, sentry %4, house %5, %6 m up, looks %7", _id, [_x] call AIC_fnc_manRole, _x in _gunners, _x in _sentries,
        typeOf (_x getVariable ["AIC_building", objNull]), if (_spot isEqualTo []) then { -1 } else { round (((AGLToASL _spot) select 2) - getTerrainHeightASL _spot) }, _x getVariable ["AIC_garrisonWatch", -1]];
} forEach (units _g);
[_id, count _gunners == 2 && { (_gunners findIf { ([_x] call AIC_fnc_manRole) isNotEqualTo "RIFLE" }) < 0 }, format ["at the guns: %1", _gunners apply { [_x] call AIC_fnc_manRole }]] call AIC_T_check;
[_id, _sentries isNotEqualTo [] && { (_sentries findIf { !(([_x] call AIC_fnc_manRole) in ["MARKSMAN", "RIFLE"]) }) < 0 }, format ["on watch: %1", _sentries apply { [_x] call AIC_fnc_manRole }]] call AIC_T_check;
{ deleteVehicle _x } forEach (_guns + units _g);
deleteGroup _g;
sleep 0.5;

// --- who chooses his window first --------------------------------------------------------------------------------
private _late = [];
private _front = [];
private _others = [];
{
    private _dir = _x;
    _g = [west, _c, 8] call AIC_T_realSquad;
    [_g, _c, 150, _c getPos [700, _dir], false, _dir] call AIC_fnc_garrisonBuildings;
    {
        private _man = _x;
        private _role = [_man] call AIC_fnc_manRole;
        private _watch = _man getVariable ["AIC_garrisonWatch", -1];
        private _b = _man getVariable ["AIC_building", objNull];
        if (_man getVariable ["AIC_sentry", false]) then { continue };
        if (_role in ["MG", "LAUNCHER"]) then {
            // (the list of a house is in the order in which they came)
            private _claims = ([_b] call AIC_fnc_claimPos) select { !((_x select 1) getVariable ["AIC_sentry", false]) };
            if (_watch < 0 || { ((_claims param [0, []]) param [1, objNull]) isNotEqualTo _man }) then { _late pushBack [_role, _dir] };
            _front pushBack round ([_watch, _dir] call _fnc_diff);
        } else {
            if (_watch >= 0) then { _others pushBack round ([_watch, _dir] call _fnc_diff) };
        };
    } forEach (units _g);
    { deleteVehicle _x } forEach (units _g);
    deleteGroup _g;
    sleep 0.5;
} forEach [0, 90, 180, 270];
private _fnc_mean = { params ["_l"]; private _s = 0; { _s = _s + _x } forEach _l; _s / ((count _l) max 1) };
[_id, count _front == 8 && { _late isEqualTo [] }, format ["machine gunner and launcher have the first window of a house (not: %1)", _late]] call AIC_T_check;
[_id, ([_front] call _fnc_mean) < 75 && { ([_front] call _fnc_mean) < ([_others] call _fnc_mean) }, format ["they look %1 deg off the threat, the others %2", _front, _others]] call AIC_T_check;

// --- the next man for an empty gun ------------------------------------------------------------------------------
private _obj = [_on, _c, text _loc, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _c, 8] call AIC_T_realSquad;
sleep 1;
[_on] call AIC_fnc_registerGroups;
[_on] call AIC_fnc_updateGroups;
private _rec = (_on get "groupData") get (hashValue _g);
{ _rec set _x } forEach [["task", "DEFEND"], ["objective", _obj get "id"], ["taskPos", _c], ["home", _obj get "id"]];
private _gun = createVehicle ["B_HMG_01_high_F", _c getPos [30, 0], [], 0, "NONE"];
private _at = getPosATL _gun;
// (on free ground, not into a house: the first bearing with a place there)
private _fnc_spot = {
    params ["_far", "_dir"];
    private _p = _at getPos [_far, _dir];
    for "_i" from 0 to 35 do {
        private _free = (_at getPos [_far, _dir + 10 * _i]) findEmptyPosition [0, 4, "B_Soldier_F"];
        if (_free isNotEqualTo []) exitWith { _p = _free };
    };
    [_p select 0, _p select 1, 0]
};
{ _x disableAI "MOVE"; _x setPosATL ([90, 45 * _forEachIndex] call _fnc_spot) } forEach (units _g);
private _mg = ["MG"] call _fnc_who;
_mg setPosATL ([10, 0] call _fnc_spot);
private _rifle = (units _g) select 1;
_rifle setPosATL ([35, 180] call _fnc_spot);
sleep 1;
private _near = (units _g) select { alive _x && { (_x distance _gun) < 60 } };
[_id, alive _gun && { alive leader _g } && { (leader _g) isNotEqualTo _rifle } && { count _near == 2 } && { _mg in _near } && { _rifle in _near } && { (_mg distance _gun) < 20 } && { (_rifle distance _gun) < 45 },
    format ["setup: the machine gunner %1 m from the gun, a rifleman %2, %3 men within 60 m, %4 alive", round (_mg distance _gun), round (_rifle distance _gun), count _near, { alive _x } count units _g]] call AIC_T_check;
private _man = [_on, _obj, _gun] call AIC_fnc_manGun;
[_id, _man isEqualTo _rifle, format ["an empty gun gets a %1 from %2 m, the machine gunner stood 10 m away", if (isNull _man) then { "nobody" } else { [_man] call AIC_fnc_manRole }, round (_man distance2D _at)]] call AIC_T_check;
deleteVehicle _gun;
setDate _date;
