-- ============================================================================
-- CTLD integration tests: the real vendor/ctld/CTLD.lua running on the DCS
-- mock, driven through CTLD's own API (the calls its F10 menu makes).
--   python tools/run_lua.py tests/test_ctld.lua
-- ============================================================================

local passed, failed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1; print("  ok   " .. name)
  else failed = failed + 1; print("  FAIL " .. name .. (detail and (" - " .. tostring(detail)) or "")) end
end

dofile(DCC_ROOT .. "/tests/dcs_mock.lua")
dofile(DCC_ROOT .. "/tests/ctld_shim.lua")
MOCK.writedir = (arg[1] or "/tmp") .. "/dcc_ctld_" .. tostring(os.time()) .. "/"
os.execute('mkdir -p "' .. MOCK.writedir .. '"')
local TH = DCC_THEATERS.Caucasus
MOCK.buildAirbases(TH)
MOCK.addTemplates()
-- the generated mission's FARP pads (2 per town and side, 1.5 km east / west of the town)
for _, n in ipairs(TH.nodes) do
  if n.kind == "town" then
    local p = coord.LLtoLO(n.lat, n.lon, 0)
    for _, sfx in ipairs({ "", "_2" }) do
      MOCK.addFarp("DCC_FARP_" .. n.id .. "_blue" .. sfx, p.x + 1500, p.z + (sfx == "" and 0 or 60), 2)
      MOCK.addFarp("DCC_FARP_" .. n.id .. "_red" .. sfx, p.x - 1500, p.z + (sfx == "" and 0 or 60), 1)
    end
  end
end

-- what the mission's first DO SCRIPT does, then CTLD.lua itself
ctld = { dontInitialize = true }
local loaded, lerr = pcall(dofile, DCC_ROOT .. "/vendor/ctld/CTLD.lua")
for _, f in ipairs({ "dcc_persist", "dcc_dcs", "dcc_dcs_supply", "dcc_dcs_ops", "dcc_dcs_intel", "dcc_dcs_radar",
                     "dcc_dcs_world", "dcc_dcs_jtac", "dcc_dcs_public", "dcc_dcs_air", "dcc_dcs_ground",
                     "dcc_dcs_ctld", "dcc_dcs_ext_air", "dcc_dcs_ext_ground", "dcc_dcs_ext2", "dcc_dcs_ext3", "dcc_dcs_ext4", "dcc_dcs_ext5", "dcc_dcs_armoury", "dcc_dcs_slots", "dcc_main" }) do
  dofile(DCC_ROOT .. "/src/" .. f .. ".lua")
end

local errors = 0
DCC.util.log = function(fmt, ...)
  local msg = string.format(fmt, ...)
  if msg:find("ERROR") then errors = errors + 1; print("    " .. msg) end
end
local ctldErrors = 0
local baseInfo = env.info
env.info = function(m)
  if tostring(m):find("%[ERROR%]") then ctldErrors = ctldErrors + 1; print("    " .. m)
  elseif MOCK.ctldVerbose then print("    " .. m) end
end

print("Start-up")
check("CTLD.lua loads under Lua 5.1", loaded, lerr)
DCC.start()
local B, war = DCC.dcs, DCC.warObj
local BLUE, RED = 2, 1
check("CTLD integrated", B.ctldActive == true)
local zm, tm, cm = CTLDZoneManager.getInstance(), CTLDTroopManager.getInstance(), CTLDCrateManager.getInstance()
check("CTLD's JTAC switched off", ctld.gs("JTAC_LIMIT_BLUE") == 0 and ctld.gs("JTAC_dropEnabled") == false)
local jtacCrates = #cm:getJTACDescriptors(BLUE) + #cm:getJTACDescriptors(RED)
check("no JTAC crates on offer", jtacCrates == 0, jtacCrates)
local jtacTroops = 0
for _, t in ipairs(tm._templates) do if (t.jtac or 0) > 0 then jtacTroops = jtacTroops + 1 end end
check("no JTAC troop teams", jtacTroops == 0, jtacTroops)
local supplyDesc = cm:findDescriptorByWeight(DCC.config.ctld.supplyWeight)
check("a Supply crate in CTLD's catalogue", supplyDesc and supplyDesc.dccSupply == true)

print("Zones follow the bases")
local kz = zm:getLogisticZone("Kutaisi")
check("Kutaisi (BLUE) has a BLUE logistic zone", kz and kz.coalition == BLUE)
local tz = zm:getTroopZone("Kutaisi")
check("...and a BLUE troop pickup zone", tz and tz.coalition == BLUE and tz:hasPickup())
local rz = zm:getLogisticZone(war:nodeName("sochi"))
check("Sochi (RED) has a RED zone", rz and rz.coalition == RED)
-- v0.56 (beta 3 Nov): "air assault: no troops to pick up" - a helicopter spawned on a town's FARP pad
-- was 1.5 km from the town, outside its 600 m troop zone
local gz = zm:getTroopZone(war:nodeName("gori") .. " FARP")
local gpad = MOCK.airbases["DCC_FARP_gori_blue"].p
check("v0.56: a troop pickup zone on the own FARP pads of a town", gz and gz.coalition == BLUE and gz:hasPickup()
  and math.abs((gz.position or gz.point or gz.center or { x = 0 }).x - gpad.x) < 100)
check("...and a logistic zone there (crates)", zm:getLogisticZone(war:nodeName("gori") .. " FARP") ~= nil)

-- a player helicopter on the ground at Kutaisi
local kp = B.nodePos.kutaisi
local heli = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x + 100, kp.z, "Pedro", true)
local p = B.players[heli:getName()]
MOCK.advance(5)                                      -- CTLD builds menus on its own scheduler
check("the pilot is registered", p ~= nil)
local cargoMenu, ctldMenu, missions = false, false, false
for _, item in ipairs(MOCK.groupMenus[p.gid] or {}) do
  if item.name == "Cargo" then cargoMenu = true end
  if item.name == "Missions" then missions = true end
  if tostring(item.name):find("CTLD") then ctldMenu = true end
