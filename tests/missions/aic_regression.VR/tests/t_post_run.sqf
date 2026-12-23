// men on their way to their positions run there also in a fight (AIC_fnc_postRun,
// setting "runToPosts"): two squads in COMBAT, four men of each sent to a position
// 120 m away, with the setting on (west) and off (east). A third (west) with an
// enemy beside it does not run. About 2 minutes.
private _id = "POSTRUN";
{ independent setFriend [_x, 0]; _x setFriend [independent, 0]; } forEach [west, east];
private _on = [west, [["cacheDistance", 0]]] call AIC_T_cmd;
private _off = [east, [["cacheDistance", 0], ["runToPosts", false]]] call AIC_T_cmd;
// (no houses on this map: a mark on the ground in the middle of the four positions. Not far away: a man who
// stops a few metres short is sent to the wall of his house, AIC_fnc_nextPost)
private _houses = [];
private _fnc_send = {
    params ["_g", "_dir", "_m"];
    private _house = createVehicle ["Land_HelipadEmpty_F", (getPosATL leader _g) getPos [_m, _dir + 20], [], 0, "CAN_COLLIDE"];
    _houses pushBack _house;
    {
        if !(_x isEqualTo leader _g) then {
            private _p = (getPosATL leader _g) getPos [_m, _dir + 8 * _forEachIndex];
            _x setVariable ["AIC_T_post", _p];
            [_x, _house, _p] call AIC_fnc_takePost;
        };
    } forEach (units _g);
    [_g] spawn AIC_fnc_postWatch;
};
private _fnc_men = { params ["_g"]; (units _g) select { !(_x isEqualTo leader _g) } };
private _fnc_there = { params ["_g"]; ({ (_x getVariable ["AIC_garrisonHalt", []]) isNotEqualTo [] && { (_x distance2D (_x getVariable ["AIC_T_post", [0, 0]])) < 8 } } count ([_g] call _fnc_men)) == 4 };
private _squads = [];
{
    _x params ["_side", "_dx"];
    private _g = [_side, [_dx, 0] call AIC_T_at, 5] call AIC_T_squad;
    _g setCombatMode "YELLOW";
    _squads pushBack _g;
} forEach [[west, -1800], [east, 0], [west, 1800]];
_squads params ["_a", "_b", "_cc"];
sleep 1;
{ [_x] call AIC_fnc_registerGroups; } forEach [_on, _off];
{ _x setBehaviourStrong "COMBAT"; } forEach _squads;
// an enemy 25 m beside the third squad
private _e = [independent, (getPosATL leader _cc) getPos [25, 270], 1] call AIC_T_squad;
{ _x disableAI "PATH"; _x disableAI "TARGET"; _x disableAI "AUTOTARGET"; _x allowDamage false; } forEach (units _e);
{ _x reveal [leader _e, 4]; } forEach (units _cc);
sleep 3;
[_id, ({ behaviour leader _x isEqualTo "COMBAT" } count _squads) == 3, "three squads in COMBAT"] call AIC_T_check;
{ [_x, 60, 120] call _fnc_send; } forEach _squads;
private _t0 = time;
sleep 1.5;
private _run = { _x getVariable ["AIC_postRun", false] && { behaviour _x isEqualTo "AWARE" } && { !(_x checkAIFeature "AUTOCOMBAT") } } count ([_a] call _fnc_men);
[_id, _run == 4 && { behaviour leader _a isEqualTo "COMBAT" }, format ["%1 of 4 men run, their leader stays in COMBAT", _run]] call AIC_T_check;
[_id, ({ _x getVariable ["AIC_postRun", false] } count ([_b] call _fnc_men)) == 0, "setting off: nobody runs"] call AIC_T_check;
[_id, ({ _x getVariable ["AIC_postRun", false] } count ([_cc] call _fnc_men)) == 0, "an enemy 25 m away: nobody runs"] call AIC_T_check;
private _tA = -1; private _tB = -1;
while { time - _t0 < 100 && { _tA < 0 || { _tB < 0 } } } do {
    sleep 0.5;
    if (_tA < 0 && { [_a] call _fnc_there }) then { _tA = time - _t0; };
    if (_tB < 0 && { [_b] call _fnc_there }) then { _tB = time - _t0; };
};
[_id, _tA >= 0 && { _tA < 45 }, format ["all four are at their positions after %1 s", round _tA]] call AIC_T_check;
[_id, _tB < 0 || { _tB > 1.3 * _tA }, format ["setting off: after %1 s (-1: not within 100 s)", round _tB]] call AIC_T_check;
private _men = [_a] call _fnc_men;
sleep 1;
private _back = { !(_x getVariable ["AIC_postRun", false]) && { behaviour _x isEqualTo "COMBAT" } && { _x checkAIFeature "AUTOCOMBAT" } } count _men;
[_id, _back == 4, format ["there, %1 of 4 are as the others again", _back]] call AIC_T_check;

// --- a new order while they run
[_a, 200, 120] call _fnc_send;
sleep 2.5;
_run = { _x getVariable ["AIC_postRun", false] } count _men;
[_a] call AIC_fnc_clearWaypoints;
sleep 1;
_back = { !(_x getVariable ["AIC_postRun", false]) && { behaviour _x isEqualTo "COMBAT" } && { _x checkAIFeature "AUTOCOMBAT" } } count _men;
[_id, _run == 4 && { _back == 4 }, format ["a new order on the way: %1 ran, %2 are as the others again", _run, _back]] call AIC_T_check;
{ deleteVehicle _x } forEach _houses;
