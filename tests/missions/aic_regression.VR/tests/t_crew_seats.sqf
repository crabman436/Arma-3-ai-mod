// whose seat is it (AIC_fnc_crewSeat, AIC_fnc_crewTurrets)? "fullCrew" calls the seats of some commanders, and of the
// gunner of the BTR-K, seats to fire from, like those of passengers.
// 1. for every vehicle of the three armies: the men the game puts in as a crew sit in seats of the crew, and the seats
//    to fire from that it leaves empty are for passengers
// 2. the guns of these vehicles are seen, and their gunner is no passenger of his own vehicle
// 3. the seat of a dead commander is not offered to a squad, and nobody of a squad that rides along sits in it
// 4. a dead commander and a dead gunner are replaced at the base
#include "\z\aic\addons\main\script_component.hpp"
private _id = "CREWSEATS";

// --- 1. every vehicle: the crew the game gives it against the rule
private _all = ("getNumber (_x >> 'scope') == 2 && { getText (_x >> 'faction') in ['BLU_F', 'OPF_F', 'IND_F'] }" configClasses (configFile >> "CfgVehicles")) apply { configName _x };
_all = _all select { private _cls = _x; (["LandVehicle", "Air", "Ship"] findIf { _cls isKindOf _x }) >= 0 && { !(_cls isKindOf "StaticWeapon") } && { !(_cls isKindOf "ParachuteBase") } };
private _wrong = [];
private _marked = [];
private _bare = [];
private _asked = 0;
{
    private _cls = _x;
    isNil {
        private _v = createVehicle [_cls, [-900, -900] call AIC_T_at, [], 0, "CAN_COLLIDE"];
        private _g = createVehicleCrew _v;
        private _rows = fullCrew [_v, "", true];
        if (_rows isNotEqualTo []) then { _asked = _asked + 1 };
        {
            _x params ["_man", "_role", "", "_path", ["_person", false]];
            private _crew = [_v, _x] call AIC_fnc_crewSeat;
            if (!isNull _man && { !_crew }) then { _wrong pushBack [_cls, _role, _path, "crew, taken for a passenger"] };
            if (isNull _man && { _crew } && { _person }) then { _wrong pushBack [_cls, _role, _path, "for passengers, taken for the crew's"] };
            if (isNull _man && { _crew } && { !_person }) then { _bare pushBackUnique [_cls, _role, _path] };
            if (!isNull _man && { _person }) then { _marked pushBack [_cls, _role, _path] };
        } forEach _rows;
        { _v deleteVehicleCrew _x } forEach (crew _v);
        deleteVehicle _v;
        if (!isNull _g) then { deleteGroup _g };
    };
} forEach _all;
{ diag_log text format ["AIC_TEST|%1|RESULT|crew in a seat to fire from: %2", _id, _x] } forEach _marked;
diag_log text format ["AIC_TEST|%1|RESULT|other turrets the game leaves empty: %2", _id, _bare];
[_id, _asked >= 60 && { _wrong isEqualTo [] }, format ["the crews of %1 vehicles sit in seats of the crew; wrong: %2", _asked, _wrong]] call AIC_T_check;
[_id, _marked isNotEqualTo [], format ["%1 of these seats are called seats to fire from", count _marked]] call AIC_T_check;

