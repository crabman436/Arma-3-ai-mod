// F03 & F04: shared garrison surplus reservation in transport selection and
// attack feasibility / rollback
private _id = "F03_F04";

// ---------------------------------------------------------------- F03: transport shared surplus
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false],
    ["useQRF", false], ["useRecon", false], ["jevEnabled", false], ["transportSearchRadius", 4000]
]] call AIC_T_cmd;
private _homePos = [0, 0] call AIC_T_at;
private _tgtPos = [0, 2500] call AIC_T_at;
private _homeObj = [_c, _homePos, "HomeTown", 250, 1, "MARKER"] call AIC_fnc_addObjective;
_homeObj set ["owner", west];
private _tgtObj = [_c, _tgtPos, "EnemyTown", 250, 1, "MARKER"] call AIC_fnc_addObjective;
_tgtObj set ["owner", east];

private _guard = [west, _homePos, 8] call AIC_T_squad;
private _v1 = (["B_MRAP_01_hmg_F", _homePos vectorAdd [25, 0, 0]] call AIC_T_veh) select 1;
private _v2 = (["B_MRAP_01_hmg_F", _homePos vectorAdd [-25, 0, 0]] call AIC_T_veh) select 1;
private _c1 = [west, _homePos vectorAdd [0, 60, 0], 2] call AIC_T_squad;
private _c2 = [west, _homePos vectorAdd [0, 75, 0], 2] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;

private _gd = _c get "groupData";
private _hid = _homeObj get "id";
{
    private _rec = _gd get (hashValue _x);
    _rec set ["home", _hid];
    _rec set ["task", "DEFEND"];
    _rec set ["taskPos", _homePos];
    _rec set ["objective", _hid];
} forEach [_guard, _v1, _v2];

private _p1 = (_gd get (hashValue _v1)) get "power";
private _p2 = (_gd get (hashValue _v2)) get "power";
private _gPow = (_gd get (hashValue _guard)) get "power";
_homeObj set ["garrison", _gPow + ((_p1 max _p2) * 0.5)];

private _gs = [_c] call AIC_fnc_garrisonStatus;
private _surplus = (_gs get _hid) get "surplus";
[_id, _surplus >= (_p1 min _p2) && { _surplus < (_p1 + _p2) }, format ["F03 setup: home surplus %1 allows 1 vehicle (%2, %3), not both", _surplus, _p1, _p2]] call AIC_T_check;

private _tg1 = [_c, _c1, _tgtPos] call AIC_fnc_findTransport;
[_id, _tg1 in [_v1, _v2], format ["F03: first ride picks an armed garrison vehicle (%1)", groupId _tg1]] call AIC_T_check;
private _ordered = [_c, _tg1, _c1, _tgtPos, "ATTACK", _tgtPos, _tgtObj get "id"] call AIC_fnc_orderTransport;
[_id, _ordered, "F03: first transport order succeeds and reserves surplus"] call AIC_T_check;

private _tg2 = [_c, _c2, _tgtPos] call AIC_fnc_findTransport;
[_id, isNull _tg2, format ["F03: second ride sees exhausted shared surplus and gets none (got %1)", groupId _tg2]] call AIC_T_check;
private _other = [_v1, _v2] select (_tg1 isEqualTo _v1);
[_id, !([_c, _other] call AIC_fnc_canLeaveGarrison), "F03: second vehicle cannot bypass shared garrison reservation"] call AIC_T_check;

// ---------------------------------------------------------------- F04: attack feasibility on shared surplus
call AIC_T_cleanup;

private _c2w = [west, [
    ["manageGarrisons", true], ["useRecon", false], ["jevEnabled", false],
    ["reserveRatio", 0], ["aggression", 0.9], ["garrisonPerPriority", 8]
]] call AIC_T_cmd;
private _hPos = [0, 0] call AIC_T_at;
private _hObj = [_c2w, _hPos, "Home", 250, 1, "MARKER"] call AIC_fnc_addObjective;
_hObj set ["owner", west];
_hObj set ["garrison", 16];

private _bigPos = [0, 1500] call AIC_T_at;
private _bigObj = [_c2w, _bigPos, "BigObj", 250, 3, "MARKER"] call AIC_fnc_addObjective;
_bigObj set ["owner", east];
_bigObj set ["estPower", 8];
_bigObj set ["estTime", time];
_bigObj set ["urban", true];

private _smallPos = [1500, 0] call AIC_T_at;
private _smallObj = [_c2w, _smallPos, "SmallObj", 250, 1, "MARKER"] call AIC_fnc_addObjective;
_smallObj set ["owner", sideUnknown];
_smallObj set ["urban", true];

private _s1 = [west, _hPos vectorAdd [-20, 0, 0], 8] call AIC_T_squad;
private _s2 = [west, _hPos vectorAdd [0, 0, 0], 8] call AIC_T_squad;
private _s3 = [west, _hPos vectorAdd [20, 0, 0], 8] call AIC_T_squad;
sleep 0.5;
[_c2w] call AIC_fnc_registerGroups;
[_c2w] call AIC_fnc_updateGroups;

private _gd2 = _c2w get "groupData";
private _hId2 = _hObj get "id";
{
    private _rec = _gd2 get (hashValue _x);
    _rec set ["home", _hId2];
    _rec set ["task", "DEFEND"];
    _rec set ["taskPos", _hPos];
    _rec set ["objective", _hId2];
} forEach [_s1, _s2, _s3];

private _gs2 = [_c2w] call AIC_fnc_garrisonStatus;
[_id, ((_gs2 get _hId2) get "surplus") == 8, format ["F04 setup: home surplus %1 (24 present, 16 desired)", (_gs2 get _hId2) get "surplus"]] call AIC_T_check;

