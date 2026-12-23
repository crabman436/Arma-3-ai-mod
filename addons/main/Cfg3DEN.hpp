// The editor: a field for every group, instead of a line of code in its leader's init
class Cfg3DEN
{
    class Group
    {
        class AttributeCategories
        {
            class AIC_Group
            {
                displayName = "AI Commander";
                collapsed = 1;
                class Attributes
                {
                    class AIC_groupRole
                    {
                        property = "AIC_groupRole";
                        control = "Combo";
                        displayName = "Orders";
                        tooltip = "What the general of this side may do with the group. Holds here: it defends the place where it stands and joins no attack. Left alone: he gives it no orders at all. A group with a player in it never gets any.";
                        expression = "if (_value > 0) then { _this setVariable [['AIC_hold', 'AIC_exclude'] select (_value > 1), true, true]; };";
                        typeName = "NUMBER";
                        defaultValue = "0";
                        class Values
                        {
                            class Command { name = "Under command"; value = 0; default = 1; };
                            class Hold    { name = "Holds here";    value = 1; };
                            class Exclude { name = "Left alone";    value = 2; };
                        };
                    };
                };
            };
        };
    };
};
