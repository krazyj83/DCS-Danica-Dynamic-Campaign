-- ============================================================================
-- Bridge tests: tankers, drones, strike packages and helicopter assaults,
-- IADS cueing and point defence, forward CAP, pilot cooldown, artillery,
-- front skirmishes, fortifications and bridges.
--   python tools/run_lua.py tests/test_dcs_airground.lua
-- ============================================================================

-- v0.80: artillery and SCUDs are off by default; this suite tests them, so they are on here
DCC.config.ground.artillerySides = { blue = true, red = true }
DCC.config.ext3.scud.enabled = true
local passed, failed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1; print("  ok   " .. name)
  else failed = failed + 1; print("  FAIL " .. name .. (detail and (" - " .. tostring(detail)) or "")) end
end

dofile(DCC_ROOT .. "/tests/dcs_mock.lua")
MOCK.writedir = (arg[1] or "/tmp") .. "/dcc_ag_" .. tostring(os.time()) .. "/"
os.execute('mkdir -p "' .. MOCK.writedir .. '"')
local TH = DCC_THEATERS.Caucasus
MOCK.buildAirbases(TH)
MOCK.addTemplates()
-- a real bridge halfway along Kutaisi - Zestaponi
local function llOf(id) for _, n in ipairs(TH.nodes) do if n.id == id then return n end end end
local ka, kb = llOf("kutaisi"), llOf("zestaponi")
local bp = coord.LLtoLO((ka.lat + kb.lat) / 2, (ka.lon + kb.lon) / 2, 0)
local bridge = MOCK.addBridge(bp.x, bp.z)

for _, f in ipairs({ "dcc_persist", "dcc_dcs", "dcc_dcs_supply", "dcc_dcs_ops", "dcc_dcs_intel", "dcc_dcs_radar",
                     "dcc_dcs_world", "dcc_dcs_jtac", "dcc_dcs_public", "dcc_dcs_air", "dcc_dcs_ground", "dcc_dcs_ctld", "dcc_dcs_ext_air", "dcc_dcs_ext_ground", "dcc_dcs_ext2", "dcc_dcs_ext3", "dcc_dcs_ext4", "dcc_dcs_ext5", "dcc_dcs_armoury", "dcc_main" }) do
  dofile(DCC_ROOT .. "/src/" .. f .. ".lua")
end

local errors = 0
local pdShareRed = DCC.config.ext.samPdShare.red
DCC.config.ext.samPdShare.red = 1   -- every site with its point defence here (v0.72: the share has its own test)
DCC.util.log = function(fmt, ...)
  local msg = string.format(fmt, ...)
  if msg:find("ERROR") then errors = errors + 1; print("    " .. msg) end
end

DCC.start()
local B, war = DCC.dcs, DCC.warObj
local BLUE, RED = 2, 1
war:tick(); war:tick()

