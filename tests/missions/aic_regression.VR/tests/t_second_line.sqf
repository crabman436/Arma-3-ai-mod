// the next place after a loss (setting "secondLine", AIC_fnc_garrisonStatus, AIC_fnc_garrisonCycle), with
// the distances of a battle on Altis in which five squads stood in the main base, 3 km from Lakka, while it was
// attacked for 22 minutes and fell: town A (Athira) is lost, L (Lakka) is 3475 m from it, S (Stavros) 3850 m and
// 950 m from L, N (Neochori) 4700 m, the base 5565 m. Squads of the base go to L at once, two in a cycle, as
// many as the lost garrison had and none twice; the base keeps its guard, S and N keep their squads, those who
// attack go on. L keeps its own for 20 minutes, or until a scout has seen that few hold A. A squad on a post of its own
// stays there, and who left a town on an order before it was lost does not count. Off: nobody moves
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SECONDLINE";
// (the headquarters is the base)
private _mark = createMarker ["aic_base_west", [-2276, 2682] call AIC_T_at];
private _c = [west, [
    ["secondLine", false], ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false], ["useTransport", false], ["useQRF", false],
    ["useMorale", false], ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false],
    ["cacheDistance", 0], ["operations", false], ["helpTogether", false], ["aggression", 1]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_place = {
    params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["urban", false], ["estPower", 0]];
    _o
};
private _a = ["SlTownA", [2600, 0]] call _fnc_place;
private _l = ["SlTownL", [-875, 0]] call _fnc_place;
private _s = ["SlTownS", [-1136, -913]] call _fnc_place;
private _n = ["SlTownN", [-2015, -833]] call _fnc_place;
private _b = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
[_id, ((_b getOrDefault ["pos", [0, 0, 0]]) distance2D ([-2276, 2682] call AIC_T_at)) < 5 && { (_b getOrDefault ["isBase", false]) isEqualTo true }, "setup: the base is where it was in that battle"] call AIC_T_check;
private _fnc_squads = {
    params ["_o", "_count"];
    private _r = [];
    for "_i" from 1 to _count do { _r pushBack ([west, (_o get "pos") vectorAdd [_i * 30 - 90, 20, 0], 8] call AIC_T_squad) };
    _r
};
private _ofA = [_a, 3] call _fnc_squads;
private _ofL = [_l, 2] call _fnc_squads;
private _ofS = [_s, 3] call _fnc_squads;
private _ofN = [_n, 2] call _fnc_squads;
private _ofB = [_b, 6] call _fnc_squads;
// a post of the mission maker, 1300 m from A
private _post = [west, [2600, 1300] call AIC_T_at, 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_garrisonCycle; // (homes; everybody defends or patrols there)
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
// one of the base is on its way to an attack
private _gone = _ofB deleteAt 5;
{ (_gone call _fnc_rec) set _x } forEach [["task", "ATTACK"], ["objective", _a get "id"], ["taskPos", _a get "pos"], ["taskTime", time]];
private _fnc_threat = {
    params ["_pos", "_power"];
    createHashMapFromArray [
        ["pos", _pos], ["power", _power], ["groundPower", _power], ["armorPower", 0], ["aaLevel", 0], ["hasArty", false], ["vel", [0, 0, 0]],
        ["newestSeen", time], ["minErr", 5], ["count", 3], ["contacts", []]
    ]
};
private _fnc_threats = {
    _c set ["threats", _this];
    _c set ["threatGridTime", -1];
    _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
};
private _fnc_home = { params ["_groups", "_o"]; { ((_x call _fnc_rec) getOrDefault ["home", ""]) isEqualTo (_o get "id") } count _groups };
private _fnc_cycle = { private _m = [_c] call AIC_fnc_garrisonCycle; [_m, [_ofB, _l] call _fnc_home] };
private _fnc_of = { params ["_o", "_key"]; (([_c] call AIC_fnc_garrisonStatus) getOrDefault [_o get "id", createHashMap]) getOrDefault [_key, -1] };

// --- the enemy comes to A, its garrison melts away and it is lost -----------------------------
[_a, "present"] call _fnc_of;
[[_a get "pos", 40] call _fnc_threat] call _fnc_threats;
{ deleteVehicle _x } forEach (units (_ofA select 0));
sleep 0.5; // (until then they may still count as alive)
[_c] call AIC_fnc_updateGroups;
private _left = [_a, "present"] call _fnc_of;
[] call _fnc_threats; // (nobody seen there for a while)
[_a, "present"] call _fnc_of;
private _most = _a getOrDefault ["guardMost", 0];
[_id, _most >= 23 && { _left < 17 }, format ["what the garrison of A had when its fight began is remembered, also when nobody is seen for a while: %1, %2 are left", _most, _left]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units _x) } forEach _ofA;
private _foe = [east, _a get "pos", 10] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_updateObjectives;
[_id, (_a get "owner") isEqualTo east && { "lostTime" in _a }, format ["A is lost (%1)", _a get "owner"]] call AIC_T_check;
{ deleteVehicle _x } forEach (units _foe);
[] call _fnc_threats;

