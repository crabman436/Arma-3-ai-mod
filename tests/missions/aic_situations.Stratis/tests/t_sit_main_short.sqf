// the small battle after the first fight ("play_won"), the main attack of the stronger side short of men (F38): its
// scout has reported, two small squads are free, the strongest one guards the base. Nobody is sent to an empty place
// meanwhile, and after AIC_OP_SHORT_WAIT s the base gives its squad and the attack goes. Not while an enemy who
// counts is near the base, and a place's own "garrison" stays whatever the attack lacks. The same for an attack that
// is under way and has lost a squad on the way
call compile preprocessFileLineNumbers "situation.sqf";
private _id = "SITSHORT";
private _main = "MODULE_Agia Marina";
// [the situation as it was before the operation was given up, commander of the west]
private _fnc_build = {
    private _sit = ["play_won"] call AIC_T_sitBuild;
    if (count _sit == 0) exitWith { [] };
    private _c = (_sit get "cmds") select ((_sit get "cmds") findIf { (_x get "side") isEqualTo west });
    _c set ["operation", createHashMap];
    _c set ["operationPause", -1];
    ([_c, _main] call AIC_fnc_getObjective) set ["opSkipUntil", -1];
    // (those who had been sent to the empty places by then are still at home)
    {
        if ((_y get "task") in ["RECON", "TRANSPORTED", "ATTACK"]) then {
            private _home = _y getOrDefault ["home", ""];
            { _y set _x } forEach [["task", "DEFEND"], ["objective", _home], ["taskPos", ([_c, _home] call AIC_fnc_getObjective) get "pos"], ["final", createHashMap], ["taskTime", time - 600]];
        };
    } forEach (_c get "groupData");
    [_sit, _c]
};
// the squads sent somewhere, without those of vehicles (men who still sit at a gun count as its crew here)
private _fnc_sent = {
    params ["_sit"];
    private _rows = ([_sit] call AIC_T_sitOrders) select { (_x select 0) isEqualTo "WEST" && { (_x select 2) in ["INF", "STATIC"] } && { (_x select 3) in ["ATTACK", "RECON"] } };
    diag_log text format ["AIC_TEST|%1|RESULT|%2", _id, [[_sit] call AIC_T_sitOrders] call AIC_T_sitText];
    _rows
};
private _fnc_text = { _this apply { format ["%1 %2 %3", _x select 1, _x select 3, _x select 4] } };
private _fnc_op = { (_this get "operation") getOrDefault ["main", ""] };

(call _fnc_build) params [["_sit", createHashMap], ["_c", createHashMap]];
if (count _c == 0) exitWith { [_id, false, "setup: the situation play_won is built"] call AIC_T_check };
[_c] call AIC_T_sitCycle;
[_id, (_c call _fnc_op) isEqualTo _main, format ["setup: the main attack is for the place the enemy holds (%1)", _c call _fnc_op]] call AIC_T_check;
private _sent = [_sit] call _fnc_sent;
private _away = _sent select { (_x select 4) isNotEqualTo "Agia Marina" };
[_id, _away isEqualTo [], format ["its main attack is short of men: nobody is sent to an empty place (%1)", _away call _fnc_text]] call AIC_T_check;
[_id, (_sent - _away) isEqualTo [], format ["nor do too few go there yet (%1)", (_sent - _away) call _fnc_text]] call AIC_T_check;
// two minutes later
(_c get "operation") set ["shortSince", time - 121];
for "_i" from 1 to 3 do { [_c] call AIC_T_sitCycle; sleep 0.2 };
_sent = ([_sit] call _fnc_sent) select { (_x select 4) isEqualTo "Agia Marina" };
[_id, (_sent findIf { (_x select 1) isEqualTo "Alpha 1-4" }) >= 0, format ["two minutes later the base gives its squad and the attack goes (%1)", _sent call _fnc_text]] call AIC_T_check;

