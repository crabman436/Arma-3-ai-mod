/*
 * Name: AIC_fnc_manRole
 * Description:
 *   What a man is in his squad, by what he carries and is trained for. Used
 *   to give each man of a garrison the place he is of most use at
 *   (AIC_fnc_garrisonBuildings, AIC_fnc_manGun, setting "rolePosts").
 *
 * Parameters:
 *   0: OBJECT - the man
 *
 * Returns:
 *   STRING - "MEDIC", "LAUNCHER" (against vehicles or aircraft), "MG",
 *            "MARKSMAN" or "RIFLE"
 *
 * Example:
 *   private _role = [_man] call AIC_fnc_manRole;
 */

params [["_man", objNull, [objNull]]];

if (_man getUnitTrait "medic") exitWith {"MEDIC"};
if (secondaryWeapon _man isNotEqualTo "") exitWith {"LAUNCHER"};
private _weapon = primaryWeapon _man;
if (_weapon isEqualTo "") exitWith {"RIFLE"};
switch (([_weapon] call BIS_fnc_itemType) select 1) do {
    case "MachineGun": {"MG"};
    case "SniperRifle": {"MARKSMAN"};
    // (some marksmen and machine gunners carry what the game counts as a rifle)
    default {["RIFLE", "MARKSMAN", "MG"] select (1 + (["marksman", "machinegunner"] find (toLowerANSI getText (configOf _man >> "role"))))};
}
