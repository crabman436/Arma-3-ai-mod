// F08: contact type / power from the known objects only
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F08";
private _g = [east, [-300, 0] call AIC_T_at, 8] call AIC_T_squad;
sleep 0.5;
private _u = units _g;
private _all = [_g] call AIC_fnc_groupPower;
private _two = [_g, [_u select 0, _u select 1]] call AIC_fnc_groupPower;
[_id, _all > 7.5 && { _all < 8.5 }, format ["8-man squad, no filter: %1", _all]] call AIC_T_check;
[_id, _two > 1.5 && { _two < 2.5 }, format ["2 of 8 known: %1", _two]] call AIC_T_check;
[_id, ([_g, [_u select 0]] call AIC_fnc_classifyGroup) == "INF", "1 known man -> INF"] call AIC_T_check;
[_id, ([_g, [objNull]] call AIC_fnc_groupPower) == 0, "objNull in the known list exposes nobody"] call AIC_T_check;

// an APC with crew and 4 passengers of the same group
private _vc = ["O_APC_Wheeled_02_rcws_v2_F", [-300, 100] call AIC_T_at] call AIC_T_veh;
_vc params ["_apc", "_ag"];
for "_i" from 1 to 4 do {
    private _p = _ag createUnit ["O_Soldier_F", getPosATL _apc, [], 5, "NONE"];
    _p moveInCargo _apc;
};
sleep 1;
private _inCargo = { (objectParent _x) isEqualTo _apc && { (_apc getCargoIndex _x) >= 0 } } count units _ag;
private _pAll = [_ag] call AIC_fnc_groupPower;
private _pVeh = [_ag, [_apc]] call AIC_fnc_groupPower;
[_id, _inCargo == 4, format ["setup: %1 passengers in cargo", _inCargo]] call AIC_T_check;
[_id, (_pAll - _pVeh) > 3.5 && { (_pAll - _pVeh) < 4.5 }, format ["APC seen, passengers unseen: all %1, known %2", _pAll, _pVeh]] call AIC_T_check;
[_id, ([_ag, [_apc]] call AIC_fnc_classifyGroup) == ([_ag] call AIC_fnc_classifyGroup), format ["known APC keeps the type %1", [_ag] call AIC_fnc_classifyGroup]] call AIC_T_check;

// Wave 8: effectiveEnemyPower unobserved-garrison prior when ownerTime is stale
private _mockObj = createHashMapFromArray [
    ["owner", east], ["priority", 2], ["estPower", 2],
    ["ownerTime", time], ["reconTime", -1e6], ["reconContacts", 0]
];
private _mockCmd = createHashMapFromArray [
    ["side", west], ["ownPower", 16], ["enemyPower", 0],
    ["settings", createHashMapFromArray [["garrisonPerPriority", 8]]],
    ["objectives", [_mockObj]]
];
private _effFresh = ([_mockCmd] call AIC_fnc_effectiveEnemyPower) select 0;
_mockObj set ["ownerTime", time - AIC_EST_HALF_LIFE - 60];
private _effStale = ([_mockCmd] call AIC_fnc_effectiveEnemyPower) select 0;
private _wantPrior = 2 * 8 * AIC_EST_PRIOR_SHARE;
[_id, _effFresh == 2 && { _effStale == _wantPrior },
    format ["effectiveEnemyPower prior: fresh %1 (want 2), stale %2 (want %3)", _effFresh, _effStale, _wantPrior]] call AIC_T_check;

private _staleObjs = [];
for "_oi" from 1 to 4 do {
    _staleObjs pushBack (createHashMapFromArray [
        ["owner", east], ["priority", 2], ["estPower", 0],
        ["ownerTime", time - AIC_EST_HALF_LIFE - 60], ["reconTime", -1e6], ["reconContacts", 0]
    ]);
};
private _mockCmd4 = createHashMapFromArray [
    ["side", west], ["ownPower", 16], ["enemyPower", 0],
    ["settings", createHashMapFromArray [["garrisonPerPriority", 8]]],
    ["objectives", _staleObjs]
];
private _eff4 = [_mockCmd4] call AIC_fnc_effectiveEnemyPower;
[_id, (_eff4 select 0) <= (16 * 0.85 + 0.01) && { (_eff4 select 1) >= 1.0 },
    format ["effectiveEnemyPower caps speculative priors across 4 stale objectives (est %1, ratio %2)", _eff4 select 0, _eff4 select 1]] call AIC_T_check;

