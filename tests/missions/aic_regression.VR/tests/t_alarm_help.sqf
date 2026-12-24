// what an alarm is answered with (setting "earlyAlarm", AIC_fnc_buildTargets): four squads gather 980 m from a
// village, one man of each has been seen. With the alarm the village asks for help, and the planner sends what four
// squads take, though its garrison would be enough for the four men. Not without an alarm, not for one squad, not
// for an enemy who is at home there, not with the setting off. Two trucks count as two squads until somebody gets
// off. The help goes on after the alarm while the enemy is still seen there. In a place just taken the last ones inside
// it are no attack. While the village asks, a base with only one armed car makes it the quick-reaction force, and it goes,
// but not when nobody else would be left in the base. Two villages in alarm because of the same squads: only the one
// they are nearer to asks for help against them, each for its own when there are two forces.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "ALHELP";
private _c = [west, [
    ["earlyAlarm", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["aggression", 0.5], ["useAir", false], ["useTransport", false], ["useQRF", false],
    ["useMorale", false], ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["dynamicSquads", false],
    ["cacheDistance", 0], ["manageDynSim", false], ["fortifyObjectives", false], ["replanOnContact", false]
]] call AIC_T_cmd;
_c set ["stance", "BALANCED"];
private _set = _c get "settings";
private _gd = _c get "groupData";
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["prevOwner", _owner], ["urban", false], ["estPower", 0]];
    _o
};
private _base = ["AhBase", [-2500, 0] call AIC_T_at, west] call _fnc_obj;
_base set ["isBase", true];
private _village = ["AhVillage", [-1500, 2500] call AIC_T_at, west] call _fnc_obj;
private _vid = _village get "id";
private _vPos = _village get "pos";
private _army = [];
for "_i" from 0 to 6 do { _army pushBack ([west, (_base get "pos") getPos [30 + 10 * _i, 51 * _i], 8] call AIC_T_squad) };
private _inside = [west, _vPos, 8] call AIC_T_squad;
private _where = _vPos getPos [980, 0];
private _enemies = [0, 90, 180, 270] apply { [east, _where getPos [60, _x], 8] call AIC_T_squad };
{ { _x disableAI "ALL"; _x allowDamage false } forEach units _x } forEach _enemies;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_give = {
    params ["_groups", "_obj"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _obj get "id"], ["home", _obj get "id"], ["taskPos", +(_obj get "pos")], ["taskTime", time]];
    } forEach _groups;
};
[_army, _base] call _fnc_give;
[[_inside], _village] call _fnc_give;

