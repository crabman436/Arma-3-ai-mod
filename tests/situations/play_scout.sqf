// recorded 3 s into a mission on Stratis by AIC_T_sitRecord (tests/missions/common/situation.sqf)
[["map", "Stratis"],
"vehicles", [
["B_MRAP_01_hmg_F",1673,5291,70,0],
["B_Truck_01_transport_F",1758,5389,71,0]
],
"sides", [
[["side", "WEST"], ["hq", [1724,5338]], ["opening", false],
["settings", [["aggression",0.8],["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","MODULE_Agia Marina"],["reserveTo",""],["supports",["LOCATION_Girna"]],["start",["#T",1]],["n",1],["men",["#H",[]]],["reserveWhy",""],["place","LOCATION_Stratis Air Base"]]]],
["operationCount", 1],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 28],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",8],["reconGroup",["#K","WEST Alpha 1-5"]],["estTime",["#T",1]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",6],["guardWas",["#H",[[["#K","WEST Alpha 1-2"],[["#G","WEST Alpha 1-2"],6]]]]],["ownerTime",["#T",1]],["estTime",["#T",1]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",1]],["estTime",["#T",1]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",8],["estTime",["#T",1]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.4,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[1724.22,5338.31,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",8],["guardWas",["#H",[[["#K","WEST Alpha 1-4"],[["#G","WEST Alpha 1-4"],8]]]]],["ownerTime",["#T",1]],["estTime",["#T",1]]]
]],
["groups", [
["WEST", "Alpha 1-2", 0, [["B_Soldier_SL_F",1738,5285],["B_Soldier_TL_F",1740,5283],["B_soldier_AR_F",1742,5286],["B_soldier_LAT_F",1745,5282],["B_medic_F",1735,5284],["B_Soldier_GL_F",1742,5282]],
 [["task","DEFEND"],["objective","MODULE_Air Base"],["taskPos",[1720,5330,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",6],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["WEST", "Alpha 1-3", 0, [["B_Soldier_SL_F",1717,5386],["B_Soldier_TL_F",1719,5385],["B_soldier_AR_F",1721,5387],["B_soldier_LAT_F",1724,5385],["B_medic_F",1717,5384],["B_Soldier_F",1719,5380],["B_Soldier_GL_F",1722,5382],["B_Soldier_F",1723,5378]],
 [["task","ATTACK"],["objective","MODULE_Bay"],["taskPos",[2323.9,5778,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["WEST", "Alpha 1-4", 0, [["B_Soldier_SL_F",1732,5339],["B_Soldier_TL_F",1734,5338],["B_soldier_AR_F",1735,5340],["B_soldier_LAT_F",1738,5337],["B_medic_F",1731,5338],["B_Soldier_F",1736,5332],["B_Soldier_GL_F",1735,5337],["B_Soldier_F",1741,5331]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[1724.22,5338.31,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["WEST", "Alpha 1-5", 0, [["B_Soldier_F",1673,5291,0,["driver",-1,[]]],["B_Soldier_F",1673,5291,0,["gunner",-1,[0]]]],
 [["task","RECON"],["objective","MODULE_Agia Marina"],["taskPos",[3000,5880,0]],["home","MODULE_Air Base"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",2],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]],["reconStart",["#T",1]],["reconArrive",-1]]],
["WEST", "Alpha 1-6", 0, [["B_Soldier_F",1761,5391,1,["driver",-1,[]]]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[1724.22,5338.31,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["initialSize",1],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["WEST", "Alpha 2-1", 0, [["B_Soldier_F",1743,5279],["B_Soldier_F",1748,5279]],
 [["task","STAFF"],["objective","MODULE_Air Base"],["taskPos",[1790,5330,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",2],["final",["#H",[]]],["taskTime",["#T",1]]]]
]],
["enemies", [
]]
],
[["side", "EAST"], ["hq", [3073,5845]], ["opening", false],
["settings", [["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","LOCATION_Stratis Air Base"],["reserveTo",""],["supports",["MODULE_Air Base","LOCATION_Girna"]],["start",["#T",1]],["n",1],["men",["#H",[]]],["reserveWhy",""],["place","MODULE_Agia Marina"]]]],
["operationCount", 1],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 24],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",1]],["estTime",["#T",1]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["estTime",["#T",1]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["reconGroup",["#K","EAST Alpha 1-3"]],["estTime",["#T",1]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.765,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["estTime",["#T",1]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",1]],["unseenSince",["#T",1]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[3072.63,5844.6,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",8],["guardWas",["#H",[[["#K","EAST Alpha 1-2"],[["#G","EAST Alpha 1-2"],8]]]]],["ownerTime",["#T",1]],["estTime",["#T",1]]]
]],
["groups", [
["EAST", "Alpha 1-1", 0, [["O_Soldier_SL_F",3055,5693],["O_Soldier_TL_F",3058,5695],["O_Soldier_AR_F",3061,5690],["O_Soldier_LAT_F",3062,5696],["O_medic_F",3057,5686],["O_Soldier_F",3058,5691],["O_Soldier_GL_F",3062,5686],["O_Soldier_F",3063,5692]],
 [["task","ATTACK"],["objective","MODULE_Bay"],["taskPos",[2323.9,5778,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["EAST", "Alpha 1-2", 0, [["O_Soldier_SL_F",3143,5954],["O_Soldier_TL_F",3146,5956],["O_Soldier_AR_F",3148,5951],["O_Soldier_LAT_F",3151,5957],["O_medic_F",3144,5946],["O_Soldier_F",3145,5955],["O_Soldier_GL_F",3150,5946],["O_Soldier_F",3151,5952]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[3072.63,5844.6,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]]]],
["EAST", "Alpha 1-3", 0, [["O_Soldier_SL_F",3021,5887],["O_Soldier_TL_F",3024,5890],["O_Soldier_AR_F",3027,5885],["O_Soldier_LAT_F",3030,5892],["O_medic_F",3021,5883],["O_Soldier_F",3025,5886],["O_Soldier_GL_F",3027,5882],["O_Soldier_F",3029,5885]],
 [["task","RECON"],["objective","LOCATION_Stratis Air Base"],["taskPos",[1987.31,5625.9,0]],["home","MODULE_Agia Marina"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",1]],["moraleTime",["#T",1]],["reconStart",["#T",1]],["reconArrive",-1]]]
]],
["enemies", [
]]
]
],
"others", [
]]
