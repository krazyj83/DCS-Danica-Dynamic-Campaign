-- ============================================================================
-- Danica Dynamic Campaign - v0.77 bridge additions (team requests 6 Dec)
-- Loads after dcc_dcs_farpsite.lua (last of the bridge).
-- ----------------------------------------------------------------------------
--   1. Mission difficulty and threats: EASY / MEDIUM / HARD on the mission board, and the threats your side knows
--      of near the target in the briefing (new pilots lost a lot; helicopters mostly to armour).
--   2. Retaliation: player kills give the hurt side a grudge against the base the player flew from; at threshold
--      its next strike package goes there (model: dcc_air.lua). The target side is warned.
--   3. Damaged AI aircraft out of everyone's sight are removed (a damaged AI turning home is where DCS crashed,
--      15 Nov: wSimCalendar / "ai abort mission"); the player who damaged it gets the kill.
--   4. Tanks and IFVs hold their guns against aircraft until they are closer (ground.armourVsAirPct): helicopters
--      were lost mostly to armour.
--   v0.81 (lag on Syria, 29 Dec): stable F10 marks (unchanged marks are not sent again), cached difficulty tags,
--      a "DCC perf" line in dcs.log every war tick.
-- ============================================================================

local B, U = DCC.dcs, DCC.util

local function ok(f, ...)
  local s, r = pcall(f, ...)
  if s then return r end
  return nil
