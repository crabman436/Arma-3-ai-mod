// a large army (AIC_fnc_allocateForces): most of it goes to the attacks, the
// main effort takes the most, a place nobody holds gets one squad, and groups
// placed far from a base are used unless they are told to hold ("AIC_hold")
#include "\z\aic\addons\main\script_component.hpp"

private _id = "ARMY";
private _basePos = [-3000, 0] call AIC_T_at;
private _townPos = [2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false], ["useTransport", false], ["useQRF", false],
    ["useRecon", true], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false]
]] call AIC_T_cmd;
private _base = [_c, _basePos, "ArmyBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
private _town = [_c, _townPos, "ArmyTown", 300, 5, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
// (in three directions: nobody sets out past a place thought empty before somebody has looked at it, t_walkin_way)
private _empties = [[-3000, 3000], [-1000, 3000], [500, 2400]] apply {
    private _o = [_c, _x call AIC_T_at, format ["Empty%1", _x select 0], 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", sideUnknown];
    _o
};
private _squads = [];
for "_i" from 0 to 29 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad); };
// two squads far from everything, one of them told to hold
private _far = [west, [-500, -2500] call AIC_T_at, 8] call AIC_T_squad;
private _hold = [west, [500, -2500] call AIC_T_at, 8] call AIC_T_squad;
_hold setVariable ["AIC_hold", true];
sleep 0.5;

// 160 power known in the town, looked at just now
private _fnc_plan = {
    params ["_stance", "_est"];
    _town set ["estPower", _est];
    _town set ["ownerTime", time];
    _town set ["reconTime", time];
    _c set ["stance", _stance];
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_allocateForces
};
private _fnc_power = { params ["_plan"]; private _s = 0; { _s = _s + (((_c get "groupData") getOrDefault [hashValue (_x get "group"), createHashMap]) getOrDefault ["power", 0]); } forEach _plan; _s };
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _all = 0;
{ _all = _all + ((_gd get hashValue _x) getOrDefault ["power", 0]); } forEach (_squads + [_far, _hold]);
private _tid = _town get "id";

private _plan = ["OFFENSIVE", 60] call _fnc_plan;
private _main = _plan select { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } };
private _walks = _empties apply { private _e = _x get "id"; { (_x get "task") == "ATTACK" && { (_x get "objective") == _e } } count _plan };
[_id, _walks isEqualTo [1, 1, 1] && { count _main > 0 }, format ["each empty place gets one squad (%1), the town is attacked at the same time (%2 squads)", _walks, count _main]] call AIC_T_check;

// carry the plan out in the records and plan again until nothing is added
private _rounds = 0;
private _before = -1;
while { count _main > _before && { _rounds < 10 } } do {
    _before = count _main;
    {
        private _r = _gd get hashValue (_x get "group");
        _r set ["task", _x get "task"];
        _r set ["objective", _x get "objective"];
        _r set ["taskPos", _x get "pos"];
        _r set ["taskTime", time];
    } forEach _plan;
    _plan = ["OFFENSIVE", 60] call _fnc_plan;
    _main = _plan select { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } };
    _rounds = _rounds + 1;
};
private _att = _plan select { (_x get "task") == "ATTACK" };
private _share = ([_att] call _fnc_power) / _all;
[_id, _share > 0.55 && { _share < 0.72 }, format ["at aggression 1 %1 pct of the power attacks after %2 plans (%3 squads at the town)", round (_share * 100), _rounds, count _main]] call AIC_T_check;
private _farRec = _gd get hashValue _far;
private _holdRec = _gd get hashValue _hold;
[_id, (_farRec getOrDefault ["outpost", []]) isNotEqualTo [] && { (_att findIf { (_x get "group") isEqualTo _far }) >= 0 }, "a squad placed far from the base joins the attack"] call AIC_T_check;
[_id, (_holdRec getOrDefault ["outpost", []]) isNotEqualTo [] && { (_plan findIf { (_x get "group") isEqualTo _hold }) < 0 }, "the one with AIC_hold stays at its post"] call AIC_T_check;
private _keeps = _squads select { private _g = _x; (_att findIf { (_x get "group") isEqualTo _g }) < 0 };
[_id, count _keeps >= 2, format ["%1 squads stay with the base", count _keeps]] call AIC_T_check;

