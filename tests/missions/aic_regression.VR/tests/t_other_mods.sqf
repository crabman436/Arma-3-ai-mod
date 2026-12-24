// Vehicles, guns and ammunition are told apart by their config, not by the names the game's own
// classes have: the answers for the game's own ones first, then for other mods if they are loaded
private _id = "MODS";
private _cfgV = configFile >> "CfgVehicles";
private _fnc_has = { params ["_root", "_class"]; isClass (configFile >> _root >> _class) };

// ---- what a magazine does
private _wrong = [];
private _asked = 0;
{
    _x params ["_mag", "_kind"];
    if !(["CfgMagazines", _mag] call _fnc_has) then { continue };
    _asked = _asked + 1;
    private _is = [_mag] call AIC_fnc_magKind;
    if (_is isNotEqualTo _kind) then { _wrong pushBack [_mag, _is]; };
} forEach [
    ["32Rnd_155mm_Mo_shells", "LETHAL"], ["6Rnd_155mm_Mo_smoke", "SMOKE"], ["2Rnd_155mm_Mo_LG", "GUIDED"],
    ["6Rnd_155mm_Mo_mine", "MINE"], ["6Rnd_155mm_Mo_AT_mine", "MINE"], ["2Rnd_155mm_Mo_Cluster", "LETHAL"],
    ["8Rnd_82mm_Mo_shells", "LETHAL"], ["8Rnd_82mm_Mo_Smoke_white", "SMOKE"], ["8Rnd_82mm_Mo_Flare_white", "ILLUM"],
    ["12Rnd_230mm_rockets", "LETHAL"], ["SmokeLauncherMag", "NONE"], ["Laserbatteries", "NONE"], ["FakeMagazine", "NONE"],
    ["1000Rnd_65x39_Belt", "LETHAL"], ["2Rnd_GBU12_LGB", "GUIDED"], ["4Rnd_Titan_long_missiles", "LETHAL"],
    // RHS: names that say nothing
    ["rhs_mag_d832du_10", "SMOKE"], ["rhs_mag_d462", "SMOKE"], ["rhs_mag_3vs25m_10", "ILLUM"], ["rhs_mag_s463", "ILLUM"],
    ["rhs_mag_155mm_m712_2", "GUIDED"], ["rhs_mag_155mm_raams_1", "MINE"], ["rhs_LaserFCSMag", "NONE"], ["rhs_mag_902a", "NONE"],
    ["rhs_mag_3of56_5", "LETHAL"]
];
[_id, _wrong isEqualTo [] && { _asked >= 12 }, format ["what %1 magazines do; wrong: %2", _asked, _wrong]] call AIC_T_check;

// ---- which shell goes into which mission: [magazine, HE, smoke, illumination]
_wrong = [];
_asked = 0;
{
    _x params ["_mag", "_want"];
    if !(["CfgMagazines", _mag] call _fnc_has) then { continue };
    _asked = _asked + 1;
    private _is = ["HE", "SMOKE", "ILLUM"] apply { ([_mag, _x] call AIC_fnc_artilleryMagScore) >= 0 };
    if (_is isNotEqualTo _want) then { _wrong pushBack [_mag, _is]; };
} forEach [
    ["32Rnd_155mm_Mo_shells", [true, false, false]], ["6Rnd_155mm_Mo_smoke", [false, true, false]], ["2Rnd_155mm_Mo_LG", [false, false, false]],
    ["2Rnd_155mm_Mo_guided", [false, false, false]], ["6Rnd_155mm_Mo_mine", [false, false, false]], ["2Rnd_155mm_Mo_Cluster", [true, false, false]],
    ["8Rnd_82mm_Mo_shells", [true, false, false]], ["8Rnd_82mm_Mo_Smoke_white", [false, true, false]], ["8Rnd_82mm_Mo_Flare_white", [false, false, true]],
    ["12Rnd_230mm_rockets", [true, false, false]],
    ["rhs_mag_d832du_10", [false, true, false]], ["rhs_mag_3vs25m_10", [false, false, true]], ["rhs_mag_s463", [false, false, true]],
    ["rhs_mag_155mm_m712_2", [false, false, false]], ["rhs_mag_155mm_raams_1", [false, false, false]], ["rhs_mag_atomic_2a33", [false, false, false]],
    ["rhs_mag_3of56_5", [true, false, false]], ["CUP_12Rnd_MLRS_HE", [true, false, false]]
];
[_id, _wrong isEqualTo [] && { _asked >= 9 }, format ["which missions %1 shells are for (HE, smoke, light); wrong: %2", _asked, _wrong]] call AIC_T_check;

