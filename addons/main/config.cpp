class CfgPatches
{
    class AIC_main
    {
        name = "AI Commander";
        author = "AIC";
        url = "";
        units[] = {"AIC_ModuleCommander", "AIC_ModuleObjective", "AIC_ModuleAttackNext"};
        weapons[] = {};
        requiredVersion = 2.18;
        requiredAddons[] = {"A3_Modules_F"};
    };
};

class CfgFactionClasses
{
    class NO_CATEGORY;
    class AIC_Modules: NO_CATEGORY
    {
        displayName = "AI Commander";
    };
};

#include "CfgFunctions.hpp"
#include "CfgVehicles.hpp"
#include "Cfg3DEN.hpp"
#include "CfgCommunicationMenu.hpp"

// remote calls between the server, headless clients and players (each function also
// checks who sent it); a mission in whitelist mode must allow them too.
// No class Commands: AIC sends switchMove, deleteGroup and sideChat from the
// server only, which these rules do not restrict; an entry here would only
// let any client send them to everybody (tests/lint-sqf.py checks this)
class CfgRemoteExec
{
    class Functions
    {
        class AIC_fnc_execCmd { allowedTargets = 0; jip = 0; };
        class AIC_fnc_groupEvent { allowedTargets = 2; jip = 0; };
        class AIC_fnc_hcReport { allowedTargets = 2; jip = 0; };
        class AIC_fnc_zeusOrder { allowedTargets = 2; jip = 0; };
        class AIC_fnc_playerFire { allowedTargets = 2; jip = 0; };
        class AIC_fnc_playerJob { allowedTargets = 2; jip = 0; };
        class AIC_fnc_playerTruck { allowedTargets = 2; jip = 0; };
        class AIC_fnc_playerLook { allowedTargets = 1; jip = 0; };
        class AIC_fnc_playerSeen { allowedTargets = 2; jip = 0; };
        class AIC_fnc_playerMap { allowedTargets = 1; jip = 0; };
        class AIC_fnc_playerMenu { allowedTargets = 1; jip = 0; };
    };
};