// what the general knows: [[group, type, power, position]], and whether the village is in alarm
private _fnc_know = {
    params ["_list", ["_alarm", true]];
    _c set ["knownEnemies", _list apply {
        _x params ["_g", "_type", "_pw", ["_p", getPosATL leader (_x select 0)]];
        createHashMapFromArray [["group", _g], ["side", east], ["type", _type], ["power", _pw], ["powerSeen", _pw], ["pos", [_p select 0, _p select 1, 0]], ["err", 5], ["vel", [0, 0, 0]],
            ["lastSeen", time], ["known", [leader _g]], ["gunCars", 0], ["airborne", false]]
    }];
    [_c] call AIC_fnc_clusterThreats;
    { _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked"];
    if (_alarm) then { _village set ["alarmTime", time]; _village set ["alarmPos", +_where] };
};
// the planner's orders for the village to groups that are not there: [group, task]
private _fnc_plan = {
    [_c] call AIC_fnc_scoreObjectives;
    ([_c] call AIC_fnc_allocateForces) select { (_x get "objective") isEqualTo _vid && { (_x get "group") isNotEqualTo _inside } } apply { [_x get "group", _x get "task"] }
};
private _one = _enemies apply { [_x, "INF", 1] };

[_one, false] call _fnc_know;
private _p = call _fnc_plan;
private _there = ((_c get "garrisons") getOrDefault [_vid, createHashMap]) getOrDefault ["present", -1];
[_id, _p isEqualTo [] && { _there >= 7 }, format ["no alarm: nobody goes to the village for four men seen %1 m from it (%2 power there)", round (_where distance2D _vPos), _there]] call AIC_T_check;
[_one] call _fnc_know;
_p = call _fnc_plan;
private _power = 0;
{ _power = _power + (((_x select 0) call _fnc_rec) get "power") } forEach _p;
[_id, count _p >= 2 && { (_p findIf { (_x select 1) isNotEqualTo "REINFORCE" }) < 0 } && { (_village getOrDefault ["helpAsked", -1]) >= 0 },
    format ["the alarm: %1 squads set out (%2 power), %3", count _p, _power, _p apply { _x select 1 }]] call AIC_T_check;
[_id, _power + _there >= 24 && { _power <= 40 }, format ["enough for four squads, and not everybody (%1 with the garrison, %2 of 7 squads)", _power + _there, count _p]] call AIC_T_check;
[[_one select 0]] call _fnc_know;
_p = call _fnc_plan;
[_id, _p isEqualTo [] && { !("helpAsked" in _village) }, format ["an alarm for one squad: its garrison is enough (%1 set out)", count _p]] call AIC_T_check;
private _theirs = ["AhTheirs", _where, east] call _fnc_obj;
_theirs set ["failedUntil", time + 1000];
[_one] call _fnc_know;
_p = call _fnc_plan;
[_id, _p isEqualTo [] && { !("helpAsked" in _village) }, format ["four squads in a place of their own beside it: no help is asked for (%1 set out)", count _p]] call AIC_T_check;
_theirs set ["owner", west];
_theirs set ["givenUntil", time + 1000];
_set set ["earlyAlarm", false];
[_one] call _fnc_know;
_p = call _fnc_plan;
[_id, _p isEqualTo [], format ["with the setting off nobody goes before they are nearer (%1)", count _p]] call AIC_T_check;
_set set ["earlyAlarm", true];

// --- the alarm is over, they are still there ----------------------------------------------------------------------
[_one] call _fnc_know;
{ _village set _x } forEach [["alarmTime", time - 310], ["helpAsked", time - 20]];
_p = call _fnc_plan;
[_id, count _p >= 2 && { (time - (_village get "helpAsked")) < 5 }, format ["the alarm was 310 s ago, they are still seen: help still goes (%1 squads)", count _p]] call AIC_T_check;
[_one] call _fnc_know;
{ _x set ["lastSeen", time - 310] } forEach (_c get "knownEnemies");
{ _village set _x } forEach [["alarmTime", time - 310], ["helpAsked", time - 20]];
_p = call _fnc_plan;
[_id, _p isEqualTo [] && { (time - (_village get "helpAsked")) > 15 }, format ["nobody has seen them for 310 s: no more help (%1)", count _p]] call AIC_T_check;

// --- a place just taken -------------------------------------------------------------------------------------------
private _last = _enemies apply { [_x, "INF", 1, _vPos getPos [100, 90 * (_enemies find _x)]] };
_village set ["takenTime", time];
[_last] call _fnc_know;
_p = call _fnc_plan;
[_id, !("helpAsked" in _village), format ["taken a moment ago, the last enemies are still inside: it asks for no help (%1 set out)", count _p]] call AIC_T_check;
[_one] call _fnc_know;
_p = call _fnc_plan;
[_id, count _p >= 2 && { "helpAsked" in _village }, format ["four squads gather outside of it to take it back: it does (%1 squads)", count _p]] call AIC_T_check;
_village deleteAt "takenTime";
[_last] call _fnc_know;
_p = call _fnc_plan;
[_id, count _p >= 2 && { "helpAsked" in _village }, format ["the same men inside a place that was ours all the time: it does (%1 squads)", count _p]] call AIC_T_check;

// --- trucks ---------------------------------------------------------------------------------------------------
[(_enemies select [0, 3]) apply { [_x, "MOTOR", 1] }] call _fnc_know;
_p = call _fnc_plan;
private _n3 = count _p;
[_id, _n3 >= 1 && { "helpAsked" in _village }, format ["three trucks stop there, nobody has got off yet: %1 squads set out", _n3]] call AIC_T_check;
[[[_enemies select 0, "MOTOR", 1], [_enemies select 1, "INF", 1]]] call _fnc_know;
_p = call _fnc_plan;
[_id, _p isEqualTo [], format ["a truck and the squad that got off it are one squad (%1 set out)", count _p]] call AIC_T_check;

// --- a base with one armed car ----------------------------------------------------------------------------------
{ { deleteVehicle _x } forEach units _x } forEach (_army select [1, 6]);
(["B_MRAP_01_hmg_F", (_base get "pos") getPos [60, 90]] call AIC_T_veh) params ["_car", "_crew"];
_set set ["useQRF", true];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[[_army select 0, _crew], _base] call _fnc_give;
private _fnc_qrf = {
    [[_army select 0, _crew], _base] call _fnc_give;
    [_c] call AIC_fnc_garrisonCycle;
    ((_crew call _fnc_rec) getOrDefault ["role", ""]) isEqualTo "QRF"
};
private _two = _one select [0, 2];
[_two, false] call _fnc_know;
private _before = call _fnc_qrf;
[_two] call _fnc_know;
call _fnc_plan;
private _then = call _fnc_qrf;
[_id, !_before && { _then }, format ["the only armed car of the base is its quick-reaction force once the village asks (%1, before %2)", _then, _before]] call AIC_T_check;
_p = call _fnc_plan;
[_id, _p isEqualTo [[_crew, "REINFORCE"]], format ["and goes there, the base keeps its squad (%1)", _p apply { [typeOf vehicle leader (_x select 0), _x select 1] }]] call AIC_T_check;
{ _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked"];
(_crew call _fnc_rec) set ["qrfSince", time - 1000];
[_id, !(call _fnc_qrf), "nobody asks any more: the car is one of the base's again"] call AIC_T_check;
{ deleteVehicle _x } forEach units (_army select 0);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_two] call _fnc_know;
call _fnc_plan;
_then = call _fnc_qrf;
_p = call _fnc_plan;
[_id, _then && { "helpAsked" in _village } && { _p isEqualTo [] }, format ["the village asks again, but the car is alone in the base now: it stays (%1)", _p apply { [typeOf vehicle leader (_x select 0), _x select 1] }]] call AIC_T_check;

// --- two villages in alarm ----------------------------------------------------------------------------------------
private _other = ["AhOther", _where getPos [1150, 90], west] call _fnc_obj;
private _between = _where getPos [500, 90];
// [where the four squads are, the alarm of the village, the alarm of the other one] -> who asks
private _fnc_ask = {
    params ["_at", "_vAlarm", "_oAlarm"];
    [_enemies apply { [_x, "INF", 1, (_at select (_enemies find _x)) getPos [40, 90 * (_enemies find _x)]] }] call _fnc_know;
    _village set ["alarmPos", +_vAlarm];
    _other deleteAt "helpAsked";
    { _other set _x } forEach [["alarmTime", time], ["alarmPos", +_oAlarm]];
    call _fnc_plan;
    ["helpAsked" in _village, "helpAsked" in _other]
};
private _asks = [[_where, _where, _where, _where], _where, _where] call _fnc_ask;
[_id, _asks isEqualTo [true, false], format ["both report the same four squads: the village they are nearer to asks for help, the other one does not (%1)", _asks]] call AIC_T_check;
_asks = [[_between, _between, _between, _between], _between, _between] call _fnc_ask;
[_id, _asks isEqualTo [false, true], format ["they are nearer to the other one now: it asks, and only it (%1)", _asks]] call AIC_T_check;
_asks = [[_where, _where, _between, _between], _where, _between] call _fnc_ask;
[_id, _asks isEqualTo [true, true], format ["two squads in front of each: both ask (%1)", _asks]] call AIC_T_check;
