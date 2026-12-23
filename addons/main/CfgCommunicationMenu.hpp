// what a player who leads a squad can ask the commander of his side for in the support menu (keys
// 0-8): AIC_fnc_playerMenu adds the entries, AIC_fnc_playerFire, AIC_fnc_playerTruck and AIC_fnc_playerJob answer.
// _pos is where he points
class CfgCommunicationMenu
{
    class AIC_FireHE
    {
        text = "Artillery fire (AI Commander)";
        submenu = "";
        expression = "[_pos, 'HE'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\artillery_ca.paa";
        iconText = "";
        cursor = "\a3\Ui_f\data\IGUI\Cfg\Cursors\iconCursorSupport_ca.paa";
        enable = "cursorOnGround";
        removeAfterExpressionCall = 0;
    };
    class AIC_FireSmoke: AIC_FireHE
    {
        text = "Smoke screen (AI Commander)";
        expression = "[_pos, 'SMOKE'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\mortar_ca.paa";
    };
    class AIC_TruckRide: AIC_FireHE
    {
        text = "Truck ride to this place (AI Commander)";
        expression = "[_pos, 'RIDE'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\transport_ca.paa";
    };
    class AIC_TruckAmmo: AIC_FireHE
    {
        text = "Ammunition truck to me (AI Commander)";
        expression = "[getPosATL player, 'AMMO'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\supplydrop_ca.paa";
        cursor = "";
        enable = "1";
    };
    class AIC_TruckMedic: AIC_TruckAmmo
    {
        text = "Medical truck to me (AI Commander)";
        expression = "[getPosATL player, 'MEDIC'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\instructor_ca.paa";
    };
    class AIC_Job: AIC_TruckAmmo
    {
        text = "What can my squad do? (AI Commander)";
        expression = "[getPosATL player, 'JOB'] call AIC_fnc_playerAsk";
        icon = "\a3\Ui_f\data\GUI\Cfg\CommunicationMenu\call_ca.paa";
    };
};
