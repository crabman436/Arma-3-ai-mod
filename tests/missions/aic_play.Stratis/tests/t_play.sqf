// play: the small battle as a player starts it, set up with the modules of the editor only. Both commanders run, every
// squad gets orders, the empty place between them is taken, the two armies meet and somebody goes on to attack.
// Rows every 60 s, "AIC_TEST|PLAY|RESULT|<name>|<value>" at the end. The whole battle: SOAK=2400.
// The watcher (common/watch.sqf) runs beside it and ends it at the first sign of trouble, or when a side has
// nobody left. Five minutes (SOAK=300) are a useful check: green means that the modules start both
// commanders, nothing blows up by itself in the first minute, every group gets something to do, the empty
// place between them is taken (it falls after 150 to 230 s), somebody attacks, men die in the fight, both
// commanders plan all the time and the server keeps its frames. It says nothing about what happens later:
// that needs the long run (an army that goes quiet is noticed after 11 minutes or so, F38).
private _id = "PLAY";
private _dur = (missionNamespace getVariable ["AIC_T_SOAK", 2400]) max 300;
private _t0 = time;
private _fnc_result = {
    params ["_name", "_value"];
    diag_log text format ["AIC_TEST|PLAY|RESULT|%1|%2", _name, _value];
};
AIC_ns set ["debug", true];
private _killLog = call AIC_T_killLog;

waitUntil { sleep 1; ([west, east] findIf { count ([_x] call AIC_fnc_getCommander) == 0 }) < 0 || { time - _t0 > 60 } };
private _cmds = [west, east] apply { [_x] call AIC_fnc_getCommander };
[_id, (_cmds findIf { count _x == 0 }) < 0, format ["the modules started both commanders (after %1 s)", round (time - _t0)]] call AIC_T_check;
if ((_cmds findIf { count _x == 0 }) >= 0) exitWith { removeMissionEventHandler ["EntityKilled", _killLog] };

call compile preprocessFileLineNumbers "watch.sqf";
private _watch = [_cmds] call AIC_T_watch;
private _fnc_men = { params ["_s"]; { alive _x && { side group _x isEqualTo _s } } count allUnits };
private _fnc_owners = {
    ((_cmds select 0) get "objectives") apply { [_x get "name", _x getOrDefault ["owner", sideUnknown]] }
};
private _start = [west, east] apply { [_x] call _fnc_men };
["places", call _fnc_owners] call _fnc_result;
["men_at_start", _start] call _fnc_result;
{
    private _c = _x;
    [format ["settings_%1", _c get "side"], ["aggression", "loopInterval", "debugMarkers", "autoObjectives"] apply { [_x, [_c, _x] call AIC_fnc_getSetting] }] call _fnc_result;
} forEach _cmds;

