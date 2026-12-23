/*
    Function: AIC_fnc_presetSettings

    Description:
        The settings of a preset, for the field "Preset" of the AI Commander
        module and for scripts:
          "SMALL"   - three or four squads a side: only the places that were
                      placed, no garrisons, nothing is built
          "LARGE"   - 60 groups a side and more: he thinks less often, so the
                      server has time for the fighting
          "DEFENCE" - he holds what he has and takes back what he loses, and
                      attacks nothing else ("defendOnly")

    Parameters:
        0: STRING or NUMBER - name, or its number in the module (1, 2, 3)

    Returns:
        HASHMAP - settings (empty: no such preset)

    Example:
        [east, ["DEFENCE"] call AIC_fnc_presetSettings] call AIC_fnc_createCommander;
*/

params [["_preset", "", ["", 0]]];

if (_preset isEqualType 0) then { _preset = ["", "SMALL", "LARGE", "DEFENCE"] param [round _preset, ""]; };

createHashMapFromArray (switch (toUpperANSI _preset) do {
    case "SMALL": { [["autoObjectives", false], ["manageGarrisons", false], ["fortifyObjectives", false]] };
    case "LARGE": { [["loopInterval", 45], ["replanMinInterval", 20]] };
    case "DEFENCE": { [["defendOnly", true], ["plannedWithdrawal", false]] };
    default { [] };
})