private _emptyObj = createHashMapFromArray [
    ["owner", east], ["priority", 2], ["estPower", 0],
    ["ownerTime", time], ["reconTime", -1e6], ["reconContacts", 0]
];
private _mockCmdEmpty = createHashMapFromArray [
    ["side", west], ["ownPower", 16], ["enemyPower", 0],
    ["settings", createHashMapFromArray [["garrisonPerPriority", 8]]],
    ["objectives", [_emptyObj]]
];
private _effEmpty = [_mockCmdEmpty] call AIC_fnc_effectiveEnemyPower;
[_id, (_effEmpty select 0) == 0 && { (_effEmpty select 2) isEqualTo true },
    format ["effectiveEnemyPower confirmed-empty hostile obj has est 0 and hasHostileObj true (%1)", _effEmpty]] call AIC_T_check;

private _mockCmdLowAggr = createHashMapFromArray [
    ["side", west], ["ownPower", 16], ["enemyPower", 0],
    ["settings", createHashMapFromArray [["garrisonPerPriority", 8], ["aggression", 0]]],
    ["objectives", _staleObjs]
];
private _effLow = [_mockCmdLowAggr] call AIC_fnc_effectiveEnemyPower;
[_id, ((_effLow select 1) * 0.5) >= 0.9,
    format ["effectiveEnemyPower aggression=0 prior cap avoids DEFENSIVE deadlock (est %1, ratio %2)", _effLow select 0, _effLow select 1]] call AIC_T_check;

// what one man sees, end to end: gatherIntel and the CAS crew know him only
// (the rest of his group, its leader and its APC are 2.5 km away)
private _wc = [west, [["useAir", true], ["jevEnabled", false]]] call AIC_T_cmd;
private _spot = [2000, 0] call AIC_T_at;
private _obs = [west, _spot, 2] call AIC_T_squad;
(["O_APC_Wheeled_02_rcws_v2_F", _spot getPos [2500, 0]] call AIC_T_veh) params ["_hApc", "_hg"];
private _hid = [];
for "_i" from 1 to 3 do { _hid pushBack (_hg createUnit ["O_Soldier_AA_F", _spot getPos [2500, 5 * _i], [], 0, "NONE"]); };
_hid = (crew _hApc) + _hid;
private _seenMan = _hg createUnit ["O_Soldier_F", _spot getPos [150, 90], [], 0, "NONE"];
// (a revealed target further off than the view distance is forgotten by the
// engine at once: the plane is close enough)
(["B_Plane_CAS_01_dynamicLoadout_F", _spot getPos [(viewDistance * 0.4) min 1000, 180]] call AIC_T_veh) params ["_casPlane", "_pg"];
{ _x setCombatMode "BLUE"; { _x disableAI "MOVE"; _x allowDamage false; } forEach units _x; } forEach [_obs, _hg];
sleep 1;
[_wc] call AIC_fnc_registerGroups;
private _fnc_contact = {
    [_wc] call AIC_fnc_gatherIntel;
    private _l = (_wc get "knownEnemies") select { (_x getOrDefault ["group", grpNull]) isEqualTo _hg };
    _l param [0, createHashMap]
};
(leader _obs) reveal [_seenMan, 4];
sleep 1;
private _ct = call _fnc_contact;
private _full = [_hg] call AIC_fnc_groupPower;
[_id, (_ct getOrDefault ["known", []]) isEqualTo [_seenMan] && { (_ct getOrDefault ["type", ""]) == "INF" } && { (_ct getOrDefault ["power", 99]) < 2 } && { (_ct getOrDefault ["aaLevel", 9]) == 0 },
    format ["one man seen: known %1, type %2, power %3 (the group has %4), AA level %5", _ct getOrDefault ["known", []], _ct getOrDefault ["type", ""], _ct getOrDefault ["power", -1], _full, _ct getOrDefault ["aaLevel", -1]]] call AIC_T_check;