// --- off: as in that battle, nobody leaves the base -------------------------------------------
private _off = [call _fnc_cycle, call _fnc_cycle, call _fnc_cycle];
[_id, _off isEqualTo [[0, 0], [0, 0], [0, 0]], format ["off: nobody goes to L, five squads stand in the base (%1)", _off]] call AIC_T_check;
private _free = [_l, "surplus"] call _fnc_of;

// --- on: at once, two in a cycle --------------------------------------------------------------
_set set ["secondLine", true];
private _wanted = [_l, "desired"] call _fnc_of;
[_id, abs (_wanted - 8 - _most) < 0.1, format ["L wants %1: its guard and what A had (%2)", _wanted, _most]] call AIC_T_check;
[_id, _free > 7 && { ([_l, "surplus"] call _fnc_of) < 0 } && { !([_c, _ofL select 0] call AIC_fnc_canLeaveGarrison) },
    format ["its own squads stay: %1 could be spared before, none now", _free]] call AIC_T_check;
private _on = [call _fnc_cycle];
[_id, (_on select 0) isEqualTo [2, 2], format ["in the first cycle two squads of the base go to L (%1)", _on select 0]] call AIC_T_check;
_on append [call _fnc_cycle, call _fnc_cycle];
[_id, (_on select 2) isEqualTo [0, 2], format ["then L has what it wants, those on their way count: nobody else goes (%1)", _on]] call AIC_T_check;

// --- L is attacked: more, but the base keeps its guard and the towns beside it their squads -----
// (from the north-east: farther than 1500 m from S and N)
[[(_l get "pos") vectorAdd [500, 700, 0], 40] call _fnc_threat] call _fnc_threats;
private _more = [call _fnc_cycle, call _fnc_cycle, call _fnc_cycle];
private _guard = [_b, "present"] call _fnc_of;
[_id, (_more select 2) isEqualTo [0, 3] && { _guard >= 15.9 }, format ["L is attacked: %1 squads of the base are on their way, the base keeps %2 (its guard is 16)", (_more select 2) select 1, _guard]] call AIC_T_check;
[_id, [_ofS, _s] call _fnc_home == 3 && { [_ofN, _n] call _fnc_home == 2 }, format ["S keeps %1 of 3 squads, N %2 of 2", [_ofS, _s] call _fnc_home, [_ofN, _n] call _fnc_home]] call AIC_T_check;
private _p = _post call _fnc_rec;
[_id, (_p getOrDefault ["outpost", []]) isNotEqualTo [] && { (_p getOrDefault ["home", "-"]) isEqualTo "" } && { (_p getOrDefault ["objective", "-"]) isEqualTo "" },
    format ["the squad on its post beside A stays there (home '%1', objective '%2')", _p getOrDefault ["home", "-"], _p getOrDefault ["objective", "-"]]] call AIC_T_check;
private _r = _gone call _fnc_rec;
[_id, (_r get "task") isEqualTo "ATTACK" && { (_r get "objective") isEqualTo (_a get "id") }, format ["the squad on its way to the counter-attack goes on (%1)", _r get "task"]] call AIC_T_check;