// ---- the static guns of a faction by role: the first of each is the one that is set up
_wrong = [];
_asked = 0;
{
    _x params ["_man", "_side", "_want"];
    if !(["CfgVehicles", _man] call _fnc_has) then { continue };
    _asked = _asked + 1;
    private _g = createGroup [_side, true];
    _g createUnit [_man, [-700, -700] call AIC_T_at, [], 0, "NONE"];
    private _roles = [createHashMapFromArray [["side", _side], ["groups", [_g]]]] call AIC_fnc_staticClasses;
    {
        _x params ["_role", "_words", ["_not", []]];
        private _all = (_roles get _role) apply { toLowerANSI _x };
        if (_all isEqualTo [] || { (_words findIf { _x in (_all select 0) }) < 0 } || { (_all findIf { private _c = _x; (_not findIf { _x in _c }) >= 0 }) >= 0 }) then {
            _wrong pushBack [_man, _role, _all];
        };
    } forEach _want;
    { deleteVehicle _x } forEach (units _g);
    deleteGroup _g;
} forEach [
    ["B_Soldier_F", west, [["HMG", ["hmg_01_high"]], ["GMG", ["gmg_01_high"]], ["AT", ["static_at"]], ["AA", ["static_aa"]]]],
    ["O_Soldier_F", east, [["HMG", ["hmg_01_high"]], ["GMG", ["gmg_01_high"]], ["AT", ["static_at"]], ["AA", ["static_aa"]]]],
    ["I_soldier_F", independent, [["HMG", ["hmg_01_high"]], ["GMG", ["gmg_01_high"]], ["AT", ["static_at"]], ["AA", ["static_aa"]]]],
    ["rhsusf_army_ucp_rifleman", west, [["HMG", ["m2static"], ["tow", "mk19"]], ["GMG", ["mk19"]], ["AT", ["tow"]], ["AA", ["stinger"]]]],
    ["rhs_msv_rifleman", east, [["HMG", ["kord", "nsv", "dshk"], ["zu23", "kornet", "spg9", "ags"]], ["GMG", ["ags"]], ["AT", ["kornet", "metis", "spg9"], ["d30"]], ["AA", ["igla"]]]],
    ["CUP_O_RU_Soldier_EMR", east, [["HMG", ["kord", "dshk", "nsv"], ["searchlight", "zu23", "spg9"]], ["GMG", ["ags"]], ["AT", ["metis", "kornet"], ["d30"]]]]
];
[_id, _wrong isEqualTo [] && { _asked >= 3 }, format ["static guns of %1 factions by role; wrong: %2", _asked, _wrong]] call AIC_T_check;

// ---- weapons: every armed vehicle of the game's own armies stays armed
_wrong = [];
_asked = 0;
{
    if !(["CfgWeapons", _x] call _fnc_has) then { continue };
    _asked = _asked + 1;
    if !([_x] call AIC_fnc_isRealWeapon) then { _wrong pushBack _x; };
} forEach ["autocannon_30mm", "autocannon_30mm_CTWS", "autocannon_40mm_CTWS", "autocannon_35mm", "cannon_120mm", "cannon_125mm", "cannon_105mm",
    "LMG_RCWS", "HMG_127_APC", "HMG_static", "GMG_40mm", "GMG_20mm", "missiles_titan", "missiles_titan_static", "missiles_ASRAAM", "missiles_SCALPEL",
    "gatling_20mm", "gatling_30mm", "gatling_30mm_VTOL_01", "howitzer_155mm_VTOL_01", "autocannon_40mm_VTOL_01", "rockets_Skyfire", "rockets_230mm_GAT", "mortar_82mm", "mortar_155mm_AMOS",
    "LMG_Minigun_Transport", "M134_minigun", "LMG_M200", "GBU12BombLauncher", "launcher_SPG9", "autocannon_20mm",
    "RHS_weap_m242bc", "rhs_weap_2a46m", "rhs_weap_pkt", "CUP_Vhmg_M2_static"];
{
    if ((["CfgWeapons", _x] call _fnc_has) && { [_x] call AIC_fnc_isRealWeapon }) then { _wrong pushBack _x; };
} forEach ["TruckHorn", "SmokeLauncher", "CMFlareLauncher", "Laserdesignator_mounted", "FakeWeapon", "SEARCHLIGHT",
    "rhs_weap_MASTERSAFE", "rhsusf_weap_DummyLauncher", "rhsusf_weap_duke", "rhs_weap_902b", "rhs_weap_fcs", "rhsusf_weap_ANALQ144", "CUP_weapon_mastersafe"];