end
local function alive(u) return u ~= nil and ok(u.isExist, u) == true and (ok(u.getLife, u) or 0) >= 1 end
local function dist2D(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
local function MC() return DCC.config.missions.difficulty or {} end

-- ===========================================================================
-- 1. Difficulty and threats (from what the side knows - fog of war - not from the truth)
-- ===========================================================================
local KIND_TEXT = { garrison = "vehicles", move = "column", arty = "artillery", popup = "MANPADS / mobile SAM",
                    sam = "SAM site", ewr = "radar", scud = "SCUD launcher" }

local function compass(dx, dz)
  local brg = (math.deg(math.atan2(dz, dx)) + 360) % 360
  local names = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
  return names[math.floor((brg + 22.5) / 45) % 8 + 1]
end

-- The threats side knows of near pos: { { kind, km, text, sam } }, nearest first.
function B.missionThreats(side, pos)
  local war, c, out = B.war, MC(), {}
  local samKm, gndKm = c.samKm or 25, c.groundKm or 8
  for key, ct in pairs(war.state.contacts[side] or {}) do
    local kind = ct.kind
    local within = (kind == "sam") and samKm or ((kind == "garrison" or kind == "move" or kind == "arty"
      or kind == "popup") and gndKm or nil)
    local cp = within and B.contactPos and B.contactPos(ct)
    if cp then
      local d = dist2D(cp, pos)
      if d <= within * 1000 then
        local age = war:isFresh(side, key) and "" or " (stale)"
        local what = (kind == "garrison" or kind == "move") and (ct.label or KIND_TEXT[kind]) or KIND_TEXT[kind]
        local txt = d < 1000 and string.format("%s at the target%s", what, age)
          or string.format("%s %d km %s of the target%s", what, math.floor(d / 1000 + 0.5), compass(cp.x - pos.x, cp.z - pos.z), age)
        out[#out + 1] = { kind = kind, km = d / 1000, text = txt, sam = kind == "sam" }
      end
    end
  end
  table.sort(out, function(a, b) return a.km < b.km end)
  return out
end

-- "EASY" / "MEDIUM" / "HARD" and why. HARD: a known SAM site within samKm. MEDIUM: over enemy ground, or known
-- vehicles / MANPADS near the target. EASY: neither.
function B.missionDifficulty(side, m)
  local pos = B.missionPos(m)
  if not pos then return nil end
  local threats = B.missionThreats(side, pos)
  for _, t in ipairs(threats) do
    if t.sam then return "HARD", t.text, threats end
  end
  local near = B.nearestNodeOf and B.nearestNodeOf(pos)
  if #threats > 0 then return "MEDIUM", threats[1].text, threats end
  if near and B.war.state.nodes[near].side == U.otherSide(side) then
    return "MEDIUM", "over enemy ground near " .. B.war:nodeName(near), threats
  end
  return "EASY", "behind your lines, no threats known nearby", threats
end

-- " [E]" etc. for the mission board menus.
-- v0.81: kept for cacheS seconds per side and mission. The menus of every player are rebuilt on every war
-- tick, take, join and crew rescue, and each line used to scan all known contacts again.
B.diffCache = {}
function B.diffTag(p, m)
  if MC().enabled == false or not p or not m then return "" end
  local now, key = timer.getTime(), p.side .. ":" .. tostring(m.id)
  local c = B.diffCache[key]
  if c and now - c.t < (MC().cacheS or 60) then return c.tag end
  local s, d = pcall(B.missionDifficulty, p.side, m)
  local tag = (s and d) and (" [" .. d:sub(1, 1) .. "]") or ""
  B.diffCache[key] = { t = now, tag = tag }
  return tag
end

local baseBrief = B.brief
function B.brief(p, m)
  if MC().enabled ~= false and p and m then
    local s, d, why, threats = pcall(B.missionDifficulty, p.side, m)
    if s and d then
      local lines = { string.format("Difficulty: %s - %s", d, why) }
      local shown = 0
      for _, t in ipairs(threats or {}) do
        if shown < (MC().maxThreats or 3) then
          lines[#lines + 1] = "THREAT: " .. t.text
          shown = shown + 1
        end
      end
      if p.heli and shown > 0 then
        lines[#lines + 1] = "Helicopters: stay out of gun range of vehicles - tanks and IFVs shoot at helicopters within about 2-3 km."
      end
      if B.rookieLeft and B.rookieLeft(p.key) > 0 and d == "HARD" then
        lines[#lines + 1] = "ROOKIE: this one is HARD. An EASY mission ([E] on the board) is a better start."
      end
      pcall(trigger.action.outTextForGroup, p.gid, table.concat(lines, "\n"), 30)
    end
  end
  return baseBrief(p, m)
end

-- ===========================================================================
-- 2. Retaliation: grudge from player kills, prompt launch, warning to the target side
-- ===========================================================================
local function RT() return DCC.config.air.retaliation or {} end

local baseKill = B.onKill
function B.onKill(e)
  baseKill(e)
  local shooter, tgt = e.initiator, e.target
  local name = shooter and ok(shooter.getPlayerName, shooter)
  if not name or not tgt then return end
  local p = B.players[ok(shooter.getName, shooter) or ""]
  if not p or not p.home then return end
  local tname = tostring(ok(tgt.getName, tgt) or "")
  if not tname:find("^DCC_") then return end
  local what
  if ok(Object.getCategory, tgt) == Object.Category.STATIC then what = "structure"
  else
    local d = ok(tgt.getDesc, tgt)
    if d and (d.category == Unit.Category.AIRPLANE or d.category == Unit.Category.HELICOPTER) then return end
    if tname:find("^DCC_[ca]%d") then what = "convoy"
    elseif tname:find("^DCC_SAM") or tname:find("^DCC_EWR") then what = "sam"
    else what = "ground" end
  end
  local victim = ok(tgt.getCoalition, tgt)
  local vside = (victim == coalition.side.RED and "red") or (victim == coalition.side.BLUE and "blue") or nil
  if vside and vside ~= p.side then B.war:addGrudge(vside, p.home, what) end
end

-- At threshold the strike goes up soon (launchMin), not at the next random package.
B.retalNext = B.retalNext or {}
local basePlanPackages = B.planPackages
function B.planPackages()
  basePlanPackages()
  local war = B.war
  if #B.playerPositions() == 0 or not war:aiAttackAllowed() then return end
  for _, side in ipairs({ "blue", "red" }) do
    local t = war:retaliationTarget(side)
    if t and timer.getTime() >= (B.retalNext[side] or 0) then
      B.retalNext[side] = timer.getTime() + (RT().launchMin or 10) * 60
      B.launchStrike(side)
    end
  end
end

local baseLaunchStrike = B.launchStrike
function B.launchStrike(side)
  local pk = baseLaunchStrike(side)
  if pk and type(pk.target) == "table" and pk.target.retaliation then
    local enemy = U.otherSide(side)
    pcall(trigger.action.outTextForCoalition, B.COAL[enemy], string.format(
      "INTEL: %s is sending a strike package against %s - the base your raids fly from. Intercept it (Mission board > INTERCEPT).",
      side:upper(), B.war:nodeName(pk.target.node)), 20)
    U.log("retaliation: %s strike package against %s (%s)", side, pk.target.node, pk.target.kind)
  end
  return pk
end

-- ===========================================================================
-- 3. Damaged AI aircraft, out of sight, are removed; the player who hit it gets the kill
-- ===========================================================================
local function DC() return DCC.config.air.damagedAi or {} end
B.aiHitBy = B.aiHitBy or {}

local baseOps = B.onOpsEvent
function B.onOpsEvent(e)
  if baseOps then baseOps(e) end
  if e.id ~= world.event.S_EVENT_HIT then return end
  local shooter, tgt = e.initiator, e.target
  local pname = shooter and ok(shooter.getPlayerName, shooter)
  local tname = tgt and ok(tgt.getName, tgt)
  if not pname or not tname then return end
  local p = B.players[ok(shooter.getName, shooter) or ""]
  B.aiHitBy[tname] = { name = pname, key = p and p.key or (B.playerKey and B.playerKey(pname)), gid = p and p.gid,
                       t = timer.getTime() }
end

function B.sweepDamagedAi()
  local c = DC()
  if c.enabled == false then return 0 end
  local players = B.playerPositions()
  local removed = 0
  for gname, s in pairs(B.sorties) do
    local g = ok(Group.getByName, gname)
    for _, u in ipairs((g and ok(g.getUnits, g)) or {}) do
      local life, life0 = ok(u.getLife, u), ok(u.getLife0, u)
      if alive(u) and life and life0 and life0 > 0 and life / life0 < (c.lifeShare or 0.6) then
        local up, seen = ok(u.getPoint, u), false
        for _, pp in ipairs(players) do
          if up and dist2D(up, pp) < (c.unseenKm or 15) * 1000 then seen = true; break end
        end
        if up and not seen then
          local uname = ok(u.getName, u)
          local typ = ok(u.getTypeName, u) or "aircraft"
          local hit = B.aiHitBy[uname or ""]
          ok(u.destroy, u)
          removed = removed + 1
          U.log("damaged AI %s (%s, %s side) removed out of sight (%.0f %% life)%s", tostring(uname), typ, s.side,
            life / life0 * 100, hit and (" - kill to " .. hit.name) or "")
          if hit and timer.getTime() - hit.t <= (c.creditMin or 15) * 60 then
            if hit.key then DCC.pilots:add(hit.key, "kills_air", 1, hit.name) end
            if hit.gid then
              pcall(trigger.action.outTextForGroup, hit.gid, string.format(
                "SPLASH: the %s you damaged went down on its way home. Kill credited.", typ), 15)
            end
          end
          if uname then B.aiHitBy[uname] = nil end
        end
      end
    end
  end
  if removed > 0 then B.pollSorties() end    -- counted as lost aircraft at once
  return removed
end

local baseOpsPoll = B.opsPoll
function B.opsPoll()
  baseOpsPoll()
  local s, err = pcall(B.sweepDamagedAi)
  if not s then U.log("ERROR damaged AI sweep: %s", tostring(err)) end
end

-- ===========================================================================
-- 4. Tanks and IFVs: hold fire on aircraft until they are closer
-- ===========================================================================
local function GC() return DCC.config.ground or {} end
B.armourOptionMissing = nil

function B.restrictArmourVsAir(gname)
  local pct = GC().armourVsAirPct
  if not pct or pct >= 100 then return false end
  local id = AI and AI.Option and AI.Option.Ground and AI.Option.Ground.id
    and AI.Option.Ground.id.AC_ENGAGEMENT_RANGE_RESTRICTION
  if not id then
    if not B.armourOptionMissing then
      B.armourOptionMissing = true
      U.log("armour vs air: this DCS has no AC_ENGAGEMENT_RANGE_RESTRICTION option - skipped")
    end
    return false
  end
  local g = ok(Group.getByName, gname)
  if not g then return false end
  local armour = false
  for _, u in ipairs(ok(g.getUnits, g) or {}) do
    if ok(u.hasAttribute, u, "Air Defence") then return false end      -- AAA / SAM keep their full range
    if ok(u.hasAttribute, u, "Tanks") or ok(u.hasAttribute, u, "IFV") or ok(u.hasAttribute, u, "APC") then armour = true end
  end
  if not armour then return false end
  local ctl = ok(g.getController, g)
  if ctl then ok(ctl.setOption, ctl, id, pct) end
  return true
end

local baseAddGroup = coalition.addGroup
coalition.addGroup = function(country, category, data)
  local g = baseAddGroup(country, category, data)
  if g and category == Group.Category.GROUND and data and type(data.name) == "string" and data.name:find("^DCC_") then
    local gname = data.name
    timer.scheduleFunction(function() pcall(B.restrictArmourVsAir, gname) end, nil, timer.getTime() + 1)
  end
  return g
end

-- ===========================================================================
-- 5. OVERWATCH (v0.80): one designated waypoint per base, for planes and helicopters (model: dcc_ext4.lua)
-- ===========================================================================
local function OWC() return DCC.config.missions.overwatch or {} end

-- The base's overwatch waypoint: stationKm from it toward the nearest enemy base (the base itself if none).
function B.overwatchPoint(id)
  local war, p = B.war, B.nodePos[id]
  if not p then return nil end
  local side, best, bestD = war.state.nodes[id].side, nil, nil
  for _, nid in ipairs(war.T.order) do
    local q = B.nodePos[nid]
    if q and nid ~= id and war.state.nodes[nid].side == U.otherSide(side) then
      local d = dist2D(p, q)
      if not bestD or d < bestD then best, bestD = q, d end
    end
  end
  if not best or bestD < 1 then return { x = p.x, y = p.y or 0, z = p.z } end
  local k = math.min((OWC().stationKm or 4) * 1000, bestD / 2) / bestD
  return { x = p.x + (best.x - p.x) * k, y = p.y or 0, z = p.z + (best.z - p.z) * k }
end

local baseMissionPosOW = B.missionPos
function B.missionPos(m)
  if m and m.type == "OVERWATCH" then return B.overwatchPoint(m.target) end
  return baseMissionPosOW(m)
end

if B.EFFECT then
  B.EFFECT.OVERWATCH = "Fly to the base's overwatch waypoint (OW on the F10 map) and stay on station: planes within "
    .. "12 km for 20 min, helicopters within 3 km for 15 min. Engage what comes. The base is then watched for 2 h: "
    .. "its defenders fight 15 % better and it has air cover."
end

local baseDetectOW = B.detect
function B.detect()
  baseDetectOW()
  local war, c = B.war, OWC()
  for uname, p in pairs(B.players) do
    local m = p.mission and war.state.missions[p.mission]
    local u = ok(Unit.getByName, uname)
    if m and m.type == "OVERWATCH" and m.status == "open" and alive(u) then
      if p.owFor ~= m.id then p.owFor, p.owSeconds, p.owOn = m.id, 0, false end
      local wp = B.missionPos(m)
      local km = p.heli and (c.heloKm or 3) or (c.planeKm or 12)
      local need = (p.heli and (c.heloMinutes or 15) or (c.planeMinutes or 20)) * 60
      if wp and dist2D(u:getPoint(), wp) <= km * 1000 then
        if not p.owOn then
          p.owOn = true
          pcall(trigger.action.outTextForGroup, p.gid, string.format(
            "OVERWATCH: on station over %s - stay within %d km of the waypoint for %d min.", war:nodeName(m.target),
            km, math.ceil((need - p.owSeconds) / 60)), 15)
        end
        p.owSeconds = p.owSeconds + 10
        if p.owSeconds >= need then
          war:completeMission(m.id, true)
          pcall(trigger.action.outTextForGroup, p.gid, string.format(
            "OVERWATCH complete - %s is watched for 2 h: its defenders fight %d %% better.", war:nodeName(m.target),
            math.floor((c.defenceBonus or 0.15) * 100 + 0.5)), 15)
        end
      elseif p.owOn then
        p.owOn = false
        pcall(trigger.action.outTextForGroup, p.gid, string.format("OVERWATCH: off station - back within %d km.", km), 10)
      end
    end
  end
end

-- "OW <base>" at every own base's overwatch waypoint, for the owner (a watched base: "OW <base> - watched").
local baseDrawOpsOW = B.drawOps
function B.drawOps(newMark, toVec3)
  baseDrawOpsOW(newMark, toVec3)
  local war, c = B.war, OWC()
  if c.enabled == false or c.showWaypoints == false then return end
  local col = { 0.75, 0.95, 0.75, 1.0 }
  for _, id in ipairs(war.T.order) do
    local ns = war.state.nodes[id]
    if (ns.side == "blue" or ns.side == "red") and war.T.nodes[id].kind ~= "carrier" then
      local wp = B.overwatchPoint(id)
      if wp then
        local watched = war:hasOverwatch(ns.side, id)
        trigger.action.textToAll(B.COAL[ns.side], newMark(), wp, col, { 0, 0, 0, 0.35 }, 10, true,
          "OW " .. war:nodeName(id) .. (watched and " - watched" or ""))
      end
    end
  end
end

-- ===========================================================================
-- v0.81: lag (29 Dec, Syria: the server fell from 58 to 8-15 fps over 2 h, with 0.5-3 s stalls)
-- ===========================================================================
local function PC() return DCC.config.perf or {} end

-- 1. Stable F10 marks. The war layer (every 5 min, ~300 marks) and the intel layer (every 60 s, two marks per
--    known contact) were removed and drawn again in full each time: every mark is a message to every client, and
--    the intel layer grows with what the sides know. Now a mark that would be drawn again exactly the same stays
--    on the map; only new, changed and gone marks are sent.
local ID_ARG = { textToAll = 2, circleToAll = 2, lineToAll = 2, arrowToAll = 2, rectToAll = 2, quadToAll = 2,
                 markupToAll = 3 }

local function sig(v, out)
  local t = type(v)
  if t == "number" then out[#out + 1] = string.format("%.1f", v)
  elseif t == "table" then
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    out[#out + 1] = "{"
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "="; sig(v[k], out) end
    out[#out + 1] = "}"
  else out[#out + 1] = tostring(v) end
  out[#out + 1] = ","
end

B.stable = B.stable or {}
B.perfStats = B.perfStats or { sent = 0, kept = 0, removed = 0 }

-- drawFn draws into B[listName] (it clears and refills that list itself); the marks it would redraw unchanged
-- keep their old id.
function B.stableDraw(listName, drawFn, ...)
  if PC().stableMarks == false then return drawFn(...) end
  local st = B.stable[listName] or { bySig = {}, sigOf = {} }
  B.stable[listName] = st
  local oldIds = B[listName] or {}
  local oldBySig = st.bySig
  local newBySig, newSigOf, keep = {}, {}, {}
  B[listName] = {}                      -- the draw function's own "remove all" finds nothing to remove
  local real = {}
  for fname, idx in pairs(ID_ARG) do
    local f = trigger.action[fname]
    if f then
      real[fname] = f
      trigger.action[fname] = function(...)
        local args = { ... }
        local list = B[listName]
        local id = args[idx]
        if not list or id == nil or list[#list] ~= id then return f(...) end   -- not one of this layer's marks
        local parts = { fname, ":" }
        for i = 1, select("#", ...) do if i ~= idx then sig(args[i], parts) else parts[#parts + 1] = "#," end end
        local s = table.concat(parts)
        local pool = oldBySig[s]
        local old = pool and table.remove(pool)
        if old then
          list[#list] = old; keep[old] = true
          B.perfStats.kept = B.perfStats.kept + 1
          newBySig[s] = newBySig[s] or {}; table.insert(newBySig[s], old); newSigOf[old] = s
          return
        end
        B.perfStats.sent = B.perfStats.sent + 1
        newBySig[s] = newBySig[s] or {}; table.insert(newBySig[s], id); newSigOf[id] = s
        return f(...)
      end
    end
  end
  local okDraw, err = pcall(drawFn, ...)
  for fname, f in pairs(real) do trigger.action[fname] = f end
  for _, id in ipairs(oldIds) do
    if not keep[id] then pcall(trigger.action.removeMark, id); B.perfStats.removed = B.perfStats.removed + 1 end
  end
  st.bySig, st.sigOf = newBySig, newSigOf
  if not okDraw then error(err, 0) end
end

local baseDrawStable = B.draw
function B.draw(...) return B.stableDraw("marks", baseDrawStable, ...) end
if B.drawIntel then
  local baseIntelStable = B.drawIntel
  function B.drawIntel(...) return B.stableDraw("intelMarks", baseIntelStable, ...) end
end

-- 2. Difficulty tags are worked out again after each war tick (contacts change then), not per player and line.
local baseOpsTickPerf = B.opsTick
function B.opsTick()
  B.diffCache = {}
  baseOpsTickPerf()
  B.perfTick()
end

-- 3. "DCC perf" in dcs.log every perf.logEveryTicks war ticks: what the server carries, to set against the
--    FPSmon lines. No clock in the mission scripting environment, so counts only.
B.perfCount = B.perfCount or { scenery = 0, captures = 0, ticks = 0 }
local basePerfEvent = B.onOpsEvent
function B.onOpsEvent(e)
  if basePerfEvent then basePerfEvent(e) end
  local ev = world.event
  if e.id == ev.S_EVENT_DEAD and e.initiator
     and ok(Object.getCategory, e.initiator) == (Object.Category.SCENERY or 5) then
    B.perfCount.scenery = B.perfCount.scenery + 1
  elseif e.id == (ev.S_EVENT_BASE_CAPTURED or 10) then
    B.perfCount.captures = B.perfCount.captures + 1
  end
end

function B.perfLine()
  local war = B.war
  local groups, units, dccGroups, dccUnits = 0, 0, 0, 0
  for _, c in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
    for _, g in ipairs(ok(coalition.getGroups, c) or {}) do
      local n = ok(g.getSize, g) or 0
      groups, units = groups + 1, units + n
      local name = ok(g.getName, g) or ""
      if name:sub(1, 4) == "DCC_" then dccGroups, dccUnits = dccGroups + 1, dccUnits + n end
    end
  end
  local players = 0
  for _ in pairs(B.players or {}) do players = players + 1 end
  local cb, cr = 0, 0
  for _ in pairs(war.state.contacts.blue or {}) do cb = cb + 1 end
  for _ in pairs(war.state.contacts.red or {}) do cr = cr + 1 end
  local open = 0
  for _, m in pairs(war.state.missions or {}) do if m.status == "open" then open = open + 1 end end
  local wr, ws = 0, 0
  for _, w in ipairs(war.state.wrecks or {}) do if w.scenery then ws = ws + 1 else wr = wr + 1 end end
  local ps = B.perfStats
  local line = string.format("DCC perf: players %d, groups %d (DCC %d), units %d (DCC %d), contacts B%d/R%d, "
    .. "missions open %d, marks %d+%d (sent %d, kept %d, removed %d), wrecks %d+%d buildings, "
    .. "buildings destroyed %d, base captures %d", players, groups, dccGroups, units, dccUnits, cb, cr, open,
    #(B.marks or {}), #(B.intelMarks or {}), ps.sent, ps.kept, ps.removed, wr, ws, B.perfCount.scenery,
    B.perfCount.captures)
  ps.sent, ps.kept, ps.removed = 0, 0, 0
  return line
end

function B.perfTick()
  local every = PC().logEveryTicks or 1
  if every <= 0 then return end
  B.perfCount.ticks = B.perfCount.ticks + 1
  if B.perfCount.ticks % every == 0 then
    local s, line = pcall(B.perfLine)
    if s then U.log("%s", line) end
  end
end
