/*
    Function: AIC_fnc_clusterThreats

    Description:
        Groups the commander's known enemy contacts ("knownEnemies") into
        threat clusters: contacts within 500 m of each other end up in the
        same cluster (greedy, strongest contacts seed first, cluster centres
        are power-weighted and clusters whose centres come within 500 m of
        each other are merged afterwards).
        Writes "threats" - an array of threat cluster HashMaps with keys
        "pos", "power", "count", "contacts", sorted by power, strongest first.
        "armorPower" is what calls for anti-tank weapons: tanks, APCs by half,
        and gun cars with 3 each, as much as half an APC.

    Parameters:
        0: HASHMAP - commander

    Returns:
        ARRAY - the "threats" threat cluster records

    Example:
        [_cmd] call AIC_fnc_clusterThreats;
        private _biggest = (_cmd get "threats") param [0, createHashMap];
*/

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith { [] };

private _clusterRange = 500;

private _contacts = (_cmd getOrDefault ["knownEnemies", []]) select {
    if !(_x isEqualType createHashMap) then { false } else {
        private _p = _x getOrDefault ["pos", []];
        _p isEqualType [] && { count _p >= 2 }
    }
};

if (_contacts isEqualTo []) exitWith {
    _cmd set ["threats", []];
    _cmd set ["threatGridTime", -1];
    []
};

// strongest contacts first so they seed the clusters
private _order = [];
{
    private _p = _x getOrDefault ["power", 0];
    if !(_p isEqualType 0) then { _p = 0; };
    _order pushBack [_p, _forEachIndex];
} forEach _contacts;
_order sort false;

// working clusters: [centre, contacts, weightedSum, weightSum, posSum]
private _clusters = [];
{
    private _contact = _contacts select (_x select 1);
    private _cPos = _contact get "pos";
    private _p2 = [_cPos select 0, _cPos select 1, 0];
    private _rawP = _contact getOrDefault ["power", 0];
    if !(_rawP isEqualType 0) then { _rawP = 0; };
    private _w = _rawP max 0;
    private _best = -1;
    private _bestDist = _clusterRange;
    {
        private _d = ((_x select 0) distance2D _p2);
        if (_d <= _bestDist) then { _best = _forEachIndex; _bestDist = _d; };
    } forEach _clusters;

    if (_best < 0) then {
        _clusters pushBack [_p2, [_contact], _p2 vectorMultiply _w, _w, _p2];
    } else {
        private _cl = _clusters select _best;
        private _list = _cl select 1;
        _list pushBack _contact;
        private _wVec = (_cl select 2) vectorAdd (_p2 vectorMultiply _w);
        private _wSum = (_cl select 3) + _w;
        private _pVec = (_cl select 4) vectorAdd _p2;
        _cl set [2, _wVec];
        _cl set [3, _wSum];
        _cl set [4, _pVec];
        private _c = if (_wSum > 0) then { _wVec vectorMultiply (1 / _wSum) } else { _pVec vectorMultiply (1 / (count _list)) };
        _cl set [0, [_c select 0, _c select 1, 0]];
    };
} forEach _order;

// merge clusters whose centres drifted within range of each other
if (count _clusters > 1) then {
    private _i = 0;
    while { _i < (count _clusters) && { count _clusters > 1 } } do {
        private _a = _clusters select _i;
        private _aPos = _a select 0;
        private _mergedAny = false;
        private _n = count _clusters;
        private _j = 0;
        while { _j < _n } do {
            if (_j != _i && { (_aPos distance2D ((_clusters select _j) select 0)) <= _clusterRange }) exitWith {
                private _b = _clusters select _j;
                private _list = _a select 1;
                _list append (_b select 1);
                private _wVec = (_a select 2) vectorAdd (_b select 2);
                private _wSum = (_a select 3) + (_b select 3);
                private _pVec = (_a select 4) vectorAdd (_b select 4);
                _a set [2, _wVec];
                _a set [3, _wSum];
                _a set [4, _pVec];
                private _c = if (_wSum > 0) then { _wVec vectorMultiply (1 / _wSum) } else { _pVec vectorMultiply (1 / (count _list)) };
                _a set [0, [_c select 0, _c select 1, 0]];
                _clusters deleteAt _j;
                if (_j < _i) then { _i = _i - 1; };
                _mergedAny = true;
            };
            _j = _j + 1;
        };
        if (!_mergedAny) then { _i = _i + 1; };
    };
};

// build records
private _threats = [];
{
    _x params ["_centre", "_list"];
    private _power = 0;
    private _groundPower = 0;
    private _armorPower = 0;
    private _aaLevel = 0;
    private _hasArty = false;
    private _velSum = [0, 0, 0];
    private _velWeight = 0;
    private _newestSeen = -1e6;
    private _minErr = 1e6;
    {
        private _p = _x getOrDefault ["power", 0];
        if !(_p isEqualType 0) then { _p = 0; };
        _power = _power + _p;
        private _cType = _x getOrDefault ["type", ""];
        private _airborne = (_x getOrDefault ["airborne", false]) isEqualTo true;
        if (!_airborne) then { _groundPower = _groundPower + _p; };
        if (_cType isEqualTo "ARMOR") then { _armorPower = _armorPower + _p; };
        if (_cType isEqualTo "MECH") then { _armorPower = _armorPower + _p * 0.5; };
        // (riflemen do little to a gun car either)
        private _cars = _x getOrDefault ["gunCars", 0];
        if (_cars isEqualType 0 && { !(_cType in ["ARMOR", "MECH"]) }) then { _armorPower = _armorPower + _cars * 3; };
        if (_cType isEqualTo "ARTY") then { _hasArty = true; };
        private _aa = _x getOrDefault ["aaLevel", 0];
        if (_aa isEqualType 0) then { _aaLevel = _aaLevel max _aa; };
        private _cv = _x getOrDefault ["vel", []];
        if (_cv isEqualType [] && { count _cv >= 2 } && { (_cv select 0) isEqualType 0 } && { (_cv select 1) isEqualType 0 } && { _p > 0 }) then {
            _velSum = _velSum vectorAdd [(_cv select 0) * _p, (_cv select 1) * _p, 0];
            _velWeight = _velWeight + _p;
        };
        private _ls = _x getOrDefault ["lastSeen", -1e6];
        if (_ls isEqualType 0) then { _newestSeen = _newestSeen max _ls; };
        private _er = _x getOrDefault ["err", 1e6];
        if (_er isEqualType 0) then { _minErr = _minErr min _er; };
    } forEach _list;
    private _vel = if (_velWeight > 0) then { _velSum vectorMultiply (1 / _velWeight) } else { [0, 0, 0] };
    _threats pushBack createHashMapFromArray [
        ["pos", _centre],
        ["power", _power],
        ["groundPower", _groundPower],
        ["armorPower", _armorPower],
        ["aaLevel", _aaLevel],
        ["hasArty", _hasArty],
        ["vel", _vel],
        ["newestSeen", _newestSeen],
        ["minErr", _minErr],
        ["count", count _list],
        ["contacts", _list]
    ];
} forEach _clusters;

// sort descending by power
private _sortKeys = [];
{ _sortKeys pushBack [_x get "power", _forEachIndex]; } forEach _threats;
_sortKeys sort false;
_threats = _sortKeys apply { _threats select (_x select 1) };

_cmd set ["threats", _threats];
_cmd set ["threatGridTime", -1];
_cmd set ["threatRev", (_cmd getOrDefault ["threatRev", 0]) + 1];

_threats