// --- 2. and 3. the vehicles this is about
private _west = [west, [["useTransport", true], ["useAir", false], ["manageGarrisons", false], ["useQRF", false], ["useMorale", false], ["orderDelay", 0], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _basePos = [2500, 0] call AIC_T_at;
private _m = createMarker ["aic_base_east", _basePos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
_m setMarkerText "Depot";
private _east = [east, []] call AIC_T_cmd;
{
    _x params ["_name", "_cls", "_gun"];
    ([_cls, [-600 + 150 * _forEachIndex, 600] call AIC_T_at] call AIC_T_veh) params ["_v", "_g"];
    sleep 1;
    private _seen = [_v, true, true] call AIC_fnc_vehicleWeapons;
    private _weapons = [];
    { _weapons append ((_x select 1) apply { toLowerANSI _x }) } forEach _seen;
    [_id, (_weapons findIf { _gun in _x }) >= 0, format ["%1: its gun is seen (%2; turrets %3, with seats to fire from %4)", _name, _seen, allTurrets [_v, false], allTurrets [_v, true]]] call AIC_T_check;
    private _men = count units _g;
    private _kind = [_g] call AIC_fnc_classifyGroup;
    private _new = [createHashMapFromArray [["side", side _g], ["settings", createHashMapFromArray [["splitPassengers", true]]], ["groupData", createHashMap]], [_g]] call AIC_fnc_splitPassengers;
    [_id, _kind isEqualTo ([_v] call AIC_fnc_vehicleType) && { _new isEqualTo [] } && { count units _g == _men }, format ["%1: a crew of %2 stays one group (%3, split off: %4)", _name, _men, _kind, _new]] call AIC_T_check;
    private _cargo = { !([_v, _x] call AIC_fnc_crewSeat) } count (fullCrew [_v, "", true]);
    private _with = [_v, _g] call AIC_fnc_freeSeats;
    { deleteVehicle _x } forEach ([commander _v] select { !isNull _x });
    sleep 1;
    private _without = [_v, _g] call AIC_fnc_freeSeats;
    [_id, isNull (commander _v) && { _with == _cargo } && { _without == _cargo }, format ["%1: %2 seats for a squad with its commander, %3 without", _name, _with, _without]] call AIC_T_check;
    { deleteVehicle _x } forEach (units _g + [_v]);
} forEach [
    ["Marshall", "B_APC_Wheeled_01_cannon_F", "autocannon"], ["Slammer", "B_MBT_01_cannon_F", "cannon_120mm"], ["BTR-K", "O_APC_Tracked_02_cannon_F", "autocannon"],
    ["Gorgon", "I_APC_Wheeled_03_cannon_F", "autocannon"], ["Mora", "I_APC_tracked_03_cannon_F", "autocannon"]
];

// a ride in a Marshall without a commander: nine men are too many for eight seats, and none of eight takes his
(["B_APC_Wheeled_01_cannon_F", [0, -1500] call AIC_T_at] call AIC_T_veh) params ["_ride", "_crew"];
deleteVehicle (commander _ride);
private _seats = { !([_ride, _x] call AIC_fnc_crewSeat) } count (fullCrew [_ride, "", true]);
private _squad = [west, [40, -1500] call AIC_T_at, _seats + 1] call AIC_T_squad;
private _dest = [0, 2000] call AIC_T_at;
private _town = [_west, _dest, "SeatTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
sleep 1;
[_west] call AIC_fnc_registerGroups;
[_west] call AIC_fnc_updateGroups;
private _more = [_west, _crew, _squad, _dest, "ATTACK", _dest, _town get "id"] call AIC_fnc_orderTransport;
deleteVehicle ((units _squad) select _seats);
sleep 1;
[_west] call AIC_fnc_updateGroups;
private _fits = [_west, _crew, _squad, _dest, "ATTACK", _dest, _town get "id"] call AIC_fnc_orderTransport;
[_id, !_more && { _fits }, format ["a Marshall without its commander does not take %1 men (%2), but %3 (%4)", _seats + 1, _more, _seats, _fits]] call AIC_T_check;
private _t = time;
private _aboard = {
    [_west] call AIC_fnc_transportCycle;
    { (objectParent _x) isEqualTo _ride } count units _squad
};
waitUntil { sleep 3; call _aboard >= _seats || { time - _t > 150 } };
// (who got into the commander's seat changes over in the cycle that finds everybody aboard)
[_west] call AIC_fnc_transportCycle;
sleep 1;
private _in = (fullCrew [_ride, "", false]) select { (group (_x select 0)) isEqualTo _squad };
private _bad = _in select { [_ride, _x] call AIC_fnc_crewSeat };
[_id, count _in == _seats && { _bad isEqualTo [] } && { isNull (commander _ride) }, format ["%1 of %2 men are aboard after %3 s, in the commander's seat or another of the crew: %4", count _in, _seats, round (time - _t), _bad apply { _x select [1, 4] }]] call AIC_T_check;

// (they would drive on, in sight of the next one)
{ deleteVehicle _x } forEach (units _squad + units _crew + [_ride]);

// --- 4. at the base: the commander and the gunner of a BTR-K are dead in their seats
(["O_APC_Tracked_02_cannon_F", _basePos getPos [80, 270]] call AIC_T_veh) params ["_apc", "_apcMen"];
sleep 1;
[_east] call AIC_fnc_registerGroups;
[_east] call AIC_fnc_updateGroups;
private _base = ((_east get "objectives") select { (_x getOrDefault ["isBase", false]) isEqualTo true }) param [0, createHashMap];
private _full = count units _apcMen;
private _was = (fullCrew [_apc, "", false]) apply { _x select [1, 4] };
{ _x setDamage 1 } forEach [commander _apc, gunner _apc];
_apcMen selectLeader (driver _apc);
_t = time;
waitUntil { sleep 1; alive (leader _apcMen) || { time - _t > 10 } };
[_east] call AIC_fnc_updateGroups;
private _made = [_east, _apcMen, _base getOrDefault ["id", ""]] call AIC_fnc_refillGroup;
_t = time;
waitUntil { sleep 1; ({ alive _x } count (crew _apc)) >= _full || { time - _t > 60 } };
[_id, _full == 3 && { _made == 2 } && { alive (commander _apc) } && { alive (gunner _apc) } && { alive (driver _apc) },
    format ["a BTR-K whose commander and gunner were killed has new ones after %1 s (%2 new men; the seats were %3, now %4)", round (time - _t), _made, _was, (fullCrew [_apc, "", false]) apply { _x select [1, 4] }]] call AIC_T_check;
deleteMarker _m;
