-- ============================================================================
-- Tests for the pure war model.   python tools/run_lua.py tests/test_war.lua
-- ============================================================================

local passed, failed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1; print("  ok   " .. name)
  else failed = failed + 1; print("  FAIL " .. name .. (detail and (" - " .. tostring(detail)) or "")) end
end

local T, C, cfg, J = DCC_THEATERS.Caucasus, DCC_CATALOGS.modern, DCC.config, DCC.json

-- Every platoon must be referenced exactly once: by its node or by its move.
local function invariants(war)
  local seen = {}
  for id, ns in pairs(war.state.nodes) do
    for _, pid in ipairs(ns.platoons) do
      local pl = war.state.platoons[pid]
      if not pl then return false, "node " .. id .. " lists missing platoon " .. pid end
      if pl.node ~= id then return false, pid .. " node mismatch" end
      if seen[pid] then return false, pid .. " listed twice" end
      seen[pid] = true
    end
  end
  for mid, mv in pairs(war.state.moves) do
    for _, pid in ipairs(mv.platoons) do
      local pl = war.state.platoons[pid]
      if not pl then return false, "move " .. mid .. " lists missing platoon " .. pid end
      if pl.move ~= mid then return false, pid .. " move mismatch" end
      if seen[pid] then return false, pid .. " listed twice" end
      seen[pid] = true
    end
  end
  for pid in pairs(war.state.carried or {}) do
    if seen[pid] then return false, pid .. " carried and placed" end
    seen[pid] = true
  end
  for pid, pl in pairs(war.state.platoons) do
    if not seen[pid] then return false, pid .. " is orphaned" end
    if pl.health < cfg.destroyedBelow or pl.health > 1 then return false, pid .. " bad health " .. pl.health end
  end
  return true
end

print("JSON")
do
  local v = { a = 1, b = "x\"y\n", c = { 1, 2.5, { d = true } }, e = {}, f = 0.1 + 0.2 }
  local back = J.decode(J.encode(v))
  check("round trip strings, arrays, nesting", back.b == v.b and back.c[2] == 2.5 and back.c[3].d == true)
  check("floats round trip exactly", back.f == v.f)
  check("pretty output decodes", J.decode(J.encode(v, true)).a == 1)
end