// --- the planner in the same situation: nobody gets a second order, the base is not emptied -----
// (nobody is on his way to A any more)
{ deleteVehicle _x } forEach (units _gone);
sleep 0.5;
[_c] call AIC_fnc_updateGroups;
_c set ["stance", "OFFENSIVE"];
_a set ["estPower", 60];
_a set ["estTime", time];
[_c] call AIC_fnc_scoreObjectives;
private _plan = [_c] call AIC_fnc_allocateForces;
private _movers = _ofB select { ((_x call _fnc_rec) getOrDefault ["home", ""]) isEqualTo (_l get "id") };
private _stay = _ofB - _movers;
private _fnc_to = {
    params ["_groups", "_ids"];
    { private _g = _x; (_plan findIf { (_x get "group") isEqualTo _g && { !((_x get "objective") in _ids) } }) >= 0 } count _groups
};
[_id, [_movers, [_l get "id"]] call _fnc_to == 0 && { [_stay, [_b get "id"]] call _fnc_to == 0 },
    format ["the planner sends %1 of the %2 squads for L elsewhere and takes %3 of the %4 of the base's guard", [_movers, [_l get "id"]] call _fnc_to, count _movers, [_stay, [_b get "id"]] call _fnc_to, count _stay]] call AIC_T_check;
[_id, (_a getOrDefault ["weakSaid", -1]) isEqualTo (_a get "lostTime"), "no counter-attack on A because it would be too weak: the log says so"] call AIC_T_check;

// --- which place is the next one --------------------------------------------------------------
private _fnc_line = { [_l, _s, _n, _b] apply { round (([_x, "secondLine"] call _fnc_of) max 0) } };
private _much = round _most;
[[(_s get "pos") vectorAdd [-300, -900, 0], 30] call _fnc_threat] call _fnc_threats;
private _line = call _fnc_line;
[_id, _line isEqualTo [0, _much, 0, 0], format ["the enemy shows up in force at S first: that is the next one (L, S, N, base: %1)", _line]] call AIC_T_check;
[] call _fnc_threats;
{ _l set _x } forEach [["owner", sideUnknown], ["prevOwner", west]];
_line = call _fnc_line;
[_id, _line isEqualTo [0, 0, 0, 0], format ["L is fought over: no squads run to the place behind it (%1)", _line]] call AIC_T_check;
_l set ["owner", west];
_l set ["isBase", true];
_line = call _fnc_line;
[_id, _line isEqualTo [0, 0, 0, 0], format ["the next one is a base: it has its guard (%1)", _line]] call AIC_T_check;
_l set ["isBase", false];
// (a scout has looked at A since: no more than he found; before the loss it does not count)
private _fnc_scouted = {
    params ["_at", "_est", ["_watched", true]];
    { _a set _x } forEach [["reconTime", _at], ["reconContacts", 2], ["reconWatched", _watched], ["estPower", _est]];
    [(call _fnc_line) select 0, [_l, "surplus"] call _fnc_of]
};
private _looks = [[_a get "lostTime", 60] call _fnc_scouted, [_a get "lostTime", 5] call _fnc_scouted, [_a get "lostTime", 0] call _fnc_scouted, [(_a get "lostTime") - 1, 0] call _fnc_scouted];
[_id, (_looks apply { _x select 0 }) isEqualTo [_much, 5, 0, _much] && { ((_looks select 2) select 1) > 7 } && { ((_looks select 0) select 1) < 0 },
    format ["a scout found 60, 5 or nobody at A, or was there before it was lost: L wants %1 more and can spare %2", _looks apply { _x select 0 }, _looks apply { _x select 1 }]] call AIC_T_check;
private _least = ([_a get "lostTime", 5, false] call _fnc_scouted) select 0;
[_id, _least == round (AIC_LOST_TO_SEEN * _most), format ["he left with the first 5 he saw: half of the garrison still counts (%1)", _least]] call AIC_T_check;
[(_a get "lostTime") - 1, 0] call _fnc_scouted;
_line = call _fnc_line;
_a set ["lostTime", time - AIC_LOST_LATELY - 1];
[_id, _line isEqualTo [_much, 0, 0, 0] && { (call _fnc_line) isEqualTo [0, 0, 0, 0] } && { ([_l, "surplus"] call _fnc_of) > 7 },
    format ["after 20 minutes it is over, L can spare its squads again (%1, then %2)", _line, call _fnc_line]] call AIC_T_check;

