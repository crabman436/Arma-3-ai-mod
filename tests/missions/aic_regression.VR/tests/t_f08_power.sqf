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
