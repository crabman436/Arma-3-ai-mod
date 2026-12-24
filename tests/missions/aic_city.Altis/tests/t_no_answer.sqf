// the game gives no road to a question (AIC_fnc_safeRoute, AIC_fnc_enginePath), as it does now and then for one it
// answers the next time: it is asked again at once, and that there was no answer is forgotten after AIC_ROUTE_AGAIN s.
// Vehicles drove straight past the enemy on such an answer, for a quarter of an hour. A road that was found is kept
#include "\z\aic\addons\main\script_component.hpp"
private _id = "NO_ANSWER";
private _c = [west, [["useAir", false], ["useTransport", false], ["manageDynSim", false], ["operations", false]]] call AIC_T_cmd;
private _from = [[14566, 16654, 0], 150] call AIC_fnc_roadPos;
private _sea = [1500, 1500, 0];
private _town = [[12502, 14337, 0], 200] call AIC_fnc_roadPos;
private _fnc_ask = {
    params ["_to"];
    private _answer = ["WAIT", [], 0];
    private _t = time;
    waitUntil { _answer = [_c, _from, _to, []] call AIC_fnc_safeRoute; (_answer select 0) isNotEqualTo "WAIT" || { sleep 0.25; time - _t > 90 } };
    _answer
};
// how long the answer to the last question is good for
private _fnc_left = {
    private _r = _c getOrDefault ["routes", createHashMap];
    private _new = (values _r) select { !(_x in _this) };
    if (_new isEqualTo []) then { -1 } else { AIC_ROUTE_KEEP - (time - ((_new select 0) select 3)) }
};

[_id, surfaceIsWater _sea && { !surfaceIsWater _from }, "setup: a question for a place in the open sea"] call AIC_T_check;
private _t = time;
private _one = [_from, _sea] call AIC_fnc_enginePath;
private _s1 = time - _t;
_t = time;
private _three = [_from, _sea, 3] call AIC_fnc_enginePath;
private _s3 = time - _t;
[_id, _one isEqualTo [] && { _three isEqualTo [] } && { _s3 > _s1 + 1.5 }, format ["no way there: asked once %1 s, asked three times %2 s", _s1 toFixed 1, _s3 toFixed 1]] call AIC_T_check;

private _none = [_sea] call _fnc_ask;
private _left = [] call _fnc_left;
[_id, (_none select 0) isEqualTo "NONE" && { (_none select 2) == 0 }, format ["the answer is that there is none (%1)", _none]] call AIC_T_check;
[_id, _left > 0 && { _left <= AIC_ROUTE_AGAIN }, format ["and it is good for %1 s only", round _left]] call AIC_T_check;
private _entry = (values (_c get "routes")) select 0;
_entry set [3, (_entry select 3) - AIC_ROUTE_AGAIN];
[_id, (([_c, _from, _sea, []] call AIC_fnc_safeRoute) select 0) isEqualTo "WAIT", "after that the game is asked again"] call AIC_T_check;
_t = time;
waitUntil { sleep 0.5; scriptDone (_c getOrDefault ["routeJob", scriptNull]) || { time - _t > 90 } };

private _before = +(values (_c get "routes"));
private _road = [_town] call _fnc_ask;
_left = _before call _fnc_left;
[_id, (_road select 0) isEqualTo "DIRECT" && { (_road select 2) > 2000 }, format ["the road to a town is found (%1 m)", round (_road select 2)]] call AIC_T_check;
[_id, _left > AIC_ROUTE_KEEP - 60, format ["and kept (%1 s)", round _left]] call AIC_T_check;