[_id, _wrong isEqualTo [] && { _asked >= 20 }, format ["%1 guns are guns, horns and switches are not; wrong: %2", _asked, _wrong]] call AIC_T_check;

// (what hangs on a pylon: its weapon has to be one)
_wrong = [];
_asked = 0;
{
    private _gun = getText (_x >> "pylonWeapon");
    // (a fuel tank or a launcher for show has a dummy for a weapon)
    if (_gun isEqualTo "" || { "dummy" in (toLowerANSI _gun) } || { !([configName _x] call AIC_fnc_isCombatMag) }) then { continue };
    _asked = _asked + 1;
    if !([_gun] call AIC_fnc_isRealWeapon) then { _wrong pushBackUnique _gun; };
} forEach ("true" configClasses (configFile >> "CfgMagazines"));
[_id, _wrong isEqualTo [] && { _asked >= 30 }, format ["the weapons of %1 pylon magazines are guns; wrong: %2", _asked, _wrong]] call AIC_T_check;

// (every aircraft with ammunition for a gun in its turrets or on its pylons has a weapon that counts)
_wrong = [];
_asked = 0;
private _fnc_arms = {
    params ["_cfg", "_found"];
    { _found pushBackUnique _x; } forEach (getArray (_cfg >> "weapons"));
    { [_x, _found] call _fnc_arms; } forEach ("true" configClasses (_cfg >> "Turrets"));
};
{
    private _found = [];
    [_x, _found] call _fnc_arms;
    {
        private _gun = getText (configFile >> "CfgMagazines" >> getText (_x >> "attachment") >> "pylonWeapon");
        if (_gun isNotEqualTo "") then { _found pushBackUnique _gun; };
    } forEach ("true" configClasses (_x >> "Components" >> "TransportPylonsComponent" >> "Pylons"));
    // (by name something to shoot with: neither flares, lights, switches nor jammers)
    private _names = _found select { private _w = toLowerANSI _x; (["horn", "smoke", "flare", "cmlauncher", "cmdispenser", "light", "laser", "fake", "mastersafe", "dummy", "alq", "aaq", "lwircm", "fcs", "duke"] findIf { _x in _w }) < 0 };
    if (_names isEqualTo []) then { continue };
    _asked = _asked + 1;
    if ((_found findIf { [_x] call AIC_fnc_isRealWeapon }) < 0) then { _wrong pushBack [configName _x, _names]; };
} forEach ("getNumber (_x >> 'scope') == 2 && { (configName _x) isKindOf 'Air' } && { !((configName _x) isKindOf 'ParachuteBase') }" configClasses _cfgV);
[_id, _wrong isEqualTo [] && { _asked >= 10 }, format ["%1 armed aircraft count as armed; none of their weapons does: %2", _asked, _wrong]] call AIC_T_check;

// ---- supply trucks: by what they carry, and a left-over of it in the config of an APC makes no truck of it
_wrong = [];
_asked = 0;
{
    _x params ["_class", "_want"];
    if !(["CfgVehicles", _class] call _fnc_has) then { continue };
    private _v = createVehicle [_class, [-600, -900 + 40 * _asked] call AIC_T_at, [], 0, "NONE"];
    _asked = _asked + 1;
    private _is = [_v] call AIC_fnc_supplyRoles;
    if (_is isNotEqualTo _want) then { _wrong pushBack [_class, _is]; };
    deleteVehicle _v;
} forEach [
    ["B_Truck_01_ammo_F", ["ammo"]], ["B_Truck_01_fuel_F", ["fuel"]], ["B_Truck_01_Repair_F", ["repair"]], ["B_APC_Tracked_01_CRV_F", ["repair", "fuel", "ammo"]],
    ["B_G_Offroad_01_repair_F", ["repair"]], ["B_Truck_01_transport_F", []], ["B_APC_Wheeled_01_cannon_F", []],
    ["CUP_B_LAV25_USMC", []], ["CUP_B_LAV25M240_USMC", []], ["CUP_B_nM1038_Repair_USA_DES", ["repair"]], ["CUP_B_MTVR_Ammo_BAF_DES", ["ammo"]], ["CUP_I_Van_ammo_ION", ["ammo"]],
    ["rhs_gaz66_ammo_msv", ["ammo"]], ["RHS_Ural_Fuel_MSV_01", ["fuel"]]
];
[_id, _wrong isEqualTo [] && { _asked >= 7 }, format ["what %1 vehicles supply others with; wrong: %2", _asked, _wrong]] call AIC_T_check;