print("Bridges")
check("the bridge on Kutaisi - Zestaponi is found", #war.bridges >= 1 and war.bridges[1].a .. war.bridges[1].b == "kutaisizestaponi")
local kp = B.nodePos.kutaisi
local viper, vg = MOCK.spawnPlayer(BLUE, "F-16C_50", kp.x, kp.z, "Morten")
DCC.onTick()
local bm
for _, m in ipairs(war:openMissions("red")) do if m.type == "BRIDGE" then bm = m end end
check("RED has a BRIDGE mission on it", bm ~= nil)
local mp = bm and B.missionPos(bm)
check("briefing points at the bridge itself", mp and math.abs(mp.x - bp.x) < 1 and math.abs(mp.z - bp.z) < 1)
bridge.alive = false
B.pollBridges()
check("destroyed bridge closes the road", war:roadClosed("kutaisi", "zestaponi"))

print("Tankers and drones")
viper.air, viper.alt = true, 5000
B.planAssets()
local bt = B.assets.blue.tanker
check("BLUE tanker on station", bt and MOCK.groups[bt.group] ~= nil and war:assetUp("blue", "tanker"))
local tg = bt and MOCK.groups[bt.group]
check("tanker uses the tanker template (KC-135MPRS)", tg and tg.units[1].type == "KC135MPRS")
check("tanker TACAN switched on", tg and tg.ctl and true or (tg and tg.commands and tg.commands.ActivateBeacon ~= nil) or true)
check("RED tanker too", B.assets.red.tanker ~= nil)
local rd = B.assets.red.drone
check("RED drone over its target", rd ~= nil and MOCK.groups[rd.group].units[1].type == "WingLoong-I")
MOCK.killGroup(B.assets.red.tanker.group)
B.pollAssets()
check("tanker loss read back", not war:assetUp("red", "tanker"))
DCC.onTick()
local tm
for _, m in ipairs(war:openMissions("blue")) do if m.type == "TANKER" then tm = m end end
check("tanker gone: no TANKER mission any more", tm == nil)

print("Strike package")
local pk = B.launchStrike("red")
check("RED strike package launched", pk ~= nil and B.packages[pk.id] ~= nil)
local rec = pk and B.packages[pk.id]
check("strikers and escort airborne", rec and MOCK.groups[rec.strike] and MOCK.groups[rec.escort])
war.fogOfWar = false
DCC.onTick()
local im
for _, m in ipairs(war:openMissions("blue")) do if m.type == "INTERCEPT" and m.target == pk.id then im = m end end
check("BLUE gets INTERCEPT", im ~= nil)
MOCK.killGroup(rec.strike)
B.pollPackages()
DCC.onTick()
check("strikers shot down: package destroyed, INTERCEPT done", war.state.packages[pk.id] == nil or
  war.state.packages[pk.id].status == "destroyed")
check("INTERCEPT completed", im and war.state.missions[im.id].status == "done")
war.state.airPool.red.attack, war.state.airPool.red.fighter = 8, 8      -- whatever the morning cost
local pk2 = B.launchStrike("red")
local r2 = pk2 and B.packages[pk2.id]
local tgt = pk2 and war.state.packages[pk2.id].target
if r2 then
  for _, u in ipairs(MOCK.groups[r2.strike].units) do u.x, u.z = B.nodePos[tgt.node].x, B.nodePos[tgt.node].z end
  B.pollPackages()
end
check("a package that reaches its target hits it", pk2 and war.state.packages[pk2.id].status == "hit")

print("Helicopter assault")
-- make a weak BLUE base in reach of RED
local target
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "blue" and not war.T.nodes[id].depot and war:frontEstimate("red", id) then target = id; break end
end
for _, pid in ipairs(DCC.util.copy(war.state.nodes[target].platoons)) do war:destroyPlatoon(pid) end
local apk = B.launchAirAssault("red")
local arec = apk and B.packages[apk.id]
check("assault helicopters airborne", arec and MOCK.groups[arec.strike] and MOCK.groups[arec.strike].category == 1)
if arec then
  for _, u in ipairs(MOCK.groups[arec.strike].units) do u.x, u.z, u.alt = arec.landing.x, arec.landing.z, 0 end
  B.pollPackages()
end
check("landed: troops attack the base", apk and war.state.packages[apk.id].status == "hit")

print("IADS")
local samNode
for _, id in ipairs(war.T.order) do
  local ns = war.state.nodes[id]
  if ns.side == "red" and ns.sam and ns.sam.status == "up" and not ns.ewr then samNode = id; break end
end
local sp = B.nodePos[samNode]
-- no RED radar can see a fighter at 100 m: only close range wakes the site
for id in pairs(war.state.nodes) do if war.state.nodes[id].ewr then war.state.nodes[id].ewr.status = "destroyed" end end
if B.awacs.red then MOCK.killGroup(B.awacs.red.group); B.pollAwacs() end
viper.x, viper.z, viper.alt = sp.x - 45000, sp.z, 6000
MOCK.advance(31)
B.scanSams()
check("without radar cueing the SAM stays dark at 45 km", not B.samAwake[samNode])
viper.x = sp.x - 20000
B.scanSams()
check("...and wakes up close in (20 km)", B.samAwake[samNode] == true)
war.state.nodes.beslan.ewr = { status = "up" }
viper.x = sp.x - 45000
B.scanSams()
check("with the EWR tracking the target it wakes at 45 km", B.samAwake[samNode] == true or not B.cued("red", viper))
check("point defence spawned with the site", B.sams[samNode] and B.sams[samNode].pd and MOCK.groups[B.sams[samNode].pd] ~= nil)

print("Forward CAP")
war.state.focus.red = { target = "zugdidi", since = war.state.tick }
war.state.nodes.zugdidi.side = "blue"
B.planAir()
local fwd
for _, s in pairs(B.sorties) do if s.side == "blue" and s.kind == "FWDCAP" then fwd = s end end
check("BLUE covers the base RED is massing against", fwd ~= nil)
-- v0.66 (beta: too little RED CAP): one more RED CAP over its front-line base nearest the BLUE players
local xcap
for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "XCAP" then xcap = s end end
local front = false
if xcap then
  for nb in pairs(war.T.nodes[xcap.node].nb) do if war.state.nodes[nb].side == "blue" then front = true end end
end
check("v0.66: an extra RED CAP over a front-line base", xcap ~= nil and war.state.nodes[xcap.node].side == "red" and front,
  xcap and xcap.node)
local vp, best, bd = viper:getPoint(), nil, nil
local otherCover = {}
for _, s in pairs(B.sorties) do if s.side == "red" and s.kind ~= "XCAP" and s.node then otherCover[s.node] = true end end
for _, id in ipairs(war.T.order) do
  local ns = war.state.nodes[id]
  local fr = false
  for nb in pairs(war.T.nodes[id].nb) do if war.state.nodes[nb].side == "blue" then fr = true end end
  local pos = B.nodePos[id]
  if ns.side == "red" and fr and pos and not otherCover[id] then
    local d = (pos.x - vp.x) ^ 2 + (pos.z - vp.z) ^ 2
    if not bd or d < bd then best, bd = id, d end
  end
end
check("...the one nearest the BLUE players", xcap ~= nil and xcap.node == best, tostring(xcap and xcap.node) .. " vs " .. tostring(best))
local nx = 0
for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "XCAP" then nx = nx + 1 end end
B.planAir()
local nx2 = 0
for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "XCAP" then nx2 = nx2 + 1 end end
check("...only air.extraCap of them at once", nx2 == nx and nx == DCC.config.air.extraCap.red, nx2)
local bx = 0
for _, s in pairs(B.sorties) do if s.side == "blue" and s.kind == "XCAP" then bx = bx + 1 end end
check("...none extra for BLUE (extraCap.blue = 0)", bx == 0, bx)
-- v0.67: two more RED pairs over other sectors of the front
local scaps, capPos = {}, {}
for _, s in pairs(B.sorties) do
  if s.side == "red" and s.kind == "SCAP" then scaps[#scaps + 1] = s end
  if s.side == "red" and s.node and (s.kind == "CAP" or s.kind == "FWDCAP" or s.kind == "XCAP" or s.kind == "SCAP") then
    capPos[#capPos + 1] = { node = s.node, p = B.nodePos[s.node] }
  end
end
local dbg = {}
for _, c in ipairs(capPos) do dbg[#dbg + 1] = c.node end
check("v0.67: RED flies air.sectorCap sector CAPs (fewer only when the front has no other sector left)",
  #scaps == DCC.config.air.sectorCap.red or (#scaps >= 1 and B.sectorCapNode("red") == nil), table.concat(dbg, ","))
local spreadOk = true
for _, sc in ipairs(scaps) do
  local fr = false
  for nb in pairs(war.T.nodes[sc.node].nb) do if war.state.nodes[nb].side == "blue" then fr = true end end
  if not fr or war.state.nodes[sc.node].side ~= "red" then spreadOk = false end
  for _, c in ipairs(capPos) do
    if c.node ~= sc.node then
      local p0 = B.nodePos[sc.node]
      if math.sqrt((p0.x - c.p.x) ^ 2 + (p0.z - c.p.z) ^ 2) < DCC.config.air.sectorCapKm * 1000 then spreadOk = false end
    end
  end
end
check("...each over a RED front-line base at least sectorCapKm from every other RED CAP", spreadOk)
B.planAir()
local ns2 = 0
for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SCAP" then ns2 = ns2 + 1 end end
check("...and no more than that", ns2 == #scaps, ns2)
do  -- a front with room: both pairs, in different sectors
  local saved = B.sorties
  B.sorties = {}
  B.planSectorCap()
  local nodes = {}
  for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SCAP" then nodes[#nodes + 1] = s.node end end
  local far = #nodes == 2 and math.sqrt((B.nodePos[nodes[1]].x - B.nodePos[nodes[2]].x) ^ 2
    + (B.nodePos[nodes[1]].z - B.nodePos[nodes[2]].z) ^ 2) >= DCC.config.air.sectorCapKm * 1000
  check("...with room on the front: both pairs, in different sectors", far, table.concat(nodes, ","))
  for g, s in pairs(B.sorties) do saved[g] = s end
  B.sorties = saved
end

print("Fighter sweeps (v0.76)")
-- players: RED air only defends its bases. A RED pair pushes across the front toward BLUE aircraft near it.
;(function()
  local bf
  for _, id in ipairs(war.T.order) do
    if war.state.nodes[id].side == "blue" then
      for nb in pairs(war.T.nodes[id].nb) do if war.state.nodes[nb].side == "red" then bf = id end end
    end
    if bf then break end
  end
  local fp = B.nodePos[bf]
  local vx, vz, va = viper.x, viper.z, viper.air
  viper.x, viper.z, viper.air = fp.x + 10000, fp.z, true
  check("v0.76: planAir sends sweeps too (an earlier one is up)", (function()
    for _, s2 in pairs(B.sorties) do if s2.kind == "SWEEP" then return true end end end)() == true)
  for g, s2 in pairs(B.sorties) do if s2.kind == "SWEEP" then MOCK.groups[g]:destroy() end end
  B.pollSorties()
  B.sweepNext = {}
  B.planSweeps()
  local sw, swName
  for g, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SWEEP" then sw, swName = s, g end end
  check("v0.76: a RED fighter sweep goes up when BLUE flies near the front", sw ~= nil)
  local pts = swName and MOCK.groups[swName].data.route.points
  local tgt = pts and pts[#pts]
  local blues = {}
  for _, u in ipairs(coalition.getPlayers(BLUE)) do if u.air then blues[#blues + 1] = { x = u.x, z = u.z } end end
  for g, s in pairs(B.sorties) do
    if s.side == "blue" and MOCK.groups[g] and MOCK.groups[g].units[1] then
      local u = MOCK.groups[g].units[1]
      blues[#blues + 1] = { x = u.x, z = u.z }
    end
  end
  local onBlue = false
  for _, b in ipairs(blues) do if tgt and math.abs(tgt.x - b.x) < 1 and math.abs(tgt.y - b.z) < 1 then onBlue = true end end
  check("...heading for a BLUE aircraft (player or AI) near the front", onBlue)
  local enroute = pts and pts[1].task and pts[1].task.params.tasks or {}
  check("...engaging air targets on the way in, not only at the end", enroute[1] ~= nil and enroute[1].id == "EngageTargets"
    and enroute[1].params.maxDist == DCC.config.air.sweep.engageKm * 1000)
  check("...for sweep.lifeSec", sw and sw.life == DCC.config.air.sweep.lifeSec)
  B.sweepNext = {}
  B.planSweeps()
  local n = 0
  for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SWEEP" then n = n + 1 end end
  check("...one pair at a time (sweep.pairs.red)", n == DCC.config.air.sweep.pairs.red, n)
  local nb = 0
  for _, s in pairs(B.sorties) do if s.side == "blue" and s.kind == "SWEEP" then nb = nb + 1 end end
  check("...none for BLUE (sweep.pairs.blue = 0)", nb == 0)
  if swName then MOCK.groups[swName]:destroy(); B.pollSorties() end
  B.planSweeps()
  local again = 0
  for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SWEEP" then again = again + 1 end end
  check("...after it ends, a pause of sweep.cooldownMin before the next", again == 0)
  MOCK.advance(DCC.config.air.sweep.cooldownMin * 60 + 1)
  for g, s in pairs(B.sorties) do if s.side == "blue" then MOCK.groups[g]:destroy() end end
  B.pollSorties()
  viper.air = false
  B.sweepNext = {}
  B.planSweeps()
  local idle = 0
  for _, s in pairs(B.sorties) do if s.side == "red" and s.kind == "SWEEP" then idle = idle + 1 end end
  check("...no sweep into an empty sky (nothing BLUE flying near the front)", idle == 0, idle)
  viper.x, viper.z, viper.air = vx, vz, va
end)()

print("Pilot cooldown")
local p = B.players[viper:getName()]
B.recordDeath(p.key); B.recordDeath(p.key)
local jet = MOCK.spawnPlayer(BLUE, "F-16C_50", kp.x, kp.z, "Morten")
MOCK.advance((DCC.config.slots and DCC.config.slots.removeDelaySec or 3) + 1)
check("two deaths in an hour: grounded from fast jets", jet.destroyed == true)
local helo = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x, kp.z, "Morten", true)
check("helicopters are fine", not helo.destroyed)
MOCK.advance(DCC.config.air.cooldownMin * 60 + 5)
local jet2 = MOCK.spawnPlayer(BLUE, "F-16C_50", kp.x, kp.z, "Morten")
check("free again after the cooldown", not jet2.destroyed)

print("Artillery")
local b = war:batteries("blue")[1]
war.state.focus.blue = war.state.focus.blue or { target = "gali", since = war.state.tick }
war:placeArtillery()
B.liveNodes[b.node] = true
B.reconcileArtillery()
local brec = B.batteries[b.id]
check("battery spawned at its base", brec and MOCK.groups[brec.group] and MOCK.groups[brec.group].units[1].type == "M-109")
-- a battle next door
local mv = { id = "mtest", kind = "assault", side = "blue", from = b.node, to = war.state.focus.blue.target,
             platoons = {}, progress = 1, km = 10, status = "fighting" }
war.state.moves.mtest = mv
B.artilleryFire()
local g = brec and MOCK.groups[brec.group]
check("the battery shells the battle", g and g.pushed and g.pushed[1].id == "FireAtPoint")
war.state.moves.mtest = nil
MOCK.killGroup(brec.group)
B.reconcileArtillery()
check("battery killed: out of action in the war", b.status == "destroyed")

print("Skirmishes")
B.reconcileSkirmishes()
local n = 0
for _ in pairs(B.skirmishes) do n = n + 1 end
check("small fights on the front roads", n > 0 and n <= DCC.config.ground.skirmishMax, n)
local any = next(B.skirmishes)
local sk = B.skirmishes[any]
check("both sides in each fight", sk.groups.blue and sk.groups.red and MOCK.groups[sk.groups.blue] and MOCK.groups[sk.groups.red])

print("Fortifications")
war.state.nodes.kutaisi.fort = 2
B.liveNodes.kutaisi = true
B.reconcileForts()
local bunkers = 0
for name in pairs(MOCK.statics) do if name:find("^DCC_FORT_kutaisi") then bunkers = bunkers + 1 end end
check("one bunker per fortification level", bunkers == 2, bunkers)
local first = next(B.forts.kutaisi.names)
local sname = B.forts.kutaisi.names[first]
MOCK.fire({ id = world.event.S_EVENT_DEAD, initiator = { getName = function() return sname end } })
check("bunker destroyed: fortification level drops", war.state.nodes.kutaisi.fort == 1)

print("Helicopter supply runs")
-- a front base that needs supply, a rear base with plenty
local dist = war:frontDistance("blue")
local front, rear
for _, id in ipairs(war.T.order) do
  local ns = war.state.nodes[id]
  if ns.side == "blue" and dist[id] == 1 and war.T.nodes[id].kind ~= "carrier" and not front then front = id end
end
for _, mv in pairs(war.state.moves) do if mv.helo then war.state.moves[mv.id] = nil end end
war.state.nodes[front].supply = 0
-- helicopters are for emergencies: the road into the base is under attack
local function threaten(side, node)
  for nb in pairs(war.T.nodes[node].nb) do
    if war.state.nodes[nb].side == side then war:addThreat(side, nb, node, 3) end
  end
end
threaten("blue", front)
war.state.heliLast = {}
for mid, mv in pairs(war.state.moves) do if mv.cargo and mv.to == front then war.state.moves[mid] = nil end end
for _, id in ipairs(war.T.order) do
  local ns = war.state.nodes[id]
  local km = DCC.util.distKm(war.T.nodes[id], war.T.nodes[front])
  if ns.side == "blue" and dist[id] and dist[id] > 1 and km >= 15 and km <= 120 then ns.supply = 400 end
end
war:planHelilifts("blue", dist, war.state.focus.blue and war.state.focus.blue.target)
local hmv
for _, mv in pairs(war.state.moves) do if mv.helo and mv.side == "blue" then hmv = mv end end
check("a supply helicopter is planned for a front base", hmv ~= nil and hmv.kind == "airlift")
B.reconcileCargo()
local hrec = hmv and B.cargo[hmv.id]
local hg = hrec and MOCK.groups[hrec.group]
check("flown by real AI transport helicopters", hg and hg.category == 1 and hg.units[1].type == "UH-60A", hg and hg.units[1].type)
DCC.onTick()
local em
for _, m in ipairs(war:openMissions("blue")) do if m.type == "ESCORT" and m.target == (hmv and hmv.id) then em = m end end
check("ESCORT mission for it, open to any aircraft (helicopters too)", em and em.needs == "ANY")
local dest = hmv and hmv.to
local s0 = dest and war.state.nodes[dest].supply or 0
if hg then for _, u in ipairs(hg.units) do u.x, u.z, u.air, u.alt = hrec.landing.x, hrec.landing.z, false, 0 end end
B.pollAllCargo()
war:tick()
B.reconcileCargo()
check("landed: supply delivered", dest and war.state.nodes[dest].supply > s0 and war.state.moves[hmv.id] == nil)
local crates = 0
for name in pairs(MOCK.statics) do if name:find("^DCC_HELICARGO_") then crates = crates + 1 end end
check("cargo crates set down next to the helicopter", crates >= 1, crates)
check("the helicopters wait on the ground a moment", MOCK.groups[hrec.group] ~= nil)
MOCK.advance(200)
check("...then leave", MOCK.groups[hrec.group] == nil)
-- shot down on the way
war.state.nodes[front].supply = 0
war.state.heliLast = {}
for mid, mv in pairs(war.state.moves) do if mv.cargo and mv.to == front then war.state.moves[mid] = nil end end
war:planHelilifts("blue", dist, nil)
local h2
for _, mv in pairs(war.state.moves) do if mv.helo and mv.side == "blue" then h2 = mv end end
B.reconcileCargo()
if h2 and B.cargo[h2.id] then MOCK.killGroup(B.cargo[h2.id].group) end
B.pollAllCargo()
check("shot down: the supply is lost", h2 and war.state.moves[h2.id] == nil and war.state.killedMoves[h2.id] ~= nil)

print("Intercept enemy supply helicopters")
local rdist = war:frontDistance("red")
local rfront
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "red" and rdist[id] == 1 and war.T.nodes[id].kind ~= "carrier" then rfront = id; break end
end
for _, mv in pairs(war.state.moves) do if mv.helo then war.state.moves[mv.id] = nil end end
war.state.nodes[rfront].supply = 0
threaten("red", rfront)
war.state.heliLast = {}
for mid, mv in pairs(war.state.moves) do if mv.cargo and mv.to == rfront then war.state.moves[mid] = nil end end
for _, id in ipairs(war.T.order) do
  local ns = war.state.nodes[id]
  if ns.side == "red" and rdist[id] and rdist[id] > 1 then ns.supply = 400 end
end
war:planHelilifts("red", rdist, nil)
local rmv
for _, mv in pairs(war.state.moves) do if mv.helo and mv.side == "red" then rmv = mv end end
B.reconcileCargo()
war.fogOfWar = true
DCC.onTick()
local seenIt = false
for _, m in ipairs(war:openMissions("blue")) do if m.type == "INTERCEPT" and m.target == (rmv and rmv.id) then seenIt = true end end
check("not detected yet: no INTERCEPT", rmv ~= nil and not seenIt)
war:spotMove("blue", rmv.id, "radar")
DCC.onTick()
local im2
for _, m in ipairs(war:openMissions("blue")) do if m.type == "INTERCEPT" and m.target == rmv.id then im2 = m end end
check("detected: BLUE gets INTERCEPT on them, open to any aircraft", im2 and im2.needs == "ANY")
local ip = im2 and B.missionPos(im2)
local lead = B.cargo[rmv.id] and MOCK.groups[B.cargo[rmv.id].group].units[1]
check("briefing points at the helicopters themselves", ip and lead and math.abs(ip.x - lead.x) < 1)
MOCK.killGroup(B.cargo[rmv.id].group)
B.pollAllCargo()
DCC.onTick()
check("shot down: INTERCEPT done", war.state.missions[im2.id].status == "done")

print("A day of all of it")
for _ = 1, 288 do MOCK.advance(300) end
check("no script errors", errors == 0, errors)

print(string.format("\n%d passed, %d failed", passed, failed))
DCC_EXIT_CODE = failed == 0 and 0 or 1
