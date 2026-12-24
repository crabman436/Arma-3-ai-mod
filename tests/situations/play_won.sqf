// recorded 841 s into a mission on Stratis by AIC_T_sitRecord (tests/missions/common/situation.sqf)
[["map", "Stratis"],
"vehicles", [
["B_GMG_01_high_F",1771,5164,165,0],
["B_static_AA_F",1790,5311,360,0],
["B_HMG_01_high_F",1847,5457,45,0],
["B_HMG_01_high_F",1920,5373,84,0],
["B_Truck_01_transport_F",2191,5689,56,0],
["B_GMG_01_high_F",2208,5809,285,0]
],
"sides", [
[["side", "WEST"], ["hq", [1724,5338]], ["opening", false],
["settings", [["aggression",0.8],["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","LOCATION_Girna"],["reserveTo",""],["busy",true],["supports",[]],["start",["#T",184]],["n",2],["waitFrom",["#T",3]],["men",["#H",[]]],["reserveWhy",""],["place","MODULE_Air Base"]]]],
["operationCount", 2],
["operationPause", 656.805],
["operationEnd", [["#T",184],"MODULE_Agia Marina","stalled"]],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 30],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture","ATTACK"],["estPower",2.113],["urban",true],["walkIn",false],["attackNeed",3.698],["attackFull",20],["needFrom",["plan",2.113,0,2.113,1.75,0]],["attackAsk",12],["reconContacts",1],["reconWatched",false],["reconGroup",""],["ownerTime",["#T",3]],["reconTime",["#T",647]],["reconSeen",["#T",647]],["estTime",["#T",3]],["opSkipUntil",["#T",-716]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",3.075],["attackFull",10],["needFrom",["plan",1.757,1.757,1.757,1.75,0]],["attackAsk",8],["guardMost",5],["guardWas",["#H",[[["#K","WEST Alpha 2-3"],[["#G","WEST Alpha 2-3"],5]]]]],["ownerTime",["#T",3]],["estTime",["#T",3]],["alertTime",["#T",214]],["fightTime",["#T",214]],["unseenSince",["#T",839]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",3]],["estTime",["#T",3]],["fightTime",["#T",456]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",3]],["estTime",["#T",3]],["fightTime",["#T",214]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["ownerTime",["#T",94]],["estTime",["#T",3]],["unseenSince",["#T",839]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",8],["reconGroup",["#K","WEST Alpha 1-2"]],["estTime",["#T",3]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.4,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",3]],["unseenSince",["#T",839]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",3]],["unseenSince",["#T",839]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",3]],["unseenSince",["#T",839]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",3]],["unseenSince",["#T",839]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[1724.22,5338.31,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",12],["guardWas",["#H",[[["#K","WEST Alpha 1-4"],[["#G","WEST Alpha 1-4"],12]]]]],["ownerTime",["#T",3]],["estTime",["#T",3]],["fightTime",["#T",456]]]
]],
["groups", [
["WEST", "Alpha 1-2", 0, [["B_Soldier_SL_F",2770,3813],["B_Soldier_TL_F",2701,3884],["B_soldier_AR_F",2689,3907],["B_soldier_LAT_F",2679,3912],["B_medic_F",2677,3926],["B_Soldier_GL_F",2641,3970]],
 [["task","RECON"],["objective","LOCATION_Girna"],["taskPos",[1935.28,2722.61,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",6],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",657]],["moraleTime",["#T",3]],["reconStart",["#T",657]],["reconArrive",-1]]],
["WEST", "Alpha 1-3", 0, [["B_Soldier_SL_F",2344,5592],["B_soldier_AR_F",2350,5594],["B_medic_F",2357,5597],["B_Soldier_GL_F",2364,5600]],
 [["task","TRANSPORTED"],["objective","LOCATION_Camp Tempest"],["taskPos",[1941.68,3556.72,0]],["home","MODULE_Bay"],["teamId",2],["morale",1],["strength",1],["ammo",1],["initialSize",4],["garrisonDone",false],["final",["#H",[["task","ATTACK"],["pos",[1941.68,3556.72,0]],["objective","LOCATION_Camp Tempest"]]]],["antiAir",false],["taskTime",["#T",124]],["homeTime",["#T",604]],["consolidateUntil",["#T",437]],["moraleTime",["#T",3]],["reconArrive",-1]]],
["WEST", "Alpha 1-4", 0, [["B_Soldier_SL_F",1777,5273],["B_Soldier_TL_F",1812,5282],["B_soldier_AR_F",1771,5165,0,["gunner",-1,[0]]],["B_soldier_LAT_F",1789,5312,1,["gunner",-1,[0]]],["B_medic_F",1823,5290],["B_Soldier_F",1803,5280],["B_Soldier_GL_F",1847,5457,2,["gunner",-1,[0]]],["B_Soldier_F",1920,5373,3,["gunner",-1,[0]]]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[1724.22,5338.31,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",true],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",839]],["moraleTime",["#T",3]]]],
["WEST", "Alpha 1-6", 0, [["B_Soldier_F",2194,5692,4,["driver",-1,[]]]],
 [["task","TRANSPORT"],["objective",""],["taskPos",[2086.81,4292.54,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["initialSize",1],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",124]],["moraleTime",["#T",3]]]],
["WEST", "Alpha 2-1", 0, [["B_Soldier_F",1787,5334],["B_Soldier_F",1787,5326]],
 [["task","STAFF"],["objective","MODULE_Air Base"],["taskPos",[1790,5330,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",2],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",839]],["moraleTime",["#T",3]]]],
["WEST", "Alpha 2-3", 0, [["B_Soldier_TL_F",2239,5751],["B_soldier_LAT_F",2229,5759],["B_Soldier_F",2434,5695],["B_Soldier_F",2207,5809,5,["gunner",-1,[0]]]],
 [["task","DEFEND"],["objective","MODULE_Bay"],["taskPos",[2323.9,5778,0]],["home","MODULE_Bay"],["teamId",2],["morale",1],["strength",1],["ammo",1],["initialSize",4],["garrisonDone",true],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",583]],["homeTime",["#T",574]],["moraleTime",["#T",3]]]]
]],
["enemies", [
]]
],
[["side", "EAST"], ["hq", [3073,5845]], ["opening", false],
["settings", [["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","MODULE_Bay"],["reserveTo",""],["supports",["LOCATION_Girna","MODULE_Air Base"]],["start",["#T",4]],["n",2],["men",["#H",[]]],["reserveWhy",""],["place","MODULE_Agia Marina"]]]],
["assaults", ["#H",[]]],
["operationCount", 2],
["operationPause", 836.86],
["operationEnd", [["#T",4],"LOCATION_Stratis Air Base","stalled"]],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 14],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",4]],["estTime",["#T",4]],["fightTime",["#T",458]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture","ATTACK"],["estPower",1.956],["urban",true],["walkIn",false],["walkInContact",219.443],["walkInBack",242.245],["attackNeed",26.471],["attackFull",30],["needFrom",["plan",12,0,1.956,2.206,0]],["attackAsk",30],["failReason","held"],["ownerTime",["#T",338]],["estTime",["#T",4]],["failedUntil",["#T",599]],["unseenSince",["#T",839]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture","ATTACK"],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",12],["ownerTime",["#T",622]],["estTime",["#T",4]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture","ATTACK"],["estPower",1.971],["urban",true],["walkIn",false],["attackNeed",4.348],["attackFull",20],["needFrom",["plan",1.971,0,1.971,2.206,0]],["attackAsk",12],["reconContacts",1],["reconWatched",false],["reconGroup",""],["ownerTime",["#T",247]],["reconTime",["#T",469]],["estTime",["#T",4]],["opSkipUntil",["#T",-896]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",4]],["unseenSince",["#T",839]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",4]],["unseenSince",["#T",839]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",4]],["unseenSince",["#T",839]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.765,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",4]],["unseenSince",["#T",839]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["estTime",["#T",4]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",4]],["unseenSince",["#T",839]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[3072.63,5844.6,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["alarmPos",[2997.28,5793.31,0]],["guardMost",12],["guardWas",["#H",[[["#K","EAST Alpha 1-2"],[["#O"],12]]]]],["ownerTime",["#T",4]],["estTime",["#T",4]],["alarmTime",["#T",576]],["alertTime",["#T",510]],["fightTime",["#T",458]]]
]],
["groups", [
["EAST", "Alpha 1-1", 0, [["O_Soldier_SL_F",3816,6065],["O_Soldier_AR_F",3722,6065],["O_medic_F",3801,6073],["O_Soldier_GL_F",3795,6077]],
 [["task","ATTACK"],["objective","LOCATION_Camp Rogain"],["taskPos",[4886.45,5948.26,0]],["home","BASE_HQ"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",4],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",504]],["lastEngaged",["#T",466]],["moraleTime",["#T",4]]]],
["EAST", "Alpha 1-2", 0, [["O_Soldier_LAT_F",3516,6336],["O_Soldier_F",3520,6347]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[3072.63,5844.6,0]],["home","BASE_HQ"],["teamId",0],["morale",0],["strength",0.25],["ammo",1],["initialSize",8],["garrisonDone",false],["recover",["#H",[["time",["#T",65]],["whyNot","few"],["base","BASE_HQ"],["spot",[3698.84,6451.81,0]],["place",""],["from",[["BASE_HQ",""]]],["phase","WALK"]]]],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",65]],["homeTime",["#T",65]],["lastHit",["#T",492]],["lastEngaged",["#T",466]],["lastPassed",["#T",499]],["brokenUntil",["#T",-60]],["moraleTime",["#T",4]]]],
["EAST", "Alpha 1-3", 0, [["O_Soldier_SL_F",2587,4530],["O_Soldier_AR_F",2611,4606],["O_medic_F",2613,4602],["O_Soldier_F",2761,4688],["O_Soldier_F",2636,4609]],
 [["task","DEFEND"],["objective",""],["taskPos",[2598.02,4563.5,0]],["home","BASE_HQ"],["teamId",0],["morale",0.375],["strength",0.625],["ammo",1],["initialSize",8],["garrisonDone",false],["recover",["#H",[["time",["#T",125]],["base","BASE_HQ"],["spot",[2598.02,4563.5,0]],["place",""],["from",[]],["tryTime",836.999],["phase","WAIT"]]]],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",125]],["homeTime",["#T",428]],["lastHit",["#T",457]],["lastEngaged",["#T",456]],["lastPassed",["#T",457]],["brokenUntil",["#T",-172]],["moraleTime",["#T",4]],["reconArrive",-1]]],
["EAST", "Alpha 1-5", 0, [["O_Soldier_LAT_F",3990,5867],["O_Soldier_F",3980,5877],["O_Soldier_F",3908,5879]],
 [["task","ATTACK"],["objective","LOCATION_Camp Rogain"],["taskPos",[4886.45,5948.26,0]],["home","BASE_HQ"],["teamId",1],["morale",0.51],["strength",0.75],["ammo",0.933],["initialSize",4],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",501]],["lastHit",["#T",459]],["lastEngaged",["#T",459]],["lastPassed",["#T",460]],["moraleTime",["#T",4]]]]
]],
["enemies", [
]]
]
],
"others", [
["EAST", "Alpha 1-4", 0, [["O_Soldier_TL_F",3141,5885],["O_Soldier_GL_F",2874,5524]],
 []]
]]
