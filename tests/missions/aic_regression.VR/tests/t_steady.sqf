// a squad on a long way keeps marching when somebody shoots at it from far away
// (AIC_fnc_marchContact, setting "steadyMarch"). Three squads with the same way of
// 1000 m to a place they are to hold:
//   A  a machine gun team 350 m beside the way, setting on: marches through;
//   B  the same, setting off: ends the march at the first contact and creeps;
//      (A and B are told of the team at the same moment: left to themselves one of them may notice
//      nobody for minutes under fire, and then the setting has nothing to decide)
//   C  the team is 120 m beside the way and near from the start (AIC_MARCH_CONTACT, 250 m), setting on:
//      ends the march at once (the men take cover), and marches on when the enemy is gone.
// At the end A loses a man: that fire is aimed too well, the march ends.
// Nobody dies before that. Then what counts as contact. About 5 1/2 minutes, 7 at most.
private _id = "STEADY";
{ independent setFriend [_x, 0]; _x setFriend [independent, 0]; } forEach [west, east];
private _on = [west, [["cacheDistance", 0], ["fortifyObjectives", false], ["useQRF", false]]] call AIC_T_cmd;
private _off = [east, [["cacheDistance", 0], ["fortifyObjectives", false], ["useQRF", false], ["steadyMarch", false]]] call AIC_T_cmd;

private _lanes = [];
{
    _x params ["_name", "_c", "_dx", "_beside", "_ahead"];
    private _from = [_dx, -900] call AIC_T_at;
    private _to = _from vectorAdd [0, 1000, 0];
    _to = [_to select 0, _to select 1, 0];
    private _side = _c get "side";
    private _obj = [_c, _to, "Post " + _name, 100, 3, "MARKER"] call AIC_fnc_addObjective;
    _obj set ["owner", _side];
    private _g = [_side, _from, 8] call AIC_T_squad;
    private _e = createGroup [independent, true];
    { _e createUnit [_x, _from vectorAdd [_beside, _ahead + 6 * _forEachIndex, 0], [], 0, "NONE"]; } forEach ["I_Soldier_AR_F", "I_Soldier_AR_F", "I_Soldier_M_F"];
    { _x disableAI "PATH"; _x setDir 270; _x allowDamage false; _x addMagazines [(primaryWeaponMagazine _x) select 0, 6]; } forEach (units _e);
    _e setCombatMode "RED";
    private _lane = createHashMapFromArray [
        ["name", _name], ["c", _c], ["obj", _obj], ["g", _g], ["e", _e], ["from", _from], ["to", _to],
        ["shots", 0], ["shotAt", -1], ["ended", -1], ["again", -1], ["combat", 0], ["way", 0], ["at", -1], ["gone", -1], ["log", []]
    ];
    {
        _x allowDamage false;
        _x setVariable ["T_lane", _lane];
        _x addEventHandler ["Suppressed", {
            params ["_u"];
            private _l = _u getVariable "T_lane";
            _l set ["shots", (_l get "shots") + 1];
            if ((_l get "shotAt") < 0) then { _l set ["shotAt", time]; };
        }];
    } forEach (units _g);
    _lanes pushBack _lane;
} forEach [["A", _on, -2200, 350, 300], ["B", _off, 0, 350, 300], ["C", _on, 2200, 120, 150]];
sleep 1;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups; } forEach [_on, _off];
{
    [_x get "c", _x get "g", "DEFEND", (_x get "obj") get "pos", (_x get "obj") get "id", true] call AIC_fnc_issueOrder;
} forEach _lanes;
[_id, (_lanes findIf { !((_x get "g") getVariable ["AIC_marching", false]) }) < 0, "all three squads are on the march"] call AIC_T_check;
_lanes params ["_a", "_b", "_cc"];

