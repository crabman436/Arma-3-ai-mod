/*
    Function: AIC_fnc_defaultSettings

    Description:
        Returns a fresh HashMap with the default commander settings
        (see CONTRACT.md, "Settings HashMap" and the logistics extension:
        dynamic simulation, garrisons and transport; garbage management;
        the Jev decision model; the realism extension: recon, morale,
        order delays, night assaults, quick-reaction forces;
        the replan-on-contact extension).

    Parameters:
        None

    Returns:
        HashMap - new settings HashMap (caller may modify it freely)

    Example:
        private _settings = [] call AIC_fnc_defaultSettings;
*/

createHashMapFromArray [
    ["loopInterval", 30],
    // s: so much of the first cycle's orders in one go, then a frame for everybody else (0: all in one frame)
    ["openingSlice", 0.05],
    // s of its own a cycle has in each frame, apart from the 3 ms all scripts share (0: none, it shares them)
    ["cycleSlice", 0],
    ["aggression", 0.5],
    ["retreatThreshold", 0.3],
    ["reserveRatio", 0.2],
    ["useArtillery", true],
    ["useAir", true],
    ["autoObjectives", true],
    ["objectiveRadius", 300],
    ["maxAutoObjectives", 12],
    ["excludePlayerGroups", true],
    // a squad in which a Zeus controls a man himself counts as one with a player (AIC_fnc_zeusMen)
    ["leaveZeusMen", true],
    // s a squad is left alone after its player was last seen in it: he may be waiting for his respawn
    ["playerSquadWait", 120],
    // groups handed to connected headless clients (AIC_fnc_hcBalance)
    ["useHeadlessClients", true],
    // garrison men at their spots without pathfinding until engaged (AIC_fnc_garrisonPath)
    ["garrisonHoldPath", true],
    // m: parked squads this far from any player and enemy are stored as
    // data, their men come back at 0.75 x (AIC_fnc_cacheCycle); 0 = off
    ["cacheDistance", 2500],
    ["debugMarkers", false],
    ["reportToPlayers", true],
    ["artyCooldown", 120],
    // every battery has its own turn, all of them fire before an assault and lift
    // their fire when it goes in, and the ways into our places are planned targets
    // (AIC_fnc_supportCycle, AIC_fnc_firePlan)
    ["firePlan", true],
    ["airCooldown", 180],
    ["casSkill", 0.8],

    // --- reaction: early cycles when groups meet the enemy
    ["replanOnContact", true],
    ["replanMinInterval", 10],

    // --- logistics: dynamic simulation
    ["manageDynSim", true],
    ["dynSimWakeRange", 1000],
    ["dynSimDistance", 0],

    // --- logistics: garrisons
    ["manageGarrisons", true],
    ["garrisonPerPriority", 8],
    // an army too small to guard every place guards the most important ones only (AIC_fnc_garrisonStatus)
    ["garrisonsFitArmy", true],
    ["garrisonMovesPerCycle", 2],
    // so many squads hold a place for each one that patrols round it, the first patrol goes out from three
    // squads on (AIC_fnc_mayPatrol); 0: one patrol for each squad that holds it, from eight squads on one for three
    ["garrisonPatrols", 3],
    ["garrisonManStatics", true],
    // in a place that stands to, a static weapon whose gunner is dead or gone gets another man, and the
    // men for the guns come from different squads (AIC_fnc_manGuns); off: it stays empty until a squad
    // takes up its positions anew
    ["keepGunsManned", true],
    // after two men hit at the same static weapon within five minutes nobody is sent to it for so many
    // seconds, unless the one who shot them is known to be out or the attack is over (AIC_fnc_deadlyGun); 0: off
    ["gunLossPause", 300],
    // a place that gives squads away gives those without posts first (AIC_fnc_postsHeld), a patrol comes in
    // when fewer squads hold the place than patrol round it, a squad that turned round for an attack keeps
    // its new posts, and a gun without a man gets one when it is quiet too; off: distance and kind decide
    // who goes, and the posts of those who left stay empty
    ["keepPosts", true],
    // in a place just taken the garrison mans the static weapons the enemy left behind (AIC_fnc_manGuns) and
    // digs in once it is not in a fight and no enemy close to it has been seen for two minutes
    // (AIC_fnc_fortifyCycle); off: his guns stand
    // empty until they are replaced, and digging in waits until the last enemy seen is forgotten (five minutes)
    ["takeOver", true],
    // the garrison of a place just taken is named at once: two to four whole squads of those already in it, by
    // its size and by what stands near. They stay until it is dug in (15 minutes at most) and take the posts and
    // the enemy's guns, all others are free for the next attack from the first minute and take no posts
    // (AIC_fnc_settleIn); off: everybody who took it takes posts there for three minutes, then most leave
    ["settleIn", true],
    // one IFV or tank of those that took a place stays with its garrison for 15 minutes, two if three or more are
    // there (AIC_fnc_settleArmour, needs settleIn). Off: in the one long battle looked at two stayed anyway, and it takes
    // them from the reserve of the next attack
    ["settleArmour", false],
    // every vehicle of a garrison gets a post of its own at the approaches
    // of the place (AIC_fnc_garrisonVehicles); off: the group holds one
    // road spot on the threatened side
    ["garrisonVehiclePosts", true],
    // those vehicles take their posts once, have one other post each and change
    // to it only when the threat has stayed on another side of the place, and
    // in a large place three in four cars hold posts instead of patrolling
    // (AIC_fnc_garrisonStandTo, AIC_fnc_garrisonCycle); off: new posts for
    // all whenever the nearest threat is on another side
    ["vehiclePostsFixed", true],
    // vehicles on guard stand where they can shoot, not behind a house or a hedge
    ["fieldOfFire", false],
    // squads in a town fall back block by block under heavy pressure, and
    // the reserve counter-attacks lost blocks (AIC_fnc_townDefence); off: a
    // squad holds its block until its strength is down to "retreatThreshold"
    ["defenceInDepth", true],
    // a squad in the houses of its own place stands more losses, and when it breaks it
    // takes the next block or stays until the way out is free (AIC_fnc_holdOut)
    ["holdHouses", false],
    // squads sent into a large town trade their blocks when that saves way
    // (AIC_fnc_tradeBlocks); off: first come, first served
    ["tradeBlocks", true],
    // squads on a long way keep marching when they are only seen or shot at from
    // far away, and march on after a fight (AIC_fnc_marchContact)
    ["steadyMarch", true],
    // a man on his way to his position runs there also in a fight, instead of going from
    // cover to cover (AIC_fnc_postRun)
    ["runToPosts", true],
    // men in houses take positions from which they see out, each looks out of his own side
    // of the house (AIC_fnc_bestPost, AIC_fnc_lookOut)
    ["windowPosts", true],
    // riflemen man the static weapons, a marksman or a rifleman stands sentry, machine gunners and
    // men with launchers get the places towards the enemy, the medic stays inside (AIC_fnc_manRole)
    ["rolePosts", true],
    // an anti-tank man of a garrison goes to a window from which he can see the enemy's
    // vehicle, and to another one after his shot (AIC_fnc_launcherPosts)
    ["launcherPosts", false],
    // assaults take a large town block by block (AIC_fnc_sweepBlocks); off:
    // every group sweeps its own lane from the edge to the middle
    ["blockAssaults", true],
    // attacking squads walk in steadily until an enemy is known, then fight their way in
    // (AIC_fnc_attackPace); off: in COMBAT from their start line on, whoever is there
    ["steadyAssaults", true],
    // in towns half of the tanks and APCs go in behind a squad, and armour without
    // infantry stays outside (AIC_fnc_closeSupport)
    ["tanksWithInfantry", true],
    // tanks and APCs of an assault stay together in twos, one covers while the other moves
    // (AIC_fnc_armourPair), and tanks carry a squad only when nothing else can come (AIC_fnc_findTransport)
    ["armourPairs", true],
    // a place just taken is searched, its defence faces the way the enemy went and
    // worn-out squads are relieved by fresh ones (AIC_fnc_secureCycle)
    ["secureCaptured", true],
    // vehicles go after an enemy who leaves a place just taken, for a while (AIC_fnc_pursuitCycle)
    ["pursuit", true],
    // a weak enemy inside a place of ours that has raised its alarm: an armed vehicle and a team with
    // launchers go after him from two sides, the others stay at their posts (AIC_fnc_huntCycle)
    ["huntIntruders", true],
    // enemy mines on our roads: vehicles stop short of them, engineers clear them (AIC_fnc_mineCycle)
    ["clearMines", true],
    // where it is quiet, half of a garrison squad is off duty and a pair walks the
    // streets, for places with a player within this many metres (0: all) (AIC_fnc_garrisonLife)
    ["garrisonLife", true],
    ["garrisonLifeRange", 1500],
    // crews of parked vehicles rest beside them where it is quiet, repairs are done by men who
    // kneel beside the vehicle (AIC_fnc_baseLife, AIC_fnc_repairStart); same distance to a player
    ["baseLife", false],
    // one operation at a time with a main attack, supporting attacks and a
    // reserve (AIC_fnc_operationCycle), instead of the best targets every cycle
    ["operations", true],
    // a squad that walks into a place thought empty gets off short of it, and
    // stops there if it is held after all; the attack on it is then sized for a
    // garrison (AIC_fnc_buildTargets, objective "walkInContact")
    ["carefulWalkIns", true],
    // an assault leaves its assembly area only with enough for what is known of
    // the enemy by then; else it waits for more, and turns round when none comes
    // (AIC_fnc_assaultCycle); off: it goes in with whoever is there
    ["attackStrengthCheck", true],
    // it waits also for squads on foot and vehicles on the road that will be there within a few
    // minutes, and goes with half of what the planner asked for at least (AIC_fnc_assaultCycle);
    // off: only rides are waited for
    ["waitForRest", true],
    // a squad that gets a truck sets off at once on foot and is picked up on the march, instead of
    // standing until the truck is there or one is free (AIC_fnc_sendAfter)
    ["walkFirst", true],
    // nobody waits for a vehicle or gets in where a place the enemy is known to hold looks on: the
    // squad goes on foot until it is out of its sight and is picked up there (AIC_fnc_placeSees)
    ["hiddenPickup", true],
    // those who would be at the assembly area long before the others set out later, own vehicles
    // above all, and vehicles wait there out of sight of the place (AIC_fnc_setOutLater);
    // off until it has been compared in whole battles
    ["arriveTogether", false],
    // the attacks of an operation start together, and squads that come by helicopter land
    // when their assault starts (AIC_fnc_hHour, AIC_fnc_airHold)
    ["hHour", true],
    // help that would be too late for a place, or finds it lost, gathers outside and goes in
    // together; off: every group goes on by itself (AIC_fnc_helpCycle)
    ["helpTogether", true],
    // vehicles set squads down behind the assembly area as seen from the place that is attacked, and
    // the assembly area is not moved nearer to it for the sake of cover; off: on the side the vehicle
    // comes from, which can be the edge of the place (AIC_fnc_dropBehind, AIC_fnc_assaultFor)
    ["dropBehind", true],
    // vehicles set squads down apart from each other, out of the enemy's view if they can, and not where
    // shells have just killed men of ours: one on its way there stops short (AIC_fnc_dropApart, AIC_fnc_dropShort)
    ["dropsApart", true],
    // the enemy's main base is known from the map, not who is in it: lookouts, ambushes and guns look that
    // way from the start, and nobody drives past it (AIC_fnc_enemyBases)
    ["knowEnemyBases", true],
    // when a place is lost the next one on the enemy's way gets squads from the rear at once, as many
    // as the lost garrison had (AIC_fnc_garrisonStatus, AIC_fnc_garrisonCycle); off: each place asks
    // for itself, for the enemies seen near it
    ["secondLine", true],
    // up to four squads that quiet places can spare wait about 1200 m behind the place in front and go
    // in at once when it will not hold; the reserve of an operation also helps places near the one it
    // waits at (AIC_fnc_nearReserve, AIC_fnc_allocateForces). Off until battles have shown what it is worth
    ["nearReserve", false],
    // a place that was lost is thought to be held by at least what its garrison had, until a scout
    // has looked at it, and one is sent before the counter-attack (AIC_fnc_lostTo,
    // AIC_fnc_allocateForces); off: the counter-attack is sized for the few enemies seen there
    ["carefulCounters", true],
    // the force marches to its assembly area while the scout looks at the place,
    // and does not go in before he has reported (AIC_fnc_allocateForces,
    // AIC_fnc_assaultCycle); off: it stays at home until he is there
    ["marchWhileScouting", true],
    // after a success the next attack follows at once with fresh troops, the
    // worn ones rest in the place they took (AIC_fnc_operationCycle,
    // AIC_fnc_monitorOrders); off: the whole army stops for AIC_OP_PAUSE_WON s
    ["keepPressure", true],
    // those who hold a place they have just taken hear of the next operation meanwhile, except its
    // garrison, and set out when the time is over (AIC_fnc_briefHolders, AIC_fnc_queueOrder);
    // off: the delay of their order begins only then
    ["briefWhileHolding", true],
    // on, with briefWhileHolding: a fresh squad still outside a place just taken goes on at once when those
    // inside are the garrison it wants (AIC_fnc_briefHolders); off: it walks in first and holds it too,
    // unless settleIn has named the garrison
    ["passTheTown", false],
    // on: what no place needs joins the attacks, the share kept back from them is measured by what the
    // places held want as garrison (AIC_fnc_allocateForces); off: it is a fixed share of the army
    ["spareTroopsAttack", false],
    // the towns in front are attacked before those behind them (AIC_fnc_operationCycle)
    ["frontTownsFirst", true],
    // a feint at another place while the main attack forms up (AIC_fnc_feintCycle)
    ["feints", true],
    // an army on the defensive gives up an outlying place in time, before a much
    // stronger enemy is there, and leaves a rear guard (AIC_fnc_frontPostures)
    ["plannedWithdrawal", true],
    // each part of the front attacks, holds or pulls back by itself (AIC_fnc_frontPostures)
    ["frontPostures", true],
    // a squad with a long way to its attack waits for a vehicle to come back
    // when that is faster than walking (AIC_fnc_waitForRide)
    ["transportWaves", true],
    // while an attack needs the trucks none goes for wounded who can wait, or tows; the squad with
    // the longest way rides first, and an empty truck on its way home takes the next one
    // (AIC_fnc_spareTruck, AIC_fnc_longerWay, AIC_fnc_findTransport); free trucks drive to the
    // squads that attack next and pick up those on the march (AIC_fnc_ridesAhead); help for a
    // place of ours under attack comes before all of that (AIC_fnc_helpWanted); in calm times one
    // or two stand near the front (AIC_fnc_frontTrucks)
    ["ridesForAttack", true],
    // the squads of an attack get on at one place, and its vehicles go there in a
    // column, armour first; empty trucks go home together (AIC_fnc_loadingPlace,
    // AIC_fnc_joinColumn, AIC_fnc_columnWatch). Off for now: in a battle a column came apart
    // whose vehicles started far from each other, and its armour arrived last
    ["orderOfMarch", false],
    // vehicles drive round the places the enemy holds, or squads get off before them (AIC_fnc_safeRoads)
    ["safeRoads", true],
    // tanks, APCs and gun cars do not drive past another enemy place to an attack when every road leads there (AIC_fnc_safeRoads)
    ["shutRoads", true],
    // squads on foot go round the places the enemy is known to hold (AIC_fnc_walkRound)
    ["walkRound", true],
    // attacks assemble on a side that is reached without coming past other places the enemy holds (AIC_fnc_assaultFor)
    ["safeAssembly", true],
    // drives that can wait do when every road leads past the enemy, armed vehicles wait where none of
    // his places can see them, and roads keep farther away from his main bases (AIC_fnc_safeRoads)
    ["safeWaiting", true],
    ["useVehicleParks", true],
    ["spreadParking", true],
    // vehicles stuck on small things back off or are set beside them (AIC_fnc_freeVehicles)
    ["freeStuckVehicles", true],
    ["supplyPoints", true],
    // a vehicle that is to be repaired and can be joins no new attack before (AIC_fnc_repairFirst)
    ["repairBeforeAttack", true],
    // a plane on the ground without a job stays parked (AIC_fnc_rearmCycle)
    ["planesWait", true],
    // a gunship that is badly hit, out of ammunition or low on fuel breaks off and goes
    // home at once; off: it circles until ten minutes after its order (AIC_fnc_monitorOrders)
    ["gunshipsGoHome", true],
    ["vehicleRecovery", true],
    // --- logistics: digging in at held places (AIC_fnc_fortifyCycle)
    ["fortifyObjectives", true],
    ["fortifyRoadblocks", true],
    ["fortifyServicePoints", true],
    ["fortifyMaxObjects", 400],
    // what the side holds when its commander starts, with no enemy near, is dug in, mined
    // and watched within two minutes, out of sight of the players (AIC_fnc_readyStart)
    ["readyFromStart", true],
    ["stagedAssaults", true],
    ["spreadGroups", true],

    // --- logistics: transport
    ["useTransport", true],
    ["splitPassengers", true],
    ["dynamicSquads", true],
    // teams of a squad that was split for an attack are one squad again soon after the place is taken
    // (AIC_fnc_teamCycle, needs "dynamicSquads"), and the next attack goes to full squads before those
    // that have become small, and not to one team without the other near by (AIC_fnc_allocateForces); off: a team
    // counts as any squad, and they merge minutes later
    ["wholeSquads", true],
    ["useSupplyTrucks", true],
    // a place of its own for each truck beside an aircraft, slowly there and away (AIC_fnc_apronStop, AIC_fnc_apronWatch)
    ["carefulTrucks", true],
    // ammunition trucks drive to mortars that run out of high explosive or smoke (AIC_fnc_mortarNeeds)
    ["supplyMortars", true],
    // bases have a store of fuel, ammunition, spare parts and men; convoys fill it
    // up from the main base (AIC_fnc_baseStock, AIC_fnc_convoyCycle)
    ["limitedSupplies", true],
    // stacks beside the supply spots show what a base has in store; one that is blown up is
    // lost, and who takes the base gets the rest (AIC_fnc_depotCycle)
    ["supplyDepots", true],
    // an armed vehicle goes with a supply convoy if one can be spared (AIC_fnc_escortFor)
    ["convoyEscorts", false],
    ["transportMinDistance", 1200],
    ["heliTransportDistance", 3000],
    // helicopters land fast under fire and fast-rope squads in where they
    // cannot land (AIC_fnc_heliInsert); ACE3's fast rope when it is loaded
    ["heliHotLanding", true],
    // helicopters fly round every place the enemy holds, the one under attack too, and do not
    // pick up in his sight (AIC_fnc_flightPath, AIC_fnc_airPickup)
    ["safeFlights", true],
    // attack helicopters fight from a side away from the enemy's other places and vehicles, fly
    // round them on the way and turn away outwards (AIC_fnc_gunshipPosition)
    ["gunshipsKeepAway", true],
    // aircraft strike for the assault that goes in first, at enemies clear of our men, and
    // helicopters do not fly off to another place meanwhile (AIC_fnc_assaultsToSupport)
    ["gunshipsWithAssault", true],
    ["useFastRope", true],
    ["fastRopeUseAce", true],
    ["useParadrop", true],
    ["paradropDistance", 3000],
    // squads fly between two held airfields when the trip is longer than
    // this (m) or crosses water (AIC_fnc_airliftFor)
    ["useAirlift", true],
    ["airliftDistance", 6000],
    ["transportSearchRadius", 4000],

    // --- garbage management
    ["manageCleanup", true],
    ["cleanupDelay", 300],
    ["cleanupPlayerDistance", 500],
    ["cleanupMaxPerCycle", 20],

    // --- Jev decision model (CONTRACT.md, "Jev extension")
    ["jevEnabled", true],
    ["jevWeight", 0.6],
    ["jevMinConfidence", 0.3],
    ["jevInterval", 0],
    ["jevModel", "jev-latest"],
    ["jevMaxPerMinute", 30],
    // s after which the general attacks again although the staff keeps saying no (0 = never)
    ["jevHoldMax", 900],

    // --- realism (CONTRACT.md, "Realism extension")
    ["useRecon", true],
    // what a group sees reaches the commander late and roughly (AIC_fnc_gatherIntel)
    ["lateReports", true],
    // known anti-air is remembered, and shelled or attacked before aircraft go
    // in where it stands (AIC_fnc_airDefenceCycle)
    ["airDefenceFirst", true],
    // guns that fired are located and shelled by the enemy's guns, so they
    // change position after every mission (AIC_fnc_moveGuns, AIC_fnc_counterBattery)
    ["gunsMove", true],
    // at once, and not only after the smoke for the assault they have prepared (AIC_fnc_moveGuns)
    ["gunsLeaveAtOnce", false],
    // the last shells are kept for the fire before an assault that is forming up (AIC_fnc_gunReserve)
    ["gunsKeepReserve", true],
    // a team from a place near the enemy lies in wait at the road he would come
    // by, an engineer among them mines it (AIC_fnc_ambushCycle)
    ["ambushes", true],
    // a few men on high ground outside a place near the enemy raise the alarm early (AIC_fnc_lookoutCycle);
    // off for now: lying flat they notice a squad that walks towards them too late
    ["lookouts", false],
    // teams in ambush, patrols and the men at their posts report an enemy force too, lookouts also one that unloads
    // or gathers near the place, and help is asked for with the alarm (AIC_fnc_watchReport, AIC_fnc_buildTargets);
    // off: only sentries and lookouts raise the alarm, and help is sent for what is seen within 700 m of the place
    ["earlyAlarm", true],
    // with "earlyAlarm": the men at their posts, too, search the ground with field glasses, up to 1300 m, every 40 s;
    // off for now: with many garrisons it costs the server time, and they hardly found anybody that way
    ["postsLookFar", false],
    // a man with a small drone in his backpack sends it up: over the place of the main attack before
    // the assault, and in front of a place that expects an attack (AIC_fnc_droneCycle)
    ["scoutDrones", true],
    ["layMines", true],
    ["useMorale", true],
    ["orderDelay", 1.0],
    // the headquarters is a place with a radio and a staff; without it orders and
    // reports are slow until a new one stands (AIC_fnc_commandPost)
    ["commandPost", true],
    ["nightAssaults", true],
    // at night: vehicles near the enemy drive without lights, squads in a fight without
    // night vision send up flares (AIC_fnc_nightCycle)
    ["blackout", true],
    ["handFlares", true],
    ["useQRF", true],
    // a base keeps a quick-reaction force only while this many motorised, mechanised
    // or tank groups are at home there: a lone APC joins the attacks instead. The
    // force itself is never a tank
    ["qrfMinVehicleGroups", 2],
    // and it keeps the job for this long (s) once it has it, also when some of them leave (0 = not)
    ["qrfKeepTime", 600],
    // a broken group gathers a kilometre off, is picked up and taken home
    // (AIC_fnc_recoverCycle), and its dead are replaced at the base
    // (AIC_fnc_refillGroup): at most this many men per base an hour
    ["recoverBroken", true],
    // so does a crew that has lost its vehicle, and it stays out of the attacks
    // until it has one again (AIC_fnc_updateGroups)
    ["crewsGoHome", true],
    // squads that break in the same fight gather at one spot, covered by the fire of
    // their neighbours, and small remnants become one squad there (AIC_fnc_rallySpot,
    // AIC_fnc_coverRetreat, AIC_fnc_joinRemnants)
    ["fallBackTogether", true],
    // a broken squad that is fit again at the rally spot is used from there, one whose place has
    // fallen meanwhile goes to its other half there, and nobody waits for a ride over the last
    // 800 m to the edge of the base (AIC_fnc_backToFight, AIC_fnc_recoverCycle; needs "recoverBroken")
    ["backInTheFight", true],
    // men sent out from their squad (ambush, lookouts) who have had enough go back to it
    // instead of falling back on their own (AIC_fnc_teamGoesHome)
    ["teamsGoHome", true],
    ["replaceLosses", true],
    ["replaceLossesPerHour", 24],
    // badly wounded men are treated and brought back (AIC_fnc_woundedCycle), squads
    // run low on ammunition and are filled up (AIC_fnc_squadAmmoCycle)
    ["woundedCare", true],
    // the wounded of a fight are carried to one place behind it, where a truck takes several
    // at once (AIC_fnc_woundedPoint)
    ["woundedPoint", true],
    ["woundedSearch", true],
    // a broken squad that is surrounded and out of ammunition gives up; prisoners are
    // driven to a base or freed (AIC_fnc_surrenderCycle)
    ["surrender", true],
    ["squadAmmo", true],
    // ... also at the assembly area of an attack, which waits for the truck within limits, and in
    // a place just taken; who goes in with little left goes last (AIC_fnc_assaultCycle)
    ["ammoBeforeAttack", true],
    // the groups on overwatch fire on the defenders while the assault goes in
    // (AIC_fnc_suppressFor); the guns lay smoke on the near edge of the
    // objective as it starts and light a night fight for men without night
    // vision (AIC_fnc_supportCycle)
    ["suppressiveFire", true],
    ["useSmoke", true],
    ["useIllumination", true]
]
