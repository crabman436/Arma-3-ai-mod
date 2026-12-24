// what an ambush is there for (AIC_fnc_ambushCycle, AIC_fnc_ambushWatch, AIC_fnc_layMines, AIC_fnc_stopsCars): the enemy's
// lorry with men aboard does not get through, and the team comes away. Six at once, at six roads into villages, three for
// a NATO commander and three for an AAF one, with squads as the game has them; three of them have an engineer and mine
// their road. In each team but one there is a man who takes on a lorry by himself, and the medic stays at home; at the first
// place there is one launcher and no more, and he stays there (that road is mined). Five of the six
// lorries have to stop at the ambush: t_ambush has one, and one lorry says little
#include "\z\aic\addons\main\script_component.hpp"

private _id = "LORRIES";
{ _x params ["_a", "_b", "_f"]; _a setFriend [_b, _f]; _b setFriend [_a, _f] } forEach [[west, independent, 1], [west, east, 0], [independent, east, 0]];

// --- six roads --------------------------------------------------------------------------------------------
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
private _places = [];
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    private _dir = [_p, [500, 900, 1400, 2000, 3000], 30, 30] call AIC_T_dryDir;
    if (_dir < 0) then { continue };
    private _from = _p getPos [3000, _dir];
    private _way = [_p, 200, _from] call AIC_fnc_wayIn;
    if (_way isEqualTo []) then { continue };
    private _road = _way select 0;
    private _start = [_road getPos [240, _p getDir _road], 120] call AIC_fnc_roadPos;
    if (!isOnRoad _start || { (_start distance2D _road) < 140 } || { (_road distance2D _p) < 350 } || { (_places findIf { ((_x get "pos") distance2D _p) < 1500 }) >= 0 }) then { continue };
    _places pushBack createHashMapFromArray [["pos", _p], ["name", text _x], ["from", _from]];
    if (count _places >= 6) exitWith {};
} forEach (nearestLocations [_af, ["NameVillage", "NameCity"], 9000]);
if (count _places < 6) exitWith { [_id, format ["only %1 villages with a road for it", count _places]] call AIC_T_skip };

