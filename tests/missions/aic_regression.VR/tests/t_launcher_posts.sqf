// an anti-tank man of a garrison goes where he can see the enemy's vehicle (setting "launcherPosts",
// AIC_fnc_launcherPosts): a real squad in a house on open ground, a wall of containers in front of it, an armed APC
// 120 m behind the wall, and houses on either side from which it can be seen. Shots are counted, not orders: none
// with the setting off; on, he fires, and the next time from another place. Who may not fire does not stand in the
// vehicle's view for longer than AIC_TUBE_AIM s. (The scene is built so that the case comes about: when it does not,
// that is a failure, nothing is left out)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "TUBES";
private _pos = [2500, 3000] call AIC_T_at;
_pos = [_pos select 0, _pos select 1, 0];
private _c = [west, [["launcherPosts", false], ["cacheDistance", 0], ["fortifyObjectives", false], ["replanOnContact", false], ["garrisonLife", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _obj = [_c, _pos, "TubeFarm", 150, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _place = _pos getPos [120, 0];
_place = [_place select 0, _place select 1, 0];
private _along = 90;
private _threat = +_place;

// --- the scene: his house, the containers two high 12 m in front of it, the houses beside it ---------------
private _house = createVehicle ["Land_i_House_Big_02_V1_F", _pos, [], 0, "CAN_COLLIDE"];
private _built = [_house];
{
    private _at = _pos vectorAdd [_x, 14, 0];
    {
        private _box = createVehicle ["Land_Cargo40_grey_F", _at, [], 0, "CAN_COLLIDE"];
        _box allowDamage false;
        // (the long side across his front)
        (boundingBoxReal _box) params ["_a", "_b"];
        if (((_b select 1) - (_a select 1)) > ((_b select 0) - (_a select 0))) then { _box setDir 90 };
        _box setPosATL (_at vectorAdd [0, 0, _x]);
        _box enableSimulationGlobal false;
        _built pushBack _box;
    } forEach [0, 2.6];
} forEach [-12.2, 0, 12.2];
// Two houses on each side. The next one is within walking range along the same street.
private _beside = [[25, 0, 0], [-25, 0, 0], [44, 0, 0], [-44, 0, 0]] apply {
    createVehicle ["Land_i_House_Big_02_V1_F", _pos vectorAdd _x, [], 0, "CAN_COLLIDE"]
};
_built append _beside;
{ _x allowDamage false } forEach _built;
sleep 0.5;
private _fnc_clean = { { deleteVehicle _x } forEach _built };

private _fnc_line = {
    params ["_eye", "_at", "_man", ["_but", objNull]];
    (lineIntersectsSurfaces [_eye, (AGLToASL _at) vectorAdd [0, 0, 1.5], _man, _but, true, 1, "VIEW", "FIRE"]) isEqualTo []
};
// (as AIC_fnc_launcherPosts looks: the nearest AIC_TUBE_TRY places round him, more than 4 m from the one he fired from,
// none far from his leader)
private _fnc_places = {
    params ["_from"];
    private _all = [];
    { _all append (([_x] call AIC_fnc_freePositions) select { _x distance2D _from < AIC_TUBE_WALK && { _x distance _from > 4 } && { _x distance2D (leader _g) < AIC_TUBE_LEAD } }) } forEach (nearestObjects [_from, ["House", "Building"], AIC_TUBE_WALK, true]);
    private _order = [];
    { _order pushBack [_x distance2D _from, _forEachIndex] } forEach _all;
    _order sort true;
    (_order select [0, AIC_TUBE_TRY - 5]) apply { _all select (_x select 1) }
};
// (nor do they see its roof, its bow or its stern: who sees a corner of it fires with the setting off as well)
private _fnc_seen = {
    params ["_at", "_dir"];
    private _parts = [_at, _at getPos [3.5, _dir], _at getPos [3.5, _dir + 180]];
    (_tubes findIf {
        private _u = _x;
        (_parts findIf {
            private _p = _x;
            // (_fnc_line looks 1.5 m above the place: 0.8, 1.5 and 2.7 m)
            ([-0.7, 0, 1.2] findIf { [eyePos _u, [_p select 0, _p select 1, _x], _u] call _fnc_line }) >= 0
        }) >= 0
    }) >= 0
};
// (each house beside it turned so that most of its places see the vehicle)
private _turned = _beside apply {
    private _h = _x;
    // Give the outer houses the same viewing angle to the APC as their neighbours.
    private _near = _beside select (parseNumber (((getPosATL _h) select 0) < (_pos select 0)));
    private _offset = (_h getDir _place) - (_near getDir _place);
    private _best = [-1, 0];
    {
        _h setDir (_x + _offset);
        sleep 0.1;
        private _n = { [(AGLToASL _x) vectorAdd [0, 0, AIC_VIEW_EYE], _place, objNull] call _fnc_line } count ([_h] call AIC_fnc_freePositions);
        if (_n > (_best select 0)) then { _best = [_n, _x + _offset] };
    } forEach [0, 45, 90, 135, 180, 225, 270, 315];
    _h setDir (_best select 1);
    _best
};
sleep 0.2;

// --- the squad in his house, the man with the launcher on the lowest place ---------------------------------
private _g = [west, _pos getPos [15, 180], 8] call AIC_T_realSquad;
// (one man has the launcher: a rocket that hits his own window frame ends all that follows)
{ _x allowDamage false } forEach (units _g);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") get (hashValue _g);
{ _rec set _x } forEach [
    ["task", "DEFEND"], ["objective", _obj get "id"], ["taskPos", _pos], ["home", _obj get "id"], ["garrisonToken", _g getVariable ["AIC_orderToken", 0]], ["garrisonDone", true]
];
private _tubes = (units _g) select { _x isNotEqualTo (leader _g) && { ([_x] call AIC_fnc_rocketsLeft) > 0 } && { ([_g, [_x]] call AIC_fnc_airDefence) == 0 } };
[_id, count _tubes == 1, format ["%1 men with a launcher, and their rockets: %2", count _tubes, _tubes apply { [secondaryWeapon _x, [_x] call AIC_fnc_rocketsLeft] }]] call AIC_T_check;
if (_tubes isEqualTo []) exitWith { call _fnc_clean };
private _man = _tubes select 0;
private _low = [];
{ _low pushBack [_x select 2, _forEachIndex] } forEach (_house buildingPos -1);
_low sort true;
private _in = _low apply { (_house buildingPos -1) select (_x select 1) };
{
    private _p = _in param [_forEachIndex, []];
    if (_p isEqualTo []) then { _x setPosATL (_pos getPos [14 + _forEachIndex, 180]); doStop _x; continue };
    { _x params ["_u", "_k", "_v"]; _u setVariable [_k, _v] } forEach [[_x, "AIC_buildingPos", _p], [_x, "AIC_building", _house], [_x, "AIC_garrisonSpot", _p], [_x, "AIC_garrisonStance", "UP"]];
    [_house, _x, _p] call AIC_fnc_claimPos;
    _x setPosATL _p;
    doStop _x;
} forEach ([_man] + ((units _g) - [_man]));
// (a man who has just been sent off can stand at his old place again a moment after setPosATL)
private _fnc_astray = { (units _g) select { private _s = _x getVariable ["AIC_garrisonSpot", []]; _s isNotEqualTo [] && { ((ASLToAGL getPosASL _x) distance _s) > 3 } } };
for "_i" from 1 to 8 do {
    sleep 0.25;
    { _x setPosATL (_x getVariable "AIC_garrisonSpot"); doStop _x } forEach (call _fnc_astray);
};
sleep 1;
[_id, !(_man in (call _fnc_astray)), format ["setup: he stands at his place, %1 m from it", (_man distance (_man getVariable ["AIC_garrisonSpot", [0, 0, 0]])) toFixed 1]] call AIC_T_check;

// (what the test needs: he sees no part of it, three of the places he would look at do, and from the first of
// them another one, for the second rocket)
private _see = ([getPosATL _man] call _fnc_places) select { [(AGLToASL _x) vectorAdd [0, 0, AIC_VIEW_EYE], _place, _man] call _fnc_line };
private _more = if (_see isEqualTo []) then { 0 } else { { [(AGLToASL _x) vectorAdd [0, 0, AIC_VIEW_EYE], _place, _man] call _fnc_line } count ([_see select 0] call _fnc_places) };
private _hidden = !([_place, _along] call _fnc_seen);
[_id, _hidden && { count _see >= 3 } && { _more > 0 }, format ["setup: he does not see where it will stand (%1), %2 places round him do, %3 round the first of these; the houses beside his [places that see it, turned by]: %4", _hidden, count _see, _more, _turned]] call AIC_T_check;
if (!_hidden || { count _see < 3 } || { _more == 0 }) exitWith { call _fnc_clean };

(["O_APC_Wheeled_02_rcws_v2_F", _place] call AIC_T_veh) params ["_apc", "_apcG"];
_apc allowDamage false;
_apc setDir _along;
_apc setPosATL _place;
_apc setVectorUp (surfaceNormal _place);
_apc setFuel 0;
_apcG setCombatMode "BLUE";
_apcG allowFleeing 0;
{
    private _u = _x;
    _u allowDamage false;
    { _u disableAI _x } forEach ["TARGET", "AUTOTARGET", "MOVE", "FSM"];
} forEach (crew _apc);
_g setCombatMode "YELLOW";
_g allowFleeing 0;

// every rocket: [man, where he fired from, when, his eyes, m from the place he was sent to (-1: not sent), building, post]
AIC_T_rockets = [];
{
    _x addEventHandler ["Fired", {
        params ["_u", "_w"];
        if (_w isNotEqualTo (secondaryWeapon _u)) exitWith {};
        private _spot = _u getVariable ["AIC_buildingPos", []];
        private _off = if (isNull (_u getVariable ["AIC_tankPost", objNull]) || { count _spot < 3 }) then { -1 } else { (ASLToAGL getPosASL _u) distance _spot };
        AIC_T_rockets pushBack [_u, getPosATL _u, time, eyePos _u, _off, _u getVariable ["AIC_building", objNull], _spot];
    }];
} forEach (units _g);
sleep 3;
[_id, (_apc distance2D _place) < 2 && { ((vectorUp _apc) select 2) > 0.8 } && { ((crew _apc) findIf { alive _x }) >= 0 }, format ["setup: the APC stands behind the wall, %1 m from where it was put, upright %2", (_apc distance2D _place) toFixed 1, ((vectorUp _apc) select 2) toFixed 2]] call AIC_T_check;
if ((_apc distance2D _place) >= 2) exitWith { AIC_T_rockets = nil; call _fnc_clean };
private _fnc_look = {
    _c set ["knownEnemies", [createHashMapFromArray [
        ["pos", +_place], ["seenPos", +_place], ["posObj", _apc], ["known", [_apc]], ["type", "MECH"], ["power", 6], ["count", 3], ["side", east], ["lastSeen", time], ["airborne", false], ["group", _apcG]
    ]]];
    _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
    [_c] call AIC_fnc_launcherPosts
};
// until so many rockets are out, or the time is up: [men sent, s]
private _fnc_phase = {
    params ["_max", "_want"];
    private _t = time;
    private _sent = 0;
    private _next = 0;
    waitUntil {
        sleep 1;
        if (time > _next) then {
            _next = time + 10;
            _sent = _sent + (call _fnc_look);
            [_g, _rec, _pos, 120, _threat, false] call AIC_fnc_monitorGarrison;
        };
        count AIC_T_rockets >= _want || { time - _t > _max }
    };
    [_sent, round (time - _t)]
};

// --- off ----------------------------------------------------------------------------------------------
([30, 1] call _fnc_phase) params ["_sentOff"];
private _off = count AIC_T_rockets;
[_id, _sentOff == 0 && { _off == 0 }, format ["off: an APC %1 m away that no launcher sees, %2 rockets in 30 s", round (_man distance2D _place), _off]] call AIC_T_check;

// --- on -----------------------------------------------------------------------------------------------
_set set ["launcherPosts", true];
// (one job may take AIC_TUBE_TIME s, a man who does not fire from his first place is sent to another one)
([AIC_TUBE_TIME + 120, _off + 1] call _fnc_phase) params ["_sent", "_s"];
private _who = (units _g) select { !isNull (_x getVariable ["AIC_tankPost", objNull]) };
[_id, _sent >= 1 && { count _who <= 1 }, format ["on: a man is sent (%1 times), one at a time", _sent]] call AIC_T_check;
private _how = if (_who isEqualTo []) then { "nobody on his way" } else {
    private _u = _who select 0;
    format ["he is %1 m from his place, sees it: %2", ((ASLToAGL getPosASL _u) distance (_u getVariable ["AIC_buildingPos", [0, 0, 0]])) toFixed 1, [eyePos _u, _place, _u, _apc] call _fnc_line]
};
private _n = count AIC_T_rockets;
[_id, _n > _off, format ["on: the first rocket after %1 s (%2)", _s, _how]] call AIC_T_check;
if (_n > _off) then {
    (AIC_T_rockets select _off) params ["_u", "_from", "", "_eyes", "_at"];
    // (not from wherever he came by it in the fight: from the place he was sent to)
    [_id, _u in _tubes && { [_eyes, _place, _u, _apc] call _fnc_line } && { _at >= 0 && { _at < 3 } }, format ["from a place with a clear line to it, %1 m away; %2 m from the place he was sent to (-1: not sent)", round (_from distance2D _place), _at toFixed 1]] call AIC_T_check;
    // F43: a reload fits between two commander cycles. No orders until then.
    sleep 10;
    [_id, count AIC_T_rockets == _off + 1, "no second rocket while waiting for another post"] call AIC_T_check;
    [_id, (unitCombatMode _u) isEqualTo "BLUE" && { (combatMode _g) isEqualTo "YELLOW" }
        && { !(_u checkAIFeature "TARGET") } && { !(_u checkAIFeature "AUTOTARGET") },
        "only the launcher holds fire between posts"] call AIC_T_check;
    // Simulate a stored squad occupying every other post for one search, then free them again.
    private _holder = leader _g;
    private _taken = [];
    private _before = time;
    {
        private _house = _x;
        {
            _taken pushBack _x;
            _holder setVariable ["AIC_storedPos", _taken];
            [_house, _holder, _x] call AIC_fnc_claimPos;
        } forEach ([_house] call AIC_fnc_freePositions);
    } forEach ([_house] + _beside);
    private _orders = call _fnc_look;
    _holder setVariable ["AIC_storedPos", nil];
    [_id, _orders == 0 && { ((_u getVariable ["AIC_tubeHold", []]) param [2, -1]) >= _before }
        && { (unitCombatMode _u) isEqualTo "BLUE" }, "no window free: the search renews the hold on fire"] call AIC_T_check;
    // --- the next one from somewhere else
    ([AIC_TUBE_TIME + 120, _n + 1] call _fnc_phase) params ["", "_later"];
    private _two = count AIC_T_rockets > _n;
    private _moved = if (_two) then { ((AIC_T_rockets select (_n - 1)) select 1) distance ((AIC_T_rockets select _n) select 1) } else { 0 };
    private _at = if (_two) then { (AIC_T_rockets select _n) select 4 } else { -1 };
    [_id, _two && { _moved > 3 } && { _at >= 0 && { _at < 3 } }, format ["a second rocket after %1 s: %2, %3 m from where the first came from, %4 m from the place he was sent to (-1: not sent)", _later, _two, round _moved, _at toFixed 1]] call AIC_T_check;
};
if (_sent == 0) exitWith { AIC_T_rockets = nil; call _fnc_clean };
// --- they may not fire: nobody stays standing in its view --------------------------------------------------
_g setCombatMode "BLUE";
// Give the watcher time to see the shot before replenishing the ammunition it counts.
private _deadline = time + 5;
waitUntil { sleep 0.1; isNull (_man getVariable ["AIC_tankPost", objNull]) || { time >= _deadline } };
private _lastShot = _man getVariable ["AIC_tubeSpot", []];
private _fired = count AIC_T_rockets;
// The two live shots above test movement. Start the separate hold-fire trial
// at the first proven window. Otherwise an obstructed walk can use the entire
// observation period without ever exposing the man to the APC.
if (_fired > _off + 1) then {
    (AIC_T_rockets select _off) params ["", "_from", "", "", "", "_building", "_spot"];
    if (!isNull _building && {_spot isNotEqualTo []}) then {
        doStop _man;
        _man setPosATL _from;
        _man setDir (_from getDir _place);
        _man setUnitPos "UP";
        _man setVariable ["AIC_building", _building];
        _man setVariable ["AIC_buildingPos", _spot];
        _man setVariable ["AIC_garrisonSpot", _spot];
        _man setVariable ["AIC_garrisonPos", nil];
        _man setVariable ["AIC_garrisonHalt", nil];
        [_building, _man, _spot] call AIC_fnc_claimPos;
        sleep 1;
    };
};
// (who has none left is not sent)
{ if (alive _x && { ([_x] call AIC_fnc_rocketsLeft) == 0 }) then { _x addMagazine ((compatibleMagazines secondaryWeapon _x) select 0) } } forEach _tubes;
private _t = time;
private _next = 0;
private _stood = 0; // the longest time upright, sent for it and in its view
private _since = createHashMap;
private _jobs = 0;
waitUntil {
    sleep 1;
    if (time > _next) then {
        _next = time + 10;
        { _x setVariable ["AIC_tubeNone", nil] } forEach (units _g);
        _jobs = _jobs + (call _fnc_look);
        [_g, _rec, _pos, 120, _threat, false] call AIC_fnc_monitorGarrison;
    };
    {
        if (alive _x && { !isNull (_x getVariable ["AIC_tankPost", objNull]) } && { (abs (speed _x)) < 1 } && { ([_x, "VIEW", _apc] checkVisibility [eyePos _x, (getPosASL _apc) vectorAdd [0, 0, 1.5]]) > AIC_TUBE_VIEW }) then {
            _stood = _stood max (time - (_since getOrDefault [hashValue _x, time, true]));
        } else { _since deleteAt (hashValue _x) };
    } forEach (units _g);
    time - _t > 130
};
[_id, _jobs > 0 && { _stood > 5 } && { _stood < AIC_TUBE_AIM + 6 }, format ["not allowed to fire: %1 jobs in 130 s, the longest time in its view %2 s", _jobs, round _stood]] call AIC_T_check;
[_id, _lastShot isNotEqualTo [] && {count AIC_T_rockets == _fired} && {(_man getVariable ["AIC_tubeSpot", []]) isEqualTo _lastShot},
    "aiming without firing preserves the last actual firing position"] call AIC_T_check;
// Cancellation must release any active watch without overriding the squad's new order.
_set set ["launcherPosts", false];
private _until = time + 5;
waitUntil {
    sleep 0.1;
    (isNull (_man getVariable ["AIC_tankPost", objNull]) && { isNil { _man getVariable "AIC_tubeHold" } }) || { time >= _until }
};
[_id, isNull (_man getVariable ["AIC_tankPost", objNull]) && { isNil { _man getVariable "AIC_tubeHold" } }
    && { (unitCombatMode _man) isEqualTo "BLUE" } && { _man checkAIFeature "TARGET" } && { _man checkAIFeature "AUTOTARGET" },
    "switching off the watch restores targeting and respects the squad's hold-fire order"] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|INFO|rockets [who, m from the APC, at]: %2", _id, AIC_T_rockets apply { [name (_x select 0), round ((_x select 1) distance2D _place), round (_x select 2)] }];
AIC_T_rockets = nil;
call _fnc_clean;
