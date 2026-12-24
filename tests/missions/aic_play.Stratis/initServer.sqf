// AIC play mission (Stratis): three squads, a gun car and a truck against three squads, everything set up in the editor
call compile preprocessFileLineNumbers "harness.sqf";
[["tests\t_play.sqf", "tests\t_nothing_blows_up.sqf"]] call AIC_T_run;
