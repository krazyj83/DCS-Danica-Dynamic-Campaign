-- ============================================================================
-- Danica Dynamic Campaign - DCS bridge: player slots (v0.58).
-- Load after dcc_dcs_stats.lua, before dcc_main.lua.
-- ----------------------------------------------------------------------------
-- A player gets his campaign menus (missions, supply crate, support) when the
-- campaign registers him at S_EVENT_BIRTH. That missed some players:
--
--   * Dynamic spawns: the birth can come before the player is in the
--     aircraft (no player name yet) - he flew without a Missions menu.
--     Now S_EVENT_PLAYER_ENTER_UNIT registers him too (slot guards first).
--   * Multicrew (C-130J, CH-47F, AH-64D): a crew member changing seats sends
--     S_EVENT_PLAYER_LEAVE_UNIT for the whole aircraft, and the pilot lost his
--     menus and his mission. With the server's player list at hand, a leave
--     while someone still sits in the aircraft is now only a crew change.
--   * Anything else: every slots.sweepSec the players DCS reports are
--     compared with the campaign's - missing ones are registered, departed
--     ones forgotten (like CTLD's own sweep).
--
-- An ejection on the ground at an own base is how many players leave a slot:
-- it no longer puts a downed pilot and a CSAR mission on the board.
-- Every player entering and leaving is written to dcs.log (slots.logPlayers).
-- ============================================================================

DCC = DCC or {}
local B = DCC.dcs
local U = DCC.util

local function SC() return DCC.config.slots end
local function ok(fn, ...) local s, r = pcall(fn, ...); if s then return r end end
local function alive(u) return u ~= nil and ok(u.isExist, u) == true end

local function isAircraft(u)
  local d = ok(u.getDesc, u)
  return d ~= nil and (d.category == Unit.Category.AIRPLANE or d.category == Unit.Category.HELICOPTER)
end

local function recentlyRemoved(uname)
  local t = B.removed and B.removed[uname]
  return t ~= nil and timer.getTime() - t < 60
end

-- How many players the server has in this aircraft (pilot slot "<unit id>", crew seats "<unit id>_<n>").
-- nil when the server's player list cannot be read.
function B.seatsTaken(u)
  if not (net and net.get_player_list and net.get_player_info) then return nil end
  local id = ok(u.getID, u)
  if not id then return nil end
  id = tostring(id)
  local n = 0
  for _, pid in ipairs(ok(net.get_player_list) or {}) do
    local info = ok(net.get_player_info, pid)
    local slot = info and tostring(info.slot or "") or ""
    if slot == id or slot:sub(1, #id + 1) == id .. "_" then n = n + 1 end
  end
  return n
end

-- A player in an aircraft the campaign does not know yet: slot guards as at birth, then menus.
function B.adoptPlayer(u, why)
  if not alive(u) or not ok(u.getPlayerName, u) or not isAircraft(u) then return nil end
  local uname = ok(u.getName, u)
  if not uname or recentlyRemoved(uname) then return nil end
  if B.players[uname] then return B.players[uname] end
  pcall(B.onBirth, u)
  if not alive(u) or recentlyRemoved(uname) then return nil end
  local s, p = pcall(B.registerPlayer, u)
  if not s then U.log("ERROR adopting %s: %s", uname, tostring(p)); return nil end
  if p and SC().logPlayers then U.log("player %s picked up in %s (%s)", tostring(p.name), uname, why or "?") end
  return p
end

-- Compare DCS's players with the campaign's.
function B.slotSweep()
  local seen = {}
  for _, c in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
    for _, u in ipairs(ok(coalition.getPlayers, c) or {}) do
      local uname = ok(u.getName, u)
      if uname and ok(u.getPlayerName, u) then
        seen[uname] = true
        if not B.players[uname] then B.adoptPlayer(u, "sweep") end
      end
    end
  end
  for uname, p in pairs(B.players) do
    if not p.ground and not seen[uname] then
      local u = ok(Unit.getByName, uname)
      if not alive(u) or not ok(u.getPlayerName, u) then
        if SC().logPlayers then U.log("player %s gone from %s (sweep)", tostring(p.name), uname) end
        B.clearPlayer(uname, "left")
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local baseOpsEvent = B.onOpsEvent
function B.onOpsEvent(e)
  local ev, u = world.event, e.initiator
  if e.id == ev.S_EVENT_PLAYER_LEAVE_UNIT and u then
    local uname = ok(u.getName, u)
    local p = uname and B.players[uname]
    if p and not p.ground and B.seatsTaken(u) ~= nil then
      -- decide a moment later, when the server's slots have settled: still someone aboard = a crew change
      timer.scheduleFunction(function()
        if B.players[uname] ~= p then return end
        local uu = ok(Unit.getByName, uname)
        local n = alive(uu) and B.seatsTaken(uu) or 0
        if n and n > 0 and ok(uu.getPlayerName, uu) then
          if SC().logPlayers then U.log("crew change in %s: %s keeps it (%d aboard)", uname, tostring(p.name), n) end
          return
        end
        if SC().logPlayers then U.log("player %s left %s", tostring(p.name), uname) end
        B.clearPlayer(uname, "left")
      end, nil, timer.getTime() + 1)
      return
    end
    if p and SC().logPlayers then U.log("player %s left %s", tostring(p.name), uname) end
  end
  baseOpsEvent(e)
  if e.id == ev.S_EVENT_PLAYER_ENTER_UNIT and u then
    local s, err = pcall(B.adoptPlayer, u, "enter")
    if not s then U.log("ERROR player enter: %s", tostring(err)) end
  end
end

local baseRegister = B.registerPlayer
function B.registerPlayer(u)
  -- v0.68: a player being taken out (now a few seconds later, not inside the birth event) gets no menus
  if recentlyRemoved(ok(u.getName, u) or "") then return nil end
  local p = baseRegister(u)
  if p and SC().logPlayers then
    U.log("player %s in %s (%s, group %s) at %s", tostring(p.name), tostring(p.unit), tostring(p.type),
      tostring(p.gid), tostring(p.home or "-"))
  end
  return p
end

-- An ejection on the ground at an own base: the player leaving his slot.
local baseEject = B.onEjection
function B.onEjection(u)
  if u and ok(u.getPlayerName, u) and not ok(u.inAir, u) then
    local pos = ok(u.getPoint, u)
    local side = (ok(u.getCoalition, u) == B.COAL.blue) and "blue" or "red"
    local id = pos and B.nearestNodeOf and B.nearestNodeOf(pos, side, SC().groundEjectKm * 1000)
    if id then
      if SC().logPlayers then U.log("player %s ejected on the ground at %s: no CSAR", tostring(ok(u.getPlayerName, u)), id) end
      return
    end
  end
  return baseEject(u)
end

-- The supply crate menu belongs to the aircraft: whoever in it clicks, a lost record is picked up again.
if B.ctldSupplyCrate then
  local baseCrate = B.ctldSupplyCrate
  function B.ctldSupplyCrate(uname, ...)          -- v0.80: pass the crate size on (25 / 50 SU)
    if not B.players[uname] then
      local u = ok(Unit.getByName, uname)
      if u then B.adoptPlayer(u, "crate menu") end
    end
    return baseCrate(uname, ...)
  end
end

local basePoll = B.opsPoll
function B.opsPoll()
  basePoll()
  local now = timer.getTime()
  if now - (B.slotSweepAt or -1e9) >= SC().sweepSec then
    B.slotSweepAt = now
    local s, err = pcall(B.slotSweep)
    if not s then U.log("ERROR slot sweep: %s", tostring(err)) end
  end
end

-- ---------------------------------------------------------------------------
-- v0.68: a closed runway shows no aircraft in DCS's dynamic spawn list, so nobody can spawn a plane there and
-- has to be taken out again (taking a player out of a dynamic spawn crashed the server, 14 Nov). Only the DCS
-- warehouse shows 0 - the campaign keeps its numbers, and the planes come back when the runway opens.
-- ---------------------------------------------------------------------------
local function heliSet()
  local set = {}
  for _, side in ipairs({ "blue", "red" }) do
    local air = B.war.cat.aircraft and B.war.cat.aircraft[side]
    for _, t in ipairs(air and air.helicopters or {}) do set[t] = true end
  end
  return set
end

function B.closedRunways()
  local war, out = B.war, {}
  if not war.runwayClosed then return out end
  for id in pairs(B.airbases or {}) do if war:runwayClosed(id) then out[id] = true end end
  return out
end

local function airbaseWarehouse(id)
  local ab = B.airbases[id] and ok(Airbase.getByName, B.airbases[id])
  return ab and ok(ab.getWarehouse, ab)
end

local baseWrite = B.writeWarehouses
function B.writeWarehouses()
  baseWrite()
  local helis = heliSet()
  for id in pairs(B.closedRunways()) do
    local ns, w = B.war.state.nodes[id], airbaseWarehouse(id)
    if w and ns.air then
      for t in pairs(ns.air) do if not helis[t] then pcall(w.setItem, w, t, 0) end end
    end
  end
end

local baseRead = B.readWarehouses
function B.readWarehouses()
  local closed, keep = B.closedRunways(), {}
  local helis = heliSet()
  for id in pairs(closed) do
    local ns = B.war.state.nodes[id]
    keep[id] = {}
    for t, n in pairs(ns.air or {}) do if not helis[t] then keep[id][t] = n end end
  end
  baseRead()
  for id, types in pairs(keep) do                       -- DCS shows 0 here: keep the campaign's numbers, plus landings
    for t, n in pairs(types) do B.war:setAircraft(id, t, n + (B.war.state.nodes[id].air[t] or 0)) end
  end
end

-- A runway closing or opening between ticks (bombs, repair): the warehouses follow within slots.sweepSec.
function B.runwayWatch()
  local now, key = B.closedRunways(), {}
  for id in pairs(now) do key[#key + 1] = id end
  table.sort(key)
  key = table.concat(key, ",")
  if key ~= B.runwayKey then
    if B.runwayKey ~= nil then
      local s, err = pcall(B.writeWarehouses)
      if not s then U.log("ERROR warehouses after runway change: %s", tostring(err)) end
    end
    B.runwayKey = key
    -- v0.75: the F10 map shows it at once (not at the next 5 min tick)
    local s, err = pcall(B.draw)
    if not s then U.log("ERROR redraw after runway change: %s", tostring(err)) end
  end
end

-- v0.75: how long until a closed runway opens, in words ("2 h 40 min").
function B.runwayOpensIn(id)
  local r = B.war.state.runways and B.war.state.runways[id]
  if not (r and r.closedUntil) then return "" end
  local min = math.max(0, (r.closedUntil - B.war.state.tick) * DCC.config.tickSeconds / 60)
  local h, m = math.floor(min / 60), math.floor(min % 60 / 5 + 0.5) * 5
  if m == 60 then h, m = h + 1, 0 end
  if h > 0 then return m > 0 and string.format("%d h %d min", h, m) or string.format("%d h", h) end
  return string.format("%d min", math.max(5, m))
end

-- v0.75 (players: which bases are closed?): "RUNWAY CLOSED - opens in 3 h" at every cratered airfield on the F10
-- map, for both sides (the bombers know what they hit), orange.
local baseDrawOps = B.drawOps
function B.drawOps(newMark, toVec3)
  baseDrawOps(newMark, toVec3)
  for id in pairs(B.closedRunways()) do
    local p = B.nodePos[id]
    if p then
      trigger.action.textToAll(-1, newMark(), { x = p.x - 2500, y = p.y, z = p.z + 2500 }, DCC.config.colours.closed,
        { 0, 0, 0, 0.5 }, 13, true, "RUNWAY CLOSED - opens in " .. B.runwayOpensIn(id))
    end
  end
end

-- v0.76 (players: show each base's status on the F10 map): a ring around every own base that has a problem -
-- red when it cannot do its job (runway closed, no supply, under attack), amber when it is weakened (low supply,
-- FARP dry, SAM or EWR down) - and a short line under the base's strength saying what. Own side only (the enemy
-- sees the runway label above). Bases without problems get a green ring only with baseStatus.showOk.
local function BS() return DCC.config.baseStatus or {} end

function B.baseStatus(id)
  local war = B.war
  local ns = war.state.nodes[id]
  local out, level = {}, 0
  local function add(txt, lvl) out[#out + 1] = txt; level = math.max(level, lvl) end
  if B.closedRunways()[id] then add("RWY CLOSED " .. B.runwayOpensIn(id), 2) end
  for _, mv in pairs(war.state.moves) do
    if mv.kind == "assault" and mv.to == id and mv.side ~= ns.side and mv.status == "fighting" then
      add("UNDER ATTACK", 2)
      break
    end
  end
  if ns.outOfSupply then add("NO SUPPLY", 2)
  elseif (ns.supply or 0) < war:supplyCap(id) * (BS().lowSupplyShare or 0.25) then add("LOW SUPPLY", 1) end
  if war.farpAt and war:farpAt(id) and war:farpStock(id) <= 0 then add("FARP DRY", 1) end
  if ns.sam and ns.sam.status == "destroyed" then add("SAM DOWN", 1)
  elseif ns.sam and ns.sam.status == "suppressed" then add("SAM SUPPRESSED", 1) end
  if ns.ewr and ns.ewr.status == "destroyed" then add("EWR DOWN", 1) end
  return level, out
end

local baseDrawOps2 = B.drawOps
function B.drawOps(newMark, toVec3)
  baseDrawOps2(newMark, toVec3)
  local war, c = B.war, BS()
  if c.enabled == false then return end
  local cols = { [0] = c.okColour or { 0.2, 0.8, 0.2, 0.9 }, [1] = c.warnColour or { 1.0, 0.75, 0.0, 1.0 },
                 [2] = c.badColour or { 1.0, 0.15, 0.15, 1.0 } }
  for _, id in ipairs(war.T.order) do
    local ns, tn, p = war.state.nodes[id], war.T.nodes[id], B.nodePos[id]
    if p and (ns.side == "blue" or ns.side == "red") then
      local level, what = B.baseStatus(id)
      if level > 0 or c.showOk then
        local r = (tn.depot and 3500 or 2500) + (c.ringOffsetM or 700)
        local col = cols[level]
        trigger.action.circleToAll(B.COAL[ns.side], newMark(), { x = p.x, y = p.y, z = p.z }, r, col,
          { col[1], col[2], col[3], 0 }, level == 2 and 1 or 2, true)
        if #what > 0 then
          trigger.action.textToAll(B.COAL[ns.side], newMark(), { x = p.x - r - 1400, y = p.y, z = p.z - 2000 }, col,
            { 0, 0, 0, 0.45 }, 11, true, table.concat(what, " | "))
        end
      end
    end
  end
end

-- ...and in Campaign status: own closed runways first, then the enemy's.
local baseStatusLines = B.opsStatusLines
function B.opsStatusLines(side)
  local lines = baseStatusLines(side)
  local war, own, enemy = B.war, {}, {}
  for _, id in ipairs(war.T.order) do
    if B.closedRunways()[id] then
      local t = string.format("%s (opens in %s)", war:nodeName(id), B.runwayOpensIn(id))
      if war.state.nodes[id].side == side then own[#own + 1] = t else enemy[#enemy + 1] = t end
    end
  end
  if #own > 0 then lines[#lines + 1] = "Runways closed (helicopters only): " .. table.concat(own, ", ") end
  if #enemy > 0 then lines[#lines + 1] = "Enemy runways closed: " .. table.concat(enemy, ", ") end
  return lines
end

local basePoll2 = B.opsPoll
function B.opsPoll()
  basePoll2()
  local s, err = pcall(B.runwayWatch)
  if not s then U.log("ERROR runway watch: %s", tostring(err)) end
end

-- ---------------------------------------------------------------------------
-- v0.69: new pilots. A rookie is told at spawn that his first sorties are free (no grounding, no point loss), and
-- every player loss goes to dcs.log with what hit him - so we can see what kills the new players.
-- ---------------------------------------------------------------------------
local function RK() return DCC.config.rookie or {} end
B.lastHit = {}

function B.rookieLeft(key)
  local p = DCC.pilots and DCC.pilots.data.pilots[key]
  return math.max(0, (RK().graceSorties or 0) - (p and p.sorties or 0))
end

local function lossLine(u, how)
  local uname = ok(u.getName, u) or "?"
  local p = B.players[uname]
  local name = (p and p.name) or ok(u.getPlayerName, u)
  if not name then return end
  local pos = ok(u.getPoint, u)
  local near = pos and B.nearestNode and B.nearestNode(pos, 1e9)
  local h = B.lastHit[uname]
  local cause
  if h and timer.getTime() - h.t <= (RK().hitMemorySec or 120) then
    cause = string.format("hit by %s (%s) %ds before", h.by, h.weapon, math.floor(timer.getTime() - h.t))
  else
    cause = "no hit (crash / flying)"
  end
  local alt = pos and math.floor((pos.y - (ok(land.getHeight, { x = pos.x, y = pos.z }) or 0)) * 3.28) or -1
  U.log("loss %s %s (%s) near %s, %d ft AGL: %s%s", how, tostring(name), tostring(p and p.type or ok(u.getTypeName, u)),
    tostring(near or "?"), alt, cause, (p and DCC.pilots:isRookie(p.key, RK().graceSorties)) and " [rookie]" or "")
end

local baseOps2 = B.onOpsEvent
function B.onOpsEvent(e)
  local ev, u = world.event, e.initiator
  if RK().logLosses then
    if e.id == ev.S_EVENT_HIT and e.target then
      local tn = ok(e.target.getName, e.target)
      if tn and B.players[tn] then
        local w = e.weapon and (ok(e.weapon.getTypeName, e.weapon) or "?") or "gun"
        B.lastHit[tn] = { t = timer.getTime(), weapon = w, by = (u and ok(u.getTypeName, u)) or "?" }
      end
    elseif (e.id == ev.S_EVENT_PILOT_DEAD or e.id == ev.S_EVENT_EJECTION or e.id == ev.S_EVENT_CRASH) and u then
      local un = ok(u.getName, u)
      if un and B.players[un] and not B.players[un].lossLogged then
        B.players[un].lossLogged = true
        local okL, errL = pcall(lossLine, u, e.id == ev.S_EVENT_EJECTION and "(ejected)" or e.id == ev.S_EVENT_CRASH and "(crashed)" or "(killed)")
        if not okL then U.log("ERROR loss line: %s", tostring(errL)) end
      end
    end
  end
  return baseOps2(e)
end

local baseReg2 = B.registerPlayer
function B.registerPlayer(u)
  local p = baseReg2(u)
  if p and p.gid and not p.ground then
    local left = B.rookieLeft(p.key)
    if left > 0 then
      pcall(trigger.action.outTextForGroup, p.gid, string.format(
        "ROOKIE: %d sortie(s) left in which dying does not ground you or cost points. Learn the ropes!", left), 15)
    end
    B.lastHit[p.unit] = nil
  end
  return p
end

local baseInit = B.init
function B.init(war, theater, catalog)
  baseInit(war, theater, catalog)
  B.removed, B.slotSweepAt, B.runwayKey, B.lastHit = {}, nil, nil, {}
end

-- v0.77 (players: base status before take-off - the kneeboard is baked into the .miz and cannot change while the
-- mission runs, so it comes as a message at spawn and in Campaign status instead).
function B.baseStatusLine(id)
  local level, what = B.baseStatus(id)
  if level == 0 then return "OK" end
  return table.concat(what, ", ")
end

local baseReg3 = B.registerPlayer
function B.registerPlayer(u)
  local p = baseReg3(u)
  if p and p.gid and not p.ground and p.home and B.war.state.nodes[p.home]
      and B.war.state.nodes[p.home].side == p.side then
    local war, bad = B.war, 0
    for _, id in ipairs(war.T.order) do
      if war.state.nodes[id].side == p.side and B.baseStatus(id) > 0 then bad = bad + 1 end
    end
    pcall(trigger.action.outTextForGroup, p.gid, string.format("BASE STATUS - %s: %s%s", war:nodeName(p.home),
      B.baseStatusLine(p.home), bad > 0 and string.format("  (%d of your bases have problems: F10 > Campaign status)", bad)
      or ""), 20)
  end
  return p
end

local baseStatusLines2 = B.opsStatusLines
function B.opsStatusLines(side)
  local lines = baseStatusLines2(side)
  local war, bad = B.war, {}
  for _, id in ipairs(war.T.order) do
    if war.state.nodes[id].side == side then
      local level = B.baseStatus(id)
      if level > 0 then
        bad[#bad + 1] = string.format("%s%s (%s)", level == 2 and "!! " or "", war:nodeName(id), B.baseStatusLine(id))
      end
    end
  end
  lines[#lines + 1] = #bad > 0 and ("Bases with problems: " .. table.concat(bad, "; ")) or "Bases with problems: none"
  return lines
end
