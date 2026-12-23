// crews that have lost their vehicle (AIC_fnc_updateGroups, record "crewLost"): the pilots of a
// gunship and the driver of a truck fall back instead of attacking on foot, and stay out of the
// plans; a crew at the base stays there until the base falls. Not meant: a squad whose car is gone,
// also with three men left; a crew that rests beside its car; one that is towed along
// with its APC. But one that waits for its APC at the base is no infantry either.
// And an APC whose commander and driver died in their seats gets new ones at the base, in these seats
private _id = "CREWLOST";
private _basePos = [-2500, 0] call AIC_T_at;
private _m = createMarker ["aic_base_west", _basePos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
_m setMarkerText "Depot";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
_c set ["threats", [createHashMapFromArray [["pos", [700, 0] call AIC_T_at], ["power", 16], ["count", 12], ["contacts", []]]]];
private _air = ["B_Heli_Attack_01_dynamicLoadout_F", [0, 0] call AIC_T_at] call AIC_T_veh;
private _truck = ["B_Truck_01_transport_F", [60, 0] call AIC_T_at] call AIC_T_veh;
private _home = ["B_Truck_01_transport_F", _basePos getPos [40, 0]] call AIC_T_veh;
private _rest = ["B_MRAP_01_hmg_F", _basePos getPos [60, 180]] call AIC_T_veh;
private _towed = ["B_APC_Wheeled_01_cannon_F", [0, 80] call AIC_T_at] call AIC_T_veh;
private _lame = ["B_APC_Wheeled_01_cannon_F", [0, 160] call AIC_T_at] call AIC_T_veh;
private _fnc_squad = { // eight men and a car, one of them at the wheel, and one at its gun if it has one
    params ["_at", ["_cls", "B_MRAP_01_hmg_F"]];
    private _g = [west, _at, 8] call AIC_T_squad;
    private _car = createVehicle [_cls, _at getPos [15, 0], [], 0, "NONE"];
    (units _g) params ["_man", "_other"];
    _man assignAsDriver _car;
    _man moveInDriver _car;
    if ((_car emptyPositions "gunner") > 0) then { _other assignAsGunner _car; _other moveInGunner _car };
    [_car, _g]
};
private _squad = [[120, 0] call AIC_T_at] call _fnc_squad;
private _few = [[180, 0] call AIC_T_at] call _fnc_squad;
// (an unarmed car: AIC_fnc_splitPassengers makes its driver a group of his own)
private _cab = [[240, 0] call AIC_T_at, "B_MRAP_01_F"] call _fnc_squad;
private _cabMen = (units (_cab select 1)) select [0, 2];
private _crews = [_air select 1, _truck select 1, _home select 1];
private _others = [_rest select 1, _towed select 1, _lame select 1];
private _squads = [_squad select 1, _few select 1];
{ { _x allowDamage false } forEach units _x } forEach (_crews + _others + _squads);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_crew = { (_this call _fnc_rec) getOrDefault ["crewMen", "?"] };
[_id, ((_crews + _others) findIf { (_x call _fnc_crew) isNotEqualTo true }) < 0 && { (_squads findIf { (_x call _fnc_crew) isNotEqualTo false }) < 0 },
    format ["crews are known as such, squads with a car are none (%1 / %2)", (_crews + _others) apply { _x call _fnc_crew }, _squads apply { _x call _fnc_crew }]] call AIC_T_check;
private _apart = _cabMen apply { (group _x) call _fnc_crew };
[_id, _apart isEqualTo [true, false], format ["the driver of an unarmed car is a crew, the squad he drove is none (%1)", _apart]] call AIC_T_check;
{ deleteVehicle _x } forEach (units (group (_cabMen select 1)) + [_cabMen select 0, _cab select 0]);

// --- five of the second squad fall, then all the vehicles are gone
{ if (_forEachIndex > 2) then { _x allowDamage true; _x setDamage 1 } } forEach units (_few select 1);
[_c] call AIC_fnc_updateGroups;
private _out = [_rest select 1, _rest select 0] call AIC_fnc_crewOut;
(_towed select 0) setFuel 0;
(_towed select 0) setVariable ["AIC_towBy", _squad select 1];
((_towed select 1) call _fnc_rec) set ["task", "TOW"];
{ { moveOut _x; unassignVehicle _x } forEach units _x } forEach (_crews + _squads + [_towed select 1]);
// (out of an APC without wheels, but still its crew for the engine)
{ if ((toLowerANSI _x) find "wheel" >= 0) then { (_lame select 0) setHitPointDamage [_x, 1] } } forEach ((getAllHitPointsDamage (_lame select 0)) select 0);
{ moveOut _x } forEach units (_lame select 1);
sleep 4;
{ deleteVehicle _x } forEach [_air select 0, _truck select 0, _home select 0, _squad select 0, _few select 0];
sleep 1;
{ (_x call _fnc_rec) set ["task", "ATTACK"] } forEach ((_crews select [0, 2]) + [_squad select 1]);
[_c] call AIC_fnc_updateGroups;
private _fnc_lost = { "crewLost" in (_this call _fnc_rec) };
[_id, (_crews findIf { !(_x call _fnc_lost) }) < 0, format ["without their vehicle the crews are marked (%1)", _crews apply { _x call _fnc_lost }]] call AIC_T_check;
[_id, (_squads findIf { _x call _fnc_lost }) < 0, format ["the squads are not, also with %1 men left", { alive _x } count units (_few select 1)]] call AIC_T_check;
[_id, _out isNotEqualTo [] && { (_out findIf { !isNull objectParent _x }) < 0 } && { !((_rest select 1) call _fnc_lost) }, format ["nor is a crew resting beside its car (%1 out)", count _out]] call AIC_T_check;
[_id, ((crew (_towed select 0)) findIf { alive _x }) < 0 && { !((_towed select 1) call _fnc_lost) }, "nor one that is towed along with its APC"] call AIC_T_check;
[_id, !canMove (_lame select 0) && { ((crew (_lame select 0)) findIf { alive _x }) < 0 } && { (_lame select 1) call _fnc_lost },
    format ["but the crew of an APC without wheels is (can move %1, still assigned: %2)", canMove (_lame select 0), (units (_lame select 1)) apply { (assignedVehicle _x) isEqualTo (_lame select 0) }]] call AIC_T_check;
[_id, (_crews findIf { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "RETREAT" }) < 0, "nobody leaves in the same moment"] call AIC_T_check;

{ (_x call _fnc_rec) set ["crewLost", time - 60] } forEach _crews;
[_c] call AIC_fnc_updateGroups;
{
    private _r = _x call _fnc_rec;
    [_id, (_r getOrDefault ["task", ""]) isEqualTo "RETREAT" && { count (_r getOrDefault ["recover", createHashMap]) > 0 },
        format ["%1 fall back and go home (task %2)", ["the pilots", "the driver"] select _forEachIndex, _r getOrDefault ["task", ""]]] call AIC_T_check;
} forEach (_crews select [0, 2]);
private _r = (_crews select 2) call _fnc_rec;
[_id, (_r getOrDefault ["task", ""]) isNotEqualTo "RETREAT" && { (_r getOrDefault ["brokenUntil", -1]) > time }, format ["the crew at the base stays there (task %1)", _r getOrDefault ["task", ""]]] call AIC_T_check;
// (in the pool if it were only for their tasks)
{ (_x call _fnc_rec) set ["task", "DEFEND"]; (_x call _fnc_rec) deleteAt "recover" } forEach (_crews + [_squad select 1]);
private _pool = [_c] call AIC_fnc_availableGroups;
[_id, (_crews findIf { _x in _pool }) < 0 && { (_squad select 1) in _pool }, format ["the planner gets the squad (%1) and no crew (%2)", (_squad select 1) in _pool, _crews apply { _x in _pool }]] call AIC_T_check;

// --- the base takes no men for a crew without a vehicle
private _base = ((_c get "objectives") select { (_x getOrDefault ["isBase", false]) isEqualTo true }) param [0, createHashMap];
_r set ["initialSize", 3];
private _new = [_c, _crews select 2, _base getOrDefault ["id", ""]] call AIC_fnc_refillGroup;
[_id, _new == 0 && { count units (_crews select 2) < 3 }, format ["the crew at the base gets no new men (%1)", _new]] call AIC_T_check;

// --- the base falls: now that crew leaves too, once
_base set ["owner", east];
[_c] call AIC_fnc_updateGroups;
private _task = _r getOrDefault ["task", ""];
_r set ["task", "DEFEND"];
_r deleteAt "recover";
[_c] call AIC_fnc_updateGroups;
[_id, _task isEqualTo "RETREAT" && { (_r getOrDefault ["task", ""]) isEqualTo "DEFEND" }, format ["when the base falls it falls back (task %1), and is not sent again and again (task %2)", _task, _r getOrDefault ["task", ""]]] call AIC_T_check;
_base set ["owner", west];

// --- the APC stays where it is: its crew is out of the plans, but waits beside it
(_towed select 0) setVariable ["AIC_towBy", nil];
private _t = (_towed select 1) call _fnc_rec;
_t set ["task", "DEFEND"];
[_c] call AIC_fnc_updateGroups;
private _marked = (_towed select 1) call _fnc_lost;
_t set ["crewLost", time - 60];
[_c] call AIC_fnc_updateGroups;
[_id, _marked && { (_t getOrDefault ["brokenUntil", -1]) > time } && { (_t getOrDefault ["task", ""]) isNotEqualTo "RETREAT" }, format ["beside its broken-down APC a crew stays (task %1)", _t getOrDefault ["task", ""]]] call AIC_T_check;

// --- the APC is fetched without them, they wait at the base
(_towed select 0) setVariable ["AIC_towBy", _squad select 1];
(_towed select 0) setVariable ["AIC_towWanted", time];
{ _x setPosATL (_basePos getPos [20 + 5 * _forEachIndex, 200]) } forEach units (_towed select 1);
_t set ["brokenUntil", -1];
[_c] call AIC_fnc_updateGroups;
_pool = [_c] call AIC_fnc_availableGroups;
[_id, (_towed select 1) call _fnc_lost && { (_t getOrDefault ["brokenUntil", -1]) > time } && { (_t getOrDefault ["task", ""]) isNotEqualTo "RETREAT" } && { !((_towed select 1) in _pool) },
    format ["while its APC is fetched without it a crew at the base does not attack (task %1, in the pool %2)", _t getOrDefault ["task", ""], (_towed select 1) in _pool]] call AIC_T_check;

// --- others join the pilots: a squad now
private _pilots = _crews select 0;
for "_i" from 1 to 4 do { _pilots createUnit ["B_Soldier_F", getPosATL leader _pilots, [], 5, "FORM"] };
[_c] call AIC_fnc_updateGroups;
[_id, !(_pilots call _fnc_lost), format ["with four more men they are a squad (%1 men)", count units _pilots]] call AIC_T_check;

// --- setting "crewsGoHome" off: a driver without his truck is treated like everybody else
private _on = (_crews select 1) call _fnc_lost;
(_c get "settings") set ["crewsGoHome", false];
[_c] call AIC_fnc_updateGroups;
private _off = (_crews select 1) call _fnc_lost;
(_c get "settings") set ["crewsGoHome", true];
[_c] call AIC_fnc_updateGroups;
[_id, _on && { !_off } && { (_crews select 1) call _fnc_lost }, format ["the setting switches it off and on (%1, off %2)", _on, _off]] call AIC_T_check;

// --- a new vehicle: a crew again
private _truck2 = createVehicle ["B_Truck_01_transport_F", _basePos getPos [60, 90], [], 0, "NONE"];
private _driver = leader (_crews select 2);
_driver assignAsDriver _truck2;
_driver moveInDriver _truck2;
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_id, !("crewLost" in _r) && { (_r getOrDefault ["transportOnly", false]) isEqualTo true }, "with another truck he is a driver again"] call AIC_T_check;
[_id, (_r getOrDefault ["brokenUntil", -1]) <= time, format ["and at once, not in ten minutes (broken for %1 s)", round (((_r getOrDefault ["brokenUntil", -1]) - time) max 0)]] call AIC_T_check;
// (nobody gets in while it drives)
private _kmh = round speed _truck2;
_truck2 setVelocity [0, 0, 0];
_new = [_c, _crews select 2, _base getOrDefault ["id", ""]] call AIC_fnc_refillGroup;
[_id, _new > 0, format ["and gets new men again (%1; %2 there, full with %3, it drove at %4 km/h)", _new, count units (_crews select 2), _r getOrDefault ["initialSize", 0], _kmh]] call AIC_T_check;

