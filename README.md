# Danica Dynamic Campaign

A perpetual, persistent dynamic campaign for DCS World. One Lua engine runs inside a 24/7 server
mission, the war keeps going whether anyone is online or not, and when one side loses its last
base the server moves on to the next map in the rotation.

**Status: v0.42 — all four maps, unattended rotation, and a lot of war on top.** Ground forces hold
nodes, mass for assaults and capture bases. Every base runs on supply that trucks, transport aircraft,
helicopters and **supply ships** carry forward. Each side has a **mission board** of 38 mission types —
CAS, BAI, strike, SEAD/DEAD, CAP, escort, convoy escort, recon, CSAR, logistics, FARPs, anti-ship, SCUD
hunts, amphibious landings and more — and every mission writes its effect into the war. Several pilots can
**fly one mission together**. AI fighters, strike packages, tankers, AWACS and carrier air wings fly for
both sides, and **pilot records** follow players across wars and maps. **Territory and the front line**
are drawn on the F10 map, and **fog of war** means each side only sees the enemy it has detected.
**Carriers** (Stennis, Tarawa, Kuznetsov) sail on every map, **weather drifts** over hours, **night**
battles are lit by flares, and every mission carries **kneeboard pages** and **DTC cartridges**.
**Combined Arms** commanders can drive the campaign's own platoons and fly **ground missions**, fighter pilots on the ground get
**QRA scrambles**, helicopter engineers **repair** bases, and a **performance guard** thins the war
out when the server is loaded. The war
runs on **Caucasus → Syria → Persian Gulf → Cold War Germany**: when one side wins, the next map loads by
itself. Ready-to-fly missions are generated for all four.

**What changed in each version: [CHANGELOG.md](CHANGELOG.md).**

![Simulated war](docs/sim_war.png)

*A simulated war with nobody online. Players near a front fight it as real DCS units instead.*

---

## Quick start

**Only access to the missions folder and the server's web UI** (a hosted server)? That works:

1. Upload the four `dist/DCC_*.miz` files.
2. In the server UI, put them in the mission list in this order: Caucasus, Syria, PersianGulf,
   GermanyCW, and switch on looping the list.
3. Start the server. Each war runs for **24 hours** (or until you stop the server); when it is won —
   by conquest or on the clock — the mission ends after two minutes and the server loads the next map.

Without file access the war **cannot be saved**: stopping the server starts that map's war over, and pilot
records last one session. Players are told so at the start. If the host ever enables `io`/`lfs` (step 1
below), saving, the 7-day war clock, persistent pilots and the companion tools switch on by themselves —
nothing to change in the missions.

**Full access to the server PC:**