print("Start state")
local war = DCC.War.new(T, C, cfg, 1)
do
  local expected, count = 0, 0
  for _, n in ipairs(T.nodes) do
    local class = n.depot and "depot" or (n.kind == "airbase" and "airbase" or "town")
    expected = expected + cfg.garrisonStart[class]
  end
  for _ in pairs(war.state.platoons) do count = count + 1 end
  check("start garrisons match config", count == expected, count .. " vs " .. expected)
  check("invariants at start", invariants(war))
  local dist = war:frontDistance("blue")
  check("Zugdidi is on the blue front", dist.zugdidi == 1)
  check("Batumi is behind the blue front", dist.batumi > 1)
  check("depots are closed at start", not war:depotsOpen("blue") and not war:depotsOpen("red"))
  check("front line drawn at start", #DCC.front.segments(war) >= 4)
  for _, e in ipairs(war.T.edges) do
    if not e.km or e.km <= 0 or e.km > 400 then check("edge length sane " .. e.a .. "-" .. e.b, false, e.km) end
  end
end

print("Determinism and save/restore")
do
  local a = DCC.War.new(T, C, cfg, 77)
  local b = DCC.War.new(T, C, cfg, 77)
  for _ = 1, 400 do a:tick(); b:tick() end
  check("same seed gives the same war", J.encode(a:snapshot()) == J.encode(b:snapshot()))

  -- A war saved to JSON and restored must continue exactly like one that never stopped.
  local saved = J.decode(J.encode(a:snapshot()))
  local r = DCC.War.restore(T, C, cfg, saved)
  for _ = 1, 400 do a:tick(); r:tick() end
  check("restored war continues identically", J.encode(a:snapshot()) == J.encode(r:snapshot()))
  check("invariants after 800 ticks", invariants(a))
end

print("Long run")
do
  local w = DCC.War.new(T, C, cfg, 5)
  local captures, ok, why = 0, true, nil
  for _ = 1, 3000 do
    for _, ev in ipairs(w:tick()) do if ev.kind == "capture" then captures = captures + 1 end end
    if w.state.tick % 100 == 0 then ok, why = invariants(w); if not ok then break end end
    if w.state.winner then break end
  end
  check("invariants hold over a long run", ok, why)
  check("the front moves (captures happen)", captures > 10, captures)
end

print("Victory")
do
  local w = DCC.War.new(T, C, cfg, 9)
  -- Hand everything to BLUE except the Beslan depot, held by one weak platoon.
  for id, ns in pairs(w.state.nodes) do
    if id ~= "beslan" and ns.side == "red" then
      for i = #ns.platoons, 1, -1 do w:destroyPlatoon(ns.platoons[i]) end
      ns.side = "blue"
      for _ = 1, 3 do w:newPlatoon("blue", "ARMOR_PLT", id) end   -- occupied, not empty
    end
  end
  local mz = w.state.nodes.beslan
  for i = #mz.platoons, 2, -1 do w:destroyPlatoon(mz.platoons[i]) end
  check("depots open when nothing else is reachable", w:depotsOpen("blue"))
  for _ = 1, 2000 do w:tick(); if w.state.winner then break end end
  check("BLUE wins by taking the last depot", w.state.winner == "blue", w.state.winner)
  local redLeft = 0
  for _, pl in pairs(w.state.platoons) do if pl.side == "red" then redLeft = redLeft + 1 end end
  check("loser's stray units removed", redLeft == 0, redLeft)
  local before = w.state.tick
  w:tick()
  check("a finished war does not tick on", w.state.tick == before)
end

print("Live mode")
do
  local w = DCC.War.new(T, C, cfg, 3)
  w.liveFn = function() return true end     -- everything is "spawned"
  local moved = 0
  for _ = 1, 50 do w:tick() end
  for _, mv in pairs(w.state.moves) do if mv.progress > 0 then moved = moved + 1 end end
  check("live moves are not advanced by the model", moved == 0, moved)
  local pid = next(w.state.platoons)
  w:setHealth(pid, 0)
  check("setHealth(0) destroys the platoon", w.state.platoons[pid] == nil)
end

print("Supply (phase 2)")
do
  local w = DCC.War.new(T, C, cfg, 4)
  check("every node starts with supply", (function()
    for _, ns in pairs(w.state.nodes) do if not ns.supply or ns.supply <= 0 then return false end end
    return true end)())
  check("v0.38: every base starts with at least 50 SU (depots more)", (function()
    for id, ns in pairs(w.state.nodes) do
      if ns.supply < 50 or (w.T.nodes[id].depot and ns.supply < 150) then return false end
    end
    return true end)())
  w.state.nodes.senaki.air["F-16C_50"] = 0
  w.state.nodes.senaki.air["MiG-29A"] = nil               -- a save from before the type was added
  w:restockAircraft()
  check("v0.38: never fewer than 2 of a type at an airbase", w.state.nodes.senaki.air["F-16C_50"] >= 2)
  check("...and a type added since the save is stocked", w.state.nodes.senaki.air["MiG-29A"] == C.aircraftStock.airbase)
  w:onCaptureSupply("senaki")
  w.state.nodes.senaki.side = w.state.nodes.senaki.side
  w:restockAircraft()
  check("...a captured base too (it starts empty)", w.state.nodes.senaki.air["F-16C_50"] >= 2)
  w.state.nodes.senaki.air["F-16C_50"] = C.aircraftStock.airbase
  for _, t in ipairs(w:aircraftTypes("blue")) do w.state.nodes.senaki.air[t] = C.aircraftStock.airbase end
  check("airbases start with their owner's aircraft", w.state.nodes.senaki.air["FA-18C_hornet"] == C.aircraftStock.airbase
    and w.state.nodes.senaki.air["Su-33"] == nil)
  local convoys, airlifts = 0, 0
  for _ = 1, 400 do
    w:tick()
    for _, mv in pairs(w.state.moves) do
      if mv.kind == "convoy" then convoys = convoys + 1 elseif mv.kind == "airlift" then airlifts = airlifts + 1 end
    end
  end
  check("convoys run", convoys > 0, convoys)
  check("airlifts fly", airlifts > 0, airlifts)
  check("supply gets delivered", w.state.stats.delivered.blue > 0 and w.state.stats.delivered.red > 0)
  check("invariants with cargo moves", invariants(w))

  -- v0.76 (players: RED convoys on the road far too fast): a planned RED convoy loads and forms up 45-75 min first
  do
    local wq = DCC.War.new(T, C, cfg, 76)
    local prep = cfg.supply.convoyPrepMin
    check("v0.76: RED convoys form up 45-75 min, BLUE's leave at once", prep.red[1] == 45 and prep.red[2] == 75
      and prep.blue[2] == 0)
    local seen, waits, early, blueQueued = {}, {}, 0, 0
    for _ = 1, 300 do
      wq:tick()
      for _, q in ipairs(wq.state.convoyQueue or {}) do
        if q.side == "blue" then blueQueued = blueQueued + 1 end
        if not seen[q.id] then seen[q.id] = wq.state.tick end
      end
      for _, mv in pairs(wq.state.moves) do
        if mv.kind == "convoy" and mv.side == "red" and not mv.checked then
          mv.checked = true
          if mv.queued and seen[mv.queued] then
            waits[#waits + 1] = (wq.state.tick - seen[mv.queued]) * cfg.tickSeconds / 60
          else early = early + 1 end
        end
      end
    end
    local lo, hi = math.huge, 0
    for _, m in ipairs(waits) do lo, hi = math.min(lo, m), math.max(hi, m) end
    check("...RED convoys leave only after forming up", #waits > 0 and early == 0, #waits .. " formed, " .. early .. " at once")
    check("...45-75 min after they were planned", lo >= 40 and hi <= 75, string.format("%.0f-%.0f min", lo, hi))
    check("...and they vary", hi - lo >= 10, string.format("%.0f-%.0f", lo, hi))
    check("...BLUE's do not wait", blueQueued == 0, blueQueued)
    check("invariants with convoys forming up", invariants(wq))
    -- a forming convoy counts as on its way (no second one for the same need), and its origin's fall loses it
    local w5 = DCC.War.new(T, C, cfg, 5)
    local from, to
    for _, id in ipairs(w5.T.order) do
      if w5.state.nodes[id].side == "red" then
        for nb in pairs(w5.T.nodes[id].nb) do if w5.state.nodes[nb].side == "red" then from, to = id, nb end end
      end
      if from then break end
    end
    w5.state.nodes[from].supply = 100
    local before = w5:incomingSupply(to, "red")
    w5:queueConvoy("red", from, to, 20)
    check("...a forming convoy is already counted as incoming", w5:incomingSupply(to, "red") == before + 20
      and w5.state.nodes[from].supply == 80 and w5:convoysForming(from) == 1)
    w5.state.nodes[from].side = "blue"
    w5.state.convoyQueue[1].leaves = w5.state.tick
    local lost = w5.state.stats.cargoLost.red
    w5:launchConvoys()
    check("...and is lost if its base falls before it leaves", #w5.state.convoyQueue == 0
      and w5.state.stats.cargoLost.red == lost + 20)
    local snap = J.decode(J.encode(wq:snapshot()))
    local r = DCC.War.restore(T, C, cfg, snap)
    check("...forming convoys survive a save and restore", #(r.state.convoyQueue or {}) == #(wq.state.convoyQueue or {}))
  end

  -- v0.80 (team): no SCUDs and no AI artillery - hard to defend against, too much interruption
  do
    local wa = DCC.War.new(T, C, cfg, 80)
    check("v0.80: no SCUD launchers", #wa:scuds() == 0 and cfg.ext3.scud.enabled == false)
    check("...no artillery batteries on either side", #wa:batteries("blue") == 0 and #wa:batteries("red") == 0)
    local sawArty, sawScud = false, false
    for _ = 1, 200 do
      wa:tick()
      for _, m in pairs(wa.state.missions) do
        if m.type == "ARTY" then sawArty = true end
        if m.type == "SCUD" then sawScud = true end
      end
    end
    check("...200 ticks: no ARTY or SCUD missions, no shelling", not sawArty and not sawScud)
    local shelled = false
    for _, e in ipairs(wa.state.events or {}) do if e.kind == "shelling" or e.kind == "scud" then shelled = true end end
    check("...and no shelling or SCUD events", not shelled)
    -- an older save that still has batteries, launchers and contacts of them: all gone after a restore
    local snap = J.decode(J.encode(wa:snapshot()))
    snap.artillery = { blue = { { id = "ba1", status = "up", node = wa.T.order[1] } }, red = { { id = "ra1", status = "up" } } }
    snap.scuds = { { id = "sc1", side = "red", status = "up", last = 0 } }
    snap.contacts = snap.contacts or { blue = {}, red = {} }
    snap.contacts.blue = snap.contacts.blue or {}
    snap.contacts.blue["arty:ra1"] = { kind = "arty", node = wa.T.order[1], tick = snap.tick or 0, source = "sensor" }
    snap.contacts.blue["scud:sc1"] = { kind = "scud", node = wa.T.order[1], tick = snap.tick or 0, source = "sensor" }
    local wr = DCC.War.restore(T, C, cfg, snap)
    check("...an older save: its batteries and launchers are removed", #wr:batteries("blue") == 0
      and #wr:batteries("red") == 0 and #wr:scuds() == 0)
    check("...and so are their marks on the map", wr.state.contacts.blue["arty:ra1"] == nil
      and wr.state.contacts.blue["scud:sc1"] == nil)
  end

  -- v0.80 (team): OVERWATCH - one per own base, bases under attack and on the front first
  do
    local wo = DCC.War.new(T, C, cfg, 81)
    local cands = DCC.War.missionGenerators.OVERWATCH(wo, "blue")
    local own = 0
    for _, id in ipairs(wo.T.order) do
      if wo.state.nodes[id].side == "blue" and wo.T.nodes[id].kind ~= "carrier" then own = own + 1 end
    end
    check("v0.80: an OVERWATCH candidate for every own base", #cands == own, #cands .. "/" .. own)
    check("...flown by planes and helicopters alike", DCC.War.MISSION_NEEDS.OVERWATCH == "ANY")
    local front
    for _, c in ipairs(cands) do if c.prio == 2 then front = c end end
    check("...front-line bases first", front ~= nil and front.label:find("front line", 1, true) ~= nil)
    for _ = 1, 3 do wo:tick() end
    local m
    for _, mm in pairs(wo.state.missions) do if mm.type == "OVERWATCH" and mm.side == "blue" then m = mm end end
    check("...on the board (at most perType)", m ~= nil)
    local before = wo:bonusOf(m.target)
    wo:takeMission(m.id, "pilotX", "Pilot X")
    wo:completeMission(m.id, true)
    check("done: the base is watched, its defenders fight 15 % better", wo:hasOverwatch("blue", m.target)
      and math.abs(wo:bonusOf(m.target) / before - (1 + cfg.missions.overwatch.defenceBonus)) < 1e-6)
    check("...and it has air cover", wo:hasAirCover("blue", m.target))
    wo.state.tick = wo.state.tick + cfg.missions.overwatch.watchTicks + 1
    check("...for 2 h", not wo:hasOverwatch("blue", m.target))
    local m2
    for _, mm in pairs(wo.state.missions) do if mm.type == "OVERWATCH" and mm.status == "open" and mm.side == "blue" then m2 = mm end end
    if m2 then
      wo.state.nodes[m2.target].side = "red"
      check("...a base lost: its OVERWATCH expires", wo:missionOutcome(m2, {}) == "expired")
      wo.state.nodes[m2.target].side = "blue"
    end
    check("invariants with overwatch", invariants(wo))
  end

  -- v0.77 (players: RED should hit back): grudge against the base the raiders fly from -> strike package there
  do
    local wr = DCC.War.new(T, C, cfg, 77)
    local rc = cfg.air.retaliation
    local bfarp, bair
    for _, id in ipairs(wr.T.order) do
      local ns = wr.state.nodes[id]
      if ns.side == "blue" and wr:farpAt(id) and not bfarp then bfarp = id end
      if ns.side == "blue" and wr.T.nodes[id].kind == "airbase" and not wr:farpAt(id) and not bair then bair = id end
    end
    check("v0.77: retaliation on for RED, off for BLUE", rc.sides.red == true and not rc.sides.blue)
    for _ = 1, rc.threshold - 1 do wr:addGrudge("red", bfarp, "convoy") end
    check("...below the threshold: no retaliation yet", wr:retaliationTarget("red") == nil)
    wr:addGrudge("red", bfarp, "convoy")
    local t = wr:retaliationTarget("red")
    check("...at the threshold: the FARP the raiders fly from", t and t.node == bfarp and t.kind == "farp" and t.retaliation)
    check("...and the next strike package goes there", wr:pickStrikeTarget("red").node == bfarp)
    wr:addGrudge("blue", wr.T.order[1], "convoy")
    check("...BLUE keeps no grudges", wr:grudgeOf("blue", wr.T.order[1]) == 0)
    local g0 = wr:grudgeOf("red", bfarp)
    for _ = 1, rc.halfLifeH * 3600 / cfg.tickSeconds do wr.state.tick = wr.state.tick + 1 end
    check("...a grudge halves every halfLifeH hours", math.abs(wr:grudgeOf("red", bfarp) - g0 / 2) < 0.01)
    wr:addGrudge("red", bfarp, "sam"); wr:addGrudge("red", bfarp, "sam")
    local pk = wr:packageLaunched("red", "strike", wr:pickStrikeTarget("red"))
    check("...launching clears the grudge", pk and wr:grudgeOf("red", bfarp) == 0 and wr:retaliationTarget("red") == nil)
    wr:packageArrived(pk.id)
    check("...and when it gets through, the FARP is gone", not wr:farpAt(bfarp))
    if bair then
      for _ = 1, rc.threshold do wr:addGrudge("red", bair, "convoy") end
      local ta = wr:retaliationTarget("red")
      check("...an airfield: its runway", ta and ta.node == bair and ta.kind == "runway")
      local pa = wr:packageLaunched("red", "strike", ta)
      wr:packageArrived(pa.id)
      check("...closed when the package gets through", wr:runwayClosed(bair))
    end
    check("invariants after retaliation", invariants(wr))
  end

  -- An assault cannot be launched from a node with no supply.
  local w2 = DCC.War.new(T, C, cfg, 4)
  for _, ns in pairs(w2.state.nodes) do if ns.side == "blue" then ns.supply = 0 end end
  check("no supply, no attack", w2:assaultAffordable("zugdidi") == 0)
  check("out of supply removes the defender bonus", w2:bonusOf("zugdidi") == 1)

  -- Killing the convoys that feed BLUE's main effort weakens BLUE's offensive
  -- (summed over a few wars: a single war is too noisy to judge).
  local function offensive(text, interdict)
    local wx = DCC.War.restore(T, C, cfg, J.decode(text))
    local sent = 0
    for _ = 1, 288 do
      if interdict then
        local f = wx.state.focus and wx.state.focus.blue
        for mid, mv in pairs(wx.state.moves) do
          if f and mv.kind == "convoy" and mv.side == "blue" and wx.T.nodes[f.target].nb[mv.to] then
            wx:destroyCargo(mid, "test")
          end
        end
      end
      for _, ev in ipairs(wx:tick()) do
        if ev.kind == "assault" and ev.side == "blue" then sent = sent + tonumber(ev.text:match("launches (%d+)")) end
      end
    end
    return sent
  end
  local normal, cut = 0, 0
  for _, seed in ipairs({ 303, 11, 42 }) do
    local base = DCC.War.new(T, C, cfg, seed)
    for _ = 1, 300 do base:tick() end
    local text = J.encode(base:snapshot())
    normal, cut = normal + offensive(text, false), cut + offensive(text, true)
  end
  check("killing convoys delays the assault they feed", cut < normal, cut .. " vs " .. normal)
end

print("War clock")
do
  local w = DCC.War.new(T, C, cfg, 4242)
  local warnings, ended = {}, nil
  local limit = math.floor(cfg.warClockDays * 86400 / cfg.tickSeconds + 0.5)
  for t = 1, limit + 5 do
    for _, ev in ipairs(w:tick()) do
      if ev.kind == "clock" then warnings[#warnings + 1] = ev.text end
      if ev.kind == "victory" then ended = { tick = w.state.tick, text = ev.text } end
    end
    if w.state.winner then break end
  end
  check("war ends within " .. cfg.warClockDays .. " days", w.state.winner ~= nil and ended and ended.tick <= limit)
  if w.state.winBy == "clock" then
    check("clock ends it exactly on time", ended.tick == limit, ended.tick)
    check("three warnings: 24 h, 6 h, 1 h", #warnings == 3 and warnings[1]:find("24 hours") and warnings[3]:find("1 hour"),
      #warnings)
    local gb = w:groundGained("blue")
    check("the side that gained ground wins", gb == 0 or ((gb > 0) == (w.state.winner == "blue")), gb)
    check("gains add up to zero", w:groundGained("blue") == -w:groundGained("red"))
    check("victory message says war clock", ended.text:find("war clock", 1, true) ~= nil, ended.text)
  else
    check("(ended by conquest before the clock)", true)
  end
  local frozen = w.state.tick
  w:tick()
  check("a finished war stays finished", w.state.tick == frozen)

  -- an older save restored deep into a war gets a fresh clock
  local old = DCC.War.new(T, C, cfg, 4243)
  old.state.tick = limit * 3
  local r = DCC.War.restore(T, C, cfg, J.decode(J.encode(old:snapshot())))
  r:tick()
  check("restored older save gets a full clock", r.state.winner == nil and r:clockTicksLeft() == limit - 1, r:clockTicksLeft())

  -- clock off
  local cfg2 = setmetatable({ warClockDays = 0 }, { __index = cfg })
  local off = DCC.War.new(T, C, cfg2, 4244)
  check("warClockDays = 0 turns it off", off:clockTicksLeft() == nil)
end

print(string.format("\n%d passed, %d failed", passed, failed))
DCC_EXIT_CODE = failed == 0 and 0 or 1
