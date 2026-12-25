// the way to a wounded man far off (AIC_fnc_treatMan). Things that kept a medic from getting there:
// 1. he was off duty (AIC_fnc_lifeWatch): the round through the streets went on giving him its next stretch, at a walk
// 2. half a second for every metre as the crow flies: he was called back although he came nearer all the time
// 3. his garrison calmed down: whoever is at his post has nowhere to walk (AIC_fnc_monitorGarrison), also one who has
//    just been called
// 4. at his post he had been told to kneel, and he ran the whole way crouched (2.9 m/s)
// 5. the way led round a built-up area, for a minute away from the man: he was called back in the middle of it
// 6. a way of more than 240 s was taken for given up (AIC_fnc_woundedCycle): the man went on bleeding, with him on the way
// and one who lay or knelt somewhere without being held there got up for the way and never lay down again
#include "\z\aic\addons\main\script_component.hpp"
private _id = "MEDICWAY";
private _c = [west, [
    ["woundedCare", true], ["woundedPoint", false], ["woundedSearch", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false],
    ["manageDynSim", false], ["useMorale", false], ["garrisonLife", false]
]] call AIC_T_cmd;
private _place = [_c, [0, 0] call AIC_T_at, "MedicTown", 100, 1, "MARKER"] call AIC_fnc_addObjective;
_place set ["owner", west];

