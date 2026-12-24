// the squads of the main attack are not sent off to a supporting attack while a scout looks at its place
// (AIC_fnc_allocateForces, AIC_MAIN_SCOUT_WAIT): two squads and a car, the car scouts the main place. Both squads
// used to go to the other place at once, and nobody was left when the scout reported
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MAINSQUADS";
private _basePos = [0, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", false], ["reserveRatio", 0], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", true], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["operations", true]
]] call AIC_T_cmd;
private _main = [_c, [0, 1300] call AIC_T_at, "MainPlace", 200, 3, "MARKER"] call AIC_fnc_addObjective;
private _side = [_c, [1300, 0] call AIC_T_at, "SidePlace", 200, 3, "MARKER"] call AIC_fnc_addObjective;
{ _x set ["owner", east] } forEach [_main, _side];
private _mid = _main get "id";
private _sid = _side get "id";
(["B_MRAP_01_hmg_F", _basePos vectorAdd [40, 0, 0]] call AIC_T_veh) params ["", "_carGrp"];
private _squads = [[0, 40, 0], [0, -40, 0]] apply { [west, _basePos vectorAdd _x, 8] call AIC_T_squad };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";

// [squads sent to the main place, sent to the other one (attack or scout), who scouts the main place]
private _fnc_plan = {
    params ["_started", ["_seen", false]];
    { { _y set _x } forEach [["task", "IDLE"], ["objective", ""], ["taskPos", _basePos], ["taskTime", time - 1000]] } forEach _gd;
    {
        _x deleteAt "reconGroup";
        { _x deleteAt "ownerTime"; _x deleteAt "reconTime" } forEach [_x];
    } forEach [_main, _side];
    if (_seen) then { { _main set _x } forEach [["ownerTime", time], ["reconTime", time], ["estPower", 3]] };
    _c set ["assaults", createHashMap];
    _c set ["orderQueue", []];
    _c set ["stance", "OFFENSIVE"];
    _c set ["operation", createHashMapFromArray [["n", 1], ["main", _mid], ["supports", [_sid]], ["place", ""], ["start", time - _started], ["state", "GO"]]];
    [_c] call AIC_fnc_scoreObjectives;
    _main set ["score", 10];
    _side set ["score", 9];
    private _plan = [_c] call AIC_fnc_allocateForces;
    [
        { (_x get "objective") isEqualTo _mid && { (_x get "task") isEqualTo "ATTACK" } } count _plan,
        { (_x get "objective") isEqualTo _sid } count _plan,
        (_plan select { (_x get "objective") isEqualTo _mid && { (_x get "task") isEqualTo "RECON" } }) apply { _x get "group" }
    ]
};
([10] call _fnc_plan) params ["_toMain", "_toSide", "_scouts"];
[_id, _scouts isEqualTo [_carGrp] && { _toMain == 0 }, format ["the car scouts the main place, the attack waits for it (%1 scouts, %2 squads attack)", count _scouts, _toMain]] call AIC_T_check;
[_id, _toSide == 0, format ["and nobody is sent to the other place meanwhile (%1)", _toSide]] call AIC_T_check;
([AIC_MAIN_SCOUT_WAIT + 5] call _fnc_plan) params ["", "_later"];
[_id, _later > 0, format ["%1 s after the operation began the other place does not wait any more (%2 groups)", AIC_MAIN_SCOUT_WAIT, _later]] call AIC_T_check;
([10, true] call _fnc_plan) params ["_go"];
[_id, _go > 0, format ["the main place was looked at: %1 groups attack it", _go]] call AIC_T_check;

// an army with enough for both does not wait
private _more = [];
for "_i" from 0 to 9 do { _more pushBack ([west, _basePos vectorAdd [-60 - 40 * (_i % 5), 60 * floor (_i / 5), 0], 8] call AIC_T_squad) };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
([10] call _fnc_plan) params ["", "_both"];
[_id, _both > 0, format ["with twelve squads the other place gets its own at once (%1 groups)", _both]] call AIC_T_check;
