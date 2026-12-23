/*
 * Name: AIC_fnc_longerWay
 * Description:
 *   The other squads that wait for a ride to their attack now
 *   (AIC_fnc_waitForRide, record "rideWait"), or march because none was free
 *   (AIC_fnc_lacksRide), and, for one objective, also those that
 *   ride to it already or have a truck driving after them ("rideMeet"): how far has the one with the longest way to go? With it a
 *   squad with a short way sees that a vehicle is for somebody else, and that it
 *   would be there long before the others (setting "ridesForAttack"). A squad
 *   that only sets out later wants no vehicle and does not count.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad that asks (it does not count)
 *   2: STRING  - (optional) only squads on their way to this objective, those
 *                that ride too; default "" (all that wait)
 *   3: OBJECT  - (optional) only squads that could use this vehicle: it has room for
 *                all their men and is not too far from them ("transportSearchRadius")
 *
 * Returns:
 *   ARRAY - [m, s until it is there by vehicle (AIC_fnc_travelTime; it still has to
 *   get in unless it is aboard)], [0, 0] for nobody
 *
 * Example:
 *   ([_cmd, _group, _objective] call AIC_fnc_longerWay) params ["_far", "_takes"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_objective", "", [""]], ["_veh", objNull, [objNull]]];

private _far = 0;
private _takes = 0;
private _seats = if (isNull _veh) then {1e9} else {[_veh, group (driver _veh), _group] call AIC_fnc_freeSeats};
private _radius = [_cmd, "transportSearchRadius"] call AIC_fnc_getSetting;
{
    if (!(_y isEqualType createHashMap) || {(_y getOrDefault ["type", ""]) isNotEqualTo "INF"}) then {continue};
    private _g = _y getOrDefault ["group", grpNull];
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {_g isEqualTo _group}) then {continue};
    private _way = 0;
    private _fetch = 0;
    (_y getOrDefault ["rideWait", []]) params ["", ["_asked", -1e6], ["_m", 0], ["_to", ""], ["_later", false]];
    if ((time - _asked) < (3 * AIC_WAVE_RETRY + 30)) then {
        if (!_later && {_objective in ["", _to]}) then {_way = _m};
    } else {
        if (_objective isEqualTo "") then {_way = [_y] call AIC_fnc_lacksRide};
        // (it marches, and a truck drives after it: AIC_fnc_sendAfter)
        (_y getOrDefault ["rideMeet", []]) params [["_by", grpNull], "", ["_task", ""], ["_aim", []], ["_for", ""]];
        private _truck = [[_by, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
        if (_objective isNotEqualTo "" && {_for isEqualTo _objective} && {_task isEqualTo "ATTACK"} && {!isNull _truck}) then {
            _way = _l distance2D _aim;
            _fetch = _truck distance2D _l;
        };
        private _final = _y getOrDefault ["final", createHashMap];
        if (_objective isNotEqualTo "" && {(_y getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"} && {(_final getOrDefault ["objective", ""]) isEqualTo _objective}) then {
            private _goal = _final getOrDefault ["pos", []];
            if (count _goal >= 2) then {_way = _l distance2D _goal};
            if (!isNull objectParent _l) then {_fetch = -1};
        };
    };
    if (_way <= _far || {!isNull _veh && {({alive _x} count (units _g)) > _seats || {(_l distance2D _veh) > _radius}}}) then {continue};
    _far = _way;
    _takes = [_way, "DRIVE", _fetch] call AIC_fnc_travelTime;
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
[_far, _takes]