private _fnc_armament = {
    params ["_class"];
    private _v = createVehicle [_class, [-600, -600 + 40 * _asked] call AIC_T_at, [], 0, "NONE"];
    _asked = _asked + 1;
    private _is = [[_v] call AIC_fnc_vehicleArmament, [_v] call AIC_fnc_vehicleType];
    deleteVehicle _v;
    _is
};
_wrong = [];
_asked = 0;
{
    _x params ["_class", "_armament", "_type"];
    if !(["CfgVehicles", _class] call _fnc_has) then { continue };
    private _is = [_class] call _fnc_armament;
    if (_is isNotEqualTo [_armament, _type]) then { _wrong pushBack [_class, _is]; };
} forEach [
    ["B_Truck_01_transport_F", 0, "MOTOR"], ["B_MRAP_01_F", 0, "MOTOR"], ["B_MRAP_01_hmg_F", 1, "MOTOR"], ["B_MRAP_01_gmg_F", 2, "MOTOR"],
    ["B_APC_Wheeled_01_cannon_F", 2, "MECH"], ["B_APC_Tracked_01_rcws_F", 2, "MECH"], ["O_APC_Tracked_02_cannon_F", 2, "MECH"],
    ["I_APC_tracked_03_cannon_F", 2, "MECH"], ["O_MBT_02_cannon_F", 2, "ARMOR"], ["I_MBT_03_cannon_F", 2, "ARMOR"],
    ["B_MBT_01_cannon_F", 2, "ARMOR"], ["B_MBT_01_TUSK_F", 2, "ARMOR"], ["B_MBT_01_arty_F", 2, "ARTY"], ["B_Heli_Light_01_F", 0, "HELI"], ["B_Heli_Transport_01_F", 1, "HELI"], ["O_Heli_Light_02_unarmed_F", 0, "HELI"],
    // unarmed ones of other mods with switches and jammers for weapons
    ["rhs_tigr_m_vdv", 0, "MOTOR"], ["rhsusf_m1025_w", 0, "MOTOR"], ["RHS_Mi8mt_Cargo_vvs", 0, "HELI"], ["rhsusf_CH53E_USMC", 0, "HELI"],
    ["CUP_B_CH53E_USMC", 0, "HELI"], ["RHS_M2A3", 2, "MECH"], ["rhs_t72ba_tv", 2, "ARMOR"],
    ["rhs_bmd2", 2, "MECH"], ["rhsgref_ins_g_bmd2", 2, "MECH"], ["CUP_B_M2Bradley_USA_D", 2, "MECH"], ["CUP_B_M1A2C_TUSK_II_Desert_US_Army", 2, "ARMOR"]
];
[_id, _wrong isEqualTo [], format ["armament and type of %1 vehicles; wrong: %2", _asked, _wrong]] call AIC_T_check;

// ---- before and after, for every tracked vehicle and every vehicle gun of the game's own armies:
// the rules as they were (type by the APC list or six seats, guns by name) against the ones of now
private _own = "getNumber (_x >> 'scope') == 2 && { getText (_x >> 'faction') in ['BLU_F', 'OPF_F', 'IND_F', 'BLU_T_F', 'OPF_T_F', 'BLU_W_F', 'IND_E_F', 'BLU_G_F', 'OPF_G_F', 'IND_G_F'] } && { (configName _x) isKindOf 'AllVehicles' } && { !((configName _x) isKindOf 'Man') }"
    configClasses _cfgV;
private _changed = [];
private _tracked = 0;
{
    private _class = configName _x;
    if (!(_class isKindOf "Tank") || { getNumber (_x >> "artilleryScanner") == 1 } || { _class isKindOf "Wheeled_APC_F" } || { _class isKindOf "Tracked_APC" }) then { continue };
    _tracked = _tracked + 1;
    private _before = ["ARMOR", "MECH"] select (getText (_x >> "editorSubcategory") == "EdSubcat_APCs" || { getNumber (_x >> "transportSoldier") >= 6 });
    private _v = createVehicle [_class, [-900, -900] call AIC_T_at, [], 0, "CAN_COLLIDE"];
    private _now = [_v] call AIC_fnc_vehicleType;
    deleteVehicle _v;
    if (_now isNotEqualTo _before) then { _changed pushBack [_class, _before, _now]; };
} forEach _own;
[_id, _tracked >= 20 && { (_changed findIf { !("mbt_01" in (toLowerANSI (_x select 0))) || { (_x select 2) isNotEqualTo "ARMOR" } }) < 0 },
    format ["of %1 tracked vehicles only the Slammer changes: %2", _tracked, _changed]] call AIC_T_check;

