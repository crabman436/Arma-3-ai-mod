// a broken squad that has run its own way (allowFleeing: who flees does not keep to his waypoints) goes on to its rally
// spot from where it is. It does not first walk back to the end of its first leg, 300 m from where it broke, which can
// be hundreds of metres back towards the enemy. One that is still on that leg keeps it. The running is done by the
// test: it sets the squad down 380 m to the side
#include "\z\aic\addons\main\script_component.hpp"
private _id = "FLEEON";
private _basePos = [-3000, 0] call AIC_T_at;
private _m = createMarker ["aic_base_west", _basePos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
_m setMarkerText "Depot";
private _c = [west, [["fallBackTogether", false], ["cacheDistance", 0], ["manageDynSim", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _front = [0, 0] call AIC_T_at;
private _enemy = _front getPos [300, 90];
private _fled = [west, _front, 8] call AIC_T_squad;
private _stays = [west, _front getPos [400, 180], 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_known = {
    private _contact = createHashMapFromArray [["pos", _enemy], ["power", 16], ["count", 12], ["type", "INF"], ["lastSeen", time], ["known", []], ["airborne", false]];
    _c set ["knownEnemies", [_contact]];
    _c set ["threats", [createHashMapFromArray [["pos", _enemy], ["power", 16], ["count", 12], ["contacts", []]]]];
};
call _fnc_known;
private _lost = [];
{
    private _g = _x;
    { if (_forEachIndex > 2) then { _x setDamage 1; _lost pushBack [time, "U", hashValue _g, ""] }; } forEach (units _g);
    { _x allowDamage false; } forEach ((units _g) select { alive _x });
} forEach [_fled, _stays];
sleep 1;
_c set ["lossLog", _lost];
[_c] call AIC_fnc_updateGroups;
private _r1 = _gd get hashValue _fled;
private _r2 = _gd get hashValue _stays;
[_id, (_r1 getOrDefault ["task", ""]) == "RETREAT" && { (_r2 getOrDefault ["task", ""]) == "RETREAT" } && { currentWaypoint _fled < count waypoints _fled - 2 },
    format ["both squads break and have a first leg (waypoint %1 of %2, %3 of %4)", currentWaypoint _fled, count waypoints _fled, currentWaypoint _stays, count waypoints _stays]] call AIC_T_check;
private _spot = (_r1 getOrDefault ["recover", createHashMap]) getOrDefault ["spot", []];
if (_spot isEqualTo []) exitWith { [_id, false, "no rally spot"] call AIC_T_check; };
private _end = waypointPosition [_fled, currentWaypoint _fled];

// --- it runs off to the side
private _broke = _r1 getOrDefault ["brokenPos", _front];
{ _x setPosATL (_broke getPos [380 + 2 * _forEachIndex, 0]); } forEach ((units _fled) select { alive _x });
sleep 1;
private _was = currentWaypoint _stays;
call _fnc_known;
[_c] call AIC_fnc_updateGroups;
sleep 1;
private _to = waypointPosition [_fled, currentWaypoint _fled];
[_id, (_to distance2D _spot) < 200 && { (_to distance2D _end) > 300 }, format ["the one that ran 380 m to the side goes on to its rally spot (its waypoint is %1 m from the spot, %2 m from the end of the first leg)", round (_to distance2D _spot), round (_to distance2D _end)]] call AIC_T_check;
[_id, currentWaypoint _stays == _was && { ((leader _stays) distance2D (_r2 getOrDefault ["brokenPos", _front])) < AIC_RETREAT_FIRST_LEG }, format ["the one still on its first leg keeps it (waypoint %1)", currentWaypoint _stays]] call AIC_T_check;
private _d = (leader _fled) distance2D _spot;
private _e = (leader _fled) distance2D _enemy;
sleep 45;
[_id, ((leader _fled) distance2D _spot) < _d - 60 && { ((leader _fled) distance2D _enemy) > _e }, format ["45 s later it is %1 m nearer to the spot and %2 m farther from the enemy (%3, %4)", round (_d - ((leader _fled) distance2D _spot)), round (((leader _fled) distance2D _enemy) - _e), behaviour (leader _fled), combatMode _fled]] call AIC_T_check;
[_c] call AIC_fnc_updateGroups;
[_id, (_r1 getOrDefault ["task", ""]) == "RETREAT" && { (waypointPosition [_fled, currentWaypoint _fled]) distance2D _spot < 200 }, "and nothing sends it back"] call AIC_T_check;