end
check("no DCC Cargo submenu, the Missions menu is still there", not cargoMenu and missions)
check("CTLD built its own menu for the helicopter", ctldMenu)
-- v0.37 (9-player test): "no option to create supply crates" - CTLD's Supply category was buried pages deep
local function countCrates() local n = 0; for _ in pairs(cm.crates or {}) do n = n + 1 end; return n end
local items = table.concat(MOCK.menuItems(p.gid), " | ")
check("v0.37: Missions > Supply crate for every CTLD transport", items:find("Supply crate (", 1, true) ~= nil)
local suK, c0 = war.state.nodes.kutaisi.supply, countCrates()
MOCK.click(p.gid, "Supply crate (")
check("...a supply crate beside the helicopter, charged to the base", countCrates() == c0 + 1
  and war.state.nodes.kutaisi.supply < suK, countCrates() - c0)
-- v0.58 (C-130 with two players): the crate menu belongs to the aircraft - a lost record is picked up again
local hname = heli:getName()
B.players[hname] = nil
MOCK.click(p.gid, "Supply crate (")
check("v0.58: crate menu after the campaign lost the record: crate beside it, record back",
  countCrates() == c0 + 2 and B.players[hname] ~= nil, countCrates() - c0)
p = B.players[hname]
local fighter = MOCK.spawnPlayer(BLUE, "F-16C_50", kp.x + 400, kp.z, "Jet")
MOCK.advance(1)
local fp = B.players[fighter:getName()]
check("...not for a fighter", not table.concat(MOCK.menuItems(fp.gid), " | "):find("Supply crate (", 1, true))
for k, c in pairs(cm.crates or {}) do if c.descriptor and c.descriptor.dccSupply then cm:destroyCrate(k) end end

print("Crates cost supply")
local ns = war.state.nodes.kutaisi
ns.supply = 50
local crate = cm:spawnCrate(supplyDesc, { x = kp.x + 120, y = 0, z = kp.z }, BLUE, heli:getName(), "menu_ctld")
check("crate requested at Kutaisi", crate ~= nil)
check("Kutaisi paid 10 SU", math.abs(ns.supply - 40) < 0.01, ns.supply)
ns.supply = 5
local none = cm:spawnCrate(supplyDesc, { x = kp.x + 130, y = 0, z = kp.z }, BLUE, heli:getName(), "menu_ctld")
check("a dry base refuses the crate", none == nil and math.abs(ns.supply - 5) < 0.01)
ns.supply = 50

print("Supply crate delivered")
-- a friendly town to fly it to
local dest
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "blue" and id ~= "kutaisi" and war.T.nodes[id].kind == "town" then dest = id; break end
end
cm:loadCrate(crate.crateName, heli)
check("crate on board", crate:isOnGround() == false)
local dp = B.nodePos[dest]
heli.x, heli.z = dp.x + 200, dp.z
local before = war.state.nodes[dest].supply
local farpSU = war.state.nodes[dest].farpSU or 0
cm:unloadCrate(crate.crateName, { x = dp.x + 210, y = 0, z = dp.z }, "menu_ctld")
check("unloaded at an own base: supply delivered", war.state.nodes[dest].supply > before,
  before .. " -> " .. war.state.nodes[dest].supply)
check("...towards a FARP at the town", (war.state.nodes[dest].farpSU or 0) > farpSU or war:farpAt(dest))
check("...and the crate is used up", cm:getCrateByName(crate.crateName) == nil)
check("counted as a helicopter delivery (completes LOGISTICS)", war.state.stats.delivered.blue >= DCC.config.ctld.supplyCrateSU)

