// AIC situation mission (Stratis): the general's decisions out of real battles, built up again in seconds
// (situation.sqf); the data is in tests/situations, the runner copies it into the mission
call compile preprocessFileLineNumbers "harness.sqf";
[[
    "tests\t_sit_small_start.sqf",
    "tests\t_sit_main_scout.sqf",
    "tests\t_sit_main_short.sqf"
]] call AIC_T_run;
