// a quiet garrison (setting "garrisonLife", AIC_fnc_garrisonLife / lifeWatch): half of the
// squad off duty, a pair in the streets, everybody back at his post at an alarm
private _id = "LIFE";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
setDate [2035, 6, 21, 12, 0];
private _c = [west, [["garrisonLife", true], ["garrisonLifeRange", 0], ["manageDynSim", false], ["useTransport", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
private _g = [west, [_pos getPos [40, 200], 40] call AIC_fnc_roadPos, 10] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _g, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
private _rec = _gd get hashValue _g;
_rec set ["home", _objId];
private _fnc_settle = {
    private _t = time;
    waitUntil { sleep 5; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; (_rec getOrDefault ["garrisonDone", false]) || { time - _t > 400 } };
    round (time - _t)
};
private _fnc_posts = { (units _g) select { (_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] } };
// (the first walk into the posts is not the point, t_arrive is about that: after 10 s, set out, each is put at the
// position he was given; the walks back after an alarm are walked)
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_monitorOrders;
sleep 10;
{
    private _p = _x getVariable ["AIC_garrisonPos", []];
    if (_p isNotEqualTo [] && { (_x distance2D _p) > 3 }) then { _x setPosATL _p };
} forEach units _g;
private _s = call _fnc_settle;
private _before = count (call _fnc_posts);
[_id, _before >= 6, format ["the squad holds the place (%1 men at their posts after %2 s)", _before, _s]] call AIC_T_check;

private _n = [_c] call AIC_fnc_garrisonLife;
sleep 1;
private _off = (units _g) select { (_x getVariable ["AIC_lifePost", []]) isNotEqualTo [] };
[_id, _n == 1 && { count _off >= 3 } && { count _off <= 5 }, format ["%1 of %2 men are off duty, %3 stay at their posts", count _off, count units _g, count (call _fnc_posts)]] call AIC_T_check;
[_id, !((leader _g) in _off) && { (_off findIf { _x getVariable ["AIC_sentry", false] }) < 0 }, "the leader and the sentries stay"] call AIC_T_check;
private _from = _off apply { getPosATL _x };
private _sat = [];
private _far = [];
_off apply { _far pushBack 0 };
private _t = time;
private _fast = 0;
// (until everything looked for has been seen, for 100 s at least so that the pace says something; 240 s at most)
private _fnc_seen = {
    time - _t >= 100 && { count _sat >= 2 } && { ({ _x > 60 } count _far) >= 2 }
        && { private _m = _sat select 0; ({ (_x distance2D _m) < 6 } count _sat) >= 2 }
};
while { time - _t < 240 && { !(call _fnc_seen) } } do {
    sleep 3;
    {
        if ((animationState _x) find "sit" >= 0) then { _sat pushBackUnique _x };
        _far set [_forEachIndex, (_far select _forEachIndex) max (_x distance2D (_from select _forEachIndex))];
        if (time - _t > 10) then { _fast = _fast max (vectorMagnitude velocity _x) };
    } forEach _off;
};
[_id, count _sat >= 1, format ["%1 of them sat down together (%2)", count _sat, _off apply { animationState _x }]] call AIC_T_check;
[_id, ({ _x > 60 } count _far) >= 2, format ["a pair walks the streets (farthest from the start: %1 m)", _far apply { round _x }]] call AIC_T_check;
[_id, _fast < 2.6, format ["they walk (%1 m/s at most)", _fast toFixed 1]] call AIC_T_check;
private _together = [];
{ private _m = _x; _together pushBack ({ (_x distance2D _m) < 6 } count _sat) } forEach _sat;
[_id, count _sat < 2 || { selectMax _together >= 2 }, format ["those who sit are together (%1)", _together]] call AIC_T_check;
{ diag_log text format ["AIC_TEST|LIFE|INFO|sits at %1, inside %2", getPosATL _x apply { round _x }, (lineIntersectsSurfaces [getPosASL _x vectorAdd [0, 0, 0.5], getPosASL _x vectorAdd [0, 0, 10], _x, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo []]; } forEach _sat;

// alarm: everybody back at his post
// (the one farthest from his looks after a wounded man just then, AIC_fnc_treatMan)
private _fnc_astray = { _this distance2D ((_this getVariable ["AIC_lifePost", [getPosATL _this]]) select 0) };
private _busy = _off select 0;
{ if ((_x call _fnc_astray) > (_busy call _fnc_astray)) then { _busy = _x } } forEach _off;
private _busyPost = (_busy getVariable ["AIC_lifePost", [getPosATL _busy]]) select 0;
private _busyAway = round (_busy distance2D _busyPost);
_busy setVariable ["AIC_helping", true];
_obj set ["alarmTime", time];
_t = time;
waitUntil { sleep 1; isNull (_g getVariable ["AIC_life", scriptNull]) || { time - _t > 20 } };
private _react = time - _t;
private _run = 0;
private _t2 = time;
while { time - _t2 < 15 } do { sleep 1; { _run = _run max (vectorMagnitude velocity _x) } forEach _off; };
_busy setVariable ["AIC_helping", nil];
[_busy, "doFollow", leader _g] call AIC_fnc_do;
_s = call _fnc_settle;
_t2 = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_monitorOrders;
    ((_busy distance2D _busyPost) < 4 && { _rec getOrDefault ["garrisonDone", false] }) || { time - _t2 > 180 }
};
[_id, _busyAway > 6 && { (_busy distance2D _busyPost) < 4 } && { (_busy getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] },
    format ["the one who was busy with a wounded man at the alarm goes back to his post afterwards (%1 m away then, %2 m now)", _busyAway, round (_busy distance2D _busyPost)]] call AIC_T_check;
private _after = count (call _fnc_posts);
[_id, _react < 6 && { _run > 2.6 }, format ["the alarm reaches them after %1 s, they run (%2 m/s)", round _react, _run toFixed 1]] call AIC_T_check;
[_id, _after >= _before - 1, format ["%1 men are at their posts again (%2 before), %3 s", _after, _before, _s]] call AIC_T_check;
[_id, ({ (animationState _x) find "sit" >= 0 } count units _g) == 0, "nobody sits any more"] call AIC_T_check;
[_id, ({ isForcedWalk _x || { (combatBehaviour _x) isEqualTo "SAFE" } } count units _g) == 0, format ["nobody is held to a walk or at ease (%1)", (units _g) apply { combatBehaviour _x }]] call AIC_T_check;
_n = [_c] call AIC_fnc_garrisonLife;
[_id, _n == 0, "right after an alarm nobody goes off duty"] call AIC_T_check;

// quiet again: the other half has its turn
_obj set ["alarmTime", -1e6];
_rec set ["lifeTime", -1e6];
_rec set ["lastEngaged", -1e6];
_n = [_c] call AIC_fnc_garrisonLife;
sleep 1;
private _off2 = (units _g) select { (_x getVariable ["AIC_lifePost", []]) isNotEqualTo [] };
[_id, _n == 1 && { count (_off2 arrayIntersect _off) <= 1 }, format ["then the others have their turn (%1 men, %2 of them again)", count _off2, count (_off2 arrayIntersect _off)]] call AIC_T_check;
// the shift runs out while the squad is parked (nobody but friends near): all take their posts again
// (with "manageDynSim" off AIC_fnc_setGroupSim parks nobody; everything before this needs them awake)
(_c get "settings") set ["manageDynSim", true];
[_c, _g, true] call AIC_fnc_setGroupSim;
terminate (_g getVariable ["AIC_life", scriptNull]);
{ _x setVariable ["AIC_lifePost", nil]; } forEach units _g;
_g setVariable ["AIC_life", nil];
_rec set ["garrisonDone", false];
[_c, _g, false] call AIC_fnc_setGroupSim;
[_c, _g, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
_s = call _fnc_settle;
_before = count (call _fnc_posts);
_rec set ["lifeTime", -1e6];
_n = [_c] call AIC_fnc_garrisonLife;
sleep 1;
_off = (units _g) select { (_x getVariable ["AIC_lifePost", []]) isNotEqualTo [] };
[_c, _g, true] call AIC_fnc_setGroupSim;
private _parked = dynamicSimulationEnabled _g;
_obj set ["alarmTime", time];
_t = time;
waitUntil { sleep 1; isNull (_g getVariable ["AIC_life", scriptNull]) || { time - _t > 20 } };
_s = call _fnc_settle;
_after = count (call _fnc_posts);
[_id, _n == 1 && { _parked } && { _after >= _before - 1 } && { _rec getOrDefault ["garrisonDone", false] }, format ["parked meanwhile, they still take their posts again (%1 of %2 after %3 s; watch changed in %4 squads, parked %5, awake again %6)", _after, _before, _s, _n, _parked, !(dynamicSimulationEnabled _g)]] call AIC_T_check;
(_c get "settings") set ["manageDynSim", false];
[_c, _g, false] call AIC_fnc_setGroupSim;
_obj set ["alarmTime", -1e6];
_rec set ["lifeTime", -1e6];
_rec set ["lastEngaged", -1e6];
[_c] call AIC_fnc_garrisonLife;
sleep 1;
// a new order ends it
[_c, _g, "PATROL", _pos, _objId, true] call AIC_fnc_issueOrder;
sleep 5;
[_id, isNull (_g getVariable ["AIC_life", scriptNull]) && { ({ (_x getVariable ["AIC_lifePost", []]) isNotEqualTo [] } count units _g) == 0 }, "a new order ends the time off"] call AIC_T_check;
