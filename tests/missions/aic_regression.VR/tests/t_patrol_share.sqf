// how many squads of a place patrol (setting "garrisonPatrols"): towns of two, three, four and eight squads. With 3 the
// town of four has one patrol and three squads at its posts, the one of two has none; with 7 the town of eight has one
// too; with 0 every second squad goes. In a town of three armed cars and one squad a car patrols and the squad
// holds the place. Two tanks and two squads: a squad patrols, in whatever order they are dealt with. After an alarm the
// patrol of the town of four goes out again, the one of the town of two stays in, and so does the only squad beside
// three cars.
private _id = "PATROLSHARE";
private _c = [west, [
    ["garrisonPatrols", 3], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["garrisonMovesPerCycle", 0], ["useAir", false], ["useTransport", false], ["useQRF", false],
    ["useMorale", false], ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["dynamicSquads", false],
    ["cacheDistance", 0], ["manageDynSim", false], ["fortifyObjectives", false], ["replanOnContact", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
// [name, where, squads on foot, vehicles, of this class]
private _towns = [["PsTwo", [-2500, -2000], 2, 0], ["PsThree", [-2500, 500], 3, 0], ["PsFour", [0, -2000], 4, 0], ["PsEight", [0, 500], 8, 0], ["PsCars", [2500, -2000], 1, 3], ["PsTanks", [2500, 500], 2, 2, "B_MBT_01_cannon_F"]] apply {
    _x params ["_name", "_at", "_foot", "_cars", ["_class", "B_MRAP_01_hmg_F"]];
    private _pos = _at call AIC_T_at;
    private _o = [_c, _pos, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["prevOwner", west], ["urban", false], ["estPower", 0]];
    private _groups = [];
    for "_i" from 1 to _foot do { _groups pushBack ([west, _pos getPos [60, 360 * _i / _foot], 4] call AIC_T_squad) };
    for "_i" from 1 to _cars do {
        private _v = createVehicle [_class, _pos getPos [100, 120 * _i], [], 0, "NONE"];
        _groups pushBack (createVehicleCrew _v);
    };
    [_o, _groups]
};
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _all = [];
{ _all append (_x select 1) } forEach _towns;
private _types = _all apply { (_x call _fnc_rec) getOrDefault ["type", ""] };
[_id, ({ _x isEqualTo "INF" } count _types) == 20 && { ({ _x isEqualTo "MOTOR" } count _types) == 3 } && { ({ _x isEqualTo "ARMOR" } count _types) == 2 }, format ["setup: 20 squads, 3 armed cars and 2 tanks (%1)", _types]] call AIC_T_check;

private _fnc_tasks = { ((_towns select _this) select 1) apply { (_x call _fnc_rec) getOrDefault ["task", ""] } };
// all without a task, one cycle -> patrols in each town, and how many squads have neither order
private _fnc_deal = {
    _set set ["garrisonPatrols", _this];
    { [_x call _fnc_rec] call AIC_fnc_setIdle } forEach _all;
    [_c] call AIC_fnc_garrisonCycle;
    private _n = [];
    private _none = 0;
    {
        private _t = _forEachIndex call _fnc_tasks;
        _n pushBack ({ _x isEqualTo "PATROL" } count _t);
        _none = _none + ({ !(_x in ["PATROL", "DEFEND"]) } count _t);
    } forEach _towns;
    [_n, _none]
};
private _r = 3 call _fnc_deal;
[_id, _r isEqualTo [[0, 1, 1, 2, 1, 1], 0], format ["3: patrols in the towns of 2, 3, 4 and 8 squads, of 3 cars and a squad and of 2 tanks and 2 squads: %1, without an order %2", _r select 0, _r select 1]] call AIC_T_check;
private _t = 4 call _fnc_tasks;
[_id, (_t select 0) isEqualTo "DEFEND", format ["a car goes, the only squad holds the place (squad, cars: %1)", _t]] call AIC_T_check;
_r = 7 call _fnc_deal;
[_id, ((_r select 0) select [0, 4]) isEqualTo [0, 1, 1, 1], format ["7: the town of eight has one patrol too (%1)", _r select 0]] call AIC_T_check;
_r = 0 call _fnc_deal;
[_id, ((_r select 0) select [0, 4]) isEqualTo [1, 1, 2, 4], format ["0: every second squad patrols (%1)", _r select 0]] call AIC_T_check;

// --- an alarm is over: one squad of each town came in from its patrol ----------------------------------------
private _fnc_over = {
    _set set ["garrisonPatrols", _this];
    [0, 2, 4] apply {
        private _groups = (_towns select _x) select 1;
        private _home = ((_towns select _x) select 0) get "id";
        {
            private _rec = _x call _fnc_rec;
            { _rec set _x } forEach [["task", "DEFEND"], ["objective", _home], ["home", _home], ["standTo", false], ["lastEngaged", -1e6]];
        } forEach _groups;
        private _rec = (_groups select 0) call _fnc_rec;
        { _rec set _x } forEach [["standTo", true], ["standToFrom", "PATROL"]];
        [_c] call AIC_fnc_garrisonCycle;
        [_rec getOrDefault ["task", ""], _rec getOrDefault ["standTo", false]]
    }
};
_r = 3 call _fnc_over;
[_id, _r isEqualTo [["DEFEND", false], ["PATROL", false], ["DEFEND", false]], format ["the alarm is over: in the town of two the patrol stays in, in the town of four it goes out again, the squad beside three cars stays in (order, still stands to: %1)", _r]] call AIC_T_check;
_r = 0 call _fnc_over;
[_id, _r isEqualTo [["PATROL", false], ["PATROL", false], ["PATROL", false]], format ["0: it goes out again in all three (%1)", _r]] call AIC_T_check;