// --- an APC at the base, its commander and driver dead in their seats
(["B_APC_Wheeled_01_cannon_F", _basePos getPos [80, 270]] call AIC_T_veh) params ["_apc", "_apcMen"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _seat = (fullCrew [_apc, "", false]) select { (_x select 0) isEqualTo (commander _apc) };
private _path = (_seat param [0, []]) param [3, []];
private _full = count units _apcMen;
private _dead = [commander _apc, driver _apc];
{ _x setDamage 1 } forEach _dead;
// (the engine may take a while to name another leader)
_apcMen selectLeader (gunner _apc);
private _since = time;
waitUntil { sleep 1; alive (leader _apcMen) || { time - _since > 10 } };
[_c] call AIC_fnc_updateGroups;
_new = [_c, _apcMen, _base getOrDefault ["id", ""]] call AIC_fnc_refillGroup;
_since = time;
waitUntil { sleep 1; ({ alive _x } count (crew _apc)) >= _full || { time - _since > 40 } };
[_id, _full == 3 && { _new == 2 } && { alive (driver _apc) } && { _path isNotEqualTo [] } && { alive (_apc turretUnit _path) },
    format ["an APC whose commander and driver were killed has new ones in their seats after %1 s (%4 new men; the commander's seat was %2; now %3)", round (time - _since), _seat apply { _x select [1, 4] }, (fullCrew [_apc, "", false]) apply { _x select [1, 4] }, _new]] call AIC_T_check;
