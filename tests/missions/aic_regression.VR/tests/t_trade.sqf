// squads sent into a large town do not walk past each other: 14 squads that
// stand all over a town get the order to hold it (the town is made up: 25 blocks
// of 130 m, there is no house on this map). The blocks go out in the order in
// which the squads ask, so many get one at the far end; before anybody has
// walked they trade them (AIC_fnc_tradeBlocks), until no two squads would save
// way by it. The blocks held stay the same. A squad in contact, or one whose men
// already have their positions, keeps its block.
private _id = "TRADE";
private _pos = [0, 1500] call AIC_T_at;
_pos = [_pos select 0, _pos select 1, 0];

private _c = [west, [["cacheDistance", 0], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _town = [_c, _pos, "Town", 400, 3, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _blocks = [];
for "_i" from 0 to 24 do {
    private _k = (_i * 7) % 25;
    private _p = [(_pos select 0) + 130 * ((_k % 5) - 2), (_pos select 1) + 130 * ((floor (_k / 5)) - 2), 0];
    _blocks pushBack [format ["t_%1", _k], _p, _pos distance2D _p, _pos getDir _p, []];
};
([_town] call AIC_fnc_garrisonLayout) set ["blocks", _blocks];
private _squads = [];
for "_i" from 0 to 13 do {
    _squads pushBack ([west, _pos getPos [90 + 20 * _i, _i * 137.5], 2] call AIC_T_squad);
};
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "DEFEND", _town get "pos", _town get "id", true] call AIC_fnc_issueOrder; } forEach _squads;
private _recs = _squads apply { _gd get hashValue _x };

private _fnc_blocks = { _recs apply { _x getOrDefault ["defendBlock", ""] } };
private _fnc_walk = {
    private _sum = 0;
    { _sum = _sum + ((leader _x) distance2D ((_recs select _forEachIndex) get "defendPost")); } forEach _squads;
    _sum / count _squads
};
private _old = call _fnc_blocks;
private _before = call _fnc_walk;
[_id, !("" in _old) && { count (_old arrayIntersect _old) == count _squads }, format ["%1 squads on %2 blocks, %3 m to walk on average", count _squads, count (_old arrayIntersect _old), round _before]] call AIC_T_check;

// --- switched off: first come, first served
(_c get "settings") set ["tradeBlocks", false];
private _n = [_c] call AIC_fnc_tradeBlocks;
[_id, _n == 0 && { (call _fnc_blocks) isEqualTo _old }, format ["setting off: %1 squads trade", _n]] call AIC_T_check;
(_c get "settings") set ["tradeBlocks", true];

// --- they trade
private _t = diag_tickTime;
isNil { _n = [_c] call AIC_fnc_tradeBlocks; };
private _ms = (diag_tickTime - _t) * 1000;
private _new = call _fnc_blocks;
private _after = call _fnc_walk;
[_id, _n >= 2 && { _after < 0.8 * _before }, format ["%1 squads get another block: %2 m to walk on average instead of %3 (%4 ms)", _n, round _after, round _before, round _ms]] call AIC_T_check;
private _a = +_old; private _b = +_new;
_a sort true; _b sort true;
[_id, _a isEqualTo _b, "the same blocks are held as before"] call AIC_T_check;
private _worst = -1e6;
{
    private _i = _forEachIndex;
    private _li = leader _x;
    private _pi = (_recs select _i) get "defendPost";
    {
        if (_forEachIndex > _i) then {
            private _pj = (_recs select _forEachIndex) get "defendPost";
            _worst = _worst max ((_li distance2D _pi) + ((leader _x) distance2D _pj) - (_li distance2D _pj) - ((leader _x) distance2D _pi));
        };
    } forEach _squads;
} forEach _squads;
[_id, _worst < 60, format ["no two squads would save more than %1 m by another trade", round _worst]] call AIC_T_check;
private _wrong = 0;
{ if ((waypointPosition [_x, currentWaypoint _x]) distance2D ((_recs select _forEachIndex) get "defendPost") > 30) then { _wrong = _wrong + 1; }; } forEach _squads;
[_id, _wrong == 0, format ["%1 squads have a waypoint that does not lead to their block", _wrong]] call AIC_T_check;
_n = [_c] call AIC_fnc_tradeBlocks;
[_id, _n == 0, format ["once more: %1 squads trade", _n]] call AIC_T_check;

// --- two squads with the way to each other's block: the ones farthest apart
private _pair = [0, 1];
private _far = -1;
{
    private _i = _forEachIndex;
    { if (_forEachIndex > _i) then {
        private _d = ((_recs select _i) get "defendPost") distance2D ((_recs select _forEachIndex) get "defendPost");
        if (_d > _far) then { _far = _d; _pair = [_i, _forEachIndex]; };
    }; } forEach _squads;
} forEach _squads;
_pair params ["_p", "_q"];
private _rp = _recs select _p;
private _rq = _recs select _q;
private _bp = _rp get "defendBlock";
private _bq = _rq get "defendBlock";
_rp set ["takeBlock", _bq];
_rq set ["takeBlock", _bp];
{ [_c, _squads select _x, "DEFEND", _town get "pos", _town get "id", true] call AIC_fnc_issueOrder; } forEach _pair;
[_id, (_rp get "defendBlock") isEqualTo _bq && { (_rq get "defendBlock") isEqualTo _bp }, format ["two squads sent %1 m to each other's block", round _far]] call AIC_T_check;
_rp set ["lastEngaged", time];
[_c] call AIC_fnc_tradeBlocks;
[_id, (_rp get "defendBlock") isEqualTo _bq, "a squad in contact keeps its block"] call AIC_T_check;
_rp set ["lastEngaged", -1e6];
_rp set ["garrisonToken", (_squads select _p) getVariable ["AIC_orderToken", 0]];
[_c] call AIC_fnc_tradeBlocks;
[_id, (_rp get "defendBlock") isEqualTo _bq, "a squad whose men have their positions keeps its block"] call AIC_T_check;
_rp set ["garrisonToken", -1];
_n = [_c] call AIC_fnc_tradeBlocks;
[_id, _n > 0 && { (_rp get "defendBlock") isNotEqualTo _bq }, format ["free to trade again: %1 squads do", _n]] call AIC_T_check;

// --- one order a call: the same squads on the same blocks as in one go (all in one frame: nobody walks meanwhile)
private _fnc_again = { // the blocks as they were handed out first
    { (_recs select _forEachIndex) set ["takeBlock", _old select _forEachIndex]; [_c, _x, "DEFEND", _town get "pos", _town get "id", true] call AIC_fnc_issueOrder; } forEach _squads;
};
private _whole = [];
private _cut = [];
private _pieces = 0;
private _state = [];
private _sum = 0;
isNil {
    call _fnc_again;
    _n = [_c] call AIC_fnc_tradeBlocks;
    _whole = call _fnc_blocks;
    call _fnc_again;
    while { _pieces < 100 } do {
        _pieces = _pieces + 1;
        _sum = _sum + ([_c, 0.001, _state] call AIC_fnc_tradeBlocks); // (a time long past: stop as soon as you can)
        if (_state isEqualTo []) then { break };
    };
    _cut = call _fnc_blocks;
};
[_id, _n > 1 && { _pieces == _n } && { _sum == _n } && { _cut isEqualTo _whole }, format ["in %1 pieces %2 squads get another block, in one go %3, the same ones", _pieces, _sum, _n]] call AIC_T_check;

// --- a squad with another order before its turn comes is left alone
private _busy = grpNull;
isNil {
    call _fnc_again;
    [_c, 0.001, _state] call AIC_fnc_tradeBlocks;
    if (_state isNotEqualTo []) then {
        _busy = (_state select -1) select 0;
        [_c, _busy, "RETREAT", _pos getPos [900, 0], "", true] call AIC_fnc_issueOrder;
        [_c, 0, _state] call AIC_fnc_tradeBlocks;
    };
};
[_id, !isNull _busy && { _state isEqualTo [] } && { ((_gd get hashValue _busy) get "task") isEqualTo "RETREAT" }, "a squad that got another order meanwhile keeps it"] call AIC_T_check;
call AIC_T_cleanup;
