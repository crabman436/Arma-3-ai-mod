// field glasses (AIC_fnc_scanGround): lookouts and scouts make out a squad on the move long before
// the engine's men would notice it; not behind them, less often when it lies still, and by night
// only near without night vision
private _id = "SCAN";
private _w = [west, [-1500, 3000] call AIC_T_at, 3] call AIC_T_squad;
private _spot = getPosATL leader _w;
private _e = [east, _spot getPos [700, 0], 4] call AIC_T_squad;
private _back = [east, _spot getPos [400, 180], 4] call AIC_T_squad;
{ { _x disableAI "ALL"; _x allowDamage false; } forEach units _x; } forEach [_w, _e, _back];
{ removeAllAssignedItems _x; _x unlinkItem (hmd _x); } forEach units _w;
(units _w select 1) addWeapon "Binocular";
{ _x switchMove ""; _x setUnitPos "UP"; } forEach (units _e + units _back);
sleep 2;
private _north = _spot getPos [2000, 0];
// how many of 200 looks of 4 s find somebody of a squad (each time as if he were new); in one
// piece, so that the speed they are given lasts
private _fnc_looks = {
    params ["_foe", ["_speed", 0], ["_who", []]];
    private _hits = 0;
    isNil {
        { _x setVelocity [0, -_speed, 0]; } forEach units _foe;
        for "_i" from 1 to 200 do {
            { _w forgetTarget _x; } forEach units _foe;
            private _new = [_w, west, _north, 4, _who] call AIC_fnc_scanGround;
            if ((_new findIf { (group _x) isEqualTo _foe }) >= 0) then { _hits = _hits + 1; };
        };
        { _x setVelocity [0, 0, 0]; } forEach units _foe;
    };
    _hits
};
private _still = [_e] call _fnc_looks;
private _walk = [_e, 1.5] call _fnc_looks;
[_id, _walk >= 20 && { _walk <= 90 }, format ["a squad walking 700 m away is made out in %1 of 200 looks of 4 s", _walk]] call AIC_T_check;
[_id, _still < _walk, format ["one that stands still less often (%1)", _still]] call AIC_T_check;
[_id, ([_back, 1.5] call _fnc_looks) == 0, "nobody behind them"] call AIC_T_check;
// the man with the glasses stands behind a wall: those of the squad who see that way look instead (AIC_fnc_bestEyes);
// a man of another group is nobody's lookout, then it is the man with the glasses again
private _behind = units _w select 1;
{ { _x removeWeapon binocular _x } forEach ([_x] select { (binocular _x) isNotEqualTo "" }) } forEach (units _w - [_behind]);
private _was = getPosATL _behind;
_behind setPosATL (_spot getPos [40, 90]);
private _wall = createVehicle ["Land_Cargo20_military_green_F", _spot getPos [42.5, 87], [], 0, "CAN_COLLIDE"];
_wall setDir 0;
_wall setPosATL ((getPosATL _behind) vectorAdd [0, 4.5, 0]);
sleep 1;
private _rec = createHashMap;
private _early = [_w, _rec, false] call AIC_fnc_bestEyes;
private _t = diag_tickTime;
private _eyes = [];
isNil { _eyes = [_w, _rec] call AIC_fnc_bestEyes };
private _ms = (diag_tickTime - _t) * 1000;
private _kept = [_w, _rec] call AIC_fnc_bestEyes;
private _clear = [_behind, "VIEW", leader _e] checkVisibility [eyePos _behind, eyePos leader _e];
private _named = [[], _eyes, [leader _back]] apply { [_e, 1.5, _x] call _fnc_looks };
[_id, _eyes isNotEqualTo [] && { !((_eyes select 0) isEqualTo _behind) } && { _kept isEqualTo _eyes } && { _early isEqualTo [] }, format ["behind a wall (view %1) stands the man with the glasses: %2 of the others look, chosen in %3 ms and kept", _clear toFixed 2, count (_eyes - [_behind]), _ms toFixed 1]] call AIC_T_check;
[_id, _clear < 0.1 && { (_named select 0) == 0 } && { (_named select 1) >= 20 } && { (_named select 2) == 0 }, format ["they make out the squad 700 m away in %2 of 200 looks, he alone in %1, with a stranger named in %3", _named select 0, _named select 1, _named select 2]] call AIC_T_check;
_rec set ["bestEyes", [time, [[_behind, [0, 0, 0]]]]];
[_id, !(_behind in (([_w, _rec] call AIC_fnc_bestEyes) select [0, 1])), "who has left his post is chosen anew"] call AIC_T_check;
deleteVehicle _wall;
_behind setPosATL _was;
sleep 1;

