// a place that got nothing when the objects were shared out at the start (AIC_fnc_fortShares) is dug in once it
// matters (AIC_fnc_fortifyCycle): the town in front of it falls, or somebody is ordered to defend it. One at a
// time, and no more than "fortifyMaxObjects" in all
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FORTLATE";
private _limit = 20;
private _c = [west, [
    ["fortifyObjectives", true], ["fortifyMaxObjects", _limit], ["garrisonManStatics", false], ["readyFromStart", false],
    ["useTransport", false], ["useAir", false], ["useHeadlessClients", false], ["jevEnabled", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _places = [["LfFront", [1000, 0]], ["LfBehind", [-1000, 1500]], ["LfRear", [-2500, -2500]], ["LfOld", [-2500, 2500]]] apply {
    _x params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER", false, 0] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["fortHeldSince", time - 1000], ["fortShare", [1, 0]]];
    _o
};
// (no headquarters of its own to dig in)
_c set ["objectives", [] + _places];
_places params ["_front", "_behind", "_rear", "_old"];
// (the one in front has all it was to get)
_front set ["fortShare", [0, 28]];
_front set ["fort", createHashMapFromArray [["side", west], ["items", []], ["next", 0], ["objects", []], ["service", []], ["kind", "OTHER"], ["done", true]]];
private _squads = _places apply { [west, _x get "pos", 2] call AIC_T_squad };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_job = {
    params ["_i", "_task"];
    private _r = _gd get (hashValue (_squads select _i));
    { _r set _x } forEach [["task", _task], ["objective", ["", (_places select _i) get "id"] select (_task isEqualTo "DEFEND")], ["taskPos", +((_places select _i) get "pos")]];
};
{ [_forEachIndex, _x] call _fnc_job } forEach ["DEFEND", "IDLE", "IDLE", "DEFEND"];
private _fnc_run = { _c set ["fortifyTime", -1e6]; [_c] call AIC_fnc_fortifyCycle };
private _fnc_built = { count ((_this getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]) };
private _fnc_done = { (_this getOrDefault ["fort", createHashMap]) getOrDefault ["done", false] };
private _fnc_all = { _places apply { _x call _fnc_built } };

{ _x set ["readyUntil", time + 100] } forEach _places;
private _made = [_c, true] call AIC_fnc_fortifyCycle;
{ _x deleteAt "readyUntil" } forEach _places;
_made = _made + (call _fnc_run) + (call _fnc_run);
[_id, _made == 0 && { !(_rear getOrDefault ["fortManned", true]) } && { _old getOrDefault ["fortManned", false] },
    format ["nothing for places in the rear: one with no garrison, one that had its garrison from the start (%1 objects, garrisons %2)", _made, _places apply { _x getOrDefault ["fortManned", "-"] }]] call AIC_T_check;

// the town in front falls, and the place farthest back gets a garrison
_front set ["owner", east];
[2, "DEFEND"] call _fnc_job;
private _both = false;
private _n = 0;
while { _n < 8 && { !(_behind call _fnc_done) } } do {
    _n = _n + 1;
    call _fnc_run;
    if ((_rear call _fnc_built) > 0) then { _both = true };
};
private _first = _behind call _fnc_built;
[_id, _behind call _fnc_done && { _first >= 8 } && { !_both }, format ["the place behind it is the front now: dug in with %1 objects in %2 steps, nothing for the next one meanwhile (%3)", _first, _n, call _fnc_all]] call AIC_T_check;
_n = 0;
while { _n < 8 && { !(_rear call _fnc_done) } } do { _n = _n + 1; call _fnc_run; };
private _next = _rear call _fnc_built;
[_id, _rear call _fnc_done && { _next == 4 * floor ((_limit - _first) / 4) } && { _next >= 4 }, format ["then the one with the new garrison, with what is left of %1: %2 objects in %3 steps", _limit, _next, _n]] call AIC_T_check;
call _fnc_run;
[_id, (_old call _fnc_built) == 0 && { (_c getOrDefault ["fortifyCount", 1e6]) <= _limit }, format ["the one with its garrison from the start gets nothing (%1)", call _fnc_all]] call AIC_T_check;

// lost: what it was given is gone with it
_rear set ["owner", east];
call _fnc_run;
[_id, (["fortShare", "fortLate", "fortManned"] findIf { _x in _rear }) < 0, "lost: taken back it is a place like any other"] call AIC_T_check;
