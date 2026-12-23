/*
    Function: AIC_fnc_cmdTable

    Description:
        The commands AIC_fnc_do may run on another machine (the owner of a
        unit, group or vehicle, normally a headless client): a HashMap
        command name -> code called with [target, argument]. Built once per
        machine by AIC_fnc_preInit into AIC_ns "cmds". It is also the
        whitelist of AIC_fnc_execCmd: a name that is not here is never run,
        so a remote call can only issue these AI commands, never code.

        Binary commands are run as `target command argument`, unary ones as
        `command target` (the argument is ignored). The target may be an
        array of units where the engine command takes one (doMove, doFollow,
        orderGetIn, allowGetIn, joinSilent, doWatch, ...).

        "batch" runs an array of `[command, argument]` (or `[command]` for
        unary commands) ops against a single target or each element of a
        target array in one call / RPC (nested "batch" ops are ignored;
        binary ops missing an argument are skipped; object-array ops filter
        out GROUP targets).

    Parameters:
        None

    Returns:
        HASHMAP - command name -> code

    Example:
        AIC_ns set ["cmds", [] call AIC_fnc_cmdTable];
*/

createHashMapFromArray [
    // group behaviour (setBehaviour sets units only; setBehaviourStrong also sets the
    // group entity; Arma 3 2.04+ setCombatBehaviour sets group-level behaviour without
    // resetting individual subordinate units)
    ["setBehaviour", { (_this select 0) setBehaviour (_this select 1) }],
    ["setBehaviourStrong", { (_this select 0) setBehaviourStrong (_this select 1) }],
    ["setCombatMode", { (_this select 0) setCombatMode (_this select 1) }],
    ["setSpeedMode", { (_this select 0) setSpeedMode (_this select 1) }],
    ["setFormation", { (_this select 0) setFormation (_this select 1) }],
    ["allowFleeing", { (_this select 0) allowFleeing (_this select 1) }],
    ["selectLeader", { (_this select 0) selectLeader (_this select 1) }],
    ["setCurrentWaypoint", { (_this select 0) setCurrentWaypoint (_this select 1) }],
    ["enableAttack", { (_this select 0) enableAttack (_this select 1) }],
    // unit movement and stance
    ["doMove", { (_this select 0) doMove (_this select 1) }],
    ["doFollow", { (_this select 0) doFollow (_this select 1) }],
    ["doWatch", { (_this select 0) doWatch (_this select 1) }],
    ["doTarget", { (_this select 0) doTarget (_this select 1) }],
    // fires a random burst count that cannot be cancelled mid-burst
    ["doSuppressiveFire", { (_this select 0) doSuppressiveFire (_this select 1) }],
    ["forceWeaponFire", { (_this select 0) forceWeaponFire (_this select 1) }],
    ["selectWeaponTurret", { (_this select 0) selectWeaponTurret (_this select 1) }],
    ["commandMove", { (_this select 0) commandMove (_this select 1) }],
    ["doStop", { doStop (_this select 0) }],
    // moves and actions (the wounded: AIC_fnc_treatMan, AIC_fnc_carryMan)
    ["playActionNow", { (_this select 0) playActionNow (_this select 1) }],
    ["setUnconscious", { (_this select 0) setUnconscious (_this select 1) }],
    // an unconscious man wakes and gets up; with true: only if he still lies there though he is awake. From "deadstate"
    // (he left a vehicle unconscious) no move leads on, and playMoveNow does nothing: he would lie there for good
    ["getUp", {
        params ["_u", ["_late", false]];
        private _pose = toLowerANSI (animationState _u);
        if (_late isEqualTo true) exitWith {
            if ((_u getVariable ["AIC_down", -1]) < 0 && { isNull objectParent _u }
                && { _pose isEqualTo "deadstate" || { (_pose find "unconscious") == 0 && { _pose isNotEqualTo "unconsciousoutprone" } } }) then {
                _u switchMove "UnconsciousOutProne";
            };
        };
        private _fell = _pose isEqualTo "deadstate" || { !isAwake _u };
        _u setUnconscious false;
        if (_pose isEqualTo "deadstate") then { _u switchMove "UnconsciousOutProne"; } else { _u playMoveNow "UnconsciousOutProne"; };
        if (_fell && { isNull objectParent _u }) then { _u setPosATL (getPosATL _u); };
    }],
    // put anew where he is. The fallen body of one who left a vehicle unconscious goes on holding him when he is awake:
    // he runs on the spot for good, and nothing else frees him (a push, simulation off and on, other moves, a ride)
    ["ownPlace", { params ["_u"]; if (alive _u && { isNull objectParent _u } && { isNull attachedTo _u }) then { _u setPosATL (getPosATL _u); }; }],
    ["setCaptive", { (_this select 0) setCaptive (_this select 1) }],
    ["playMoveNow", { (_this select 0) playMoveNow (_this select 1) }],
    ["switchMove", { (_this select 0) switchMove (_this select 1) }],
    ["surrender", { [_this select 0, _this select 1] call AIC_fnc_manSurrender }],
    ["setUnitPos", { (_this select 0) setUnitPos (_this select 1) }],
    ["setCombatBehaviour", { (_this select 0) setCombatBehaviour (_this select 1) }],
    ["forceWalk", { (_this select 0) forceWalk (_this select 1) }],
    ["setPilotLight", { (_this select 0) setPilotLight (_this select 1) }],
    ["forceSpeed", { (_this select 0) forceSpeed (_this select 1) }],
    ["limitSpeed", { (_this select 0) limitSpeed (_this select 1) }],
    ["disableAI", { (_this select 0) disableAI (_this select 1) }],
    ["enableAI", { (_this select 0) enableAI (_this select 1) }],
    ["marchAutoCombat", { private _t = _this select 0; private _on = _this select 1; if !(_on isEqualType true) exitWith {}; private _units = if (_t isEqualType []) then { _t } else { [_t] }; { if (_x isEqualType objNull && { alive _x } && { !isPlayer _x }) then { if (_on) then { if (isNil { _x getVariable "AIC_marchAutoCombat" }) then { _x setVariable ["AIC_marchAutoCombat", _x checkAIFeature "AUTOCOMBAT"]; }; _x disableAI "AUTOCOMBAT"; } else { private _prev = _x getVariable "AIC_marchAutoCombat"; if (!isNil "_prev") then { if (_prev isEqualTo true) then { _x enableAI "AUTOCOMBAT"; } else { _x disableAI "AUTOCOMBAT"; }; _x setVariable ["AIC_marchAutoCombat", nil]; }; }; }; } forEach _units; }],
    ["setSkill", { (_this select 0) setSkill (_this select 1) }],
    ["setVelocity", { (_this select 0) setVelocity (_this select 1) }],
    ["allowDamage", { (_this select 0) allowDamage (_this select 1) }],
    ["setDir", { (_this select 0) setDir (_this select 1) }],
    ["setPosATL", { (_this select 0) setPosATL (_this select 1) }],
    ["joinSilent", { private _t = _this select 0; if (_t isEqualType grpNull) exitWith {}; if !(_t isEqualType []) then { _t = [_t]; } else { _t = _t select { _x isEqualType objNull }; }; if (_t isEqualTo []) exitWith {}; _t joinSilent (_this select 1) }],
    ["join", { private _t = _this select 0; if (_t isEqualType grpNull) exitWith {}; if !(_t isEqualType []) then { _t = [_t]; } else { _t = _t select { _x isEqualType objNull }; }; if (_t isEqualTo []) exitWith {}; _t join (_this select 1) }],
    ["reveal", { (_this select 0) reveal (_this select 1) }],
    // vehicles: getting in and out
    ["orderGetIn", { private _t = _this select 0; if (_t isEqualType grpNull) exitWith {}; if !(_t isEqualType []) then { _t = [_t]; } else { _t = _t select { _x isEqualType objNull }; }; if (_t isEqualTo []) exitWith {}; _t orderGetIn (_this select 1) }],
    ["allowGetIn", { private _t = _this select 0; if (_t isEqualType grpNull) exitWith {}; if !(_t isEqualType []) then { _t = [_t]; } else { _t = _t select { _x isEqualType objNull }; }; if (_t isEqualTo []) exitWith {}; _t allowGetIn (_this select 1) }],
    ["leaveVehicle", { (_this select 0) leaveVehicle (_this select 1) }],
    ["addVehicle", { private _t = _this select 0; private _v = _this select 1; if (!(_t isEqualType grpNull) || { isNull _t } || { !(_v isEqualType objNull) } || { isNull _v }) exitWith {}; _t addVehicle _v; }],
    ["assignAsCargo", { (_this select 0) assignAsCargo (_this select 1) }],
    ["assignAsDriver", { (_this select 0) assignAsDriver (_this select 1) }],
    ["assignAsGunner", { (_this select 0) assignAsGunner (_this select 1) }],
    ["assignAsCommander", { (_this select 0) assignAsCommander (_this select 1) }],
    ["assignAsCargoIndex", { (_this select 0) assignAsCargoIndex (_this select 1) }],
    ["assignAsTurret", { (_this select 0) assignAsTurret (_this select 1) }],
    ["moveInCargo", { (_this select 0) moveInCargo (_this select 1) }],
    ["moveInDriver", { (_this select 0) moveInDriver (_this select 1) }],
    ["moveInGunner", { (_this select 0) moveInGunner (_this select 1) }],
    ["moveInCommander", { (_this select 0) moveInCommander (_this select 1) }],
    ["moveInTurret", { (_this select 0) moveInTurret (_this select 1) }],
    ["moveOut", { moveOut (_this select 0) }],
    ["doGetOut", { doGetOut (_this select 0) }],
    ["unassignVehicle", { unassignVehicle (_this select 0) }],
    ["setUnloadInCombat", { (_this select 0) setUnloadInCombat (_this select 1) }],
    // vehicles: driving, flying, state
    ["flyInHeight", { (_this select 0) flyInHeight (_this select 1) }],
    ["setConvoySeparation", { (_this select 0) setConvoySeparation (_this select 1) }],
    ["landAt", { private _v = _this select 0; private _a = _this select 1; if (!(_v isEqualType objNull) || { isNull _v }) exitWith {}; if (_a isEqualType []) then { if (count _a >= 2 && { (_a select 0) isEqualType objNull } && { (_a select 1) isEqualType "" }) then { private _pad = _a select 0; private _mode = _a select 1; if (isNull _pad || { !(_v landAt [_pad, _mode]) }) then { private _fbId = if (count _a >= 3 && { (_a select 2) isEqualType 0 }) then { _a select 2 } else { -1 }; if (_fbId >= 0) then { _v landAt _fbId; } else { private _lm = if ((toUpperANSI _mode) in ["LAND", "GET IN", "GET OUT", "NONE"]) then { _mode } else { "LAND" }; _v land _lm; }; }; }; } else { _v landAt _a; }; }],
    ["land", { (_this select 0) land (_this select 1) }],
    ["engineOn", { (_this select 0) engineOn (_this select 1) }],
    ["setFuel", { (_this select 0) setFuel (_this select 1) }],
    ["setVehicleAmmo", { (_this select 0) setVehicleAmmo (_this select 1) }],
    ["setVehicleAmmoDef", { (_this select 0) setVehicleAmmoDef (_this select 1); }],
    ["addMagazineTurret", { (_this select 0) addMagazineTurret (_this select 1); }],
    ["doArtilleryFire", { (_this select 0) doArtilleryFire (_this select 1) }],
    // unit equipment (paradrop backpack restore)
    ["removeBackpack", { removeBackpack (_this select 0); }],
    ["addPrimaryWeaponItem", { (_this select 0) addPrimaryWeaponItem (_this select 1); }],
    ["addMagazine", { (_this select 0) addMagazine (_this select 1); }],
    ["addBackpack", { (_this select 0) addBackpack (_this select 1); }],
    ["clearAllItemsFromBackpack", { clearAllItemsFromBackpack (_this select 0); }],
    ["addItemToBackpack", { (_this select 0) addItemToBackpack (_this select 1); }],
    // supply cargo
    ["setRepairCargo", { (_this select 0) setRepairCargo (_this select 1); }],
    ["setFuelCargo", { (_this select 0) setFuelCargo (_this select 1); }],
    ["setAmmoCargo", { (_this select 0) setAmmoCargo (_this select 1); }],
    // batched commands (one RPC / call for a sequence of ops on the same target(s))
    ["batch", { private _t = _this select 0; private _ops = _this select 1; private _cmds = AIC_ns get "cmds"; if (isNil "_cmds" || { !(_ops isEqualType []) }) exitWith {}; private _targets = if (_t isEqualType []) then { _t } else { [_t] }; private _objTargets = _targets select { _x isEqualType objNull }; private _arrCmds = ["doFollow", "doWatch", "doStop", "doGetOut", "doMove", "orderGetIn", "allowGetIn", "joinSilent", "join", "marchAutoCombat"]; private _unaryCmds = ["doStop", "moveOut", "doGetOut", "unassignVehicle", "clearAllItemsFromBackpack", "removeBackpack"]; { if (_x isEqualType [] && { count _x >= 1 }) then { private _c = _x select 0; if (_c isEqualType "" && { _c isNotEqualTo "batch" } && { count _x >= 2 || { _c in _unaryCmds } }) then { private _fn = _cmds getOrDefault [_c, {}]; if (_fn isNotEqualTo {}) then { private _arg = if (count _x >= 2) then { _x select 1 } else { 0 }; if (_c in _arrCmds) then { if (_objTargets isNotEqualTo []) then { [_objTargets, _arg] call _fn; }; } else { { [_x, _arg] call _fn; } forEach _targets; }; }; }; }; } forEach _ops; }]
]