[_c2w] call AIC_fnc_scoreObjectives;
private _plan = [_c2w] call AIC_fnc_allocateForces;

private _bigAtk = { (_x get "task") == "ATTACK" && { (_x get "objective") == (_bigObj get "id") } } count _plan;
private _smallAtk = { (_x get "task") == "ATTACK" && { (_x get "objective") == (_smallObj get "id") } } count _plan;
private _rel = ((_c2w get "garrisons") get _hId2) getOrDefault ["released", createHashMap];
private _relSum = 0;
{ _relSum = _relSum + _y; } forEach _rel;

[_id, _bigAtk == 0, format ["F04: infeasible big attack not launched from shared surplus (%1 groups)", _bigAtk]] call AIC_T_check;
[_id, _smallAtk == 1, format ["F04: feasible smaller attack still gets the 1 surplus squad (%1 groups)", _smallAtk]] call AIC_T_check;
[_id, _relSum <= 8, format ["F04: total released garrison power %1 stays within surplus 8", _relSum]] call AIC_T_check;

// Direct pure checks on AIC_fnc_checkAttackFeasibility (shared surplus + no mutation)
private _fRelMap = createHashMapFromArray [["prev", 2]];
private _fGarrisons = createHashMapFromArray [
    ["home_1", createHashMapFromArray [["surplus", 6], ["released", _fRelMap]]]
];
private _fRelPow = createHashMap;
private _fCands = [
    createHashMapFromArray [["power", 5], ["rawPower", 5], ["type", "INF"], ["hv", "cand_a"], ["home", "home_1"], ["garrisoned", true], ["qrfBase", ""], ["outpost", []]],
    createHashMapFromArray [["power", 5], ["rawPower", 5], ["type", "INF"], ["hv", "cand_b"], ["home", "home_1"], ["garrisoned", true], ["qrfBase", ""], ["outpost", []]]
];
private _fTgt10 = createHashMapFromArray [["task", "ATTACK"], ["urban", false], ["required", 10], ["requiredBase", 6], ["committed", 0], ["id", "tgt_1"], ["kind", "OBJ"]];
private _fTgt5 = createHashMapFromArray [["task", "ATTACK"], ["urban", false], ["required", 5], ["requiredBase", 5], ["committed", 0], ["id", "tgt_1"], ["kind", "OBJ"]];

private _fOk10 = [_fTgt10, _fCands, false, _fGarrisons, _fRelPow, true, ""] call AIC_fnc_checkAttackFeasibility;
private _fOk5 = [_fTgt5, _fCands, false, _fGarrisons, _fRelPow, true, ""] call AIC_fnc_checkAttackFeasibility;
private _fOkHold = [_fTgt10, _fCands, true, _fGarrisons, _fRelPow, true, ""] call AIC_fnc_checkAttackFeasibility;
_fRelPow set ["home_1", 2];
private _fOk5AfterRel = [_fTgt5, _fCands, false, _fGarrisons, _fRelPow, true, ""] call AIC_fnc_checkAttackFeasibility;

[_id, !_fOk10 && { _fOk5 } && { _fOkHold } && { !_fOk5AfterRel },
    format ["F04 checkAttackFeasibility: shared surplus not double-counted (req10=%1 req5=%2 hold=%3 afterRel2=%4)", _fOk10, _fOk5, _fOkHold, _fOk5AfterRel]] call AIC_T_check;
[_id, (keys _fRelMap) isEqualTo ["prev"]
    && { (_fRelMap getOrDefault ["prev", -1]) == 2 }
    && { ((_fGarrisons get "home_1") getOrDefault ["surplus", -1]) == 6 }
    && { (_fRelPow getOrDefault ["home_1", -1]) == 2 },
    "F04 checkAttackFeasibility: does not mutate garrisons[released], surplus, or releasedPower"] call AIC_T_check;

// Wave 8 density sorting (eff / raw) packs higher-efficiency INF over lower-density ARMOR
private _dGarrisons = createHashMapFromArray [
    ["home_1", createHashMapFromArray [["surplus", 10], ["released", createHashMap]]]
];
private _dCands = [
    createHashMapFromArray [["power", 10], ["rawPower", 10], ["type", "ARMOR"], ["hv", "arm_1"], ["home", "home_1"], ["garrisoned", true], ["qrfBase", ""], ["outpost", []]],
    createHashMapFromArray [["power", 5], ["rawPower", 5], ["type", "INF"], ["hv", "inf_1"], ["home", "home_1"], ["garrisoned", true], ["qrfBase", ""], ["outpost", []]],
    createHashMapFromArray [["power", 5], ["rawPower", 5], ["type", "INF"], ["hv", "inf_2"], ["home", "home_1"], ["garrisoned", true], ["qrfBase", ""], ["outpost", []]]
];
private _dTgt = createHashMapFromArray [["task", "ATTACK"], ["urban", true], ["required", 12], ["requiredBase", 12], ["committed", 0], ["id", "tgt_d"], ["kind", "OBJ"]];
private _dSuit = { params ["_type"]; if (_type == "INF") then { 1.3 } else { 0.8 } };
private _dOk = [_dTgt, _dCands, false, _dGarrisons, createHashMap, true, "", _dSuit] call AIC_fnc_checkAttackFeasibility;
[_id, _dOk, format ["F04 checkAttackFeasibility: sorts by eff/raw density (INF 13.0 >= 12 beats ARMOR 8.0: %1)", _dOk]] call AIC_T_check;
