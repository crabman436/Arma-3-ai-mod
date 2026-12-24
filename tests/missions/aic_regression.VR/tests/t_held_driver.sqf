// a vehicle on its post or in its parking place is held (AIC_fnc_holdVehicle: the driver's movement off, speed 0).
// Both stay with the driver when he gets out: he stood beside it for good, whatever he was told. Four such vehicles:
// their drivers are told to get out, are thrown out, get out because the wheels are gone. Each walks, and gets in
// again where the vehicle still drives; the vehicles stay where they are meanwhile. Back at the wheel he is held
// again (AIC_fnc_monitorVehiclePosts). The same with a crew on a
// headless client (runner HC=1)
// needs: HC=1 (part)
private _id = "HELDDRIVER";
private _c = [west, [["useHeadlessClients", false], ["manageDynSim", false]]] call AIC_T_cmd;
// each: vehicle, group, driver, how he gets out, where the vehicle stands, where he got out, how far he has come, after s
private _cars = [];
{
    _x params ["_cls", "_how"];
    private _p = [-1500 + 80 * _forEachIndex, 900] call AIC_T_at;
    ([_cls, _p] call AIC_T_veh) params ["_v", "_g"];
    _cars pushBack [_v, _g, driver _v, _how, _p, _p, 0, -1];
} forEach [["B_MRAP_01_hmg_F", "told"], ["B_APC_Wheeled_01_cannon_F", "told"], ["B_MRAP_01_hmg_F", "thrown out"], ["B_MRAP_01_hmg_F", "wheels gone"]];
sleep 3;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_x select 0, _x select 1] call AIC_fnc_holdVehicle } forEach _cars;
sleep 2;
[_id, (_cars findIf { !((_x select 0) getVariable ["AIC_vehHeld", false]) || { !((_x select 2) getVariable ["AIC_driveOff", false]) } || { (_x select 2) checkAIFeature "MOVE" } }) < 0,
    format ["setup: %1 vehicles are held, their drivers' movement is off", count _cars]] call AIC_T_check;
{ _x set [4, getPosATL (_x select 0)] } forEach _cars;
{
    _x params ["_v", "", "_man", "_how"];
    if (_how isEqualTo "wheels gone") then {
        { _v setHitPointDamage [_x, 1] } forEach ["HitLFWheel", "HitRFWheel", "HitLF2Wheel", "HitRF2Wheel"];
        continue;
    };
    [_man] allowGetIn false;
    [_man] orderGetIn false;
    if (_how isEqualTo "told") then { doGetOut _man } else { moveOut _man };
} forEach _cars;
private _t = time;
waitUntil { sleep 0.5; (_cars findIf { !isNull objectParent (_x select 2) }) < 0 || { time - _t > 20 } };
[_id, (_cars findIf { !isNull objectParent (_x select 2) }) < 0, format ["the drivers are out after %1 s (%2)", round (time - _t), _cars apply { [_x select 3, isNull objectParent (_x select 2)] }]] call AIC_T_check;
// (the whole crew of the broken one gets out: the walk is ordered when all of them are)
_t = time;
waitUntil { sleep 0.5; crew ((_cars select 3) select 0) isEqualTo [] || { time - _t > 10 } };
sleep 2;
{ _x set [5, getPosATL (_x select 2)]; (_x select 2) doMove ((_x select 0) getPos [32, 180]) } forEach _cars;
// (the farthest each has come: where the whole crew is out the leader calls him back into the formation once he is there)
private _fnc_gone = { selectMin (_cars apply { _x select 6 }) };
private _said = 0;
_t = time;
waitUntil {
    sleep 0.5;
    {
        private _m = (_x select 2) distance2D (_x select 5);
        if (_m > (_x select 6)) then { _x set [6, _m] };
        if (_m >= 20 && { (_x select 7) < 0 }) then { _x set [7, round (time - _t)] };
    } forEach _cars;
    if (time - _t >= _said) then {
        _said = _said + 4;
        // (the game drops the order of a man who is still climbing out)
        { if ((_x select 7) < 0 && { (currentCommand (_x select 2)) in ["", "STOP"] }) then { (_x select 2) doMove ((_x select 0) getPos [32, 180]) } } forEach _cars;
        diag_log text format ["AIC_TEST|%1|TRACE|walk %2 s: %3", _id, round (time - _t), _cars apply {
            private _man = _x select 2;
            format ["%1 %2 m, '%3', %4 km/h, %5 m from where he is to go (%6), leader %7", _x select 3, (_man distance2D (_x select 5)) toFixed 0, currentCommand _man, round (speed _man),
                round (_man distance2D ((expectedDestination _man) select 0)), (expectedDestination _man) select 1, if (_man isEqualTo (leader _man)) then { "himself" } else { ["aboard", "on foot"] select (isNull objectParent (leader _man)) }]
        }];
    };
    (call _fnc_gone) >= 20 || { time - _t > 40 }
};
[_id, (call _fnc_gone) >= 20, format ["each can walk 20 m (%1)", _cars apply { format ["%1: %2 m, 20 m after %3 s", _x select 3, round (_x select 6), _x select 7] }]] call AIC_T_check;
[_id, (_cars findIf { !((_x select 2) checkAIFeature "MOVE") || { (_x select 2) getVariable ["AIC_driveOff", false] } }) < 0, "his movement is on again"] call AIC_T_check;
private _whole = _cars select { (_x select 3) isNotEqualTo "wheels gone" };
{
    _x params ["_v", "", "_man"];
    [_man] allowGetIn true;
    _man assignAsDriver _v;
    [_man] orderGetIn true;
} forEach _whole;
_t = time;
waitUntil { sleep 0.5; (_whole findIf { (driver (_x select 0)) isNotEqualTo (_x select 2) }) < 0 || { time - _t > 60 } };
[_id, (_whole findIf { (driver (_x select 0)) isNotEqualTo (_x select 2) }) < 0, format ["and gets in again (%1 after %2 s)", _whole apply { [_x select 3, (driver (_x select 0)) isEqualTo (_x select 2)] }, round (time - _t)]] call AIC_T_check;
private _moved = _cars apply { round ((_x select 0) distance2D (_x select 4)) };
[_id, (selectMax _moved) < 4, format ["the vehicles have stayed where they were (%1 m)", _moved]] call AIC_T_check;
// parked at a post: the next look at it holds the man who is back at the wheel
private _free = _whole select { !((_x select 2) getVariable ["AIC_driveOff", false]) };
{
    _x params ["_v", "_g"];
    private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
    _v setVariable ["AIC_vehPost", [getPosATL _v, getDir _v]];
    _v setVariable ["AIC_parkTidy", true];
    { _rec set _x } forEach [["garrisonToken", _g getVariable ["AIC_orderToken", 0]], ["garrisonDone", true], ["inPark", true], ["lastEngaged", -1e6]];
    [_c, _g, _rec] call AIC_fnc_monitorVehiclePosts;
    _v setVariable ["AIC_vehPost", nil];
    _v setVariable ["AIC_parkTidy", nil];
} forEach _whole;
sleep 1;
[_id, count _free == count _whole && { (_whole findIf { !((_x select 2) getVariable ["AIC_driveOff", false]) || { (_x select 2) checkAIFeature "MOVE" } }) < 0 },
    format ["back at the wheel they were free to drive (%1 of %2), and are held again", count _free, count _whole]] call AIC_T_check;
