class CfgVehicles
{
    class Logic;
    class Module_F: Logic
    {
        class AttributesBase
        {
            class Edit;
            class Combo;
            class Checkbox;
            class ModuleDescription;
        };
        class ModuleDescription;
    };

    // ------------------------------------------------------------------
    // AI Commander: one AI general for a whole side
    // ------------------------------------------------------------------
    class AIC_ModuleCommander: Module_F
    {
        scope = 2;
        scopeCurator = 0;
        displayName = "AI Commander";
        category = "AIC_Modules";
        function = "AIC_fnc_moduleCommander";
        functionPriority = 2;      // after objective modules (priority 1)
        isGlobal = 0;              // server only
        isTriggerActivated = 1;
        isDisposable = 0;
        is3DEN = 0;

        class Attributes: AttributesBase
        {
            class HeadingBasics
            {
                data = "AttributeSystemSubcategory";
                control = "SubCategory";
                displayName = "The battle";
                title = "The battle";
                description = "";
            };
            class Side: Combo
            {
                property = "AIC_ModuleCommander_Side";
                displayName = "Side";
                tooltip = "Side this AI general commands: all its AI groups, except groups with a player in them and groups with variable AIC_exclude = true. A side has one general: the settings of a second module for the same side are ignored.";
                typeName = "NUMBER";
                defaultValue = "1";
                class Values
                {
                    class West  { name = "BLUFOR";      value = 0; };
                    class East  { name = "OPFOR";       value = 1; default = 1; };
                    class Indep { name = "INDEPENDENT"; value = 2; };
                };
            };
            class Preset: Combo
            {
                property = "AIC_ModuleCommander_Preset";
                displayName = "Preset";
                tooltip = "Fills in fields you have left as they were; a field you have changed keeps your value. Small battle: no Auto objectives, no Manage garrisons, no Dig in; set Aggression yourself, 0.7 or more suits it. Large battle: he thinks every 45 s. Defence only: he holds his places, takes back lost ones and attacks nothing else.";
                typeName = "NUMBER";
                defaultValue = "0";
                class Values
                {
                    class None    { name = "None";                                     value = 0; default = 1; };
                    class Small   { name = "Small battle (3 or 4 squads a side)";      value = 1; };
                    class Large   { name = "Large battle (60 groups a side or more)";  value = 2; };
                    class Defence { name = "Defence only";                             value = 3; };
                };
            };
            class Aggression: Edit
            {
                property = "AIC_ModuleCommander_Aggression";
                displayName = "Aggression";
                tooltip = "0..1. At 0 the general keeps two thirds of his ground forces back and soon turns to defence. At 1 he keeps one third back, attacks sooner, and also without the usual two to one advantage.";
                typeName = "NUMBER";
                defaultValue = "0.5";
            };
            class AutoObjectives: Checkbox
            {
                property = "AIC_ModuleCommander_AutoObjectives";
                displayName = "Auto objectives";
                tooltip = "Add the towns, villages and airports nearest to the general's HQ as objectives (at most 12). Off: he fights only for objective modules, aic_obj markers and his bases.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class ManageGarrisons: Checkbox
            {
                property = "AIC_ModuleCommander_ManageGarrisons";
                displayName = "Manage garrisons";
                tooltip = "Every town and base the side holds keeps a garrison, and bases refill towns whose troops were sent elsewhere. Off: one reserve defends the HQ, the other groups attack or patrol, and there are no quick-reaction forces.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class ReportToPlayers: Checkbox
            {
                property = "AIC_ModuleCommander_ReportToPlayers";
                displayName = "Report to players";
                tooltip = "Send short HQ reports in side chat to the players of this side: attacks, places won and lost, fire missions. Off: no messages.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class DebugMarkers: Checkbox
            {
                property = "AIC_ModuleCommander_DebugMarkers";
                displayName = "Debug markers";
                tooltip = "For testing: draw what the general knows and orders (objectives, threats, groups) on the map. Every player sees it, the enemy too.";
                typeName = "BOOL";
                defaultValue = "false";
            };
            class HeadingFighting
            {
                data = "AttributeSystemSubcategory";
                control = "SubCategory";
                displayName = "How he fights";
                title = "How he fights";
                description = "";
            };
            class UseArtillery: Checkbox
            {
                property = "AIC_ModuleCommander_UseArtillery";
                displayName = "Use artillery";
                tooltip = "Let the general fire his artillery and mortars: high explosive, smoke for assaults, flares at night. Off: they get no fire orders.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseAir: Checkbox
            {
                property = "AIC_ModuleCommander_UseAir";
                displayName = "Use aircraft";
                tooltip = "Let the general use helicopters and planes: air strikes, rides for infantry, paradrops and airlifts. Off: they get none of these jobs, infantry still rides in trucks and APCs.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class StagedAssaults: Checkbox
            {
                property = "AIC_ModuleCommander_StagedAssaults";
                displayName = "Staged assaults";
                tooltip = "Groups attacking an objective first gather in an assembly area and then go in together on a broad front, with vehicles and a machine-gun team firing in support. Off: each group attacks on its own as soon as it gets there.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseRecon: Checkbox
            {
                property = "AIC_ModuleCommander_UseRecon";
                displayName = "Reconnaissance";
                tooltip = "Before attacking an important place nobody has looked at lately, the general sends a small group to watch it. Off: he attacks on what he knows.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseQRF: Checkbox
            {
                property = "AIC_ModuleCommander_UseQRF";
                displayName = "Quick-reaction forces";
                tooltip = "Each base with at least two motorised or mechanised groups keeps the best one ready for attacks on held places within 5 km; it returns when the threat is gone. Needs Manage garrisons. Off: these groups are ordinary garrison troops.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseMorale: Checkbox
            {
                property = "AIC_ModuleCommander_UseMorale";
                displayName = "Morale";
                tooltip = "Losses and a fallen leader shake a group, rest in a held place restores it. Shaken groups are not sent on new attacks, broken ones fall back and stay out of the fight for 10 minutes. Off: groups fight on until they are down to 30 % strength, then retreat.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class DynamicSquads: Checkbox
            {
                property = "AIC_ModuleCommander_DynamicSquads";
                displayName = "Dynamic squads";
                tooltip = "A squad too big for one vehicle splits into teams that each get a ride, and a big squad splits into two teams near its target, one going round the flank. Teams join up again. Off: squads always stay whole, and one that fits no vehicle walks.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class ReplanOnContact: Checkbox
            {
                property = "AIC_ModuleCommander_ReplanOnContact";
                displayName = "Replan on contact";
                tooltip = "When a group meets the enemy or is shot down to the strength at which it retreats, the general thinks again within seconds. Off: he waits for the next think interval.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class HeadingPlaces
            {
                data = "AttributeSystemSubcategory";
                control = "SubCategory";
                displayName = "Places, vehicles and supply";
                title = "Places, vehicles and supply";
                description = "";
            };
            class FortifyObjectives: Checkbox
            {
                property = "AIC_ModuleCommander_FortifyObjectives";
                displayName = "Dig in at held places";
                tooltip = "Every place held for two minutes with no enemy near is fortified: roadblocks, machine-gun and AT nests; bases and airfields also get AA, a watchtower and a repair, fuel and ammo point. What the side holds when the mission starts is ready at once. Off: nothing is built.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class GarrisonManStatics: Checkbox
            {
                property = "AIC_ModuleCommander_GarrisonManStatics";
                displayName = "Garrisons man static weapons";
                tooltip = "Up to half of an infantry garrison mans empty static weapons near it (not mortars). Off: the guns stay empty.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class SpreadGroups: Checkbox
            {
                property = "AIC_ModuleCommander_SpreadGroups";
                displayName = "Spread groups";
                tooltip = "Three or more infantry groups within 70 m of each other are walked apart, unless they are in contact or taking up positions. Off: they are left as they are.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseVehicleParks: Checkbox
            {
                property = "AIC_ModuleCommander_UseVehicleParks";
                displayName = "Vehicle parks at bases";
                tooltip = "Vehicles that are not on guard are parked with their engines off, helicopters in a helicopter park. Off: armed vehicles at a base stand at its approaches like those of a town.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseTransport: Checkbox
            {
                property = "AIC_ModuleCommander_UseTransport";
                displayName = "Use transport";
                tooltip = "Infantry ordered more than 1200 m away gets a ride in a free truck, APC, helicopter or plane. Off: it walks.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseParadrop: Checkbox
            {
                property = "AIC_ModuleCommander_UseParadrop";
                displayName = "Paradrops";
                tooltip = "Transport planes and VTOLs standing at a held airfield fly squads on long trips and drop them by parachute (provided) short of the target. Needs Use transport and Use aircraft. Off: no paradrops.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class SplitPassengers: Checkbox
            {
                property = "AIC_ModuleCommander_SplitPassengers";
                displayName = "Split passengers from crews";
                tooltip = "A squad placed in the same group as a truck or helicopter crew becomes a group of its own, so it can be flown in and fight as a unit while the vehicle leaves. Off: crew and squad stay one group. Groups with variable AIC_noSplit = true are left alone.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseSupplyTrucks: Checkbox
            {
                property = "AIC_ModuleCommander_UseSupplyTrucks";
                displayName = "Use supply trucks";
                tooltip = "Repair, fuel and ammo trucks drive to vehicles that cannot come to them, and to aircraft. Off: the trucks stay at their base and only serve vehicles that drive to them.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class HeadingServer
            {
                data = "AttributeSystemSubcategory";
                control = "SubCategory";
                displayName = "Server load";
                title = "Server load";
                description = "";
            };
            class LoopInterval: Edit
            {
                property = "AIC_ModuleCommander_LoopInterval";
                displayName = "Think interval (s)";
                tooltip = "Seconds between two decisions of the general (minimum 5). Less makes him react faster and costs more server time.";
                typeName = "NUMBER";
                defaultValue = "30";
            };
            class ManageDynSim: Checkbox
            {
                property = "AIC_ModuleCommander_ManageDynSim";
                displayName = "Manage dynamic simulation";
                tooltip = "Freeze settled groups with dynamic simulation while no player and no enemy is near, and wake them when they are needed, so very large armies run without lag. Off: every group is simulated all the time. Groups with variable AIC_noDynSim = true are never touched.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class UseHeadlessClients: Checkbox
            {
                property = "AIC_ModuleCommander_UseHeadlessClients";
                displayName = "Headless clients";
                tooltip = "Hand infantry and ground vehicle groups to connected headless clients, so their AI runs on other CPU cores. The general stays on the server. Off: all groups stay on the server. Makes no difference without headless clients.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class ManageCleanup: Checkbox
            {
                property = "AIC_ModuleCommander_ManageCleanup";
                displayName = "Manage cleanup";
                tooltip = "Delete empty groups, and bodies and wrecks of this side once they have been dead for 300 s with no player within 500 m. Objects and groups with variable AIC_keep = true are kept. Off: everything stays, for example because another script cleans up.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class HeadingFurther
            {
                data = "AttributeSystemSubcategory";
                control = "SubCategory";
                displayName = "Everything else";
                title = "Everything else";
                description = "";
            };
            class UseJev: Checkbox
            {
                property = "AIC_ModuleCommander_UseJev";
                displayName = "Use Jev decision model";
                tooltip = "Ask the Jev decision model for judgment calls (needs the aic_jev extension and a TypeSafe API key). Off, or without them: the general decides by his own rules alone.";
                typeName = "BOOL";
                defaultValue = "true";
            };
            class JevWeight: Edit
            {
                property = "AIC_ModuleCommander_JevWeight";
                displayName = "Jev weight";
                tooltip = "0..1 - how far the general follows the model's advice: 0 = ignore, 1 = follow fully.";
                typeName = "NUMBER";
                defaultValue = "0.6";
            };
            class FurtherSettings: Edit
            {
                control = "EditMulti5";
                property = "AIC_ModuleCommander_FurtherSettings";
                displayName = "Further settings";
                tooltip = "Any other setting of the README, as name = value, divided by commas or one a line. Example: feints = false, transportMinDistance = 800. They win over the fields above and the preset. A wrong name is reported in the preview and in the log.";
                typeName = "STRING";
                defaultValue = "''";
            };
            class ModuleDescription: ModuleDescription {};
        };

        class ModuleDescription: ModuleDescription
        {
            description = "Creates an AI general that commands every AI group of the chosen side. Sync 'AI Commander Objective' modules to add objectives. Sync a trigger to delay activation; deactivating the trigger removes the commander. Groups with variable AIC_exclude = true are ignored.";
            sync[] = {"AIC_ModuleObjective"};
            class AIC_ModuleObjective
            {
                description = "Objective the general will try to capture or hold.";
                side = 7;
                optional = 1;
                duplicate = 1;
                synced[] = {};
            };
        };
    };

    // ------------------------------------------------------------------
    // AI Commander Objective
    // ------------------------------------------------------------------
    class AIC_ModuleObjective: Module_F
    {
        scope = 2;
        scopeCurator = 0;
        displayName = "AI Commander Objective";
        category = "AIC_Modules";
        function = "AIC_fnc_moduleObjective";
        functionPriority = 1;      // before commander modules
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;

        class Attributes: AttributesBase
        {
            class Name: Edit
            {
                property = "AIC_ModuleObjective_Name";
                displayName = "Name";
                tooltip = "Name used in reports and markers. Empty = Objective 1, 2 and so on.";
                typeName = "STRING";
                defaultValue = "''";
            };
            class Radius: Edit
            {
                property = "AIC_ModuleObjective_Radius";
                displayName = "Radius (m)";
                tooltip = "A side holds the place while it has more than twice as many men as all others within this distance of the module; taking it needs at least three. 0 = the general's default (300 m).";
                typeName = "NUMBER";
                defaultValue = "300";
            };
            class Priority: Edit
            {
                property = "AIC_ModuleObjective_Priority";
                displayName = "Priority";
                tooltip = "How much the place is worth: 1 = village, 2 = city, 3 = capital. A higher value draws more forces; from 2 on it is scouted before an attack.";
                typeName = "NUMBER";
                defaultValue = "2";
            };
            class Garrison: Edit
            {
                property = "AIC_ModuleObjective_Garrison";
                displayName = "Garrison power";
                tooltip = "Strength the general keeps here while he holds the place: about 1 per soldier, 3 per armed car, 6 per APC, 10 per tank. 0 = automatic: 8 x priority, twice 8 for a base. Enemies near by raise it.";
                typeName = "NUMBER";
                defaultValue = "0";
            };
            class IsBase: Checkbox
            {
                property = "AIC_ModuleObjective_IsBase";
                displayName = "Base / staging area";
                tooltip = "A base of the side that holds it: a small guard stays, all other groups here are a reserve the general sends where they are needed. It is his headquarters if he has no marker aic_base_west, _east or _guer and more of his groups stand here than at another base. Off: an ordinary objective with a garrison.";
                typeName = "BOOL";
                defaultValue = "false";
            };
            class ModuleDescription: ModuleDescription {};
        };

        class ModuleDescription: ModuleDescription
        {
            description = "Marks a position as an objective for every AI Commander. The module position is the objective centre. Tick 'Base / staging area' to make it a reserve base whose groups reinforce other objectives.";
            position = 1;
        };
    };

    // ------------------------------------------------------------------
    // For Zeus only: the commander is asked to attack the place next
    // ------------------------------------------------------------------
    class AIC_ModuleAttackNext: Module_F
    {
        scope = 1;
        scopeCurator = 2;
        displayName = "Attack here next (AI Commander)";
        category = "AIC_Modules";
        function = "AIC_fnc_moduleAttackNext";
        functionPriority = 3;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 1;
        is3DEN = 0;
    };
};