[_id, ((_ct getOrDefault ["pos", [0, 0, 0]]) distance2D _seenMan) < 60, format ["the contact is where he is (%1 m off)", round ((_ct getOrDefault ["pos", [0, 0, 0]]) distance2D _seenMan)]] call AIC_T_check;
private _sent = [_wc, _pg, _ct getOrDefault ["pos", _spot], "CAS"] call AIC_fnc_tasksAir;
sleep 0.5;
private _kSeen = _pg knowsAbout _seenMan;
private _kHid = selectMax ((_hid + [_hApc]) apply { _pg knowsAbout _x });
[_id, _sent && { _kSeen > 1 } && { _kHid < 0.1 }, format ["the CAS crew is shown him (%1) and nobody else of his group (%2)", _kSeen, _kHid]] call AIC_T_check;
// forgotten: the observers and the plane are gone and the sighting is old
{ _obs forgetTarget _x; } forEach ([_seenMan, _hApc] + _hid);
{ deleteVehicle _x; } forEach ((units _obs) + (units _pg) + [_casPlane]);
sleep 0.5;
_ct set ["lastSeen", time - 290];
private _kept = count (call _fnc_contact) > 0;
_ct set ["lastSeen", time - 310];
private _gone = count (call _fnc_contact) == 0;
[_id, _kept && { _gone }, format ["a sighting nobody renews is kept for 5 minutes, then dropped (kept %1, dropped %2)", _kept, _gone]] call AIC_T_check;
// seen again by others
private _obs2 = [west, _spot, 2] call AIC_T_squad;
_obs2 setCombatMode "BLUE";
sleep 0.5;
[_wc] call AIC_fnc_registerGroups;
(leader _obs2) reveal [_seenMan, 4];
sleep 1;
private _ct2 = call _fnc_contact;
[_id, (_ct2 getOrDefault ["known", []]) isEqualTo [_seenMan] && { (time - (_ct2 getOrDefault ["lastSeen", -1e6])) < 30 }, format ["seen again he is a contact again, alone (%1)", _ct2 getOrDefault ["known", []]]] call AIC_T_check;

// a gun car calls for anti-tank weapons, the same car without a gun does not
private _cars = [["O_MRAP_02_hmg_F", 200], ["O_MRAP_02_F", 900]] apply { [_x select 0, _spot getPos [_x select 1, 0]] call AIC_T_veh };
private _obs3 = [west, _spot getPos [800, 0], 2] call AIC_T_squad;
{ _x setCombatMode "BLUE"; { _x disableAI "MOVE"; _x allowDamage false; } forEach units _x } forEach [_obs3, _cars select 0 select 1, _cars select 1 select 1];
sleep 0.5;
[_wc] call AIC_fnc_registerGroups;
(leader _obs2) reveal [_cars select 0 select 0, 4];
(leader _obs3) reveal [_cars select 1 select 0, 4];
sleep 1;
[_wc] call AIC_fnc_gatherIntel;
private _seen = _cars apply {
    private _g = _x select 1;
    ((_wc get "knownEnemies") select { (_x getOrDefault ["group", grpNull]) isEqualTo _g }) param [0, createHashMap]
};
[_id, (_seen apply { _x getOrDefault ["gunCars", -1] }) isEqualTo [1, 0], format ["gun cars seen: %1 in the one with a gun, %2 in the one without", (_seen select 0) getOrDefault ["gunCars", -1], (_seen select 1) getOrDefault ["gunCars", -1]]] call AIC_T_check;
private _fnc_armor = { _wc set ["knownEnemies", [_this]]; (([_wc] call AIC_fnc_clusterThreats) param [0, createHashMap]) getOrDefault ["armorPower", -1] };
private _armor = _seen apply { _x call _fnc_armor };
[_id, _armor isEqualTo [3, 0], format ["armour to be reckoned with: %1", _armor]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units (_x select 1)); deleteVehicle (_x select 0) } forEach _cars;
{ deleteVehicle _x } forEach (units _obs3);

// attachGroupEHs guard & return-value checks
private _ehNull = [createHashMap, grpNull] call AIC_fnc_attachGroupEHs;
private _ehCmd = [west] call AIC_T_cmd;
private _exG = [west, [-280, 0] call AIC_T_at, 2] call AIC_T_squad;
_exG setVariable ["AIC_exclude", true];
private _ehExcl = [_ehCmd, _exG] call AIC_fnc_attachGroupEHs;
private _ehG = [west, [-260, 0] call AIC_T_at, 2] call AIC_T_squad;
private _ehFirst = [_ehCmd, _ehG] call AIC_fnc_attachGroupEHs;
private _ehSecond = [_ehCmd, _ehG] call AIC_fnc_attachGroupEHs;
[_id, !_ehNull && { !_ehExcl } && { _ehFirst } && { !_ehSecond },
    format ["attachGroupEHs returns false for null/excluded/re-entry and true on first attach (%1, %2, %3, %4)", _ehNull, _ehExcl, _ehFirst, _ehSecond]] call AIC_T_check;