// with an order they drive off
{ [_x select 0, _x select 1, true] call AIC_fnc_releaseVehicle; { _x doFollow (leader _x) } forEach (units (_x select 1)); (_x select 1) move ((_x select 0) getPos [150, 0]) } forEach _whole;
_t = time;
private _fnc_far = { _whole apply { round ((_x select 0) distance2D (_x select 4)) } };
waitUntil { sleep 1; (selectMin (call _fnc_far)) >= 30 || { time - _t > 40 } };
[_id, (selectMin (call _fnc_far)) >= 30, format ["let go, they drive off (%1 m after %2 s)", call _fnc_far, round (time - _t)]] call AIC_T_check;

// --- the same on a headless client ------------------------------------------------------------------------
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip };
if (([] call AIC_T_waitHC) < 1) exitWith { [_id, false, "no headless client connected"] call AIC_T_check };
(["B_MRAP_01_hmg_F", [-1500, 1100] call AIC_T_at] call AIC_T_veh) params ["_v", "_g"];
private _man = driver _v;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_g setGroupOwner (([] call AIC_fnc_hcOwners) select 0);
_t = time;
waitUntil { sleep 0.5; (!local _man && { !local _v }) || { time - _t > 30 } };
sleep 3;
[_v, _g] call AIC_fnc_holdVehicle;
sleep 2;
[_id, !local _man && { !local _v } && { _man getVariable ["AIC_driveOff", false] }, "setup: a held vehicle and its crew are on the client"] call AIC_T_check;
[_man, "batch", [["allowGetIn", false], ["orderGetIn", false], ["doGetOut"]]] call AIC_fnc_do;
_t = time;
waitUntil { sleep 0.5; isNull objectParent _man || { time - _t > 20 } };
sleep 1;
private _p0 = getPosATL _man;
[_id, isNull objectParent _man && { !(_man getVariable ["AIC_driveOff", false]) }, "the server notices that its driver gets out"] call AIC_T_check;
[_man, "doMove", _v getPos [32, 180]] call AIC_fnc_do;
_t = time;
waitUntil { sleep 1; (_man distance2D _p0) >= 20 || { time - _t > 40 } };
[_id, (_man distance2D _p0) >= 20, format ["on the client he can walk too (%1 m after %2 s)", round (_man distance2D _p0), round (time - _t)]] call AIC_T_check;
[_man, "batch", [["allowGetIn", true], ["assignAsDriver", _v], ["orderGetIn", true]]] call AIC_fnc_do;
_t = time;
waitUntil { sleep 0.5; (driver _v) isEqualTo _man || { time - _t > 60 } };
[_id, (driver _v) isEqualTo _man, format ["and gets in again (after %1 s)", round (time - _t)]] call AIC_T_check;
