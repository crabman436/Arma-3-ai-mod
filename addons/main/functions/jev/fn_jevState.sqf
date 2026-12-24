/*
    Function: AIC_fnc_jevState

    Description:
        Builds the situation summary the Jev decision model is asked about
        (AIC_fnc_jevAdvisor): one HashMap, short keys, rounded numbers,
        capped lists: its size does not grow with the battle (t_jev_size: 90
        groups a side, 40 objectives). Positions are given relative to the HQ
        (km and bearing), never as map coordinates. The model does not
        calculate: what follows from two numbers is told in a word as well
        ("odds"), and what does not apply is left out.

        Keys:
          "side", "t" (mission time, min), "stance", "aggr", "own", "enemy",
          "ratio" (own / enemy power), "odds" (the same in a word:
            "far superior" from 3, "superior" from 1.5, "even" from 0.8,
            "inferior" from 0.5, "far inferior")
          "operation": the operation under way (AIC_fnc_operationCycle):
            {"main", "supports" (ids), "min" since it began, "losses" ("none",
            "bearable", "heavy": near the share at which it ends), "next" id
            attacked next, "reserve" ("kept", "sent")}, or {"pause": true,
            "last" how the last one ended} between two, or "none"
          "supplies": the main base's store, the scarcest thing counts:
            "full", "half", "low", "empty" (also when the base is lost), or
            "unlimited" (AIC_fnc_baseStock)
          "wounded": men down who wait for help
          "enemy_bases": at most 2 main bases of the enemy known from the map:
            {"km", "brg"} (AIC_fnc_enemyBases); left out when none is known
          "grp": type -> [groups, average strength %, power]
          "lost10m": {"u" units, "v" vehicles, "g" groups} from the
            commander's "lossLog" (appended by the Killed / Empty handlers of
            AIC_fnc_attachGroupEHs, which cap it at AIC_LOSS_LOG_MAX entries;
            the last AIC_LOSS_WINDOW s are read here, the key is not
            written back)
          "objs": the 8 best-scored objectives: {"id", "name", "own"
            (us / enemy / friend / none), "pri", "km", "brg" (from HQ),
            "score", "ours" (own power inside), "coming" (own power ordered
            there), "enemy" (threat power within radius + AIC_OBJ_THREAT_RANGE m), "base",
            "recon" (s since its last recon ended, objective "reconTime";
            9999 never), "scout" (a scout is on the job or ordered there,
            objective "reconGroup")}, and only when it applies "front"
            ("attack", "hold", "give up": objective "posture",
            AIC_fnc_frontPostures) and "second_line" (true: the place behind
            one that was lost, it gets squads now)
          "scouts": {"out" groups on task RECON, "ordered" RECON orders
            still in the "orderQueue" (AIC_fnc_queuedGroups)}
          "threats": the 5 strongest clusters: {"pow", "n", "types",
            "km_hq", "near" (nearest own objective id), "km_near", "age" s}
          "assault": the main assault (state GO before STAGE, then the
            most power): {"obj", "state", "age", "in_stage", "attackers",
            "defenders", "odds" (as above), "in_place" (% of its power at the
            assembly area, assault "inPlace", in STAGE), "lost" {"u" men, "g" groups wiped out, both of its
            own groups (its members and role holders, or a loss logged
            while attacking it)} since it was planned, "riding",
            "night_hold" (it waits at the assembly area for the night,
            assault "nightHold"), "staging_reason" (why a STAGE assault
            still waits: assault "stagingReason" (AIC_fnc_assaultCycle:
            "night", "prep fire", "ammunition", "h-hour", "riding", "approaching", "forming", "")
            when set, else derived the same way without "prep fire";
            "" in GO), "roles" {"sbf", "assault", "reserve"}
            (group counts, assault "roles" handed out at GO), "reserve"
            ("none", "held", or "committed", assault "reserveCommitted")},
            or "none"
          "reserve": own power holding the bases (garrison "present" of
            BASE_HQ and base objectives; without garrisons, groups within
            400 m of HQ on DEFEND / IDLE / PATROL)
          "qrf": {"n" quick-reaction forces (record "role" "QRF"), "out"
            those away on a REINFORCE job}
          "morale": {"avg" average morale % of the ground groups, "broken",
            "shaky" counts} (setting "useMorale"; "none" when off)
          "transit": groups riding a transport
          "clock" ("HH:MM", zero-padded), "light" (sunOrMoon %), "night", "fog", "rain" (0..100)
          "intel": {"contacts", "newest", "oldest" (s), "types"}
          "prev_advice": what the general did with the last advice
            (commander key "adviceLast", written by AIC_fnc_jevAdvisor)
          "assault_id": the id of the assault described (for the advisor)
          "baseline_stance": unadjusted scripted posture from own/enemy
            ratio and aggression (AIC_fnc_determineStance thresholds, without
            Jev pull or hysteresis)
          "arty_ready": bool, true when "useArtillery" is on and an active
            ARTY group has a non-busy gun with HE ammo
          "cas_ready": bool, true when "useAir" is on, flying weather allows
            fixed-wing (and helicopter when checking a heli via
            AIC_fnc_flyingWeather), and an active non-RTB PLANE (or gunship
            HELI when "useTransport" keeps light helis) has strength >
            "retreatThreshold", fuel >= 25%, can move, is not rearming, and
            has ground-capable combat ammo
          "opp_trend": "growing" / "shrinking" / "steady" / "unknown",
            comparing current known enemy power ("enemy", not "enemy_est":
            its garrison priors scale with own power, so own losses would
            read as a shrinking enemy) against the prior snapshot
            stored under "lastEnemyPow" on the commander (diag_tickTime,
            <= 300 s staleness bound, >= 5 s write throttle, >= 10% or 2 power)
          "enemy_est": effective enemy power (AIC_fnc_effectiveEnemyPower)
          "cap_ready": bool, true when "useAir" is on, flying weather allows,
            and an active non-RTB/non-rearming aircraft holds airLock >= 2 AA ammo
          "at": summed "antiArmor" across active ground groups
          "threats_ca": {"aa1", "aa2", "arm", "arty", "air"} fresh contact counts
          (plus per-obj "urban", per-threat "aa"/"arm", and assault "urban"/"aa")

    Parameters:
        0: HASHMAP - commander

    Returns:
        HASHMAP - the state, empty for an empty commander

    Example:
        private _state = [_cmd] call AIC_fnc_jevState;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith { createHashMap };

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _hq = _cmd getOrDefault ["hq", [0, 0, 0]];
if (!(_hq isEqualType []) || { count _hq < 2 }) then { _hq = [0, 0, 0]; };

private _fnc_num = { params ["_v", ["_d", 0]]; if !(_v isEqualType 0) then { _d } else { _v } };
private _fnc_r1 = { params ["_v"]; (round (_v * 10)) / 10 };
private _fnc_odds = {
    params ["_ours", "_theirs"];
    private _r = _ours / (_theirs max 1);
    switch (true) do {
        case (_r >= 3): { "far superior" };
        case (_r >= 1.5): { "superior" };
        case (_r >= 0.8): { "even" };
        case (_r >= 0.5): { "inferior" };
        default { "far inferior" };
    }
};
private _fnc_km = { params ["_p"]; [(_p distance2D _hq) / 1000] call _fnc_r1 };
private _fnc_brg = { params ["_p"]; (round ((_hq getDir _p) / 10)) * 10 };
private _fnc_ownerText = {
    params ["_owner"];
    if !(_owner isEqualType sideUnknown) exitWith { "none" };
    switch (true) do {
        case (_owner isEqualTo _side): { "us" };
        case (_owner isEqualTo sideUnknown): { "none" };
        case ((_side getFriend _owner) < AIC_HOSTILE_FRIEND): { "enemy" };
        default { "friend" };
    }
};
// type counts of contact records as "INFx3,ARMORx1"
private _fnc_types = {
    params ["_contacts"];
    private _counts = createHashMap;
    {
        if (_x isEqualType createHashMap) then {
            private _t = _x getOrDefault ["type", "?"];
            _counts set [_t, (_counts getOrDefault [_t, 0]) + 1];
        };
    } forEach _contacts;
    private _parts = [];
    { _parts pushBack format ["%1x%2", _x, _y]; } forEach _counts;
    _parts joinString ","
};

// ------------------------------------------------------------------ own forces
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then { _groupData = createHashMap; };
private _records = [];
private _recCache = []; // [leaderPos, power, task, targetObj]
private _byType = createHashMap;   // type -> [count, strength sum, power]
private _transit = 0;
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
private _useArty = ([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true;
private _useAir = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true;
private _flyWeather = !_useAir || { isNil "AIC_fnc_flyingWeather" } || { [false] call AIC_fnc_flyingWeather };
private _heliWeather = _flyWeather && { isNil "AIC_fnc_flyingWeather" || { [true] call AIC_fnc_flyingWeather } };
private _retreatThreshold = [_cmd, "retreatThreshold"] call AIC_fnc_getSetting;
private _keepTransports = ([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true;
private _hasArtyGunsFn = !isNil "AIC_fnc_artyGuns";
private _hasCombatAmmoFn = !isNil "AIC_fnc_hasCombatAmmo";
private _hasVehArmFn = !isNil "AIC_fnc_vehicleArmament";
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _aaMagCache = AIC_ns getOrDefault ["aaMagClasses", createHashMap];
AIC_ns set ["aaMagClasses", _aaMagCache];
private _fnc_isAaMag = {
    params ["_mag"];
    if (_mag isEqualTo "") exitWith { false };
    private _hit = _aaMagCache get _mag;
    if (!isNil "_hit") exitWith { _hit };
    private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
    private _ok = _ammo isNotEqualTo "" && { (getNumber (configFile >> "CfgAmmo" >> _ammo >> "airLock")) >= 2 };
    _aaMagCache set [_mag, _ok];
    _ok
};
private _artyReady = false;
private _casReady = false;
private _capReady = false;
private _atTotal = 0;
private _qrfN = 0;
private _qrfOut = 0;
private _scoutsOut = 0;
private _moraleSum = 0;
private _moraleN = 0;
private _brokenN = 0;
private _shakyN = 0;
{
    if !(_y isEqualType createHashMap) then { continue };
    private _g = _y getOrDefault ["group", grpNull];
    if (!(_g isEqualType grpNull) || { isNull _g } || { (_y getOrDefault ["removed", false]) isEqualTo true }) then { continue };
    if (({ alive _x } count units _g) == 0) then { continue };
    _records pushBack _y;
    private _type = _y getOrDefault ["type", "INF"];
    private _power = [_y getOrDefault ["power", 0], 0] call _fnc_num;
    private _entry = _byType getOrDefault [_type, [0, 0, 0]];
    _entry set [0, (_entry select 0) + 1];
    _entry set [1, (_entry select 1) + ([_y getOrDefault ["strength", 1], 1] call _fnc_num)];
    _entry set [2, (_entry select 2) + _power];
    _byType set [_type, _entry];
    if (_type in ["INF", "MOTOR", "MECH", "ARMOR", "STATIC"]) then {
        _atTotal = _atTotal + (([_y getOrDefault ["antiArmor", 0], 0] call _fnc_num) max 0);
    };
    private _task = _y getOrDefault ["task", ""];
    if (_task isEqualTo "TRANSPORTED") then { _transit = _transit + 1; };
    if (_task isEqualTo "RECON") then { _scoutsOut = _scoutsOut + 1; };
    if ((_y getOrDefault ["role", ""]) isEqualTo "QRF") then {
        _qrfN = _qrfN + 1;
        if (_task isEqualTo "REINFORCE") then { _qrfOut = _qrfOut + 1; };
    };
    private _targetObj = if (_task isEqualTo "TRANSPORTED") then {
        private _final = _y getOrDefault ["final", createHashMap];
        if (_final isEqualType createHashMap) then { _final getOrDefault ["objective", ""] } else { "" }
    } else {
        _y getOrDefault ["objective", ""]
    };
    private _ldr = [_g] call AIC_fnc_groupLeader;
    private _leaderPos = if (isNull _ldr) then { [] } else { getPosATL _ldr };
    _recCache pushBack [_leaderPos, _power, _task, _targetObj];
    if (!_artyReady && { _useArty } && { _hasArtyGunsFn } && { _type isEqualTo "ARTY" } && { !(_task in ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB"]) }) then {
        if (([_g, true, "HE"] call AIC_fnc_artyGuns) isNotEqualTo []) then { _artyReady = true; };
    };
    if ((!_casReady || { !_capReady }) && { _useAir } && { _flyWeather } && { _type in ["PLANE", "HELI"] } && { !(_task in ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB"]) }) then {
        private _airfield = _y getOrDefault ["airfield", -1];
        if ((!(_airfield isEqualType 0) || { _airfield < 0 }) && { ([_y getOrDefault ["strength", 1], 1] call _fnc_num) > _retreatThreshold }) then {
            private _veh = if (isNull _ldr) then { objNull } else { objectParent _ldr };
            if (
                !isNull _veh
                && { alive _veh }
                && { canMove _veh }
                && { fuel _veh >= 0.25 }
                && { _veh isKindOf "Plane" || { _heliWeather && { _veh isKindOf "Helicopter" } } }
            ) then {
                if (!_casReady && { _hasCombatAmmoFn }
                    && { _veh isKindOf "Plane" || { !_keepTransports } || { _hasVehArmFn && { ([_veh] call AIC_fnc_vehicleArmament) >= 2 } } }
                    && { [_veh, true] call AIC_fnc_hasCombatAmmo }) then {
                    _casReady = true;
                };
                if (!_capReady && { ((magazinesAllTurrets _veh) findIf { (_x select 2) > 0 && { [_x select 0] call _fnc_isAaMag } }) >= 0 }) then {
                    _capReady = true;
                };
            };
        };
    };
    // morale of the groups that can break (AIC_fnc_updateGroups)
    if (_useMorale && { _type in ["INF", "MOTOR", "MECH", "ARMOR"] } && { !((_y getOrDefault ["transportOnly", false]) isEqualTo true) }) then {
        private _m = [_y getOrDefault ["morale", 1], 1] call _fnc_num;
        _moraleSum = _moraleSum + _m;
        _moraleN = _moraleN + 1;
        if (([_y getOrDefault ["brokenUntil", -1], -1] call _fnc_num) > _now) then {
            _brokenN = _brokenN + 1;
        } else {
            if (_m < AIC_MORALE_SHAKY) then { _shakyN = _shakyN + 1; };
        };
    };
} forEach _groupData;
// scouts ordered but still waiting for their order (realism D)
private _scoutsOrdered = 0;
{
    if (_y isEqualType [] && { count _y > 2 } && { (_y select 2) isEqualTo "RECON" }) then { _scoutsOrdered = _scoutsOrdered + 1; };
} forEach ([_cmd] call AIC_fnc_queuedGroups);
private _grp = createHashMap;
{
    _y params ["_n", "_strSum", "_pow"];
    _grp set [_x, [_n, round (100 * _strSum / (_n max 1)), round _pow]];
} forEach _byType;

// ------------------------------------------------------------------ casualties
// the handlers only append, so the old entries sit at the front: the recent
// ones are read into a local copy. The key itself is never written back here
// (a handler may append while this scheduled code is suspended); the
// handlers cap it at AIC_LOSS_LOG_MAX entries
private _log = _cmd getOrDefault ["lossLog", []];
if !(_log isEqualType []) then { _log = []; };
// the whole log (up to AIC_LOSS_LOG_MAX) for an assault's losses since it was planned
private _logAll = _log;
private _firstFresh = _log findIf { _x isEqualType [] && { count _x >= 2 } && { (_x select 0) isEqualType 0 } && { (_now - (_x select 0)) <= AIC_LOSS_WINDOW } };
_log = if (_firstFresh < 0) then { [] } else { _log select [_firstFresh] };
private _lost = createHashMapFromArray [["u", 0], ["v", 0], ["g", 0]];
{
    if (_x isEqualType [] && { count _x >= 2 }) then {
        private _k = switch (_x select 1) do {
            case "U": { "u" };
            case "V": { "v" };
            case "G": { "g" };
            default { "" };
        };
        if (_k != "") then { _lost set [_k, (_lost get _k) + 1]; };
    };
} forEach _log;

// ------------------------------------------------------------------ threats
private _threats = (_cmd getOrDefault ["threats", []]) select {
    _x isEqualType createHashMap && { (_x getOrDefault ["pos", []]) isEqualType [] } && { count (_x getOrDefault ["pos", []]) >= 2 }
};
private _fnc_threatAt = {
    params ["_p", "_r"];
    private _sum = 0;
    {
        if (((_x get "pos") distance2D _p) <= _r) then { _sum = _sum + ([_x getOrDefault ["power", 0], 0] call _fnc_num); };
    } forEach _threats;
    round _sum
};
private _fnc_newest = {
    params ["_cluster"];
    private _newest = -1e6;
    {
        if (_x isEqualType createHashMap) then { _newest = _newest max ([_x getOrDefault ["lastSeen", -1e6], -1e6] call _fnc_num); };
    } forEach (_cluster getOrDefault ["contacts", []]);
    _newest
};

// ------------------------------------------------------------------ objectives
private _objectives = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap
    && { (_x getOrDefault ["id", ""]) isEqualType "" } && { (_x getOrDefault ["id", ""]) != "" }
    && { (_x getOrDefault ["pos", []]) isEqualType [] } && { count (_x getOrDefault ["pos", []]) >= 2 }
};
// _forEachIndex only exists inside forEach, not apply
private _sortable = [];
{
    private _score = [_x getOrDefault ["score", 0], 0] call _fnc_num;
    private _isHq = (_x getOrDefault ["id", ""]) isEqualTo AIC_BASE_ID;
    private _isBase = (_x getOrDefault ["isBase", false]) isEqualTo true;
    private _pri = [_x getOrDefault ["priority", 1], 1] call _fnc_num;
    private _baseRank = parseNumber _isBase;
    if (_isHq) then { _baseRank = 2; };
    _sortable pushBack [_score, _baseRank, _pri, -_forEachIndex, _forEachIndex];
} forEach _objectives;
_sortable sort false;
private _ownObjs = _objectives select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side };

private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
if !(_garrisons isEqualType createHashMap) then { _garrisons = createHashMap; };
private _objs = [];
{
    private _obj = _objectives select (_x select 4);
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    private _radius = [_obj getOrDefault ["radius", 300], 300] call _fnc_num;
    private _inside = 0;
    private _coming = 0;
    private _reconTime = [_obj getOrDefault ["reconTime", -1e6], -1e6] call _fnc_num;
    private _scoutKey = _obj getOrDefault ["reconGroup", ""];
    private _scout = _scoutKey isEqualType "" && { _scoutKey isNotEqualTo "" };
    {
        _x params ["_leaderPos", "_p", "_task", "_objId"];
        if (_leaderPos isNotEqualTo [] && { (_leaderPos distance2D _pos) <= (_radius * 1.5) }) then {
            _inside = _inside + _p;
        } else {
            if (_objId isEqualTo _id && { _task in ["ATTACK", "REINFORCE", "DEFEND", "TRANSPORTED"] }) then {
                _coming = _coming + _p;
            };
        };
    } forEach _recCache;
    private _ownText = [_obj getOrDefault ["owner", sideUnknown]] call _fnc_ownerText;
    private _enemyAtObj = [_pos, _radius + AIC_OBJ_THREAT_RANGE] call _fnc_threatAt;
    if (_ownText isNotEqualTo "us") then {
        _enemyAtObj = round (_enemyAtObj max ([_obj getOrDefault ["estPower", 0], 0] call _fnc_num));
    };
    private _name = _obj getOrDefault ["name", _id];
    if !(_name isEqualType "") then { _name = _id; };
    private _rec = createHashMapFromArray [
        ["id", _id],
        ["name", _name select [0, 40]],
        ["own", _ownText],
        ["pri", [_obj getOrDefault ["priority", 1], 1] call _fnc_num],
        ["km", [_pos] call _fnc_km],
        ["brg", [_pos] call _fnc_brg],
        ["score", round (_x select 0)],
        ["ours", round _inside],
        ["coming", round _coming],
        ["enemy", _enemyAtObj],
        ["base", (_obj getOrDefault ["isBase", false]) isEqualTo true],
        ["urban", (_obj getOrDefault ["urban", false]) isEqualTo true],
        ["recon", [round (_now - _reconTime), 9999] select (_reconTime < -1e5)],
        ["scout", _scout]
    ];
    private _front = switch (_obj getOrDefault ["posture", ""]) do {
        case "ATTACK": { "attack" };
        case "HOLD": { "hold" };
        case "GIVE": { "give up" };
        default { "" };
    };
    if (_front isNotEqualTo "") then { _rec set ["front", _front]; };
    private _guard = _garrisons getOrDefault [_id, createHashMap];
    if (_guard isEqualType createHashMap && { ([_guard getOrDefault ["secondLine", 0], 0] call _fnc_num) > 0 }) then { _rec set ["second_line", true]; };
    _objs pushBack _rec;
} forEach (_sortable select [0, 8]);

// ------------------------------------------------------------------ threat clusters
private _threatList = [];
{
    private _cPos = _x get "pos";
    private _nearId = "";
    private _nearDist = 1e9;
    {
        private _d = (_x get "pos") distance2D _cPos;
        if (_d < _nearDist) then { _nearDist = _d; _nearId = _x get "id"; };
    } forEach _ownObjs;
    private _newest = [_x] call _fnc_newest;
    _threatList pushBack createHashMapFromArray [
        ["pow", round ([_x getOrDefault ["power", 0], 0] call _fnc_num)],
        ["n", [_x getOrDefault ["count", 0], 0] call _fnc_num],
        ["types", [_x getOrDefault ["contacts", []]] call _fnc_types],
        ["aa", [_x getOrDefault ["aaLevel", 0], 0] call _fnc_num],
        ["arm", round ([_x getOrDefault ["armorPower", 0], 0] call _fnc_num)],
        ["km_hq", [_cPos] call _fnc_km],
        ["near", _nearId],
        ["km_near", [[_nearDist / 1000, 99] select (_nearId == "")] call _fnc_r1],
        ["age", [round (_now - _newest), 9999] select (_newest < -1e5)]
    ];
} forEach (_threats select [0, 5]);

// ------------------------------------------------------------------ the main assault
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
if !(_assaults isEqualType createHashMap) then { _assaults = createHashMap; };
private _assaultOut = "none";
private _assaultId = "";
private _bestKey = -1;
{
    private _assault = _y;
    if !(_assault isEqualType createHashMap) then { continue };
    private _id = _x;
    private _members = _records select {
        ((_x getOrDefault ["task", ""]) isEqualTo "ATTACK" && { (_x getOrDefault ["objective", ""]) isEqualTo _id })
        || {
            (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"
            && {
                private _final = _x getOrDefault ["final", createHashMap];
                _final isEqualType createHashMap
                && { (_final getOrDefault ["task", ""]) isEqualTo "ATTACK" }
                && { (_final getOrDefault ["objective", ""]) isEqualTo _id }
            }
        }
    };
    private _power = 0;
    { _power = _power + ([_x getOrDefault ["power", 0], 0] call _fnc_num); } forEach _members;
    private _key = _power + ([0, 1e6] select ((_assault getOrDefault ["state", ""]) isEqualTo "GO"));
    if (_key <= _bestKey) then { continue };
    _bestKey = _key;
    _assaultId = _id;

    private _pos = _assault getOrDefault ["pos", _hq];
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    private _radius = [_obj getOrDefault ["radius", 300], 300] call _fnc_num;
    private _since = [_assault getOrDefault ["time", _now], _now] call _fnc_num;
    private _stageSince = [_assault getOrDefault ["goTime", _since], _since] call _fnc_num;
    // its own groups: the members now, the role holders since GO, and any
    // loss logged while attacking it (a wiped-out group has no record left)
    private _roles = _assault getOrDefault ["roles", createHashMap];
    if !(_roles isEqualType createHashMap) then { _roles = createHashMap; };
    private _hvs = (_members apply { hashValue (_x get "group") }) + (keys _roles);
    private _lostU = 0;
    private _lostG = 0;
    {
        if (_x isEqualType [] && { count _x >= 3 } && { (_x select 0) isEqualType 0 } && { (_x select 0) >= _since }) then {
            private _own = ((_x select 2) in _hvs) || { count _x >= 4 && { (_x select 3) isEqualTo _id } };
            if (!_own) then { continue };
            if ((_x select 1) isEqualTo "U") then { _lostU = _lostU + 1; };
            if ((_x select 1) isEqualTo "G") then { _lostG = _lostG + 1; };
        };
    } forEach _logAll;
    private _state = _assault getOrDefault ["state", "?"];
    private _nightHold = (_assault getOrDefault ["nightHold", false]) isEqualTo true;
    private _riding = { (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" } count _members;
    private _reason = _assault getOrDefault ["stagingReason", ""];
    if (!(_reason isEqualType "") || { _reason isEqualTo "" }) then {
        _reason = switch (true) do {
            case (_state isNotEqualTo "STAGE"): { "" };
            case (_nightHold): { "night" };
            case (_riding > 0): { "riding" };
            case (([_assault getOrDefault ["firstArrive", -1], -1] call _fnc_num) < 0): { "approaching" };
            default { "forming" };
        };
    };
    private _roleCount = createHashMapFromArray [["sbf", 0], ["assault", 0], ["reserve", 0]];
    {
        private _k = switch (_y) do {
            case "SBF": { "sbf" };
            case "ASSAULT": { "assault" };
            // (armour behind a squad, AIC_fnc_closeSupport)
            case "SUPPORT": { "assault" };
            case "RESERVE": { "reserve" };
            default { "" };
        };
        if (_k != "") then { _roleCount set [_k, (_roleCount get _k) + 1]; };
    } forEach _roles;
    private _reserveState = switch (true) do {
        case (([_assault getOrDefault ["reserveCommitted", -1], -1] call _fnc_num) >= 0): { "committed" };
        case ((_roleCount get "reserve") > 0): { "held" };
        default { "none" };
    };
    private _aUrban = (_assault getOrDefault ["urban", false]) isEqualTo true
        || { (_obj getOrDefault ["urban", false]) isEqualTo true };
    private _aAa = 0;
    {
        if (((_x get "pos") distance2D _pos) <= (_radius + AIC_OBJ_THREAT_RANGE)) then {
            _aAa = _aAa max ([_x getOrDefault ["aaLevel", 0], 0] call _fnc_num);
        };
    } forEach _threats;
    private _defenders = ([_pos, _radius + AIC_OBJ_THREAT_RANGE] call _fnc_threatAt) max ([_obj getOrDefault ["estPower", 0], 0] call _fnc_num);
    _assaultOut = createHashMapFromArray [
        ["obj", _id],
        ["state", _state],
        ["age", round (_now - _since)],
        ["in_stage", round (_now - _stageSince)],
        ["attackers", round _power],
        ["defenders", round _defenders],
        ["odds", [_power, _defenders] call _fnc_odds],
        ["lost", createHashMapFromArray [["u", _lostU], ["g", _lostG]]],
        ["riding", _riding],
        ["night_hold", _nightHold],
        ["staging_reason", _reason],
        ["roles", _roleCount],
        ["reserve", _reserveState],
        ["urban", _aUrban],
        ["aa", _aAa]
    ];
    if (_state isEqualTo "STAGE") then { _assaultOut set ["in_place", round (100 * ([_assault getOrDefault ["inPlace", 0], 0] call _fnc_num))]; };
} forEach _assaults;

// ------------------------------------------------------------------ reserve at the bases
private _reserve = 0;
if (count _garrisons > 0) then {
    {
        private _entry = _y;
        if !(_entry isEqualType createHashMap) then { continue };
        private _objRec = [_cmd, _x] call AIC_fnc_getObjective;
        if (_x isEqualTo AIC_BASE_ID || { (_objRec getOrDefault ["isBase", false]) isEqualTo true }) then {
            _reserve = _reserve + ([_entry getOrDefault ["present", 0], 0] call _fnc_num);
        };
    } forEach _garrisons;
} else {
    {
        _x params ["_leaderPos", "_p", "_task"];
        if (_leaderPos isNotEqualTo [] && { _task in ["DEFEND", "IDLE", "PATROL"] } && { (_leaderPos distance2D _hq) < AIC_NEAR_HQ_HELI }) then {
            _reserve = _reserve + _p;
        };
    } forEach _recCache;
};

// ------------------------------------------------------------------ intel age & combined-arms threat counts
private _contacts = (_cmd getOrDefault ["knownEnemies", []]) select { _x isEqualType createHashMap };
private _newestC = -1e6;
private _oldestC = 1e9;
private _hasSeen = false;
private _caAa1 = 0;
private _caAa2 = 0;
private _caArm = 0;
private _caArty = 0;
private _caAir = 0;
{
    private _seen = [_x getOrDefault ["lastSeen", -1e6], -1e6] call _fnc_num;
    private _age = _now - _seen;
    if (_seen >= -1e5) then {
        _hasSeen = true;
        _newestC = _newestC max _seen;
        _oldestC = _oldestC min _seen;
    };
    private _aa = [_x getOrDefault ["aaLevel", 0], 0] call _fnc_num;
    if (_age <= 120 && { _aa >= 2 }) then {
        _caAa2 = _caAa2 + 1;
    } else {
        if (_age <= 120 && { _aa == 1 }) then { _caAa1 = _caAa1 + 1; };
    };
    private _cType = _x getOrDefault ["type", ""];
    if (_cType in ["ARMOR", "MECH"]) then { _caArm = _caArm + 1; };
    if (_cType isEqualTo "ARTY") then { _caArty = _caArty + 1; };
    if ((_x getOrDefault ["airborne", false]) isEqualTo true && { _age <= 45 }) then { _caAir = _caAir + 1; };
} forEach _contacts;
private _intel = createHashMapFromArray [
    ["contacts", count _contacts],
    ["newest", [round (_now - _newestC), 9999] select (!_hasSeen)],
    ["oldest", [round (_now - _oldestC), 9999] select (!_hasSeen)],
    ["types", [_contacts] call _fnc_types]
];
private _threatsCa = createHashMapFromArray [
    ["aa1", _caAa1],
    ["aa2", _caAa2],
    ["arm", _caArm],
    ["arty", _caArty],
    ["air", _caAir]
];

// ------------------------------------------------------------------ operation, store, wounded, enemy bases
private _op = _cmd getOrDefault ["operation", createHashMap];
private _operation = "none";
if (_op isEqualType createHashMap && { count _op > 0 }) then {
    private _share = [_op getOrDefault ["lossShare", 0], 0] call _fnc_num;
    // (the share at which it is called off: AIC_fnc_operationCycle)
    private _limit = linearConversion [0, 1, [[_cmd, "aggression"] call AIC_fnc_getSetting, 0.5] call _fnc_num, AIC_OP_LOSS_LOW, AIC_OP_LOSS_HIGH, true];
    _operation = createHashMapFromArray [
        ["main", _op getOrDefault ["main", ""]],
        ["supports", (_op getOrDefault ["supports", []]) select [0, 4]],
        ["min", round ((_now - ([_op getOrDefault ["start", _now], _now] call _fnc_num)) / 60)],
        ["losses", switch (true) do {
            case (_share <= 0): { "none" };
            case (_share < 0.6 * _limit): { "bearable" };
            default { "heavy" };
        }],
        ["reserve", ["sent", "kept"] select ((_op getOrDefault ["reserveTo", ""]) isEqualTo "")]
    ];
    private _nextId = _op getOrDefault ["next", ""];
    if (_nextId isNotEqualTo "") then { _operation set ["next", _nextId]; };
} else {
    if (([_cmd getOrDefault ["operationPause", -1], -1] call _fnc_num) > _now) then {
        _operation = createHashMapFromArray [["pause", true], ["last", (_cmd getOrDefault ["operationEnd", []]) param [2, ""]]];
    };
};
private _supplies = "unlimited";
if (([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _main = [_cmd, _cmd getOrDefault ["mainBase", AIC_BASE_ID]] call AIC_fnc_getObjective;
    private _full = 1;
    // (the enemy stands in it: what lies there is his)
    if (count _main > 0 && { (_main getOrDefault ["owner", _side]) isNotEqualTo _side }) then { _full = 0; };
    if (count _main > 0 && { _full > 0 }) then {
        {
            _x params ["_what", "_cap"];
            _full = _full min (([_cmd, _main, _what, 0] call AIC_fnc_baseStock) / (_cap * AIC_STOCK_MAIN));
        } forEach [["fuel", AIC_STOCK_LOADS], ["ammo", AIC_STOCK_LOADS], ["repair", AIC_STOCK_LOADS], ["men", AIC_STOCK_MEN]];
    };
    _supplies = switch (true) do {
        case (_full >= 0.6): { "full" };
        case (_full >= 0.3): { "half" };
        case (_full >= 0.05): { "low" };
        default { "empty" };
    };
};
private _enemyBases = (([_cmd] call AIC_fnc_enemyBases) select [0, 2]) apply {
    createHashMapFromArray [["km", [_x get "pos"] call _fnc_km], ["brg", [_x get "pos"] call _fnc_brg]]
};

// ------------------------------------------------------------------ the picture
private _ownPower = [_cmd getOrDefault ["ownPower", 0], 0] call _fnc_num;
private _enemyPower = [_cmd getOrDefault ["enemyPower", 0], 0] call _fnc_num;
private _rawAggr = [_cmd, "aggression"] call AIC_fnc_getSetting;
private _aggr = (([_rawAggr, 0.5] call _fnc_num) max 0) min 1;
([_cmd] call AIC_fnc_effectiveEnemyPower) params ["_effEnemy", "_ratio"];
// pure scripted stance thresholds (fn_determineStance, without Jev pull or hysteresis)
private _baseVal = _ratio * (0.5 + _aggr);
private _baselineStance = switch (true) do {
    case (_ownPower <= 0): { "DEFENSIVE" };
    case (_baseVal > 1.5): { "OFFENSIVE" };
    case (_baseVal < 0.8): { "DEFENSIVE" };
    default { "BALANCED" };
};
private _oppTrend = "unknown";
private _tickNow = diag_tickTime;
private _prevSnap = _cmd getOrDefault ["lastEnemyPow", []];
private _writeSnap = true;
if (
    _prevSnap isEqualType []
    && { count _prevSnap >= 2 }
    && { (_prevSnap select 0) isEqualType 0 }
    && { (_prevSnap select 1) isEqualType 0 }
) then {
    private _snapAge = _tickNow - (_prevSnap select 1);
    if (_snapAge >= 0 && { _snapAge <= 300 }) then {
        private _prevPow = _prevSnap select 0;
        private _delta = _enemyPower - _prevPow;
        private _thresh = (_prevPow * 0.1) max 2;
        _oppTrend = switch (true) do {
            case (_delta >= _thresh): { "growing" };
            case (_delta <= -_thresh): { "shrinking" };
            default { "steady" };
        };
    };
    if (_snapAge >= 0 && { _snapAge < 5 }) then { _writeSnap = false; };
};
if (_writeSnap) then {
    _cmd set ["lastEnemyPow", [_enemyPower, _tickNow]];
};
private _light = sunOrMoon;
private _prev = _cmd getOrDefault ["adviceLast", createHashMap];
if !(_prev isEqualType createHashMap) then { _prev = createHashMap; };
_prev = +_prev;
_prev deleteAt "_time";
// "HH:MM", zero-padded
private _dt = dayTime;
private _dtFloor = floor _dt;
private _hours = _dtFloor mod 24;
private _minutes = ((floor ((_dt - _dtFloor) * 60)) max 0) min 59;
private _clock = format ["%1%2:%3%4", ["", "0"] select (_hours < 10), _hours, ["", "0"] select (_minutes < 10), _minutes];

private _picture = createHashMapFromArray [
    ["side", str _side],
    ["t", round (_now / 60)],
    ["stance", _cmd getOrDefault ["stance", "BALANCED"]],
    ["baseline_stance", _baselineStance],
    ["aggr", [_aggr] call _fnc_r1],
    ["own", round _ownPower],
    ["enemy", round _enemyPower],
    ["enemy_est", round _effEnemy],
    ["ratio", [_ratio] call _fnc_r1],
    ["odds", [_ratio, 1] call _fnc_odds],
    ["operation", _operation],
    ["supplies", _supplies],
    ["wounded", count (_cmd getOrDefault ["wounded", []])],
    ["opp_trend", _oppTrend],
    ["arty_ready", _artyReady],
    ["cas_ready", _casReady],
    ["cap_ready", _capReady],
    ["at", round _atTotal],
    ["threats_ca", _threatsCa],
    ["grp", _grp],
    ["grp_fmt", "[groups, avg strength %, power]"],
    ["lost10m", _lost],
    ["objs", _objs],
    ["threats", _threatList],
    ["assault", _assaultOut],
    ["assault_id", _assaultId],
    ["reserve", round _reserve],
    ["qrf", createHashMapFromArray [["n", _qrfN], ["out", _qrfOut]]],
    ["morale", [
        "none",
        createHashMapFromArray [
            ["avg", round (100 * _moraleSum / (_moraleN max 1))],
            ["broken", _brokenN],
            ["shaky", _shakyN]
        ]
    ] select _useMorale],
    ["scouts", createHashMapFromArray [["out", _scoutsOut], ["ordered", _scoutsOrdered]]],
    ["transit", _transit],
    ["clock", _clock],
    ["light", round (_light * 100)],
    ["night", _light < AIC_NIGHT_SUN],
    ["fog", round (fog * 100)],
    ["rain", round (rain * 100)],
    ["intel", _intel],
    ["prev_advice", _prev]
];
if (_enemyBases isNotEqualTo []) then { _picture set ["enemy_bases", _enemyBases]; };
_picture
