# Changelog

Every change to Danica Dynamic Campaign, newest first. The version is `version` in
`src/dcc_config.lua`; it is also printed in `dcs.log` and in the start-up message.
Each entry: **Added** (new), **Changed** (works differently), **Fixed** (was broken).

---

## 0.81.1 — 2026-12-29

**Changed**
- **Performance guard from 300 ground units** (was 550): above 300 the live war shrinks (level 1, scale 0.7),
  above 450 further (level 2, scale 0.45, was 800). Players are told "Server busy …". Config `ext4.perf.levels`.
- **FARP survey looks further** (team: FARPs outside the towns, on level ground). When a town has no clear, flat
  spot on a side's own side, the survey now searches all round it out to 8 km (RED's side of a coastal town is the
  sea), at least 1.2 km from the other side's FARP, and last for a nearly clear spot (at most 5 buildings, 9 m
  slope). Config `world.farpSurvey.wideRingsKm`, `minApartKm`, `relaxBuildings`, `relaxSlopeM`.

**Fixed**
- **Syria FARPs moved out of towns and off slopes** where the 29 Dec survey found a spot: Daraa, Homs and Quneitra
  (RED), Tyre (BLUE) and Zahle (both) - `theaters/farp_sites/farp_sites_Syria.json`. The rest (Irbid, Sidon,
  Tartus, Tyre RED, Homs BLUE) get theirs from the wider survey on the next run.

---

## 0.81.0 — 2026-12-29

Lag on Syria, 29 Dec: the server fell from 58 to 8-15 fps over two hours, with stalls of 0.5-3 s from the start.

**Added**
- **`DCC perf:` line in dcs.log** every war tick: players, groups and units (all / DCC's), contacts per side, open
  missions, F10 marks (sent / kept / removed), wrecks and ruins, buildings destroyed and DCS base captures since
  the start. To set against FPSmon next time. Config `perf.logEveryTicks`.

**Changed**
- **The F10 map is no longer redrawn in full.** The war layer (~300 marks every 5 min) and the intel layer (two marks
  per known contact every 60 s, growing all evening) were removed and sent again to every client each time. A mark
  that would be drawn again unchanged now stays on the map; only new, changed and gone marks are sent (offline:
  0 of 307 sent on an unchanged redraw). Config `perf.stableMarks` (`false`: the old way).
- **Mission difficulty tags are worked out once per side and mission per war tick.** Every player's menu is rebuilt
  on each tick, take, join and rescue, and each [E]/[M]/[H] used to scan all known contacts again (80-90 % of the
  menu rebuild offline). Config `missions.difficulty.cacheS`.

**Fixed**
- **FARP pads flipped sides by DCS's own base capture** (99 times at Quneitra and Irbid in one evening, each one a
  capture event for every script and hook on the server). DCS auto-capture is now off on every `DCC_FARP_` pad,
  and a pad DCS flipped anyway is put back to its side.
- **Ruins spread at every restart.** The blasts that put destroyed buildings back at start knocked down more
  buildings (1666 at this start), and those were saved again, pushing the vehicle wrecks out of the list. Start-up
  damage is no longer saved, ruins within 150 m count as one, and at most 40 are kept; old saves are thinned on load.
  Config `ext.wrecks.sceneryMax`, `sceneryMergeM`, `restoreQuietS`.

---

## 0.80.0 — 2026-12-23

**Added**
- **OVERWATCH missions** (team: overwatch for planes and helicopters, with a designated waypoint at each base).
  Every own base offers one; bases under attack and on the front are listed first (8 on the board). Each base has
  one fixed overwatch waypoint, 4 km from it toward the nearest enemy base, shown as `OW <base>` on the owner's F10
  map. On station: planes within 12 km for 20 min, helicopters within 3 km for 15 min (told when on and off
  station). Done: the base is watched for 2 h - its defenders fight 15 % better and it has air cover
  (`OW <base> - watched`). Config `missions.overwatch`.

- **Large supply crates** (team: 25 and 50 SU crates the larger aircraft can carry): in the F10 supply menu and
  CTLD's *Request Equipment > Supply*, for the CH-47F, Mi-8 and C-130J only. The base pays what the crate holds;
  50 kg per SU like the 10 SU crate (1250 / 2500 kg). Smaller aircraft can neither order nor load one inside
  (a sling load is left to DCS physics). Config `ctld.bigSupplyCrates`, `ctld.bigCrateTypes`.

**Changed**
- **Troop pools at every base** (team: the carriers' replenish rule at all bases): troops loaded at a base come
  from its own pool of 10 platoons, one back every 72 min (empty to full in 12 h), instead of out of the garrison.
  The garrison stays; a captured base starts empty. The pickup labels on the F10 map show the pool
  ("PICKUP Kutaisi - troops: 7/10 (next in 40 min)"). Config `ctld.baseTroops` (`enabled = false`: the old rule).

**Fixed**
- The supply-crate menu wrapper from v0.58 dropped every argument but the aircraft, so a crate-size choice never
  reached the crate code.
- **The .miz files of v0.80's first build held the 0.79 engine**: the mission builder failed quietly (Pillow
  missing after a workspace reset). Rebuilt; the engine version inside each .miz is now checked before release.

**Removed**
- **SCUDs and AI artillery** (team: hard to defend against, too much interruption). No SCUD launchers, no
  artillery batteries on either side: no SCUD impacts, no shelling of bases, no battle support, no ARTY or SCUD
  missions. Launchers, batteries and their map contacts in a running save are removed at the next start. This also
  ends *Support > Artillery*; an artillery crate's load becomes supply. Config `ext3.scud.enabled`,
  `ground.artillerySides` (per side) bring them back.
- DCS test plan: new P-215, P-314, P-713, P-714 (all in the Røgtest list); P-304 SPRUNGET OVER, P-1005 RETEST.

## 0.79.0 — 2026-12-09

