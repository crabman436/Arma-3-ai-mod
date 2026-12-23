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
    params ["_foe", ["_speed", 0]];
    private _hits = 0;
    isNil {
        { _x setVelocity [0, -_speed, 0]; } forEach units _foe;
        for "_i" from 1 to 200 do {
            { _w forgetTarget _x; } forEach units _foe;
            private _new = [_w, west, _north, 4] call AIC_fnc_scanGround;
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
