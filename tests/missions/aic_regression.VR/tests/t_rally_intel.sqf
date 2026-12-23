// where a broken group falls back to (AIC_fnc_rallyPoint / rallySpot): to its
// own HQ, also when that is threatened or it stands in it, not through the
// enemy to a held place beyond him; a recon's crew is not marked as passengers
// (AIC_fnc_orderRecon); a contact's velocity is the movement of one man, not
// the distance between two of its men (AIC_fnc_gatherIntel)
private _id = "RALLYINTEL";
// (no groups yet: the HQ is the map centre)
private _c = [west] call AIC_T_cmd;
private _hqPos = [0, 0] call AIC_T_at;
private _base = [_c, "BASE_HQ"] call AIC_fnc_getObjective;
[_id, count _base > 0 && { ((_c get "hq") distance2D _hqPos) < 5 } && { (_base getOrDefault ["owner", sideUnknown]) isEqualTo west } && { (_base get "radius") == 300 },
    format ["setup: own HQ at the centre (%1, owner %2, radius %3)", _c get "hq", _base getOrDefault ["owner", sideUnknown], _base getOrDefault ["radius", -1]]] call AIC_T_check;
if (count _base == 0) exitWith {};
private _place = [_c, [0, 2100] call AIC_T_at, "Beyond", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_place set ["owner", west];
private _pId = _place get "id";
private _pPos = _place get "pos";

private _g = [west, [0, 100] call AIC_T_at, 1] call AIC_T_squad;
private _man = leader _g;
private _obs = leader ([west, [-2500, -2500] call AIC_T_at, 1] call AIC_T_squad);
{ _x allowDamage false; _x disableAI "PATH"; } forEach [_man, _obs];
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
[_id, count _rec > 0 && { (group _obs) in (_c get "groups") }, "setup: both groups registered"] call AIC_T_check;
if (count _rec == 0) exitWith {};

// one call of rallyPoint: the man at _at, the clusters at _clusters (the first
// is the threat he runs from); returns "HQ", the place's id or the position
private _fnc_rally = {
    params ["_at", "_clusters", "_task", "_objective", "_rallyHq"];
    _man setPosATL (_at call AIC_T_at);
    _clusters = _clusters apply { _x call AIC_T_at };
    _c set ["threats", _clusters apply { createHashMapFromArray [["pos", _x], ["power", 8], ["count", 1], ["contacts", []]] }];
    _c set ["threatGridTime", -1];
    _rec set ["task", _task];
    _rec set ["objective", _objective];
    _rec set ["rallyObj", ""];
    _rec set ["rallyHq", _rallyHq];
    private _r = [_c, _g, _clusters select 0] call AIC_fnc_rallyPoint;
    if ((_r distance2D (_c get "hq")) < 5) exitWith { "HQ" };
    if ((_r distance2D (_place get "pos")) < 5) exitWith { _pId };
    str _r
};

// --- attacked in the HQ from the north, the only other held place behind the attackers
private _r = [[0, 100], [[0, 500]], "DEFEND", "BASE_HQ", false] call _fnc_rally;
[_id, _r isEqualTo "HQ" && { (_rec getOrDefault ["rallyHq", false]) isEqualTo true }, format ["broken in its threatened HQ it falls back on the HQ, not through the enemy (%1)", _r]] call AIC_T_check;
// the retreat took it past the centre: the HQ now lies towards the threat
_r = [[0, -50], [[0, 500]], "RETREAT", "", true] call _fnc_rally;
[_id, _r isEqualTo "HQ", format ["and keeps the HQ on the next cycle, past its centre (%1)", _r]] call AIC_T_check;
// in the field, 800 m in front of the HQ, the enemy 130 m ahead
_r = [[0, 800], [[0, 930]], "DEFEND", "", false] call _fnc_rally;
[_id, _r isEqualTo "HQ", format ["broken in front of a threatened HQ it falls back on the HQ (%1)", _r]] call AIC_T_check;

// --- infantry: a place in front within AIC_RALLY_SPOT_NEAR is no rally spot
_place set ["pos", [0, 1400] call AIC_T_at];
_r = [[0, 100], [[0, 500]], "DEFEND", "BASE_HQ", false] call _fnc_rally;
private _threat = [0, 500] call AIC_T_at;
private _rs = [_c, _g, _threat] call AIC_fnc_rallySpot;
private _spot = _rs param [0, _threat];
[_id, (_rs param [2, "none"]) isEqualTo "" && { (_spot distance2D _threat) > 1000 }, format ["a broken squad gets a spot away from the enemy (%1 m from him, place '%2')", round (_spot distance2D _threat), _rs param [2, "none"]]] call AIC_T_check;
_place set ["pos", _pPos];

// --- what a place in front is for: the HQ lost, or the enemy on the way to it
_base set ["owner", east];
_r = [[0, 800], [[0, 1200]], "DEFEND", "", false] call _fnc_rally;
[_id, _r isEqualTo _pId, format ["an HQ the enemy holds is no rally point while the side holds another place (%1)", _r]] call AIC_T_check;
// the HQ lost and the "hq" moved to another own base (AIC_fnc_updateObjectives):
// that base is the HQ now, whoever holds BASE_HQ
private _fob = [_c, [1200, 0] call AIC_T_at, "Fob", 300, 1, "BASE", true] call AIC_fnc_addObjective;
private _fobId = _fob get "id";
_c set ["hq", _fob get "pos"];
_place set ["pos", [1200, 2100] call AIC_T_at];
_r = [[1200, 100], [[1200, 500]], "DEFEND", _fobId, false] call _fnc_rally;
[_id, _fobId isNotEqualTo "BASE_HQ" && { _r isEqualTo "HQ" } && { (_rec getOrDefault ["rallyHq", false]) isEqualTo true }, format ["BASE_HQ lost, broken in the base the HQ moved to: that base (%1)", _r]] call AIC_T_check;
_r = [[1200, -50], [[1200, 500]], "RETREAT", "", true] call _fnc_rally;
[_id, _r isEqualTo "HQ", format ["and keeps it on the next cycle, past its centre (%1)", _r]] call AIC_T_check;
_r = [[1200, 800], [[1200, 930]], "DEFEND", "", false] call _fnc_rally;
[_id, _r isEqualTo "HQ", format ["and in front of it: that base (%1)", _r]] call AIC_T_check;
private _objs = _c get "objectives";
_objs deleteAt (_objs findIf { (_x get "id") isEqualTo _fobId });
_c set ["hq", _base get "pos"];
_base set ["owner", west];
_place set ["pos", [1530, 2780] call AIC_T_at];
_r = [[0, 1500], [[0, 2300], [0, 100]], "DEFEND", "", false] call _fnc_rally;
[_id, _r isEqualTo _pId, format ["the enemy in the HQ and a clear way to a place in front: that place (%1)", _r]] call AIC_T_check;
_r = [[0, 1500], [[0, 2300], [0, 100], [766, 2142]], "DEFEND", "", false] call _fnc_rally;
[_id, _r isEqualTo "HQ", format ["the enemy on both ways: the HQ (%1)", _r]] call AIC_T_check;
_c set ["threats", []];
_c set ["threatGridTime", -1];

// ---------------------------------------------------------------- recon: passengers only
(["B_APC_Wheeled_01_cannon_F", [2500, -2500] call AIC_T_at] call AIC_T_veh) params ["_apc", "_ag"];
private _crew = units _ag;
private _riders = [];
for "_i" from 1 to 2 do {
    private _p = _ag createUnit ["B_Soldier_F", getPosATL _apc, [], 5, "NONE"];
    _p assignAsCargo _apc;
    _p moveInCargo _apc;
    _riders pushBack _p;
};
{ _x disableAI "PATH"; } forEach units _ag;
private _drv = driver _apc;
sleep 1;
[_id, _drv in _crew && { (_crew findIf { (_apc getCargoIndex _x) >= 0 }) < 0 } && { (_riders findIf { (_apc getCargoIndex _x) < 0 || { ((assignedVehicleRole _x) param [0, ""]) != "cargo" } }) < 0 },
    format ["setup: an APC with %1 crew and %2 passengers", count _crew, count _riders]] call AIC_T_check;
private _ok = [_ag, [2500, 0] call AIC_T_at, 300, "MECH"] call AIC_fnc_orderRecon;
private _fnc_marked = { params ["_men"]; _men select { (_x getVariable ["AIC_dismounted", objNull]) isEqualTo _apc } };
[_id, _ok && { count ([_riders] call _fnc_marked) == 2 }, format ["the recon notes its passengers (%1 of 2)", count ([_riders] call _fnc_marked)]] call AIC_T_check;
[_id, ([_crew] call _fnc_marked) isEqualTo [], format ["but not the crew as passengers (%1 of %2 marked)", count ([_crew] call _fnc_marked), count _crew]] call AIC_T_check;
// the driver bails out, a passenger is out: the next order puts each back in his own seat
private _rider = _riders select 0;
{ moveOut _x; } forEach [_drv, _rider];
sleep 1;
_drv assignAsDriver _apc;
private _fnc_role = { toLowerANSI ((assignedVehicleRole _this) param [0, ""]) };
[_id, isNull objectParent _drv && { isNull objectParent _rider } && { canMove _apc } && { (_drv call _fnc_role) isEqualTo "driver" }, "setup: driver and passenger on foot, the APC can move"] call AIC_T_check;
[_ag] call AIC_fnc_clearWaypoints;
sleep 0.5;
[_id, (_drv call _fnc_role) isEqualTo "driver" && { (_rider call _fnc_role) isEqualTo "cargo" },
    format ["the next order leaves the driver his seat and takes the passenger back as cargo (%1, %2)", _drv call _fnc_role, _rider call _fnc_role]] call AIC_T_check;

// ---------------------------------------------------------------- velocity of a contact
// three men of one squad; those not in play stand far out of AIC_INTEL_RANGE
private _e = [east, [2500, 2500] call AIC_T_at, 3] call AIC_T_squad;
(units _e) params ["_a", "_b", "_d"];
_e setCombatMode "BLUE";
{ _x allowDamage false; _x disableAI "MOVE"; } forEach units _e;
(group _obs) setCombatMode "BLUE";
_obs setDir 0;
private _fnc_put = { params ["_m", "_dx"]; _m setPosATL ((getPosATL _obs) vectorAdd [_dx, 120, 0]); };
// waits until the observer sees the man where he stands, not before _after
private _fnc_sees = {
    params ["_m", "_after"];
    private _ok = false;
    private _t0 = time;
    waitUntil {
        sleep 0.5;
        _obs reveal [_m, 4];
        _obs doWatch _m;
        _ok = ((_obs targetKnowledge _m) select 2) >= _after
            && { ((_obs nearTargets 1500) findIf { (_x select 4) isEqualTo _m && { (_x select 2) isEqualTo east } && { ((_x select 0) distance2D _m) < 10 } && { (_x select 5) < 50 } }) >= 0 };
        _ok || { time - _t0 > 20 }
    };
    _ok
};
private _fnc_contact = {
    [_c] call AIC_fnc_gatherIntel;
    ((_c get "knownEnemies") select { (_x getOrDefault ["group", grpNull]) isEqualTo _e }) param [0, createHashMap]
};
[_a, -45] call _fnc_put;
private _ok1 = [_a, 1] call _fnc_sees;
private _k = call _fnc_contact;
private _seen1 = _k getOrDefault ["lastSeen", -1];
[_id, _ok1 && { ((_k getOrDefault ["pos", [0, 0, 0]]) distance2D _a) < 10 }, "setup: the first man seen gives the contact's position"] call AIC_T_check;
if (count _k == 0) exitWith {};

// the next cycle knows another man of the squad, 90 m away; nobody moved
deleteVehicle _a;
[_b, 45] call _fnc_put;
private _ok2 = [_b, _seen1 + 6] call _fnc_sees;
_k = call _fnc_contact;
private _seen2 = _k getOrDefault ["lastSeen", -1];
[_id, _ok2 && { ((_k getOrDefault ["pos", [0, 0, 0]]) distance2D _b) < 10 } && { (_seen2 - _seen1) >= 5 } && { (_seen2 - _seen1) <= 40 },
    format ["setup: %1 s later another man gives it", (_seen2 - _seen1) toFixed 1]] call AIC_T_check;
private _v = _k getOrDefault ["vel", [0, 0, 0]];
[_id, (vectorMagnitude _v) < 0.5, format ["two men 90 m apart are no movement (%1 m/s)", (vectorMagnitude _v) toFixed 1]] call AIC_T_check;

// he goes 60 m west and a third man turns up 90 m east of him: his own movement counts
[_b, -15] call _fnc_put;
[_d, 75] call _fnc_put;
private _ok3 = [_b, _seen2 + 6] call _fnc_sees;
_ok3 = ([_d, _seen2 + 6] call _fnc_sees) && { _ok3 };
_k = call _fnc_contact;
private _dt = (_k getOrDefault ["lastSeen", -1]) - _seen2;
[_id, _ok3 && { _dt >= 5 } && { _dt <= 50 } && { _b in (_k getOrDefault ["known", []]) } && { _d in (_k getOrDefault ["known", []]) }, format ["setup: %1 s later both are known", _dt toFixed 1]] call AIC_T_check;
_v = _k getOrDefault ["vel", [0, 0, 0]];
private _want = -60 / (_dt max 1);
[_id, abs ((_v select 0) - _want) < (0.35 * abs _want) && { abs (_v select 1) < (0.35 * abs _want) },
    format ["a man who moves gives the contact his velocity (%1 m/s east, about %2 wanted)", (_v select 0) toFixed 1, _want toFixed 1]] call AIC_T_check;

// --- a squad gathering in the field far from its home raises no alarm there (AIC_fnc_sentryWatch)
private _ok4 = [_b, time] call _fnc_sees;
_obs setVariable ["AIC_sentry", true];
private _oRec = createHashMapFromArray [["objective", ""], ["home", "BASE_HQ"]];
_base set ["alarmTime", -1e6];
private _far = [_c, group _obs, _oRec] call AIC_fnc_sentryWatch;
private _quiet = (_base getOrDefault ["alarmTime", -1e6]) < 0;
private _basePos = _base get "pos";
_base set ["pos", getPosATL _obs];
private _here = [_c, group _obs, _oRec] call AIC_fnc_sentryWatch;
_base set ["pos", _basePos];
[_id, _ok4 && { !_far } && { _quiet } && { _here }, format ["what a squad sees %1 m from its home is no alarm there, at home it is (%2, %3)", round (_obs distance2D _basePos), _far, _here]] call AIC_T_check;
