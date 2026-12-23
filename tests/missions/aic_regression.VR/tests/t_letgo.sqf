// a group that leaves command while a script of its own leads it is let go
// (AIC_fnc_letGo), and an order is given in one frame (AIC_fnc_issueOrder)
private _id = "LETGO";
private _c = [west, [["manageDynSim", false], ["useTransport", false], ["replanOnContact", false], ["ambushes", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _place = [200, 200, 0] call AIC_T_at;
private _obj = [_c, _place, "Letgo", 150, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";

// --- an ambush squad is excluded from command
private _squad = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
private _other = [west, [60, 0] call AIC_T_at, 4] call AIC_T_squad;
private _tank = [west, [120, 0] call AIC_T_at, 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = _gd get hashValue _squad;
_rec set ["task", "AMBUSH"];
private _spot = getPosATL leader _squad;
private _watch = [_c, _squad, _objId, _spot, _spot getPos [80, 0], 90, false] spawn AIC_fnc_ambushWatch;
private _t = time;
waitUntil { sleep 1; ({ unitPos _x == "Down" } count units _squad) >= 3 || { time - _t > 70 } };
[_id, combatMode _squad == "GREEN" && { ({ unitPos _x == "Down" } count units _squad) >= 3 }, "setup: the squad lies in ambush"] call AIC_T_check;
_squad setVariable ["AIC_exclude", true, true];
private _own = _squad addWaypoint [_spot getPos [150, 180], 0];
[_c] call AIC_fnc_registerGroups;
_t = time;
waitUntil { sleep 1; scriptDone _watch || { time - _t > 20 } };
sleep 2;
[_id, scriptDone _watch && { !((hashValue _squad) in _gd) }, "taken out of command: its watcher ends and does not bring it back"] call AIC_T_check;
[_id, combatMode _squad == "YELLOW" && { ({ unitPos _x == "Down" } count units _squad) == 0 } && { behaviour leader _squad != "STEALTH" }, format ["the men get up and may fire again (%1, %2, %3)", combatMode _squad, behaviour leader _squad, units _squad apply { unitPos _x }]] call AIC_T_check;
[_id, (waypoints _squad) findIf { (waypointPosition _x) distance2D (_spot getPos [150, 180]) < 5 } >= 0, "its new owner's waypoint is still there"] call AIC_T_check;

// --- an ambush squad that stays in command goes home as before
private _rec2 = _gd get hashValue _other;
_rec2 set ["task", "AMBUSH"];
private _spot2 = getPosATL leader _other;
_watch = [_c, _other, _objId, _spot2, _spot2 getPos [80, 0], 90, false] spawn AIC_fnc_ambushWatch;
_t = time;
waitUntil { sleep 1; combatMode _other == "GREEN" || { time - _t > 20 } };
// (shot at, a sighting alone starts no fight: until its watcher has seen it, he looks every 2 s and a
// hit counts for 6)
_t = time;
private _fnc_state = { ((_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_objId, createHashMap]) getOrDefault ["state", ""] };
waitUntil { _rec2 set ["lastHit", time]; sleep 1; (call _fnc_state) isEqualTo "FIRE" || { scriptDone _watch } || { time - _t > 30 } };
[_id, (call _fnc_state) isEqualTo "FIRE", format ["shot at, it opens fire (%1 after %2 s)", call _fnc_state, round (time - _t)]] call AIC_T_check;
_t = time;
waitUntil { sleep 1; scriptDone _watch || { time - _t > 60 } };
[_id, (_rec2 getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_rec2 getOrDefault ["objective", ""]) isEqualTo _objId } && { (waypoints _other) isNotEqualTo [] }, format ["after the fight one in command goes home to defend (%1)", _rec2 getOrDefault ["task", ""]]] call AIC_T_check;

// --- armour that follows a squad
_tank setVariable ["AIC_follow", [_other, _place, _gd get hashValue _tank]];
_tank setVariable ["AIC_exclude", true, true];
[_c] call AIC_fnc_registerGroups;
[_id, isNil { _tank getVariable "AIC_follow" }, "one that follows a squad follows no more"] call AIC_T_check;

// --- men on their way to their posts belong to whoever leads the squad now
private _post = [west, [180, 0] call AIC_T_at, 3] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _pRec = _gd get (hashValue _post);
_pRec set ["task", "DEFEND"];
private _walker = (units _post) select 2;
_walker setVariable ["AIC_garrisonPos", (getPosATL _walker) getPos [300, 90]];
_walker setVariable ["AIC_garrisonStance", "MIDDLE"];
_walker setUnitPos "MIDDLE";
private _pw = [_post] spawn AIC_fnc_postWatch;
sleep 3;
private _ran = !scriptDone _pw;
_post setVariable ["AIC_exclude", true, true];
[_c] call AIC_fnc_registerGroups;
_t = time;
waitUntil { sleep 0.5; scriptDone _pw || { time - _t > 15 } };
[_id, _ran && { scriptDone _pw } && { isNil { _walker getVariable "AIC_garrisonPos" } } && { (toUpperANSI (unitPos _walker)) isEqualTo "MIDDLE" } && { (_pRec get "task") isEqualTo "IDLE" },
    format ["nobody sends a man of a squad that has left command to his post any more, and without a player he keeps his stance (%1 s, %2)", round (time - _t), unitPos _walker]] call AIC_T_check;

// --- one frame for each order
private _groups = [];
for "_i" from 0 to 11 do { _groups pushBack ([west, [_i * 25, -150] call AIC_T_at, 6] call AIC_T_squad); };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _whole = 0;
private _given = 0;
private _worst = 0;
{
    private _f = diag_frameNo;
    private _ms = diag_tickTime;
    if ([_c, _x, "DEFEND", _place, _objId, true] call AIC_fnc_issueOrder) then { _given = _given + 1; };
    if (diag_frameNo - _f <= 1) then { _whole = _whole + 1; };
    _worst = _worst max (1000 * (diag_tickTime - _ms));
} forEach _groups;
[_id, _given == count _groups && { _whole == count _groups }, format ["%1 of %2 orders given, %3 in one go (the longest %4 ms)", _given, count _groups, _whole, _worst toFixed 1]] call AIC_T_check;
{ { deleteVehicle _x; } forEach units _x; } forEach _groups;
