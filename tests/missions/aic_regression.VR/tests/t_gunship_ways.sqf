// where a gunship fights from (AIC_fnc_gunshipPosition, setting "gunshipsKeepAway"): three enemy places
// as near to each other as those over which gunships were shot down in battles on Altis, the target in one of them
private _id = "GUNWAYS";
private _c = [west, [["gunshipsKeepAway", true], ["useAir", true], ["jevEnabled", false], ["manageGarrisons", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _town = [-1000, -1000] call AIC_T_at;
private _target = _town vectorAdd [448, 704, 0];
private _north = _town vectorAdd [-220, 1395, 0];
private _from = _town vectorAdd [2507, 2646, 0];
private _objs = [[_town, "GunTown", 400], [_target, "GunTarget", 200], [_north, "GunNorth", 200]] apply {[_c, _x select 0, _x select 1, _x select 2, 1, "MARKER"] call AIC_fnc_addObjective};
{_x set ["owner", east]} forEach _objs;
{_c set [_x, []]} forEach ["threats", "knownEnemies"];
_c set ["airDefences", createHashMap];

private _fnc_off = {params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180)};
private _direct = _target getDir _from;
// the edges of the other two places: how far from them he stands, comes out when he does not stop, and turns away to
private _fnc_least = {params ["_p"]; round (((_p distance2D _town) - 400) min ((_p distance2D _north) - 200))};
private _fnc_past = {params ["_dir"]; _target getPos [600, _dir + 180]};

private _before = [[_direct] call _fnc_past] call _fnc_least;
[_id, _before < 0, format ["setup: who comes straight in and does not stop is over the next place (%1 m from its edge)", _before]] call AIC_T_check;
private _t0 = diag_tickTime;
([_c, _target, _from] call AIC_fnc_gunshipPosition) params ["_dir", "_at", "_away"];
private _ms = (diag_tickTime - _t0) * 1000;
private _got = [_at, [_dir] call _fnc_past, _away] apply {[_x] call _fnc_least};
[_id, selectMin _got > 200, format ["from %1 degrees instead of %2: his position, the far side of the target and where he turns away to are %3 m from the edges of the other places, %4 ms", round _dir, round _direct, _got, round _ms]] call AIC_T_check;
[_id, (_away distance2D _target) > 1500, format ["he turns away outwards, to %1 m from the target", round (_away distance2D _target)]] call AIC_T_check;
private _second = ([_c, _target, _from, _dir] call AIC_fnc_gunshipPosition) select 0;
[_id, ([_second, _dir] call _fnc_off) >= 40, format ["the next attack comes from another side (%1 degrees)", round _second]] call AIC_T_check;

// a cannon vehicle seen beside the way
private _apc = _target getPos [900, _dir];
private _contact = createHashMapFromArray [["pos", _apc], ["group", grpNull], ["type", "MECH"], ["power", 3], ["lastSeen", time], ["known", []]];
_c set ["knownEnemies", [_contact]];
private _round = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 1;
_contact set ["lastSeen", time - 400];
private _old = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 0;
[_id, (_round distance2D _apc) > (_at distance2D _apc) + 200 && {([_old, _dir] call _fnc_off) < 1}, format ["he keeps %1 m from a cannon vehicle seen there (%2 m without knowing it); one seen 400 s ago no longer counts (%3 degrees)", round (_round distance2D _apc), round (_at distance2D _apc), round _old]] call AIC_T_check;

// two of them in front and nothing known behind the enemy: he does not go there, nobody has looked
{_x set ["owner", west]} forEach [_objs select 0, _objs select 2];
_c set ["knownEnemies", [-90, 90] apply {
    createHashMapFromArray [["pos", (_target getPos [850, _direct]) getPos [400, _direct + _x]], ["group", grpNull], ["type", "MECH"], ["power", 3], ["lastSeen", time], ["known", []]]
}];
private _front = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 0;
[_id, ([_front, _direct] call _fnc_off) <= 121, format ["two cannon vehicles in front: %1 degrees off the straight way, not behind the enemy", round ([_front, _direct] call _fnc_off)]] call AIC_T_check;
// own men behind the enemy, just where he would fire then: he takes another side
private _fnc_men = {(_this apply {[west, _target getPos [_x select 0, _x select 1], 1] call AIC_T_squad})};
private _men = [[400, _front + 180]] call _fnc_men;
sleep 0.5;
_t0 = diag_tickTime;
private _clear = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 0;
_ms = (diag_tickTime - _t0) * 1000;
[_id, ([_clear, _front] call _fnc_off) >= 25, format ["own men 400 m behind the target in his line of fire: %1 degrees off the straight way instead of %2, his line passes them by %3 degrees, %4 ms", round ([_clear, _direct] call _fnc_off), round ([_front, _direct] call _fnc_off), round ([_clear, _front] call _fnc_off), _ms]] call AIC_T_check;
{{deleteVehicle _x} forEach units _x} forEach _men;
// all round the target: he fires where they are farthest off
private _far = _direct + 180 + 45;
_men = ([0, 45, 90, 135, 180, 225, 270, 315] apply {[[320, 560] select (_x == 0), _far + _x]}) call _fnc_men;
sleep 0.5;
private _least8 = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 0;
[_id, ([_least8 + 180, _far] call _fnc_off) < 23, format ["own men on every side, 320 m off, in one direction 560 m: he fires that way (%1 degrees beside them)", round ([_least8 + 180, _far] call _fnc_off)]] call AIC_T_check;
{{deleteVehicle _x} forEach units _x} forEach _men;
sleep 0.5;
{_x set ["owner", east]} forEach _objs;
_c set ["knownEnemies", []];

// the order itself, with the setting and without
private _heli = createVehicle ["B_Heli_Attack_01_dynamicLoadout_F", _from, [], 0, "FLY"];
private _grp = createVehicleCrew _heli;
_heli allowDamage false;
_grp setCombatMode "BLUE";
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _fnc_order = {
    params ["_on"];
    _set set ["gunshipsKeepAway", _on];
    _grp setVariable ["AIC_lastRunIn", nil];
    private _p = getPosATL _heli;
    private _line = _target getDir _p;
    private _sent = [_c, _grp, _target, "CAS"] call AIC_fnc_tasksAir;
    private _sad = (waypoints _grp) select {(waypointType _x) isEqualTo "SAD"};
    if (!_sent || {_sad isEqualTo []}) exitWith {[-1, -1]};
    private _b = _target getDir (waypointPosition (_sad select 0));
    [round _b, round ([_b, _line] call _fnc_off)]
};
private _new = [true] call _fnc_order;
private _plain = [false] call _fnc_order;
private _least = [[_new select 0] call _fnc_past] call _fnc_least;
[_id, (_new select 0) >= 0 && {_least > 200} && {(_plain select 1) >= 0} && {(_plain select 1) <= 2},
    format ["the order: [bearing, degrees off the straight way] with the setting %1 (%2 m from the edges on the far side), without %3", _new, _least, _plain]] call AIC_T_check;

// nothing else known: straight in
{_x set ["owner", west]} forEach [_objs select 0, _objs select 2];
private _alone = ([_c, _target, _from] call AIC_fnc_gunshipPosition) select 0;
[_id, ([_alone, _direct] call _fnc_off) < 1, format ["with no other enemy place he comes straight in (%1 degrees)", round _alone]] call AIC_T_check;