// --- an attacker took M with 69, 54 of them have gone on, and it is lost: 15 count ----------------
private _m = ["SlTownM", [2600, -2600]] call _fnc_place;
private _ofM = [_m, 4] call _fnc_squads;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ private _q = _x call _fnc_rec; { _q set _x } forEach [["task", "DEFEND"], ["home", _m get "id"], ["objective", _m get "id"], ["taskPos", _m get "pos"], ["taskTime", time]] } forEach _ofM;
[[_m get "pos", 40] call _fnc_threat] call _fnc_threats;
[_m, "present"] call _fnc_of;
private _all = _m getOrDefault ["guardMost", 0];
{ deleteVehicle _x } forEach (units (_ofM deleteAt 3));
sleep 0.5;
[_c] call AIC_fnc_updateGroups;
[] call _fnc_threats;
private _there = [_m, "present"] call _fnc_of;
private _worn = _m getOrDefault ["guardMost", 0];
// (a broken squad gets the base as its home on the way back; it still counts there, and also when it is whole again)
private _hurt = (_ofM select 2) call _fnc_rec;
{ _hurt set _x } forEach [["recover", createHashMapFromArray [["phase", "WALK"]]], ["home", AIC_BASE_ID], ["objective", AIC_BASE_ID]];
private _fewer = [_m, "present"] call _fnc_of;
private _broke = [_m get "guardMost"];
_hurt deleteAt "recover";
[_m, "present"] call _fnc_of;
_broke pushBack (_m get "guardMost");
{ _hurt set [_x, _m get "id"] } forEach ["home", "objective"];
[_id, _fewer < _there - 7 && { (_broke findIf { abs (_x - _all) > 0.1 }) < 0 },
    format ["one more squad of M is broken and goes home to the base: %1 are left there, and %2 still count", _fewer, _broke]] call AIC_T_check;
_m set ["fightTime", time - AIC_GUARD_REST - 1];
[_m, "present"] call _fnc_of;
[_id, abs (_all - _worn) < 0.1 && { _there < _all - 7 } && { abs ((_m get "guardMost") - _there) < 0.1 },
    format ["M had %1 and has %2: %3 count while the fight is fresh, %4 once it has been quiet for long", _all, _there, _worn, _m get "guardMost"]] call AIC_T_check;
{ (_x call _fnc_rec) set ["power", [27, 27, 15] select _forEachIndex] } forEach _ofM;
[[_m get "pos", 40] call _fnc_threat] call _fnc_threats;
[_m, "present"] call _fnc_of;
_all = _m get "guardMost";
{ private _q = _x call _fnc_rec; _q set ["task", "ATTACK"]; _q set ["objective", _a get "id"] } forEach (_ofM select [0, 2]);
[_m, "present"] call _fnc_of;
private _rest = _m get "guardMost";
{ _m set _x } forEach [["owner", east], ["prevOwner", west], ["lostTime", time]];
_line = call _fnc_line;
[_id, abs (_all - 69) < 0.1 && { abs (_rest - 15) < 0.1 } && { _line isEqualTo [0, 15, 0, 0] }, format ["%1 took M, %2 are left when it is lost: S, the next one, wants that many (L, S, N, base: %3)", _all, _rest, _line]] call AIC_T_check;
// (taken back by one squad: the garrison that lost it, one dead squad of 40, is no longer counted)
_m set ["guardWas", createHashMapFromArray [["dead", [grpNull, 40]]]];
{ { _x setPosATL ((_a get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach (_ofM select [0, 2]);
[_c] call AIC_fnc_updateObjectives;
[_m, "present"] call _fnc_of;
[_id, (_m get "owner") isEqualTo west && { !("lostTime" in _m) } && { abs ((_m get "guardMost") - 15) < 0.1 }, format ["M is ours again: %1 count, those who are there now", _m get "guardMost"]] call AIC_T_check;
deleteMarker _mark;
