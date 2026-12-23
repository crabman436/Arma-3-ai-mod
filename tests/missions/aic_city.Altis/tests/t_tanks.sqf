// tanks and infantry together (setting "tanksWithInfantry", AIC_fnc_closeSupport): in a
// town half of the armour goes in behind a squad and never ahead of it, the rest fires
// from outside; without infantry it stays outside until the place seems empty
private _id = "TANKS";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 250;
private _c = [west, [["tanksWithInfantry", true], ["useArtillery", false], ["useAir", false], ["nightAssaults", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _objId = _obj get "id";

private _from = _pos getDir [14600, 16700, 0];
private _squads = [-14, 0, 14] apply { [west, [_pos getPos [560, _from + _x], 60] call AIC_fnc_roadPos, 8] call AIC_T_squad };
private _tanks = [-8, 8] apply { (["B_MBT_01_cannon_F", [_pos getPos [680, _from + _x], 80] call AIC_fnc_roadPos] call AIC_T_veh) };
// (a squad at home: the commander has more infantry)
private _home = [west, _pos getPos [3500, _from], 4] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _groups = _squads + (_tanks apply { _x select 1 });
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _groups;
private _a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_objId, createHashMap];
[_id, (_a getOrDefault ["urban", false]) isEqualTo true, format ["'%1' is a built-up place", text _loc]] call AIC_T_check;
_a set ["state", "GO"];
_a set ["goTime", time];
[_c] call AIC_fnc_assaultCycle;
private _roles = _a getOrDefault ["roles", createHashMap];
private _fnc_role = { _roles getOrDefault [hashValue _this, ""] };
private _with = _tanks select { ((_x select 1) call _fnc_role) isEqualTo "SUPPORT" };
private _out = _tanks select { ((_x select 1) call _fnc_role) isEqualTo "SBF" };
[_id, count _with == 1 && { count _out == 1 }, format ["of two tanks one goes in with a squad, one fires from outside (%1)", _tanks apply { (_x select 1) call _fnc_role }]] call AIC_T_check;
if (_with isEqualTo [] || { _out isEqualTo [] }) exitWith {};
(_with select 0) params ["_tank", "_tankG"];
(_out select 0) params ["_sbf"];

private _t = time;
private _cycle = time;
private _seen = 0;
private _ahead = 0;
private _far = 0;
private _worst = -1e3;
private _in = -1;
private _sbfNear = 1e9;
private _squad = grpNull;
waitUntil {
    sleep 3;
    if (time - _cycle > 15) then {
        _cycle = time;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_assaultCycle;
        [_c] call AIC_fnc_freeVehicles;
        [_c] call AIC_fnc_monitorOrders;
    };
    _squad = (_a getOrDefault ["pairs", createHashMap]) getOrDefault [hashValue _tankG, grpNull];
    private _men = (units _squad) select { alive _x && { (_x distance2D (leader _squad)) < 75 } };
    if (_men isNotEqualTo []) then {
        private _d = 0;
        { _d = _d + (_x distance2D _pos); } forEach _men;
        _d = _d / count _men;
        if (_d < _r + 100) then {
            private _lead = _d - (_tank distance2D _pos);
            _seen = _seen + 1;
            _worst = _worst max _lead;
            if (_lead > 20) then { _ahead = _ahead + 1; };
            if ((_tank distance2D (leader _squad)) > 150) then { _far = _far + 1; };
        };
    };
    if (_in < 0 && { (_tank distance2D _pos) < _r * 0.7 }) then { _in = time - _t; };
    _sbfNear = _sbfNear min (_sbf distance2D _pos);
    (_in >= 0 && { _seen > 60 }) || { time - _t > 720 }
};
[_id, !isNull _squad, "the tank has a squad to go in with"] call AIC_T_check;
[_id, _in >= 0, format ["it gets into the town (after %1 s, now %2 m from the middle)", round _in, round (_tank distance2D _pos)]] call AIC_T_check;
[_id, _seen > 20 && { _ahead <= _seen * 0.1 }, format ["never far ahead of the men (%1 of %2 looks, %3 m at most)", _ahead, _seen, round _worst]] call AIC_T_check;
[_id, _seen > 20 && { _far <= _seen * 0.25 }, format ["and close behind them (%1 of %2 looks more than 150 m away, now %3 m)", _far, _seen, round (_tank distance2D (leader _squad))]] call AIC_T_check;
[_id, _sbfNear > _r, format ["the other tank stays outside (%1 m from the middle at the nearest)", round _sbfNear]] call AIC_T_check;
private _lost = 0;
{ _lost = _lost + (8 - ({ alive _x } count units _x)); } forEach _squads;
[_id, _lost == 0, format ["nobody is run over (%1 lost)", _lost]] call AIC_T_check;

// the infantry is gone, the enemy still there: out again
{ { deleteVehicle _x; } forEach units _x; } forEach _squads;
private _enemy = createHashMapFromArray [["pos", +_pos], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]];
_c set ["knownEnemies", [_enemy]];
_t = time;
waitUntil {
    sleep 5;
    _enemy set ["lastSeen", time];
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_assaultCycle;
    (_tanks findIf { ((_x select 0) distance2D _pos) < _r }) < 0 || { time - _t > 300 }
};
[_id, (_tanks findIf { ((_x select 0) distance2D _pos) < _r }) < 0, format ["without infantry both tanks are outside (%1 m from the middle, after %2 s)", _tanks apply { round ((_x select 0) distance2D _pos) }, round (time - _t)]] call AIC_T_check;
[_id, (_a getOrDefault ["armourAlone", -1]) >= 0 && { "attackBoost" in _obj }, "and more infantry is asked for"] call AIC_T_check;
// nobody seen there for three minutes: in
_c set ["knownEnemies", []];
_a set ["armourAlone", time - 200];
[_c] call AIC_fnc_assaultCycle;
[_id, (_tanks findIf { !(((_x select 1) call _fnc_role) isEqualTo "ASSAULT") }) < 0, format ["once the place seems empty they go in (%1)", _tanks apply { (_x select 1) call _fnc_role }]] call AIC_T_check;
