// recorded 11 s into a mission on Stratis by AIC_T_sitRecord (tests/missions/common/situation.sqf)
[["map", "Stratis"],
"vehicles", [
["O_HMG_01_high_F",2977,6031,323,0],
["O_static_AA_F",3073,5872,360,0],
["O_GMG_01_high_F",2959,5958,315,0],
["O_HMG_01_high_F",3073,6004,360,0],
["B_HMG_01_high_F",1851,5466,45,0],
["B_HMG_01_high_F",1757,5127,195,0],
["B_GMG_01_high_F",1805,5183,150,0],
["B_static_AA_F",1790,5311,360,0],
["B_GMG_01_high_F",1771,5164,165,0],
["B_HMG_01_high_F",1847,5457,45,0],
["B_HMG_01_high_F",1920,5373,84,0],
["B_MRAP_01_hmg_F",1727,5297,90,0],
["B_Truck_01_transport_F",1808,5350,107,0]
],
"sides", [
[["side", "WEST"], ["hq", [1724,5338]], ["opening", false],
["settings", [["aggression",0.8],["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","MODULE_Agia Marina"],["reserveTo",""],["supports",["LOCATION_Girna"]],["start",["#T",9]],["n",1],["men",["#H",[]]],["reserveWhy",""],["place","LOCATION_Stratis Air Base"]]]],
["operationCount", 1],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 28],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",8],["reconGroup",["#K","WEST Alpha 1-5"]],["estTime",["#T",9]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",6],["guardWas",["#H",[[["#K","WEST Alpha 1-2"],[["#G","WEST Alpha 1-2"],6]]]]],["ownerTime",["#T",9]],["estTime",["#T",9]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",9]],["estTime",["#T",9]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",8],["estTime",["#T",9]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.4,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,1.75,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[1724.22,5338.31,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","WEST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",8],["guardWas",["#H",[[["#K","WEST Alpha 1-4"],[["#G","WEST Alpha 1-4"],8]]]]],["ownerTime",["#T",9]],["estTime",["#T",9]]]
]],
["groups", [
["WEST", "Alpha 1-2", 0, [["B_Soldier_SL_F",1752,5301],["B_soldier_LAT_F",1851,5466,4,["gunner",-1,[0]]],["B_medic_F",1749,5299],["B_Soldier_F",1746,5298],["B_Soldier_GL_F",1758,5128,5,["gunner",-1,[0]]],["B_Soldier_F",1805,5183,6,["gunner",-1,[0]]]],
 [["task","DEFEND"],["objective","MODULE_Air Base"],["taskPos",[1720,5330,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",6],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["WEST", "Alpha 1-3", 0, [["B_Soldier_SL_F",1740,5408],["B_Soldier_TL_F",1737,5400],["B_soldier_AR_F",1732,5406],["B_soldier_LAT_F",1731,5388],["B_medic_F",1725,5404],["B_Soldier_F",1727,5380],["B_Soldier_GL_F",1721,5402],["B_Soldier_F",1726,5372]],
 [["task","ATTACK"],["objective","MODULE_Bay"],["taskPos",[2323.9,5778,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["WEST", "Alpha 1-4", 0, [["B_Soldier_SL_F",1758,5331],["B_Soldier_TL_F",1757,5316],["B_soldier_AR_F",1755,5337],["B_soldier_LAT_F",1789,5312,7,["gunner",-1,[0]]],["B_medic_F",1771,5165,8,["gunner",-1,[0]]],["B_Soldier_F",1757,5311],["B_Soldier_GL_F",1847,5457,9,["gunner",-1,[0]]],["B_Soldier_F",1920,5373,10,["gunner",-1,[0]]]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[1724.22,5338.31,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["WEST", "Alpha 1-5", 0, [["B_Soldier_F",1727,5297,11,["driver",-1,[]]],["B_Soldier_F",1727,5297,11,["gunner",-1,[0]]]],
 [["task","RECON"],["objective","MODULE_Agia Marina"],["taskPos",[3000,5880,0]],["home","MODULE_Air Base"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",2],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]],["reconStart",["#T",9]],["reconArrive",-1]]],
["WEST", "Alpha 1-6", 0, [["B_Soldier_F",1812,5349,12,["driver",-1,[]]]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[1724.22,5338.31,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["initialSize",1],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["WEST", "Alpha 2-1", 0, [["B_soldier_AR_F",1763,5309],["B_Soldier_TL_F",1767,5311]],
 [["task","STAFF"],["objective","MODULE_Air Base"],["taskPos",[1790,5330,0]],["home","MODULE_Air Base"],["teamId",1],["morale",1],["strength",1],["ammo",1],["initialSize",2],["final",["#H",[]]],["taskTime",["#T",9]]]]
]],
["enemies", [
]]
],
[["side", "EAST"], ["hq", [3073,5845]], ["opening", false],
["settings", [["debugMarkers",true]]],
["cmd", [
["stance", "OFFENSIVE"],
["operation", ["#H",[["lossShare",0],["main","LOCATION_Stratis Air Base"],["reserveTo",""],["supports",["MODULE_Air Base","LOCATION_Girna"]],["start",["#T",9]],["n",1],["men",["#H",[]]],["reserveWhy",""],["place","MODULE_Agia Marina"]]]],
["operationCount", 1],
["homesAssigned", true],
["postDown", false],
["hqOnMap", false],
["ownPower", 24],
["orderQueue", []]
]],
["objectives", [
[["id","MODULE_Agia Marina"],["name","Agia Marina"],["pos",[3000,5880,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",0],["guardWas",["#H",[]]],["ownerTime",["#T",9]],["estTime",["#T",9]]],
[["id","MODULE_Bay"],["name","Bay"],["pos",[2323.9,5778,0]],["radius",150],["priority",1],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","MODULE_Air Base"],["name","Air Base"],["pos",[1720,5330,0]],["radius",300],["priority",2],["source","MODULE"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["estTime",["#T",9]]],
[["id","LOCATION_Stratis Air Base"],["name","Stratis Air Base"],["pos",[1987.31,5625.9,0]],["radius",461.638],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["reconGroup",["#K","EAST Alpha 1-3"]],["estTime",["#T",9]]],
[["id","LOCATION_Camp Rogain"],["name","Camp Rogain"],["pos",[4886.45,5948.26,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Air Station Mike-26"],["name","Air Station Mike-26"],["pos",[4278.85,3855.6,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Camp Tempest"],["name","Camp Tempest"],["pos",[1941.68,3556.72,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Camp Maxwell"],["name","Camp Maxwell"],["pos",[3252.96,2984.3,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",false],["walkIn",true],["attackNeed",0],["attackFull",8],["needFrom",["plan",0,0,0,1.765,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","LOCATION_Girna"],["name","Girna"],["pos",[1935.28,2722.61,0]],["radius",375],["priority",2],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",false],["attackNeed",0],["attackFull",20],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",8],["estTime",["#T",9]]],
[["id","LOCATION_Kamino Firing Range"],["name","Kamino Firing Range"],["pos",[6401.97,5427.13,0]],["radius",300],["priority",1],["source","LOCATION"],["isBase",false],["garrison",0],["owner",["#S","UNKNOWN"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["urban",true],["walkIn",true],["attackNeed",0],["attackFull",10],["needFrom",["plan",0,0,0,2.206,0]],["attackAsk",4],["thoughtEmpty",true],["estTime",["#T",9]],["unseenSince",["#T",9]]],
[["id","BASE_HQ"],["name","HQ"],["pos",[3072.63,5844.6,0]],["radius",300],["priority",1],["source","BASE"],["isBase",true],["garrison",0],["owner",["#S","EAST"]],["prevOwner",["#S","UNKNOWN"]],["posture",""],["estPower",0],["guardMost",8],["guardWas",["#H",[[["#K","EAST Alpha 1-2"],[["#G","EAST Alpha 1-2"],8]]]]],["ownerTime",["#T",9]],["estTime",["#T",9]]]
]],
["groups", [
["EAST", "Alpha 1-1", 0, [["O_Soldier_SL_F",3031,5707],["O_Soldier_TL_F",3040,5712],["O_Soldier_AR_F",3044,5693],["O_Soldier_LAT_F",3048,5713],["O_medic_F",3054,5685],["O_Soldier_F",3053,5715],["O_Soldier_GL_F",3060,5679],["O_Soldier_F",3061,5713]],
 [["task","ATTACK"],["objective","MODULE_Bay"],["taskPos",[2323.9,5778,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["EAST", "Alpha 1-2", 0, [["O_Soldier_SL_F",3152,5931],["O_Soldier_TL_F",3149,5934],["O_Soldier_AR_F",3150,5919],["O_Soldier_LAT_F",2977,6031,0,["gunner",-1,[0]]],["O_medic_F",3072,5872,1,["gunner",-1,[0]]],["O_Soldier_F",3149,5932],["O_Soldier_GL_F",2959,5957,2,["gunner",-1,[0]]],["O_Soldier_F",3072,6004,3,["gunner",-1,[0]]]],
 [["task","DEFEND"],["objective","BASE_HQ"],["taskPos",[3072.63,5844.6,0]],["home","BASE_HQ"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]]]],
["EAST", "Alpha 1-3", 0, [["O_Soldier_SL_F",2998,5868],["O_Soldier_TL_F",3001,5886],["O_Soldier_AR_F",3014,5885],["O_Soldier_LAT_F",3024,5893],["O_medic_F",3027,5886],["O_Soldier_F",3027,5889],["O_Soldier_GL_F",3032,5885],["O_Soldier_F",3032,5892]],
 [["task","RECON"],["objective","LOCATION_Stratis Air Base"],["taskPos",[1987.31,5625.9,0]],["home","MODULE_Agia Marina"],["teamId",0],["morale",1],["strength",1],["ammo",1],["initialSize",8],["garrisonDone",false],["final",["#H",[]]],["antiAir",false],["taskTime",["#T",9]],["moraleTime",["#T",9]],["reconStart",["#T",9]],["reconArrive",-1]]]
]],
["enemies", [
]]
]
],
"others", [
]]