1. **Server: allow saving** — see [step 1](#1-allow-the-campaign-to-save) below.
2. **Copy the missions** `dist/DCC_*.miz` (the four maps and their weather versions `DCC_<map>_wx2..4.miz`) to
   `Saved Games\DCS\Missions\DCC\` and put `DCC_Caucasus.miz` in the server's mission list.
3. **Install the rotation hook**: copy `hooks/DCC_rotation_hook.lua` to
   `Saved Games\DCS\Scripts\Hooks\`, and untick *Pause without clients* in the server settings.
4. **Start it as a multiplayer server** (also locally for testing: *Multiplayer → New server*).
   Pick a side and an aircraft at any airbase your side owns.
5. **Optional — web map and Discord:** copy the `server/` folder to the server PC, copy
   `dcc_companion.example.json` to `dcc_companion.json`, fill in your `DCC` folder and Discord
   webhook, and run `start_companion.bat`. See [Web map and Discord](#web-map-and-discord).

That's it — the mission already contains the engine, every airbase, the player aircraft and
the AI aircraft templates.

---

## Flying missions

In the cockpit: **F10 → Other → Missions**:

| Menu | What it does |
| --- | --- |
| **Join a flight** | Missions other pilots of your side are flying right now (any distance) — one click and you are on it |
| **Mission board** | One submenu per mission type your aircraft can fly, 9 per page (*More missions* for the rest) |
| **My mission** | Brief again / abandon |
| **Pilot records** | Your record, the leaderboard, the squadron leaderboard |

No F10 level ever holds more than 10 items (DCS's own paging is unreliable). Taking a mission gives a
briefing — target in degrees/decimal minutes, degrees/minutes/seconds and MGRS, **target elevation**,
bearing and range from you, what success does — and a mark on your F10 map. Every message stays on
screen at least 10 s.

**Difficulty (v0.77).** Every mission on the board carries **[E]**, **[M]** or **[H]**, from what your side
*knows* (contacts, not the truth): **HARD** — a known SAM site within 25 km of the target; **MEDIUM** — over enemy
ground, or known vehicles, MANPADS or artillery within 8 km; **EASY** — neither. The briefing says why and lists
up to 3 known threats with distance and direction ("THREAT: 9 vehicles seen 3 km N of the target"); helicopters
are reminded to stay out of the vehicles' gun range, and rookies taking a HARD one are pointed to EASY ones.

**Base status at spawn (v0.77).** When you spawn you are told your base's status (`BASE STATUS - Senaki: LOW
SUPPLY, SAM DOWN`) and how many of your bases have problems; *Campaign status* lists them all ("!!" for red).

**Flying together.** Any number of pilots can take the same mission. The board shows who is on it
(`SEAD: air defence at Sukhumi [2: Anna, Bo]`), the flight is told when someone joins or leaves, the
briefing lists the flight, and when it succeeds **everyone** gets the mission points, plus a **+5 team
bonus** with 2 or more pilots.

**Local missions for helicopters and slow aircraft.** Helicopters see only missions within **60 nm** of
where they spawned, slow movers (A-10, Su-25, trainers, warbirds) within **120 nm**, nearest first with
the distance shown. The campaign also **creates** missions near them — supply runs, convoy escort, FARP
building, MEDEVAC, prisoners — the moment they spawn, so a rear base always has work.

| Mission | Who | Target | Success when | Effect in the war |
| --- | --- | --- | --- | --- |
| **CAS** | A2G | A base under attack (ours or theirs) | The battle goes your side's way | Who holds the base; every kill is permanent |
| **BAI** | A2G | Enemy convoy or column on a road | It is destroyed | Its cargo or platoons never arrive |
| **STRIKE** | A2G | Fuel tanks and warehouses at an enemy depot/airbase | A building is destroyed | Each one burns 25 SU and cuts the base's output (all gone = 30 %); one rebuilt every 3 h |
| **SEAD/DEAD** | SEAD | Enemy SAM site (Hawk / SA-11) | Hawk: radars or whole site killed. **SA-11: search radar and all 3 launchers** (each launcher has its own radar, v0.56) | Radars: site offline ~4 h. Radars + launchers: destroyed, rebuilt in ~8 h for 60 SU (v0.62). Launchers you kill stay dead until then (v0.56) |
| **EWR** | A2G | Enemy early-warning radar | It is destroyed | That side loses its long-range air picture there (6 h, 40 SU) |
| **CAP** | A2A | Your main-effort area | 20 min on station, or an air kill there | 1 h of air superiority: enemy AI attack sorties stay away |
| **ESCORT** | A2A (supply helicopters: anyone) | Your airlift transport or supply helicopters | They land with you mostly within 15 km | Cargo delivered |
| **PKGESCORT** | A2A | Your side's STRIKE / INDUSTRY / EWR / RUNWAY mission | Within 25 km of the target when it is hit | **Package bonus** (+10) for strikers, SEAD and escorts who flew together |
| **HVAESCORT** | A2A | Your tanker or AWACS (flagged when enemy fighters hunt it) | 20 min within 40 km | Keeps it alive — a lost one is gone for 2 h |
| **INTERCEPT** | A2A (helicopters: anyone) | Enemy strike package, assault or landing helicopters, airlift | Shot down before it arrives | The strike, landing or supply never happens |
| **TANKER / HVAA** | A2A | Enemy tanker / AWACS | Shot down | No refuelling / half blind for hours |
| **CONVOY** | Helicopters | Your convoy to the front | It arrives with you mostly within 3 km | Ambushes wait on its road (two of them); escorted = not hit by dice ambushes |
| **RECON** | Anyone | Enemy base near the front | Overfly within 8 km below 4500 m | Its garrison, supply and SAM status (with photos) appear on your side's map |
| **CSAR** | Transport helicopters | Your downed pilot | Land within 150 m (green smoke), then at a friendly base | Pilot saved, aircraft refunded. An **enemy search party** walks toward him from the nearest enemy base — if it gets there first he is captured |
| **LOGISTICS** | Transport helicopters | Your base short of supply | You unload a supply crate there | +10 SU per crate |
| **FARP** | Transport helicopters | A friendly town behind the front | FARP kit or 3 crates delivered | Helicopter spawns, rearm and refuel there |
| **FARPSUP** | Transport helicopters | Your FARP below half stock | Crates delivered there | Keeps it running — a dry FARP has no spawns and empty shelves |
| **MEDEVAC** | Transport helicopters | Wounded after a battle | Picked up and flown to an own airbase or depot | The garrison recovers (+10 % health); +15 points |
| **AIRASSAULT** | Transport helicopters | A weak enemy base near the front (not a depot), and the own base to load troops at | Your troops land within 3 km of it (CTLD) | They attack it at once. When you are airborne an **AI gunship pair** (AH-64D / Mi-24P) flies ahead to clear the landing zone (v0.49) |
| **POW** | Transport helicopters | Prisoners after a capture or surrender | Flown to an own airbase or depot | Interrogation: intel on the 2 nearest enemy bases; +10 points |
| **AMPHIB** | Anyone | Your marines' landing helicopters from the Tarawa / Kuznetsov | Within 20 km before they land | Marines attack a coastal town |
| **RUNWAY** | A2G | Enemy airbase near the front, or a depot | 6000 lb of bombs within 60 m of the runway centre line (v0.54) | Airfield closed 4 h: no airlifts, no fixed-wing spawns; repair costs 30 SU. Shown to both sides as orange **RUNWAY CLOSED - opens in …** on the F10 map, in *Campaign status* and on the web map (v0.75) |
| **INDUSTRY** | A2G | Enemy factory, power plant or refinery | 2 of its 3 buildings destroyed | That side's production −12 % per site until rebuilt (a day, 80 SU) |
| **ARTY / FORT / BRIDGE** | A2G (BRIDGE: fixed-wing only, v0.55) | Enemy battery / bunkers / a bridge on a supply road | Destroyed | See [Ground war](#ground-war). ARTY: **no artillery since v0.80** |
| **ANTISHIP** | A2G | Enemy carrier group (once found) | Sunk | Its air wing is gone for the rest of the war |
| **SHIPSTRIKE / SHIPESCORT** | A2G / anyone | A supply ship on a sea lane | Sunk / docks with you near | 40 SU lost / delivered |
| **SCUD** | A2G | A RED SCUD launcher that just fired | Destroyed before it moves on (~15 min) | No more SCUD impacts from it for 12 h. **Off since v0.80** (`ext3.scud.enabled`) |
| **OVERWATCH** (v0.80) | Anyone — planes and helicopters | Every own base, those under attack and on the front first. Each base has one fixed **overwatch waypoint**, 4 km from it toward the nearest enemy base, shown as `OW <base>` on your F10 map | On station: planes within 12 km of the waypoint for 20 min, helicopters within 3 km for 15 min (you are told when you are on and off station) | The base is **watched for 2 h**: its defenders fight 15 % better and it has air cover; the map label says `OW <base> - watched` |
| **POPUP** | A2G | A MANPADS team or mobile SAM someone has seen | Destroyed | One less hidden threat near the front |
| **SNATCH** | Transport helicopters | Enemy pilot or AI crew on the ground | Land within 150 m, then at a friendly base | Prisoner: your side learns his home base; +15 points |
| **COIN** | A2G | Partisan cell near a town you hold (Syria, Gulf) | The cell's group is wiped out | Stops sabotage and ambushes around the town |

### What it takes (firepower guide, v0.53)

The briefing of every target mission ends with a **Weapons:** line. **Bridges and runways follow the campaign's own
rule** (v0.54): it adds up the weight of every bomb that lands on them (Mk-82 500 lb, Mk-83 1000, Mk-84 / GBU-10 /
GBU-31 2000, FAB-250 550, FAB-500 1100, FAB-1500 3300 …; table `ext.bombLb`). Everything else is ordinary DCS
damage, so those are rules of thumb, not guarantees.

| Target | What it takes |
| --- | --- |
| **Bridge** (BRIDGE, fixed-wing only since v0.55) | **2000 lb of bombs in total** on the span, each within 40 m of the bridge: one Mk-84 / GBU-10 / GBU-31, two Mk-83 or four Mk-82. Rockets and missiles do not count. A downed bridge closes its road for 6 h. |
| **Runway** (RUNWAY) | **6000 lb of bombs in total**, each within **60 m of the centre line**: three Mk-84 / GBU-31, six Mk-83 or twelve Mk-82. Rockets and missiles do not count. Closed for 4 h. |
| **Fuel tanks** (STRIKE) | One 500 lb bomb or a Maverick / Kh-25 each |
| **Warehouses** (STRIKE) | A 1000–2000 lb bomb, or 2–3 × 500 lb each |
| **Factory, power plant, refinery** (INDUSTRY) | 1–2 × 500 lb or one 1000 lb bomb per building; 2 of the 3 complete it |
| **Fortifications** (FORT) | Sandbag positions: one 500 lb bomb or a few rockets. The concrete bunker: a 2000 lb bomb or a penetrator (GBU-31(V)3/B) |
| **SAM site** (SEAD/DEAD) | Radar: one HARM / Kh-58 / Kh-31P hit (or a Maverick / 500 lb bomb). Launchers: a Maverick, 500 lb bomb or cluster bomb each |
| **Early-warning radar** (EWR) | One HARM / Kh-31P, a Maverick or a 500 lb bomb |
| **Artillery** (ARTY), **SCUD** | A Maverick, Hellfire, Vikhr or 500 lb bomb per vehicle; cluster bombs (CBU-97/87, RBK) take several at once |
| **Pop-up threat** (POPUP), **partisans** (COIN) | Rockets, cluster bombs or the gun; a mobile SAM: a Maverick / Hellfire or 500 lb bomb |
| **Supply ship** (SHIPSTRIKE) | 1–2 anti-ship missiles (Harpoon, Kh-31A, Kh-35) or one 1000–2000 lb bomb hit |
| **Minelayer** (MINELAYER) | Armed, shoots back: 1–2 anti-ship missiles from stand-off range |
| **Carrier group** (ANTISHIP) | A package: 4 anti-ship missiles; the escorts shoot back |

**Helicopter cargo is CTLD** (see [Helicopter logistics (CTLD)](#helicopter-logistics-ctld)): crates,
troops, FOBs and AA systems through **F10 → CTLD**, all of it tied to the war.

**AI air.** Each side has a pool of AI fighters and attack aircraft, bought with depot supply.
While anyone is flying, each side keeps a CAP pair over its main effort, sends attack pairs to
battles near players (not into enemy air cover or an active SAM), and now and then tries to
intercept an enemy airlift. Shot-down AI aircraft are gone from the pool.

**Pilot records** (`pilots.json`, kept across wars and maps): sorties, flight time, kills (air,
ground, convoy, SAM, buildings), missions by type, rescues flown and received, ejections, deaths
and captures. Score sets rank, from Lieutenant to General.

**Victory bonus:** when a war ends, every pilot who did enough for the winning side in that war —
**3 sorties or 1 completed mission** for that side (`victoryMinSorties`) — gets **+150 points for a
conquest** (the whole map taken) or **+50 for a war-clock win**. The record shows wars won of each
kind. Switching sides is allowed: do enough for both and you collect whichever side wins.

**War report:** at the end of every war the server shows, and saves as
`Saved Games\DCS\DCC\<Map>_war_report_<tick>.txt` (ready to paste into Discord):

```
=== WAR REPORT - Caucasus ===
RED won on the war clock after 7.0 days.
Bases held at the end:   BLUE 18 / RED 21
Bases captured:          BLUE 56 / RED 52
Platoons lost:           BLUE 786 / RED 685
Supply delivered (SU):   BLUE 15951 / RED 15449
Supply destroyed (SU):   BLUE 658 / RED 408
AI aircraft lost:        BLUE 4 / RED 7
Top pilots (12 flew in this war):
  1. Morten (BLUE) - 356 points, 14 sorties, 6 missions
  ...
Victory bonus (+50 points, war clock) for 5 RED pilots: ...
```

Points in the report are those scored in that war only.

## Air war

| Feature | What happens | Your mission |
| --- | --- | --- |
| **Strike packages** | About every 45 min each side sends a raid at a real target: 2 strikers, 2 escorts, and 2 SEAD aircraft (HARM / Kh-31P) when the target has a SAM. If the strikers get within 6 km, the target is hit: a store burns, the SAM radar or EWR goes down, or the FARP is gone. | **INTERCEPT** (once detected) — kill the strikers before they arrive |
| **Retaliation** (v0.77) | RED remembers where the raiders come from. Every ground loss a player inflicts (convoy truck 1, other vehicle 0.5, SAM/EWR unit 2, structure 1) adds to RED's grudge against the base that player flew from; it halves every 3 h. At 6 RED's next strike package goes there within 10 min — the **FARP** (destroyed), the **runway** (closed 4 h) or the stores — and BLUE is warned: "INTEL: RED is sending a strike package against …" (`air.retaliation`; BLUE off). | **INTERCEPT** — and guard the base you fly from |
| **Damaged AI** (v0.77) | An AI aircraft below 60 % health with no player within 15 km is removed (a damaged AI turning home is where DCS itself crashed); the player who hit it within 15 min gets the kill and a "SPLASH" message (`air.damagedAi`). | — |
| **Armour vs helicopters** (v0.77) | Tanks, IFVs and APCs fire at aircraft only within 40 % of their weapons' range (DCS option *AC engagement range restriction*); AAA and SAMs keep their full range (`ground.armourVsAirPct`, 100 = off). | Still: stay out of gun range |
| **Helicopter assaults** | About every 75 min a side flies a platoon in two UH-60 / Mi-8 to a weak enemy base (≤2 platoons) within 70 km. If they land, the troops attack; if they are shot down, the platoon is lost. | **INTERCEPT** — the same mission, on helicopters |
| **Tankers** | BLUE KC-135MPRS (drogue, TACAN 51X), RED IL-78M (52X), orbiting behind the AWACS while anyone is online. | **TANKER** — shoot down the enemy's |
| **Recon drones** | MQ-9 / Wing Loong over the base a side is attacking; it spots ground units within 8 km for its side's map. | Shoot it down to blind them |
| **Forward CAP** | The AI covers its own base the enemy is massing against. | — |
| **Extra CAP** (v0.66) | RED keeps one more fighter pair on CAP over its front-line base nearest the BLUE players (`air.extraCap`, per side; BLUE 0). It draws on RED's fighter pool like every AI sortie. | **CAP** / **SWEEP** |
| **Sector CAP** (v0.67) | Two more RED fighter pairs on CAP over front-line bases in other sectors — each at least 40 km from every other RED CAP, as far apart as the front allows (`air.sectorCap`, `air.sectorCapKm`). A short front may have room for only one. | **CAP** / **SWEEP** |
| **Fighter sweep** (v0.76) | RED pushes a fighter pair across the front toward the BLUE aircraft nearest it (players or AI, up to 80 km behind BLUE's front-line bases). They engage anything in the air within 80 km on the way in, patrol there and go home after 40 min; the next one 20 min after that. No sweep when nothing BLUE flies near the front (`air.sweep`; BLUE 0). | **CAP** / **SWEEP**, AWACS bogey dope |
| **Layered air defence** | A SAM site only lights up at 60 km when its side's early-warning radar or AWACS is tracking you; on its own it waits until 25 km. Every BLUE site and about a third of RED's have point defence (Avenger / Tor) that stays on when the main radar goes dark (v0.72: the Tor shoots down HARMs and bombs, so not at every SA-11). Kill the EWRs first. | EWR, SEAD |
| **Credit on landing** | Mission points are logged when you land at a friendly base or your carrier. Die or eject on the way home and they are lost (the damage to the enemy still counts). | — |
| **Cooldown** | Two deaths within an hour ground a pilot from fast jets for 15 min. Helicopters are always allowed. | — |
| **Rookies** (v0.69) | A pilot's first 10 sorties are a grace period: dying neither grounds him nor costs points, and he is told so when he spawns. Every player loss is written to `dcs.log` with what hit him ("DCC: loss … hit by SA-18 Igla manpad …"), so you can see what kills the new players. | — |
| **Leaving a slot you may not fly** | Spawning at an enemy-held base, while grounded, at a closed runway, or taking off with weapons the base cannot supply sends you back to spectators with the reason in chat, a few seconds later (v0.58: the aircraft was destroyed, which left dynamic-spawn pilots in a "ghost" no one else could see; v0.68: doing it at once crashed the server). A base with a **closed runway shows no planes** in the dynamic spawn list until it reopens — helicopters still spawn there. Ejecting on the ground at your own base just leaves the slot — no CSAR. | — |
| **Multicrew** | Crew members (C-130J, CH-47F, AH-64D) can change seats without the pilot losing his menus or mission; any player in the aircraft can use its *Supply crate* menu. | — |
| **HVA hunts** | About every 90 min (players on) enemy fighters go after your tanker or AWACS — your side is warned. A lost tanker or AWACS is not replaced for 2 h. | **HVAESCORT** |
| **Aces get hunted** | 3 air kills in one sortie and the enemy vectors a fighter pair onto you (at most every 30 min). | Survive it |
| **Datalink** | Every script-spawned aircraft (AWACS, tankers, AI fighters, CTLD helicopters) has EPLRS on, so Link 16 / SADL users see AWACS tracks; fixed slots carry the Mission Editor's datalink settings and unique Link 16 STNs. BLUE includes the USA (no units) and *Unrestricted SATNAV* is on, so both sides have GPS — without it the F-16's Link 16 never syncs with *GPS TIME ON*. | — |

The AI air forces are bigger to carry all of this: 16 fighters and 16 attack aircraft per side to start,
one more bought every hour (max 24).

## Ground war

| Feature | What happens | Your mission |
| --- | --- | --- |
| **Artillery** — **off since v0.80** for both sides (team: hard to defend against, too much interruption; `ground.artillerySides`). This also ends *Support > Artillery* and artillery crates (their load becomes supply) | 2 batteries per side (M109 / 2S19) move up behind the main effort and next to bases under attack. A battery next to a battle makes the enemy lose 30 % more; near players it is a real battery shelling the fight. Firing gives it away. | **ARTY** — destroy the battery (rebuilt after 6 h) |
| **Front skirmishes** | Small fights (2 vehicles each side) always run on up to 8 front roads, even far from players, so there is always something for CAS. They follow the front and come back 30 min after being wiped out. | CAS anywhere on the front |
| **Fortifications** | A base nobody attacks digs in: one level every 6 h (10 supply), up to 3, +10 % defence each. Bunkers appear when you are near. | **FORT** — destroy bunkers before an assault |
| **Bridges** | Real DCS bridges on the roads are found at mission start. A destroyed bridge (DCS damage, or 2000 lb of bombs on its span, v0.54) closes its road for 6 h: columns on it stop and the AI routes around it. | **BRIDGE** — on enemy supply roads |
| **Morale** | A base out of supply defends at 70 %, one cut off from every depot at 80 %. Cut off, out of supply and down to 2 platoons, it surrenders. | Encircle and starve |
| **Artillery duels** | A battery with no battle to support shells the nearest enemy base: it loses supply every tick, and the flashes give the battery away. Players within 15 km see the impacts. | **ARTY** |
| **Prisoners and wounded** | Captures and surrenders leave prisoners, battles leave wounded, waiting at the base for a helicopter. | **POW**, **MEDEVAC** |
| **SCUDs (RED)** — **off since v0.80** (team: hard to defend against, too much interruption; `ext3.scud.enabled`) | 2 launchers in the rear fire at BLUE depots and airbases every ~2.5 h (−15 SU, 35 % chance of a closed runway). The launch reveals them; 15 min later they move on. Rebuilt after 12 h. | **SCUD** hunt |
| **Pop-up threats** | MANPADS teams and mobile SAMs (Stinger / Avenger, Igla / Strela) appear near the front, up to 3 per side for ~1.5 h, real units whenever enemy aircraft are within 40 km. On the map only once someone has seen one (8 km, line of sight) or it fires. | **POPUP** |
| **Night illumination** | At night every battle with a player within 25 km is lit by a flare every 5 min (v0.57); more on call (F10 → Support). | — |
| **Dry land** | Every ground group and static spawned by any script (CTLD's too) is moved out of the water, waypoints included. | — |

## Radars, AWACS and recon photos

| What | How it works | How to hurt it |
| --- | --- | --- |
| **Early-warning radar (EWR)** | One at every depot (theater packs can add more). Sees enemy aircraft within 180 km — but only above the radar horizon: at 100 km you must be above ~370 m to show up, at 150 km above ~1 km. Terrain blocks it too. Your own coverage is a faint ring on your map. | It always transmits, so enemy aircraft hear it (ELINT, 200 km) and an **EWR** strike mission appears. Destroyed = 6 h and 40 supply to rebuild. Captured = destroyed. |
| **AWACS** (E-3A / A-50) | While anyone is online each side keeps one orbiting 120 km behind its front at 9 km altitude. It sees aircraft out to 350 km. Relieved every 4 h, lands when the server empties. Two per side; a lost one is replaced after 6 h for 40 supply. | Once someone has seen it, the enemy gets an **HVAA** mission (high-value airborne asset). Shoot it down and that side is half blind until a replacement is bought. |
| **Recon photos** | A completed recon mission photographs the base: each platoon with its vehicle types (`[photo] 4x T-72B3`) on your side's map, plus a photo report message to the pilot listing every platoon, the SAM and the radar status. | — |

DCS cannot add pictures to the kneeboard while a mission runs, so the photos are F10 map labels and a
message rather than images.

**Low flying now matters:** below the radar horizon, away from AWACS, nobody on the other side sees you
on their map unless they have eyes on you.

## Map rotation

```
 war won on Caucasus ──► mission writes DCC\rotation.json  { state = "ended", next = "Syria" }
                         sets user flag 9900, announces the winner
        server hook  ──► "[DCC] The war on Caucasus is over. The campaign moves to Syria in 120 seconds."
                     ──► loads Missions\DCC\DCC_Syria.miz
     Syria mission   ──► new war on Syria, rotation.json { current = "Syria", state = "running" }
```

- The rotation is fixed: Caucasus → Syria → Persian Gulf → Cold War Germany → Caucasus.
- **War clock: every war ends after 7 days** of server time, even on an empty server. If nobody has
  conquered the map by then, the side that has **gained more ground since the start** wins (bases held
  now minus bases held at the start — fair on maps where one side starts bigger; a tie goes to the
  stronger army, then to the bigger supply stock). Everyone gets a warning 24 h, 6 h and 1 h before the
  end, naming the side that is ahead; **Campaign status** and the web map show the time left. A win on the clock rotates the
  map exactly like a conquest. A save from before the clock existed gets a fresh 7 days.
- **Pilots carry over** (`pilots.json`); each map keeps its own war save, and a finished war is archived.
- **Restarts are safe:** if the server comes back on the wrong DCC mission (the mission list still starts
  on Caucasus), that mission does not start a war; the hook loads the right map within 10 seconds.
- Missions that are not `DCC_*.miz` are never touched. To pick a map by hand, stop the server and
  delete `Saved Games\DCS\DCC\rotation.json`.
- The hook only needs the `DCC_<map>.miz` files in `Missions\DCC\`; if one is missing it says so in
  chat and in `dcs.log` (`DCC-ROTATION`) and waits.
- Prefer DCSServerBot? Leave the hook out and let it watch user flag 9900 instead.
- **Daily restart (v0.48):** every day at **04:00 Danish time** (summer time handled, whatever the server's own time
  zone) the hook saves the war and reloads the mission — a 24/7 DCS server builds up memory over the days.
  Everyone is warned **30, 10 and 1 minute** before, in chat and on screen; the war carries on from the save. A
  mission must have run 10 minutes first, so a restart never loops. Change it at the top of
  `hooks/DCC_rotation_hook.lua` (`restart.time`, `restart.zone = "local"` for the server's clock,
  `restart.enabled = false` to switch it off).
- **New weather every day (v0.61):** each map comes in 4 weather versions (`DCC_<map>.miz`, `_wx2`, `_wx3`,
  `_wx4`; highs and lows mixed, more highs over the Gulf, more lows over Germany). The daily restart loads the next
  one that is in `Missions\DCC\`, so the sky changes every morning and comes round again every 4 days. Copy only
  `DCC_<map>.miz` and the weather never changes. Number of versions: `world.dynamicWeather.variants`.

## SRS voice (v0.50)

If the server runs **SRS** (Simple Radio Standalone), the campaign talks on three frequencies per side (both sides
use the same numbers; SRS keeps the coalitions apart):

| Frequency | Name | What you hear |
| --- | --- | --- |
| **238.0 AM** | Overlord | Your **bogey dope** answers, read out like a controller ("Morten, Overlord, bra 0 9 0, 20, 20 thousand, hot.") |
| **239.0 AM** | Command | Captures, repulsed attacks, AWACS losses, surrenders, the war clock and victory; your side's main effort, bases out of supply and air assaults |
| **240.0 AM** | Information | **Airfield information** for the own airbase you sit at: wind, temperature, QNH, runway open/closed, aircraft in stock (every 15 min per base) |

The text messages stay as they are; the voice is extra. The frequencies are on the kneeboard's comms page.

**How it works:** a mission may not start programs while `MissionScripting.lua` is sanitized, but a server hook may.
So the mission only queues the lines, and the hook (`hooks/DCC_rotation_hook.lua`) collects them every 5 s and plays
each with SRS's `DCS-SR-ExternalAudio.exe`, one at a time per frequency. **Server setup:** open the hook and set
`srs.dir` to the SRS install folder (default `C:\Program Files\DCS-SimpleRadio-Standalone`) and `srs.port` if your
SRS server does not use 5002. `dcs.log` says `DCC-ROTATION: SRS text-to-speech found in ...` (or not found — then
there is simply no voice). Frequencies, voices and timing: `srs.*` in `src/dcc_config.lua`.

## Headquarters

Each side has a **HQ** — a depot named `main` in the theater pack: Caucasus **Kutaisi** / **Krasnodar-Center**,
Syria **Ramat David** / **Damascus**, Persian Gulf **Al Dhafra** / **Bandar Abbas**, Germany **Frankfurt** /
**Schönefeld**. It is drawn on everyone's F10 map with a **★ star and a double ring**, named in *Campaign status*,
and marked on the kneeboard map. If the HQ falls, the side's next depot becomes its HQ (v0.38).

## The four maps

All four theater packs are generated by `tools/make_theater.py` from short scenario files in
`tools/scenarios/` (Caucasus is hand-made). Square = depot, triangle = airbase, yellow = front at the
start, dashed = sea crossing.

| Map | Scenario | Size |
| --- | --- | --- |
| **Caucasus** | BLUE Georgia vs RED north, Abkhazia, South Ossetia | 39 nodes |
| **Syria** | BLUE Israel, Jordan, south Lebanon vs RED Syria and the Bekaa. Fronts: Golan, Daraa–Irbid, Beirut–Bekaa | 45 nodes |
| **Persian Gulf** | RED has landed on Musandam and the northern Emirates and holds the islands; BLUE holds the rest of the UAE. Islands and the Strait are linked by **sea crossings** | 32 nodes, 11 sea crossings |
| **Cold War Germany** | Modern forces on the old inner-German border, Baltic to the Fulda Gap; BLUE west, RED east | 55 nodes |

| Syria | Persian Gulf | Germany |
| --- | --- | --- |
| ![Syria](docs/theater_syria.png) | ![Persian Gulf](docs/theater_persiangulf.png) | ![Germany](docs/theater_germanycw.png) |

**Sea crossings** are ferries and landing craft: columns and convoys on them run on dice only (they
never spawn and cannot be BAI or ambush targets). Fight them at the ports and islands, and in the air.

**Balance**, measured offline with nobody online, as wins on the 7-day clock (the AI fights alone; with
players, players decide), re-tuned with veterancy, industry and supply helicopters in (v0.11): Caucasus
BLUE 7 of 16, Persian Gulf BLUE 9 of 16 (BLUE production × 1.05), Syria BLUE 18 of 32 (RED × 1.10),
Germany BLUE 18 of 32 (RED × 1.10). Single batches swing a lot.
**Depot placement matters far more than production multipliers:** with BLUE's Caucasus depot at Tbilisi
BLUE gained ground in 11 of 12 wars (now Kutaisi: 5 of 12); with RED's Gulf depot at Ras Al Khaimah
RED won every war (now Khasab).

**Adding a map or changing a scenario:**

```bash
# edit or copy tools/scenarios/syria.py (airbases by DCS name, towns by lat/lon, who owns what)
PYTHONPATH=<pydcs clone> python tools/make_theater.py Syria     # -> theaters/syria.lua + docs/theater_syria.png
python tools/run_lua.py tests/test_theaters.lua                  # connected, depots, war runs
python tools/build_bundle.py && python tools/make_mission.py --theater Syria --out dist/DCC_Syria.miz
```

The generator takes airbase positions from pydcs (the same coordinates DCS uses), builds roads as a
Gabriel graph (two bases are linked when no third base lies inside the circle drawn on the line between
them: short links, no crossings), joins separate pieces with their shortest link and checks the result.

## Web map and Discord

`server/dcc_companion.py` runs next to the DCS server (plain Python 3.8+, nothing to install). It
reads two files the campaign writes every few minutes and does two jobs:

| Job | What it does |
| --- | --- |
| **Live web map** — `http://<server>:8088/` | Front line and base owners on a real map, war clock and who is ahead, weather, the latest captures and kills, the **leaderboard** (top 50; click a name for that pilot's page: rank, sorties, hours, kills, missions and his **last 5 sorties**), squadrons and the **latest sorties** of everyone (v0.51). Refreshes every 30 s; works on a phone. Only public information: no garrison sizes, no supply, no enemy positions. |
| **Discord feed** — through a channel webhook | Posts captures, radar / AWACS / SAM / ship kills, convoys destroyed, completed missions, FARPs built, weather changes, war-clock warnings, the victory and the full war report. Each event once, even after restarts; if Discord is down it retries. **Once a week** (default Monday 18:00, the companion PC's time) a **Week in the war** summary: bases gained, sorties flown, the week's top 5 pilots and top squadrons by points gained (v0.51; `"weekly": {"day": "mon", "hour": 18}` or `false` in `dcc_companion.json`). |

Setup: in Discord, *channel settings → Integrations → Webhooks → New webhook → Copy URL*. Put it and
your `Saved Games\DCS\DCC` folder in `server/dcc_companion.json` (copy the example), then run
`start_companion.bat`. Open port 8088 in the Windows firewall to share the map. Other modes:
`--once` (post and exit, for Task Scheduler), `--static <dir>` (write `index.html` + `public.json` for
any web host), `--no-web`, `--no-discord`. **DCSServerBot** users can run it alongside; nothing clashes.

## Squadrons

Put a tag in your DCS name — `[VKG] Morten`, `VKG | Morten`, `-=VKG=- Morten` or `Morten [VKG]` (2–8
letters or digits) — and you fly for that squadron. **F10 → Missions → Squadron leaderboard** adds up
the members' scores and war wins; the war report lists the top squadrons of that war, and the web map
shows the board. Every sortie you land back home after (own base, FARP or carrier) is kept in your record — type,
time, kills, missions, points — and the last 5 appear on your pilot page on the web map (v0.51).

## Weather, night and the AI's memory

**Weather drifts.** It is one number — clear, overcast, rain, storm — that moves a little every 5
minutes toward the next weather front, picked every 2–6 hours. Clear to rain takes about 3 hours; it always
passes through the stages in between, with forecasts on screen ("Met office: rain within about 3 h") and the
trend in Campaign status. Every effect follows the weather smoothly:

| | Ground columns | Dice battles | Eyes | Helicopter missions | AI attack aircraft |
| --- | --- | --- | --- | --- | --- |
| Overcast | — | — | 90 % | yes | yes |
| Rain | 80 % speed | slower | 60 % | yes | yes |
| Storm | 60 % speed | slower | 40 % | **none offered** | **grounded** |

**Fog is off by default (v0.72)** — DCS fog costs players a lot of frames. `world.fogMode = "thin"` gives a thin
layer (never thicker than 150 m, visibility never below 4 km, set without rolling in); `"full"` the old fog that
rolls in and lifts over each 5-minute step (light haze before rain, 4 km in rain, 1.5 km in a storm; DCS 2.9.10+).
Weather still slows columns and shortens eyes with the fog off. Clouds and rain themselves cannot be changed by a
script while a mission runs.

**DCS dynamic weather (v0.60).** Every built mission uses the Mission Editor's *dynamic* weather: 2–4 pressure
systems over and around the map that move while the mission runs, so wind, QNH, cloud and rain change across the
map and through the day. Each build rolls a **high** (anticyclone: settled, light winds) or a **low** (cyclone:
wind, cloud, rain) — more highs over the Gulf, more lows over Germany (`world.dynamicWeather.highChance`). At
mission start the campaign's own weather heads the same way (a high toward clear, a low toward rain), so fog,
column speeds and the forecast match the sky. Dynamic weather uses DCS's older cloud system: fewer clouds and no
cloud presets. Set `world.dynamicWeather.enabled = false` for static weather with the map's prevailing wind.
Each map has 4 weather versions, and the daily restart loads the next one (v0.61), so every morning brings a new
sky. **Night** (20:00–06:00 mission time) halves what eyes can see and grounds AI attack sorties; fighters
and AWACS still fly. The clock runs in real time from **12:00** when the mission starts.

**The AI remembers where it is hurt.** Every column killed raises that road's *threat* for the side that
lost it (halving every 3 hours). At threat 2 the AI tells its side, sends its convoys on that road with
an **air-defence escort** (Avenger / Vulcan or Strela / Shilka driving with the trucks) and prefers
another road when one exists; at threat 3 it puts a **CAP pair over the road**. Status shows each side
its most dangerous road. Measured offline, killing convoys still cuts the enemy's assaults by 43 %:
the AI makes hunting harder, not pointless.

**Convoys form up first (v0.76).** When a RED base needs supply, the convoy loads and forms up for **45–75
minutes** (random) before it leaves; the supply is already on the trucks, and the base it feeds counts it as on
its way. If its base falls meanwhile, the cargo is lost; if the destination falls, it unloads again.
`supply.convoyPrepMin` per side (BLUE leaves at once: `{0, 0}`).

## JTAC

Take a **CAS** mission and a JTAC team (an invisible, immortal light vehicle) moves up 4 km from the
battle on your side. It lases the nearest enemy vehicle with **code 1688** and an IR pointer for
night-vision goggles, follows it, and switches when it dies. **F10 → Missions → JTAC**: *Report target*
(type, MGRS, code, how many hostiles), *Mark with smoke* (red), *Next target*. The team packs up when
the mission ends.

## Helicopter logistics (CTLD)

The missions include **[VEAF CTLD](https://github.com/VEAF/CTLD) v2** (MIT, by Ciribob, Zip and
the VEAF team), started and configured by the engine. Every helicopter type CTLD knows can lift
(UH-1H, Mi-8, CH-47, Mi-24, ...): **F10 → CTLD**. What CTLD does now counts in the war:

| In CTLD | In the war |
| --- | --- |
| Every own base is a CTLD **pickup and logistic zone** (1.5 km round an airbase, 600 m round a town, and 300 m round the town's own **FARP pads**, v0.56) | Captured base: its zones change sides |
| **Request a crate** at a base — supply crates also straight from **F10 → Missions → Supply crate (10 SU)** (v0.37) | The base pays **10 SU per crate**; a dry base says no |
| **Large supply crates** (v0.80) — **25 SU** and **50 SU**, in the same F10 menu and CTLD's *Request Equipment > Supply*, for the **CH-47F, Mi-8 and C-130J** only | The base pays what the crate holds (25 / 50 SU); 50 kg per SU (1250 / 2500 kg). Smaller aircraft can neither order nor load one inside; a sling load is left to DCS physics |
| **Supply crate** unloaded (or para-dropped) within 3 km of an own base | **+10 SU** there (+25 / +50 for the large crates) (a town's FARP first, until it is full), completes LOGISTICS, builds towards a FARP. The message says where it went — e.g. *Supply crate delivered to Khashuri: FARP full (40/40), +10 SU to the base (85/120)* — and the F10 map and the base's shelves update at once (v0.63). A para-dropped crate counts where it **lands**, and stays on the ground for a minute (v0.74) |
| **Load troops** at a base | **1 platoon per 10 soldiers** from the base's own **troop pool** (v0.80): 10 platoons, one back every 72 min — empty to full in 12 h, like the carriers. The garrison stays; a captured base starts empty. (`ctld.baseTroops.enabled = false`: the old rule, out of the garrison, never the last one) |
| **Load troops** on a **carrier** (LHA, CVN; RED's Kuznetsov) (v0.78) | From the ship's own pool of **10 platoons**, refilled one at a time — empty to full in **12 h** ("the next is ready in 40 min"). The pickup zone rides the ship. The troops then count as platoons of the own base nearest the ship, so dropping them works as above |
| Troops unloaded at an own base | They join that garrison |
| Troops unloaded at an **enemy** base | **Air assault**: they attack it at once |
| Troops unloaded in the field | Still yours; killed there = lost; pick them up again with CTLD |
| Helicopter shot down with troops | Platoons lost. Leave the slot with troops on board: they walk home |
| **FOB** built within 5 km of an own town | The town is a **FARP** (destroyed FOB = FARP gone) |
| **AA system** set up within 3 km of an own base | Base digs in one level (max 3) |
| **Light vehicle** flown in whole (Chinook, Mi-8: BLUE Humvee / MG Humvee / TOW Humvee, RED UAZ-469 — BRDM-2, Tigr, APCs and tanks are too heavy and come in crates) and set down within 3 km of an **enemy** base | It joins the **air assault** on that base (with any troops landed there — one assault, not several) and fights where it stands |
| **Vehicle** unpacked (or flown in whole and set down) within 3 km of an own base | Joins the garrison as a platoon, at the strength its crates paid for (crates × 10 SU ÷ 60: an Abrams, 4 crates, = 0.67 platoon). After a minute it leaves the map — the base spawns it with the garrison from then on |
| **Howitzer / MLRS** unpacked at an own base | An artillery battery there (a destroyed one is rebuilt first; at most 2 extra per side) |
| **Ammo / fuel truck** unpacked at an own base | Its load becomes supply (crates × 10 SU) |
| **FARP kit** (Engineering, 3 t, **Chinook / Mi-8 only**, 30 SU) set down within 3 km of a friendly town | The town is a FARP at once; at an existing FARP it refills it completely |
| **Generator** (Engineering, heavy, Chinook / Mi-8, 20 SU) set down at an own base | +25 % supply storage there for 24 h |
| **Runway repair kit** (Engineering, heavy, Chinook / Mi-8, 20 SU) at a cratered own runway | The runway is open again at once |
| **Bridge kit** (Engineering) | See [More ground war](#more-ground-war) |

**Pickup zones on the map (v0.78).** While your side has a pilot up in a troop-carrying type (transport
helicopters, the C-130J), every pickup zone is drawn in cyan on the F10 map: own bases, their FARP pads and the
carriers (moving with the ship), each with what it can give — `PICKUP Kutaisi - troops: 3 to spare`,
`PICKUP LHA-1 Tarawa - troops: 7/10 (next in 40 min)`. F10 drawings cannot be shown to one aircraft only, so the
whole side sees them while such a pilot is up (`ctld.showPickupZones`).

Chinooks carry light vehicles only (Humvees / UAZ); the BRDM-2 and heavier come in crates. The
**UH-60L** mod is a CTLD lifter too. Vehicles unpacked out in the field stay real CTLD units where you put them. CTLD's own
JTAC (crates, drones, JTAC teams) is switched off — the [campaign JTAC](#jtac) does CAS. Troops come
from base garrisons and the carriers' pools only (no free troops at CTLD FOBs). Without CTLD in the mission
(`make_mission.py --no-ctld`) the engine's own simple **F10 → Missions → Cargo** menu comes back.

## AI supply helicopters

Both sides fly **supply helicopters** (UH-60A / Mi-8MT pairs, 10 SU) on short hops to the front —
towns too — from a base 15–120 km behind it, **in emergencies only**: a base that is cut off, or whose
road in is under attack (so interdiction still bites — but now the helicopters are worth hunting too). They are real aircraft, low and slow: **ESCORT** them (any aircraft, helicopters
included — the mission is on the board while they fly), or hunt the enemy's: once your side has
detected them (radar, AWACS, eyes) you get an **INTERCEPT** mission on them — any aircraft, attack
helicopters too. Enemy fixed-wing airlifts get an INTERCEPT (air-to-air) the same way. Shot down = the supply is
lost. On landing they set their crates down, wait a few minutes and fly home. At most 1 per side at once,
one run to the same base every 2 h, none in a storm.

## Armoury: weapons cost supply

**Since v0.37 every weapon type is always on the shelf** — 100 of each at every airbase (50 at a FARP, v0.44), whatever the
base's supply (`ext.armoury.tiers = false`); only a dry FARP has empty shelves. Guided and advanced weapons still
**cost supply when taken** (0.25 / 0.5 SU each). Servers that want the old supply tiers set `tiers = true`; then:

| Base supply | Weapons | Supply per weapon taken |
| --- | --- | --- |
| always | guns, rockets, unguided bombs, pods, tanks | free |
| from 20 % | + guided: IR missiles, laser / TV missiles and bombs (Hellfire, Maverick, GBU-12) | 0.25 SU |
| from 45 % | + advanced: radar missiles (AMRAAM, R-77), anti-radiation, GPS bombs, anti-ship, cruise | 0.5 SU |

Bases start the war at 50 % supply (at least 50 SU, v0.38), so everything is on the shelf until the enemy cuts the supply lines.

You are told the base's armoury when you spawn, with what is **low or out** (v0.59).

**Weapons stock pages (v0.59).** The counts are read live from the DCS warehouses, so they are exactly what the
re-arm menu offers:

* **F10 → Support → Weapons stock here** — the base you are at (airfield and its FARP pads together): supply, then
  every weapon family with its count, **LOW** (under a quarter of a full shelf) or **OUT**.
* **F10 → Support → Where is … → Air-to-air / Air-to-ground / Bombs / Rockets → family** — your side's bases that
  have it, nearest first, with count and distance.

```
WEAPONS STOCK - Kutaisi (supply 82 %)
Air-to-air: AIM-120 200 | AIM-7 400 | AIM-9 500 | R-27 / R-77 500 | R-73 / R-60 400
Air-to-ground: AGM-65 Maverick 600 | HARM / anti-radar 10 LOW | Hellfire 0 OUT | APKWS 200
Bombs: Laser / TV bombs 700 | GPS bombs (JDAM) 500 | Mk-80 series 600 | Cluster 400
Rockets: Hydra 70 400 | S-8 400
```

The families (AIM-120, Hellfire, Hydra 70 …) are listed in the catalogue (`weapons.families`).

The missions have **limited munitions**: the engine stocks every airbase's and FARP's shelf by its
supply, so **the re-arm menu only offers what the base has** ("NOT AVAILABLE" otherwise). Shelves are
topped up every 5 min (**100 of every weapon type** at every airbase and FARP from the start of the war, v0.36);
what pilots took since the last top-up is paid from the base's supply. When supply drops, the higher tier
comes off the shelf. Nobody is ever removed. Bombs, rockets, launchers, pods and tanks are always there.
The engine gets the weapon list from DCS itself (`Warehouse.getResourceMap`, 1537 types on a 2026 server)
and sorts each into a tier by its DCS category, then its name.

(`make_mission.py --armoury takeoff` builds the older variant instead: unlimited munitions, a warning when
you taxi with weapons the base cannot supply, and a recall at take-off.)

**Re-testing the armoury** (`make_mission.py --test` builds `DCC_Caucasus_ArmouryTest.miz`; the test mission keeps its own saves in `Saved Games\DCS\DCC_test`
and ignores the map rotation, so the real war is not touched):

1. Load `DCC_Caucasus_ArmouryTest.miz` on the server and join.
2. **F10 → Other → Armoury test → Report: what DCS gave us** — note *Names from*, *accepted* and the tier counts.
3. *All bases 10 % supply* → spawn anywhere on your side and open the re-arm menu: only bombs, rockets, tanks, pods.
4. *All bases 45 % supply* → re-open it: guided weapons appear (Mavericks, GBU-12, AIM-9, Hellfire / Vikhr).
5. *All bases 90 % supply* → AMRAAM / R-77, HARM, JDAM appear.
6. If a weapon sits in the wrong tier or is missing, *List the names* shows the DCS name to fix.

## Support on call and ranks

**F10 → Support** — put a mark on the F10 map (your coalition), then:

| Command | Rank | What happens |
| --- | --- | --- |
| Artillery on my map mark | Captain | Your nearest artillery battery within 35 km fires 6 rounds (10 SU from its base; every 10 min per side; v0.57: was 12) |
| CAS pair on my map mark | Major | An AI attack pair flies to the mark (20 SU, from the air pool; every 20 min per side) |
| AWACS picture | Colonel | The 5 nearest enemy aircraft your side's sensors hold, as bearing / range / altitude |
| Weapons stock here | anyone | Every weapon family on the base's shelves, with LOW / OUT (v0.59; was *Armoury at this base*) |
| Where is … | anyone | Your side's nearest bases holding a weapon family (v0.59) |
| Illumination on my map mark | anyone | 4 flares over the mark, one every 5 min (v0.57), from an own base within 30 km (2 SU; every 5 min per side) |

Ranks come from your score (Captain 100, Major 300, Lt Col 700, Colonel 1500). **Anyone** may spawn helicopters
at FARPs since v0.46 (`ext.ranks.farp`, was Lieutenant Colonel).

## More air war

* **Shoot and scoot** — point defence (Avenger, Tor) drives 1.5–4 km to a new spot after it has fired 3
  missiles; the SA-11 site does too (the Hawk is fixed). At most once every 30 minutes, always to dry land
  (v0.72: coastal sites drove into the sea), and a HARM only makes the site go dark, it no longer drives off
  (`ext.samScootOnHarm`). The enemy's fix on it goes stale by that distance, and the site respawns where it went.
* **AI aircrews** eject (70 %): CSAR for their side — rescued, the aircraft goes back into the AI pool —
  and **SNATCH** for the other. Enemy player pilots can be snatched too (they get a "captured").
* **Pop-up threats, SCUDs, HVA hunts and aces** — see the [Air war](#air-war) and [Ground war](#ground-war) tables.
* **Scaling** — the side with fewer players online takes up to 15 % fewer losses in battle and its AI flies
  more strike packages (5 % and +25 % per player of difference). Keeps PvE fair when players switch sides.

## More ground war

* **Engineers** — CTLD **Bridge kit** crates: 2 unpacked within 1.5 km of a destroyed bridge reopen the road
  at once (otherwise 6 h).
* **Minefields** — a CTLD minefield laid within 1.5 km of a road mines it for 24 h: the other side's columns
  on it move at half speed and lose 15 % once.
* **Veterancy** — platoons at a base that is held or taken gain experience: **veteran** (2) fights 10 %
  harder, **elite** (5) 20 %, and they spawn with better crews.
* **Industry** — 3 sites per side behind the lines (factory, power plant, refinery), always on the map,
  ruins while destroyed. See INDUSTRY.
* **Partisans** (Syria, Persian Gulf) — cells rise in towns held by the side that took them, away from the
  front: they sabotage supply and ambush columns. A garrison breaks them up now and then; COIN does it now.
* **Convoy ambushes** — an escorted convoy meets a second ambush further down the road, and a live,
  unescorted front convoy near players can be ambushed too (30 %).
* **Persistent wrecks** — destroyed vehicles stay as wrecks through restarts (3 days, at most the newest 100 per map, v0.57), and
  destroyed buildings stay destroyed (v0.81: at most 40 ruined spots, one per 150 m; what the start-up blasts knock
  down is not saved again, so the ruins no longer spread a little further at every restart).

## FARPs

**Since v0.44 every town a side holds is a FARP from the start of the war** (`world.farpAtStart`; an older
save gets them once). A town you capture has to be built up again — the **FARP** mission points you at towns
right behind the front:

* a **FARP kit** (Chinook or Mi-8: CTLD → Engineering, 3 t) set down within 3 km of the town, or
* **3 supply crates** from any lift helicopter, or a CTLD **FOB** next to it.

Fuel and ammo trucks arrive, it shows on everyone's map, and your side's helicopters can **spawn there**
(**10 of each type** per pad, dynamic spawn; **2 helipads per FARP**, so two helicopters can spawn at once;
**50 of each helicopter weapon** and **1000 t fuel**, v0.44). Since v0.45 a FARP's shelf has only helicopter
weapons — Hellfire K/L, APKWS, Hydra, Stinger, door guns (M240 / M134 / M60), Vikhr, Shturm / Ataka, HOT, Mistral,
S-5 / S-8 / S-13 and their launchers; jet weapons stay at the airbases (`world.farpWeaponMatch`). **A FARP holds its own stock** (40 SU) and uses it up in 48 hours of play (v0.64; was ~13 h);
below half a **FARPSUP** mission asks for crates (a FARP kit refills it completely). A **dry** FARP stays
yours but has no spawns and empty shelves until someone brings supply. A captured town loses its FARP —
FARP towns are captured like any other base. Behind the scenes each town has two invisible FARPs in the
mission (one per side) with empty stock; the engine stocks the right one.

**Where the pads stand (v0.74).** By default 1.5 km east (BLUE) or west (RED) of the town — which can be in the
town or a forest. Two minutes after mission start DCS rates every FARP spot (buildings within 250 m, slope, water,
roads) and looks for a clear, flat spot 1.5–4.5 km out on the same side; dcs.log says which are fine and suggests
better ones. A pilot can mark a spot himself: an **F10 marker with the text `FARP <town>`** within 6 km of the town
(a script cannot see trees — you can). Both go to `Saved Games\DCS\DCC\farp_sites_<Map>.json`; copy that file
to `theaters/farp_sites/` in the repository and rebuild the missions, and the pads are built there. The pads
cannot move while a mission runs.

## Combined Arms, QRA, engineers and server load

**Combined Arms (needs the CA module).** Every mission has, per side, **2 Tactical Commander, 2 JTAC and
2 Observer** slots. The campaign's own ground forces are spawned **player-drivable**: platoons in garrisons
and on the move, supply convoys, artillery batteries and front skirmish groups (SAM, EWR and JTAC teams
stay AI). Driving a platoon changes the live fight; the war model still decides where that platoon belongs,
but a platoon a player is driving stays spawned wherever he takes it. A player sitting in a vehicle counts as a
player for the live radius and is never removed by the slot guard.

**Ground missions (v0.28).** A player in a vehicle gets **F10 → Missions** with ground missions only, within
60 km (about 32 nm) of the vehicle, nearest first:

| Mission | Target | Done when |
| --- | --- | --- |
| **ASSAULT** | your side's attack on an enemy base | the base is captured |
| **HOLD** | your base under attack | the attack is repulsed |
| **GCONVOY** | your supply convoy on the road | it arrives |

Credit (mission points in the pilot record, same as a flown mission) goes to everyone on the mission who was
**within 5 km of the target for 5 minutes** in total; the team bonus applies too. Kills made from the vehicle count
as ground kills. Pilots never see these missions, and ground players never see air missions.

**Fire support for ground players (v0.29).** A player in a vehicle gets his own **F10 → Support** menu:

| Item | Aimed at |
| --- | --- |
| Artillery on the nearest enemy in sight | the closest enemy vehicle within 6 km that the crew has line of sight to |
| Artillery on my objective | the base or convoy of the ground mission he has taken |
| Smoke screen ahead (v0.30) | a smoke curtain 500 m in front of the vehicle, 400 m wide, for 3 min |
| Artillery on my map mark | an F10 map mark (as for pilots) |
| CAS pair on my map mark | as for pilots |
| Illumination on my map mark | as for pilots (night) |

It is the same artillery the pilots call: a battery of your side within 35 km fires 6 rounds for 10 SU from its
base, one fire mission per side every 10 min. Tank crews need **no rank** for their own fire missions (pilots
need Captain), and a target closer than **300 m** is refused (*danger close*).

**Smoke screen** — 5 smoke rounds from a battery within 35 km land across the vehicle's heading 20 s after the
call and hide the crossing for 3 min. It costs only **2 SU** and has its **own 5 min reload per player**, so it
never blocks the side's fire missions.

**AI smoke** — the AI does it too: when the lead vehicles of a live attack (players nearby) are within **2 km** of
the base, a battery of the attacking side lays the same curtain halfway between them and the base (2 SU), again
every 10 min while the attack lasts. From the air you see an assault coming — and the smoke makes it harder to
pick out targets for CAS.

**Defender smoke (v0.32)** — a live garrison screens itself with its own smoke grenades (free, no battery) when an
enemy attack's lead vehicles are within **2 km**, or an enemy aircraft **attacks** within **6 km** and below
**2500 m** — it fired in the last minute, or it is diving at the base (sinking faster than 15 m/s, heading within
~45° of it). Aircraft just passing over do not set it off (v0.33). A curtain 300 m out from the base, toward the
threat, at most every 10 min per base.

**Quick reaction alert.** When a new **INTERCEPT** opens (an enemy strike package, assault helicopters, an
airlift or a landing has been detected), every pilot of that side who is **on the ground** in an A2A-capable
aircraft, has no mission and is within 150 km gets:

```
QRA - SCRAMBLE! RED strike package inbound to Kutaisi.
Intercept heading 045 (true), 62 nm.
Airborne within 5 min: the INTERCEPT is yours, +10 QRA bonus when it is done.
```

Take off within **5 minutes** and the INTERCEPT is taken for you; shoot the package down and every pilot who
scrambled in time gets **+10 points** (pilot record field `qra`). Helicopters are never scrambled.

**Engineer repair kit.** CTLD → Engineering → **Repair kit** (any lift helicopter, 1 t, 20 SU at the base it is
loaded). Set it down (or unpack it) within **3 km of a friendly base** and it repairs one thing **at once**,
in this order: a destroyed **strike building** (fuel store / supply building) → the **air defence**
(suppressed or destroyed SAM) → a destroyed **early-warning radar**. With nothing broken the kit stays on
the ground for later. Without it the base repairs itself slowly (a building every 3 h, SAM 4–8 h, EWR 6 h,
each for supply).

**Fire control (v0.56, against desync).** Every shell two AI groups trade is sent to every client, and many AI
battles in the live bubble swamped the network. Campaign ground groups (platoons, convoys, artillery, skirmishes,
ambushes) now **hold fire unless a player is within 15 km**; those battles are fought on the dice like any battle
far from players. Within 15 km everything is real, as before. Air defence always shoots. `ext5.fireControl`.

**Less network load (v0.57).**
- **Idle AI off:** standing campaign groups (garrisons, artillery, FARP crews, skirmishes) with no player within
  **50 km** keep their place but DCS stops running their AI; it switches back on when a player comes closer.
  Moving groups, SAM sites and radars keep their AI.
- **Columns and supply convoys** are only real DCS units within **20 km** of a player (until 25 km, so they don't
  flicker), or while a player has taken a mission on them. Further out they drive on the model's clock: **they still
  arrive and resupply their bases on time** — they just cannot be seen or shot there.
- **Smaller live bubble:** units spawn within **25 km** of a player (was 40), at most **60 platoons** (was 120).
- Persistent wrecks: the newest **100** per map (was 300). Night flares: one every **5 min** (was 2). AI and
  defender smoke: at most every **20 min** (was 10). Fire missions: **6 rounds** (was 12).

**Performance guard.** Every minute the engine counts the ground units in DCS. From **300** it shrinks the
war in the field (level 1, scale 0.7), from **450** further (level 2, scale 0.45) (v0.81.1: was 550 / 800;
v0.57: 700 / 1000):

| | normal | level 1 | level 2 |
| --- | --- | --- | --- |
| live radius | 25 km | 20 km | 20 km |
| live platoons | 60 | 42 | 27 |
| front skirmishes | 8 | 5 | 3 |
| pop-up threats | 3 | 2 | 1 |

Everyone sees *"Server busy …"*; it steps back only once the count is 15 % below the level (no flicker),
and *"Server load back to normal"* is shown. The war model itself never changes — only how much of it is
real DCS units.

## Bogey dope, debriefs and harbour mines

**Bogey dope (v0.34).** F10 → Support → **Bogey dope** (every aircraft): the nearest enemy aircraft your side has
seen in the last minute — by radar, AWACS or eyes, the same fog-of-war picture as the map — within 100 nm:

```
BOGEY DOPE: BRAA 090 / 20 nm / 20000 ft, HOT - MiG-29S (12 s old)
```

Aspect: HOT (coming at you), FLANKING, BEAM, DRAG. No rank needed (the full *AWACS picture* still needs Colonel).

**Sortie debrief (v0.34).** Land at a friendly base, FARP or your carrier and you get:

```
DEBRIEF - 42 min
Kills: 2 air, 3 ground
CAS defend Senaki: COMPLETE - the battle went our way
Points: +56 (total 412) - PROMOTED: Captain -> Major!
```

Covers everything from take-off: kills by kind, every mission you were on that finished (complete or failed, and
what it did to the war), points and promotions. Helicopter field landings (CTLD, CSAR) don't end the sortie.

**Harbour mines (v0.34).** Every 6 h each side may send a **minelayer** against an enemy port on a shipping lane
(40 %; the port that hurts most — a supply ship inbound, else the emptiest).

**Minelayer ships (v0.35).** The mines are laid by a real ship sailing the lane into the harbour at 16 kn —
BLUE: **Castle class**, RED: **Vasily Bykov** (project 22160, from the free *Currenthill* asset mod; a server
without the mod falls back to the core **Molniya** corvette). Coastal radar picks it up a third of the way in (or any
enemy pilot within 20 km); from then it is on the defender's map (*MINELAYER > port*) and board: **MINELAYER** —
sink it (any A2G aircraft or attack helicopter). Sunk = no mines. If it gets to 85 % of the lane it lays them and
heads home. A mined port gets an orange **MINES** circle on the map,
**no supply ship sails for it**, and a ship already on its way **strikes a mine** on the approach (sunk, cargo
lost). The port's side gets a **MINESWEEP** mission (any helicopter): fly **below 150 m within 3 km** of the
harbour for **5 min** in total — several helicopters sweep faster. Unswept mines clear by themselves after 24 h.

## Carriers and the naval war

Every map has carrier groups for both sides:

**Dynamic spawn on carriers (v0.37, v0.56):** every carrier has its own warehouse with dynamic spawn — unlimited
aircraft (every type its deck takes), munitions and fuel — so players pick the deck in the dynamic spawn list like
any airbase (the fixed deck slots stay).

| Map | BLUE | RED |
| --- | --- | --- |
| Caucasus | Stennis off Poti, Tarawa off Batumi | Kuznetsov off Novorossiysk |
| Syria | Stennis west of Haifa / Beirut, Tarawa off Haifa | Kuznetsov off Tartus |
| Persian Gulf | Stennis in the Gulf of Oman, Tarawa off Fujairah | Kuznetsov west of Kish |
| Germany | Stennis in the German Bight | Kuznetsov in Mecklenburg Bay |

| Ship | TACAN / ICLS | Client slots |
| --- | --- | --- |
| **CVN-74 Stennis** (+3 escorts) | 74X STN / 4 | 2× F/A-18C, 2× F-14B, F-14B(U), F-14A |
| **LHA-1 Tarawa** (+ frigate) | 75X TAR / 5 | 2× AV-8B, UH-1H, AH-64D, Gazelle |
| **Admiral Kuznetsov** (+3 escorts) | — | 4× Su-33, Ka-50 III |

Ships sail back and forth on their leg (40–80 km, shorter in narrow seas). **Carrier air wing:** an AI
CAP over each carrier (Hornets / Su-33s) and a BLUE **S-3B recovery tanker on TACAN 76X**, both following
the ship. Once found by radar or eyes, the enemy gets **ANTISHIP** missions and its AI strikes the group now
and then (RED Su-34s with Kh-31A, BLUE Hornets with 4 Harpoons). **Sunk = gone for the rest of the war**,
with its air wing, even after a restart.

**Amphibious assaults.** About every 2 h (players on), the Tarawa or Kuznetsov sends 2 marine platoons by
helicopter to the weakest enemy coastal town within 70 km (4 platoons or fewer; 12 h between landings).
Own side: **AMPHIB** escort; enemy: **INTERCEPT** the landing helicopters. Ashore it is a normal battle.

**Shipping lanes.** Each map has 5–8 lanes from open sea to a port. Every 3 h a side sends a supply ship
(40 SU) to its lowest port (10 kn, 2–4 h). Enemy: **SHIPSTRIKE** (and AI strikes); owner: **SHIPESCORT**.
Sunk = the cargo is lost.

## Fog of war and intel

You only see the enemy your side has found. Every side keeps a **contact table** in the save;
the F10 map and the mission board read that table, never the true positions.

| How a contact is made | What it gives |
| --- | --- |
| **Radar** — your early-warning sites and AWACS | Enemy aircraft above the radar horizon (see above) |
| **Eyes** — a player aircraft within 6 km of enemy ground units or 10 km of aircraft, with terrain not in the way | Column positions, garrison vehicle counts, SAM sites with a precise fix |
| **AI sensors** — your SAM radars, AI fighters and ground platoons report what they detect | Enemy aircraft and ground units near them |
| **ELINT** — any of your aircraft above 800 m within 110 km of an enemy SAM radar that is switched on | The site's position with an error circle: ±6 km at first, narrowing with every observation down to 300 m. Keep listening to sharpen it |
| **Recon mission** | The whole base: garrison size and SAM status, plus every column on its roads. Valid 6 h |
| **Troops in contact** — every base sees enemy columns within 8 km on its roads and anything attacking it | BAI targets on columns about to hit you |
| **Front estimate** — always on | Enemy bases on the front show *est. light / medium / heavy* |

**Age.** A contact is *fresh* for 30 minutes (solid, can be tasked), then *stale* (faded, "last
seen 1.5 h ago", not tasked), and forgotten after 3 hours. Enemy aircraft stay on the map for
2 minutes after the last sighting. Columns are drawn **where they were seen**, not where they are.

**Missions follow intel.** BAI is only offered on columns your side has seen in the last 30 minutes,
and SEAD only on SAM sites you know — so recon and ELINT come first. With nobody flying, the board
shows about 0.3 BAI and no SEAD (versus 3 and 2 with full knowledge); fly a recon or a SEAD
patrol to find targets. STRIKE, CAS, CAP, RECON, CSAR and logistics are against fixed or own
positions and stay offered.

**SAM radars (EMCON).** A SAM site keeps its radar off until enemy aircraft come within 60 km,
then switches to alarm state red — that is when ELINT can hear it. Fire an anti-radiation missile
(HARM, Kh-58, Kh-25MP …) at it and it goes dark for 1–2 minutes: it survives, but it cannot shoot
or be heard. Kill the radar while it is lit, or use the window to get close.

**F10 view:** the missions force DCS's *Fog of war* view — your own units, plus enemy units only while
a friendly unit can see them. The campaign's own intel layer (above) adds the last-known positions.

**What is not fogged:** who owns each base (circles and names are public), the front line, and
the AI commanders' own plans — the AI still plans with full knowledge, fog applies to players.
Spectators see only the front line and who owns each base.

---

## How it works (the concepts)

| Concept | What it means |
| --- | --- |
| **Node** | A place that can be owned: an airbase, a town or a **depot**. Depots produce new forces and supply, and can only be attacked once nothing else of that side is within reach. Caucasus depots: Batumi and Kutaisi (BLUE), Sochi-Adler, Beslan and Krasnodar-Center (RED). |
| **Edge** | A road between two nodes. All ground movement follows edges. |
| **Platoon** | The unit of force: one DCS group of 3–5 vehicles with a role (armour, mechanised, SHORAD) and a health from 0 to 1. |
| **Tick** | One war step = 5 minutes of mission time. Each tick: depots produce, columns and cargo move, battles resolve, supply is used, each side plans. |
| **Supply (SU)** | One number per node for fuel, ammunition and spares. Every platoon uses a little each tick; an attack costs supply at the node it starts from. |
| **Out of supply** | A node at 0 supply defends without its bonus and its platoons lose strength every tick (~12 h to collapse). A pocket no convoy can reach simply runs dry. |
| **Convoy** | Trucks carrying supply one road at a time toward the front. Near players they are real trucks — destroy them and the cargo never arrives. |
| **Airlift** | A transport aircraft (C-130 / Il-76) carrying supply between friendly airbases. Always a real aircraft, so it can be intercepted anywhere. Keeps cut-off airbases alive. |
| **Main effort** | Each side picks one enemy node to break, piles platoons and supply next to it, then attacks with everything it staged. |
| **Live bubble** | Nodes within 25 km of any player are *live* (v0.57: was 40): their garrisons, columns and convoys are spawned as real DCS groups, and DCS does the fighting. Everywhere else the war runs on dice. |
| **Read-back** | Every 30 s the engine polls spawned groups. Dead vehicles lower a platoon's health or a convoy's cargo; positions become progress along the road. |
| **Warehouse** | Each airbase's DCS warehouse holds the owner's player aircraft (dynamic spawn, 20 of each type) and 100 of every weapon. Players take aircraft out and bring them back; lost ones are replaced one an hour, paid for in supply — only at a supplied base. |
| **Mission board** | Player missions generated from the live war for each side. Each points at something real in the save; its effect happens in the model itself. |
| **SAM site** | Airbases and depots have an air-defence site (BLUE Hawk, RED SA-11), spawned when a player is within 80 km. Up → suppressed (radar dead) → destroyed. Captured sites are destroyed; the new owner builds its own. |
| **Structures** | Fuel tanks and warehouses at depots (6) and airbases (4) — strike targets that cut output and supply when destroyed. |
| **Air pool** | Each side's AI fighters and attack aircraft as numbers; sorties draw from it, losses are permanent, depots buy replacements. |
| **Contact** | Something one side has detected: key, kind, where, how (visual / sensor / ELINT / recon), how precise, when. Saved; ages from fresh to stale to forgotten. |
| **EWR / AWACS** | Each side's radars as model state: EWR sites per node (up / destroyed), the AWACS pool and whether one is on station. |
| **Sea crossing** | A link between landmasses (ferries, landing craft). Moves on it run on dice only. |
| **Rotation file** | `DCC\rotation.json`: which map the campaign is on, and the next one after a win. Read by the server hook. |
| **Threat** | Per side, per road: how much that side has lost there recently. Drives AI escorts, re-routing and CAP. |
| **FARP** | A town with helicopter spawn, rearm and refuel: every held town at the start, later built by players (3 crates, FARP kit, FOB). |
| **public.json / feed.jsonl** | Public status and the event feed for the web map and Discord (written by the mission, read by `server/dcc_companion.py`). |
| **Territory** | The ground each base holds: its Voronoi cell (closer to it than to any other base). Cells fill the whole area spanned by the bases (no gaps between far-apart bases) and stop 75 km beyond the outermost ones. A side's territory is the union of its cells; the front is where BLUE and RED cells meet. |
| **Theater pack** | A data file per map (`theaters/*.lua`): nodes with lat/lon, roads, start owners. No map is named in engine code. |
| **Era catalog** | A data file per era (`catalogs/*.lua`) mapping roles to DCS unit types per side, plus convoy trucks, transports and player aircraft. |

The key design idea: **spawned units are a view of the saved numbers.** Any unit on the map
can be rebuilt from the save file, so a restart, a crash or a map change loses nothing.

```
theaters/  catalogs/             Saved Games\DCS\DCC\<Map>_war.json
     \        /                              ^
  war model (dcc_war + supply + ops + missions + intel + radar) <-- save/load
           ^      |
   read-back      | spawn / despawn, warehouses, F10 drawing
           |      v
  DCS bridge (dcc_dcs + _supply + _ops + _intel + _radar)  <-->  DCS world + players
           ^
  hooks/DCC_rotation_hook.lua  <-- DCC\rotation.json -->  loads the next map
```

**Does it matter if I kill a convoy?** Yes, measured: in 8 paired offline wars, destroying the
convoys feeding BLUE's main effort cut the platoons BLUE could send into assaults by 31 % and its
captures from 55 to 46 over one war day; 7 of 8 wars were hit (`tools/interdiction.lua`). Every
mission type has a test that checks its effect lands in the save (`tests/test_ops.lua`).

---

## Server setup (step by step)

### 1. Allow the campaign to save

DCS blocks file access from missions by default. On the **server** machine, edit
`<DCS install>\Scripts\MissionScripting.lua` and comment out the two lines for `io` and `lfs`:

```lua
do
	sanitizeModule('os')
	--sanitizeModule('io')
	--sanitizeModule('lfs')
	_G['require'] = nil
	_G['loadlib'] = nil
	_G['package'] = nil
end
```

DCS updates overwrite this file — re-apply it after every update (DCSServerBot can do it for you).
Without it the campaign still runs but forgets everything on restart; `dcs.log` says
`persistence OFF` when that happens.

### 2. The mission

Use the generated **`dist/DCC_<map>.miz`** (Caucasus, Syria, PersianGulf, GermanyCW). Each contains:

| What | Details |
| --- | --- |
| Coalitions | CJTF Blue vs CJTF Red (either side can use any unit type) |
| Airbase ownership | As in the theater pack (BLUE Georgia, RED north / Abkhazia / South Ossetia) |
| **Dynamic spawn** on all 23 campaign airbases | In multiplayer, players pick any aircraft their side's base holds (20 of each type). The engine removes the enemy's types and stocks the owner's at mission start and after every capture. |
| **Fixed client slots** | **Exactly one per aircraft type and side** (C-130J included, v0.39): on the side's HQ first, then the other depots, then the other airbases. Plus the carrier slots. These also work in single player. Everything else is dynamic spawn, 20 of each type. |
| **Kneeboard** | 3–4 pages for every aircraft (`tools/kneeboard.py`): airbase tower frequencies, ship TACAN / ICLS, tankers; the campaign map at the start; a quick reference (menus, mission types, how bases fall, armoury, night and weather) |
| **DTC cartridges** | F-16C and F/A-18C (from the templates in `dtc/`, made in the Mission Editor): radio presets, displays, threat tables; the Hornet gets every airbase and town as a named steerpoint. Default in every fixed slot of the type; dynamic-spawn pilots pick it in the DTC screen |
| **Datalinks** | Fixed slots get the Mission Editor's datalink blocks (`tools/datalinks.json`: Link 16 F/A-18C, F-16C, F-15E; SADL A-10C II; IDM AH-64D) and unique Link 16 STNs |
| AI templates | Late-activated groups per side and role — fighter, attack, SEAD, anti-ship (BLUE Hornets with Harpoons, RED Su-34), AWACS, tanker, drone, air-mobile helicopters, carrier CAP and (BLUE) S-3B recovery tanker — with loadouts from the catalog. The engine copies them for AI sorties; change a template's loadout in the Mission Editor if you like. |
| One trigger | MISSION START → DO SCRIPT `ctld.dontInitialize = true` → DO SCRIPT FILE `CTLD.lua` → DO SCRIPT FILE `dcc_bundle.lua` (the engine, which sets up and starts CTLD) |
| Options | F10 map view **Fog of war**, civil traffic off |

**Player aircraft** — every flyable type in DCS, any era, by who flew it (edit `catalogs/modern.lua` →
`aircraft`):

| Side | Planes | Helicopters |
| --- | --- | --- |
| BLUE | F/A-18C, F-16C, F-15E, F-15C, F-14B, F-14B(U), F-14A (3 versions), F-4E, A-10C II, A-10C, A-10A, AV-8B, M-2000C, Mirage F1EE/CE/BE, F-5E (2), **F-104G** (v0.79: 6 fixed slots, no dynamic spawn yet), AJS37, F-100D, F-86F (2), C-101 (2), MB-339 (2), Hawk, C-130J, Christen Eagle, P-51D (2), TF-51D, P-47D (3), Spitfire IX (2), Mosquito, F4U Corsair, **A-4E-C (mod)**; *allied eastern types (v0.36):* MiG-29A/S/G, MiG-29 Fulcrum, JF-17, Su-27, MiG-21bis, Su-25, L-39ZA/C | AH-64D, UH-1H, OH-58D, CH-47F, Gazelle M/L/Mistral/Minigun, **UH-60L (mod)**; *allied:* Mi-24P, Mi-8MTV2 |
| RED | Su-27, Su-33, MiG-29S/A/G, MiG-29 Fulcrum, J-11A, JF-17, Su-25T, Su-25, MiG-21bis, MiG-19P, MiG-15bis (2), L-39ZA/C, Yak-52, Bf-109K-4, Fw-190 A-8/D-9, I-16, La-7 | Ka-50 III, Ka-50, Mi-24P, Mi-8MTV2 |

Every own airbase always has **at least 2 of every own type** (v0.38, `supply.airMinStock`, free) — also a freshly
captured base and types added after a war started.

**One fixed client slot per type and side** (v0.39) — HQ first, then the other depots, then the other airbases — and
**20 of each type in dynamic spawn** at every own airbase. Fixed slots take at most a quarter of any airbase's parking (`fixedSlotShare`), each on the smallest stand
the type fits (the big stands stay free for the C-130J and other transports), so dynamic spawn always has
free stands — before v0.37 they filled Kutaisi, Batumi and Beslan and only one aircraft could spawn there.

Eastern types flown by allied air forces (MiG-29: Germany, Poland, Slovakia, Bulgaria; JF-17: Pakistan; MiG-21:
Croatia, Romania; Su-27: Ukraine; Su-25: Georgia, Bulgaria; L-39, Mi-24, Mi-8: many) are on **both** sides' lists: a BLUE base
stocks them for BLUE too.

You can only fly modules you own. The **A-4E-C** and **UH-60L** are community mods: the server and every
player need them installed — or build the missions with `make_mission.py --no-mods`.

**Rebuilding the mission** (after changing the catalog, theater or scripts):

```bash
pip install lupa git+https://github.com/pydcs/dcs.git
python tools/build_bundle.py      # -> dist/dcc_bundle.lua
python tools/make_mission.py      # -> dist/DCC_Caucasus.miz
for m in Syria PersianGulf GermanyCW; do python tools/make_mission.py --theater $m --out dist/DCC_$m.miz; done
python tools/make_mission.py --test   # -> dist/DCC_Caucasus_ArmouryTest.miz
# options: --no-ctld, --no-mods, --armoury takeoff
```

The generator reads the same theater pack and catalog as the engine, so they never disagree.

> **Making the mission by hand instead?** Use CJTF Blue / CJTF Red, add player slots, and one
> MISSION START → DO SCRIPT FILE trigger pointing at `dist/dcc_bundle.lua`. DO SCRIPT FILE copies
> the file into the `.miz`, so re-select it and re-save after every rebuild.

### 3. Development mode (optional)

To edit scripts without regenerating the mission each time:

1. Copy `src/`, `theaters/` and `catalogs/` into `Saved Games\DCS\Scripts\DCC\`.
2. In the mission, point the MISSION START trigger at `src/dcc_loader.lua` instead of the bundle.
3. Edit files in `Saved Games\DCS\Scripts\DCC\` and restart the mission.

### 4. Run it

Start the server. The first start creates a new war; every later start continues it (a phase 1
save is upgraded automatically: supply and aircraft stock are added). Players get an F10 radio
menu **Campaign → Campaign status** with node counts, the main effort, their side's supply,
convoys and airlifts, any bases out of supply, and the latest captures and kills. **Campaign → Where can I spawn?**
(v0.47) lists your bases, HQ first, with how many types and aircraft are in stock, which types are low and which are
out; **Where can I spawn a helicopter?** lists the open FARPs.

Save files live in `Saved Games\DCS\DCC\`:

| File | Purpose |
| --- | --- |
| `Caucasus_war.json` | The live save, written every 5 minutes and at mission end |
| `Caucasus_war_bak0..23.json` | Rotating backups; a corrupt main save falls back to the newest one |
| `Caucasus_war_final_<tick>.json` | A finished war, archived before a new one starts |
| `pilots.json` | Pilot records for every theater — never reset by a new war |
| `rotation.json` | Which map the campaign is on (written by the mission, read by the rotation hook) |
| `selfcheck.txt` | The last start-up self-check (v0.47) |
| `admins.txt` | Optional: UCIDs allowed to use the admin commands, one per line (you create it, v0.47) |

To **reset a war**, type `-dcc freshwar yes` from a Game Master slot (see below), or stop the server and delete
`Caucasus_war.json` and the backups.

### Self-check and admin commands (v0.47)

**Self-check.** 30 s after the mission starts the engine checks what beta tests kept tripping over and writes one
OK/WARN line each to `dcs.log` (search for `self-check`) and to `DCC\selfcheck.txt`: saving, airbases found, the
HQs' aircraft stock, FARP pads and their stock, the weapon shelves, GPS, the AI templates, CTLD and the server hook.
Warnings are also shown on screen for a minute. A correctly set-up server shows 0 warnings.

**Performance log (v0.81).** Every war tick (5 min) `dcs.log` gets one `DCC perf:` line: players, groups and units
(all and DCC's own), known contacts per side, open missions, F10 marks (and how many were sent, kept or removed since
the last line), saved wrecks and ruins, buildings destroyed and DCS base captures since the start. Set it against
the `FPSmon` lines when the server slows down. The F10 map is no longer redrawn in full: a mark that would be drawn
again unchanged stays, so only new, changed and gone marks reach the clients (`perf.stableMarks`).

**Admin commands.** Take a **Game Master** slot (every mission has one per side) and type in chat:

| Command | Does |
| --- | --- |
| `-dcc help` | Lists the commands |
| `-dcc status` | Map, war day, nodes per side, players in aircraft |
| `-dcc check` | Runs the self-check again and shows it |
| `-dcc save` | Saves the war now |
| `-dcc restock` | Refills aircraft, FARPs and weapon shelves now |
| `-dcc restart` | Saves, then reloads the mission after 15 s (the war carries on) |
| `-dcc freshwar yes` | Archives the war (`<Map>_war_final_<tick>.json`) and reloads the mission with a new war; pilot records are kept |

The server hook (`hooks/DCC_rotation_hook.lua`, copy it to `Scripts\Hooks`) runs the command in the mission and
answers only you; nobody else sees the line. The server host may use them too. To limit them to named players, put
their DCS UCIDs in `Saved Games\DCS\DCC\admins.txt`, one per line. (The v0.40 fresh-war switch is gone.)

### 5. When a war ends

The engine announces the winner and the next map, sets **user flag 9900** to 1 and writes
`DCC\rotation.json`. The rotation hook loads the next map two minutes later — see
[Map rotation](#map-rotation).

### 6. First flight test — what to check

The offline tests use a fake DCS API, so some things can only be confirmed on a real server. Every such
check is in **[docs/dcs-testplan.md](docs/dcs-testplan.md)** (in Danish), split into server tests (files,
`dcs.log`, restarts, rotation) and pilot tests (anything a player can check in multiplayer). Each test has
steps, the expected result, a status and room for feedback. Its *Røgtest* section is the short set to run
after every new version.

---

## What players see

- **Territory and front line** — each side's ground is shaded in its colour and the front is a continuous
  yellow line between them, pockets and enclaves included. Every base owns the ground closer to it than
  to any other base (its *Voronoi cell*). The cells fill the whole area spanned by the bases — no gaps where
  bases are far apart — and stop 75 km beyond the outermost bases so territory does not run out over the sea; the
  front is wherever a BLUE cell meets a RED cell. Redrawn when a base changes hands. The idea comes from
  [rurounijones/frontline](https://github.com/rurounijones/frontline) (C#, AGPL); this is an independent
  Lua implementation that runs inside the mission (`src/dcc_territory.lua`).
- **Nodes** — circles in the owner's colour (depots larger, dashed outline) with the name for everyone. The owner also sees `platoons | SU`, and `NO SUPPLY` when a base has run dry.
- **Base status** (v0.76) — the owner sees a **ring** around every base with a problem and a line saying what:
  **red** when it cannot do its job (`RWY CLOSED 2 h 40 min`, `NO SUPPLY`, `UNDER ATTACK`), **amber** when it is
  weakened (`LOW SUPPLY` below 25 %, `FARP DRY`, `SAM DOWN` / `SAM SUPPRESSED`, `EWR DOWN`). No ring = all well
  (`baseStatus.showOk = true` draws green rings there too). Both sides see the orange `RUNWAY CLOSED` label.
- **Enemy contacts** (fog of war) — SAM threat rings (with an ELINT error circle when the fix is rough), columns where they were seen, garrisons seen at bases, recon reports, *est. light/medium/heavy* on enemy front bases, enemy aircraft seen in the last 2 minutes. Faded = stale. Refreshed every minute. F10 → status also lists how many fresh contacts your side holds.
- **Own assaults** — arrows from staging node to target; **own airlifts** — a line origin → destination. Only your side sees them.
- **Messages** — captures, repulsed attacks and destroyed convoys/airlifts for everyone; your side's main effort, assaults, airlifts and out-of-supply warnings for your side.
- **Airbases** — DCS auto-capture is off; the airbase coalition follows the war, and so do the aircraft you can spawn there. Spawning at a base your side does not own removes you with a message.
- **Ground battles and convoys** — within 25 km of a player everything is spawned (convoys within 20 km, fighting within 15 km): what you destroy is gone from the war.

---

## Tuning

Every number is in `src/dcc_config.lua` with a comment. The ones that matter most:

| Setting | Default | Effect |
| --- | --- | --- |
| `tickSeconds` | 300 | Length of one war step |
| `depotProductionEveryTicks` | 3 | One new platoon per depot every 15 min (before territory bonus) |
| `productionPerNode` | 0.08 | +8 % production (platoons and supply) per node gained since the start, −8 % per node lost |
| `supply.depotPerTick` | 6 | SU a depot produces per tick |
| `supply.upkeepPerPlatoon` | 0.05 | SU each platoon uses per tick |
| `supply.assaultCostPerPlatoon` | 2 | SU an attack costs per platoon |
| `supply.outOfSupplyAttrition` | 0.005 | Health lost per tick at 0 supply (~12 h to collapse) |
| `supply.convoyCapacity` | 30 | SU per convoy |
| `supply.convoyPrepMin` | BLUE 0–0, RED 45–75 | Minutes a convoy loads and forms up before it leaves (random in the range) (v0.76) |
| `baseStatus` | on; amber below 25 % supply | Status rings and lines on the F10 map for own bases (`showOk` for green rings too) (v0.76) |
| `supply.maxAirlifts` | 2 | Transports in the air per side |
| `supply.airRestockTicks` / `airRestockCost` | 12 / 5 | One lost aircraft replaced per hour per base, for 5 SU |
| `liveRadiusKm` | 25 | How close a player must be for units to spawn (v0.57: was 40) |
| `maxLivePlatoons` | 60 | Hard cap on spawned platoons (~250 vehicles; v0.57: was 120) — lower it if the server struggles |
| `ext5.fireControl.idleKm` / `convoyKm` | 50 km, 20 km | Idle AI off with no player this close; columns and convoys spawned only this close (v0.57) |
| `slots.removeDelaySec` | 3 s | A player who may not fly an aircraft is sent to spectators this long after spawning, never inside DCS's birth event (v0.68) |
| `slots.sweepSec` / `removeCheckSec` / `groundEjectKm` | 30 s, 5 s, 6 km | Players DCS has in an aircraft but the campaign missed get their menus within this; a player sent to spectators still in the aircraft after this loses it; no CSAR for an ejection on the ground this close to an own base (v0.58) |
| `battleLossRate` | 0.15 | How fast dice battles bleed; higher = faster wars |
| `warClockDays` | 7 | A war ends after this many days of server time; most ground gained wins. 0 = no clock |
| `warClockDaysNoSave` | 1 | The same on a server that cannot save (hosted without file access) |
| `air.*`, `ground.*` | | Package and assault rates, tanker/drone pools, IADS cue range, credit on landing, cooldown; artillery, fortification, morale, bridge and skirmish settings |
| `victoryMinSorties` | 3 | Sorties for the winner needed for the victory bonus (or one completed mission) |
| `world.*` | | Weather effects, night hours, fog, AI threat levels, FARP size, AI anti-ship rate |
| `jtac.laserCode` | 1688 | JTAC laser code |
| `defenderBonus` | town 1.3, airbase 1.5, depot 2.0 | How hard each node class is to take (only while supplied) |
| `ext4.ca.playerCanDrive` | true | Combined Arms players may drive campaign platoons, convoys, artillery, skirmishes |
| `ext4.qra` | 5 min, 150 km | Scramble window and range for QRA |
| `ext4.ground` | 60 km, 5 km, 5 min | Ground missions: board range, presence distance and time for credit |
| `ext4.ground.artyKm` / `dangerCloseM` / `artyRank` | 6 km, 300 m, none | Fire support for ground players |
| `ext.armoury.tiers` | false | false: every weapon always on the shelf (v0.37); true: tiers follow base supply |
| `stock.lowShare` / `whereMax` | 0.25, 6 | Weapons stock pages: LOW below this share of a full shelf; bases listed by *Where is …* (v0.59) |
| `supply.startSU` | 50 | Every base starts the war with at least this much supply (depots 150) (v0.38) |
| `supply.airMinStock` | 2 | Never fewer of any own type at an own airbase (v0.38) |
| `world.farpPads` | 2 | Helipads per FARP (must match `FARP_PADS` in make_mission.py) (v0.38) |
| `world.farpSurvey` | buildings 250 m, slope 6 m, rings 1.5–4.5 km (then all round to 8 km, v0.81.1) | FARP site survey at mission start and `FARP <town>` markers; output `farp_sites_<Map>.json` (v0.74) |
| `ctld.dropKeepSec` / `dropWatchSec` | 60 s / 180 s | A parachuted crate stays on the ground this long after delivery / is watched this long for its touchdown (v0.74) |
| `world.farpHelos` / `farpWeapons` / `farpFuel` | 10, 50, 1000 | Per FARP pad: helicopters of each own type, each weapon on the shelf, fuel in tons (fuel is baked into the mission) (v0.44). The AH-64D's **FCR** radar is on the FARP shelves too (v0.78; `world.farpWeaponMatch`) |
| `ctld.bigSupplyCrates` / `bigCrateTypes` | 25 SU 1250 kg, 50 SU 2500 kg; CH-47F, Mi-8, C-130J | Large supply crates and who may carry them (v0.80) |
| `ctld.baseTroops` | pool 10, refill 12 h | Troop pool at every own base for helicopters / the Hercules (v0.80) |
| `ground.artillerySides` / `ext3.scud.enabled` | off / off | AI artillery per side, RED SCUDs (v0.80: both off) |
| `missions.overwatch` | 4 km; planes 12 km 20 min, helicopters 3 km 15 min; 2 h, +15 % | OVERWATCH waypoint, time on station, effect (v0.80) |
| `ctld.shipTroops` | pool 10, refill 12 h, carriers | Troop platoons on each carrier for helicopters / the Hercules, refilled one at a time (v0.78) |
| `ctld.showPickupZones` | true | Pickup zones on the F10 map while the side has a troop-lift pilot up (v0.78) |
| `world.farpWeaponMatch` | Hellfire, APKWS, Hydra, Stinger, door guns, Russian / French helicopter weapons | Parts of DCS weapon names a FARP stocks; everything else only at airbases (v0.45) |
| `world.farpAtStart` | true | Every held town starts as a stocked FARP (v0.44) |
| `ext.runwayLb` / `ground.bridgeLb` | 6000 lb, 2000 lb | Bombs (by weight, `ext.bombLb`) within 60 m of a runway's centre line / 40 m of a bridge that close the runway or bring the bridge down (v0.54) |
| `ext5.fireControl.fireKm` | 15 km | AI ground groups only open fire (and battles are only fought by DCS) this close to a player (v0.56) |
| `world.missionWind` | per map, 2–7 m/s | The missions' winds at ground / 2000 / 8000 m, from the map's prevailing direction (make_mission.py, v0.56); only with dynamic weather off |
| `air.extraCap` | BLUE 0, RED 1 | Extra AI CAPs per side over the front-line base nearest the enemy players (v0.66) |
| `air.sectorCap` / `sectorCapKm` | BLUE 0, RED 2; 40 km | AI CAPs per side over other sectors of the front, at least this far from every other CAP of that side (v0.67) |
| `air.sweep` | pairs BLUE 0, RED 1; 20 min pause; 40 min; 80 km | Fighter sweeps per side at once, pause after one ends, how long it lasts, how far behind the enemy front it goes / engages (v0.76) |
| `world.dynamicWeather` | on, 4 versions, 2–4 systems | DCS dynamic weather in the missions; `highChance` per map, `campaignTarget` where the campaign weather heads (v0.60); `variants` weather versions per map, one per daily restart (v0.61) |
| `world.fogMode` / `fogThin` | "off"; 4 km, 150 m | Campaign fog: off, thin (visibility never below / layer never thicker) or full (v0.72: fog cost players frames) |
| `ext.samScootShots` / `samMoveCooldown` / `samScootOnHarm` | 3, 1800 s, false | Shoot and scoot: missiles fired before a site moves, seconds between moves, whether a HARM makes it move (v0.72) |
| `ext.samPdShare` | BLUE 1, RED 0.34 | Share of SAM sites with point defence (Tor / Avenger), picked evenly over the map (v0.72) |
| `world.dynamicWeather.pressureScale` / `turbulence` | 0.3; high 0–6, low 5–18 | Strength of the pressure systems (wind grows with it; v0.70 halved it, v0.73 lowered it to 0.3 — players found the wind too strong) and ground gusts under a high / a low |
| `world.dynamicWeather.windLimit` | ground 4.6 m/s, 2000 m 10.8 m/s | v0.73: 40 % lower (were 7.7 / 18). v0.71: a minute after start the wind is measured at every airbase and logged ("DCC: wind max …"); a weather version over a limit is skipped by the daily restart from then on (`Saved Games\DCS\DCC\windy.txt` — delete it to give them another chance). Needs the server hook |
| `ext5.airAssault` | 3 defenders, 60 km, 60 m, 45 min | AIRASSAULT targets (weakest enemy bases within reach) and the gunship escort's height, stand-off and time (v0.49) |
| `public.pilots` / `sorties` / `sortiesPerPilot` | 100, 20, 5 | public.json for the web map: pilots listed, latest sorties, sorties kept per pilot (v0.51) |
| `srs.*` | 238 / 239 / 240 AM, 15 min | SRS voice: AWACS, Command and airfield-information frequencies, voices, how often airfield information plays (v0.50) |
| `admin.*` | 30 s, 60 s, 15 s | Self-check delay and time on screen; delay before an admin reload; "Where can I spawn?" list sizes (v0.47) |
| `aiSkill` | "High" | Skill of every AI unit the engine (or CTLD) spawns and, through `make_mission.py`, of the mission's own AI (ships, templates). v0.69: Veteran (was "Excellent", Ace — too hard for new players) |
| `rookie.graceSorties` | 10 | A pilot's first sorties: dying does not ground him or cost points (v0.69) |
| `missions.difficulty` | SAM 25 km, ground 8 km, 3 threats | [E]/[M]/[H] on the board and known threats in the briefing (v0.77) |
| `air.retaliation` | RED on, threshold 6, half-life 3 h | Grudge against the base raiders fly from; strike package there at threshold (v0.77) |
| `air.damagedAi` | below 60 %, unseen 15 km, credit 15 min | Damaged AI aircraft out of sight removed; kill to the player who hit it (v0.77) |
| `ground.armourVsAirPct` | 40 | Tanks / IFVs / APCs engage aircraft within this % of their range; 100 = off (v0.77) |
| `aiEcm` | "never" | AI aircraft jamming (ECM pods): never / lock / detected / always; nil = DCS default (v0.42) |
| `runwayClearM` | 60 | Ground units and their waypoints stay this far off runways, taxiways and aprons (v0.37) |
| `fixedSlotShare` (catalog) | 0.25 | Fixed client slots use at most this share of an airbase's parking; the rest is for dynamic spawn (v0.37) |
| `fixedSlotSkip` (catalog) | La-7 | Types with no fixed slot, dynamic spawn only (v0.52: the La-7's fixed slot gave a radio error in the Mission Editor) |
| `fixedSlotCount` (catalog) | F-104G 6 | Types with more than one fixed slot, one per base (v0.79: the F-104G has no dynamic spawn yet) |
| `ext4.ground.smoke*` | 2 SU, 500 m, 5 rounds, 3 min, 5 min reload | Smoke screen ahead |
| `ext4.aiSmoke` | on, 2 km, 10 min | AI attacks lay smoke near the base |
| `ext4.aiSmoke.defend*`, `airKm`, `airMaxAltM` | on, 2 km, 6 km, 2500 m, 10 min, 300 m | Garrisons screen themselves |
| `ext4.aiSmoke.shotSec` / `diveMps` | 60 s, 15 m/s | What counts as an attacking aircraft |
| `ext4.mines` | 6 h, 40 %, 24 h, 5 min, 150 m, 3 km | Harbour mines and sweeping |
| `ext4.mines.layerShips` / `layerSpeedKmh` / `detectAt` / `spotKm` | Castle / Bykov → Molniya, 30 km/h, 30 %, 20 km | Minelayer ships |
| `ext4.bogey` | 60 s, 100 nm | Bogey dope: contact age and range |
| `ext4.repair` | 1 t, 20 SU, 3 km | Engineer repair kit |
| `ext4.perf.levels` | 300 → 0.7, 450 → 0.45 (v0.81.1) | Performance guard: ground units and scale per level |
| `perf.stableMarks` | true | v0.81: unchanged F10 marks stay on the map instead of being removed and sent again |
| `perf.logEveryTicks` | 1 | v0.81: a `DCC perf:` line in dcs.log every N war ticks (0: off) |
| `missions.difficulty.cacheS` | 60 s | v0.81: a mission's [E]/[M]/[H] tag is reused this long (and until the next tick) |
| `ext.wrecks.sceneryMax` / `sceneryMergeM` | 40, 150 m | v0.81: ruined-building spots kept, and how close two count as one |

Phase 3 settings are in `ops` (SAM repair times and costs, structures, AI air pools, air
cover, ambush chance, CSAR timeout, crate size) and `missions` (board size per type, CAP time,
recon and escort distances).

Phase 4 settings are in `intel`: `enabled` (set false for a god's-eye board and map),
contact aging (`staleTicks`, `expireTicks`), visual ranges, ELINT range, height and error
(`elintKm`, `elintMinAglM`, `elintBaseErrM`, `elintMinErrM`, `elintShrink`), SAM wake distance,
dark time after an anti-radiation missile, troops-in-contact distance and redraw interval.

Player aircraft stock per base is `aircraftStock` in the catalog (20 of each type at every airbase, v0.36).
Per-map balance lives in the theater pack: `balance = { blue = 1.0, red = 1.0 }` multiplies each
side's production.

### Balance status (phase 2)

Measured with the offline simulator, no players online:

- **The code is side-neutral.** With the start map mirrored, the Georgia side still won, so any bias comes from geography; red's depots were moved to Beslan and Sochi-Adler to even the start.
- **Wars stay alive.** In 14 wars of 42 days each, the front changed hands 500–800 times per war and swung both ways; starvation is about 8 % of losses, mostly freshly captured towns.
- **AI-only wars rarely end on their own** — hence the 7-day war clock. With supply, the two commanders are evenly matched, so none of the 14 finished. Players decide wars — every convoy, airlift and garrison you kill shifts the balance.

---

## Testing offline

Nothing here needs DCS to test. The engine is plain Lua 5.1 (the version DCS uses) and runs
under Python via `lupa` — 17 suites, 1003 checks in v0.42:

```bash
pip install lupa matplotlib

python tools/run_lua.py tests/test_war.lua          # war model, supply, war clock
python tools/run_lua.py tests/test_ops.lua          # every mission type and every war rule, gradual weather
python tools/run_lua.py tests/test_dcs_bridge.lua   # bridge, convoys, airlifts, warehouses
python tools/run_lua.py tests/test_dcs_ops.lua      # flying missions against a fake DCS, local missions, flying together, F10 paging, dry land
python tools/run_lua.py tests/test_dcs_intel.lua    # fog of war: each map shows only what that side detected
python tools/run_lua.py tests/test_dcs_radar.lua    # EWR, AWACS (datalink on), HVAA, recon photos
python tools/run_lua.py tests/test_theaters.lua     # all four maps: connected, depots, war runs, territory and front
python tools/run_lua.py tests/test_dcs_airground.lua # packages, tankers, drones, IADS, cooldown, artillery, skirmishes, forts, bridges, supply helicopters
python tools/run_lua.py tests/test_dcs_world.lua    # weather and fog animation, night, AI escorts and CAP, FARPs, JTAC, carrier, public files
python tests/test_companion.py                      # web map and Discord feed (with a fake Discord)
python tools/run_lua.py tests/test_rotation.lua     # a win (conquest or clock) loads the next map unattended, bonus and report
python tools/run_lua.py tests/test_ext.lua          # armoury, runways, SAM moves, crews, support, mines, veterancy, industry, partisans, scaling, wrecks
python tools/run_lua.py tests/test_armoury.lua      # warehouse armoury: names from DCS, tiers, shelves, test menu
python tools/run_lua.py tests/test_ctld.lua         # the real CTLD.lua: zones, crates, troops, FOB, AA, vehicles, FARP kit and resupply, bridge kits, minefields
python tools/run_lua.py tests/test_ext2.lua         # HVA hunts and escort, packages, aces, artillery duels, ambushes, POW, medevac, heavy lift, CSAR search parties
python tools/run_lua.py tests/test_ext3.lua         # amphibious landings, shipping, carrier air wing, SCUDs, pop-up threats, night illumination
python tools/run_lua.py tests/test_ext4.lua         # Combined Arms and ground missions, QRA scramble, engineer repair kit, performance guard

python tools/run_lua.py tools/sim.lua 4320 2026 docs/sim_history.json   # simulate 15 days
DCC_THEATER=Syria python tools/run_lua.py tools/sim.lua 4320               # ...on another map
python tools/plot_war.py docs/sim_history.json docs/sim_war.png         # plot it
python tools/run_lua.py tools/interdiction.lua 8                         # convoy-kill experiment
```

`tests/dcs_mock.lua` fakes the parts of the DCS scripting API the bridge uses (spawning, groups,
aircraft, airbases and warehouses, F10 drawing, timers, files, player births, line of sight,
AI detections, alarm states, weapon shots). It catches wiring
bugs; it does not replace a real test flight — those checks are in [docs/dcs-testplan.md](docs/dcs-testplan.md).

---

## Project layout

```
src/
  dcc_config.lua      every tunable number
  dcc_util.lua        lat/lon geometry, seeded RNG, helpers
  dcc_json.lua        JSON encode/decode for saves
  dcc_war.lua         the war model (pure Lua, no DCS calls)
  dcc_supply.lua      supply economy: upkeep, convoys, airlifts, aircraft stock
  dcc_ops.lua         SAM sites, structures, AI air pools, intel, carried troops, downed pilots
  dcc_missions.lua    mission board: generate, take, judge, credit
  dcc_pilots.lua      persistent pilot records, score and rank
  dcc_intel.lua       contacts per side: aging, troops in contact, front estimates, SAM knowledge
  dcc_radar.lua       EWR sites, AWACS pool, EWR and HVAA missions, recon photos
  dcc_world.lua       weather, night, road threat (AI adaptation), FARPs, ships, ANTISHIP and FARP missions
  dcc_air.lua         tankers, drones, strike packages and helicopter assaults, INTERCEPT and TANKER missions
  dcc_ground.lua      artillery, fortifications, bridges and closed roads, morale and surrender
  dcc_ext.lua         armoury, runways, crews, support, engineers, mines, veterancy, industry, partisans, scaling, wrecks
  dcc_ext2.lua        HVA, strike packages, artillery duels, prisoners and wounded, heavy lift, CSAR capture
  dcc_ext3.lua        amphibious assaults, shipping lanes, SCUDs, pop-up threats
  dcc_ext4.lua        engineer repairs, ground missions (ASSAULT, HOLD, GCONVOY)
  dcc_ext5.lua        air assault missions (AIRASSAULT) (v0.49)
  dcc_front.lua       front crossings on contested roads (kept for the AI and tests)
  dcc_territory.lua   territory and front line from Voronoi cells (drawn on F10 and the web map)
  dcc_persist.lua     save / load / backups (the only file access)
  dcc_dcs.lua         DCS bridge: live bubble, spawning, read-back, F10 drawing, menus
  dcc_dcs_supply.lua  DCS bridge: convoys, airlifts, warehouses, slot guard
  dcc_dcs_ops.lua     DCS bridge: menus, briefings, detection, SAMs, statics, AI air, CSAR, cargo
  dcc_dcs_intel.lua   DCS bridge: eyes, AI sensors, ELINT, SAM EMCON/HARM, the per-side intel map layer
  dcc_dcs_radar.lua   DCS bridge: EWR units, AWACS orbits, radar-horizon air picture, photo reports
  dcc_dcs_world.lua   DCS bridge: night, fog, convoy escorts, road CAP, FARP stock and crews, ships
  dcc_dcs_jtac.lua    DCS bridge: JTAC teams, laser and IR pointer, smoke, menu
  dcc_dcs_public.lua  DCS bridge: public.json and feed.jsonl for the companion
  dcc_dcs_air.lua     DCS bridge: tankers, drones, packages, IADS cueing, point defence, forward CAP, credit, cooldown
  dcc_dcs_ground.lua  DCS bridge: artillery fire, front skirmishes, bunkers, bridge discovery
  dcc_dcs_ctld.lua    DCS bridge: CTLD set-up, base zones, crate costs, troops, FOBs and AA into the war
  dcc_dcs_ext_air.lua DCS bridge: armoury, runway bombs, shoot and scoot, AI crews, prisoners, Support menu, ranks, wrecks
  dcc_dcs_ext_ground.lua DCS bridge: bridge kits, minefields, industry sites, partisan cells
  dcc_dcs_armoury.lua DCS bridge: warehouse armoury (weapon names, tiers, shelves) and F10 > Armoury test
  dcc_dcs_admin.lua   DCS bridge: start-up self-check, Where can I spawn?, admin chat commands (v0.47)
  dcc_dcs_srs.lua     DCS bridge: SRS voice queue - bogey dope, command news, airfield information (v0.50)
  dcc_dcs_stats.lua   DCS bridge: sortie history and pilot stats for the web map's pilot pages (v0.51)
  dcc_dcs_slots.lua   DCS bridge: player slots - dynamic spawns, multicrew, spectators instead of destroy (v0.58)
  dcc_dcs_stock.lua   DCS bridge: weapons stock pages - Weapons stock here, Where is ... (v0.59)
  dcc_dcs_ext2.lua    DCS bridge: HVA hunts and escort, packages, aces, shell impacts, ambushes, pick-ups, heavy crates, search parties
  dcc_dcs_ext3.lua    DCS bridge: landings, cargo ships, carrier air wing, SCUD launchers, pop-ups, night illumination
  dcc_dcs_ext4.lua    DCS bridge: Combined Arms and ground players (missions, fire support), QRA scramble, repair kit, performance guard
  dcc_dcs_ext5.lua    DCS bridge: AI gunship escort for air assault missions (v0.49)
  dcc_main.lua        start-up and the 30 s / 5 min loops
  dcc_loader.lua      development loader
theaters/*.lua          Caucasus (hand-made), Syria, Persian Gulf, Cold War Germany (generated);
                        each with its ships (naval) and sea lanes (shipping)
hooks/DCC_rotation_hook.lua   server hook: loads the next map after a win
vendor/ctld/            CTLD.lua (VEAF CTLD v2, built by tools/build_ctld.py), beacon sounds, credits
server/                 dcc_companion.py (web map + Discord), example config, start_companion.bat
catalogs/modern.lua     Ground roles, convoys, transports, player aircraft (all eras), capabilities,
                        AI air loadouts, SAM sites, strike buildings, ambush teams, pop-ups, SCUDs
dist/                   dcc_bundle.lua (the engine), DCC_<map>.miz (the four missions) and the armoury test mission
dtc/                    DTC templates (F-16C, F/A-18C) exported from the Mission Editor
tests/                  model tests, bridge tests, DCS API mock
tools/                  Lua runner, simulator, plotter, interdiction test, bundle + mission builders,
                        theater generator (make_theater.py) and its scenarios (tools/scenarios/),
                        kneeboard.py (+ fonts/), mod_types.py (A-4E-C, UH-60L), datalinks.json
```

---

## Roadmap

| Phase | Scope | Done when |
| --- | --- | --- |
| 1 — Core loop ✓ | Theater pack, nodes and owners, AI assaults, capture, front line, save/load | The front moves on its own overnight and survives a restart |
| 2 — Supply economy ✓ | Supply per node, real convoys and airlifts, warehouses with dynamic spawn, supply-gated commander, generated mission | Killing a convoy visibly delays the assault it was feeding |
| 3 — Player missions ✓ | Mission boards for RED and BLUE: CAS, BAI, strike, SEAD/DEAD, CAP, escort, convoy escort, recon, CSAR, helicopter logistics and air assault; AI air; persistent pilots | Every mission type writes its effect to the save |
| 4 — Fog of war and intel ✓ | Contact table with aging, eyes / AI sensors / ELINT / recon / troops in contact, SAM EMCON and HARM shutdown, intel-gated BAI and SEAD, per-side intel map layer (own ELINT instead of the Hound library — no extra dependency) | Each side's map shows only what it has detected |
| **5 — Rotation and all maps ✓ (this)** | Rotation hook and rotation file, Syria / Persian Gulf / Cold War Germany packs from a generator, sea crossings, EWR sites, AWACS, HVAA and EWR missions, recon photos | A win on Caucasus loads the next map unattended |

**After phase 5 ✓:** war clock (7 days, ground gained wins), victory bonus and war report, squadrons,
web map and Discord feed, weather and night, AI that adapts to interdiction, JTAC, player-built FARPs,
carrier operations in the Gulf, VEAF CTLD as the helicopter logistics layer, AI supply helicopters,
armoury, runway strikes, shoot and scoot, prisoners, support on call, engineers, minefields, veterancy,
industry, partisans, player-count scaling, rank unlocks, persistent wrecks; FARP kit and FARP resupply,
local missions for helicopters and slow aircraft, flying together, HVA hunts, strike packages, aces,
artillery duels, POW and MEDEVAC, heavy lift, CSAR search parties, carriers on every map with air wings,
amphibious assaults, shipping lanes, SCUD hunts, pop-up threats, gradual weather, night illumination,
kneeboard pages, DTC cartridges, datalink set-up, all aircraft of every era (and two mods).

**Ideas, not started:** a save code through the F10 map (persistence on servers without file access),
daily orders, squadron home bases, end-of-flight summary, flight-lead meeting point, rank unlocks for
weapons, cruise missile raids, electronic warfare, fuel shortages, civilian evacuation, fog for the AI
commanders too.

## Changelog

Every version, newest first, with what was added, changed and fixed: [CHANGELOG.md](CHANGELOG.md).

## License

MIT — see [LICENSE](LICENSE).
