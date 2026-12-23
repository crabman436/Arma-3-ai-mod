// an anti-tank man of a garrison goes where he can see the enemy's vehicle (setting "launcherPosts",
// AIC_fnc_launcherPosts): a real squad in the houses of Kavala, an armed APC on a street none of its
// launchers can see, though other houses near them can. Shots are counted, not orders: none with the
// setting off; on, he fires, and the next time from another place. Who may not fire does not stand in the
// vehicle's view for longer than AIC_TUBE_AIM s
#include "\z\aic\addons\main\script_component.hpp"

private _id = "TUBES";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _c = [west, [["launcherPosts", false], ["cacheDistance", 0], ["fortifyObjectives", false], ["replanOnContact", false], ["garrisonLife", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _obj = [_c, _pos, text _loc, 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _pos, 8] call AIC_T_realSquad;
// (one man has the launcher: a rocket that hits his own window frame, or a fall when he is put in his house, ends all that follows)
{ _x allowDamage false } forEach (units _g);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") get (hashValue _g);
private _threat = _pos getPos [600, 90];
{ _rec set _x } forEach [
    ["task", "DEFEND"], ["objective", _obj get "id"], ["taskPos", _pos], ["home", _obj get "id"], ["garrisonToken", _g getVariable ["AIC_orderToken", 0]]
];
[_g, _pos, 120, _threat, false, 90] call AIC_fnc_garrisonBuildings;
// (their walk is not what this is about)
{
    private _p = _x getVariable ["AIC_buildingPos", []];
    if (_p isNotEqualTo []) then { _x setPosATL _p; _x setVariable ["AIC_garrisonSpot", _p] };
    _x setVariable ["AIC_garrisonPos", nil];
    doStop _x;
} forEach (units _g);
_rec set ["garrisonDone", true];
// (a man who has just been sent off can stand at his old place again a moment after setPosATL)
private _fnc_astray = { (units _g) select { private _s = _x getVariable ["AIC_garrisonSpot", []]; _s isNotEqualTo [] && { ((ASLToAGL getPosASL _x) distance _s) > 3 } } };
for "_i" from 1 to 8 do {
    sleep 0.25;
    { _x setPosATL (_x getVariable "AIC_garrisonSpot"); doStop _x } forEach (call _fnc_astray);
};
sleep 1;
private _tubes = (units _g) select { _x isNotEqualTo (leader _g) && { ([_x] call AIC_fnc_rocketsLeft) > 0 } && { ([_g, [_x]] call AIC_fnc_airDefence) == 0 } };
[_id, _tubes isNotEqualTo [], format ["%1 men with a launcher, and their rockets: %2", count _tubes, _tubes apply { [secondaryWeapon _x, [_x] call AIC_fnc_rocketsLeft] }]] call AIC_T_check;
if (_tubes isEqualTo []) exitWith {};
private _astray = (call _fnc_astray) arrayIntersect _tubes;
[_id, _astray isEqualTo [], format ["setup: they stand at their places (%1 do not)", count _astray]] call AIC_T_check;
if (_astray isNotEqualTo []) exitWith {};

// a street that none of them sees, and that several places within 60 m of the first one do
private _fnc_line = {
    params ["_eye", "_at", "_man", ["_but", objNull]];
    (lineIntersectsSurfaces [_eye, (AGLToASL _at) vectorAdd [0, 0, 1.5], _man, _but, true, 1, "VIEW", "FIRE"]) isEqualTo []
};
private _man = _tubes select 0;
// (as AIC_fnc_launcherPosts looks: the nearest AIC_TUBE_TRY places round him, none far from his leader)
private _fnc_places = {
    params ["_from"];
    private _all = [];
    { _all append (([_x] call AIC_fnc_freePositions) select { _x distance2D _from < AIC_TUBE_WALK && { _x distance _from > 6 } && { _x distance2D (leader _g) < AIC_TUBE_LEAD } }) } forEach (nearestObjects [_from, ["House", "Building"], AIC_TUBE_WALK, true]);
    private _order = [];
    { _order pushBack [_x distance2D _from, _forEachIndex] } forEach _all;
    _order sort true;
    (_order select [0, AIC_TUBE_TRY - 5]) apply { _all select (_x select 1) }
};
// (the vehicle stands along the street: is there room for it, 3.4 x 8.6 m, between the houses?)
private _fnc_room = {
    params ["_at", "_dir"];
    private _corners = [[-1.7, 4.3], [1.7, 4.3], [1.7, -4.3], [-1.7, -4.3]] apply { (_at getPos [_x select 1, _dir]) getPos [_x select 0, _dir + 90] };
    ([[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]] findIf {
        private _a = _corners select (_x select 0);
        private _b = _corners select (_x select 1);
        ([0.8, 2] findIf {
            (lineIntersectsSurfaces [[_a select 0, _a select 1, (getTerrainHeightASL _a) + _x], [_b select 0, _b select 1, (getTerrainHeightASL _b) + _x], objNull, objNull, true, 1, "GEOM", "FIRE"]) isNotEqualTo []
        }) >= 0
    }) < 0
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
private _spots = [getPosATL _man] call _fnc_places;
private _place = [];
private _along = 0;
{
    private _at = getPosATL _x;
    (getRoadInfo _x) params ["", "", "_ped", "", "", "", "_beg", "_end", ["_bridge", false]];
    _along = _beg getDir _end;
    if (_ped || { _bridge } || { _at distance2D _man < 90 } || { !([_at, _along] call _fnc_room) } || { [_at, _along] call _fnc_seen }) then { continue };
    private _see = _spots select { [(AGLToASL _x) vectorAdd [0, 0, AIC_VIEW_EYE], _at, _man] call _fnc_line };
    if (count _see < 3) then { continue };
    // (and from the first of them another one, for the second rocket)
    if ((([_see select 0] call _fnc_places) findIf { [(AGLToASL _x) vectorAdd [0, 0, AIC_VIEW_EYE], _at, _man] call _fnc_line }) >= 0) then { _place = [_at select 0, _at select 1, 0]; break };
} forEach ((_man nearRoads 260) select [0, 400]);
if (_place isEqualTo []) exitWith { [_id, "no street there that only other houses see"] call AIC_T_skip };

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

// every rocket: [man, where he fired from, when, his eyes]
AIC_T_rockets = [];
{
    _x addEventHandler ["Fired", {
        params ["_u", "_w"];
        if (_w isEqualTo (secondaryWeapon _u)) then { AIC_T_rockets pushBack [_u, getPosATL _u, time, eyePos _u] };
    }];
} forEach (units _g);
sleep 3;
[_id, (_apc distance2D _place) < 2 && { ((vectorUp _apc) select 2) > 0.8 } && { ((crew _apc) findIf { alive _x }) >= 0 }, format ["setup: the APC stands in the street, %1 m from where it was put, upright %2", (_apc distance2D _place) toFixed 1, ((vectorUp _apc) select 2) toFixed 2]] call AIC_T_check;
if ((_apc distance2D _place) >= 2) exitWith { AIC_T_rockets = nil };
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
[_id, _sentOff == 0 && { _off == 0 }, format ["off: an APC %1 m away on a street no launcher sees, %2 rockets in 30 s", round (_man distance2D _place), _off]] call AIC_T_check;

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
    (AIC_T_rockets select _off) params ["_u", "_from", "", "_eyes"];
    [_id, _u in _tubes && { [_eyes, _place, _u, _apc] call _fnc_line }, format ["from a place with a clear line to it, %1 m away", round (_from distance2D _place)]] call AIC_T_check;
    // --- the next one from somewhere else
    ([AIC_TUBE_TIME + 120, _n + 1] call _fnc_phase) params ["", "_later"];
    private _two = count AIC_T_rockets > _n;
    private _moved = if (_two) then { ((AIC_T_rockets select (_n - 1)) select 1) distance ((AIC_T_rockets select _n) select 1) } else { 0 };
    [_id, _two && { _moved > 3 }, format ["a second rocket after %1 s: %2, %3 m from where the first came from", _later, _two, round _moved]] call AIC_T_check;
};
if (_sent == 0) exitWith { AIC_T_rockets = nil };
// --- they may not fire: nobody stays standing in its view --------------------------------------------------
_g setCombatMode "BLUE";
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
diag_log text format ["AIC_TEST|%1|INFO|rockets [who, m from the APC, at]: %2", _id, AIC_T_rockets apply { [name (_x select 0), round ((_x select 1) distance2D _place), round (_x select 2)] }];
AIC_T_rockets = nil;