// the attack is under way, one of its two squads was shot down before the assembly area: the other one waited there
// for men who never came, while the full squad stood at the base
call AIC_T_cleanup;
(call _fnc_build) params ["_sit3", "_c3"];
[_c3] call AIC_T_sitCycle;
private _g3 = grpNull;
{ if (groupId (_y get "group") isEqualTo "Alpha 1-3") then { _g3 = _y get "group" } } forEach (_c3 get "groupData");
[_c3, _g3, "ATTACK", ([_c3, _main] call AIC_fnc_getObjective) get "pos", _main, true] call AIC_fnc_queueOrder;
[_c3] call AIC_T_sitCycle;
private _under = (_c3 getOrDefault ["assaults", createHashMap]) getOrDefault [_main, createHashMap];
_sent = ([_sit3] call _fnc_sent) select { (_x select 4) isEqualTo "Agia Marina" };
[_id, (_under getOrDefault ["state", ""]) isEqualTo "STAGE" && { (_sent findIf { (_x select 1) isEqualTo "Alpha 1-3" }) >= 0 } && { (_sent findIf { (_x select 1) isEqualTo "Alpha 1-4" }) < 0 },
    format ["setup: an attack is under way with too few, the full squad is at the base (%1)", _sent call _fnc_text]] call AIC_T_check;
if ("shortSince" in (_c3 get "operation")) then { (_c3 get "operation") set ["shortSince", time - 121] };
for "_i" from 1 to 3 do { [_c3] call AIC_T_sitCycle; sleep 0.2 };
_sent = ([_sit3] call _fnc_sent) select { (_x select 4) isEqualTo "Agia Marina" };
[_id, (_sent findIf { (_x select 1) isEqualTo "Alpha 1-4" }) >= 0, format ["two minutes later the base sends its squad after it (%1)", _sent call _fnc_text]] call AIC_T_check;

// the same with an enemy squad near the base
call AIC_T_cleanup;
(call _fnc_build) params ["_sit2", "_c2"];
[_c2] call AIC_T_sitCycle;
(_c2 get "operation") set ["shortSince", time - 121];
(_c2 get "operation") set ["baseGives", true];
private _hq = _c2 get "hq";
_c2 set ["threats", (_c2 getOrDefault ["threats", []]) + [createHashMapFromArray [["pos", [(_hq select 0) + 600, _hq select 1, 0]], ["power", 8], ["count", 8], ["type", "INF"], ["members", []]]]];
private _want = (([_c2] call AIC_fnc_garrisonStatus) get "BASE_HQ") get "desired";
[_id, _want >= 8, format ["an enemy squad 600 m from the base: it keeps its guard (wants %1)", _want]] call AIC_T_check;
// (as in the battle that stood still for eight minutes: he fought a kilometre away, at the place in front of the base)
_c2 set ["threats", [createHashMapFromArray [["pos", [(_hq select 0) + 1000, _hq select 1, 0]], ["power", 7], ["count", 7], ["type", "INF"], ["members", []]]]];
_want = (([_c2] call AIC_fnc_garrisonStatus) get "BASE_HQ") get "desired";
[_id, _want <= 0, format ["the same squad 1000 m from it: it gives its men (wants %1)", _want]] call AIC_T_check;
_c2 set ["threats", []];
_want = (([_c2] call AIC_fnc_garrisonStatus) get "BASE_HQ") get "desired";
[_id, _want <= 0, format ["nobody near it: it keeps none back (wants %1)", _want]] call AIC_T_check;
([_c2, "BASE_HQ"] call AIC_fnc_getObjective) set ["garrison", 10];
_want = (([_c2] call AIC_fnc_garrisonStatus) get "BASE_HQ") get "desired";
[_id, _want >= 10, format ["a garrison the mission maker has set stays (wants %1)", _want]] call AIC_T_check;
// two bases, the enemy near one of them: the quiet one gives its men, the other one keeps its guard
([_c2, "BASE_HQ"] call AIC_fnc_getObjective) set ["garrison", 0];
private _second = [_c2, [(_hq select 0) - 3000, _hq select 1, 0], "SecondBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_second set ["owner", west];
_second set ["isBase", true];
_c2 set ["threats", [createHashMapFromArray [["pos", [(_hq select 0) + 600, _hq select 1, 0]], ["power", 8], ["count", 8], ["type", "INF"], ["members", []]]]];
private _wants = [_c2] call AIC_fnc_garrisonStatus;
private _two = ["BASE_HQ", _second get "id"] apply { (_wants getOrDefault [_x, createHashMap]) getOrDefault ["desired", -1] };
[_id, (_two select 0) >= 8 && { (_two select 1) == 0 }, format ["two bases, an enemy squad 600 m from one: that one keeps its guard, the other one gives (they want %1)", _two]] call AIC_T_check;
