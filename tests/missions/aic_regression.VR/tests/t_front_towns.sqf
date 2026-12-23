// which town an operation goes for (AIC_fnc_operationCycle, setting "frontTownsFirst"): the towns in
// front come before one behind them, also when a squad is on its way to that one already or it scores
// better; not when its assault has met the enemy, nor a lost base. The places lie as in the long battle:
// the base, the town that falls first, two towns the enemy holds and one behind them nobody has seen
private _id = "FRONTTOWNS";
private _c = [west, [
    ["manageGarrisons", false], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false], ["useRecon", false],
    ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false]
]] call AIC_T_cmd;
private _places = [["FtBase", [1450, 650], west], ["FtFirst", [1000, 2700], east], ["FtLeft", [-50, -960], east], ["FtRight", [-720, -270], east], ["FtBehind", [-500, -1660], sideUnknown]] apply {
    _x params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 300, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
_places params ["_base", "_first", "_left", "_right", "_behind"];
_base set ["isBase", true];
(_places apply { _x get "id" }) params ["", "_fid", "_lid", "_rid", "_bid"];
private _squad = [west, (_base get "pos") getPos [50, 0], 8] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _set = _c get "settings";

// a new operation with these scores and assaults: [scores of the last three, [[place, state], ...]] -> [main, supports]
private _fnc_new = {
    params ["_scores", ["_under", []]];
    { _x set ["score", _scores select _forEachIndex]; _x set ["walkIn", false] } forEach [_left, _right, _behind];
    private _a = createHashMap;
    { _a set [_x select 0, createHashMapFromArray [["id", _x select 0], ["key", _x select 0], ["state", _x select 1], ["contactTime", _x param [2, -1]]]] } forEach _under;
    _c set ["assaults", _a];
    _c set ["operation", createHashMap];
    _c deleteAt "operationPause";
    _c set ["stance", "OFFENSIVE"];
    [_c] call AIC_fnc_operationCycle;
    private _op = _c get "operation";
    [_op getOrDefault ["main", ""], _op getOrDefault ["supports", []]]
};
_first set ["owner", west];

private _got = [[10, 9, 12]] call _fnc_new;
[_id, _got isEqualTo [_lid, [_rid, _bid]], format ["the town behind the others comes last, although it scores best (%1)", _got]] call AIC_T_check;
_got = [[10, 9, 12], [[_bid, "STAGE"]]] call _fnc_new;
[_id, _got isEqualTo [_lid, [_rid, _bid]], format ["also with a squad on its way there (%1)", _got]] call AIC_T_check;
_got = [[10, 9, 12], [[_bid, "GO"]]] call _fnc_new;
[_id, (_got select 0) isEqualTo _lid, format ["also when that squad goes in and has not met anybody (%1)", _got]] call AIC_T_check;
_got = [[10, 9, 12], [[_bid, "GO", time]]] call _fnc_new;
[_id, (_got select 0) isEqualTo _bid, format ["not when the assault on it has met the enemy (%1)", _got]] call AIC_T_check;
_got = [[10, 9, 5], [[_rid, "STAGE"]]] call _fnc_new;
[_id, (_got select 0) isEqualTo _rid, format ["of the two in front the one with an attack under way is first (%1)", _got]] call AIC_T_check;
_behind set ["source", "BASE"];
_behind set ["owner", east];
_got = [[10, 9, 12]] call _fnc_new;
[_id, (_got select 0) isEqualTo _bid, format ["a lost base is not put off (%1)", _got]] call AIC_T_check;
_behind set ["source", "MARKER"];
_behind set ["owner", sideUnknown];
_left set ["owner", west];
_got = [[10, 9, 12]] call _fnc_new;
[_id, (_got select 0) isEqualTo _bid, format ["with the town in front taken it is an aim like any other (%1)", _got]] call AIC_T_check;
_left set ["owner", east];
_set set ["frontTownsFirst", false];
_got = [[10, 9, 5], [[_bid, "STAGE"]]] call _fnc_new;
[_id, (_got select 0) isEqualTo _bid, format ["setting off: the attack under way is the main one (%1)", _got]] call AIC_T_check;
_set set ["frontTownsFirst", true];

// --- the next aim, while the first town falls (as in the battle where it went wrong) -------------
_first set ["owner", east];
_first set ["score", 30];
{ _x set ["score", [10, 9, 12] select _forEachIndex] } forEach [_left, _right, _behind];
{ _x setPosATL ((_first get "pos") getPos [10 * _forEachIndex, 90]) } forEach units _squad;
_c set ["assaults", createHashMapFromArray [
    [_fid, createHashMapFromArray [["id", _fid], ["key", _fid], ["state", "GO"], ["goTime", time], ["contactTime", time], ["blocks", [1, 2]], ["cleared", [1]]]],
    [_bid, createHashMapFromArray [["id", _bid], ["key", _bid], ["state", "STAGE"]]]
]];
_c set ["operation", createHashMapFromArray [
    ["n", 1], ["main", _fid], ["supports", []], ["place", _base get "id"], ["start", time - 300], ["men", createHashMapFromArray [[_fid, units _squad]]],
    ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
[_c] call AIC_fnc_operationCycle;
private _next = (_c get "operation") getOrDefault ["next", ""];
[_id, _next isEqualTo _lid, format ["while the first town falls a town in front is chosen as the next one ('%1')", _next]] call AIC_T_check;

// --- the attack on it is a supporting one: a next aim is chosen all the same, and it does not become
// the main attack when the first town falls
private _op = _c get "operation";
_op deleteAt "next";
_op set ["supports", [_bid]];
[_c] call AIC_fnc_operationCycle;
_next = (_c get "operation") getOrDefault ["next", ""];
[_id, _next isEqualTo _lid, format ["also with the attack on the town behind as a supporting one ('%1')", _next]] call AIC_T_check;
_first set ["owner", west];
[_c] call AIC_fnc_operationCycle;
_op = _c get "operation";
[_id, (_op getOrDefault ["main", ""]) isEqualTo _lid && { (_op getOrDefault ["n", 0]) != 1 }, format ["the first town is ours: the next operation goes for the town in front ('%1')", _op getOrDefault ["main", ""]]] call AIC_T_check;