// --- three squads at each, one of them a full one ------------------------------------------------------------
private _set = [["ambushes", true], ["layMines", true], ["jevEnabled", false], ["useTransport", false], ["dynamicSquads", true], ["useHeadlessClients", false]];
private _cmds = [[west, _set] call AIC_T_cmd, [independent, _set] call AIC_T_cmd];
{
    private _place = _x;
    private _c = _cmds select (_forEachIndex % 2);
    private _side = _c get "side";
    private _p = _place get "pos";
    private _obj = [_c, _p, _place get "name", 200, 3, "LOCATION"] call AIC_fnc_addObjective;
    _obj set ["owner", _side];
    _obj set ["readyUntil", time + 300];
    ([_c, _place get "from", format ["Their place %1", _forEachIndex], 300, 3, "LOCATION"] call AIC_fnc_addObjective) set ["owner", east];
    private _squad = [_side, _p getPos [20, 0], 8] call AIC_T_realSquad;
    // (on mined roads one team of NATO and two of the AAF, by fire alone two of NATO and one of the AAF)
    private _mines = _forEachIndex in [0, 1, 3];
    { _x setUnitTrait ["engineer", _mines && { _forEachIndex == 1 }]; _x setUnitTrait ["explosiveSpecialist", false] } forEach units _squad;
    { _place set _x } forEach [["cmd", _c], ["obj", _obj], ["squad", _squad], ["mined", _mines], ["all", [_squad] + [[_side, _p getPos [40, 120], 3] call ([AIC_T_realSquad, AIC_T_squad] select (_forEachIndex == 0)), [_side, _p getPos [40, 240], 3] call AIC_T_squad]]];
} forEach _places;
sleep 2;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach _cmds;
{
    private _place = _x;
    private _c = _place get "cmd";
    private _objId = _place get "obj" get "id";
    { ((_c get "groupData") get hashValue _x) set ["home", _objId]; [_c, _x, "DEFEND", _place get "pos", _objId, true] call AIC_fnc_issueOrder } forEach (_place get "all");
} forEach _places;
sleep 1;
for "_i" from 1 to 3 do { { [_x] call AIC_fnc_ambushCycle } forEach _cmds; sleep 1 };
{
    private _entry = ((_x get "cmd") getOrDefault ["ambushes", createHashMap]) getOrDefault [_x get "obj" get "id", createHashMap];
    _x set ["entry", _entry];
    _x set ["team", _entry getOrDefault ["group", grpNull]];
} forEach _places;
private _out = _places select { !isNull (_x get "team") };
[_id, count _out == 6, format ["%1 of 6 places have sent a team out", count _out]] call AIC_T_check;
if (count _out < 6) exitWith {};
private _who = _out apply { ((units (_x get "team")) apply { [_x] call AIC_fnc_stopsCars }) };
[_id, ((_who select [1]) findIf { selectMax _x == 0 }) < 0, format ["in each team but the first there is one who takes on a lorry by himself (2 with his main weapon, 1 with a launcher: %1)", _who]] call AIC_T_check;
private _tubesAt = ((_out select 0) get "all") apply { { ([_x] call AIC_fnc_rocketsLeft) > 0 } count units _x };
private _tubesOut = { ([_x] call AIC_fnc_rocketsLeft) > 0 } count units ((_out select 0) get "team");
[_id, _tubesAt isEqualTo [1, 0, 0] && { _tubesOut == 0 }, format ["at the first place the only launcher stays at home (squads there %1, team %2)", _tubesAt, _tubesOut]] call AIC_T_check;
[_id, (_out findIf { (_x get "cmd" get "side") isEqualTo independent && { selectMax ((units (_x get "team")) apply { [_x] call AIC_fnc_stopsCars }) < 2 } }) < 0, "with the AAF it is the marksman with his 7.62 mm, before the launcher"] call AIC_T_check;
[_id, (_out findIf { ((units (_x get "squad")) findIf { _x getUnitTrait "medic" }) < 0 || { count units (_x get "squad") < 4 } }) < 0, format ["the medic and half of the men stay at home (men at home %1, in the teams %2)", _out apply { count units (_x get "squad") }, _out apply { count units (_x get "team") }]] call AIC_T_check;

// --- in place -----------------------------------------------------------------------------------------------
private _t0 = time;
private _fnc_field = { params ["_place"]; private _all = (_place get "cmd") getOrDefault ["minefields", []]; private _i = _all findIf { (_x get "objective") isEqualTo (_place get "obj" get "id") }; if (_i < 0) then { createHashMap } else { _all select _i } };
waitUntil {
    sleep 2;
    time - _t0 > 500 || { (_out findIf {
        ((_x get "entry") get "state") isEqualTo "GO" || { ((units (_x get "team")) findIf { stance _x != "PRONE" }) >= 0 }
        || { (_x get "mined") && { !(([_x] call _fnc_field) getOrDefault ["laid", false]) } }
    }) < 0 }
};
private _ready = { ((_x get "entry") get "state") isEqualTo "WAIT" } count _out;
private _fields = (_out select { _x get "mined" }) apply { count (([_x] call _fnc_field) getOrDefault ["mines", []]) };
[_id, _ready == 6 && { _fields isEqualTo [AIC_MINES, AIC_MINES, AIC_MINES] }, format ["after %1 s %2 teams lie in wait, mines on the three roads: %3", round (time - _t0), _ready, _fields]] call AIC_T_check;

