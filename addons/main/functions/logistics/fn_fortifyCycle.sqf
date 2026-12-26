/*
    Function: AIC_fnc_fortifyCycle

    Description:
        Digs in at the places a commander holds (server, setting
        "fortifyObjectives"; at most every AIC_FORT_INTERVAL s).

        Fortifying. An objective is worked on while the side holds it
        (record "owner"; "fortHeldSince" = when it was taken, kept here) for
        at least AIC_FORT_HOLD s, no known enemy contact or threat cluster is
        within its radius + AIC_FORT_SAFE m, and a group of the side with
        living men is inside its radius (somebody to do the work). With setting
        "takeOver" an enemy counts only within the radius + AIC_FORT_NEAR m and if
        he was seen in the last AIC_FORT_FRESH s (a contact is remembered for
        five minutes), and nothing is built while a squad there is shot
        at (AIC_FORT_CALM s). Bases and
        airfields go first, then by priority. Its plan (AIC_fnc_fortifyPlan,
        record "fort": "side", "kind", "items", "next", "objects", "service",
        "done", "netPending") is
        made once per owner and built AIC_FORT_PER_CYCLE items per cycle in
        all, so a place is dug in over a few minutes, until
        "fortifyMaxObjects" of the objects it built still stand (destroyed
        ones free the budget) or the place has its share (objective key
        "fortShare", AIC_fnc_fortShares).
        A place whose share was 0 at the start is dug in when it comes to
        matter: an enemy holds a place within AIC_FRONT_RANGE m of it and has
        none of ours nearer, or a group is ordered to defend it and nobody was
        AIC_FORT_HOLD s after the start (objective key "fortManned"). One such
        place at a time ("fortLate"), those at the front first, with what a
        place of its kind gets (AIC_READY_PIECES) or what is left.
        Nothing is put where somebody stands
        or a vehicle drives past, nor on a parking place given to a vehicle:
        that item goes to the end of the plan, and after AIC_FORT_TRIES cycles
        with nothing else left to do it is dropped. An item that would stand
        in something is not put up at all (AIC_fnc_hullRoom): a gun or a
        container in anything solid, such as a house, a rock or the sandbags
        of the plan of a place next to it, and sandbags, a tower or a barrier
        in a gun or a container. The engine would throw it. What a player could see
        appear (AIC_fnc_unseen) waits too, for AIC_FORT_UNSEEN s from the first
        pass at the place (record "fort" key "since"); after that no player
        may be within AIC_FORT_SIGHT m of it, however long he stays (and a
        "fortLate" place keeps its turn meanwhile). A place the side loses has its plan dropped;
        retaken, it is planned again and what still stands is reused. Before an item is made, what stands there is
        reused: a static weapon of any class within 3 m or an object of the
        same class within 1.2 m counts as built. An empty static weapon another side's
        commander put there (object variable "AIC_fortSide") is replaced by
        the own one. Props (sandbags, barriers, tower, camo net, service
        point) are aligned to the ground; every object made carries
        "AIC_fortSide". The camo net waits until the base's vehicle park is
        laid out (AIC_fnc_parkSlot) and goes over its middle; until then
        the place counts as done ("netPending") and the net is added later.

        At the start of the commander (second parameter true, called again and
        again by AIC_fnc_readyStart): only places with "readyUntil" in the
        future, without the wait, AIC_READY_STEP objects a call. What a player
        could see being put there (AIC_fnc_unseen) goes to the end of the plan
        and waits (record "fort" key "look": how far the plan has been looked
        through); the gunner is put into the gun if nobody sees him go.

        Manning. With setting "garrisonManStatics" a new static weapon gets
        a gunner at once (AIC_fnc_manGun).

        Service points. A vehicle of the side standing (speed < 1) within
        AIC_FORT_SERVICE_RADIUS m of a built service point, on the ground
        (also an abandoned one, nobody aboard), is refuelled,
        rearmed and repaired by 0.25 per cycle, for what that point has
        (fuel, ammunition, repair item). At a base it comes out of the store
        (AIC_fnc_baseStock, setting "limitedSupplies"): a quarter of a filling
        for a whole tank, a whole repair or a rearmed vehicle, as in
        AIC_fnc_resupplyCycle; what the store does not have is not given, and
        nobody is sent to the point for it (key "serviceHas"). The game's own
        filling of what stands there is taken out: from a tank it would refuel
        whoever is next to it, without end.
        Ammunition from a store only for a vehicle that is short of it
        (AIC_fnc_vehicleNeeds with top up: less than nine tenths left, or less
        than AIC_SUPPLY_AMMO_LOW within AIC_TOPUP_PAUSE s of the last time), so
        one that keeps firing beside the point does not empty it.

        Parks. A vehicle of the side standing on a place of its base's park
        (within 4 m, nobody on foot within 6 m, its crew aboard, no player within
        AIC_FORT_PLAYER_NEAR m) is turned to the park's facing (record
        "parkDir", AIC_fnc_parkSlot), so the rows look parked, not dumped.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) what he holds from the start, default false

    Returns:
        NUMBER - objects made this cycle

    Example:
        [_cmd] call AIC_fnc_fortifyCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_start", false, [false]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
if !(([_cmd, "fortifyObjectives"] call AIC_fnc_getSetting) isEqualTo true) exitWith { 0 };
if (!_start && { (time - (_cmd getOrDefault ["fortifyTime", -1e6])) < AIC_FORT_INTERVAL }) exitWith { 0 };
if (!_start) then { _cmd set ["fortifyTime", time]; };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _records = (values _groupData) select { _x isEqualType createHashMap };
private _objectives = (_cmd getOrDefault ["objectives", []]) select { _x isEqualType createHashMap };
private _max = [_cmd, "fortifyMaxObjects"] call AIC_fnc_getSetting;
// what stands of what this commander built (destroyed objects free the budget)
private _count = 0;
{ _count = _count + ({ alive _x } count ((_x getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []])); } forEach ((_cmd getOrDefault ["objectives", []]) select { _x isEqualType createHashMap });
private _dangers = ((_cmd getOrDefault ["knownEnemies", []]) + (_cmd getOrDefault ["threats", []]))
    select { _x isEqualType createHashMap && { (_x getOrDefault ["pos", []]) isEqualType [] } && { count (_x get "pos") >= 2 } };
private _take = ([_cmd, "takeOver"] call AIC_fnc_getSetting) isEqualTo true;
private _safe = [AIC_FORT_SAFE, AIC_FORT_NEAR] select _take;
if (_take) then {
    // (a cluster of contacts carries "newestSeen"; without either it counts)
    _dangers = _dangers select { (time - (_x getOrDefault ["lastSeen", _x getOrDefault ["newestSeen", time]])) <= AIC_FORT_FRESH };
};
private _made = 0;
private _players = ((allPlayers - entities "HeadlessClient_F") + (missionNamespace getVariable ["AIC_watchers", []])) select { alive _x };
private _step = [AIC_FORT_PER_CYCLE, AIC_READY_STEP] select _start;

// nobody stands or drives where this is to be put, and no vehicle is to park there (`_parked`)
private _fnc_free = {
    params ["_p", "_cls"];
    private _half = [2, 5] select (_cls isEqualTo AIC_FORT_TOWER);
    (_parked findIf { (_x distance2D _p) < _half + 5 }) < 0
    && { (_p nearEntities [["CAManBase"], _half]) isEqualTo [] }
    && { ((_p nearEntities [["LandVehicle", "Air"], AIC_FORT_PASS]) findIf {
        !(_x isKindOf "StaticWeapon") && { !(_x isKindOf "Air") || { isTouchingGround _x } } && {
            (abs (speed _x)) > 3 || {
                (boundingBoxReal [_x, "Geometry"]) params ["_lo", "_hi"];
                (_x worldToModel _p) params ["_px", "_py"];
                _px > (_lo select 0) - _half && { _px < (_hi select 0) + _half }
                    && { _py > (_lo select 1) - _half } && { _py < (_hi select 1) + _half }
            }
        }
    }) < 0 }
    // (a fuel or repair container is long: 2 m from the hull of a parked vehicle it still stood in it, and the crew died)
    && { !(_cls in (AIC_FORT_FUEL + AIC_FORT_REPAIR)) || { [[AIC_FORT_LONG, AIC_FORT_LONG], _p, 0] call AIC_fnc_hullRoom } }
};

private _fnc_valid = { params ["_p"]; _p isEqualType [] && { count _p >= 2 } };

// ---------------------------------------------------------------- held since
// got nothing at the start (AIC_fnc_fortShares)
private _fnc_none = { ((_this getOrDefault ["fortShare", [0, 1]]) select 1) <= 0 };
// somebody is to defend it, or on his way there to do so
private _fnc_manned = {
    private _id = _this getOrDefault ["id", ""];
    (_records findIf {
        private _job = if ((_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") then { _x getOrDefault ["final", createHashMap] } else { _x };
        (_job getOrDefault ["objective", ""]) isEqualTo _id && { (_job getOrDefault ["task", ""]) in ["DEFEND", "REINFORCE"] }
    }) >= 0
};
{
    if ((_x getOrDefault ["owner", sideUnknown]) isEqualTo _side) then {
        if !("fortHeldSince" in _x) then { _x set ["fortHeldSince", time]; };
        // (the first orders are out by then)
        if (_x call _fnc_none && { !("fortManned" in _x) } && { (time - (_x get "fortHeldSince")) >= AIC_FORT_HOLD }) then { _x set ["fortManned", _x call _fnc_manned]; };
    } else {
        _x deleteAt "fortHeldSince";
        // lost: planned afresh (and what stands reused) once it is ours again
        _x deleteAt "fort";
        // (what it was given at the start is gone with it)
        _x deleteAt "fortShare";
        _x deleteAt "fortLate";
        _x deleteAt "fortManned";
        _x deleteAt "readyUntil";
    };
} forEach _objectives;

// ---------------------------------------------------------------- fortify
private _cands = _objectives select {
    private _o = _x;
    private _c = _o getOrDefault ["pos", []];
    private _r = _o getOrDefault ["radius", 250];
    if !(_r isEqualType 0) then { _r = 250; };
    (_o getOrDefault ["owner", sideUnknown]) isEqualTo _side
    && { [_c] call _fnc_valid }
    && { !_start || { !(_o call _fnc_none) } }
    && { if (_start) then { (_o getOrDefault ["readyUntil", -1]) > time } else { (time - (_o getOrDefault ["fortHeldSince", time])) >= AIC_FORT_HOLD } }
    && { !((_o getOrDefault ["fort", createHashMap]) getOrDefault ["done", false])
        || { ((_o get "fort") getOrDefault ["side", sideUnknown]) isNotEqualTo _side }
        // the camo net that waited for the park, now that there is one
        || { ((_o get "fort") getOrDefault ["netPending", false]) && { (_o getOrDefault ["parkSlots", []]) isNotEqualTo [] } } }
    && { (_dangers findIf { ((_x get "pos") distance2D _c) < (_r + _safe) }) < 0 }
    // (under fire nobody builds)
    && { !_take || { (_records findIf {
            (time - (_x getOrDefault ["lastHit", -1e6])) < AIC_FORT_CALM && {
                private _g = _x getOrDefault ["group", grpNull];
                !isNull _g && { ((leader _g) distance2D _c) < _r }
            }
        }) < 0 } }
    && { (_records findIf {
            private _g = _x getOrDefault ["group", grpNull];
            !isNull _g && { alive leader _g } && { ((leader _g) distance2D _c) < _r }
        }) >= 0 }
};
private _fields = call AIC_fnc_airfields;
private _fnc_major = {
    params ["_o"];
    (_o getOrDefault ["isBase", false]) isEqualTo true
        || { (_fields findIf { ((_x select 1) distance2D (_o get "pos")) < ((_o getOrDefault ["radius", 250]) + 600) }) >= 0 }
};
// those that got nothing at the start (AIC_fnc_fortShares): one of them at a time, once it matters
private _late = _cands select { !_start && { "fortLate" in _x || { _x call _fnc_none } } };
if (_late isNotEqualTo []) then {
    private _i = _late findIf { "fortLate" in _x };
    private _one = if (_i < 0) then { createHashMap } else { _late select _i };
    // (in whole nests, a gun and its three walls)
    private _left = 4 * floor ((_max - _count) / 4);
    if (_i < 0 && { _left > 0 }) then {
        private _ours = _objectives select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && { [_x getOrDefault ["pos", []]] call _fnc_valid } };
        // the places of ours he would come to first
        private _front = [];
        {
            private _p = _x select 0;
            private _far = selectMin (_ours apply { (_x get "pos") distance2D _p });
            if (_far < AIC_FRONT_RANGE) then { _front pushBack (_ours findIf { ((_x get "pos") distance2D _p) <= _far }); };
        } forEach ([_cmd, 0] call AIC_fnc_enemyPlaces);
        _front = _front apply { (_ours select _x) getOrDefault ["id", ""] };
        private _best = -1;
        {
            private _isFront = (_x getOrDefault ["id", ""]) in _front;
            // (a garrison from the start is no sign that anything has changed)
            if (!_isFront && { _x getOrDefault ["fortManned", true] || { !(_x call _fnc_manned) } }) then { continue };
            private _worth = ([0, 100] select _isFront) + ([0, 10] select ([_x] call _fnc_major)) + (_x getOrDefault ["priority", 1]);
            if (_worth > _best) then { _best = _worth; _one = _x; };
        } forEach _late;
        if (count _one > 0) then {
            private _part = _left min (AIC_READY_PIECES select (parseNumber !([_one] call _fnc_major)));
            _one set ["fortShare", [(_one get "fortShare") select 0, _part]];
            _one set ["fortLate", true];
            ["%1: '%2' got nothing at the start and is dug in now (%3 objects at most)", [_side, _one getOrDefault ["name", ""], _part]] call AIC_fnc_log;
        };
    };
    private _oneId = _one getOrDefault ["id", ""];
    _cands = _cands select {
        !("fortLate" in _x || { _x call _fnc_none }) || { count _one > 0 && { (_x getOrDefault ["id", ""]) isEqualTo _oneId } }
    };
};
// (at the start by their share's rank; later bases and airfields first, then priority; sorted as [key, index]: never a HashMap as a sort key)
private _order = [];
{
    _order pushBack [if (_start) then { -((_x getOrDefault ["fortShare", [0, 0]]) select 0) } else { ([0, 10] select ([_x] call _fnc_major)) + (_x getOrDefault ["priority", 1]) }, _forEachIndex];
} forEach _cands;
_order sort false;

{
    if (_made >= _step || { _count >= _max }) exitWith {};
    private _obj = _cands select (_x select 1);
    private _fort = _obj getOrDefault ["fort", createHashMap];
    if ((_fort getOrDefault ["side", sideUnknown]) isNotEqualTo _side) then {
        private _plan = [_cmd, _obj] call AIC_fnc_fortifyPlan;
        _fort = createHashMapFromArray [
            ["side", _side], ["items", _plan get "items"], ["next", 0], ["objects", []],
            ["service", _plan get "service"], ["kind", _plan get "kind"], ["done", false]
        ];
        _obj set ["fort", _fort];
        ["%1: fortifying '%2' (%3): %4 items planned", [_side, _obj getOrDefault ["name", ""], _plan get "kind", count (_plan get "items")]] call AIC_fnc_log;
    };
    private _items = _fort get "items";
    private _objects = _fort get "objects";
    private _share = (_obj getOrDefault ["fortShare", [0, 1e9]]) select 1;
    private _places = _obj getOrDefault ["parkPlaces", []];
    private _parked = ((keys (_obj getOrDefault ["parkClaims", createHashMap])) apply { (_places param [_x, [[]]]) select 0 }) select { _x isNotEqualTo [] };
    // (nothing appears before the eyes of a player: it waits a while for him to look or go elsewhere)
    private _long = !_start && { (time - (_fort getOrDefault ["since", time, true])) > AIC_FORT_UNSEEN };
    private _waits = false;
    private _look = 0; // how far the plan has been looked through this time
    private _fnc_hidden = {
        params ["_p", "_cls"];
        [[_p], [2, 5] select (_cls isEqualTo AIC_FORT_TOWER), _players] call AIC_fnc_unseen
            || { _long && { (_players findIf { (_x distance2D _p) < AIC_FORT_SIGHT }) < 0 } }
    };
    while { (_fort get "next") < (count _items) && { _made < _step } && { _count < _max } && { count _objects < _share } } do {
        // the next one with nobody in the way and that nobody sees comes first (the camo net is
        // no hurry: the last one)
        private _next = _fort get "next";
        private _again = _look > 0;
        private _j = _next max (if (_start) then { _fort getOrDefault ["look", 0] } else { _look });
        while {
            _j < count _items && {
                (_items select _j) params ["", "_cls", "_p"];
                if (_p isEqualTo "PARK") then { _start || { _next < (count _items) - 1 } } else {
                    !([_p, _cls] call _fnc_free) || {
                        private _seen = !([_p, _cls] call _fnc_hidden);
                        if (_seen) then { _waits = true; };
                        _seen
                    }
                }
            }
        } do { _j = _j + 1; };
        if (_start) then { _fort set ["look", _j + 1]; } else { _look = _j + 1; };
        if (_j >= count _items) exitWith {
            // (a try is a cycle that finds nothing to do, but not one in which a player looks on)
            if (_start || { _again } || { _waits }) exitWith {};
            private _tries = (_fort getOrDefault ["tries", 0]) + 1;
            _fort set ["tries", _tries];
            if (_tries < AIC_FORT_TRIES) exitWith {};
            // what stands there never leaves: done without (the camo net may still come)
            private _rest = _items select [_next, count _items];
            private _net = _rest select { (_x select 2) isEqualTo "PARK" };
            _fort set ["items", (_items select [0, _next]) + _net];
            ["%1: '%2' is dug in without %3 pieces, something stands there", [_side, _obj getOrDefault ["name", ""], (count _rest) - (count _net)]] call AIC_fnc_log;
        };
        _fort deleteAt "tries";
        if (_j > _next) then {
            private _item = _items select _j;
            _items set [_j, _items select _next];
            _items set [_next, _item];
        };
        (_items select (_fort get "next")) params ["_kind", "_cls", "_pos", "_dir", "_role"];
        // the camo net waits for the park
        if (_pos isEqualTo "PARK") then {
            private _slots = _obj getOrDefault ["parkSlots", []];
            // no park yet: the rest is done, the net goes up once there is one
            if (_slots isEqualTo []) exitWith { _pos = []; _fort set ["netPending", true]; _fort set ["done", true]; };
            _fort set ["netPending", false];
            private _sum = [0, 0, 0];
            { _sum = _sum vectorAdd _x; } forEach _slots;
            _pos = _sum vectorMultiply (1 / count _slots);
            _pos = [_pos select 0, _pos select 1, 0];
            _dir = _obj getOrDefault ["parkDir", 0];
        };
        if (_pos isEqualTo []) exitWith {};
        _fort set ["next", (_fort get "next") + 1];

        // what stands there already
        // (guns: any gun within 3 m; props: the same class right on the spot)
        // (2D: a tall object's centre stands well above the ground point)
        private _reach = [1.2, 3] select (_kind isEqualTo "STATIC");
        // (a gun that is taken away for ours is still in the world this frame: its spot needs no looking at)
        private _replaced = false;
        private _here = (nearestObjects [_pos, [[_cls], ["StaticWeapon"]] select (_kind isEqualTo "STATIC"), _reach + 4]) select { alive _x && { (_x distance2D _pos) < _reach } };
        if (_kind isEqualTo "STATIC") then {
            // an empty gun another commander dug in here is replaced by our own
            {
                private _s = _x getVariable ["AIC_fortSide", sideUnknown];
                if (_s isNotEqualTo sideUnknown && { _s isNotEqualTo _side } && { (crew _x) isEqualTo [] }) then { deleteVehicle _x; _replaced = true; };
            } forEach _here;
            _here = _here select { !isNull _x && { alive _x } && { (_x getVariable ["AIC_fortSide", _side]) isEqualTo _side || { (crew _x) isNotEqualTo [] } } };
        };
        if (_here isNotEqualTo []) then {
            if (_kind isEqualTo "STATIC") then {
                // ours (or neutral): counted as built; a manned gun of another side just blocks the spot
                private _mine = _here select { (_x getVariable ["AIC_fortSide", _side]) isEqualTo _side };
                if (_mine isNotEqualTo []) then { _objects pushBack (_mine select 0); };
            } else {
                // PROP / SERVICE / NET: adopt/reclaim existing structure so captured service points work
                private _mine = _here select { (_x getVariable ["AIC_fortSide", _side]) isEqualTo _side };
                private _adopted = if (_mine isNotEqualTo []) then { _mine select 0 } else { _here select 0 };
                if ((_adopted getVariable ["AIC_fortSide", sideUnknown]) isNotEqualTo _side) then {
                    _adopted setVariable ["AIC_fortSide", _side, true];
                };
                _objects pushBack _adopted;
            };
            continue;
        };

        private _o = objNull;
        // (in one frame: what does not fit is gone again before the engine pushes anything)
        isNil {
            _o = createVehicle [_cls, _pos, [], 0, "CAN_COLLIDE"];
            if (isNull _o) exitWith {};
            _o setDir _dir;
            _o setPosATL [_pos select 0, _pos select 1, 0];
            if (_kind isNotEqualTo "STATIC") then { _o setVectorUp (surfaceNormal _pos); };
            // (the camo net is meant to go over what stands there)
            if (_kind isNotEqualTo "NET" && { !_replaced } && { !([_o, getPosATL _o, _dir, [], ["GUNS", "SOLID"] select (_kind in ["STATIC", "SERVICE"])] call AIC_fnc_hullRoom) }) then {
                deleteVehicle _o;
                ["%1: '%2' is dug in without a %3 at %4, no room for it", [_side, _obj getOrDefault ["name", ""], _cls, mapGridPosition _pos]] call AIC_fnc_log;
            };
        };
        if (isNull _o) then { continue };
        _o setVariable ["AIC_fortSide", _side, true];
        _objects pushBack _o;
        _made = _made + 1;
        _count = _count + 1;
        if (_kind isEqualTo "STATIC") then { [_cmd, _obj, _o, _start] call AIC_fnc_manGun; };
    };
    if ((_fort get "next") >= (count (_fort get "items")) || { count _objects >= _share }) then {
        _fort set ["done", true];
        _fort set ["netPending", false];
        ["%1: '%2' is dug in (%3 objects)", [_side, _obj getOrDefault ["name", ""], count _objects]] call AIC_fnc_log;
    };
} forEach _order;
_cmd set ["fortifyCount", _count]; // (standing objects, for the debug log / missions)
if (_start) exitWith { _made };

// ---------------------------------------------------------------- service points and parks
{
    private _obj = _x;
    if ((_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side) then { continue };
    private _fort = _obj getOrDefault ["fort", createHashMap];

    // service: what stands at the point decides what it gives
    private _sp = _fort getOrDefault ["service", []];
    if ([_sp] call _fnc_valid) then {
        private _has = createHashMap;
        private _store = (_obj getOrDefault ["isBase", false]) isEqualTo true && { ([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true };
        {
            if (alive _x) then {
                private _t = typeOf _x;
                private _item = ((_fort get "items") select { (_x select 0) isEqualTo "SERVICE" && { (_x select 1) isEqualTo _t } }) param [0, []];
                if (_item isEqualTo []) then { continue };
                _has set [_item select 4, true];
                if (!_store) then { continue };
                // (as for the stacks of AIC_fnc_depotCycle: only the store gives)
                private _o = _x;
                { _x params ["_holds", "_set"]; if (_holds > 0) then { [_o, _set, 0] call AIC_fnc_do; }; } forEach [
                    [getAmmoCargo _o, "setAmmoCargo"], [getFuelCargo _o, "setFuelCargo"], [getRepairCargo _o, "setRepairCargo"]
                ];
            };
        } forEach ((_fort getOrDefault ["objects", []]) select { !isNull _x && { (_x distance2D _sp) < 20 } });
        // (AIC_fnc_supplyPoints sends vehicles that need something here: not for what the store has run out of)
        _fort set ["serviceHas", (keys _has) select { !_store || { ([_cmd, _obj, toLowerANSI _x, 0] call AIC_fnc_baseStock) >= 0.25 } }];
        if (count _has > 0) then {
            // true when it can be given: a base has it in store (a place without a store always has it)
            private _fnc_give = {
                params ["_what", "_share"];
                private _n = 0.25 * _share;
                !_store || { ([_cmd, _obj, _what, _n] call AIC_fnc_baseStock) > 0.5 * _n }
            };
            {
                private _v = _x;
                if (alive _v && { (abs (speed _v)) < 1 } && { isTouchingGround _v } && { !(_v isKindOf "StaticWeapon") }
                    && { (crew _v) isEqualTo [] || { (side (group (effectiveCommander _v))) isEqualTo _side } }) then {
                    if ("FUEL" in _has && { (fuel _v) < 1 } && { ["fuel", 0.25 min (1 - (fuel _v))] call _fnc_give }) then { [_v, "setFuel", (((fuel _v) + 0.25) min 1)] call AIC_fnc_do; };
                    if ("REPAIR" in _has && { (damage _v) > 0 } && { ["repair", 0.25 min (damage _v)] call _fnc_give }) then { _v setDamage (((damage _v) - 0.25) max 0); };
                    if ("AMMO" in _has) then {
                        if (!_store) exitWith { [_v] call AIC_fnc_rearmVehicle; };
                        // (it is noted when: AIC_TOPUP_PAUSE)
                        if ("ammo" in ([_v, true] call AIC_fnc_vehicleNeeds) && { ["ammo", 1] call _fnc_give }) then { [_v, ["ammo"]] call AIC_fnc_serviceVehicle; };
                    };
                };
            } forEach (_sp nearEntities [["LandVehicle", "Air"], AIC_FORT_SERVICE_RADIUS]);
        };
    };

    // parks: standing vehicles turned to the park's facing (one scan over the whole park)
    private _slots = _obj getOrDefault ["parkSlots", []];
    if (_slots isNotEqualTo [] && { "parkDir" in _obj }) then {
        private _pDir = _obj get "parkDir";
        private _sum = [0, 0, 0];
        { _sum = _sum vectorAdd _x; } forEach _slots;
        private _parkCtr = _sum vectorMultiply (1 / count _slots);
        private _parkCtrASL = ATLToASL _parkCtr;
        private _maxDist = 0;
        {
            private _d = _parkCtrASL distance (ATLToASL _x);
            if (_d > _maxDist) then { _maxDist = _d; };
        } forEach _slots;
        {
            private _v = _x;
            if (alive _v && { (abs (speed _v)) < 0.5 } && { isTouchingGround _v }
                && { (abs (((getDir _v) - _pDir + 540) % 360 - 180)) > 10 }
                && { (_slots findIf { (_x distance2D _v) < 4 }) >= 0 }
                // (its hull would swing over the men who sit beside it: AIC_fnc_crewWatch)
                && { (_v getVariable ["AIC_restCrew", []]) isEqualTo [] } && { ((getPosATL _v) nearEntities [["CAManBase"], 6]) isEqualTo [] }
                && { (side (group (effectiveCommander _v))) isEqualTo _side || { (crew _v) isEqualTo [] } }
                && { [_v, getPosATL _v, _pDir] call AIC_fnc_hullRoom }
                && { allPlayers isEqualTo [] || { ((allPlayers - entities "HeadlessClient_F") findIf { (_x distance _v) < AIC_FORT_PLAYER_NEAR }) < 0 } }) then {
                // (on its owner, in this order: a parked vehicle may belong to a headless client's group)
                private _vPos = getPosATL _v;
                [_v, "setDir", _pDir] call AIC_fnc_do;
                [_v, "setPosATL", _vPos] call AIC_fnc_do;
            };
        } forEach (_parkCtr nearEntities [["LandVehicle"], _maxDist + 12]);
    };
} forEach _objectives;

_made
