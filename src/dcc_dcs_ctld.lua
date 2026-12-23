-- ============================================================================
-- Danica Dynamic Campaign - DCS bridge: VEAF CTLD v2 as the helicopter
-- logistics layer.  Load after dcc_dcs_ground.lua, before dcc_main.lua.
-- ----------------------------------------------------------------------------
-- The mission loads CTLD.lua (with ctld.dontInitialize = true) before our
-- bundle. When CTLD is there, this module
--   * configures it: no ME zones or pilot-name lists, CTLD's JTAC switched
--     off (ours does CAS), and a "Supply crate" added to the crate list;
--   * gives every own base a CTLD pickup (troops) and logistic (crates)
--     zone, and moves them to the other side when the base is captured;
--   * makes crates cost the base's supply (refused when the base is dry);
--   * turns CTLD actions into war-model events:
--       supply crate unloaded at an own base   -> supply delivered (LOGISTICS)
--       FOB built next to a town               -> the town gets a FARP
--       AA system set up next to an own base   -> base dug in one level
--       vehicle unpacked / set down at own base -> joins the garrison as a
--                                                 platoon (artillery: a battery,
--                                                 trucks: their load as supply)
--       troops picked up at a base             -> a platoon leaves the garrison
--       troops unloaded at an own base         -> reinforcement
--       troops unloaded at an enemy base       -> air assault
--       troops unloaded in the field           -> tracked; lost if killed
--       helicopter lost with troops on board   -> platoon lost
--   * removes our own F10 "Cargo" menu (CTLD's menu replaces it).
-- Without CTLD in the mission nothing here runs and the old Cargo menu stays.
-- ============================================================================

DCC = DCC or {}
local B = DCC.dcs
local U = DCC.util

B.ctld = { zones = {}, zoneNode = {}, field = {}, hooked = false }

local function CC() return DCC.config.ctld end
local function ok(fn, ...) local s, r = pcall(fn, ...); if s then return r end end
local function sideOf(coal) return coal == 2 and "blue" or (coal == 1 and "red" or nil) end
local function coalOf(side) return side == "blue" and 2 or 1 end
local function say(unit, text)
  local g = unit and ok(unit.getGroup, unit)
  local gid = g and ok(g.getID, g)
  if gid then trigger.action.outTextForGroup(gid, text, 12) end
end
local function playerOf(uname) return uname and B.players[uname] end

function B.ctldPresent()
  return DCC.config.ctld.enabled ~= false and type(CTLDConfig) == "table" and type(ctld) == "table"
    and type(ctld.initialize) == "function" and type(CTLDZoneManager) == "table"
end

-- ===========================================================================
-- 1. Configuration (before ctld.initialize)
-- ===========================================================================
local function isJtacGroup(g)
  return type(g) == "table" and (tonumber(g.jtac) or 0) > 0
end

function B.ctldConfigure()
  local cfg = CTLDConfig.get()
  cfg:load()                                         -- idempotent; parses the default YAML
  local set = function(k, v) cfg:setSetting(k, v) end
  -- our missions have no ME zones or named transport slots: every helicopter
  -- type CTLD knows can lift, and zones come from the bases (section 2)
  set("troopZones", {})
  set("logisticUnits", {})
  set("transportPilotNames", {})
  set("wpZones", {})
  set("aiZones", {})
  set("extractableGroups", {})
  -- troops come out of base garrisons only (a CTLD FOB or FARP is not a barracks)
  set("troopPickupAtFOB", false)
  set("troopPickupAtFARP", false)
  -- our JTAC handles CAS; CTLD's JTACs (crates, drones, JTAC troops) are off
  set("JTAC_LIMIT_BLUE", 0)
  set("JTAC_LIMIT_RED", 0)
  set("JTAC_dropEnabled", false)
  local groups = {}
  for _, g in ipairs(ctld.gs("loadableGroups") or {}) do
    if not isJtacGroup(g) then groups[#groups + 1] = g end
  end
  set("loadableGroups", groups)
  local crates = {}
  for cat, list in pairs(ctld.gs("spawnableCrates") or {}) do
    local keep = {}
    for _, c in ipairs(list) do
      if not c.isJTAC then keep[#keep + 1] = c end
    end
    if #keep > 0 then crates[cat] = keep end
  end
  -- RED's light vehicles (BLUE has its Humvees already): the UAZ flies whole, the Tigr in crates
  local cv = crates["Combat Vehicles"] or {}
  local have = {}
  for _, c in ipairs(cv) do have[c.unit] = true end
  if not have["Tigr_233036"] then
    cv[#cv + 1] = { unit = "Tigr_233036", desc = "Tigr - recon", weight = 1000.13, cratesRequired = 2, side = 1 }
  end
  if not have["UAZ-469"] then
    cv[#cv + 1] = { unit = "UAZ-469", desc = "UAZ - light", weight = 1000.14, cratesRequired = 1, side = 1 }
  end
  crates["Combat Vehicles"] = cv
  -- the supply crate: never unpacked; unloaded at an own base it is supply
  crates["Supply"] = { { unit = "DCC_SUPPLY", desc = string.format("Supply crate (%d SU)", CC().supplyCrateSU),
                         weight = CC().supplyWeight, cratesRequired = 1, dccSupply = true, dccSU = CC().supplyCrateSU } }
  -- v0.80: 25 / 50 SU for the larger aircraft only; the base pays what the crate holds
  local bigOnly = {}
  for _, t in ipairs(CC().bigCrateTypes or {}) do bigOnly[t] = true end
  for _, bc in ipairs(CC().bigSupplyCrates or {}) do
    table.insert(crates["Supply"], { unit = "DCC_SUPPLY", desc = string.format("Supply crate (%d SU, large aircraft)", bc.su),
      weight = bc.weight, cratesRequired = 1, dccSupply = true, dccSU = bc.su, dccBig = true,
      dccOnly = bigOnly, dccOnlyMsg = string.format("The %d SU supply crate needs a Chinook, Mi-8 or C-130J.", bc.su),
      dccCharge = bc.su / CC().crateSU })
  end
  set("spawnableCrates", crates)
  local weights = ctld.gs("groundVehicleWeights") or {}
  for t, kg in pairs(CC().vehicleWeights or {}) do weights[t] = kg end
  set("groundVehicleWeights", weights)
  -- whole vehicles in a helicopter or transport: light vehicles only (no APCs, no tanks)
  local wv = CC().wholeVehicles or {}
  for _, caps in pairs(ctld.gs("capabilitiesByType") or {}) do
    if type(caps) == "table" and caps.loadableVehiclesBLUE then caps.loadableVehiclesBLUE = U.copy(wv.blue or {}) end
    if type(caps) == "table" and caps.loadableVehiclesRED then caps.loadableVehiclesRED = U.copy(wv.red or {}) end
  end
end

-- ===========================================================================
-- 2. Zones follow base ownership
-- ===========================================================================
local function zoneRadius(id)
  return (B.war.T.nodes[id].kind == "airbase") and CC().zoneRadiusAirbaseM or CC().zoneRadiusM
end

function B.ctldSyncZones()
  local zm = CTLDZoneManager.getInstance()
  local war = B.war
  for _, id in ipairs(war.T.order) do
    local ns, kind = war.state.nodes[id], war.T.nodes[id].kind
    local side = ns.side
    local want = (side == "blue" or side == "red") and kind ~= "carrier" and B.nodePos[id] and coalOf(side) or nil
    local have = B.ctld.zones[id]
    if have and have.coal ~= want then
      for _, n in ipairs({ have.name, have.farp }) do
        ok(zm.unregisterLogistic, zm, n)
        ok(zm.unregisterTroopZone, zm, n)
        B.ctld.zoneNode[n] = nil
      end
      B.ctld.zones[id] = nil
      have = nil
    end
    if want and not have then
      local p = B.nodePos[id]
      local pt = { x = p.x, y = land.getHeight({ x = p.x, y = p.z }), z = p.z }
      local name = war:nodeName(id)
      ok(zm.registerFOBAsLogistic, zm, name, pt, zoneRadius(id), want)
      ok(zm.registerFOBAsTroopZone, zm, name, pt, zoneRadius(id), want)
      B.ctld.zones[id] = { name = name, coal = want }
      B.ctld.zoneNode[name] = id
      -- v0.56: the town's FARP pads (1.5 km out) get their own zone, so a helicopter spawned there can load
      -- troops and crates of that town
      local padName = war:canHaveFarp(id) and B.farpPadNames and B.farpPadNames(id, side)[1]
      local pad = padName and ok(Airbase.getByName, padName)
      local pp = pad and ok(pad.getPoint, pad)
      if pp then
        local fname = name .. " FARP"
        local fpt = { x = pp.x, y = land.getHeight({ x = pp.x, y = pp.z }), z = pp.z }
        ok(zm.registerFOBAsLogistic, zm, fname, fpt, CC().farpZoneRadiusM, want)
        ok(zm.registerFOBAsTroopZone, zm, fname, fpt, CC().farpZoneRadiusM, want)
        B.ctld.zones[id].farp = fname
        B.ctld.zoneNode[fname] = id
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- v0.78: troop pickup on the carriers (LHA, CVN, Kuznetsov). A CTLD troop zone rides each ship (CTLD anchors it
-- to the ship's group); boarding there takes platoons from the ship's pool (model: War:takeShipTroops).
-- ---------------------------------------------------------------------------
B.ctld.shipZone = B.ctld.shipZone or {}      -- CTLD zoneName -> ship id
B.ctld.ships = B.ctld.ships or {}            -- ship id -> { trz, group }

local function shipZoneName(ship) return (tostring(ship.name):gsub("[^%w]", "")) end

function B.ctldSyncShipZones()
  local war, zm = B.war, CTLDZoneManager.getInstance()
  for _, ship in ipairs(war.theater.naval or {}) do
    local rec = B.ctld.ships[ship.id]
    local nav = B.naval and B.naval[ship.id]
    local gname = nav and nav.group
    local want = gname and war:shipHasTroops(ship.id) and ok(Group.getByName, gname) ~= nil
    if rec and (not want or rec.group ~= gname) then
      ok(zm.removeExtractZone, zm, rec.trz)
      B.ctld.shipZone[rec.name] = nil
      B.ctld.ships[ship.id] = nil
      rec = nil
    end
    if want and not rec then
      local name = shipZoneName(ship)
      local trz = string.format("TRZ_%s_%s_999_nil_0", name, ship.side == "blue" and "B" or "R")
      if ok(zm.createTroopZoneAtObject, zm, gname, trz) then
        local z = ok(zm.getTroopZone, zm, trz)
        if z then z.radius = CC().shipTroops.zoneM or z.radius end
        B.ctld.ships[ship.id] = { trz = trz, group = gname, name = name }
        B.ctld.shipZone[name] = ship.id
        U.log("ship troops: pickup zone on %s (%d platoons)", ship.name, (war:shipTroopsLeft(ship.id)))
      end
    end
  end
end

local baseSync = B.ctldSyncZones
function B.ctldSyncZones()
  baseSync()
  local s, err = pcall(B.ctldSyncShipZones)
  if not s then U.log("ERROR ship troop zones: %s", tostring(err)) end
end

-- The base that pays for a crate requested at this point: our own zone, or
-- the nearest own base behind a FOB.
local function payingNode(pos, side)
  for id, z in pairs(B.ctld.zones) do
    if z.coal == coalOf(side) then
      local p = B.nodePos[id]
      local dx, dz = pos.x - p.x, pos.z - p.z
      if math.sqrt(dx * dx + dz * dz) <= zoneRadius(id) then return id end
    end
  end
  return B.nearestNodeOf(pos, side, CC().fobChargeKm * 1000)
end

-- ===========================================================================
-- 3. Crates
-- ===========================================================================
local function charge(unit, nCrates)
  local side = sideOf(ok(unit.getCoalition, unit))
  local pos = ok(unit.getPoint, unit)
  if not side or not pos then return true end
  local node = payingNode(pos, side)
  if not node then return true end                    -- a mission-maker zone: free
  local su = CC().crateSU * nCrates
  if B.war:takeCrate(node, su) <= 0 then
    say(unit, string.format("%s has no supply to spare (%d SU needed, %d left).", B.war:nodeName(node), su,
      math.floor(B.war.state.nodes[node].supply or 0)))
    return false
  end
  return true, node, su
end

local function refund(node, su)
  if node and su then
    local ns = B.war.state.nodes[node]
    ns.supply = (ns.supply or 0) + su
  end
end

local function isSupply(desc) return type(desc) == "table" and desc.dccSupply == true end
local function crateSU(desc) return (type(desc) == "table" and desc.dccSU) or CC().supplyCrateSU end   -- v0.80

-- v0.80: may this aircraft type carry the large (25 / 50 SU) supply crates inside?
function B.bigCrateOk(typeName)
  for _, t in ipairs(CC().bigCrateTypes or {}) do if t == typeName then return true end end
  return false
end

-- v0.63: where a crate really is. CTLD's record can be empty after a parachute drop (a crate "at" the map's
-- origin was lost), so a position near 0,0 is not taken: then the crate's own DCS object is asked.
local function validPos(p) return type(p) == "table" and p.x and p.z and (math.abs(p.x) > 1000 or math.abs(p.z) > 1000) end
function B.crateRealPos(crate, pos)
  if validPos(pos) then return pos end
  -- v0.74: CTLD's own handle on the crate first (a DCS-native drop), then by name
  local ds = crate and crate.dcsStatic
  local dp = ds and ok(ds.isExist, ds) and ok(ds.getPoint, ds)
  if validPos(dp) then return dp end
  local so = crate and crate.crateName and ok(StaticObject.getByName, crate.crateName)
  local sp = so and ok(so.getPoint, so)
  if validPos(sp) then return sp end
  if crate and validPos(crate.position) then return crate.position end
  return nil
end

-- v0.63: after a delivery the F10 map, the FARP's helicopter slots and that base's shelves are brought up to date
-- at once (not at the next 5 min tick); several crates in one drop are handled together.
function B.afterDelivery(node)
  B.deliveredNodes = B.deliveredNodes or {}
  B.deliveredNodes[node] = true
  if B.deliveryPending then return end
  B.deliveryPending = true
  timer.scheduleFunction(function()
    B.deliveryPending = false
    local nodes = B.deliveredNodes
    B.deliveredNodes = {}
    -- a dry FARP that got supply opens its helicopter slots now (beta 13 Nov: Khashuri had 0 slots)
    if B.reconcileFarps then
      local s, e = pcall(B.reconcileFarps)
      if not s then U.log("ERROR FARP slots after delivery: %s", tostring(e)) end
    end
    if B.restockArmoury then
      for id in pairs(nodes) do
        local s, e = pcall(B.restockArmoury, id)
        if not s then U.log("ERROR restock after delivery: %s", tostring(e)) end
      end
    end
    local s, e = pcall(B.draw)
    if not s then U.log("ERROR redraw after delivery: %s", tostring(e)) end
  end, nil, timer.getTime() + 2)
end

-- What a delivery did, in words: "FARP +10 SU (30/40)" / "FARP full (40/40), +10 SU to the town (85/120)".
local function deliveryText(war, node, farpBefore, supBefore)
  local ns = war.state.nodes[node]
  local parts = {}
  if war:farpAt(node) then
    local st, max = war:farpStock(node), DCC.config.world.farpStock
    local put = st - farpBefore
    if put > 0.01 then parts[#parts + 1] = string.format("FARP +%d SU (%d/%d)", math.floor(put + 0.5), math.floor(st + 0.5), max)
    else parts[#parts + 1] = string.format("FARP full (%d/%d)", math.floor(st + 0.5), max) end
  end
  local d = (ns.supply or 0) - supBefore
  local cap = math.floor(war:supplyCap(node) + 0.5)
  if d > 0.01 then
    parts[#parts + 1] = string.format("+%d SU to the base (%d/%d)", math.floor(d + 0.5), math.floor(ns.supply + 0.5), cap)
  elseif not war:farpAt(node) or #parts == 0 or parts[1]:find("full", 1, true) then
    parts[#parts + 1] = string.format("base supply full (%d/%d)", math.floor((ns.supply or 0) + 0.5), cap)
  end
  return table.concat(parts, ", ")
end

-- A supply crate on the ground near an own base: delivered.
function B.ctldCrateDown(crate, pos)
  if not (crate and isSupply(crate.descriptor)) then return false end
  local side = sideOf(crate.coalition)
  if not side then return false end
  pos = B.crateRealPos(crate, pos)
  if not pos then
    U.log("supply crate %s landed with no position - not delivered", tostring(crate.crateName))
    trigger.action.outTextForCoalition(coalOf(side), "A supply crate was lost in the drop (no landing point).", 10)
    return false
  end
  local node = B.nearestNodeOf(pos, side, CC().dropKm * 1000)
  if not node then return false end
  local war = B.war
  local ns = war.state.nodes[node]
  local farpBefore, supBefore = war:farpStock(node), ns.supply or 0
  war:deliverCrate(side, node, crateSU(crate.descriptor))
  local mgr = CTLDCrateManager.getInstance()
  if crate.fromParachute then
    -- v0.74: a parachuted crate stays where it landed for a while (beta 24 Nov: the parachutes vanished at once)
    local name = crate.crateName
    timer.scheduleFunction(function() ok(mgr.destroyCrate, mgr, name) end, nil, timer.getTime() + (CC().dropKeepSec or 0))
  else
    ok(mgr.destroyCrate, mgr, crate.crateName)
  end
  local what = deliveryText(war, node, farpBefore, supBefore)
  trigger.action.outTextForCoalition(coalOf(side), string.format("Supply crate delivered to %s: %s.",
    war:nodeName(node), what), 10)
  U.log("supply crate %s delivered to %s: %s", tostring(crate.crateName), node, what)
  B.afterDelivery(node)
  return true
end

-- v0.74: a crate is delivered once, whichever way it arrives (unloaded, CTLD's own touchdown and unpack, our watch)
B.crateDone = B.crateDone or {}
function B.crateDownOnce(crate, pos)
  if not crate then return false end
  if crate.crateName and B.crateDone[crate.crateName] then return true end
  local r = B.ctldCrateDown(crate, pos)
  if r and crate.crateName then B.crateDone[crate.crateName] = true end
  return r
end

-- v0.74: a crate under its parachute: watched until it touches the ground (3 m), then delivered there. Lost if it
-- is shot down; after dropWatchSec it counts wherever it is.
function B.watchFallingCrate(crate)
  local t0 = timer.getTime()
  local function step()
    if B.crateDone[crate.crateName] then return nil end
    local p = B.crateRealPos(crate, nil)
    local timeout = timer.getTime() - t0 > (CC().dropWatchSec or 180)
    if p then
      local agl = p.y - (ok(land.getHeight, { x = p.x, y = p.z }) or 0)
      if agl <= 3 or timeout then
        B.crateDownOnce(crate, p)
        return nil
      end
    elseif timeout then
      B.crateDownOnce(crate, nil)
      return nil
    end
    return timer.getTime() + 1
  end
  timer.scheduleFunction(function() local s, e = pcall(step); if not s then U.log("ERROR crate watch: %s", tostring(e)) else return e end end,
    nil, timer.getTime() + 1)
end

-- ===========================================================================
-- 4. Troops
-- ===========================================================================
local function lastInTransit(tm, uname)
  local list = tm._inTransit and tm._inTransit[uname]
  return list and list[#list]
end

local function addToPlayer(uname, pids)
  local p = playerOf(uname)
  if p then for _, pid in ipairs(pids) do p.troops[#p.troops + 1] = pid end end
end

function B.ctldEmbarkFromShip(tm, unit, zone, template, shipId, baseEmbark)
  local war, ship = B.war, nil
  for _, s in ipairs(war.theater.naval or {}) do if s.id == shipId then ship = s end end
  local side = sideOf(unit:getCoalition())
  if not ship or side ~= ship.side then return baseEmbark(tm, unit, zone, template) end   -- CTLD says no
  local want = B.ctldPlatoonsFor(template)
  local left, mins = war:shipTroopsLeft(shipId)
  if left < want then
    say(unit, string.format("%s has %d platoon(s) of troops aboard, you asked for %d.%s", ship.name, left, want,
      mins and string.format(" The next is ready in %d min.", mins) or ""))
    return false
  end
  local home = B.nearestNodeOf(unit:getPoint(), side)
  if not home then return false end
  if not baseEmbark(tm, unit, zone, template) then return false end
  local uname = unit:getName()
  local pids = war:takeShipTroops(side, shipId, want, home, uname) or {}
  local tg = lastInTransit(tm, uname)
  if tg then tg._dccPids = pids end
  addToPlayer(uname, pids)
  local nowLeft = war:shipTroopsLeft(shipId)
  say(unit, string.format("%d platoon(s) of troops aboard from %s (%d left on the ship).", #pids, ship.name, nowLeft))
  return true
end

local function removeFromPlayers(pids)
  for _, p in pairs(B.players) do
    for _, pid in ipairs(pids) do U.removeValue(p.troops, pid) end
  end
end

-- Platoons a CTLD troop template stands for: one per ~10 soldiers.
function B.ctldPlatoonsFor(template)
  return math.max(1, math.floor(((template and template.total) or 10) / 10 + 0.5))
end

local function pickPlatoons(node, n)
  local war = B.war
  local list = war:sortedGarrison(node, false)
  local out = {}
  -- mechanised first (they are the ones that ride), never the last platoon
  for i = #list, 1, -1 do
    if #out < n and #list - #out > 1 and war.state.platoons[list[i]].role == "MECH_PLT" then out[#out + 1] = list[i] end
  end
  for i = #list, 1, -1 do
    local taken = false
    for _, p in ipairs(out) do if p == list[i] then taken = true end end
    if not taken and #out < n and #list - #out > 1 then out[#out + 1] = list[i] end
  end
  return out
end

-- Troops are on the ground at pos (landed, fast-roped or by parachute).
function B.ctldTroopsDown(troopGroup, dcsGroup, pos, side)
  local pids = troopGroup and troopGroup._dccPids
  if not pids or troopGroup._dccDone then return end
  troopGroup._dccDone = true
  removeFromPlayers(pids)
  local war = B.war
  local gname = dcsGroup and ok(dcsGroup.getName, dcsGroup)
  local node = pos and B.nearestNodeOf(pos, nil, CC().dropKm * 1000)
  if node then
    local r = war:dropPlatoons(pids, node, side)
    if r == "reinforced" then
      -- they join the garrison: the bubble spawns them with it from now on
      timer.scheduleFunction(function()
        local g = gname and ok(Group.getByName, gname)
        if g and ok(g.isExist, g) then ok(g.destroy, g) end
      end, nil, timer.getTime() + 60)
      trigger.action.outTextForCoalition(coalOf(side), string.format("Troops landed at %s and joined the garrison.",
        war:nodeName(node)), 10)
    elseif r == "assault" then
      trigger.action.outTextForCoalition(coalOf(side), string.format("Air assault on %s!", war:nodeName(node)), 15)
    end
    return
  end
  if gname then B.ctld.field[gname] = pids         -- out in the field: still carried
  else for _, pid in ipairs(pids) do war:returnCarried(pid) end end   -- counted into an ME objective zone
end

-- Field troops killed -> lost; re-embarked -> handled by the embarkFromField hook.
function B.ctldPollField()
  for gname, pids in pairs(B.ctld.field) do
    local g = ok(Group.getByName, gname)
    local n = 0
    if g and ok(g.isExist, g) then
      for _, u in ipairs(ok(g.getUnits, g) or {}) do if ok(u.isExist, u) then n = n + 1 end end
    end
    if n == 0 then
      for _, pid in ipairs(pids) do B.war:loseCarried(pid) end
      B.ctld.field[gname] = nil
    end
  end
end

-- ===========================================================================
-- 5. Hooks into CTLD
-- ===========================================================================
function B.ctldHook()
  if B.ctld.hooked then return end
  B.ctld.hooked = true
  local TM, CM, VS = CTLDTroopManager, CTLDCrateManager, CTLDVehicleSpawner

  -- troops board at one of our bases: platoons leave the garrison
  local baseEmbark = TM.embarkFromTroopZone
  TM.embarkFromTroopZone = function(self, unit, zone, template)
    -- v0.78: a carrier's troop pool (not a base garrison)
    local shipId = zone and B.ctld.shipZone[zone.zoneName or ""]
    if shipId and B.war then
      local s, r = pcall(B.ctldEmbarkFromShip, self, unit, zone, template, shipId, baseEmbark)
      if not s then U.log("ERROR ship troops: %s", tostring(r)); return false end
      return r
    end
    local node = zone and B.ctld.zoneNode[zone.zoneName or ""]
    if not node or not B.war then return baseEmbark(self, unit, zone, template) end
    local want = B.ctldPlatoonsFor(template)
    if B.war:baseTroopsOn() then
      -- v0.80: the base's own troop pool (10, refilled over 12 h), like the carriers - the garrison stays
      local side = sideOf(unit:getCoalition())
      local left, mins = B.war:baseTroopsLeft(node)
      if left < want then
        say(unit, string.format("%s has %d platoon(s) of troops ready, you asked for %d.%s", B.war:nodeName(node),
          left, want, mins and string.format(" The next is ready in %d min.", mins) or ""))
        return false
      end
      if not baseEmbark(self, unit, zone, template) then return false end
      local uname = unit:getName()
      local pids = B.war:takeBaseTroops(side, node, want, uname) or {}
      local tg = lastInTransit(self, uname)
      if tg then tg._dccPids = pids end
      addToPlayer(uname, pids)
      say(unit, string.format("%d platoon(s) of troops aboard from %s (%d left there).", #pids, B.war:nodeName(node),
        (B.war:baseTroopsLeft(node))))
      return true
    end
    local spare = #B.war.state.nodes[node].platoons - 1
    if spare < want then
      say(unit, string.format("%s cannot spare %d platoon(s) (%d to spare).", B.war:nodeName(node), want,
        math.max(0, spare)))
      return false
    end
    if not baseEmbark(self, unit, zone, template) then return false end
    local uname = unit:getName()
    local pids = pickPlatoons(node, want)
    for _, pid in ipairs(pids) do
      local rec = B.spawned[pid]
      if rec then B.despawn(pid, rec) end
      B.war:carryPlatoon(pid, uname)
    end
    local tg = lastInTransit(self, uname)
    if tg then tg._dccPids = pids end
    addToPlayer(uname, pids)
    return true
  end

  -- every way troops leave a helicopter on the ground ends in deploy()
  local baseDeploy = CTLDTroopGroup.deploy
  CTLDTroopGroup.deploy = function(self, dcsGroup)
    local r = baseDeploy(self, dcsGroup)
    if self._dccPids and B.war then
      local u1 = dcsGroup and ok(function() return dcsGroup:getUnits()[1] end)
      local pos = u1 and ok(u1.getPoint, u1)
      local s, e = pcall(B.ctldTroopsDown, self, dcsGroup, pos, sideOf(self.coalitionId))
      if not s then U.log("ERROR ctld deploy: %s", tostring(e)) end
    end
    return r
  end

  -- picked up again from the field
  local baseField = TM.embarkFromField
  TM.embarkFromField = function(self, unit)
    local coal = unit:getCoalition()
    local before = {}
    for _, n in ipairs((self._droppedGroups or {})[coal] or {}) do before[n] = true end
    local r = baseField(self, unit)
    if r then
      local still = {}
      for _, n in ipairs((self._droppedGroups or {})[coal] or {}) do still[n] = true end
      for n in pairs(before) do
        if not still[n] and B.ctld.field[n] then
          local pids = B.ctld.field[n]
          B.ctld.field[n] = nil
          local tg = lastInTransit(self, unit:getName())
          if tg then tg._dccPids, tg._dccDone = pids, nil end
          addToPlayer(unit:getName(), pids)
        end
      end
    end
    return r
  end

  -- "return troops to base" at one of our zones: back into that garrison
  local baseReturn = TM.returnToTroopZone
  TM.returnToTroopZone = function(self, unit, zone)
    local list = self._inTransit and self._inTransit[unit:getName()] or {}
    local pids = {}
    for _, g in ipairs(list) do for _, pid in ipairs(g._dccPids or {}) do pids[#pids + 1] = pid end end
    local r = baseReturn(self, unit, zone)
    if r and B.war and #pids > 0 then
      local node = zone and B.ctld.zoneNode[zone.zoneName or ""]
      removeFromPlayers(pids)
      if node then B.war:dropPlatoons(pids, node, sideOf(unit:getCoalition()))
      else for _, pid in ipairs(pids) do B.war:returnCarried(pid) end end
    end
    return r
  end

  -- crates cost supply at the base they are requested at
  local baseSpawn = CM.spawnCrate
  CM.spawnCrate = function(self, descriptor, position, coal, spawnedBy, spawnMethod, ...)
    local node, su
    if spawnMethod == "menu_ctld" and spawnedBy and B.war then
      local u = ok(Unit.getByName, spawnedBy)
      if u then
        -- some crates (the FARP kit) are only for the heavy lifters, and cost more
        local only = type(descriptor) == "table" and descriptor.dccOnly
        if only and not only[ok(u.getTypeName, u) or ""] then
          say(u, descriptor.dccOnlyMsg or "This aircraft cannot lift that crate.")
          return nil
        end
        local paid
        paid, node, su = charge(u, (type(descriptor) == "table" and descriptor.dccCharge) or 1)
        if not paid then return nil end
      end
    end
    local crate = baseSpawn(self, descriptor, position, coal, spawnedBy, spawnMethod, ...)
    if not crate then refund(node, su) end
    return crate
  end

  if VS and VS.spawnVehicleForTransport then
    local baseVeh = VS.spawnVehicleForTransport
    VS.spawnVehicleForTransport = function(self, vehicleType, spawner, zone)
      local node, su
      if B.war and spawner then
        local d = ok(CM.findDescriptorByTypeName, CM.getInstance(), vehicleType)
        local paid
        paid, node, su = charge(spawner, d and d.cratesRequired or 1)
        if not paid then return false end
      end
      local r = baseVeh(self, vehicleType, spawner, zone)
      if not r then refund(node, su) end
      return r
    end
  end

  -- v0.80: the large supply crates go inside the larger aircraft only
  local baseLoad = CM.loadCrate
  CM.loadCrate = function(self, crateName, transport)
    local crate = self.crates and self.crates[crateName]
    if crate and isSupply(crate.descriptor) and crate.descriptor.dccBig and transport then
      local tname = ok(transport.getTypeName, transport)
      if not B.bigCrateOk(tname) then
        say(transport, string.format("The %d SU supply crate is too big for the %s - it needs a Chinook, Mi-8 or "
          .. "C-130J. Take the 10 SU crate.", crateSU(crate.descriptor), tostring(tname)))
        return
      end
    end
    return baseLoad(self, crateName, transport)
  end

  -- a supply crate is never unpacked into anything
  local baseUnpack = CM.unpackCrate
  CM.unpackCrate = function(self, crateName, unpacker)
    local crate = self.crates and self.crates[crateName]
    if crate and isSupply(crate.descriptor) then
      if B.crateDone[crateName] then return end
      if not B.crateDownOnce(crate, crate.position) then
        say(unpacker, "Supply crates are delivered by unloading them at a friendly base.")
      end
      return
    end
    return baseUnpack(self, crateName, unpacker)
  end
  -- a crate vehicle stands on the map: does it join a base?
  if CM._dispatchPostSpawn then
    local basePost = CM._dispatchPostSpawn
    CM._dispatchPostSpawn = function(self, desc, gname)
      basePost(self, desc, gname)
      if B.war and desc and not desc.isJTAC and (desc.spawnAs == nil or desc.spawnAs == "GROUND") then
        local g = ok(Group.getByName, gname)
        local u1 = g and ok(function() return g:getUnits()[1] end)
        local side = u1 and sideOf(ok(u1.getCoalition, u1))
        local s, e = pcall(B.ctldVehicleDown, desc, gname, side)
        if not s then U.log("ERROR ctld vehicle: %s", tostring(e)) end
      end
    end
  end

  if CM._spawnUnpacked then
    local baseSU = CM._spawnUnpacked
    CM._spawnUnpacked = function(self, desc, ...)
      if isSupply(desc) then return nil end
      return baseSU(self, desc, ...)
    end
  end
end

-- ===========================================================================
-- 4b. Vehicles unpacked at an own base join its garrison
-- ===========================================================================
-- What a CTLD crate vehicle is in the war: a platoon role, an artillery
-- battery, or (trucks) supply. Support trucks (CTLD crate family 1001.xx) first, then the catalogue's
-- unit lists, then CTLD's crate families (1000.xx combat,
-- 1002 artillery, 1003 short-range AA).
function B.ctldRoleOf(desc, side)
  local t = desc.unit
  local fam = math.floor(tonumber(desc.weight) or 0)
  if fam == 1001 then return "SUPPLY" end              -- trucks: their load, not the truck, counts
  for role, spec in pairs(B.catalog.roles or {}) do
    local s = spec[side] or {}
    for _, list in ipairs({ s.units or {}, s.fallback or {} }) do
      for _, u in ipairs(list) do if u == t then return role end end
    end
  end
  if fam == 1000 then
    if t:find("Abrams") or t:find("T%-%d") or t:find("Leopard") or t:find("LAV") then return "ARMOR_PLT" end
    return "MECH_PLT"
  elseif fam == 1002 then return "ARTY"
  elseif fam == 1003 then return "SHORAD"
  end
  return nil
end

function B.ctldVehicleDown(desc, gname, side)
  local war = B.war
  if not (desc and gname and side) or isSupply(desc) then return end
  local g = ok(Group.getByName, gname)
  local u1 = g and ok(function() return g:getUnits()[1] end)
  local pos = u1 and ok(u1.getPoint, u1)
  local su = (desc.cratesRequired or 1) * CC().crateSU
  local role = B.ctldRoleOf(desc, side)
  local node = pos and B.nearestNodeOf(pos, side, CC().dropKm * 1000)
  if not node then
    -- set down at an ENEMY base: the vehicle attacks it (with any troops landed there)
    local target = pos and B.nearestNodeOf(pos, nil, CC().dropKm * 1000)
    if not target or war.state.nodes[target].side == side then return end
    if role ~= "MECH_PLT" and role ~= "ARMOR_PLT" and role ~= "SHORAD" then return end
    local home = B.nearestNodeOf(pos, side)
    if not home then return end
    local pid = war:newPlatoon(side, role, home)
    war.state.platoons[pid].health = math.min(1, su / CC().platoonSU)
    war:carryPlatoon(pid, "ctld:" .. gname)
    war:dropPlatoons({ pid }, target, side)
    trigger.action.outTextForCoalition(coalOf(side), string.format("%s joins the air assault on %s!",
      tostring(desc.desc or desc.unit), war:nodeName(target)), 12)
    return                                             -- it fights where it stands
  end
  if not role then return end
  local what
  if role == "SUPPLY" then
    war:deliverCrate(side, node, su)
    what = string.format("%s handed its load to %s (+%d SU)", tostring(desc.desc or desc.unit), war:nodeName(node), su)
  elseif role == "ARTY" and not war:artilleryAllowed(side) then
    -- v0.80: artillery is off for this side - the crate's load goes to the base as supply instead
    war:deliverCrate(side, node, su)
    what = string.format("artillery is off in this campaign - %s handed its load to %s (+%d SU)",
      tostring(desc.desc or desc.unit), war:nodeName(node), su)
  elseif role == "ARTY" then
    local list, extra, revived = war:batteries(side), 0, false
    for _, b in ipairs(list) do
      if b.status ~= "up" and not revived then b.status, b.since, b.node, revived = "up", war.state.tick, node, true end
      if b.ctld then extra = extra + 1 end
    end
    if not revived then
      if extra >= CC().maxExtraBatteries then return end   -- enough guns: it stays where it is
      list[#list + 1] = { id = war:newId(side:sub(1, 1) .. "a"), status = "up", node = node, ctld = true }
    end
    what = string.format("an artillery battery at %s", war:nodeName(node))
  else
    local pid = war:newPlatoon(side, role, node)
    war.state.platoons[pid].health = math.min(1, su / CC().platoonSU)
    what = string.format("%s joined the garrison of %s", tostring(desc.desc or desc.unit), war:nodeName(node))
  end
  war:log("ctld_vehicle", side, string.format("%s: %s", side:upper(), what), { node = node })
  trigger.action.outTextForCoalition(coalOf(side), what:sub(1, 1):upper() .. what:sub(2) .. ".", 10)
  -- it is part of the base now: the live bubble spawns it with the garrison
  timer.scheduleFunction(function()
    local gg = ok(Group.getByName, gname)
    if gg and ok(gg.isExist, gg) then ok(gg.destroy, gg) end
  end, nil, timer.getTime() + CC().joinDelay)
end

function B.ctldSubscribe()
  local ed = EventDispatcher.getInstance()
  local function on(name, fn)
    ed:subscribe(name, function(ev) if B.war then local s, e = pcall(fn, ev); if not s then U.log("ERROR ctld %s: %s", name, tostring(e)) end end end)
  end
  on("OnCrateUnloaded", function(ev)
    -- v0.74: released in flight it is still falling - delivered where it lands, not where it left the ramp (beta
    -- 24 Nov: the crate was taken at once and the parachute vanished in mid-air)
    if ev.crate and (ev.crate.state == "falling" or ev.crate.fromParachute) and isSupply(ev.crate.descriptor) then
      B.watchFallingCrate(ev.crate)
    else
      B.crateDownOnce(ev.crate, ev.position)
    end
  end)
  on("OnCrateParachuteLanded", function(ev) B.crateDownOnce(ev.crate, ev.position or (ev.crate and ev.crate.position)) end)
  on("OnTroopsParachuteLanded", function(ev)
    local tg = ev.troops
    local pos = ev.positions and ev.positions[1]
    if tg then B.ctldTroopsDown(tg, ev.spawnedGroup, pos, sideOf(tg.coalitionId)) end
  end)
  -- a whole vehicle carried by a Chinook / Mi-26 and set down at an own base
  on("OnVehicleUnloaded", function(ev)
    local u = ev.dcsUnitObject
    if not u or (ok(u.inAir, u)) then return end
    local g = ok(u.getGroup, u)
    local gname = g and ok(g.getName, g)
    local desc = CTLDCrateManager.getInstance():findDescriptorByUnitType(ev.vehicleType)
    if gname and desc then B.ctldVehicleDown(desc, gname, sideOf(ok(u.getCoalition, u))) end
  end)
  on("OnFOBDeployed", function(ev)
    local side = sideOf(ev.fob and ev.fob.coalitionId)
    local war = B.war
    local node = side and ev.position and B.nearestNodeOf(ev.position, side, CC().fobFarpKm * 1000)
    if node then war:buildFarp(node, side, "fob", { ctld = ev.fob.name }) end
  end)
  on("OnFOBDestroyed", function(ev)
    local war = B.war
    for _, id in ipairs(war.T.order) do
      local ns = war.state.nodes[id]
      if ns.farp and ns.farp.ctld and ev.fob and ns.farp.ctld == ev.fob.name then
        ns.farp = nil
        war:log("farp_lost", ns.side, string.format("The FOB at %s has been destroyed", war:nodeName(id)), { node = id })
      end
    end
  end)
  on("OnAASystemDeployed", function(ev)
    local side = sideOf(ev.coalition)
    local war = B.war
    local node = side and ev.position and B.nearestNodeOf(ev.position, side, CC().aaDefenceKm * 1000)
    if not node then return end
    local ns = war.state.nodes[node]
    local max = DCC.config.ground.fortMax
    if (ns.fort or 0) < max then
      ns.fort, ns.fortSince = (ns.fort or 0) + 1, war.state.tick
      war:log("ctld_aa", side, string.format("%s set up a %s at %s - defences now level %d", side:upper(),
        tostring(ev.systemName or "AA system"), war:nodeName(node), ns.fort), { node = node })
    end
  end)
end

-- ===========================================================================
-- 5b. Supply crates straight from the Missions menu (v0.37)
-- ===========================================================================
-- CTLD's own path (CTLD > Request Equipment > <base> > Supply > ...) is deep
-- and its categories page, so players never found it. Every CTLD transport
-- gets F10 > Missions > "Supply crate (n SU)": the same CTLD crate, spawned
-- beside the aircraft, charged to the base like any CTLD crate.
function B.ctldTransportOk(p)
  local caps = (ctld and ctld.gs and ctld.gs("capabilitiesByType") or {})[p.type]
  return type(caps) == "table" and caps.cratesEnabled == true
end

function B.ctldSupplyCrate(uname, su)
  su = su or CC().supplyCrateSU
  local p = B.players[uname]
  local u = p and ok(Unit.getByName, uname)
  if not (p and u and ok(u.isExist, u)) then return end
  if ok(u.inAir, u) then return say(u, "Land at a friendly base to load a supply crate.") end
  local coal = u:getCoalition()
  local zones = ok(CTLDZoneManager.getInstance().getLogisticZonesAtPoint, CTLDZoneManager.getInstance(),
    u:getPoint(), coal, "cratesPickup") or {}
  if not next(zones) then return say(u, "No logistics here - land at a friendly airbase or town to load supply.") end
  local cm = CTLDCrateManager.getInstance()
  local weight = CC().supplyWeight
  for _, bc in ipairs(CC().bigSupplyCrates or {}) do if bc.su == su then weight = bc.weight end end
  if weight ~= CC().supplyWeight and not B.bigCrateOk(p.type) then
    return say(u, string.format("The %d SU crate needs a Chinook, Mi-8 or C-130J.", su))
  end
  local desc = cm:findDescriptorByWeight(weight)
  if not desc then return say(u, "Supply crates are not available in this mission.") end
  local n = ok(cm.spawnCratesAligned, cm, { desc }, u, coal, uname, "menu_ctld") or 0
  if n > 0 then
    say(u, string.format("Supply crate (%d SU) is beside you. Load it: F10 > CTLD > Check Cargo / load nearby crate "
      .. "(or sling it). Unload it at a friendly base for the supply.", crateSU(desc)))
  end
end

local baseBuildMenu = B.buildMenu
function B.buildMenu(p)
  baseBuildMenu(p)
  if p and p.gid and p.menu and B.ctldActive and not p.ground and B.ctldTransportOk(p) then
    missionCommands.addCommandForGroup(p.gid, string.format("Supply crate (%d SU)", CC().supplyCrateSU), p.menu,
      B.ctldSupplyCrate, p.unit)
    if B.bigCrateOk(p.type) then                     -- v0.80: 25 / 50 SU for the larger aircraft
      for _, bc in ipairs(CC().bigSupplyCrates or {}) do
        missionCommands.addCommandForGroup(p.gid, string.format("Supply crate (%d SU)", bc.su), p.menu,
          function(uname) B.ctldSupplyCrate(uname, bc.su) end, p.unit)
      end
    end
  end
end

-- ===========================================================================
-- 6. Start-up and wiring
-- ===========================================================================
function B.ctldSetup()
  B.ctldActive = false
  if not B.ctldPresent() then return false end
  if not ctld._dccInit then
    if CTLDPlayerManager and CTLDPlayerManager._instance then
      U.log("ERROR CTLD started on its own before the campaign set it up (the mission's DO SCRIPT "
        .. "'ctld.dontInitialize = true' did not run) - CTLD keeps its default settings")
    end
    local s, e = pcall(function()
      B.ctldConfigure()
      B.ctldHook()
      ctld.initialize()
      B.ctldSubscribe()
    end)
    if not s then
      U.log("ERROR CTLD start failed, keeping the DCC cargo menu: %s", tostring(e))
      return false
    end
    ctld._dccInit = true
  end
  B.ctldActive = true
  B.ctld.zones, B.ctld.zoneNode, B.ctld.field = {}, {}, {}
  B.ctldSyncZones()
  B.EFFECT.LOGISTICS = "F10 > Missions > Supply crate at a friendly base (or CTLD > Request Equipment > Supply), fly it to the target and unload it there."
  B.EFFECT.FARP = "Chinook / Mi-8: F10 > CTLD > Engineering > FARP kit, set it down within 3 km of the town. Or bring 3 supply crates (any lift helicopter), or build a CTLD FOB there."
  B.EFFECT.FARPSUP = "F10 > CTLD > load supply crates, set them down within 3 km of the FARP. A FARP kit refills it completely. A dry FARP has no rearm and no helicopter spawns."
  local n = 0
  for _ in pairs(B.ctld.zones) do n = n + 1 end
  U.log("CTLD %s integrated: %d base zones", tostring(ctld.VERSION), n)
  return true
end

local baseInit = B.init
function B.init(war, theater, catalog)
  baseInit(war, theater, catalog)
  B.ctldSetup()
end

local basePoll = B.opsPoll
function B.opsPoll()
  basePoll()
  if B.ctldActive then
    B.ctldSyncZones()
    B.ctldPollField()
  end
end

-- ---------------------------------------------------------------------------
-- v0.78 (team: show the pickup zones when picking up troops): while a side has a pilot in a troop-carrying type
-- (CTLD troopsEnabled: transport helicopters, the Hercules) its pickup zones are drawn on the F10 map - every own
-- base, its FARP pads and the carriers (moving with the ship) - with how many platoons each can give. F10 shapes
-- cannot be shown to one group only, so the whole side sees them while such a pilot is up. Redrawn only on change.
-- ---------------------------------------------------------------------------
B.pickupMarks = B.pickupMarks or { blue = {}, red = {} }
B.pickupKey = B.pickupKey or {}

function B.ctldTroopsOk(p)
  local caps = (ctld and ctld.gs and ctld.gs("capabilitiesByType") or {})[p and p.type or ""]
  return type(caps) == "table" and caps.troopsEnabled == true
end

local function liftUp(side)
  for uname, p in pairs(B.players or {}) do
    if p.side == side and B.ctldTroopsOk(p) then
      local u = ok(Unit.getByName, uname)
      if u and ok(u.isExist, u) then return true end
    end
  end
  return false
end

function B.pickupZoneList(side)
  local war, out = B.war, {}
  local coal = coalOf(side)
  for _, id in ipairs(war.T.order) do
    local z = B.ctld.zones[id]
    if z and z.coal == coal then
      local spare = math.max(0, #war.state.nodes[id].platoons - 1)
      local what = string.format("troops: %d to spare", spare)
      if war:baseTroopsOn() then          -- v0.80: the base's own pool
        local n, mins = war:baseTroopsLeft(id)
        spare = n
        what = string.format("troops: %d/%d%s", n, CC().baseTroops.pool or 10,
          mins and string.format(" (next in %d min)", mins) or "")
      end
      out[#out + 1] = { pos = B.nodePos[id], r = zoneRadius(id), text = string.format("PICKUP %s - %s",
        war:nodeName(id), what), key = id .. ":" .. what }
      if z.farp then
        local pad = B.farpPadNames and ok(Airbase.getByName, B.farpPadNames(id, side)[1])
        local pp = pad and ok(pad.getPoint, pad)
        if pp then
          out[#out + 1] = { pos = pp, r = CC().farpZoneRadiusM, text = string.format("PICKUP %s FARP - %s",
            war:nodeName(id), what), key = id .. "f:" .. what }
        end
      end
    end
  end
  for _, ship in ipairs(war.theater.naval or {}) do
    local rec = B.ctld.ships[ship.id]
    if rec and ship.side == side then
      local g = ok(Group.getByName, rec.group)
      local u = g and ok(g.getUnit, g, 1)
      local sp = u and ok(u.getPoint, u)
      if sp then
        local n, mins = war:shipTroopsLeft(ship.id)
        out[#out + 1] = { pos = sp, r = math.max(CC().shipTroops.zoneM or 200, 600), key = string.format("%s:%d:%d:%d",
          ship.id, n, math.floor(sp.x / 1000), math.floor(sp.z / 1000)),
          text = string.format("PICKUP %s - troops: %d/%d%s", ship.name, n, CC().shipTroops.pool or 10,
            mins and string.format(" (next in %d min)", mins) or "") }
      end
    end
  end
  return out
end

function B.drawPickupZones()
  local col = DCC.config.colours.pickup or { 0.1, 0.85, 1.0, 1.0 }
  for _, side in ipairs({ "blue", "red" }) do
    local list = liftUp(side) and B.pickupZoneList(side) or {}
    local keys = {}
    for _, z in ipairs(list) do keys[#keys + 1] = z.key end
    local key = table.concat(keys, "|")
    if key ~= B.pickupKey[side] then
      B.pickupKey[side] = key
      for _, id in ipairs(B.pickupMarks[side]) do ok(trigger.action.removeMark, id) end
      B.pickupMarks[side] = {}
      for _, z in ipairs(list) do
        local p = { x = z.pos.x, y = z.pos.y or 0, z = z.pos.z }
        -- ids from the engine's counter (no clashes), kept out of B.marks (B.draw must not remove them)
        B.nextMark = (B.nextMark or DCC.config.markIdBase) + 2
        local a, b = B.nextMark - 1, B.nextMark
        ok(trigger.action.circleToAll, coalOf(side), a, p, z.r, col, { col[1], col[2], col[3], 0.12 }, 2, true)
        ok(trigger.action.textToAll, coalOf(side), b, { x = p.x + z.r + 200, y = p.y, z = p.z }, col,
          { 0, 0, 0, 0.45 }, 11, true, z.text)
        B.pickupMarks[side][#B.pickupMarks[side] + 1] = a
        B.pickupMarks[side][#B.pickupMarks[side] + 1] = b
      end
    end
  end
end

local basePoll2 = B.opsPoll
function B.opsPoll()
  basePoll2()
  if B.ctldActive and (DCC.config.ctld.showPickupZones ~= false) then
    local s, err = pcall(B.drawPickupZones)
    if not s then U.log("ERROR pickup zones: %s", tostring(err)) end
  end
end