private _guns = createHashMap;
private _fnc_turrets = {
    params ["_cfg"];
    { _guns set [toLowerANSI _x, true]; } forEach (getArray (_cfg >> "weapons"));
    { [_x] call _fnc_turrets; } forEach ("true" configClasses (_cfg >> "Turrets"));
};
{ [_x] call _fnc_turrets; } forEach _own;
_changed = [];
{
    private _gun = _x;
    private _before = (["horn", "smoke", "flare", "searchlight", "laserdesignator", "fakeweapon", "fake_weapon"] findIf { _x in _gun }) < 0;
    if (([_gun] call AIC_fnc_isRealWeapon) isNotEqualTo _before) then { _changed pushBack _gun; };
} forEach (keys _guns);
// (the probes of the demining drones are no guns, nor is the master arm switch CUP hangs on its helicopters)
[_id, count _guns >= 50 && { (_changed findIf { !("prob" in _x) && { !("mastersafe" in _x) } }) < 0 }, format ["of %1 weapons on %2 vehicles these are no guns any more: %3", count _guns, count _own, _changed]] call AIC_T_check;

// ---- armed or not, for every vehicle of the game's own armies: the turrets as they were looked at before (without
// those that are called seats to fire from) against the crew's turrets (AIC_fnc_crewTurrets).
// (CUP and 3CB Factions put vehicles of their own into the game's factions: a BMP that is armed now, an unarmed M113
// for the wounded. They must not lose a gun either; what else is said is about the game's own ones)
private _newly = [];
private _theirs = [];
private _lost = [];
private _bare = [];
_asked = 0;
{
    private _cfg = _x;
    private _class = configName _cfg;
    if ((["LandVehicle", "Air", "Ship"] findIf { _class isKindOf _x }) < 0 || { _class isKindOf "ParachuteBase" }) then { continue };
    private _v = createVehicle [_class, [-900, -900] call AIC_T_at, [], 0, "CAN_COLLIDE"];
    if (isNull _v) then { continue };
    _asked = _asked + 1;
    private _now = [_v] call AIC_fnc_vehicleWeapons;
    private _before = [];
    { _before append ((_v weaponsTurret _x) select { [_x] call AIC_fnc_isRealWeapon }); } forEach ([[-1]] + allTurrets [_v, false]);
    deleteVehicle _v;
    private _isGame = ((configSourceAddonList _cfg) findIf { ((toLowerANSI _x) find "a3_") == 0 }) >= 0;
    if (_before isEqualTo [] && { _now isNotEqualTo [] }) then {
        if (_isGame) then { _newly pushBack [_class, _now] } else { _theirs pushBack _class };
    };
    if ((_before - _now) isNotEqualTo []) then { _lost pushBack [_class, _before - _now]; };
    // (what the editor lists among the fighting vehicles)
    private _list = toLowerANSI getText (_cfg >> "editorSubcategory");
    if (_isGame && { _now isEqualTo [] } && { (["tank", "apc", "_aa", "artillery"] findIf { _x in _list }) >= 0 }) then { _bare pushBack _class; };
} forEach _own;
[_id, _asked >= 200 && { _lost isEqualTo [] } && { _newly isNotEqualTo [] } && { (_newly findIf { !("apc_tracked_02_cannon" in (toLowerANSI (_x select 0))) }) < 0 },
    format ["of %1 vehicles only the BTR-K counts as armed that did not before (%2), and none has lost a gun: %3", _asked, _newly, _lost]] call AIC_T_check;
if (_theirs isNotEqualTo []) then { diag_log text format ["AIC_TEST|%1|INFO|vehicles of other mods that count as armed now: %2", _id, _theirs] };
// (the scout version of the Nyx has none)
[_id, (_bare findIf { !("lt_01_scout" in (toLowerANSI _x)) }) < 0, format ["every tank, APC, anti-aircraft vehicle and gun carriage has a gun, but for %1", _bare]] call AIC_T_check;