**Fixed**
- **The F-104G could not be flown** (team: not on BLUE's list, not in dynamic spawn). The type name `F-104G` was
  right (team's test mission), but the early-access module has no dynamic spawn yet, so DCS leaves it off that list
  whatever the warehouse says. It now gets **6 fixed client slots**, one per BLUE airfield (HQ and depots first),
  set up with the values the Mission Editor writes for it (fuel 2709 kg, two radios with its UHF presets, 127.5 MHz).
  New catalog setting `fixedSlotCount` (several fixed slots for one type; past the apron share if needed, since such
  a type cannot use the free apron anyway).
- DCS test plan: P-115 to RETEST.

## 0.78.0 — 2026-12-09

**Added**
- **F-104G for BLUE** (Aerges, early access 9 Dec 2026): in BLUE's aircraft list with A2A and A2G missions. Dynamic
  spawn only, so DCS sets up its slot, radios and pylons itself. pydcs does not know the type yet; it is declared in
  `tools/mod_types.py` (`NEW_TYPES`, always included, unlike mods). Type name `F-104G`.
- **Troops on the carriers** (team: pick up troops from the LHA and CVN): every carrier (LHA-1, CVN-74; RED's
  Kuznetsov) holds 10 platoons for helicopters and the Hercules, refilled one at a time - empty to full in 12 h.
  A CTLD troop zone rides the ship. The troops count as platoons of the own base nearest the ship, so dropping
  them reinforces or assaults as usual. A sunk ship loses its zone. Config `ctld.shipTroops`.
- **Pickup zones on the F10 map**: while a side has a pilot up in a troop-carrying type (CTLD troopsEnabled:
  transport helicopters, the C-130J), its pickup zones are drawn in cyan - bases, FARP pads and the carriers (moving
  with the ship) - with how many platoons each can give. Redrawn only on change. Config `ctld.showPickupZones`,
  colour `colours.pickup`.

**Changed**
- **FCR on the FARP shelves**: the AH-64D's fire control radar (rearm screen, MMA) is stocked like the helicopter
  weapons. dcs.log says at start which FCR item this DCS has ("armoury: FCR (AH-64D radar) on FARP shelves: …").
- DCS test plan: new P-115, P-710, P-711, P-712 (all in the Røgtest list).

## 0.77.0 — 2026-12-06

**Added**
- **Mission difficulty** (new pilots lost a lot): every mission on the board carries [E], [M] or [H], from what the
  side knows: HARD = a known SAM site within 25 km; MEDIUM = over enemy ground or known vehicles / MANPADS / artillery
  within 8 km; EASY = neither. The briefing says why and lists up to 3 known threats with distance and direction;
  helicopters get a gun-range warning, rookies on a HARD mission are pointed to EASY ones. Config `missions.difficulty`.
- **RED retaliation**: ground losses a player inflicts give RED a grudge against the base he flew from (halves every
  3 h). At the threshold RED's next strike package goes there within 10 min - the FARP, the runway (closed 4 h) or the
  stores - and BLUE gets an INTEL warning. Config `air.retaliation` (RED on, BLUE off).
- **Base status at spawn**: "BASE STATUS - Senaki: LOW SUPPLY, SAM DOWN" when you spawn, and *Campaign status* lists
  every own base with problems. (The kneeboard is baked into the .miz and cannot change while the mission runs.)

**Changed**
- **Tanks, IFVs and APCs hold fire on aircraft until closer** (helicopters were lost mostly to armour): DCS option
  AC_ENGAGEMENT_RANGE_RESTRICTION at 40 % of their range; AAA and SAMs unchanged (`ground.armourVsAirPct`, 100 = off).
  Skipped with a log line if the DCS build lacks the option.

**Fixed**
- **Damaged AI aircraft** below 60 % health with no player within 15 km are removed - a damaged AI turning home is
  where DCS crashed on 15 Nov. The player who hit it within 15 min gets the kill. Config `air.damagedAi`.
- DCS test plan: new P-213, P-214, P-313, P-416, P-417 (all in the Røgtest list).

## 0.76.0 — 2026-12-06

**Added**
- **Base status on the F10 map** (players: show each base's status). The owner sees a ring around every base with
  a problem and a line saying what: red = it cannot do its job (`RWY CLOSED 2 h 40 min`, `NO SUPPLY`,
  `UNDER ATTACK`), amber = weakened (`LOW SUPPLY` below 25 % of its cap, `FARP DRY`, `SAM DOWN` / `SAM SUPPRESSED`,
  `EWR DOWN`). No ring means all well; `baseStatus.showOk = true` adds green rings. Config `baseStatus`.
- **RED fighter sweeps** (players: RED air only defends). A RED pair pushes across the front toward the BLUE
  aircraft nearest it (players or AI, up to 80 km behind BLUE's front-line bases), engages anything in the air within
  80 km on the way in, patrols there and goes home after 40 min; the next one 20 min later. No sweep into an empty
  sky. Config `air.sweep` (`pairs` per side, BLUE 0). AI sorties can now carry tasks from their first waypoint on.

**Changed**
- **RED convoys form up before they leave** (players: RED convoys were on the road far too fast). A planned convoy
  now loads for 45–75 minutes (random) first. The supply is on the trucks at once and counts as on its way, so the
  AI does not send a second one for the same need; if its base falls meanwhile, the cargo is lost. Waiting convoys
  are kept in `state.convoyQueue`, survive restarts and are invisible to intel until they leave.
  `supply.convoyPrepMin` per side (BLUE `{0, 0}`).
- DCS test plan: new P-212, P-312, P-415 (all in the Røgtest list).

## 0.75.0 — 2026-11-30

**Added**
- **Closed runways are shown** (team: which bases are closed?). A cratered airfield gets an orange
  **RUNWAY CLOSED - opens in 3 h 55 min** label on the F10 map for both sides, within 30 s of closing (gone again
  when it opens or a repair kit fixes it). *Campaign status* lists "Runways closed (helicopters only)" for your own
  bases and "Enemy runways closed" for the other side's. The web map's base popup says RUNWAY CLOSED
  (`runwayClosed` in public.json). Colour: `colours.closed`.
- DCS test plan: new P-211 (in the Røgtest list).

## 0.74.0 — 2026-11-30

**Added**
- **FARP site survey** (players: FARPs in the middle of a town or a forest, no room to manoeuvre). The pads were
  placed blind, 1.5 km east / west of each town. Now, 2 minutes after mission start, DCS rates every FARP spot
  (buildings within 250 m, slope, water, roads) and looks for a clear, flat spot within 1.5–4.5 km on the same side
  of the town. dcs.log: "DCC: FARP site <town> <side>: now 6 building(s) … -> suggest <lat>, <lon>".
- **Mark a FARP spot by hand:** an F10 marker with the text `FARP <town>` (within 6 km of it) marks the spot for your
  side's pads there. A script cannot see trees, a pilot can; a marked spot beats the survey's.
- Both go to `Saved Games\DCS\DCC\farp_sites_<Map>.json`. Copy it to `theaters/farp_sites/` and rebuild:
  `make_mission.py` puts the pads there. The pads cannot move while a mission runs. Config `world.farpSurvey`.

**Fixed**
- **Parachuted cargo vanished at once** (C-130 drop at Khashuri, 24 Nov). Each crate counted the moment it left the
  ramp and was deleted, so the parachutes disappeared in mid-air; two crates had no position yet and were "lost".
  A crate released in flight is now watched until it touches down, delivered where it lands (within 3 km of an own
  base), and stays on the ground for a minute (`ctld.dropKeepSec`; `dropWatchSec` 180 s). Counted once, however
  CTLD reports the landing.
- **The wind release (0.73.0) never reached main:** its PR was merged into the 0.72 branch after that had gone in.
  It is part of this release.
- DCS test plan: new P-709 (FARP site survey); P-701 to RETEST.

## 0.73.0 — 2026-11-18

**Changed**
- **Wind limits 40 % lower** (players: still too windy): `world.dynamicWeather.windLimit` ground 4.6 m/s (was 7.7),
  2000 m 10.8 m/s (was 18). The 17 Nov evening (6.2 / 11.7 m/s at Kutaisi) now counts as too windy, so the daily
  restart skips that weather version. Needs the server hook.
- **Calmer wind in every weather version**: the dynamic weather's pressure systems are weaker
  (`world.dynamicWeather.pressureScale` 0.3, was 0.5), so the wind is roughly 40 % lighter even without the hook,
  and fewer versions end up over the limits.
- DCS test plan: P-1007 and P-1008 to RETEST.

## 0.72.0 — 2026-11-18

**Changed**
- **SA-11 sites are beatable again** (team: "SA-11/15s impossible to hit"). Every RED SA-11 had a Tor (SA-15),
  which shoots down HARMs, Mavericks and guided bombs, and the whole site drove off after every missile or HARM.
  Now:
  - only about a third of RED's sites have a Tor, spread evenly over the map and the same on every restart
    (`ext.samPdShare`; BLUE's Avengers stay at every Hawk);
  - a site moves after 3 missiles fired (`ext.samScootShots`), at most every 30 minutes (`samMoveCooldown` 1800,
    was 900);
  - a HARM makes the site go dark for 1–2 minutes as before, but no longer makes it drive off
    (`ext.samScootOnHarm = false`). Gudauta moved 7 times in one evening.
- **Campaign fog off by default** (`world.fogMode = "off"`; players: fog kills frame rates). `"thin"`: never
  thicker than 150 m and never below 4 km visibility, set without rolling in (`world.fogThin`); `"full"`: as
  before. Weather still slows columns and shortens eyes.
- DCS test plan: new P-413, P-414; P-403 and P-1001 to RETEST.

**Fixed**
- **SAM sites drove into the sea.** Shoot and scoot picked a random direction, so a coastal site (Gudauta) drove
  into the water half the time and sat in the surf, out of reach of bombs (dcs.log 17 Nov: "DCC_SAM_gudauta: 3 units
  moved out of the water" at the next restart). A new spot is now always on dry land and clear of runways.

## 0.71.0 — 2026-11-15

**Added**
- **Wind limits for dynamic weather** (`world.dynamicWeather.windLimit`: 7.7 m/s on the ground, 18 m/s at 2000 m).
  DCS has no wind cap for dynamic weather, so a minute after start the mission measures the wind at every airbase
  (10 m above the ground and at 2000 m) and writes the maximum to dcs.log ("DCC: wind max 6.2 m/s ground (Senaki) /
  14.0 m/s at 2000 m (Batumi) …"). A weather version over a limit is noted in `DCC\windy.txt` by the server hook at
  the next daily restart and skipped from then on (if every version is too windy, the next one is used anyway).
  Hook version 0.71.
- DCS test plan: new P-1008.

## 0.70.0 — 2026-11-15

**Changed**
- **Calmer wind** (players: too strong). The dynamic weather's pressure systems are half as strong
  (`world.dynamicWeather.pressureScale = 0.5`; wind grows with the pressure difference), and ground gusts are lower:
  0–6 under a high, 5–18 under a low (`turbulence`; were 0–12 and 20–50). The static fallback (`missionWind`, only
  with dynamic weather off) is calmer too: ground 1–4, 2000 m 3–9, 8000 m 8–18 m/s, turbulence 0–5.
- DCS test plan: P-1007 to RETEST.

## 0.69.0 — 2026-11-15

Many new players, high losses.

**Changed**
- **Softer AI:** `aiSkill` "High" (Veteran) instead of "Excellent" (Ace) — every AI the campaign spawns and the
  mission's own AI (`make_mission.py` now reads the setting). SAMs, AAA and fighters react slower and miss more.

**Added**
- **Rookie grace period:** a pilot's first 10 sorties (`rookie.graceSorties`): dying does not ground him from jets
  and costs no points (counted as `graceDeaths`, still in his death total). He is told at spawn how many are left.
- **Loss log:** every player loss goes to `dcs.log` — "DCC: loss (killed) <name> (<type>) near <base>, <ft> AGL:
  hit by <shooter> (<weapon>) Ns before" or "no hit (crash / flying)", marked `[rookie]` — so the next log shows what
  kills the new players.
- DCS test plan: new P-114.

## 0.68.0 — 2026-11-14

Server crash, 14 November (RHINO, C-130J at Kutaisi with the runway closed).

**Fixed**
- **Server crash when a player was taken out of a dynamic spawn:** v0.58 sent the player to spectators
  (`net.force_player_slot`) inside DCS's birth event, which crashed DCS (ACCESS_VIOLATION right after "release unit").
  It now happens `slots.removeDelaySec` (3 s) later, only if he is still in that aircraft, and the campaign gives
  him no menus meanwhile.
- **A closed runway still offered planes to spawn:** its DCS warehouse now shows 0 planes while it is closed, so
  the dynamic spawn list has none (helicopters still spawn); the campaign keeps its numbers and they come back
  when the runway reopens. A runway closing between ticks is picked up within 30 s.
- DCS test plan: P-110 note (still RETEST).

## 0.67.0 — 2026-11-14

**Added**
- **RED sector CAP:** two more RED fighter pairs on CAP over front-line bases in other sectors of the front, each at
  least 40 km from every other RED CAP and as far apart as the front allows (`air.sectorCap = { blue = 0, red = 2 }`,
  `air.sectorCapKm = 40`). Replaced when they leave or are shot down; they draw on RED's fighter pool. With the main-
  effort, forward and extra CAP, RED can now have up to five pairs up.
- DCS test plan: P-412 note.

## 0.66.0 — 2026-11-14

**Added**
- **More RED CAP** (beta: players missed RED fighters): on top of its main-effort CAP and forward CAP, RED keeps one
  more fighter pair on CAP over its front-line base nearest the BLUE players, replaced when it leaves or is shot
  down (`air.extraCap = { blue = 0, red = 1 }`). It draws on RED's fighter pool.
- DCS test plan: new P-412.

## 0.65.0 — 2026-11-14

Beta test, 13 November (dcs.log review).

**Fixed**
- **Two of the six strike targets never showed up:** DCS cannot load the ".Ammunition depot" model ("Can't open
  model" in dcs.log, also after v0.56's shape fix). They are warehouses now (`catalogs/modern.lua` infra).
- **The same sites were moved off runways on every respawn:** a spot that is on a runway or in the water is now
  searched once and remembered, so Senaki's SAM site and Kobuleti's point defence go straight to their good spots
  (`landCacheMax`). dcs.log has "moved out of the water / off a runway" once per group, not on every respawn.
- DCS test plan: P-409 to RETEST.

## 0.64.0 — 2026-11-14

**Changed**
- **FARPs last 48 hours:** a full FARP (40 SU) now runs dry in 48 h of play (`world.farpUsePerTick` 40/576 per 5 min
  tick; was 0.25, ~13 h). FARPs that are dry already stay dry until supply crates or a FARP kit come.
- DCS test plan: P-707 note (still RETEST).

## 0.63.0 — 2026-11-14

Beta test, 13 November (RHINO's C-130J airdrop at Khashuri).

**Fixed**
- **A delivered supply crate did not show on the F10 map:** the map and the base's weapon shelves were only updated
  at the next 5 min tick. Now both update a couple of seconds after a delivery (once for a whole drop).
- **The delivery message did not say where the supply went:** it now says whether it filled the FARP or went to the
  base, with the new totals ("FARP full (40/40), +10 SU to the base (85/120)").
- **A para-dropped crate could be lost:** when CTLD lost track of a parachute it could place the crate at the map's
  origin, and it was silently not delivered. The crate's own DCS position is used then; a crate with no position at
  all is reported lost. Every delivery is written to `dcs.log`.
- **Khashuri FARP showed 0 helicopter slots:** a dry FARP (it runs down 0.25 SU every 5 min, full to dry in ~13 h of
  play) has no helicopters, but the self-check called it "open and stocked". It now warns "FARPs DRY - no helicopter
  slots" with the towns. Supply crates at a dry FARP open its slots a few seconds after delivery (was the next tick).

**Changed**
- `B.restockArmoury(only)` can restock a single base.
- DCS test plan: P-701 and P-707 notes (still RETEST).

## 0.62.0 — 2026-11-13

**Changed**
- SAM sites stay down longer: a site with its radars knocked out is repaired after **4 h** (was 2 h), a destroyed
  site is rebuilt after **8 h** (was 6 h) — `ops.samRepairTicks` 48, `ops.samRebuildTicks` 96. Costs unchanged.
- DCS test plan: P-401 note (still RETEST).

## 0.61.0 — 2026-11-11

**Added**
- **New weather every day:** make_mission.py builds each map in `world.dynamicWeather.variants` (4) weather
  versions — `DCC_<map>.miz`, `_wx2`, `_wx3`, `_wx4`, highs and lows spread out by the map's `highChance`. The
  server hook's daily restart loads the next version that is in `Missions\DCC\` (back to the first after the last).
  Map rotation and admin restarts are unchanged. Hook version 0.61.
- DCS test plan: S-108 to RETEST.

## 0.60.0 — 2026-11-11

**Added**
- **DCS dynamic weather** in every built mission (`world.dynamicWeather`): 2–4 pressure systems that move while the
  mission runs, so wind, QNH, cloud and rain change across the map and through the day. Each build rolls a high or
  a low (`highChance` per map). At mission start the campaign's own weather heads the same way, so fog, column
  speeds and the forecast match the sky. Uses DCS's older cloud system (no cloud presets); `enabled = false` goes
  back to static weather with `world.missionWind`.
- DCS test plan: new P-1007; P-1006 to RETEST.

**Fixed**
- make_mission.py builds its own pressure systems: pydcs's `dynamic_weather()` makes every system a high.

## 0.59.0 — 2026-11-11

**Added**
- **Weapons stock pages:** *F10 → Support → Weapons stock here* shows the base's supply and every weapon family
  (AIM-120, HARM, Hellfire, Hydra 70 …) with its count, LOW or OUT — read live from the DCS warehouses, so it is
  exactly what the re-arm menu offers. *F10 → Support → Where is …* lists your side's nearest bases holding a
  family. The spawn message names what is low or out. Families in the catalogue (`weapons.families`), settings in
  `stock`.
- DCS test plan: new P-113 (in the smoke test).

**Changed**
- *Armoury at this base* is now *Weapons stock here*.

## 0.58.0 — 2026-11-11

Beta test, 10 November.

**Fixed**
- **Aircraft spawned at Kutaisi were invisible to other players and had no missions:** when the campaign took a
  player out of an aircraft (enemy-held base, grounded, runway closed, weapons not supplied) it destroyed the
  aircraft — on a dynamic spawn that leaves the player flying a "ghost" the server no longer has. The player is now
  sent to spectators with the reason in chat (`net.force_player_slot`); the aircraft is only destroyed if he is
  still in it after 5 s. Every removal is written to `dcs.log` ("DCC: removed … from …: reason").
- **Grounded after two losses never worked on a server:** the deaths were kept under the player's UCID but looked
  up under his name.
- **C-130J with two players — one could not get a supply crate:** a crew member changing seats made the campaign
  forget the pilot (menus and mission gone). A seat change with someone still aboard is now only a crew change,
  and the *Supply crate* menu picks a lost record up again.
- **Dynamic spawns without a Missions menu:** a birth that comes before the player is in the aircraft is now
  caught when he enters it (`S_EVENT_PLAYER_ENTER_UNIT`), and every 30 s the players DCS reports are compared with
  the campaign's (`slots.sweepSec`).
- **Ejecting on the ground at your own base** (a common way to leave a slot) no longer puts a downed pilot and a
  CSAR mission on the board (`slots.groundEjectKm`).

**Added**
- `dcs.log` lines for every player entering, leaving or changing seats ("DCC: player … in …").
- DCS test plan: new P-110, P-111, P-112 (P-110 in the smoke test); P-103 and P-105 to RETEST.

## 0.57.0 — 2026-11-05

**Changed** (less multiplayer desync)
- **Idle AI off:** standing campaign ground groups with no player within 50 km keep their place, but their AI is
  switched off; it comes back on when a player is within 50 km (`ext5.fireControl.idleKm`).
- **Columns and supply convoys only spawn within 20 km of a player** (kept until 25 km), or while a player has
  taken a mission on them. Further out they move on the model's clock and still arrive and resupply on time
  (`convoyKm`, `convoyHysteresisKm`).
- **Smaller live bubble:** 25 km (was 40), 60 platoons (was 120). **Performance guard** from 550 / 800 ground
  units (was 700 / 1000).
- **Wrecks:** the newest 100 per map (was 300). **Flares:** one every 5 min, automatic and on call (was 2 min /
  1 min). **AI and defender smoke:** every 20 min at most (was 10). **Fire missions:** 6 rounds (was 12).
- DCS test plan: new P-311; P-301, P-310, P-1002 and S-306 to RETEST.

## 0.56.0 — 2026-11-04

Beta test, 3 November.

**Fixed**
- **SA-11 reported destroyed after only its search radar was hit:** every SA-11 launcher (TELAR) has its own radar,
  so the site stays up until the search radar **and all 3 launchers** are dead (catalog `sam.red.selfTracking`).
- **SAM sites came back too fast:** a hit site was despawned and respawned at once — with every launcher players
  had killed. Now the group stays as it is; killed launchers stay dead until the site is repaired (2 h) or
  rebuilt (6 h), also when it is respawned later.
- **Air assault: no troops to pick up** — a helicopter on a town's FARP pads (1.5 km out) was outside the town's
  600 m troop zone. Each town's own FARP pads now have their own CTLD troop and crate zone.
- **Winds 0 knots:** pydcs left the missions dead calm. `make_mission.py` now sets each map's prevailing wind at the
  ground, 2000 m and 8000 m (`world.missionWind`). DCS cannot change the wind while a mission runs.
- **Airfield information (SRS) failed** (`srs info ... tp` in dcs.log): DCS returns temperature and pressure as two
  numbers. Wind from the north is read out as 3 6 0.
- **~700 script errors** (`attempt to index local 'n' / 'tname' (a number value)`): scenery objects (houses,
  bridges) have numbers for names; kill credit and fortification checks now handle them.
- **Ammunition depots never appeared** (`unknown static shape_name ... .Ammunition depot`): they get their shape.

**Changed**
- **Fire control against desync:** campaign ground groups hold fire unless a player is within 15 km; battles
  further out are fought on the dice (`ext5.fireControl`).
- **Carrier dynamic spawn:** carriers' warehouses are unlimited (every type the deck takes) instead of 20 per type.
- DCS test plan: new P-310, P-1006; P-209, P-401, P-409, P-708, P-801 to RETEST.

## 0.55.0 — 2026-11-03

**Changed**
- **No BRIDGE missions for helicopters:** a bridge takes 2000 lb of bombs on the span (v0.54), so the mission
  board no longer offers BRIDGE to helicopters. Every other attack mission stays.
- DCS test plan: P-210 to RETEST.

## 0.54.0 — 2026-11-02

**Changed**
- **Runways close at 6000 lb of bombs** in total within 60 m of the centre line (was any 3 bombs): three Mk-84 /
  GBU-31, six Mk-83 or twelve Mk-82. A SCUD hit still closes one at once. `ext.runwayLb` (replaces `runwayHits`).
- **Bridges go down at 2000 lb of bombs** in total within 40 m of the span — the campaign counts it, so it no longer
  depends on DCS's bridge damage (which still counts too): one Mk-84 / GBU-10 / GBU-31, two Mk-83 or four Mk-82.
  `ground.bridgeLb`, `ground.bridgeHitM`. Players get "Bridge hit (1000 of 2000 lb)".
- Bomb weights by DCS name in `ext.bombLb` (unknown bombs count 500 lb; practice bombs 0).
- Firepower guide: minelayer 1–2 anti-ship missiles, carrier group 4.
- DCS test plan: P-210 to RETEST.

## 0.53.0 — 2026-11-02

**Added**
- **Firepower guide:** every target mission's briefing ends with a **Weapons:** line — what it takes to destroy the
  target (bridges: 2–4 hits with 2000 lb bombs on the span; runways: any 3 bombs within 60 m of the centre line,
  rockets and missiles do not count; fuel tanks, warehouses, factories, bunkers, SAM and EWR radars, artillery,
  SCUDs, pop-up threats, ships). Runways follow the campaign's rule; the rest are rules of thumb for DCS damage.
  The same table is in the README (*What it takes*).
- DCS test plan: new P-210.

## 0.52.0 — 2026-11-02

**Fixed**
- **La-7 radio error in the Mission Editor** ("124.00 MHz" at Sochi-Adler): the La-7's fixed slot carried the old
  radio presets from pydcs, which DCS's updated La-7 no longer accepts. The La-7 gets no fixed slot any more
  (`fixedSlotSkip` in the catalog); it stays flyable through dynamic spawn, where DCS sets up its radio.
- DCS test plan: new S-310.

## 0.51.0 — 2026-11-01

**Added**
- **Pilot pages on the web map:** the leaderboard shows the top 50; click a name for that pilot's rank, sorties,
  hours, kills, missions and rescues and his **last 5 sorties** (map, war day, aircraft, time, kills, points). A
  **Recent sorties** list shows the latest of everyone. Every debriefed sortie is kept in `pilots.json`
  (`public.sortiesPerPilot`); `public.json` now lists up to 100 pilots (`public.pilots`, was 20). New module
  `dcc_dcs_stats.lua`.
- **Weekly Discord summary** from the companion: *Week in the war* — bases gained per side, sorties flown, the
  week's top 5 pilots and top 3 squadrons by points gained. Default Monday 18:00 (the companion PC's clock);
  `"weekly": {"day": "...", "hour": ...}` or `false` in `dcc_companion.json`. The first run only takes the snapshot.
- DCS test plan: S-305 to RETEST.

## 0.50.0 — 2026-11-01

**Added**
- **SRS voice.** The campaign speaks on SRS (Simple Radio Standalone), per side:
  - **238.0 AM — AWACS:** bogey dope answers ("Morten, Overlord, bra 0 9 0, 20, 20 thousand, hot.").
  - **239.0 AM — Command:** captures, repulsed attacks, AWACS losses, surrenders, the war clock and victory for
    everyone; your side's main effort, bases out of supply and air assaults for your side.
  - **240.0 AM — Airfield information:** wind, temperature, QNH, runway, aircraft in stock, for an own airbase with
    a player on the ground there (every 15 min per base).
  The mission only queues the lines; the **server hook** plays them with SRS's `DCS-SR-ExternalAudio.exe`, one at
  a time per frequency — so `MissionScripting.lua` stays sanitized. Set `srs.dir` in the hook to the SRS folder
  on the server (default `C:\Program Files\DCS-SimpleRadio-Standalone`). No SRS found: no voice, no errors.
  No airfield on any of the four maps uses these frequencies. Settings `srs.*`; the frequencies are on the
  kneeboard's comms page. New module `dcc_dcs_srs.lua`.
- DCS test plan: new S-109, P-209.

## 0.49.0 — 2026-11-01

**Added**
- **AIRASSAULT mission** (transport helicopters): a weak enemy base near the front (3 platoons or fewer, not a
  depot) and the own base to load troops at. Land the troops (CTLD) within 3 km of it and they attack at once —
  done, with credit for everyone on the mission. When a player on it is airborne, an **AI gunship pair** (BLUE
  AH-64D, RED Mi-24P; new templates `DCC_TPL_<side>_gunship`) takes off from the nearest own base, flies low to the
  landing zone and attacks ground units around it for 45 min. One pair per mission, from the AI attack pool.
  Settings `ext5.airAssault`. New modules `dcc_ext5.lua` and `dcc_dcs_ext5.lua`.
- The self-check also looks for the gunship templates.
- DCS test plan: new P-708.

## 0.48.0 — 2026-11-01

**Added**
- **Daily restart at 04:00 Danish time:** the server hook saves the war and reloads the mission once a day (a 24/7
  DCS server builds up memory). Warnings 30, 10 and 1 minute before, in chat and on screen. Danish summer time is
  worked out from UTC, so the server's own time zone does not matter. Settings at the top of
  `hooks/DCC_rotation_hook.lua` (`restart.*`). **Install the new hook** on the server.
- DCS test plan: new S-108.

## 0.47.0 — 2026-11-01

**Added**
- **Start-up self-check:** 30 s after the mission starts the engine checks saving, airbases, HQ aircraft stock,
  FARP pads and their stock, the weapon shelves, GPS, AI templates, CTLD and the server hook, and writes one OK/WARN
  line each to `dcs.log` and `Saved Games\DCS\DCC\selfcheck.txt`. Warnings are also shown on screen (`admin.*`).
- **F10 → Campaign → Where can I spawn?** — your bases (HQ first) with the number of types and aircraft, the types
  running low and the ones out of stock; **Where can I spawn a helicopter?** lists the open FARPs.
- **Admin chat commands** for a **Game Master** slot (or the server host): `-dcc help`, `status`, `check`, `save`,
  `restock`, `restart`, `freshwar yes`. The server hook runs them and answers only that player; the chat line is
  hidden. Optional `Saved Games\DCS\DCC\admins.txt` (one UCID per line) limits them to listed players. Every mission
  now has one Game Master slot per side.

**Changed**
- The **fresh-war switch** (`freshWar` token, v0.40) is gone: `-dcc freshwar yes` archives the war and reloads the
  mission with a new one. **Install the new `hooks/DCC_rotation_hook.lua`** on the server.
- DCS test plan: new S-107, S-308, P-208; S-106 to RETEST.

## 0.46.0 — 2026-11-01

**Changed**
- **No rank needed for FARP spawns** (was Lieutenant Colonel): any player can spawn a helicopter at an open FARP.
  `ext.ranks.farp = "<rank>"` brings the requirement back.
- DCS test plan: P-707 to RETEST (now: spawn as a new pilot).

## 0.45.0 — 2026-11-01

**Changed**
- **FARP shelves carry helicopter weapons only** (was every weapon): both Hellfires (K and L), APKWS (all
  types), all Hydra rockets, Stinger (OH-58D, AH-64D), the door guns (M240 / M134 / M60: CH-47F, UH-1H, UH-60L),
  Vikhr, Shturm / Ataka, HOT, Mistral, S-5 / S-8 / S-13 rockets, the AH-64's 230 gal tank, and the launchers and
  pods they hang on — 50 of each. Jet weapons (AMRAAM, GBUs, jet tanks...) stay at the airbases. The list is
  `world.farpWeaponMatch` (parts of the DCS weapon name).
- DCS test plan: P-707 to RETEST.

## 0.44.0 — 2026-10-31

**Fixed**
- **FARPs empty at mission start:** a FARP only opened once players had built it, so a fresh war had none — every
  FARP pad showed no helicopters, no weapons and no fuel. Now **every town a side holds starts as a stocked FARP**
  (`world.farpAtStart`); a running war gets its FARPs once on the next restart (`farpsSeeded` in the save).
  Captured towns still need building (FARP mission), and a FARP still runs dry without resupply (FARPSUP).

**Changed**
- FARP stock: **2 helipads** (dynamic spawn), **10 of each own helicopter** per pad (`world.farpHelos`, was 20),
  **50 of each weapon** on the shelf (`world.farpWeapons`; airbases stay at 100) and **1000 t fuel** per pad
  (`world.farpFuel`, set in the mission; `make_mission.py` now reads `src/dcc_config.lua`).
- DCS test plan: new P-707; P-702 to RETEST.

## 0.43.0 — 2026-10-31

**Fixed**
- **F-16 datalink lost with GPS on:** BLUE was only *CJTF Blue*, and DCS gives a coalition GPS only when the USA is
  in it. With *GPS TIME ON* (DED NET STATUS) the F-16's Link 16 never synced (SYNC blank instead of FINE) and the
  datalink symbols vanished; with GPS off it worked. BLUE now also lists the USA (no units), and the mission option
  *Unrestricted SATNAV* is on, so both sides have GPS: Link 16 syncs, and GPS-guided weapons (JDAM, JSOW, the
  JF-17's GPS bombs...) and EGI navigation use real GPS fixes.
- DCS test plan: new P-904; P-903 and P-411 to RETEST.

## 0.42.0 — 2026-10-30

**Fixed**
- **AI jamming swamped the F-16s:** AI aircraft with ECM pods jammed the players' radars (jamming strobes, lost
  tracks). Every AI aircraft the engine spawns now gets *ECM: never use* (`aiEcm = "never"`; `"lock"`, `"detected"`,
  `"always"` or nil for the DCS default bring it back). The campaign itself has no jammer units.
- DCS test plan: new P-411.

## 0.41.0 — 2026-10-28

**Changed**
- **All AI at Ace** (DCS skill *Excellent*, was mostly *Average* = Rookie): every unit the engine or CTLD spawns —
  platoons, convoys, SAMs, EWRs, artillery, AI aircraft, ships, pop-ups, minelayers — via `aiSkill` in the config, and
  every AI unit in the mission file (ships, AI aircraft templates) via `make_mission.py`. Player slots are untouched.
- DCS test plan: new P-410.

## 0.40.0 — 2026-10-28

**Added**
- **Fresh-war switch** (troubleshooting): `freshWar` in the config is a token; a mission whose token differs from the
  one in the save archives the saved war and starts a new one (once), and tells everyone. Restarts then continue the
  new war. `freshWar = false` turns it off. Pilot records are kept. Why: the server kept the old war across mission
  updates (the save is in `Saved Games\…\DCC`, not in the .miz) - in that war Senaki-Kolkhi was lost, so the C-130J
  slot there refused BLUE players.
- DCS test plan: S-106 (fresh war on the server).

## 0.39.0 — 2026-10-28

**Changed**
- **Exactly one fixed client slot per aircraft type and side** (C-130J included): on the side's HQ first, then the other
  depots, then the other airbases (each base keeps at least 75 % of its apron for dynamic spawn; only a type that fits
  nowhere else may go past that). Before: one per type at *every* depot. Everything else is dynamic spawn, 20 of each
  type. Caucasus: BLUE 63 / RED 26 fixed slots (was 65 / 43).
- DCS test plan: P-102 to RETEST.

## 0.38.0 — 2026-10-27

**Added**
- **HQ for each side:** `main` in every theater pack (Caucasus Kutaisi / Krasnodar-Center, Syria Ramat David / Damascus,
  Persian Gulf Al Dhafra / Bandar Abbas, Germany Frankfurt / Schönefeld). A star and a double ring on everyone's F10
  map, named in Campaign status, marked on the kneeboard map. Lost: the side's next depot takes over.
- **2 helipads per FARP** (`world.farpPads`): two helicopters can spawn at a FARP at once.

**Changed**
- **At least 2 of every own aircraft type** at every own airbase, always (`supply.airMinStock`, free): captured bases,
  used-up types and types added after the war started were empty in dynamic spawn.
- **Every base starts with at least 50 SU** (`supply.startSU`; depots keep 150).
- DCS test plan: P-101, P-702 to RETEST; new P-108 (HQ star) and P-109 (FARP: 2 helicopters).

## 0.37.0 — 2026-10-27 (bugs from the 9-player test)

**Fixed**
- **Only one aircraft could spawn at several bases:** fixed client slots filled the whole apron at Kutaisi, Batumi
  and Beslan, so dynamic spawn had no free stand. Fixed slots now take at most 25 % of an airbase's parking
  (`fixedSlotShare` in the catalog); DTC / datalink jets get theirs first (`fixedSlotFirst`).
- **Air-to-air missiles missing from the shelf:** advanced weapons (AMRAAM, R-77, AIM-54, ...) left the shelf as soon as
  a base dipped under 45 % supply. Every weapon type is now always on the shelf at 100 (`ext.armoury.tiers = false`);
  guided / advanced weapons still cost supply when taken. `tiers = true` brings the supply tiers back.
- **No way to make supply crates:** CTLD's Supply category was buried pages deep in *Request Equipment*. Every CTLD
  transport now has **F10 → Missions → Supply crate (10 SU)**: the same CTLD crate beside the aircraft.
- **No dynamic spawn on carriers:** every carrier gets its own warehouse with dynamic spawn (20 of each slot type,
  unlimited munitions and fuel).
- **C-130J did not load:** fixed slots took the big stands first (pydcs picks by stand name), so a C-130J found none.
  Fixed slots now go on the smallest stand the type fits; the big stands stay free for transports.
- **Tanks on the runway:** every script-spawned ground unit and its waypoints are moved at least 60 m off runways,
  taxiways and aprons (`runwayClearM`); garrison spots at airbases avoid them too.

**Changed**
- DCS test plan: P-101, P-301, P-603, P-701, P-801 set to RETEST with the feedback and the fix; new P-107 (C-130J).

## 0.36.0 — 2026-10-26 (feedback from the beta test)

**Changed**
- **Armoury: 100 of every weapon type** at every airbase and FARP from the start of the war (was 500 basic / 60 guided /
  30 advanced, double at depots). `ext.armoury.stock`, new `depotStock` (1 = depots like any base).
- **20 aircraft of each type** at every airbase for dynamic spawn (was 4, 8 at depots; `aircraftStock`), and 20 of
  each helicopter type at a FARP (was 2; `world.farpHelos`).

**Added**
- **BLUE can fly allied eastern types:** MiG-29A/S/G, MiG-29 Fulcrum, JF-17, Su-27, MiG-21bis, Su-25, L-39ZA/C, Mi-24P and
  Mi-8MTV2 are on both sides' lists (dynamic spawn at BLUE bases, fixed slots at BLUE depots).
- DCS test plan: P-106 (allied types for BLUE); P-101, P-603 and P-702 set to RETEST.

## 0.35.0 — 2026-10-25

**Added**
- **Minelayer ships:** harbour mines are now laid by a real ship sailing the lane — BLUE **Castle class**, RED
  **Vasily Bykov** (Currenthill mod; falls back to the core Molniya corvette if the server lacks it). Spotted by coastal
  radar at 30 % of the lane or by an enemy pilot within 20 km; the port's side then gets a **MINELAYER** mission (sink
  it, any A2G aircraft) and a map mark. Sunk = no mines; at 85 % it lays them and heads home.

## 0.34.0 — 2026-10-25

**Added**
- **Bogey dope** (F10 → Support, every aircraft): BRAA and aspect of the nearest enemy aircraft your side has seen in
  the last minute, within 100 nm. No rank needed.
- **Sortie debrief** on landing at a friendly base, FARP or own carrier: flight time, kills by kind, finished missions
  with their effect on the war, points and promotions.
- **Harbour mines:** every 6 h each side may mine an enemy lane port (40 %). Mined: orange MINES circle on the map, no
  supply ships sail for it, a ship on the approach strikes a mine. **MINESWEEP** mission for helicopters: 5 min below
  150 m within 3 km of the harbour. Mines clear by themselves after 24 h (`ext4.mines`).
- Kneeboard quick reference: bogey dope, MINESWEEP.

## 0.33.0 — 2026-10-24

**Changed**
- **Defender smoke only against attacking aircraft:** an aircraft must have fired in the last 60 s or be diving at
  the base (sinking > 15 m/s, heading within ~45° of it). Strike packages passing over no longer set it off.

## 0.32.0 — 2026-10-24

**Added**
- **Defender smoke:** live garrisons pop smoke grenades (free) when an enemy attack's lead vehicles are within
  2 km or an enemy aircraft is within 6 km and below 2500 m — a curtain 300 m out toward the threat, at most every
  10 min per base (`ext4.aiSmoke.defend`).

## 0.31.0 — 2026-10-24

**Added**
- **AI smoke:** live AI attacks lay a smoke curtain halfway between their lead vehicles and the base once within
  2 km (a battery of the attacking side in range, 2 SU), again every 10 min (`ext4.aiSmoke`).

## 0.30.0 — 2026-10-24

**Added**
- **Smoke screen ahead** (F10 → Support for ground players): 5 smoke rounds from a battery within 35 km build a
  400 m wide curtain 500 m in front of the vehicle, across its heading, 20 s after the call, for 3 min.
  2 SU; own 5 min reload per player (the side's artillery cooldown is not used).

## 0.29.0 — 2026-10-24

**Added**
- **Fire support for ground players:** a Combined Arms player in a vehicle gets his own F10 → Support menu —
  *Artillery on the nearest enemy in sight* (within 6 km, line of sight), *Artillery on my objective* (the ground
  mission's base or convoy), *Artillery / CAS pair / Illumination on my map mark*.
- Same batteries, cost (10 SU), 12 rounds and 10 min cooldown per side as the pilots' artillery; no rank needed
  for tank crews; targets within 300 m are refused (danger close).

## 0.28.0 — 2026-10-24

**Added**
- **Ground missions for Combined Arms players:** **ASSAULT** (your attack on an enemy base: take it),
  **HOLD** (your base under attack: repulse it), **GCONVOY** (escort your supply convoy by road). A player in a
  vehicle gets an F10 → Missions board with these only, within 60 km. Credit for everyone on the mission who
  was within 5 km of the target for 5 min; mission points, team bonus and ground kills go into the pilot record.
- A platoon a CA player is driving stays spawned wherever he takes it.
- CA players who take over an existing vehicle (no birth event) are picked up too.

**Changed**
- QRA scramble range 250 → **150 km**.
- Ground players get the Missions menu (ground missions only) instead of no menu.

## 0.27.0 — 2026-10-24

**Added**
- **Combined Arms slots:** per side 2 Tactical Commander, 2 JTAC and 2 Observer slots in every mission.
  Campaign platoons, supply convoys, artillery and front skirmish groups spawn **player-drivable**
  (`ext4.ca`); SAM, EWR and JTAC teams stay AI. A player in a vehicle is not slot-guarded and gets no
  pilot menus.
- **QRA scramble:** a new INTERCEPT alerts that side's grounded A2A pilots within 250 km with the threat,
  intercept heading and range. Airborne within **5 min** = the INTERCEPT is taken automatically;
  **+10 QRA bonus** (pilot field `qra`) when it is done.
- **Engineer repair kit:** CTLD → Engineering → *Repair kit* (any lift helicopter, 1 t, 20 SU). Within
  3 km of a friendly base it repairs at once a destroyed building, else the SAM, else the EWR.
- **Performance guard:** counts the ground units in DCS every minute; from 700 / 1000 units the live
  radius, live platoons, skirmishes and pop-ups shrink (scale 0.7 / 0.45), back at 15 % below; announced
  to everyone.
- Kneeboard quick reference: QRA, repair kit, Combined Arms.
- New modules `src/dcc_ext4.lua`, `src/dcc_dcs_ext4.lua`; `tests/test_ext4.lua`.

## 0.26.1 — 2026-10-24

**Fixed**
- **Gap in RED's territory on Caucasus** (between Maykop, Armavir and Cherkessk): territory cells were
  capped at 75 km around each base, leaving holes where bases are far apart. Cells now share one cap —
  the area spanned by all bases plus 75 km around it — so every side's territory is solid on all four
  maps; the outer edge still stops 75 km beyond the outermost bases.

**Added**
- Test: every point along every road on all four maps belongs to exactly one side's territory.

## 0.26.0 — 2026-10-23

**Added**
- **Night illumination:** at night every battle with a player within 25 km is lit by a flare
  (650 m up) every 2 min.
- **F10 → Support → Illumination on my map mark:** 4 flares over the mark, one a minute, from an
  own base within 30 km (2 SU, 5 min reload per side).
- **Kneeboard pages** in every mission (all aircraft, `tools/kneeboard.py`):
  1. Comms & nav — every airbase's tower VHF / UHF and owner at the start, ship TACAN / ICLS and
     slots, tankers (51X, 52X, 76X).
  2. Campaign map at the start — bases, roads, sea crossings, sea lanes, ships.
  3. Quick reference — menus, mission types, how bases fall, armoury, night and weather.
- DejaVu fonts in `tools/fonts/` (free licence) for the kneeboard.

**Changed**
- README brought up to date with everything up to this version; this changelog added.

## 0.25.0 — 2026-10-23

**Added**
- **Amphibious assaults:** the Tarawa (BLUE) and Kuznetsov (RED) land 2 marine platoons by helicopter
  on the weakest enemy coastal town within 70 km (≤ 4 platoons; 12 h between landings).
  Missions: **AMPHIB** escort for the own side, **INTERCEPT** for the enemy.
- **Shipping lanes:** 5–8 sea lanes per map; a supply ship (40 SU, 10 kn) sails to a side's lowest
  port every 3 h. Missions **SHIPSTRIKE** and **SHIPESCORT**; AI anti-ship strikes on cargo ships.
- **Carrier air wing:** AI CAP over every carrier (Hornets / Su-33s) and a BLUE S-3B recovery
  tanker on **TACAN 76X**, both following the ship.
- **SCUD hunt (RED):** 2 launchers in the rear hit BLUE depots and airbases every ~2.5 h (−15 SU,
  35 % chance of a closed runway); the launch reveals them, they move on after 15 min; **SCUD**
  missions; impacts shown to players within 30 km.
- **Pop-up threats:** MANPADS teams and mobile SAMs near the front, real units when enemy aircraft
  come within 40 km, on the board (**POPUP**) only once seen or after firing.
- New modules `src/dcc_ext3.lua`, `src/dcc_dcs_ext3.lua`; `tests/test_ext3.lua`.

## 0.24.1 — 2026-10-22

**Added**
- BLUE AI anti-ship strikes use **F/A-18C with 4× AGM-84D Harpoon**, 2× AIM-9X, 2× AIM-120C.

## 0.24.0 — 2026-10-22

**Added**
- Carriers on **every map**: Stennis and Tarawa (BLUE), Kuznetsov (RED) on Syria, Persian Gulf and
  Germany (Germany: Stennis only for BLUE).
- `legKm` per ship: shorter legs in narrow seas.

**Changed**
- BLUE now also gets **ANTISHIP** missions (against the Kuznetsov).
- Gulf Stennis slots: + F-14B(U), F-14A.

## 0.23.0 — 2026-10-22

**Added**
- **Caucasus carriers:** CVN-74 Stennis (TACAN 74X, ICLS 4; Hornets, Tomcats) and LHA-1 Tarawa
  (75X, ICLS 5; Harriers, Huey, Apache, Gazelle) off Poti / Batumi; Admiral Kuznetsov (Su-33,
  Ka-50) off Novorossiysk.

**Changed**
- TACAN and ICLS channels per ship from the theater pack (two carriers never share a beacon).

## 0.22.0 — 2026-10-22

**Changed**
- **Weather drifts gradually:** a severity that moves toward the next front (a new one every 2–6 h);
  clear → rain takes ~3 h; column speed, battles, eyes and fog follow it smoothly.
- Fog eased by DCS over each 5-min step (`setFogAnimation`); light haze before rain.

**Added**
- "Met office" forecasts and changes for everyone; trend in Campaign status.

## 0.21.1 — 2026-10-21

**Fixed**
- **Datalink:** script-spawned aircraft (AWACS, tankers, AI fighters, CTLD) had EPLRS off, so the
  AWACS shared nothing — now on for every aircraft group.
- Fixed client slots had no Link 16 STN or datalink block — now unique STNs, voice callsigns and
  the Mission Editor's blocks (Link 16 F/A-18C, F-16C, F-15E; SADL A-10C II; IDM AH-64D).

## 0.21.0 — 2026-10-21

**Added**
- Community mods **A-4E-C** (BLUE, A2A / A2G) and **UH-60L** (BLUE, helicopter missions, CTLD lifter);
  `make_mission.py --no-mods` leaves them out.

**Changed**
- Fixed slots: one per type at every depot while parking lasts, the rest at the side's next airbase
  with room (every type now has a fixed slot).

## 0.20.2 — 2026-10-21

**Added**
- F-14B(U) for BLUE.

## 0.20.1 — 2026-10-21

**Added**
- Every flyable aircraft of every era: WWII Allies BLUE (P-51, P-47, Spitfire, Mosquito, Corsair …),
  Axis and Soviet RED (Bf-109, Fw-190, I-16, La-7), Korea (F-86, MiG-15), trainers, F-100D.

## 0.20.0 — 2026-10-21 (feedback from the 6-player test)

**Fixed**
- **F10 menu overfilled** (F11 / F12 paging did not work): Missions → Join a flight | Mission board
  (9 types per page + *More missions*) | My mission | Pilot records | Cargo — never more than 10
  items per level.
- **Units spawned in water:** every ground group and static spawned by any script is moved to the
  nearest dry land, waypoints too.
- **Messages vanished too fast:** every message stays at least 10 s (`messageSeconds`), CTLD's too.

**Changed**
- All modern types for each side (BLUE western, RED eastern); Su-25T is RED only.

## 0.19.0 — 2026-10-20

**Added**
- **Flying together:** the board shows who is on a mission, *Join a flight* lists missions your side
  is flying, the flight is told when someone joins or leaves, the brief lists the flight, every pilot
  is credited and gets a **+5 team bonus** with 2+ pilots.

## 0.18.1 — 2026-10-19 (no version bump)

**Added**
- **DTC cartridges** for the F-16C and F/A-18C in every mission (templates in `dtc/`); the Hornet's
  holds every airbase and town as a named steerpoint; default in every fixed slot of the type.

## 0.18.0 — 2026-10-19

**Added**
- **HVA:** a lost tanker / AWACS is gone for 2 h; enemy fighters hunt them; **HVAESCORT** missions.
- **Strike packages:** **PKGESCORT** with every strike-type mission; package bonus (+10).
- **Aces:** 3 air kills in a sortie and the enemy vectors fighters onto you.
- **Artillery duels:** idle batteries shell the nearest enemy base (supply loss, reveals the battery).
- **Convoys:** a second ambush on escorted convoys; ambushes on live unescorted front convoys.
- **POW** and **MEDEVAC** helicopter pick-ups after captures, surrenders and battles.
- **Heavy lift** (Chinook / Mi-8): Generator (+25 % supply cap for 24 h), Runway repair kit.
- **CSAR under fire:** enemy search parties walk to downed pilots and capture them.

## 0.17.0 — 2026-10-18

**Added**
- **FARP resupply:** FARPs hold their own stock (40 SU, ~13 h); **FARPSUP** missions; a dry FARP has
  no spawns and empty shelves; a FARP kit refills it.
- Mission brief: coordinates in degrees/minutes/seconds and **target elevation**.

## 0.16.0 — 2026-10-18

**Added**
- **FARP kit:** CTLD → Engineering, 3 t, Chinook / Mi-8 only, 30 SU — set down near a friendly town
  and it is a FARP at once.

## 0.15.0 — 2026-10-18

**Added**
- Missions are **created near** helicopters and slow aircraft when they spawn (supply runs, convoy
  escort, FARPs); slow movers see missions within 120 nm.

## 0.14.0 — 2026-10-18 (feedback from the first player test)

**Changed**
- F10 view **Fog of war** (was *Allies only*).
- Armoury stock 500 / 60 / 30 per type (was 100 / 16 / 8); guided from 20 %, advanced from 45 %
  supply; cheaper (0.25 / 0.5 SU).
- Helicopters only see missions within 60 nm of their spawn, nearest first.

## 0.13.0 — 2026-10-16

**Changed**
- **Warehouse armoury** in all campaign missions: limited munitions, shelves follow base supply.
- Armoury tiers by DCS weapon category first; test-mission buttons set every base of the side.
- Territory colours #2373F4 / #DF301C, fill 0.35.

**Fixed**
- Aircraft groups on their type's own radio frequency (UH-1H mission would not save).
- Mission start scripts are files (DO SCRIPT text was run as a dictionary key: CTLD started with
  defaults and the test mode never switched on).

## 0.12.0 — 2026-10-15

**Added**
- Warehouse armoury (test mission): weapon names from DCS, tiers, shelves, F10 → Armoury test.

## 0.11.0 — 2026-10-14

**Added**
- Armoury by supply (take-off variant), RUNWAY missions, shoot and scoot, AI crews eject (CSAR /
  SNATCH), F10 Support (artillery, CAS, AWACS picture, armoury), bridge kits, minefields, veterancy,
  INDUSTRY, partisans and COIN, player-count scaling, rank unlocks, persistent wrecks.

**Changed**
- Supply helicopters emergency-only; balance re-tuned.

## 0.10.1 — 2026-10-14

**Changed**
- Whole-vehicle helicopter loads: light vehicles only, real weights.

## 0.10.0 — 2026-10-14

**Added**
- INTERCEPT on supply helicopters and airlifts; recon vehicles join air assaults.

## 0.9.0 — 2026-10-14

**Added**
- CTLD vehicles join garrisons (or become batteries / supply); AI supply helicopters.

## 0.8.0 — 2026-10-14

**Added**
- **VEAF CTLD v2** as the helicopter logistics layer, tied to the war (zones, crate costs, troops,
  FOB → FARP, AA → fortification).

## 0.7.0 — 2026-10-13

**Added**
- Hosted-server mode (no file access: 24 h wars, rotation through the server's mission list).
- Strike packages, helicopter assaults, tankers, drones, forward CAP, layered air defence, credit on
  landing, cooldown; artillery, skirmishes, fortifications, bridges, morale and surrender.

## 0.6.1 — 2026-10-13

**Added**
- Territory and front line from Voronoi cells (F10 and web map).
- `extras/respawn.lua`: standalone respawn script.

## 0.6.0 — 2026-10-11

**Added**
- Web map and Discord feed (`server/dcc_companion.py`), squadrons, weather and night, adaptive AI
  (road threat), JTAC, player-built FARPs, Gulf carrier.

**Changed**
- War clock decided by ground gained; Caucasus BLUE depot moved to Kutaisi.

## 0.5.x — 2026-10-11

**Added**
- Phase 5: all four maps, map rotation hook, theater generator, EWR, AWACS, recon photos.
- War clock (7 days), victory bonus, end-of-war report.

## 0.4.0 — 2026-10-11

**Added**
- Phase 4: fog of war and intel (contacts, eyes, AI sensors, ELINT, SAM EMCON, recon).

## 0.3.0 — 2026-10-11

**Added**
- Phase 3: mission boards, AI air, persistent pilot records.

## 0.2.0 — 2026-10-11

**Added**
- Phase 2: supply economy (convoys, airlifts, aircraft stock) and the generated mission.

## 0.1.0 — 2026-10-11

**Added**
- Phase 1: the core war loop on Caucasus (nodes, platoons, assaults, captures, live bubble, saves).