private _tasks = createHashMap;     // group -> tasks it had
private _still = createHashMap;     // group -> [where it was, since when, longest time it stood with a way to go, what it had to do]
private _taken = [];                // [s, place, owner]
private _was = createHashMapFromArray (call _fnc_owners);
private _lateCycle = 0;
private _next = 60;
private _attacks = createHashMap;
private _fps = [diag_fps];
while { time - _t0 < _dur && { !(_watch get "stopped") } } do {
    sleep 5;
    private _t = time - _t0;
    _fps pushBack diag_fps;
    {
        _x params ["_name", "_owner"];
        if (_owner isNotEqualTo (_was getOrDefault [_name, sideUnknown])) then {
            _taken pushBack [round _t, _name, _owner];
            _was set [_name, _owner];
            diag_log text format ["AIC_TEST|SOAKSTAT|%1 s|%2 is now %3", round _t, _name, _owner];
        };
    } forEach (call _fnc_owners);
    {
        private _c = _x;
        _lateCycle = _lateCycle max (time - (_c getOrDefault ["lastPlanTime", time]));
        {
            private _g = _y getOrDefault ["group", grpNull];
            if (isNull _g || { ((units _g) findIf { alive _x }) < 0 }) then { continue };
            private _task = _y getOrDefault ["task", "IDLE"];
            private _key = format ["%1 %2", _c get "side", groupId _g];
            (_tasks getOrDefault [_key, [], true]) pushBackUnique _task;
            if (_task isEqualTo "ATTACK") then { (_attacks getOrDefault [_y getOrDefault ["objective", ""], [], true]) pushBackUnique _key };
            private _at = getPosATL leader _g;
            private _to = _y getOrDefault ["taskPos", []];
            private _row = _still getOrDefault [_key, [_at, time, 0, ""], true];
            // (it stands: less than 15 m in this time, no enemy near, more than 100 m to go. Who defends has got there
            // when he is in the ground round his post, or in the place if it has no posts: AIC_fnc_monitorOrders. A parked
            // vehicle stands where AIC_fnc_parkVehicles put it, one that guards a road at its own post: AIC_fnc_garrisonVehicles)
            private _reach = 100;
            if (_task isEqualTo "DEFEND") then {
                private _obj = _y getOrDefault ["objective", ""];
                private _post = _y getOrDefault ["defendPost", []];
                if (count _post >= 2 && { (_y getOrDefault ["defendSectorObj", ""]) isEqualTo _obj }) then {
                    _to = _post;
                    _reach = 100 max ((_y getOrDefault ["defendPostR", 0]) + 25);
                } else {
                    private _places = (_c getOrDefault ["objectives", []]) select { (_x getOrDefault ["id", ""]) isEqualTo _obj };
                    if (_places isNotEqualTo []) then { _reach = 100 max (((_places select 0) getOrDefault ["radius", 100]) min 200) };
                };
                private _own = (vehicle leader _g) getVariable ["AIC_vehPost", []];
                if ((_y getOrDefault ["vehPosts", false]) isEqualTo true && { _own isNotEqualTo [] }) then { _to = _own select 0; _reach = 50 };
                if ((_y getOrDefault ["inPark", false]) isEqualTo true) then { _to = [] };
            };
            private _goes = _to isNotEqualTo [] && { (_to distance2D _at) > _reach } && { !(_task in ["IDLE", "TRANSPORT"]) };
            if (!_goes || { (_at distance2D (_row select 0)) > 15 } || { (behaviour leader _g) isEqualTo "COMBAT" }) then {
                _row set [0, _at];
                _row set [1, time];
            } else {
                private _s = time - (_row select 1);
                if (_s > (_row select 2)) then { _row set [2, _s]; _row set [3, format ["%1 at %2, %3 m to go", _task, mapGridPosition _at, round (_to distance2D _at)]] };
            };
        } forEach (_c get "groupData");
    } forEach _cmds;
    if (_t >= _next) then {
        diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|west %2 men, east %3 men, %4 fps|%5|known enemies: west %6, east %7", round (_next / 60), [west] call _fnc_men, [east] call _fnc_men, round diag_fps,
            call _fnc_owners, count ((_cmds select 0) getOrDefault ["knownEnemies", []]), count ((_cmds select 1) getOrDefault ["knownEnemies", []])];
        {
            private _c = _x;
            private _rows = (values (_c get "groupData")) select { !isNull (_x getOrDefault ["group", grpNull]) } apply {
                private _g = _x get "group";
                private _to = _x getOrDefault ["taskPos", []];
                format ["%1 %2 %3 men %4>%5 %6 %7 m to go, %8, morale %9", groupId _g, _x getOrDefault ["type", ""], { alive _x } count units _g, _x getOrDefault ["task", ""], _x getOrDefault ["objective", ""], mapGridPosition leader _g,
                    if (_to isEqualTo []) then { "-" } else { round (_to distance2D leader _g) }, behaviour leader _g, (_x getOrDefault ["morale", 1]) toFixed 1]
            };
            diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|%2 %3|%4", round (_next / 60), _c get "side", _c getOrDefault ["stance", ""], _rows joinString "; "];
        } forEach _cmds;
        _next = _next + 60;
    };
};

_watch call AIC_T_watchStop;
removeMissionEventHandler ["EntityKilled", _killLog];
private _end = [west, east] apply { [_x] call _fnc_men };
["taken", _taken] call _fnc_result;
["men_at_end", _end] call _fnc_result;
["tasks", _tasks toArray false] call _fnc_result;
["attackers", _attacks toArray false] call _fnc_result;
["stood", (_still toArray false) apply { [_x select 0, round ((_x select 1) select 2), (_x select 1) select 3] }] call _fnc_result;
private _sum = 0;
{ _sum = _sum + _x } forEach _fps;
["fps", [round (_sum / count _fps), round selectMin _fps]] call _fnc_result;
["longest_plan_gap", round _lateCycle] call _fnc_result;

private _none = (_tasks toArray false) select { ((_x select 1) - ["IDLE"]) isEqualTo [] };
[_id, _none isEqualTo [], format ["every group got something to do (without: %1)", _none apply { _x select 0 }]] call AIC_T_check;
[_id, _lateCycle < 120, format ["both commanders plan all the time (longest gap %1 s)", round _lateCycle]] call AIC_T_check;
private _bay = _taken select { (_x select 1) isEqualTo "Bay" };
[_id, _bay isNotEqualTo [], format ["the empty place between them is taken (%1)", _bay]] call AIC_T_check;
[_id, count _attacks > 0, format ["somebody attacks (%1)", keys _attacks]] call AIC_T_check;
[_id, ((_end select 0) + (_end select 1)) < ((_start select 0) + (_start select 1)), format ["the armies meet: %1 men of %2 and %3 of %4 left", _end select 0, _start select 0, _end select 1, _start select 1]] call AIC_T_check;
private _stood = (_still toArray false) select { ((_x select 1) select 2) > 420 };
[_id, _stood isEqualTo [], format ["nobody stands about for 7 min with a way to go and no enemy (%1)", _stood apply { [_x select 0, round ((_x select 1) select 2), (_x select 1) select 3] }]] call AIC_T_check;
