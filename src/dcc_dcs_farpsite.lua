-- ============================================================================
-- Danica Dynamic Campaign - FARP site survey (DCS bridge), v0.74
-- Loads after dcc_dcs_world.lua.
-- ----------------------------------------------------------------------------
-- The FARP pads are baked into the .miz by tools/make_mission.py, 1.5 km east (BLUE) or west (RED) of each
-- town - blind, because only DCS knows where the buildings, slopes, roads and water are. Players found pads in
-- the middle of towns and woods (beta 24 Nov). So, once per mission:
--   * the survey rates every FARP spot in DCS (buildings within buildingM, slope, water, roads) and looks for a
--     clear, flat spot nearby on the same side of the town;
--   * a player can mark a better spot on the F10 map: a marker whose text is "FARP <town>" (trees cannot be
--     seen by a script - a pilot can);
--   * the result goes to Saved Games\DCS\DCC\farp_sites_<Map>.json. Copy that file to theaters/farp_sites/ in
--     the repository and rebuild the .miz: make_mission.py puts the pads there (a marked spot before the
--     survey's, the survey's before the old blind one).
-- The pads cannot move while a mission runs (they are airbases baked into the .miz).
-- v0.81.1: when that side of the town has no clear spot, the survey looks all round it out to 8 km (RED's side of
-- a coastal town is the sea), and last for a nearly clear one (relaxBuildings, relaxSlopeM).
-- ============================================================================

local B, U = DCC.dcs, DCC.util

local function SC() return DCC.config.world.farpSurvey or {} end
local function ok(f, ...)
  local s, r = pcall(f, ...)
  if s then return r end
  return nil
end

local SIDES = { "blue", "red" }
B.farpSites = B.farpSites or {}

-- How good a spot is for a FARP (centre of the two pads). Lower score is better; ok = usable.
function B.farpSiteScore(x, z)
  local c = SC()
  local r = c.clearM or 150
  local st = land.SurfaceType or {}
  local hmin, hmax, wet, road = math.huge, -math.huge, 0, 0
  for i = 0, 8 do
    local px, pz = x, z
    if i > 0 then
      local a = (i - 1) * math.pi / 4
      px, pz = x + math.cos(a) * r, z + math.sin(a) * r
    end
    local s = ok(land.getSurfaceType, { x = px, y = pz })
    if s == st.WATER or s == st.SHALLOW_WATER then wet = wet + 1
    elseif s == st.ROAD or s == st.RUNWAY then road = road + 1 end
    local h = ok(land.getHeight, { x = px, y = pz }) or 0
    hmin, hmax = math.min(hmin, h), math.max(hmax, h)
  end
  local bld = 0
  if world.searchObjects and Object and Object.Category and Object.Category.SCENERY then
    local vol = { id = world.VolumeType.SPHERE, params = { point = { x = x, y = hmin, z = z }, radius = c.buildingM or 250 } }
    pcall(world.searchObjects, Object.Category.SCENERY, vol, function() bld = bld + 1; return true end)
  end
  local slope = hmax - hmin
  local usable = wet == 0 and road <= (c.maxRoadPoints or 1) and slope <= (c.maxSlopeM or 6)
    and bld <= (c.maxBuildings or 0)
  return { ok = usable, score = bld * 10 + slope + road * 5 + wet * 50, buildings = bld, slope = slope,
           wet = wet, road = road }
end

-- Where a side's pads stand now: the middle of its pads (they stand 60 m apart, north of the first).
function B.farpPadCentre(id, side)
  local ab = ok(Airbase.getByName, "DCC_FARP_" .. id .. "_" .. side)
  local p = ab and ok(ab.getPoint, ab)
  if not p then return nil end
  local n = DCC.config.world.farpPads or 1
  return { x = p.x + (n - 1) * 30, z = p.z }
end

local function ll(p)
  local lat, lon = coord.LOtoLL({ x = p.x, y = 0, z = p.z })
  return math.floor(lat * 1e5 + 0.5) / 1e5, math.floor(lon * 1e5 + 0.5) / 1e5
end