// two squads, a medic each, and a man of a third one 160 m from each of them
private _fnc_down = {
    _this setVariable ["AIC_fate", [time, true]];
    private _r = [_this, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
    if (isNil "_r") then { _this setDamage 1 };
};
private _sides = [[0, 0], [0, -600], [0, 600], [0, 1200]] apply {
    private _at = _x call AIC_T_at;
    private _g = [west, _at, 4] call AIC_T_squad;
    private _m = _g createUnit ["B_medic_F", _at getPos [6, 90], [], 0, "NONE"];
    // (the man himself: once he lies there he is in a group of the wounded)
    [_g, _m, leader ([west, _at getPos [166, 90], 1] call AIC_T_squad)]
};
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
{ private _g = _x select 0; [_c, _g, "DEFEND", getPosATL leader _g, _place get "id", true] call AIC_fnc_issueOrder } forEach _sides;
[_c] call AIC_fnc_woundedCycle;
{ (_x select 2) call _fnc_down } forEach _sides;
sleep 2;
[_c] call AIC_fnc_updateGroups;
private _fnc_entry = { private _u = _this; ((_c getOrDefault ["wounded", []]) select { (_x get "unit") isEqualTo _u }) param [0, createHashMap] };
private _entries = _sides apply { (_x select 2) call _fnc_entry };
[_id, (_entries findIf { (_x getOrDefault ["state", ""]) isNotEqualTo "BLEED" }) < 0, format ["setup: four men lie wounded (%1)", _entries apply { _x getOrDefault ["state", "-"] }]] call AIC_T_check;

// 1. the first medic walks a round with another man; 2. the second one is slow (this test makes him walk)
(_sides select 0) params ["_g1", "_m1"];
private _script = [_c, _g1, [], [_m1, ((units _g1) - [leader _g1, _m1]) select 0], _place get "id"] spawn AIC_fnc_lifeWatch;
_g1 setVariable ["AIC_life", _script];
private _t = time;
waitUntil { sleep 1; (vectorMagnitude velocity _m1) > 0.5 || { time - _t > 20 } };
[_id, isForcedWalk _m1 && { !isNull _script } && { (vectorMagnitude velocity _m1) > 0.5 }, format ["setup: the first medic is on his round, at a walk (%1 m/s)", (vectorMagnitude velocity _m1) toFixed 1]] call AIC_T_check;
private _m2 = _sides select 1 select 1;
_m2 setUnitPos "DOWN"; // (as in an ambush)
private _ways = _sides apply { (_x select 1) distance2D (_x select 2) };
// 4. the third one kneels at his post, as AIC_fnc_monitorGarrison leaves him there
private _m3 = _sides select 2 select 1;
private _spot = getPosATL _m3;
{ _m3 setVariable _x } forEach [["AIC_garrisonSpot", _spot], ["AIC_garrisonStance", "MIDDLE"]];
_m3 setUnitPos "MIDDLE";
[_sides select 2 select 0, false, [_m3]] call AIC_fnc_garrisonPath;
// 5. the fourth one goes a long way round (this test sends him the other way first, until after his time limit)
private _m4 = _sides select 3 select 1;
private _round = AIC_WOUND_STALL + (60 max ((_ways select 3) * 0.5));
sleep 2;
{ [_c, _entries select _forEachIndex, _x, true] spawn AIC_fnc_treatMan } forEach [_m1, _m2, _m3, _m4];
sleep 0.5;
_m2 forceWalk true;
_m4 forceWalk true;
_m4 doMove (_m4 getPos [250, 270]);
_t = time;
private _fast = 0;
private _run = 0;
private _after = [-1, -1, -1, -1];
private _old = 0; // the longest time without a sign of the fourth one, s
waitUntil {
    sleep 1;
    _fast = _fast max (vectorMagnitude velocity _m1);
    if ((_after select 2) < 0) then { _run = _run max (vectorMagnitude velocity _m3) };
    { if ((_after select _forEachIndex) < 0 && { "tripEnd" in _x }) then { _after set [_forEachIndex, round (time - _t)] } } forEach _entries;
    if ((_after select 3) < 0) then { _old = _old max (time - ((_entries select 3) getOrDefault ["treatAt", 0])) };
    if (isForcedWalk _m4 && { time - _t > _round }) then {
        _m4 forceWalk false;
        _m4 doMove (getPosATL (_sides select 3 select 2));
    };
    (_after findIf { _x < 0 }) < 0 || { time - _t > 240 }
};
_m2 forceWalk false;
private _ends = _entries apply { _x getOrDefault ["tripEnd", "nothing"] };
[_id, (_ends select 0) isEqualTo "reached him" && { _fast > 2.6 }, format ["called from his round he runs there: %1 after %2 s of %3 m, %4 m/s", _ends select 0, _after select 0, round (_ways select 0), _fast toFixed 1]] call AIC_T_check;
[_id, (_ends select 1) isEqualTo "reached him" && { (_after select 1) > (_ways select 1) * 0.5 }, format ["one who is slow, but comes nearer, is not called back: %1 after %2 s of %3 m", _ends select 1, _after select 1, round (_ways select 1)]] call AIC_T_check;
terminate _script;
[_id, (_ends select 2) isEqualTo "reached him" && { _run > 3.5 }, format ["one who knelt at his post gets up and runs: %1 after %2 s of %3 m, %4 m/s", _ends select 2, _after select 2, round (_ways select 2), _run toFixed 1]] call AIC_T_check;
[_id, (_ends select 3) isEqualTo "reached him" && { (_after select 3) > _round }, format ["one who has to go a long way round is not called back while he gets on: %1 after %2 s, away from the man for the first %3 s", _ends select 3, _after select 3, round _round]] call AIC_T_check;
[_id, _old < 30, format ["and all the way the man counts as being helped (last sign of the helper %1 s ago at most, given up after 240)", round _old]] call AIC_T_check;
_t = time;
waitUntil { sleep 1; !(_m3 getVariable ["AIC_helping", false] || { _m2 getVariable ["AIC_helping", false] }) || { time - _t > 90 } };
sleep 1;
[_id, (toUpperANSI unitPos _m2) isEqualTo "DOWN", format ["one who lay in cover lies down again afterwards (%1)", unitPos _m2]] call AIC_T_check;
[_id, (_m3 distance2D _spot) < 4 && { (toUpperANSI unitPos _m3) isEqualTo "MIDDLE" } && { !(_m3 checkAIFeature "PATH") }, format ["afterwards he kneels at his post again (%1 m from it, %2)", (_m3 distance2D _spot) toFixed 1, unitPos _m3]] call AIC_T_check;

// 3. two men at their posts, one of them just called; the squad was in a fight and is calm again
private _g2 = _sides select 1 select 0;
private _rec = _gd get hashValue _g2;
private _posts = (units _g2) - [leader _g2, _m2] select [0, 2];
{ _x setVariable ["AIC_garrisonSpot", getPosATL _x]; _x setVariable ["AIC_pathOff", nil]; _x enableAI "PATH" } forEach _posts;
{ _rec set _x } forEach [["garrisonToken", _g2 getVariable ["AIC_orderToken", 0]], ["garrisonDone", true], ["lastEngaged", -1e6]];
(_posts select 0) setVariable ["AIC_helping", true];
[_g2, _rec, getPosATL leader _g2, 100, []] call AIC_fnc_monitorGarrison;
[_id, (_posts select 0) checkAIFeature "PATH" && { !((_posts select 1) checkAIFeature "PATH") }, format ["a calm garrison is held at its posts, but not the man who helps (%1)", _posts apply { _x checkAIFeature "PATH" }]] call AIC_T_check;
(_posts select 0) setVariable ["AIC_helping", nil];
