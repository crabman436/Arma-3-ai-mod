// AIC regression mission (VR): unit checks of the real functions, then a soak
call compile preprocessFileLineNumbers "harness.sqf";
[[
    "tests\t_f08_power.sqf",
    "tests\t_f07_antiair.sqf",
    "tests\t_f02_park.sqf",
    "tests\t_f03_f04_surplus.sqf",
    "tests\t_f05_direct_go.sqf",
    "tests\t_f06_hq_capture.sqf",
    "tests\t_f09_cas_rearm.sqf",
    "tests\t_f10_march.sqf",
    "tests\t_f11_split.sqf",
    "tests\t_f12_supply_abort.sqf",
    "tests\t_f13_markers.sqf",
    "tests\t_jev.sqf",
    "tests\t_paradrop.sqf",
    "tests\t_replan.sqf",
    "tests\t_hc.sqf",
    "tests\t_path.sqf",
    "tests\t_cache.sqf",
    "tests\t_assault.sqf",
    "tests\t_posts.sqf",
    "tests\t_recover.sqf",
    "tests\t_lz.sqf",
    "tests\t_support.sqf",
    "tests\t_i05_loadout.sqf",
    "tests\t_setidle.sqf",
    "tests\t_soak.sqf"
]] call AIC_T_run;
