// AIC battle mission (Altis): 113 groups attack a town held by 102, 11.7 km away
call compile preprocessFileLineNumbers "harness.sqf";
[[
    "tests\t_targets.sqf",
    "tests\t_battle.sqf",
    "tests\t_close.sqf",
    "tests\t_supply_battle.sqf",
    "tests\t_next_town.sqf",
    "tests\t_slices.sqf"
]] call AIC_T_run;