// --- six lorries --------------------------------------------------------------------------------------------
{
    private _p = _x get "pos";
    private _road = (_x get "entry") get "road";
    (["O_Truck_03_transport_F", [_road getPos [240, _p getDir _road], 150] call AIC_fnc_roadPos] call AIC_T_veh) params ["_v", "_g"];
    _v setDir (_v getDir _road);
    private _aboard = [east, (getPosATL _v) getPos [12, 90], 4] call AIC_T_squad;
    { _x moveInCargo _v } forEach units _aboard;
    _g setBehaviour "CARELESS";
    private _w = _g addWaypoint [_road, 0];
    _w setWaypointCompletionRadius 15;
    _g addWaypoint [_p, 0];
    _x set ["road", _road];
    _x set ["lorry", _v];
    _x set ["driver", driver _v];
    _x set ["men", count units (_x get "team")];
    _x set ["min", 1e9];
    _x set ["stopped", []];
} forEach _out;
_t0 = time;
waitUntil {
    sleep 0.2;
    {
        private _v = _x get "lorry";
        private _past = ((_x get "road") distance2D (_x get "pos")) - (_v distance2D (_x get "pos"));
        _x set ["min", (_x get "min") min (_v distance2D (_x get "road"))];
        _x set ["past", _past];
        if ((_x get "stopped") isEqualTo [] && { !canMove _v || { !alive (_x get "driver") } }) then { _x set ["stopped", [round (time - _t0), round _past, ["driver dead", "cannot move"] select !canMove _v]] };
    } forEach _out;
    time - _t0 > 100 || { (_out findIf { (_x get "stopped") isEqualTo [] && { (_x get "past") < 200 } }) < 0 }
};
sleep 5;
{
    private _past = ((_x get "road") distance2D (_x get "pos")) - ((_x get "lorry") distance2D (_x get "pos"));
    _x set ["held", (_x get "stopped") isNotEqualTo [] && { _past < 100 } && { (_x get "min") < 60 }];
    diag_log text format ["AIC_TEST|%1|INFO|%2, %3, %4: %5; [s, m past the ambush, how] %6, now %7 m past it, damage %8, ambush %9, mines left %10", _id, _x get "name", _x get "cmd" get "side", ["no mines", "mined"] select (_x get "mined"),
        ["GOT THROUGH", "stopped"] select (_x get "held"), _x get "stopped", round _past, (damage (_x get "lorry")) toFixed 2, (_x get "entry") get "state", count (([_x] call _fnc_field) getOrDefault ["mines", []])];
} forEach _out;
private _held = { _x get "held" } count _out;
private _byFire = { _x get "held" && { !(_x get "mined") } } count _out;
[_id, _byFire >= 2, format ["%1 of the 3 lorries on roads without mines are stopped, by fire alone", _byFire]] call AIC_T_check;
[_id, _held >= 5, format ["%1 of 6 lorries are stopped at the ambush (%2 of 3 on mined roads, %3 of 3 by fire alone)", _held, { _x get "held" && { _x get "mined" } } count _out, { _x get "held" && { !(_x get "mined") } } count _out]] call AIC_T_check;

// --- and the teams come away ---------------------------------------------------------------------------------
_t0 = time;
private _fnc_task = { params ["_place"]; (((_place get "cmd") get "groupData") getOrDefault [hashValue (_place get "team"), createHashMap]) getOrDefault ["task", ""] };
waitUntil { sleep 2; time - _t0 > AIC_AMBUSH_FIGHT + 60 || { (_out findIf { ([_x] call _fnc_task) isEqualTo "AMBUSH" }) < 0 } };
private _left = _out apply { [{ alive _x } count units (_x get "team"), _x get "men", [_x] call _fnc_task] };
[_id, ({ (_x select 0) * 2 >= (_x select 1) && { (_x select 2) isNotEqualTo "AMBUSH" } } count _left) >= 5, format ["at the order to go home the teams have half of their men or more ([men left, of, task] %1)", _left]] call AIC_T_check;
{ _x set ["minefields", []] } forEach _cmds;
{ deleteVehicle _x } forEach allMines;
