// AIC city mission (Altis): a layered garrison of Kavala and of the airport
call compile preprocessFileLineNumbers "harness.sqf";
[[
    "tests\t_city.sqf",
    "tests\t_blocks.sqf",
    "tests\t_defence.sqf",
    "tests\t_vehicle_posts.sqf",
    "tests\t_sweep.sqf",
    "tests\t_tanks.sqf",
    "tests\t_ride_follow.sqf",
    "tests\t_secure.sqf",
    "tests\t_escort.sqf",
    "tests\t_life.sqf",
    "tests\t_lookout.sqf",
    "tests\t_pursuit.sqf",
    "tests\t_dark.sqf",
    "tests\t_clear.sqf",
    "tests\t_drone.sqf",
    "tests\t_airfield.sqf",
    "tests\t_stuck.sqf",
    "tests\t_parking.sqf",
    "tests\t_supply.sqf",
    "tests\t_tow.sqf",
    "tests\t_stragglers.sqf",
    "tests\t_tow_ends.sqf",
    "tests\t_ambush.sqf",
    "tests\t_stored_town.sqf",
    "tests\t_pickup.sqf"
]] call AIC_T_run;
