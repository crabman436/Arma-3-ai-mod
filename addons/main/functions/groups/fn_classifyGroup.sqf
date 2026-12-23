/*
 * Name: AIC_fnc_classifyGroup
 * Description:
 *   Determines the dominant combat type of a group by inspecting the
 *   vehicles its alive units crew (driver / gunner / commander / turret)
 *   and the units on foot. Units riding as cargo (or in FFV person turrets)
 *   do not decide the type; they are passengers of whatever carries them.
 *   Each crewed vehicle adds a type weight, each unit on foot adds 1 to
 *   "INF"; the type with the highest weight wins (ties resolved by the
 *   priority order ARTY > PLANE > HELI > ARMOR > MECH > NAVAL > MOTOR >
 *   STATIC > INF).
 *
 *   Vehicle classification:
 *     Plane                                  -> PLANE
 *     Helicopter / other Air                 -> HELI
 *     Ship                                   -> NAVAL
 *     artilleryScanner == 1                  -> ARTY  (mortars, SPGs, MLRS)
 *     StaticWeapon                           -> STATIC
 *     Wheeled_APC_F / Tracked_APC            -> MECH
 *     Tank (APC subcategory or >= 6 seats)   -> MECH
 *     Tank                                   -> ARMOR
 *     Car / other land vehicles              -> MOTOR
 *
 *   With a list of known objects (an enemy contact, AIC_fnc_gatherIntel)
 *   only known members decide the type (see AIC_fnc_groupPower).
 *
 * Parameters:
 *   0: GROUP - group to classify
 *   1: ARRAY - (optional) known objects (units / vehicles); [] = everything
 *
 * Returns:
 *   STRING - one of "INF","MOTOR","MECH","ARMOR","HELI","PLANE","ARTY","STATIC","NAVAL"
 *            ("INF" for null / empty groups, or no known member)
 *
 * Example:
 *   private _type = [group player] call AIC_fnc_classifyGroup; // "INF"
 */

params [["_group", grpNull, [grpNull]], ["_known", [], [[]]]];

if (isNull _group) exitWith {"INF"};

private _filter = _known isNotEqualTo [];
private _units = if (_filter) then {
    (units _group) select { alive _x && { _x in _known || { !isNull objectParent _x && { (objectParent _x) in _known } } } }
} else {
    (units _group) select { alive _x }
};
if (_units isEqualTo []) exitWith {"INF"};

private _infScore = 0;
private _vehicles = [];
private _vehUnits = createHashMap;    // hashValue veh -> units of this group inside it
private _vehPaxCount = createHashMap; // hashValue veh -> known passenger/dismounted count
private _resting = [];                // vehicles with crew of this group beside them (AIC_fnc_crewOut)

// men a garrison let out of their vehicle (AIC_fnc_monitorVehiclePosts) are
// still its passengers: counted with that vehicle below, not as infantry
{
    private _unit = _x;
    private _veh = objectParent _unit;
    private _own = if (isNull _veh) then {_unit getVariable ["AIC_rest", objNull]} else {objNull};
    if (!isNull _own && {alive _own} && {!_filter || {_own in _known}}) then {
        _vehicles pushBackUnique _own;
        _resting pushBackUnique _own;
        continue;
    };
    private _dm = if (isNull _veh) then {_unit getVariable ["AIC_dismounted", objNull]} else {objNull};
    if (!isNull _dm && {alive _dm} && {!_filter || {_dm in _known}}) then {
        _vehicles pushBackUnique _dm;
        if (!_filter || {_unit in _known}) then {
            private _dk = hashValue _dm;
            _vehPaxCount set [_dk, (_vehPaxCount getOrDefault [_dk, 0]) + 1];
        };
        continue;
    };
    // a garrison gunner (AIC_fnc_garrisonBuildings) stays infantry
    if (isNull _veh || {(_unit getVariable ["AIC_gunnerOf", objNull]) isEqualTo _veh}) then {
        _infScore = _infScore + 1;
    } else {
        _vehicles pushBackUnique _veh;
        private _vk = hashValue _veh;
        private _vu = _vehUnits getOrDefault [_vk, []];
        if (_vu isEqualTo []) then { _vehUnits set [_vk, _vu]; };
        _vu pushBack _unit;
        if (!_filter || {_unit in _known}) then {
            _vehPaxCount set [_vk, (_vehPaxCount getOrDefault [_vk, 0]) + 1];
        };
    };
} forEach _units;

if (_vehicles isEqualTo []) exitWith {"INF"};

// Weight a single crewed vehicle contributes towards its type (cached once on AIC_ns)
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _typeWeights = AIC_ns get "classifyTypeWeights";
if (isNil "_typeWeights") then {
    _typeWeights = createHashMapFromArray [
        ["MOTOR", 3],
        ["MECH", 6],
        ["ARMOR", 10],
        ["HELI", 8],
        ["PLANE", 12],
        ["ARTY", 8],
        ["STATIC", 3],
        ["NAVAL", 4]
    ];
    AIC_ns set ["classifyTypeWeights", _typeWeights];
};

private _scores = createHashMap;

{
    private _veh = _x;
    private _vk = hashValue _veh;
    private _vUnits = _vehUnits getOrDefault [_vk, []];

    // Is any alive member of this group a real crew member (not cargo, not FFV)?
    private _crewIdx = if (_vUnits isEqualTo []) then { -1 } else {
        (fullCrew [_veh, "", false]) findIf {
            _x params ["_crewUnit", "_role", "", "", ["_isPersonTurret", false]];
            _role != "cargo"
            && {!_isPersonTurret}
            // a member that counts (alive; known, with a known-objects list)
            && {_crewUnit in _vUnits}
        }
    };

    if (_crewIdx >= 0 || {_veh in _resting}) then {
        private _vType = [_veh] call AIC_fnc_vehicleType;
        _scores set [_vType, (_scores getOrDefault [_vType, 0]) + (_typeWeights getOrDefault [_vType, 1])];
    } else {
        // Only passengers of this group in the vehicle (or let out of it at a
        // garrison post): they count as infantry
        _infScore = _infScore + (_vehPaxCount getOrDefault [_vk, 0]);
    };
} forEach _vehicles;

private _best = "INF";
private _bestScore = 0;
{
    private _s = _scores getOrDefault [_x, 0];
    if (_s > _bestScore) then {
        _best = _x;
        _bestScore = _s;
    };
} forEach ["ARTY", "PLANE", "HELI", "ARMOR", "MECH", "NAVAL", "MOTOR", "STATIC"];
if (_infScore > _bestScore) then { _best = "INF"; };

_best
