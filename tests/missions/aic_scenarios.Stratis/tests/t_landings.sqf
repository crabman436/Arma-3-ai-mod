// R04: transport helicopters land with two squads aboard at eight places of the
// island at once. Every contact, every hit and the last seconds before a loss
// are logged. More rounds: AIC_T_ROUNDS (default 1, about 4 minutes each)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "LANDINGS";
private _cls = "B_Heli_Transport_03_F";
private _rounds = missionNamespace getVariable ["AIC_T_ROUNDS", 1];
private _fields = call AIC_fnc_airfields;
if (_fields isEqualTo []) exitWith { [_id, "no airfield on this map"] call AIC_T_skip; };
private _af = +((_fields select 0) select 1);
_af = [_af select 0, _af select 1, 0];
if ((markerShape "aic_base_west") isEqualTo "") then {
    private _m = createMarker ["aic_base_west", _af];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [300, 300];
};
// the place of the loss first, then others well apart
private _tgts = [_af getPos [3000, 45]];
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    if (!surfaceIsWater _p && { (_p distance2D _af) > 2200 } && { (_tgts findIf { (_x distance2D _p) < 700 }) < 0 }) then { _tgts pushBack _p; };
} forEach (nearestLocations [_af, ["NameVillage", "NameCity", "NameLocal", "Hill", "NameMarine"], 5500]);
// flat land round the airfield, 45 m apart (part of it is a beach)
private _pads = [];
for "_r" from 0 to 450 step 25 do {
    for "_a" from 0 to 345 step 15 do {
        private _p = _af getPos [_r, _a];
        if ((_pads findIf { (_x distance2D _p) < 45 }) < 0 && { !surfaceIsWater _p } && { (getTerrainHeightASL _p) > 2 } && { !(_p isFlatEmpty [14, -1, 0.12, 14, 0, false, objNull] isEqualTo []) }) then { _pads pushBack [_p select 0, _p select 1, 0]; };
    };
};
private _n = 8 min count _tgts min count _pads;
if (_n < 4) exitWith { [_id, format ["only %1 places to start from", count _pads]] call AIC_T_skip; };
private _fnc_track = {
    params ["_h"];
    format ["%1 m up, %2 m/s down, %3 km/h, tilt %4 deg, ground %5 deg, damage %6", ((getPosATL _h) select 2) toFixed 1, (-((velocity _h) select 2)) toFixed 1, round (vectorMagnitude [(velocity _h) select 0, (velocity _h) select 1, 0] * 3.6),
        round (acos (((vectorUp _h) select 2) min 1)), round (acos (((surfaceNormal (getPosATL _h)) select 2) min 1)), (damage _h) toFixed 2]
};
AIC_T_track = _fnc_track;
private _flights = 0;
private _lost = 0;
private _landed = 0;
private _menLost = 0;
private _hurt = 0;
private _apart = 1e9;
for "_round" from 1 to _rounds do {
    private _c = [west, [["useParadrop", false], ["useAirlift", false], ["useFastRope", false], ["fortifyObjectives", false], ["cacheDistance", 0], ["heliTransportDistance", 1500], ["transportMinDistance", 1000]]] call AIC_T_cmd;
    private _gd = _c get "groupData";
    private _jobs = [];
    for "_i" from 0 to _n - 1 do {
        // later rounds go to the next places of the list
        private _tgt = _tgts select ((_i + (_round - 1) * (_n - 1)) % count _tgts);
        if (_i == 0) then { _tgt = _tgts select 0; };
        private _hp = _pads select _i;
        private _h = createVehicle [_cls, _hp, [], 0, "CAN_COLLIDE"];
        private _hg = createVehicleCrew _h;
        _h setVariable ["AIC_T_n", format ["%1.%2", _round, _i + 1]];
        _h addEventHandler ["EpeContactStart", {
            params ["_o", "_with", "", "", "_force"];
            if (_force > 5 && { (time - (_o getVariable ["AIC_T_epe", -1])) > 0.5 }) then {
                _o setVariable ["AIC_T_epe", time];
                diag_log text format ["AIC_TEST|LANDINGS|INFO|%1 touches %2 (%3), force %4: %5", _o getVariable "AIC_T_n", _with, typeOf _with, _force toFixed 0, [_o] call AIC_T_track];
            };
        }];
        _h addEventHandler ["Dammaged", {
            params ["_o", "_sel", "_dam", "", "_hit", "_src", "_ammo"];
            if (_dam > 0.3 && { (time - (_o getVariable ["AIC_T_dam", -1])) > 0.5 }) then {
                _o setVariable ["AIC_T_dam", time];
                diag_log text format ["AIC_TEST|LANDINGS|INFO|%1 damaged at %2 (%3) by %4 %5: %6", _o getVariable "AIC_T_n", _hit, _dam toFixed 2, _src, _ammo, [_o] call AIC_T_track];
            };
        }];
        private _sqs = [0, 1] apply { [west, _hp getPos [25 + 10 * _x, 90], 8] call AIC_T_squad };
        // (nobody is hurt before the flight)
        _h allowDamage false;
        _jobs pushBack [_h, _hg, _sqs, _tgt];
    };
    sleep 3;
    { (_x select 0) allowDamage true; } forEach _jobs;
    private _objs = [];
    { _objs pushBack ([_c, _x select 3, format ["Landing%1", _forEachIndex + 1], 150, 1, "MARKER"] call AIC_fnc_addObjective); } forEach _jobs;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    {
        _x params ["_h", "", "_sqs", "_tgt"];
        private _obj = _objs select _forEachIndex;
        { [_c, _x, "DEFEND", _tgt getPos [150 * _forEachIndex, 90], _obj get "id", true] call AIC_fnc_issueOrder; } forEach _sqs;
        // aboard at once: only the landing counts here
        {
            private _r = _gd getOrDefault [hashValue _x, createHashMap];
            private _v = objectParent leader (_r getOrDefault ["transport", grpNull]);
            if ((_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { !isNull _v }) then { { _x moveInCargo _v; } forEach (units _x); };
        } forEach _sqs;
    } forEach _jobs;
    private _riding = (_jobs apply { _x select 2 }) apply { { ((_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" } count _x };
    diag_log text format ["AIC_TEST|%1|INFO|round %2: squads on each helicopter's job %3, drops %4", _id, _round, _riding, _jobs apply { (((_gd getOrDefault [hashValue (_x select 1), createHashMap]) getOrDefault ["dropPos", []]) select [0, 2]) apply { round _x } }];
    private _drops = (_jobs apply { (_gd getOrDefault [hashValue (_x select 1), createHashMap]) getOrDefault ["dropPos", []] }) select { count _x >= 2 };
    { private _a = _x; private _i = _forEachIndex; { if (_forEachIndex > _i) then { _apart = _apart min (_a distance2D _x) }; } forEach _drops; } forEach _drops;
    private _t0 = time;
    private _next = 0;
    private _ring = createHashMap;
    private _downAt = createHashMap;
    waitUntil {
        sleep 0.25;
        if (time >= _next) then {
            _next = time + 15;
            [_c] call AIC_fnc_transportCycle;
            [_c] call AIC_fnc_monitorOrders;
        };
        {
            private _h = _x select 0;
            private _k = _h getVariable ["AIC_T_n", "?"];
            if (isNull _h || { (_h getVariable ["AIC_T_over", false]) }) then { continue };
            if (!alive _h) then {
                _h setVariable ["AIC_T_over", true];
                diag_log text format ["AIC_TEST|%1|INFO|%2 LOST at %3 after %4 s, the last seconds:", _id, _k, (getPosATL _h) apply { round _x }, round (time - _t0)];
                { diag_log text format ["AIC_TEST|%1|INFO|   %2", _id, _x]; } forEach (_ring getOrDefault [_k, []]);
                diag_log text format ["AIC_TEST|%1|INFO|   objects within 25 m: %2", _id, ((nearestTerrainObjects [_h, [], 25]) apply { [(getModelInfo _x) select 0, round (_x distance2D _h), ((boundingBoxReal _x) select 1 select 2) toFixed 1] }) select [0, 12]];
                continue;
            };
            private _r = _ring getOrDefault [_k, [], true];
            _r pushBack format ["%1 s: %2", (time - _t0) toFixed 1, [_h] call _fnc_track];
            if (count _r > 40) then { _r deleteAt 0; };
            if !(_k in _downAt) then {
                // (whoever is aboard: a squad may ride with the helicopter next to its own)
                private _hg = _x select 1;
                private _in = { alive _x && { (group _x) isNotEqualTo _hg } } count (crew _h);
                if (_in == 0 && { (_h distance2D _af) > 1000 }) then {
                    _downAt set [_k, time - _t0];
                    diag_log text format ["AIC_TEST|%1|INFO|%2 empty at %3 after %4 s: %5", _id, _k, (getPosATL _h) apply { round _x }, round (time - _t0), [_h] call _fnc_track];
                };
            };
        } forEach _jobs;
        (_jobs findIf { !((_x select 0) getVariable ["AIC_T_over", false]) && { !(((_x select 0) getVariable ["AIC_T_n", "?"]) in _downAt) } }) < 0 || { time - _t0 > 420 }
    };
    // (and off again)
    private _off = time + 25;
    waitUntil { sleep 1; time > _off };
    {
        _x params ["_h", "", "_sqs"];
        _flights = _flights + 1;
        if (!alive _h) then { _lost = _lost + 1; } else {
            if ((damage _h) > 0.1 || { ((getAllHitPointsDamage _h) param [2, []]) findIf { _x > 0.5 } >= 0 }) then { _hurt = _hurt + 1; };
        };
        if ((_h getVariable ["AIC_T_n", "?"]) in _downAt) then { _landed = _landed + 1; };
        { _menLost = _menLost + ({ !alive _x } count units _x); } forEach _sqs;
        diag_log text format ["AIC_TEST|%1|INFO|%2 alive %3, damage %4, down after %5 s, men %6", _id, _h getVariable ["AIC_T_n", "?"], alive _h, (damage _h) toFixed 2, round (_downAt getOrDefault [_h getVariable ["AIC_T_n", "?"], -1]), _sqs apply { { alive _x } count units _x }];
    } forEach _jobs;
    [west] call AIC_fnc_removeCommander;
    {
        _x params ["_h", "", "_sqs"];
        deleteVehicleCrew _h;
        deleteVehicle _h;
        { { deleteVehicle _x; } forEach (units _x); } forEach _sqs;
    } forEach _jobs;
    sleep 3;
};
AIC_T_track = nil;
[_id, _apart >= AIC_LZ_SEPARATION, format ["the landing spots of two helicopters are %1 m apart or more", round _apart]] call AIC_T_check;
[_id, _lost == 0, format ["%1 of %2 helicopters lost", _lost, _flights]] call AIC_T_check;
[_id, _hurt == 0, format ["%1 of %2 damaged on landing", _hurt, _flights]] call AIC_T_check;
[_id, _landed == _flights, format ["%1 of %2 set their squads down, %3 men lost", _landed, _flights, _menLost]] call AIC_T_check;
