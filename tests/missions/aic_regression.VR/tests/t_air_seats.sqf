// AIC_fnc_transportCycle: a helicopter lifts off with the last man in, a few seconds before the cycle sees it. A man in a seat of the crew
// (the gun of a dead door gunner) changes over to one for passengers on the ground, and never in the air: he would
// be put out, and fall if he found no other seat
#include "\z\aic\addons\main\script_component.hpp"
private _id = "AIRSEATS";
private _c = [west, [["useTransport", true], ["useAir", false], ["manageGarrisons", false], ["useQRF", false], ["useMorale", false], ["orderDelay", 0], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _dest = [0, 2000] call AIC_T_at;
private _town = [_c, _dest, "AirSeatTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];

// one helicopter stays down, the other one is in the air when the cycle finds everybody aboard
private _rides = [false, true] apply {
    private _up = _x;
    (["B_Heli_Transport_01_F", [[-300, 300] select _up, -1500] call AIC_T_at] call AIC_T_veh) params ["_heli", "_crew"];
    private _guns = (fullCrew [_heli, "", false]) select { !((_x select 3) in [[], [0]]) };
    private _path = (_guns param [0, []]) param [3, []];
    { deleteVehicle (_x select 0) } forEach (_guns select [0, 1]);
    [_up, _heli, _crew, _path, [west, [[-260, 340] select _up, -1500] call AIC_T_at, 4] call AIC_T_squad]
};
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{
    _x params ["_up", "_heli", "_crew", "_path", "_squad"];
    private _where = ["on the ground", "in the air"] select _up;
    private _rec = (_c get "groupData") getOrDefault [hashValue _squad, createHashMap];
    private _ok = [_c, _crew, _squad, _dest, "ATTACK", _dest, _town get "id"] call AIC_fnc_orderTransport;
    private _men = units _squad;
    private _last = _men select 3;
    { if (_x isEqualTo _last) then { _x moveInTurret [_heli, _path] } else { _x moveInCargo _heli } } forEach _men;
    private _t = time;
    waitUntil { sleep 0.2; (_men findIf { (objectParent _x) isNotEqualTo _heli }) < 0 || { time - _t > 5 } };
    private _fnc_seat = { ((fullCrew [_heli, "", false]) select { (_x select 0) isEqualTo _last }) param [0, []] };
    [_id, _ok && { (_rec getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP" } && { [_heli, call _fnc_seat] call AIC_fnc_crewSeat } && { (_men findIf { (objectParent _x) isNotEqualTo _heli }) < 0 },
        format ["setup, %1: all four are aboard, the last one at the door gun (%2)", _where, (call _fnc_seat) select [1, 3]]] call AIC_T_check;
    if (_up) then {
        isNil {
            _heli engineOn true;
            _heli setPosATL ((getPosATL _heli) vectorAdd [0, 0, 80]);
            _heli setVelocity [0, 0, 3];
        };
        // (the game says "touching the ground" for a moment longer)
        _t = time;
        waitUntil { !isTouchingGround _heli || { time - _t > 3 } };
    };
    private _was = call _fnc_seat;
    [_c] call AIC_fnc_transportCycle;
    sleep 1;
    private _is = call _fnc_seat;
    private _aboard = { (objectParent _x) isEqualTo _heli } count _men;
    [_id, (_rec getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" && { _aboard == 4 } && { (_is select [1, 3]) isEqualTo (_was select [1, 3]) || { !_up } } && { ([_heli, _is] call AIC_fnc_crewSeat) isEqualTo _up },
        format ["%1 (%2 m up) he %3: %4, then %5; %6 of 4 aboard", _where, round ((getPosATL _heli) select 2), ["leaves the gun to the crew", "stays where he is"] select _up, _was select [1, 3], _is select [1, 3], _aboard]] call AIC_T_check;
} forEach _rides;
{ _x params ["", "_heli", "_crew", "", "_squad"]; { deleteVehicle _x } forEach (units _squad + units _crew + [_heli]) } forEach _rides;