print("Supply delivery: message, map and shelves at once (v0.63)")
-- beta 13 Nov: RHINO's airdrop at Khashuri - "delivered", but the F10 map showed the old numbers for up to 5 min,
-- the message did not say where the supply went, and one crate CTLD placed at 0,0 was lost without a word
local draws, rd = 0, B.draw
B.draw = function(...) draws = draws + 1; return rd(...) end
local c2 = cm:spawnCrate(supplyDesc, { x = kp.x + 140, y = 0, z = kp.z }, BLUE, heli:getName(), "menu_ctld")
local c3 = cm:spawnCrate(supplyDesc, { x = kp.x + 160, y = 0, z = kp.z }, BLUE, heli:getName(), "menu_ctld")
B.ctldCrateDown(c2, { x = dp.x + 300, y = 0, z = dp.z })
local msg = MOCK.texts[#MOCK.texts]
check("the message says where the supply went", msg:find("Supply crate delivered to " .. war:nodeName(dest) .. ":", 1, true)
  ~= nil and (msg:find("FARP", 1, true) or msg:find("to the base", 1, true) or msg:find("supply full", 1, true)) ~= nil, msg)
B.ctldCrateDown(c3, { x = dp.x + 320, y = 0, z = dp.z })
MOCK.advance(3)
check("the F10 map is redrawn within seconds, once for the whole drop", draws == 1, draws)
local c4 = cm:spawnCrate(supplyDesc, { x = dp.x + 400, y = 0, z = dp.z }, BLUE, nil, "crate_spawn")
local sup4 = war.state.nodes[dest].supply
local farp4 = war:farpStock(dest)
c4.position = { x = 6, y = -3, z = 0 }                    -- what CTLD reported for crate 1
check("a crate CTLD places at 0,0 is found where it really is", B.ctldCrateDown(c4, c4.position) == true
  and (war.state.nodes[dest].supply > sup4 or war:farpStock(dest) > farp4 or msg ~= MOCK.texts[#MOCK.texts]))
local lost = { crateName = "nowhere", descriptor = supplyDesc, coalition = BLUE, position = { x = 6, y = -3, z = 0 } }
check("...and one with no position at all is reported lost", B.ctldCrateDown(lost, lost.position) == false
  and MOCK.texts[#MOCK.texts]:find("lost in the drop", 1, true) ~= nil, MOCK.texts[#MOCK.texts])
B.draw = rd

print("Large supply crates: 25 and 50 SU for the larger aircraft (v0.80)")
;(function()
  local d25 = cm:findDescriptorByWeight(DCC.config.ctld.bigSupplyCrates[1].weight)
  local d50 = cm:findDescriptorByWeight(DCC.config.ctld.bigSupplyCrates[2].weight)
  check("25 and 50 SU supply crates exist in CTLD", d25 and d25.dccSU == 25 and d50 and d50.dccSU == 50)
  check("...50 kg per SU, like the 10 SU crate", math.floor(d50.weight / 50 + 0.5) == math.floor(supplyDesc.weight / 10 + 0.5))
  local hook = MOCK.spawnPlayer(BLUE, "CH-47Fbl1", kp.x + 300, kp.z + 40, "BigLift", true)
  local hp = B.players[hook:getName()]
  local huey = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x + 320, kp.z - 40, "SmallLift", true)
  local up = B.players[huey:getName()]
  local hookMenu = table.concat(MOCK.menuItems(hp.gid), " | ")
  local hueyMenu = table.concat(MOCK.menuItems(up.gid), " | ")
  check("the Chinook's menu: 10, 25 and 50 SU crates", hookMenu:find("Supply crate (10 SU)", 1, true)
    and hookMenu:find("Supply crate (25 SU)", 1, true) and hookMenu:find("Supply crate (50 SU)", 1, true) and true or false, hookMenu)
  check("...the Huey's: only 10 SU", hueyMenu:find("Supply crate (10 SU)", 1, true) ~= nil
    and not hueyMenu:find("(50 SU)", 1, true) and not hueyMenu:find("(25 SU)", 1, true), hueyMenu)
  local kns = war.state.nodes.kutaisi
  kns.supply = 200
  local c50 = cm:spawnCrate(d50, { x = kp.x + 330, y = 0, z = kp.z + 40 }, BLUE, hook:getName(), "menu_ctld")
  check("a Chinook requests a 50 SU crate: the base pays 50 SU", c50 ~= nil and math.abs(kns.supply - 150) < 0.01, kns.supply)
  local s0 = kns.supply
  local refused = cm:spawnCrate(d50, { x = kp.x + 340, y = 0, z = kp.z - 40 }, BLUE, huey:getName(), "menu_ctld")
  check("...a Huey cannot request one (CTLD's own menu too), and pays nothing", refused == nil and kns.supply == s0)
  cm:loadCrate(c50.crateName, huey)
  check("...nor load one inside", c50:isOnGround() == true
    and tostring(MOCK.texts[#MOCK.texts]):find("too big for the UH-1H", 1, true) ~= nil, MOCK.texts[#MOCK.texts])
  cm:loadCrate(c50.crateName, hook)
  check("the Chinook loads it", c50:isOnGround() == false)
  local dns = war.state.nodes[dest]
  dns.supply = 0
  local farp0 = war:farpStock(dest)
  hook.x, hook.z = dp.x + 200, dp.z
  cm:unloadCrate(c50.crateName, { x = dp.x + 210, y = 0, z = dp.z }, "menu_ctld")
  local got = (dns.supply or 0) + (war:farpStock(dest) - farp0)
  check("unloaded at an own base: 50 SU delivered", math.abs(got - 50) < 0.6, got)
  hook.x, hook.z = kp.x + 300, kp.z + 40              -- back at Kutaisi (the base where the crate is ordered pays)
  local c25 = cm:spawnCrate(d25, { x = kp.x + 350, y = 0, z = kp.z }, BLUE, hook:getName(), "menu_ctld")
  check("a 25 SU crate costs 25 SU", c25 ~= nil and math.abs(kns.supply - (s0 - 25)) < 0.01, kns.supply)
  B.ctldSupplyCrate(hook:getName(), 50)
  local by = tostring(MOCK.texts[#MOCK.texts])
  check("the Chinook's 50 SU menu item gives a 50 SU crate (passed through every menu wrapper)",
    by:find("Supply crate (50 SU) is beside you", 1, true) ~= nil, by)
  B.ctldSupplyCrate(huey:getName(), 50)
  check("the Huey asking for 50 SU by menu is told which aircraft can", tostring(MOCK.texts[#MOCK.texts]):find("needs a Chinook", 1, true) ~= nil,
    MOCK.texts[#MOCK.texts])
  dns.supply = 50
end)()

print("C-130 airdrop: delivered where the crate lands, parachute stays (v0.74)")
-- beta 24 Nov: RHINO's drop at Khashuri - each crate counted the moment it left the ramp and was deleted, so the
-- parachutes vanished in mid-air; two crates had no position yet and were "lost"
local function airdrop(x, z)
  local c = cm:spawnCrate(supplyDesc, { x = x, y = 0, z = z }, BLUE, nil, "crate_spawn")
  local st = c.dcsStatic or StaticObject.getByName(c.crateName)
  st.y = 600                                               -- under its parachute, 600 m up
  c.state, c.fromParachute, c.position = CTLDCrate.STATE.FALLING, true, nil
  cm:_publish("OnCrateUnloaded", { crate = c, crateName = c.crateName, coalition = BLUE, descriptor = c.descriptor,
    method = "dcs_native", timestamp = 0 })
  return c, st
end
local supD, farpD = war.state.nodes[dest].supply, war:farpStock(dest)
local fall, fst = airdrop(dp.x + 500, dp.z)
MOCK.advance(5)
check("released in flight: not delivered while it falls", war.state.nodes[dest].supply == supD
  and war:farpStock(dest) == farpD and not B.crateDone[fall.crateName])
check("...and the crate (its parachute) is still there", fst.alive == true)
fst.y = 0
MOCK.advance(2)
check("touched down at the town: delivered", B.crateDone[fall.crateName] == true
  and (war.state.nodes[dest].supply > supD or war:farpStock(dest) > farpD))
check("...and it stays on the ground for a while", fst.alive == true)
local supOnce = war.state.nodes[dest].supply + war:farpStock(dest)
cm:unpackCrate(fall.crateName, nil)                       -- CTLD's own touchdown + auto-unpack
B.crateDownOnce(fall, { x = dp.x + 500, y = 0, z = dp.z })
check("...counted once, however CTLD reports the landing", war.state.nodes[dest].supply + war:farpStock(dest) == supOnce)
MOCK.advance(DCC.config.ctld.dropKeepSec + 2)
check("...then cleared after dropKeepSec", fst.alive ~= true)
local far, farSt = airdrop(dp.x + 500, dp.z)
farSt.x = dp.x + (DCC.config.ctld.dropKm + 2) * 1000      -- drifted far from the town
supD = war.state.nodes[dest].supply + war:farpStock(dest)
farSt.y = 0
MOCK.advance(3)
check("one that lands away from any base is not delivered", war.state.nodes[dest].supply + war:farpStock(dest) == supD)

print("Troops: pick up, reinforce")
DCC.config.ctld.baseTroops.enabled = false   -- the garrison rule (v0.80 pools have their own test below)
heli.x, heli.z = kp.x + 100, kp.z
local std = tm:_findTemplate("Standard Group")
local n0 = #ns.platoons
local okEmbark = tm:embarkFromTroopZone(heli, tz, std)
check("troops board at Kutaisi", okEmbark == true)
check("one platoon left the garrison", #ns.platoons == n0 - 1, #ns.platoons)
check("...and rides with the pilot", #p.troops == 1 and war.state.carried[p.troops[1]] ~= nil)
local pid1 = p.troops[1]
heli.x, heli.z = dp.x + 200, dp.z
local d0 = #war.state.nodes[dest].platoons
check("unloaded at an own town", tm:disembark(heli) == true)
check("the platoon joins that garrison", #war.state.nodes[dest].platoons == d0 + 1 and war.state.platoons[pid1].node == dest)
check("nothing left on board", #p.troops == 0 and war.state.carried[pid1] == nil)

print("Troops: air assault")
heli.x, heli.z = kp.x + 100, kp.z
tm:embarkFromTroopZone(heli, tz, std)
local pid2 = p.troops[1]
local enemy
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "red" and war.T.nodes[id].kind == "town" then enemy = id; break end
end
local ep = B.nodePos[enemy]
heli.x, heli.z = ep.x + 300, ep.z
tm:disembark(heli)
local assault
for _, mv in pairs(war.state.moves) do if mv.airAssault and mv.to == enemy then assault = mv end end
check("unloaded at an enemy town: air assault", assault ~= nil and war.state.platoons[pid2].move == assault.id)

print("Troops: in the field")
heli.x, heli.z = kp.x + 100, kp.z
tm:embarkFromTroopZone(heli, tz, std)
local pid3 = p.troops[1]
heli.x, heli.z = kp.x + 30000, kp.z + 30000          -- nowhere near a base
tm:disembark(heli)
local fieldName = next(B.ctld.field)
check("troops in the field are tracked", fieldName ~= nil and B.ctld.field[fieldName][1] == pid3)
check("...still counted as carried", war.state.carried[pid3] ~= nil)
check("picked up again from the field", tm:embarkFromField(heli) == true and #p.troops == 1 and p.troops[1] == pid3)
check("...no longer in the field", B.ctld.field[fieldName] == nil)
tm:disembark(heli)
fieldName = next(B.ctld.field)
MOCK.killGroup(fieldName)
B.ctldPollField()
check("killed in the field: platoon lost", war.state.platoons[pid3] == nil and B.ctld.field[fieldName] == nil)

print("Big lifts")
heli.x, heli.z = kp.x + 100, kp.z
local big = tm:_findTemplate("3x - Standard Groups")
while #ns.platoons > 2 do war:destroyPlatoon(ns.platoons[#ns.platoons]) end
check("a base with 1 platoon to spare refuses a 3-platoon lift", tm:embarkFromTroopZone(heli, tz, big) == false and #ns.platoons == 2)
for _ = 1, 4 do war:newPlatoon("blue", "MECH_PLT", "kutaisi") end
local chinook = MOCK.spawnPlayer(BLUE, "CH-47Fbl1", kp.x + 150, kp.z, "Hank", true)
local pc = B.players[chinook:getName()]
local okBig = tm:embarkFromTroopZone(chinook, tz, big)
check("a Chinook takes 3 platoons for '3x - Standard Groups'", okBig and #pc.troops == 3 and #ns.platoons == 3,
  tostring(okBig) .. " " .. #pc.troops)

print("Helicopter lost with troops")
tm:embarkFromTroopZone(heli, tz, std)
local pid4 = p.troops[1]
MOCK.fire({ id = world.event.S_EVENT_DEAD, initiator = heli })
heli.alive = false
MOCK.fire({ id = world.event.S_EVENT_CRASH, initiator = heli })
check("platoon lost with the helicopter", pid4 ~= nil and war.state.platoons[pid4] == nil and war.state.carried[pid4] == nil)

print("Capture moves the zones")
local town = dest
war.state.nodes[town].side = "red"
B.opsPoll()
local tzz = zm:getLogisticZone(war:nodeName(town))
check("captured town: its zone now RED", tzz and tzz.coalition == RED)
war.state.nodes[town].side = "blue"
B.opsPoll()

print("Troop pools at every base (v0.80)")
;(function()
  -- team: the carriers' rule at every base - 10 platoons, one back at a time, full again after 12 h
  DCC.config.ctld.baseTroops.enabled = true
  local pool = DCC.config.ctld.baseTroops.pool
  local garrison = #ns.platoons
  check("a base's pool starts full (10)", war:baseTroopsLeft("kutaisi") == pool and pool == 10)
  local hb = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x + 120, kp.z + 20, "PoolHuey", true)
  local pb = B.players[hb:getName()]
  check("troops board from the pool", tm:embarkFromTroopZone(hb, tz, std) == true and #pb.troops == 1
    and war:baseTroopsLeft("kutaisi") == pool - 1)
  check("...the garrison stays as it was", #ns.platoons == garrison)
  local pl = war.state.platoons[pb.troops[1]]
  check("...a new BLUE platoon of the base, carried", pl and pl.side == "blue" and war.state.carried[pb.troops[1]] ~= nil)
  war.state.baseTroops.kutaisi.n = 0
  war.state.baseTroops.kutaisi.tick = war.state.tick
  local hb2 = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x + 140, kp.z - 20, "PoolHuey2", true)
  check("an empty pool says no, and when the next platoon is ready", tm:embarkFromTroopZone(hb2, tz, std) == false
    and tostring(MOCK.texts[#MOCK.texts]):find("next is ready in", 1, true) ~= nil, MOCK.texts[#MOCK.texts])
  local per = DCC.config.ctld.baseTroops.refillHours * 3600 / DCC.config.tickSeconds / pool
  war.state.tick = war.state.tick + math.ceil(per)
  check("...one platoon back after 72 min", war:baseTroopsLeft("kutaisi") == 1)
  war.state.tick = war.state.tick + math.ceil(per * pool)
  check("...full after 12 h, never more than 10", war:baseTroopsLeft("kutaisi") == pool)
  -- captured: the new owner starts empty
  local other
  for _, id in ipairs(war.T.order) do
    if id ~= "kutaisi" and war.state.nodes[id].side == "blue" and war.T.nodes[id].kind ~= "carrier" then other = id; break end
  end
  check("another base: full pool", war:baseTroopsLeft(other) == pool)
  war.state.nodes[other].side = "red"
  check("...captured by RED: its pool starts empty", war:baseTroopsLeft(other) == 0)
  war.state.nodes[other].side = "blue"
  war:baseTroopsLeft(other)
  B.pickupKey = {}
  B.drawPickupZones()
  local labels = {}
  for _, m in pairs(MOCK.marks) do
    if m.kind == "text" and tostring(m.args[6]):find("^PICKUP Kutaisi") then labels[#labels + 1] = m.args[6] end
  end
  check("the map shows the pool: \"PICKUP Kutaisi - troops: 10/10\"", table.concat(labels, "|"):find("PICKUP Kutaisi - troops: 10/10", 1, true) ~= nil,
    table.concat(labels, "|"))
end)()

print("Troops from the carriers (v0.78)")
;(function()
  -- team: pick up troops from the LHA and CVN - a pool of 10 per ship, refilled over 12 h
  local lha
  for _, sh in ipairs(war.theater.naval) do if sh.id == "lha" then lha = sh end end
  local sp = { x = kp.x - 60000, z = kp.z - 20000 }
  coalition.addGroup(80, Group.Category.SHIP, { name = "DCC_NAVAL_lha", units = {
    { name = "DCC_NAVAL_lha_1", type = "LHA_Tarawa", x = sp.x, y = sp.z } } })
  B.naval = B.naval or {}
  B.naval.lha = { group = "DCC_NAVAL_lha", side = "blue", leg = 0, start = { x = sp.x, y = 0, z = sp.z }, turned = 0 }
  B.ctldSyncShipZones()
  local rec = B.ctld.ships.lha
  local sz = rec and zm:getTroopZone(rec.trz)
  check("a CTLD troop zone rides the LHA", sz ~= nil and B.ctld.shipZone[rec.name] == "lha" and sz.coalition == BLUE)
  local pool = DCC.config.ctld.shipTroops.pool
  check("...with a pool of 10 platoons", war:shipTroopsLeft("lha") == pool and pool == 10)
  local huey = MOCK.spawnPlayer(BLUE, "UH-1H", sp.x + 50, sp.z, "Deckhand", true)
  local hp = B.players[huey:getName()]
  local okShip = tm:embarkFromTroopZone(huey, sz, std)
  check("troops board on the LHA", okShip == true and #hp.troops == 1 and war:shipTroopsLeft("lha") == pool - 1,
    tostring(okShip) .. " " .. #hp.troops .. " " .. war:shipTroopsLeft("lha"))
  local pl = war.state.platoons[hp.troops[1]]
  check("...a new BLUE platoon, carried by the pilot", pl and pl.side == "blue" and war.state.carried[hp.troops[1]] ~= nil)
  local hook = MOCK.spawnPlayer(BLUE, "CH-47Fbl1", sp.x + 80, sp.z, "DeckChinook", true)
  check("a Chinook takes 3", tm:embarkFromTroopZone(hook, sz, big) == true and war:shipTroopsLeft("lha") == pool - 4)
  war.state.shipTroops.lha.n = 0
  war.state.shipTroops.lha.tick = war.state.tick
  local h2 = MOCK.spawnPlayer(BLUE, "UH-1H", sp.x + 60, sp.z + 30, "LateHuey", true)
  local refused = tm:embarkFromTroopZone(h2, sz, std) == false
  check("an empty ship says no, and when the next platoon is ready", refused
    and tostring(MOCK.texts[#MOCK.texts]):find("next is ready in", 1, true) ~= nil, MOCK.texts[#MOCK.texts])
  local perTicks = DCC.config.ctld.shipTroops.refillHours * 3600 / DCC.config.tickSeconds / pool
  war.state.tick = war.state.tick + math.ceil(perTicks)
  check("...one platoon back after refillHours / pool (72 min)", war:shipTroopsLeft("lha") == 1, war:shipTroopsLeft("lha"))
  war.state.tick = war.state.tick + math.ceil(perTicks * pool)
  check("...full again after 12 h, never more than 10", war:shipTroopsLeft("lha") == pool)
  local red = MOCK.spawnPlayer(RED, "Mi-8MT", sp.x + 40, sp.z - 40, "Ivan", true)
  check("RED cannot take troops from the LHA", tm:embarkFromTroopZone(red, sz, std) == false and war:shipTroopsLeft("lha") == pool)
  -- v0.78 (team: highlight the pickup zones): drawn while a troop-lift pilot of the side is up
  check("troop lift types: Huey, Chinook, Hercules - not the Apache", B.ctldTroopsOk({ type = "UH-1H" })
    and B.ctldTroopsOk({ type = "CH-47Fbl1" }) and B.ctldTroopsOk({ type = "C-130J-30" })
    and not B.ctldTroopsOk({ type = "AH-64D_BLK_II" }))
  local function pickupMarks(coal)
    local txt, circ = {}, 0
    for _, m in pairs(MOCK.marks) do
      if m.coal == coal and m.kind == "text" and tostring(m.args[6]):find("^PICKUP ") then txt[#txt + 1] = m.args[6] end
      if m.coal == coal and m.kind == "circle" and m.args[3][1] == DCC.config.colours.pickup[1]
         and m.args[3][3] == DCC.config.colours.pickup[3] then circ = circ + 1 end
    end
    return txt, circ
  end
  B.pickupKey = {}
  B.drawPickupZones()
  local txt, circ = pickupMarks(BLUE)
  local all = table.concat(txt, "\n")
  check("pickup zones drawn for BLUE: bases with troops to spare", all:find("PICKUP Kutaisi - troops: ", 1, true) ~= nil, all)
  check("...the FARP pads", all:find(" FARP - troops: ", 1, true) ~= nil)
  check("...and the LHA with its pool", all:find("PICKUP LHA-1 Tarawa - troops: 10/10", 1, true) ~= nil)
  check("...a cyan circle for each", circ == #txt and circ > 0, circ .. "/" .. #txt)
  local rtxt = pickupMarks(RED)
  check("...RED's own zones for RED's Mi-8, never BLUE's", not table.concat(rtxt, "\n"):find("Tarawa", 1, true)
    and not table.concat(rtxt, "\n"):find("Kutaisi", 1, true))
  local nMarks = 0
  for _ in pairs(MOCK.marks) do nMarks = nMarks + 1 end
  B.drawPickupZones()
  local nAfter = 0
  for _ in pairs(MOCK.marks) do nAfter = nAfter + 1 end
  check("...redrawn only when something changes", nAfter == nMarks)
  local h3 = MOCK.spawnPlayer(BLUE, "UH-1H", sp.x + 30, sp.z - 30, "Huey3", true)
  tm:embarkFromTroopZone(h3, sz, std)
  B.drawPickupZones()
  check("...a pickup updates the count", table.concat(pickupMarks(BLUE), "\n"):find("Tarawa - troops: 9/10 (next in", 1, true) ~= nil)
  local realOk = B.ctldTroopsOk
  B.ctldTroopsOk = function() return false end
  B.drawPickupZones()
  check("no troop-lift pilot up: the zones go", #pickupMarks(BLUE) == 0)
  B.ctldTroopsOk = realOk
  war.state.naval.lha.status = "sunk"
  B.ctldSyncShipZones()
  check("sunk: the pickup zone goes", B.ctld.ships.lha == nil and zm:getTroopZone(rec.trz) == nil)
  war.state.naval.lha.status = "up"
  B.naval.lha = nil
end)()

print("FOB and AA systems")
local ed = EventDispatcher.getInstance()
local town2
for _, id in ipairs(war.T.order) do                 -- v0.44: towns start as FARPs; test one without
  if war.state.nodes[id].side == "blue" and war.T.nodes[id].kind == "town" and id ~= town then
    war.state.nodes[id].farp = nil; break
  end
end
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "blue" and war.T.nodes[id].kind == "town" and not war:farpAt(id) then town2 = id; break end
end
local tp = B.nodePos[town2]
ed:publish("OnFOBDeployed", { fob = { fobId = 1, name = "FOB #1", coalitionId = BLUE },
  position = { x = tp.x + 1500, y = 0, z = tp.z } })
check("FOB next to a town: the town is a FARP", war:farpAt(town2))
ed:publish("OnFOBDestroyed", { fob = { fobId = 1, name = "FOB #1", coalitionId = BLUE }, position = tp })
check("FOB destroyed: FARP gone", not war:farpAt(town2))
local f0 = ns.fort
ns.fort = 0
ed:publish("OnAASystemDeployed", { systemName = "HAWK", groupName = "x", coalition = BLUE,
  position = { x = kp.x + 800, y = 0, z = kp.z } })
check("AA system at an own base: dug in one level", ns.fort == 1)

print("Crate vehicles join the base")
local function unpackAt(unitType, x, z)
  local d = cm:findDescriptorByUnitType(unitType)
  local before = {}
  for n in pairs(MOCK.groups) do before[n] = true end
  cm:_spawnUnpacked(d, { x = x, y = 0, z = z }, BLUE, 80, nil)
  for n in pairs(MOCK.groups) do if not before[n] then return d, n end end
  return d, nil
end
local np = #ns.platoons
local abrams, ag = unpackAt("M-1 Abrams", kp.x + 400, kp.z)
local newest = war.state.platoons[ns.platoons[#ns.platoons]]
check("an Abrams unpacked at Kutaisi joins its garrison", #ns.platoons == np + 1 and newest.role == "ARMOR_PLT")
check("...at the strength its crates paid for (4 crates = 0.67)", math.abs(newest.health - 40 / 60) < 0.01, newest.health)
check("the CTLD vehicle stays a minute", ag and MOCK.groups[ag] ~= nil)
MOCK.advance(DCC.config.ctld.joinDelay + 5)
check("...then leaves the map (it is in the garrison now)", MOCK.groups[ag] == nil)
local np2 = #ns.platoons
local _, fg = unpackAt("M1043 HMMWV Armament", kp.x + 30000, kp.z + 30000)
check("unpacked in the field: stays a CTLD unit, no platoon", #ns.platoons == np2 and fg and MOCK.groups[fg] ~= nil)
local bat = war:batteries("blue")
local nb = #bat
local supA = ns.supply
unpackAt("M-109", kp.x + 500, kp.z)
check("v0.80: artillery off - a howitzer unpacked at a base adds no battery, its load becomes supply",
  #bat == nb and nb == 0 and ns.supply > supA, #bat .. " batteries, " .. supA .. " -> " .. ns.supply)
DCC.config.ground.artillerySides.blue = true          -- the old rule, for a server that turns artillery back on
unpackAt("M-109", kp.x + 520, kp.z)
check("...with artillery on: a new artillery battery there", #bat == nb + 1 and bat[#bat].node == "kutaisi")
DCC.config.ground.artillerySides.blue = false
ns.supply = 10
local sup0 = ns.supply
unpackAt("M 818", kp.x + 600, kp.z)
check("an ammo truck unpacked at a base: its load becomes supply", ns.supply > sup0, sup0 .. " -> " .. ns.supply)
-- a whole vehicle carried by a Chinook and set down at an own base
local npv = #ns.platoons
coalition.addGroup(80, Group.Category.GROUND, { name = "CTLD_VEH_test", units = { { name = "CTLD_VEH_test",
  type = "M1045 HMMWV TOW", x = kp.x + 300, y = kp.z + 300 } } })
ed:publish("OnVehicleUnloaded", { dcsUnitObject = MOCK.groups["CTLD_VEH_test"].units[1], vehicleType = "M1045 HMMWV TOW",
  position = { x = kp.x + 300, y = 0, z = kp.z + 300 } })
check("a vehicle flown in whole joins the garrison too", #ns.platoons == npv + 1)

print("Chinooks carry light vehicles only")
local caps = ctld.gs("capabilitiesByType")["CH-47Fbl1"]
local wv = DCC.config.ctld.wholeVehicles
check("BLUE Chinook: only the Humvees", table.concat(caps.loadableVehiclesBLUE, ",") == table.concat(wv.blue, ","),
  table.concat(caps.loadableVehiclesBLUE, ","))
check("RED: the UAZ only (BRDM-2, Tigr, BTR-D are ~7-8 t)", table.concat(caps.loadableVehiclesRED, ",") == "UAZ-469")
check("UAZ and Tigr in CTLD's crate list for RED", cm:findDescriptorByTypeName("UAZ-469") ~= nil
  and cm:findDescriptorByTypeName("Tigr_233036") ~= nil)
local wts = ctld.gs("groundVehicleWeights")
check("CTLD knows the real weights (Tigr 7.2 t, too heavy for a Mi-8)", wts["Tigr_233036"] == 7200 and wts["UAZ-469"] == 1600)

print("Vehicles into an air assault")
local enemy2
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "red" and war.T.nodes[id].kind == "town" and id ~= enemy then enemy2 = id; break end
end
local e2 = B.nodePos[enemy2]
coalition.addGroup(80, Group.Category.GROUND, { name = "CTLD_VEH_raid", units = { { name = "CTLD_VEH_raid",
  type = "M1043 HMMWV Armament", x = e2.x + 400, y = e2.z } } })
ed:publish("OnVehicleUnloaded", { dcsUnitObject = MOCK.groups["CTLD_VEH_raid"].units[1], vehicleType = "M1043 HMMWV Armament",
  position = { x = e2.x + 400, y = 0, z = e2.z } })
local raid
for _, mv in pairs(war.state.moves) do if mv.airAssault and mv.to == enemy2 and mv.side == "blue" then raid = mv end end
check("a Humvee set down at an enemy town attacks it", raid ~= nil and #raid.platoons == 1)
check("...and stays on the map to fight", MOCK.groups["CTLD_VEH_raid"] ~= nil)
-- troops landed at the same town join the same assault
local heli2 = MOCK.spawnPlayer(BLUE, "UH-1H", kp.x + 120, kp.z, "Rita", true)
for _ = 1, 3 do war:newPlatoon("blue", "MECH_PLT", "kutaisi") end
tm:embarkFromTroopZone(heli2, tz, std)
heli2.x, heli2.z = e2.x + 300, e2.z
tm:disembark(heli2)
local n = 0
for _, mv in pairs(war.state.moves) do if mv.airAssault and mv.to == enemy2 and mv.side == "blue" then n = n + 1 end end
check("troops landed there fight in the same assault", n == 1 and raid and #raid.platoons == 2, raid and #raid.platoons)

print("Engineers and minefields")
local kitDesc
for _, list in pairs(ctld.gs("spawnableCrates")) do
  for _, c in ipairs(list) do if c.dccBridge then kitDesc = c end end
end
check("a Bridge kit crate in CTLD's catalogue", kitDesc ~= nil)
war:bridgeDown("kutaisi", "zestaponi")
local ka, kb = B.nodePos.kutaisi, B.nodePos.zestaponi
local bpos = { x = (ka.x + kb.x) / 2, z = (ka.z + kb.z) / 2 }
war.bridges = { { a = "kutaisi", b = "zestaponi", pos = bpos } }
local k1 = cm:spawnCrate(kitDesc, { x = bpos.x + 300, y = 0, z = bpos.z }, BLUE, nil, "crate_spawn")
cm:unpackCrate(k1.crateName, heli2)
check("one kit is not enough", war:roadClosed("kutaisi", "zestaponi"))
cm:spawnCrate(kitDesc, { x = bpos.x + 310, y = 0, z = bpos.z }, BLUE, nil, "crate_spawn")
cm:unpackCrate(k1.crateName, heli2)
check("two kits next to the downed bridge: road reopened", not war:roadClosed("kutaisi", "zestaponi"))
local mf = CTLDSceneManager.getInstance():getModel("mineField")
local layer = MOCK.spawnPlayer(BLUE, "UH-1H", bpos.x + 200, bpos.z, "Sapper", true)
pcall(mf.steps[1].func, { unit = layer })
local mined = false
for k, m in pairs(war.state.mines) do if m.side == "blue" and k:find("kutaisi") then mined = true end end
check("a CTLD minefield next to a road mines that road", mined)

print("FARP kit (Chinook / Mi-8)")
local farpDesc
for _, list in pairs(ctld.gs("spawnableCrates")) do
  for _, c in ipairs(list) do if c.dccFarp then farpDesc = c end end
end
check("a FARP kit crate in CTLD's catalogue", farpDesc ~= nil)
local town
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == "blue" and war:canHaveFarp(id) and not war:farpAt(id) and B.nodePos[id] then
    town = id; break
  end
end
local kpos = B.nodePos.kutaisi
war.state.nodes.kutaisi.supply = 200
local hueyK = MOCK.spawnPlayer(BLUE, "UH-1H", kpos.x + 100, kpos.z, "Kit Huey", true)
local refused = cm:spawnCrate(farpDesc, { x = kpos.x + 120, y = 0, z = kpos.z }, BLUE, hueyK:getName(), "menu_ctld")
check("a Huey cannot load a FARP kit", refused == nil)
local hook = MOCK.spawnPlayer(BLUE, "CH-47Fbl1", kpos.x + 100, kpos.z, "Kit Hook", true)
local s0 = war.state.nodes.kutaisi.supply
local kit = cm:spawnCrate(farpDesc, { x = kpos.x + 130, y = 0, z = kpos.z }, BLUE, hook:getName(), "menu_ctld")
check("a Chinook can, and it costs 30 SU", kit ~= nil and math.abs((s0 - war.state.nodes.kutaisi.supply) - 30) < 0.01,
  s0 - war.state.nodes.kutaisi.supply)
-- unpacked in the middle of nowhere: nothing
kit.position = { x = kpos.x + 90000, y = 0, z = kpos.z + 90000 }
cm:unpackCrate(kit.crateName, hook)
check("far from a town: no FARP", not war:farpAt(town))
local tp = B.nodePos[town]
kit.position = { x = tp.x + 1500, y = 0, z = tp.z }
B.ctldCrateDown(kit, kit.position)
check("set down 1.5 km from " .. town .. ": it is a FARP now", war:farpAt(town) and war.state.nodes[town].farp.how == "kit")
local mk = MOCK.spawnPlayer(BLUE, "Mi-8MT", kpos.x + 100, kpos.z, "Kit Hip", true)
check("a Mi-8 can lift one too", cm:spawnCrate(farpDesc, { x = kpos.x + 140, y = 0, z = kpos.z }, BLUE, mk:getName(),
  "menu_ctld") ~= nil)

print("FARP resupply")
check("a new FARP is full", war:farpStock(town) == DCC.config.world.farpStock)
for _ = 1, 570 do war:farpTick() end
check("v0.64: ...still open after 47.5 h", not war:farpDry(town))
for _ = 1, 7 do war:farpTick() end
check("...and runs dry in 48 h", war:farpDry(town))
war:missionsTick()
local sup
for _, m in pairs(war.state.missions) do if m.type == "FARPSUP" and m.target == town and m.status == "open" then sup = m end end
check("a FARPSUP mission for the dry FARP", sup ~= nil and sup.label:find("DRY", 1, true) ~= nil, sup and sup.label)
B.reconcileFarps()
local fab = Airbase.getByName("DCC_FARP_" .. town .. "_blue")
local fwh = fab and fab:getWarehouse()
local heliN = 0
if fwh then for t, n in pairs(fwh.items or {}) do if not t:find("^weapons") then heliN = heliN + n end end end
check("a dry FARP spawns no helicopters", fwh == nil or heliN == 0, heliN)
local supDesc
for _, list in pairs(ctld.gs("spawnableCrates")) do
  for _, c in ipairs(list) do if c.dccSupply and not c.dccBig then supDesc = c end end   -- the 10 SU crate
end
local sc = cm:spawnCrate(supDesc, { x = tp.x + 800, y = 0, z = tp.z }, BLUE, nil, "crate_spawn")
local townSU = war.state.nodes[town].supply
B.ctldCrateDown(sc, sc.position)
check("a supply crate at the FARP fills the FARP, not the town", war:farpStock(town) == DCC.config.ctld.supplyCrateSU
  and math.abs(war.state.nodes[town].supply - townSU) < 0.01)
MOCK.advance(3)
local heliN2 = 0
if fwh then for t, n in pairs(fwh.items or {}) do if not t:find("^weapons") then heliN2 = heliN2 + n end end end
check("v0.63: ...and its helicopter slots open within seconds (beta: Khashuri 0 slots)", fwh == nil or heliN2 > 0, heliN2)
war:missionsTick()
check("...and completes the FARPSUP mission", war.state.missions[sup.id].status == "done")
B.reconcileFarps()
check("no longer dry", not war:farpDry(town))
local kit2 = cm:spawnCrate(farpDesc, { x = tp.x + 900, y = 0, z = tp.z }, BLUE, nil, "crate_spawn")
B.ctldCrateDown(kit2, kit2.position)
check("a FARP kit at a FARP refills it completely", war:farpStock(town) == DCC.config.world.farpStock)

print("A day of war with CTLD")
for _ = 1, 288 do MOCK.advance(300) end
check("no DCC script errors", errors == 0, errors)
check("no CTLD errors", ctldErrors == 0, ctldErrors)

print(string.format("\n%d passed, %d failed", passed, failed))
DCC_EXIT_CODE = failed == 0 and 0 or 1
