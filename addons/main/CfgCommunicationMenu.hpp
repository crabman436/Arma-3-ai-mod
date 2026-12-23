// entries of the support menu (keys 0-8) of a player who leads a squad on the side of a commander
// with guns: AIC_fnc_playerMenu adds them, AIC_fnc_playerFire answers. _pos is where he points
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
};