-- Survey one town for one side: rate the pads where they are, and find the best spot on that side of the town.
function B.surveyFarpSite(id, side)
  local c = SC()
  local town = B.nodePos[id]
  local now = B.farpPadCentre(id, side)
  if not town or not now then return nil end
  local rec = { now = B.farpSiteScore(now.x, now.z) }
  rec.now.lat, rec.now.lon = ll(now)
  local sign = (side == "blue") and 1 or -1           -- BLUE's pads east of the town (+z), RED's west
  -- v0.81.1: the other side's pads (its spot if surveyed already) - the two FARPs stay apart
  local other = side == "blue" and "red" or "blue"
  local orec = B.farpSites[id] and B.farpSites[id][other]
  local op = (orec and orec.best) or B.farpPadCentre(id, other)
  local apart = (c.minApartKm or 1.2) * 1000
  -- pass 1: own side of the town, no buildings, flat (as v0.74)
  -- pass 2 (v0.81.1): all round the town and further out - RED's side of a coastal town is the sea
  -- pass 3 (v0.81.1): the best nearly clear spot (a few buildings, a little slope) - better than a town centre
  local passes = {
    { rings = c.ringsKm or { 1.5, 2.5, 3.5, 4.5 }, anySide = false },
    { rings = c.wideRingsKm or { 1.5, 2.5, 3.5, 4.5, 6, 8 }, anySide = true },
    { rings = c.wideRingsKm or { 1.5, 2.5, 3.5, 4.5, 6, 8 }, anySide = true, relaxed = true },
  }
  local best
  for pass, ps in ipairs(passes) do
    for _, km in ipairs(ps.rings) do
      local n = c.bearings or 16
      for k = 0, n - 1 do
        local a = k * 2 * math.pi / n
        local dx, dz = math.cos(a) * km * 1000, math.sin(a) * km * 1000
        local x, z = town.x + dx, town.z + dz
        local sideOk = ps.anySide or dz * sign >= (c.sideMarginM or 300)
        local farOk = not op or not ps.anySide or (x - op.x) ^ 2 + (z - op.z) ^ 2 >= apart ^ 2
        if sideOk and farOk then
          local s = B.farpSiteScore(x, z)
          s.score = s.score + km * (c.kmPenalty or 2)
          local usable = s.ok or (ps.relaxed and s.wet == 0 and s.road <= (c.maxRoadPoints or 1)
            and s.buildings <= (c.relaxBuildings or 5) and s.slope <= (c.relaxSlopeM or 9))
          if usable and (not best or s.score < best.score) then
            best = s
            best.x, best.z, best.km, best.pass = x, z, km, pass
          end
        end
      end
    end
    if best then break end
  end
  if best then best.lat, best.lon = ll(best) end
  rec.best = best
  B.farpSites[id] = B.farpSites[id] or {}
  B.farpSites[id][side] = rec
  local cur = rec.now
  U.log("FARP site %s %s: now %d building(s) within %d m, %.0f m slope%s%s -> %s", id, side, cur.buildings,
    c.buildingM or 250, cur.slope, cur.wet > 0 and ", water" or "", cur.road > (c.maxRoadPoints or 1) and ", road" or "",
    cur.ok and "fine where it is" or (best and string.format("suggest %.5f, %.5f (%d buildings, %.0f m slope, %.1f km out%s)",
      best.lat, best.lon, best.buildings, best.slope, best.km,
      best.pass == 2 and ", other side of the town" or (best.pass == 3 and ", nearly clear" or ""))
      or "no clear spot found within 8 km - mark one on the F10 map"))
  return rec
end

-- The file for the repository: per town and side the spot to build the pads at, and where it came from.
function B.writeFarpSites()
  local war = B.war
  local marks = war.state.farpMarks or {}
  local out = { map = war.T.name, version = DCC.config.version, sites = {} }
  for _, id in ipairs(war.T.order) do
    if war:canHaveFarp(id) then
      local e = {}
      for _, side in ipairs(SIDES) do
        local m = marks[id] and marks[id][side]
        local r = B.farpSites[id] and B.farpSites[id][side]
        if m then
          e[side] = { lat = m.lat, lon = m.lon, source = "mark", by = m.by }
        elseif r and r.now.ok then
          e[side] = { lat = r.now.lat, lon = r.now.lon, source = "now" }
        elseif r and r.best then
          e[side] = { lat = r.best.lat, lon = r.best.lon, source = "survey", buildings = r.best.buildings,
                      slope = math.floor(r.best.slope + 0.5), was = { buildings = r.now.buildings,
                      slope = math.floor(r.now.slope + 0.5) } }
        elseif r then
          e[side] = { lat = r.now.lat, lon = r.now.lon, source = "now", problem = true,
                      buildings = r.now.buildings, slope = math.floor(r.now.slope + 0.5) }
        end
      end
      if next(e) then out.sites[id] = e end
    end
  end
  local s, text = pcall(DCC.json.encode, out)
  if s and DCC.persist and DCC.persist.writeFile then
    DCC.persist.writeFile("farp_sites_" .. war.T.name .. ".json", text)
  end
  return out