private _t0 = time;
private _next = 0;
private _log = 0;
private _told = -1;
// (A needed 228 and 265 s for its way, before it was told of the team: time enough, or a slow march looks like one that ended)
while { time - _t0 < 360 && { (_a get "at") < 0 || { (_cc get "again") < 0 } } } do {
    sleep 0.5;
    {
        private _g = _x get "g";
        private _l = leader _g;
        private _m = _g getVariable ["AIC_marching", false];
        private _w = _l distance2D (_x get "from");
        // (what they do before the march would end anyway)
        if ((_x get "at") < 0) then {
            _x set ["way", _w];
            if (!_m && { (_x get "ended") < 0 }) then { _x set ["ended", time]; };
            if (behaviour _l isEqualTo "COMBAT") then { _x set ["combat", (_x get "combat") + 0.5]; };
            if (_w > 550) then { _x set ["at", time - _t0]; };
        };
        if (_m && { (_x get "gone") >= 0 } && { (_x get "again") < 0 }) then { _x set ["again", time]; };
        if (time >= _log) then { (_x get "log") pushBack format ["%1%2%3", round _w, ["", "m"] select _m, (behaviour _l) select [0, 1]]; };
    } forEach _lanes;
    // A and B know him now, and the engine's EnemyDetected has told of him (as the handler in AIC_fnc_attachGroupEHs does)
    if (_told < 0 && { time - _t0 > 20 }) then {
        _told = time;
        {
            private _g = _x get "g";
            { _g reveal [_x, 4]; } forEach (units (_x get "e"));
            ["engaged", [_g, false]] call AIC_fnc_groupEvent;
        } forEach [_a, _b];
    };
    // C: 20 s after the fight began the enemy is gone
    if ((_cc get "ended") >= 0 && { (_cc get "gone") < 0 } && { time - (_cc get "ended") > 20 }) then {
        _cc set ["gone", time];
        { deleteVehicle _x; } forEach (units (_cc get "e"));
    };
    if (time >= _log) then { _log = time + 15; };
    if (time >= _next) then {
        _next = time + 5;
        { [_x] call AIC_fnc_monitorOrders; } forEach [_on, _off];
        { private _l = leader (_x get "g"); { _x reveal [_l, 4]; } forEach (units (_x get "e")); } forEach _lanes;
    };
};
{
    diag_log text format ["AIC_TEST|%9|INFO|%1: %2 bullets close by, first after %3 s; march ended after %4 s, taken up again after %5 s; %6 m of the way, in COMBAT for %7 s; every 15 s (m on the march) %8",
        _x get "name", _x get "shots", round ((_x get "shotAt") - _t0), round ((_x get "ended") - _t0), round ((_x get "again") - _t0), round (_x get "way"), _x get "combat", (_x get "log") joinString " ", _id];
} forEach _lanes;

[_id, (_a get "shots") > 3 && { (_b get "shots") > 3 } && { (_cc get "shots") > 3 }, format ["all three were shot at (%1 bullets close by)", _lanes apply { _x get "shots" }]] call AIC_T_check;
// (one its leader was only told of is no contact at any distance, AIC_fnc_marchContact: the row says which of the two it was)
private _saw = selectMax ((units (_a get "e")) apply { ((leader (_a get "g")) targetKnowledge _x) param [2, -1] });
[_id, (_a get "at") >= 0 && { (_a get "ended") < 0 }, format ["A: fire from 350 m, marches on: 550 m after %1 s (its leader saw one of them %2)", round (_a get "at"), if (_saw > 0) then { format ["%1 s ago", round (time - _saw)] } else { "never" }]] call AIC_T_check;
[_id, (_b get "ended") >= 0 && { (_b get "way") < 0.8 * (_a get "way") || { (_b get "at") > 1.2 * (_a get "at") } }, format ["B: setting off, the march ends and the squad comes less far (%1 m; march ended after %2 s, both told of the enemy after %3 s)", round (_b get "way"), round ((_b get "ended") - _t0), round (_told - _t0)]] call AIC_T_check;
private _late = (_cc get "ended") - (_cc get "shotAt");
// (AIC_fnc_monitorOrders looks every 5 s here: two looks)
[_id, (_cc get "ended") >= 0 && { _late < 10 }, format ["C: enemy 120 m off, the march ends %1 s after the first bullet", _late toFixed 1]] call AIC_T_check;
private _wait = (_cc get "again") - (_cc get "gone");
[_id, (_cc get "again") >= 0 && { _wait < 60 }, format ["C: the enemy is gone, the squad marches on after %1 s", round _wait]] call AIC_T_check;

// --- A loses a man
private _g = _a get "g";
if !(_g getVariable ["AIC_marching", false]) then { [_g, true] call AIC_fnc_setMarch; };
private _man = (units _g) select -1;
_man allowDamage true;
_man setDamage 1;
sleep 2;
[_id, !(_g getVariable ["AIC_marching", false]) && { (leader _g) checkAIFeature "AUTOCOMBAT" }, "A: a man killed, the march ends at once"] call AIC_T_check;

