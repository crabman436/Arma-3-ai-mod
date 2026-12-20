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
    ["assaultRole", "SBF"],
    ["garrisonToken", 7],
    ["garrisonDone", true],
    ["defendPost", [100, 100, 0]],
    ["defendPostR", 90],
    ["vehPosts", true],
    ["supplyTarget", leader _g],
    ["supplyWp", 2],
    ["supplyArrive", time],
    ["airfield", 1],
    ["turnaround", time],
    ["rallyObj", "BASE_HQ"],
    ["rallyHq", true],
    ["reconArrive", time]
];

private _ok = [_rec, true] call AIC_fnc_setIdle;
[_id, _ok
    && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" }
    && { (_rec getOrDefault ["rallyObj", "x"]) isEqualTo "" }
    && { (_rec getOrDefault ["rallyHq", true]) isEqualTo false }
    && { (_rec getOrDefault ["reconArrive", 0]) == -1 },
    format ["setIdle clears rallyObj '%1', rallyHq %2, reconArrive %3", _rec getOrDefault ["rallyObj", "?"], _rec getOrDefault ["rallyHq", "?"], _rec getOrDefault ["reconArrive", "?"]]] call AIC_T_check;