end

-- Run the survey a town at a time (stepSec apart), startSec after mission start; then write the file.
function B.startFarpSurvey()
  local c = SC()
  if c.enabled == false then return end
  local jobs = {}
  for _, id in ipairs(B.war.T.order) do
    if B.war:canHaveFarp(id) then
      for _, side in ipairs(SIDES) do jobs[#jobs + 1] = { id, side } end
    end
  end
  local i, bad = 0, 0
  local function step()
    i = i + 1
    local j = jobs[i]
    if not j then
      B.writeFarpSites()
      B.farpSurveyDone = true
      U.log("FARP site survey done: %d of %d FARP spots are in towns, woods' edges or on slopes - see farp_sites_%s.json",
        bad, #jobs, B.war.T.name)
      return nil
    end
    local s, r = pcall(B.surveyFarpSite, j[1], j[2])
    if not s then U.log("ERROR FARP survey %s %s: %s", j[1], j[2], tostring(r))
    elseif r and not r.now.ok then bad = bad + 1 end
    return timer.getTime() + (c.stepSec or 1)
  end
  timer.scheduleFunction(function() local s, r = pcall(step); if s then return r end end, nil,
    timer.getTime() + (c.startSec or 120))
end

-- A player's F10 marker "FARP <town>" (town name or id) marks the spot for his side's pads there.
function B.farpMark(text, pos, side, by)
  if type(text) ~= "string" or not pos or not side then return false end
  local want = text:lower():match("^%s*farp%s+(.-)%s*$")
  if not want or want == "" then return false end
  local war = B.war
  local id
  for _, nid in ipairs(war.T.order) do
    if war:canHaveFarp(nid) and (nid:lower() == want or war:nodeName(nid):lower() == want) then id = nid; break end
  end
  local coal = side == "blue" and coalition.side.BLUE or coalition.side.RED
  if not id then
    trigger.action.outTextForCoalition(coal, string.format("FARP marker: no town called \"%s\".", want), 10)
    return false
  end
  local town = B.nodePos[id]
  local d = math.sqrt((pos.x - town.x) ^ 2 + (pos.z - town.z) ^ 2)
  if d > (SC().markMaxKm or 6) * 1000 then
    trigger.action.outTextForCoalition(coal, string.format("FARP marker: %s is %.1f km away - mark a spot within %d km.",
      war:nodeName(id), d / 1000, SC().markMaxKm or 6), 10)
    return false
  end
  local lat, lon = ll(pos)
  war.state.farpMarks = war.state.farpMarks or {}
  war.state.farpMarks[id] = war.state.farpMarks[id] or {}
  war.state.farpMarks[id][side] = { lat = lat, lon = lon, by = by }
  local s = B.farpSiteScore(pos.x, pos.z)
  trigger.action.outTextForCoalition(coal, string.format("FARP spot for %s noted (%d buildings within %d m, %.0f m slope). "
    .. "It is used from the next mission build.", war:nodeName(id), s.buildings, SC().buildingM or 250, s.slope), 15)
  U.log("FARP site %s %s marked at %.5f, %.5f by %s", id, side, lat, lon, tostring(by))
  B.writeFarpSites()
  return true
end

local MARK_ADDED, MARK_CHANGE = 25, 26
local baseOps = B.onOpsEvent
function B.onOpsEvent(e)
  if baseOps then baseOps(e) end
  local ev = world.event
  if e.id == (ev.S_EVENT_MARK_ADDED or MARK_ADDED) or e.id == (ev.S_EVENT_MARK_CHANGE or MARK_CHANGE) then
    local side = (e.coalition == coalition.side.BLUE and "blue") or (e.coalition == coalition.side.RED and "red") or nil
    local u = e.initiator
    local by = u and ok(u.getPlayerName, u) or (u and ok(u.getName, u))
    local s, r = pcall(B.farpMark, e.text, e.pos, side, by)
    if not s then U.log("ERROR FARP marker: %s", tostring(r)) end
  end
end