// --- what is contact and what is not, for a squad that only looks north
private _p = [3400, -3400] call AIC_T_at;
private _d = [west, _p, 4] call AIC_T_squad;
_d setCombatMode "BLUE";
_d setFormDir 0;
{ _x setDir 0; _x disableAI "PATH"; _x allowDamage false; } forEach (units _d);
private _fnc_calm = { params ["_v"]; { _x disableAI "ALL"; _x allowDamage false; } forEach (crew _v); };
private _fnc_seen = {
    params ["_o"];
    private _until = time + 15;
    waitUntil { sleep 0.5; (leader _d) reveal [_o, 4]; ((leader _d) targetKnowledge _o) params ["", "", ["_s", -1]]; _s > 0 || { time > _until } };
    round (((leader _d) targetKnowledge _o) param [2, -1])
};
private _far = [independent, _p vectorAdd [0, 300, 0], 1] call AIC_T_squad;
[leader _far] call _fnc_calm;
private _s1 = [leader _far] call _fnc_seen;
private _rifle = [_d] call AIC_fnc_marchContact;
(["I_MRAP_03_hmg_F", _p vectorAdd [20, 400, 0]] call AIC_T_veh) params ["_car", "_carG"];
[_car] call _fnc_calm;
private _s2 = [_car] call _fnc_seen;
private _gun = [_d] call AIC_fnc_marchContact;
[_id, _s1 > 0 && { _s2 > 0 } && { !_rifle } && { _gun }, format ["a rifleman 300 m off is no contact (%1), a gun car 400 m off behind the rifleman is one (%2; seen at %3 and %4 s)", _rifle, _gun, _s1, _s2]] call AIC_T_check;
{ deleteVehicle _x; } forEach ((units _far) + (crew _car) + [_car]);
private _drone = createVehicle ["I_UAV_01_F", _p vectorAdd [0, 60, 30], [], 0, "FLY"];
private _dg = createVehicleCrew _drone;
_drone allowDamage false;
private _s3 = [_drone] call _fnc_seen;
private _over = [_d] call AIC_fnc_marchContact;
[_id, !_over, format ["a small drone overhead is none (seen at %1 s)", _s3]] call AIC_T_check;
{ deleteVehicle _x; } forEach ((crew _drone) + [_drone]);
// (as the handler does when somebody shoots from 40 m)
_d setVariable ["AIC_closeAt", time];
[_id, [_d] call AIC_fnc_marchContact, "shots from close by are contact, whoever it was"] call AIC_T_check;
// and the handler hears such a shot although the squad was hit from far away a moment ago
[_on] call AIC_fnc_registerGroups;
private _near = [independent, _p vectorAdd [25, 25, 0], 1] call AIC_T_squad;
private _shooter = leader _near;
{ _shooter disableAI _x; } forEach ["PATH", "TARGET", "AUTOTARGET"];
_shooter allowDamage false;
sleep 1;
_d setVariable ["AIC_closeAt", nil];
_t0 = time;
while { time - _t0 < 10 && { (_d getVariable ["AIC_closeAt", -1]) < 0 } } do {
    _d setVariable ["AIC_hitAt", time];
    _shooter forceWeaponFire [currentMuzzle _shooter, "Single"];
    sleep 0.5;
};
[_id, (_d getVariable ["AIC_closeAt", -1]) >= 0, format ["a shot from 35 m is noted right after a hit from far away (after %1 s)", round (time - _t0)]] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _near);

// and an enemy seen close by is contact although another one was seen far away a moment ago: a man of
// his own, on the march, looks north and sees one 120 m off. When the engine tells of him (EnemyDetected;
// this handler comes after the mod's own) and he is real contact, the march has to be over at once.
// No reveal, the man has to see him himself. Three tries; without any such event nothing is judged
private _w = [west, [-3400, -3400] call AIC_T_at, 1] call AIC_T_squad;
private _lone = leader _w;
_w setCombatMode "BLUE";
_w setFormDir 0;
_lone setDir 0;
_lone disableAI "PATH";
_lone allowDamage false;
sleep 1;
[_on] call AIC_fnc_registerGroups;
private _recW = (_on get "groupData") getOrDefault [hashValue _w, createHashMap];
_recW set ["task", "DEFEND"];
AIC_T_seenW = [];
_w addEventHandler ["EnemyDetected", {
    params ["_g"];
    AIC_T_seenW pushBack [[_g] call AIC_fnc_marchContact, _g getVariable ["AIC_marching", false]];
}];
private _marches = true;
for "_try" from 1 to 3 do {
    if ((AIC_T_seenW findIf { _x select 0 }) >= 0) then { break };
    { _w setVariable [_x, nil]; } forEach ["AIC_closeAt", "AIC_lossAt", "AIC_hitAt"];
    [_w, true] call AIC_fnc_setMarch;
    _marches = _marches && { _w getVariable ["AIC_marching", false] };
    // (as if one far away had been seen just now, again and again)
    _w setVariable ["AIC_seenAt", time];
    private _one = [independent, (getPosATL _lone) vectorAdd [0, 120, 0], 1] call AIC_T_squad;
    _one setCombatMode "BLUE";
    { _x disableAI "ALL"; _x allowDamage false; } forEach (units _one);
    _t0 = time;
    while { time - _t0 < 20 && { (AIC_T_seenW findIf { _x select 0 }) < 0 } } do {
        _w setVariable ["AIC_seenAt", time];
        sleep 0.5;
    };
    { deleteVehicle _x; } forEach (units _one);
    sleep 1;
};
private _real = AIC_T_seenW select { _x select 0 };
if (_real isEqualTo []) then {
    [_id, format ["he did not see one 120 m off by himself in three tries, nothing to judge (events [contact, still on the march]: %1)", AIC_T_seenW]] call AIC_T_skip;
} else {
    [_id, _marches && { (_real findIf { _x select 1 }) < 0 }, format ["an enemy seen 120 m off ends the march right after one was seen far away (events [contact, still on the march]: %1)", AIC_T_seenW]] call AIC_T_check;
};
AIC_T_seenW = nil;
{ deleteVehicle _x; } forEach (units _w);
