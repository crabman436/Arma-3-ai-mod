class CfgFunctions
{
    class AIC
    {
        tag = "AIC";

        class core
        {
            file = "\z\aic\addons\main\functions\core";
            class preInit { preInit = 1; };
            class createCommander {};
            class removeCommander {};
            class getCommander {};
            class getSetting {};
            class defaultSettings {};
            class commanderLoop {};
            class commanderCycle {};
            class requestReplan {};
            class log {};
            class moduleCommander {};
            class moduleObjective {};
            class moduleAttr {};
        };

        class groups
        {
            file = "\z\aic\addons\main\functions\groups";
            class registerGroups {};
            class classifyGroup {};
            class driverOf {};
            class vehicleOf {};
            class newGroupRecord {};
            class refillGroup {};
            class splitPassengers {};
            class splitGroup {};
            class teamCycle {};
            class spreadCycle {};
            class groupPower {};
            class updateGroups {};
            class joinRemnants {};
            class manHit {};
            class manDown {};
            class manUp {};
            class treatMan {};
            class carryMan {};
            class woundedCycle {};
            class truckGivenUp {};
            class woundedPoint {};
            class manSurrender {};
            class surrenderCycle {};
            class availableGroups {};
            class attachGroupEHs {};
            class groupEngaged {};
            class groupLost {};
            class vehicleType {};
            class vehicleWeapons {};
            class vehicleArmament {};
            class isAntiAir {};
            class scoutDrone {};
            class hasCombatAmmo {};
            class isCombatMag {};
            class groupLeader {};
            class squadSize {};
        };

        class intel
        {
            file = "\z\aic\addons\main\functions\intel";
            class gatherIntel {};
            class hostileTargets {};
            class scanGround {};
            class unseen {};
            class enemyWithin {};
            class clusterThreats {};
            class collectObjectives {};
            class addObjective {};
            class getObjective {};
            class nearestThreat {};
            class enemyPlaces {};
            class updateObjectives {};
        };

        class strategy
        {
            file = "\z\aic\addons\main\functions\strategy";
            class determineStance {};
            class operationCycle {};
            class pursuitCycle {};
            class huntCycle {};
            class fleeingEnemies {};
            class ambushCycle {};
            class lookoutCycle {};
            class droneCycle {};
            class commandPost {};
            class postPlace {};
            class postBuild {};
            class feintCycle {};
            class frontPostures {};
            class scoreObjectives {};
            class allocateForces {};
            class assaultFor {};
            class assaultBlock {};
            class sweepBlocks {};
            class closeSupport {};
            class armourPair {};
            class assaultCycle {};
            class hHour {};
            class helpCycle {};
            class checkAttackFeasibility {};
            class effectiveEnemyPower {};
            class allocateRetreats {};
            class buildTargets {};
        };

        class orders
        {
            file = "\z\aic\addons\main\functions\orders";
            class issueOrder {};
            class wayIn {};
            class orderAmbush {};
            class putInPlace {};
            class ambushWatch {};
            class clearWaypoints {};
            class orderAttack {};
            class orderDefend {};
            class orderPatrol {};
            class orderRetreat {};
            class orderReinforce {};
            class monitorOrders {};
            class roadPos {};
            class waterPos {};
            class garrisonBlock {};
            class garrisonBuildings {};
            class claimPos {};
            class garrisonPath {};
            class resettle {};
            class monitorGarrison {};
            class postWatch {};
            class postReach {};
            class freePositions {};
            class takePost {};
            class nextPost {};
            class garrisonLayout {};
            class garrisonPost {};
            class garrisonVehicles {};
            class monitorVehiclePosts {};
            class freeVehicles {};
            class vehiclePostWatch {};
            class holdVehicle {};
            class releaseVehicle {};
            class rallySpot {};
            class coverRetreat {};
            class suppressFor {};
            class suppressWatch {};
            class attackPace {};
            class followWatch {};
            class searchHouses {};
            class lifeWatch {};
            class crewOut {};
            class crewBack {};
            class crewWatch {};
            class sentryWatch {};
            class raiseAlarm {};
            class lookoutWatch {};
            class droneWatch {};
            class droneEnd {};
            class pursueWatch {};
            class huntWatch {};
            class letGo {};
            class alarmPos {};
            class orderAssault {};
            class bestPlace {};
            class setMarch {};
            class splitForAttack {};
            class townDefence {};
            class tradeBlocks {};
            class orderRecon {};
            class rallyPoint {};
            class queueOrder {};
            class drainOrders {};
            class queuedGroups {};
            class setIdle {};
            class clearRideFields {};
        };

        class support
        {
            file = "\z\aic\addons\main\functions\support";
            class supportCycle {};
            class onRunway {};
            class flyingWeather {};
            class fireMission {};
            class firePlan {};
            class fireLifted {};
            class finishMission {};
            class tasksAir {};
            class airReveal {};
            class airDefence {};
            class airDefences {};
            class airDefenceCycle {};
            class moveGuns {};
            class gunRounds {};
            class counterBattery {};
            class airfields {};
            class heldAirfield {};
            class quietAirfields {};
            class rearmCycle {};
            class heliService {};
            class artilleryMagScore {};
            class timeToNight {};
            class nightCycle {};
            class nightVisionShare {};
            class artyGuns {};
            class landAtAirfield {};
        };

        class logistics
        {
            file = "\z\aic\addons\main\functions\logistics";
            class setGroupSim {};
            class layMines {};
            class mineWatch {};
            class oursComing {};
            class mineCycle {};
            class foreignMines {};
            class mineHold {};
            class clearMines {};
            class heliInsert {};
            class fastRope {};
            class ropeOrigins {};
            class ropeHeights {};
            class ropePoint {};
            class cacheCycle {};
            class cacheGroup {};
            class uncacheGroup {};
            class dynSimCycle {};
            class garrisonStatus {};
            class canLeaveGarrison {};
            class garrisonQrf {};
            class garrisonStandTo {};
            class garrisonCycle {};
            class garrisonLife {};
            class placeCalm {};
            class baseLife {};
            class lifeSeen {};
            class repairStart {};
            class recoverCycle {};
            class secureCycle {};
            class dismountCarrier {};
            class parkSlot {};
            class parkPlaces {};
            class parkVehicles {};
            class vehicleNeeds {};
            class serviceVehicle {};
            class supplyPoints {};
            class supplyTruckNear {};
            class resupplyCycle {};
            class towCycle {};
            class nearestBase {};
            class supplyRoles {};
            class supplyCycle {};
            class baseStock {};
            class convoyCycle {};
            class escortFor {};
            class escortWatch {};
            class dangerSpot {};
            class safeRoute {};
            class roadDangers {};
            class safeRoads {};
            class squadAmmo {};
            class squadAmmoCycle {};
            class errandTruck {};
            class errandStart {};
            class errandState {};
            class errandEnd {};
            class rearmVehicle {};
            class splitForRide {};
            class paradrop {};
            class readyStart {};
            class fortShares {};
            class fortifyCycle {};
            class fortifyPlan {};
            class staticClasses {};
            class flightPath {};
            class isLanded {};
            class freeSeats {};
            class findTransport {};
            class waitForRide {};
            class loadingPlace {};
            class joinColumn {};
            class columnWatch {};
            class orderTransport {};
            class joinRide {};
            class airHold {};
            class rideGetIn {};
            class transportRelocateLz {};
            class clearLz {};
            class flightLevel {};
            class transportReturn {};
            class transportCycle {};
            class airliftFor {};
            class airliftCycle {};
            class cleanupCycle {};
            class deleteHelipads {};
            class deleteGroup {};
        };

        class jev
        {
            file = "\z\aic\addons\main\functions\jev";
            class jevInit {};
            class jevToJSON {};
            class jevAsk {};
            class jevCallback {};
            class jevAnswers {};
            class jevState {};
            class jevAdvisor {};
        };

        class hc
        {
            file = "\z\aic\addons\main\functions\hc";
            class hcInit { postInit = 1; };
            class cmdTable {};
            class do {};
            class execCmd {};
            class hcOwners {};
            class fromHC {};
            class hcBalance {};
            class callHome {};
            class hcSettle {};
            class hcAttach {};
            class hcLoop {};
            class hcReport {};
            class hcKnown {};
            class nearestEnemy {};
            class groupEvent {};
        };

        class ui
        {
            file = "\z\aic\addons\main\functions\ui";
            class report {};
            class updateDebugMarkers {};
            class sideColor {};
            class sideMessage {};
        };
    };
};