// a car with its crew, and nobody at all (what a look costs then, with a garrison around them)
private _car = createVehicle ["O_MRAP_02_F", _spot getPos [700, 10], [], 0, "NONE"];
private _crew = createVehicleCrew _car;
_car allowDamage false;
{ _x disableAI "ALL"; _x allowDamage false; } forEach units _crew;
sleep 1;
private _hits = 0;
private _men = 0;
isNil {
    for "_i" from 1 to 200 do {
        { _w forgetTarget _x; } forEach (units _crew + [_car]);
        private _new = [_w, west, _north, 4] call AIC_fnc_scanGround;
        if (_car in _new) then { _hits = _hits + 1; };
        _men = _men + ({ _x in _new } count units _crew);
    };
};
[_id, _hits > 0 && { _men == 0 }, format ["a car 700 m away is made out in %1 of 200 looks, and not the men in it one by one (%2)", _hits, _men]] call AIC_T_check;
private _fnc_cost = {
    private _to = _this;
    private _t = diag_tickTime;
    isNil { for "_i" from 1 to 200 do { [_w, west, _to, 4] call AIC_fnc_scanGround; }; };
    round ((diag_tickTime - _t) * 5000)
};
private _own = [];
for "_i" from 0 to 11 do { _own pushBack ([west, _spot getPos [150 + 10 * _i, 180], 8] call AIC_T_squad); };
{ { _x disableAI "ALL"; } forEach units _x; } forEach _own;
sleep 1;
private _some = _north call _fnc_cost;
private _posts = (units _e + units _back + [_car]) apply { [_x, getPosATL _x] };
{ (_x select 0) setPosATL (_spot getPos [2500 + 10 * _forEachIndex, 0]); } forEach _posts;
sleep 0.5;
private _none = [_w, west, [], 400] call AIC_fnc_scanGround;
[_id, _none isEqualTo [], format ["nobody in reach: nothing is made out (%1); with 96 of their own around them a look takes %2 us, with enemies in reach %3 us", _none, _north call _fnc_cost, _some]] call AIC_T_check;
{ (_x select 0) setPosATL (_x select 1); } forEach _posts;
{ { deleteVehicle _x; } forEach units _x; } forEach _own;
{ _car deleteVehicleCrew _x; } forEach crew _car;
deleteVehicle _car;
sleep 1;

{ _w forgetTarget _x; } forEach units _e;
private _new = [];
for "_i" from 1 to 400 do { _new = [_w, west, _north, 4] call AIC_fnc_scanGround; if (_new isNotEqualTo []) exitWith {}; };
sleep 1;
[_id, _new isNotEqualTo [] && { (_w knowsAbout (_new select 0)) > 1.4 }, format ["who was made out is known to the squad (%1)", if (_new isEqualTo []) then { 0 } else { _w knowsAbout (_new select 0) }]] call AIC_T_check;
[_id, ([leader _w, west, 1300] call AIC_fnc_hostileTargets) findIf { (_x select 4) isEqualTo (_new param [0, objNull]) } >= 0, "and its leader reports him"] call AIC_T_check;
if (_new isNotEqualTo []) then {
    [_id, !((_new select 0) in ([_w, west, _north, 400] call AIC_fnc_scanGround)), "he is not looked for again"] call AIC_T_check;
};

// more squads than looks: 30 single men in a row, everybody gets his turn
private _row = [];
for "_i" from 0 to 29 do { _row pushBack ([east, _spot getPos [300, -45 + 3 * _i], 1] call AIC_T_squad); };
{ { _x disableAI "ALL"; _x allowDamage false; _x switchMove ""; _x setUnitPos "UP"; } forEach units _x; } forEach _row;
sleep 2;
private _seen = [];
private _most = 0;
isNil {
    for "_i" from 1 to 300 do {
        { { _w forgetTarget _x; } forEach units _x; } forEach _row;
        private _now = ([_w, west, _north, 4] call AIC_fnc_scanGround) select { (group _x) in _row };
        _most = _most max count _now;
        { _seen pushBackUnique group _x; } forEach _now;
    };
};
[_id, count _seen == 30 && { _most <= 12 }, format ["of 30 squads 300 m away %1 are made out in 300 looks, %2 at most in one", count _seen, _most]] call AIC_T_check;
{ { deleteVehicle _x; } forEach units _x; } forEach _row;

// by night
private _date = date;
setDate [2035, 6, 21, 0, 30];
sleep 1;
private _dark = [_e, 1.5] call _fnc_looks;
{ _x setPosATL (_spot getPos [60 + 2 * _forEachIndex, 0]); } forEach units _e;
sleep 0.5;
private _near = [_e, 1.5] call _fnc_looks;
[_id, _dark == 0 && { _near > 0 }, format ["by night without night vision nobody at 700 m (%1), at 60 m yes (%2 of 200)", _dark, _near]] call AIC_T_check;
setDate _date;
sleep 1;
{ { deleteVehicle _x; } forEach units _x; } forEach [_w, _e, _back];