// a walk-in needs no assembly area, the attack on the town does
[_id, count ([_c, _far, (_empties select 0) get "pos", (_empties select 0) get "id"] call AIC_fnc_assaultFor) == 0
    && { count ([_c, _far, _townPos, _tid] call AIC_fnc_assaultFor) > 0 }, "no assembly area for an empty place, one for the town"] call AIC_T_check;
_c set ["assaults", createHashMap];

// a town held in strength: at aggression 1 even strength is enough, at 0.5 it is not
{ private _r = _gd get hashValue _x; _r set ["task", "DEFEND"]; _r set ["objective", _base get "id"]; _r set ["taskPos", _basePos]; _r set ["taskTime", time - 1000]; } forEach _squads;
// (a third of the army and the three squads for the empty places are not there)
private _est = _all * 0.5;
_plan = ["OFFENSIVE", _est] call _fnc_plan;
private _n1 = { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } } count _plan;
(_c get "settings") set ["aggression", 0.5];
_plan = ["OFFENSIVE", _est] call _fnc_plan;
private _n2 = { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } } count _plan;
[_id, _n1 > 0 && { _n2 == 0 }, format ["against %1 of our %2 power: %3 squads attack at aggression 1, %4 at 0.5", round _est, round _all, _n1, _n2]] call AIC_T_check;

// garrisons off: nobody looks after the one told to hold, it defends where it stands
(_c get "settings") set ["manageGarrisons", false];
(_c get "settings") set ["aggression", 1];
private _holdPos = getPosATL leader _hold;
private _fnc_heldJobs = {
    params ["_stance"];
    (([_stance, 60] call _fnc_plan) select { (_x get "group") isEqualTo _hold }) apply { [_x get "task", _x get "objective", ((_x get "pos") distance2D _holdPos) < 60] }
};
private _jobs = ["OFFENSIVE", "BALANCED", "DEFENSIVE"] apply { [_x] call _fnc_heldJobs };
[_id, _jobs isEqualTo [[["DEFEND", "", true]], [["DEFEND", "", true]], [["DEFEND", "", true]]], format ["without garrisons the one with AIC_hold defends where it stands (%1)", _jobs]] call AIC_T_check;

// with them again: the enemy at a village near both posts, only the one not told to hold goes there
(_c get "settings") set ["manageGarrisons", true];
{
    private _r = _gd get hashValue _x;
    private _at = getPosATL leader _x;
    { _r set _x } forEach [["home", ""], ["outpost", [_at select 0, _at select 1, 0]], ["task", "DEFEND"], ["objective", ""], ["taskPos", _at], ["taskTime", time - 1000]];
} forEach [_far, _hold];
private _hamlet = [_c, _holdPos vectorAdd [-500, 0, 0], "ArmyHamlet", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_hamlet set ["owner", west];
private _threats = _c get "threats";
_c set ["threats", [createHashMapFromArray [["pos", _holdPos vectorAdd [-500, 250, 0]], ["power", 30], ["count", 5], ["vel", [0, 0, 0]], ["newestSeen", time], ["contacts", []]]]];
_plan = ["BALANCED", 60] call _fnc_plan;
private _helps = (_plan findIf { (_x get "group") isEqualTo _far && { (_x get "task") in ["DEFEND", "REINFORCE"] } && { (_x get "objective") isEqualTo (_hamlet get "id") } }) >= 0;
[_id, _helps && { (_plan findIf { (_x get "group") isEqualTo _hold }) < 0 }, format ["the enemy is at a village 500 m off: the squad on the other post helps (%1), the one with AIC_hold stays", _helps]] call AIC_T_check;
_c set ["threats", _threats];

// its home is lost: it does not go and take it back
{ (_gd get hashValue _hold) set _x } forEach [["home", _tid], ["outpost", []], ["task", "DEFEND"], ["objective", _tid]];
_plan = ["OFFENSIVE", 60] call _fnc_plan;
[_id, (_plan findIf { (_x get "group") isEqualTo _hold && { (_x get "task") == "ATTACK" } }) < 0, "its home is lost: the one with AIC_hold does not attack it"] call AIC_T_check;
