// AIC_fnc_setIdle clears task-scoped recovery and recon fields alongside standard task state
private _id = "SETIDLE";
private _g = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
private _rec = createHashMapFromArray [
    ["group", _g],
    ["task", "RECON"],
    ["taskPos", [500, 500, 0]],
    ["objective", "OBJ_1"],
    ["stuckCount", 2],
    ["staged", true],
    ["stagePos", [300, 300, 0]],
    ["overwatch", true],
    ["overwatchPos", [200, 200, 0]],
    ["assaultRole", "SBF"],
    ["garrisonToken", 7],
    ["garrisonDone", true],
    ["defendPost", [100, 100, 0]],
    ["defendPostR", 90],
    ["vehPosts", true],
    ["supplyTarget", leader _g],
    ["supplyWp", 2],
    ["supplyArrive", time],
    ["supplyBy", time],
    ["supplyByVehicle", leader _g],
    ["airfield", 1],
    ["turnaround", time],
    ["rallyObj", "BASE_HQ"],
    ["rallyHq", true],
    ["reconArrive", time],
    ["reconStart", time],
    ["reconLimit", 900],
    ["reconPos", [400, 400, 0]],
    ["reconFirstSeen", time]
];

private _ok = [_rec, true] call AIC_fnc_setIdle;
[_id, _ok
    && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" }
    && { (_rec getOrDefault ["overwatchPos", [1]]) isEqualTo [] }
    && { (_rec getOrDefault ["rallyObj", "x"]) isEqualTo "" }
    && { (_rec getOrDefault ["rallyHq", true]) isEqualTo false }
    && { (_rec getOrDefault ["reconArrive", 0]) == -1 }
    && { !("reconStart" in _rec) }
    && { !("reconLimit" in _rec) }
    && { !("reconPos" in _rec) }
    && { !("reconFirstSeen" in _rec) },
    format ["setIdle clears overwatchPos, rallyObj '%1', rallyHq %2, recon fields", _rec getOrDefault ["rallyObj", "?"], _rec getOrDefault ["rallyHq", "?"]]] call AIC_T_check;

[_id, !("supplyBy" in _rec) && { !("supplyByVehicle" in _rec) }, "a truck going idle forgets both the roadside vehicle and the work timer"] call AIC_T_check;

// AIC_fnc_clearRideFields resets pairing fields, keeps "final" as a HashMap, and deletes fast-rope / ride keys
private _rideRec = createHashMapFromArray [
    ["transport", _g],
    ["transportVeh", objNull],
    ["final", createHashMapFromArray [["task", "ATTACK"]]],
    ["transportPhase", "BOARDING"],
    ["riders", [_g]],
    ["ropeTime", time],
    ["ropeLeft", [_g]],
    ["ropeAce", true],
    ["rideId", 42],
    ["aborting", true],
    ["abortTime", time]
];
private _cleared = [_rideRec] call AIC_fnc_clearRideFields;
private _emptyCleared = [createHashMap] call AIC_fnc_clearRideFields;
[_id, _cleared
    && { !_emptyCleared }
    && { isNull (_rideRec getOrDefault ["transport", grpNull]) }
    && { isNull (_rideRec getOrDefault ["transportVeh", objNull]) }
    && { "final" in _rideRec }
    && { (_rideRec get "final") isEqualType createHashMap }
    && { count (_rideRec get "final") == 0 }
    && { (_rideRec getOrDefault ["transportPhase", "x"]) isEqualTo "" }
    && { (_rideRec getOrDefault ["riders", [1]]) isEqualTo [] }
    && { !("ropeTime" in _rideRec) }
    && { !("ropeLeft" in _rideRec) }
    && { !("ropeAce" in _rideRec) }
    && { !("rideId" in _rideRec) }
    && { !("aborting" in _rideRec) }
    && { !("abortTime" in _rideRec) },
    "clearRideFields resets pairing fields, keeps final as empty HASHMAP, and deletes rope/ride/abort keys"] call AIC_T_check;
