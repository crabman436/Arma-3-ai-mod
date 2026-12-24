// where helicopters fly and where they pick up (setting "safeFlights"): the way leads round the
// town under attack too (AIC_fnc_flightPath), no helicopter comes to a squad in the enemy's sight
// (AIC_fnc_airPickup), and one that stays on its pad is started again, then called off
// (AIC_fnc_transportCycle). The three places and the flight are the ones of a battle on Altis in
// which a helicopter was shot down over the town it flew to
private _id = "AIRWAYS";
private _c = [west, [["safeFlights", true], ["useHeadlessClients", false], ["useParadrop", false], ["useAirlift", false], ["useFastRope", false], ["heliTransportDistance", 1000], ["transportMinDistance", 1000], ["manageGarrisons", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _set = _c get "settings";
private _town = [-1000, -1000] call AIC_T_at;
private _ne = _town vectorAdd [448, 704, 0];
private _no = _town vectorAdd [-220, 1395, 0];
private _from = _town vectorAdd [2507, 2646, 0];
private _to = _town vectorAdd [-630, 321, 0];
private _objs = [[_town, "AirTown", 400], [_ne, "AirNorthEast", 200], [_no, "AirNorth", 200]] apply {[_c, _x select 0, _x select 1, _x select 2, 1, "MARKER"] call AIC_fnc_addObjective};
{_x set ["owner", east]} forEach _objs;

// the least distance of a way from a point, every 10 m
private _fnc_least = {
    params ["_way", "_p"];
    private _least = 1e6;
    for "_i" from 1 to (count _way - 1) do {
        private _a = _way select (_i - 1);
        private _b = _way select _i;
        private _n = ceil ((_a distance2D _b) / 10);
        for "_k" from 0 to _n do {_least = _least min ((_a vectorAdd ((_b vectorDiff _a) vectorMultiply (_k / _n))) distance2D _p)};
    };
    round _least
};
private _fnc_dists = {params ["_way"]; [_town, _ne, _no] apply {[_way, _x] call _fnc_least}};
private _fnc_way = {params ["_a", "_via", "_b"]; if (_via isEqualTo []) then {[_a, _b]} else {[_a, _via, _b]}};
private _straight = [[_from, _to]] call _fnc_dists;
private _before = [[_from, [_c, _from, _to] call AIC_fnc_flightPath, _to] call _fnc_way] call _fnc_dists;
private _t0 = diag_tickTime;
private _via = [_c, _from, _to, false, true] call AIC_fnc_flightPath;
private _ms = (diag_tickTime - _t0) * 1000;
private _new = [[_from, _via, _to] call _fnc_way] call _fnc_dists;
[_id, (_straight select 1) < 495, format ["setup: the straight way leads too near the place in the north-east (m from the three places: %1, 495 or more is asked there; the detour without the setting: %2)", _straight, _before]] call AIC_T_check;
// (the LZ is 707 m from the middle of the town: 0.8 of that, the others their radius and 300 m)
[_id, _via isNotEqualTo [] && {(_new select 0) >= 560} && {(_new select 1) >= 495} && {(_new select 2) >= 495}, format ["the way to an LZ behind the town keeps clear of all three places (%1 m; 560, 495, 495 or more), %2 ms", _new, round _ms]] call AIC_T_check;
private _home = [[_to, [_c, _to, _from, false, true] call AIC_fnc_flightPath, _from] call _fnc_way] call _fnc_dists;
[_id, (_home select 0) >= 560 && {(_home select 1) >= 495} && {(_home select 2) >= 495}, format ["and so does the way home (%1 m)", _home]] call AIC_T_check;
{_x set ["owner", west]} forEach _objs;
[_id, ([_c, _from, _to, false, true] call AIC_fnc_flightPath) isEqualTo [], "no detour round places that are ours"] call AIC_T_check;

// a squad, a helicopter and a truck; the enemy comes near
private _base = [1500, -2500] call AIC_T_at;
private _goal = [1500, 1500] call AIC_T_at;
private _own = [_c, _base, "AirBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_own set ["owner", west];
private _heli = ["B_Heli_Transport_01_F", _base getPos [900, 180]] call AIC_T_veh;
private _truck = ["B_Truck_01_transport_F", _base getPos [120, 90]] call AIC_T_veh;
private _sq = [west, _base getPos [40, 0], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_ride = {
    params ["_enemy", "_threatDist", "_on"];
    _set set ["safeFlights", _on];
    _c set ["threats", []];
    _c set ["knownEnemies", if (_enemy <= 0) then {[]} else {[createHashMapFromArray [["pos", (getPosATL (leader _sq)) getPos [_enemy, 270]], ["time", time]]]}];
    _c set ["garrisons", createHashMapFromArray [[_own get "id", createHashMapFromArray [["threat", 0], ["threatDist", _threatDist]]]]];
    _c deleteAt "transportPool";
    private _g = [_c, _sq, _goal] call AIC_fnc_findTransport;
    ["nobody", "helicopter", "truck"] select (1 + ([_heli select 1, _truck select 1] find _g))
};
private _got = [[0, 1e6, true], [600, 1e6, true], [900, 1e6, true], [0, 850, true], [0, 1200, true], [600, 850, false]] apply {_x call _fnc_ride};
[_id, _got isEqualTo ["helicopter", "truck", "helicopter", "truck", "helicopter", "helicopter"],
    format ["who comes: nobody near, enemy 600 m, 900 m, enemy 650 m before our place, 1000 m, setting off: %1", _got]] call AIC_T_check;

// a helicopter that does not take off: its pilot stays where he is
_set set ["safeFlights", true];
{_c set [_x, []]} forEach ["threats", "knownEnemies"];
_c deleteAt "transportPool";
private _hRec = _gd get hashValue (_heli select 1);
private _sRec = _gd get hashValue _sq;
private _ok = [_c, _heli select 1, _sq, _goal, "ATTACK", _goal, ""] call AIC_fnc_orderTransport;
// (not by an empty tank: then it cannot move at all, and the ride is called off for that at once)
private _air = _heli select 0;
(driver _air) disableAI "MOVE";
sleep 1;
[_id, _ok && {canMove _air} && {(fuel _air) > 0.5} && {(_sRec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"} && {[_air] call AIC_fnc_isLanded}, format ["setup: the ride is on (%1, the squad: %2), the helicopter could fly and stands on its pad (fuel %3)", _ok, _sRec getOrDefault ["task", ""], (fuel _air) toFixed 2]] call AIC_T_check;
[_c] call AIC_fnc_transportCycle;
private _early = "airStart" in _hRec;
_sRec set ["phaseTime", time - 100];
[_c] call AIC_fnc_transportCycle;
private _started = "airStart" in _hRec && {(_sRec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"};
_hRec set ["airStart", time - 100];
[_c] call AIC_fnc_transportCycle;
private _task = _sRec getOrDefault ["task", ""];
[_id, _ok && {!_early} && {_started} && {_task isNotEqualTo "TRANSPORTED"}, format ["a helicopter that stays on its pad is started again after 90 s (%1, at once: %2) and called off 90 s later (the squad: %3)", _started, _early, _task]] call AIC_T_check;

// measured, not checked: a pilot waits on his pad for men who are ordered into his helicopter far away (what
// AIC_fnc_rideGetIn has cured). Does he take off by himself, and if not, does the second start get him into the air?
(driver _air) enableAI "MOVE";
private _fnc_up = {
    params ["_max"];
    private _t1 = time;
    waitUntil {sleep 1; ((getPosATL _air) select 2) > 10 || {time - _t1 > _max}};
    if (((getPosATL _air) select 2) > 10) then {round (time - _t1)} else {-1}
};
_ok = [_c, _heli select 1, _sq, _goal, "ATTACK", _goal, ""] call AIC_fnc_orderTransport;
{_x assignAsCargo _air} forEach units _sq;
(units _sq) orderGetIn true;
private _alone = [60] call _fnc_up;
private _again = -1;
if (_alone < 0) then {
    _sRec set ["phaseTime", time - 100];
    [_c] call AIC_fnc_transportCycle;
    _again = [60] call _fnc_up;
};
diag_log text format ["AIC_TEST|%1|RESULT|men ordered in 900 m away (ordered: %2, still a ride: %3, started again: %4)|in the air by itself after %5 s, after the second start after %6 s (-1: not in 60 s)", _id, _ok, (_sRec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED", "airStart" in _hRec, _alone, _again];
