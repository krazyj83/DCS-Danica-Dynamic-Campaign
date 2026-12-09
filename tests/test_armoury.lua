-- ============================================================================
-- Warehouse armoury (the test mission's mode): weapon names from DCS, tested
-- once, shelves stocked by base supply and paid for, F10 > Armoury test.
--   python tools/run_lua.py tests/test_armoury.lua
-- ============================================================================

local passed, failed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1; print("  ok   " .. name)
  else failed = failed + 1; print("  FAIL " .. name .. (detail and (" - " .. tostring(detail)) or "")) end
end

dofile(DCC_ROOT .. "/tests/dcs_mock.lua")
MOCK.writedir = (arg[1] or "/tmp") .. "/dcc_arm_" .. tostring(os.time()) .. "/"
os.execute('mkdir -p "' .. MOCK.writedir .. '"')
local T = DCC_THEATERS.Caucasus
MOCK.buildAirbases(T)
-- v0.44: the generated mission's FARP pads (2 per town and side)
for _, n in ipairs(T.nodes) do
  if n.kind == "town" then
    local p = coord.LLtoLO(n.lat, n.lon, 0)
    for _, sfx in ipairs({ "", "_2" }) do
      MOCK.addFarp("DCC_FARP_" .. n.id .. "_blue" .. sfx, p.x + 1500, p.z + (sfx == "" and 0 or 60), 2)
      MOCK.addFarp("DCC_FARP_" .. n.id .. "_red" .. sfx, p.x - 1500, p.z + (sfx == "" and 0 or 60), 1)
    end
  end
end
MOCK.addTemplates()

-- What this fake DCS knows: a resource map, and warehouses that refuse unknown names.
local KNOWN = {
  "weapons.missiles.AIM_120C", "weapons.missiles.AIM_9X", "weapons.missiles.AGM_88C", "weapons.missiles.AGM_65D",
  "weapons.missiles.AGM_114K", "weapons.missiles.R_77", "weapons.missiles.R_73", "weapons.missiles.Vikhr_M",
  "weapons.bombs.GBU_12", "weapons.bombs.GBU_38", "weapons.bombs.Mk_82", "weapons.bombs.FAB_500",
  "weapons.nurs.HYDRA_70_M151", "weapons.nurs.S-8KOM", "weapons.droptanks.FuelTank_350L",
}
local known = {}
for _, n in ipairs(KNOWN) do known[n] = true end
Warehouse = { getResourceMap = function()
  local m = {}
  for _, n in ipairs(KNOWN) do m[n] = { wsType = { 4, 4, 7, 1 } } end
  m["weapons.missiles.NOT_IN_THIS_DCS"] = {}
  return m
end }
for _, ab in pairs(MOCK.airbases) do
  local wh = ab.wh
  wh.setItem = function(self, t, n) if known[t] or not t:find("^weapons%.") then self.items[t] = n end end
  wh.getInventory = function(self) return { weapon = {}, aircraft = self.items } end
end
known["weapons.missiles.NOT_IN_THIS_DCS"] = nil

DCC_ARMOURY_MODE = "warehouse"
DCC_TEST_MISSION = true
for _, f in ipairs({ "dcc_persist", "dcc_dcs", "dcc_dcs_supply", "dcc_dcs_ops", "dcc_dcs_intel", "dcc_dcs_radar",
                     "dcc_dcs_world", "dcc_dcs_jtac", "dcc_dcs_public", "dcc_dcs_air", "dcc_dcs_ground",
                     "dcc_dcs_ctld", "dcc_dcs_ext_air", "dcc_dcs_ext_ground", "dcc_dcs_ext2", "dcc_dcs_ext3", "dcc_dcs_ext4", "dcc_dcs_ext5", "dcc_dcs_armoury", "dcc_dcs_slots", "dcc_dcs_stock", "dcc_dcs_farpsite", "dcc_dcs_ext6", "dcc_main" }) do
  dofile(DCC_ROOT .. "/src/" .. f .. ".lua")
end
local errors = 0
DCC.util.log = function(fmt, ...)
  local msg = string.format(fmt, ...)
  if msg:find("ERROR") then errors = errors + 1; print("    " .. msg) end
end

print("Test mission set-up")
check("warehouse mode", DCC.config.ext.armoury.mode == "warehouse")
check("own save folder, no rotation", DCC.config.saveFolder == "DCC_test" and DCC.config.rotationEnforce == false)
DCC.start()
local B, war = DCC.dcs, DCC.warObj

print("Weapon names")
check("names come from DCS (getResourceMap)", B.arm.source == "getResourceMap")
check("names DCS refuses are dropped", B.arm.tier["weapons.missiles.NOT_IN_THIS_DCS"] == nil and #B.arm.rejected > 0)
check("the catalogue's guesses are tried too, and dropped when wrong", B.arm.tested > #KNOWN + 1)
check("all 15 real names accepted", B.arm.accepted == #KNOWN, B.arm.accepted)
check("AIM-120 is advanced", B.weaponTier("weapons.missiles.AIM_120C") == "advanced")
check("AIM-9X is guided", B.weaponTier("weapons.missiles.AIM_9X") == "guided")
check("HARM is advanced", B.weaponTier("weapons.missiles.AGM_88C") == "advanced")
check("GBU-12 is guided, GBU-38 (GPS) advanced", B.weaponTier("weapons.bombs.GBU_12") == "guided"
  and B.weaponTier("weapons.bombs.GBU_38") == "advanced")
check("Mk-82, rockets and tanks are basic", B.weaponTier("weapons.bombs.Mk_82") == "basic"
  and B.weaponTier("weapons.nurs.HYDRA_70_M151") == "basic" and B.weaponTier("weapons.droptanks.FuelTank_350L") == "basic")
check("launcher adapters are basic (always on the shelf)", B.weaponTier("weapons.adapters.9M114-PILON") == "basic"
  and B.weaponTier("weapons.adapters.CHAP_HOT3LN") == "basic")
check("a dumb cluster bomb named like a missile stays basic", B.weaponTier("weapons.bombs.AB_250_2_SD_10A") == "basic")
check("pods and tanks are basic", B.weaponTier("weapons.containers.AN_AAQ_28_LITENING") == "basic")
check("APKWS rockets are guided", B.weaponTier("weapons.nurs.AGR_20A") == "guided")
check("R-77 advanced, R-73 and Vikhr guided", B.weaponTier("weapons.missiles.R_77") == "advanced"
  and B.weaponTier("weapons.missiles.R_73") == "guided" and B.weaponTier("weapons.missiles.Vikhr_M") == "guided")

print("Shelves follow supply")
local wh = MOCK.airbases[B.airbases.kutaisi].wh
local ns = war.state.nodes.kutaisi
local cap = war:supplyCap("kutaisi")
local stock = DCC.config.ext.armoury.stock
local big = war.T.nodes.kutaisi.depot and (DCC.config.ext.armoury.depotStock or 1) or 1
check("v0.36: 100 of every weapon type, depots too", stock.basic == 100 and stock.guided == 100
  and stock.advanced == 100 and big == 1)
-- v0.37 (9-player test): A2A missiles missing - the advanced tier left the shelf as soon as the base dipped
-- under 45 % supply. Default now: every tier at 100 at every owned base and FARP, whatever the supply.
ns.supply = cap * 0.3
B.restockArmoury()
check("v0.37: 30 % supply - AMRAAM, AIM-9X, R-77 and GBU-12 all at 100", wh.items["weapons.missiles.AIM_120C"] == stock.advanced
  and wh.items["weapons.missiles.AIM_9X"] == stock.guided and wh.items["weapons.missiles.R_77"] == stock.advanced
  and wh.items["weapons.bombs.GBU_12"] == stock.guided, wh.items["weapons.missiles.AIM_120C"])
ns.supply = 0
B.restockArmoury()
check("...even at 0 supply", wh.items["weapons.missiles.AIM_120C"] == stock.advanced)
-- the old supply tiers are still there for servers that want them (ext.armoury.tiers = true)
DCC.config.ext.armoury.tiers = true
ns.supply = cap * 0.1
B.restockArmoury()
check("dry base: Mk-82 on the shelf", wh.items["weapons.bombs.Mk_82"] == stock.basic * big)
check("...no GBU-12, no AMRAAM", (wh.items["weapons.bombs.GBU_12"] or 0) == 0 and (wh.items["weapons.missiles.AIM_120C"] or 0) == 0)
ns.supply = cap * 0.3
local s0 = ns.supply
B.restockArmoury()
check("some supply: GBU-12 and AIM-9X arrive", wh.items["weapons.bombs.GBU_12"] == stock.guided * big
  and wh.items["weapons.missiles.AIM_9X"] == stock.guided * big)
check("...stocking the shelf is free", ns.supply == s0)
wh.items["weapons.bombs.GBU_12"] = wh.items["weapons.bombs.GBU_12"] - 4      -- an A-10 took 4
B.restockArmoury()
check("4 GBU-12 taken: paid at the next top-up", math.abs(ns.supply - (s0 - 4 * DCC.config.ext.armoury.guidedSU)) < 0.01, ns.supply)
check("...still no AMRAAM", (wh.items["weapons.missiles.AIM_120C"] or 0) == 0)
ns.supply = cap * 0.9
B.restockArmoury()
check("well supplied: AMRAAMs on the shelf", wh.items["weapons.missiles.AIM_120C"] == stock.advanced * big)
wh.items["weapons.missiles.AIM_120C"] = 3                -- pilots took some
local s1 = ns.supply
B.restockArmoury()
check("restocked to the level, taken missiles paid", wh.items["weapons.missiles.AIM_120C"] == stock.advanced * big
  and math.abs((s1 - ns.supply) - (stock.advanced * big - 3) * DCC.config.ext.armoury.advancedSU) < 0.01)
ns.supply = cap * 0.1
B.restockArmoury()
check("supply runs down: advanced and guided come off the shelf", wh.items["weapons.missiles.AIM_120C"] == 0
  and wh.items["weapons.bombs.GBU_12"] == 0)
DCC.config.ext.armoury.tiers = false

print("FARPs stocked from the start (v0.44)")
-- beta test: FARPs had no helicopters, weapons or fuel at mission start (no FARP until players built one)
local fid
for _, id in ipairs(war.T.order) do
  if war.T.nodes[id].kind == "town" and war.state.nodes[id].side == "blue" then fid = id; break end
end
check("an own town is a FARP from the start", fid and war:farpAt(fid), fid)
B.reconcileFarps()
B.restockArmoury()
local pads, helosOk, shelfOk = B.farpPadNames(fid, "blue"), true, true
for _, pad in ipairs(pads) do
  local pw = Airbase.getByName(pad):getWarehouse()
  for _, t in ipairs(B.catalog.aircraft.blue.helicopters) do
    if pw:getItemCount(t) ~= DCC.config.world.farpHelos then helosOk = false end
  end
  for _, n in ipairs(B.arm.names) do
    local want = B.farpWeapon(n) and DCC.config.world.farpWeapons or 0
    if pw:getItemCount(n) ~= want then shelfOk = false end
  end
end
check("2 pads per FARP", #pads == 2 and DCC.config.world.farpPads == 2)
check("10 of each own helicopter on both pads", helosOk and DCC.config.world.farpHelos == 10)
check("v0.45: helicopter weapons 50 on both pads, the rest none", shelfOk and DCC.config.world.farpWeapons == 50)
local pw1 = Airbase.getByName(pads[1]):getWarehouse()
check("...Hellfire, Hydra, Vikhr and S-8 on the shelf", pw1:getItemCount("weapons.missiles.AGM_114K") == 50
  and pw1:getItemCount("weapons.nurs.HYDRA_70_M151") == 50 and pw1:getItemCount("weapons.missiles.Vikhr_M") == 50
  and pw1:getItemCount("weapons.nurs.S-8KOM") == 50)
check("...no AMRAAM, GBU-12 or jet tanks", pw1:getItemCount("weapons.missiles.AIM_120C") == 0
  and pw1:getItemCount("weapons.bombs.GBU_12") == 0 and pw1:getItemCount("weapons.droptanks.FuelTank_350L") == 0)
local fwOk = true
for _, n in ipairs({ "weapons.missiles.AGM_114L", "weapons.missiles.AGR_20A", "weapons.missiles.AGR_20_M282",
                     "weapons.nurs.HYDRA_70_M156", "weapons.missiles.FIM_92", "weapons.gunmounts.M240H",
                     "weapons.gunmounts.M134D", "weapons.gunmounts.M60D", "weapons.adapters.M299",
                     "weapons.containers.B-8M1" }) do
  if not B.farpWeapon(n) then fwOk = false; print("    not a FARP weapon: " .. n) end
end
check("FARP list: both Hellfires, APKWS, Hydra, Stinger, CH-47 door guns, launchers", fwOk)
check("...not the C-802, Mk-82 or the MiG-21's PTB-800", not B.farpWeapon("weapons.missiles.C_802AK")
  and not B.farpWeapon("weapons.bombs.Mk_82") and not B.farpWeapon("weapons.droptanks.PTB_800_MIG21"))
check("airbases keep 100", wh.items["weapons.missiles.AIM_120C"] == stock.advanced)
-- v0.78 (team: FCR on the FARPs): the AH-64D's radar, whatever DCS calls it in the warehouse
local fcrOk = true
for _, n in ipairs({ "AN/APG-78", "weapons.containers.AN/APG-78", "weapons.containers.AH-64D_FCR",
                     "weapons.adapters.AN_APG-78", "weapons.containers.APG_78", "Longbow FCR" }) do
  if not B.farpWeapon(n) then fcrOk = false; print("    FCR not matched: " .. n) end
end
check("v0.78: the FCR (AH-64D radar) is a FARP item", fcrOk)
local stray = {}
for _, n in ipairs(B.arm.names) do
  local l = n:lower()
  if B.farpWeapon(n) and not (l:find("fcr", 1, true) or l:find("apg", 1, true) or l:find("longbow", 1, true)) then
    local before = false
    for _, p in ipairs(DCC.config.world.farpWeaponMatch) do
      if p ~= "fcr" and p ~= "apg-78" and p ~= "apg_78" and p ~= "apg78" and p ~= "longbow" and l:find(p, 1, true) then before = true end
    end
    if not before then stray[#stray + 1] = n end
  end
end
check("...and the new FCR patterns pull nothing else onto the FARP shelves", #stray == 0, table.concat(stray, ", "))

print("No recall in warehouse mode")
local viper = MOCK.spawnPlayer(2, "F-16C_50", MOCK.airbases[B.airbases.kutaisi].p.x, MOCK.airbases[B.airbases.kutaisi].p.z, "Morten")
viper.getAmmo = function() return { { count = 2, desc = { category = 1, guidance = 3 } } } end
MOCK.fire({ id = world.event.S_EVENT_TAKEOFF, initiator = viper })
MOCK.advance(3)
check("an aircraft that took off is never removed", viper.alive ~= false)

print("F10 > Armoury test")
local items = {}
for _, it in ipairs(MOCK.menus) do items[it.name] = it end
check("the test menu is there", items["Report: what DCS gave us"] ~= nil and items["All bases 90 % supply (advanced)"] ~= nil)
local n0 = #MOCK.texts
items["Report: what DCS gave us"].fn(items["Report: what DCS gave us"].arg)
local rep = MOCK.texts[#MOCK.texts]
check("report: source, accepted names, tiers", rep:find("getResourceMap", 1, true) and rep:find("accepted 15", 1, true)
  and rep:find("advanced", 1, true), rep)
items["List the names (next page)"].fn()
check("the names can be listed", MOCK.texts[#MOCK.texts]:find("AIM_120C", 1, true) ~= nil)
items["Stock at my side's bases"].fn(items["Stock at my side's bases"].arg)
check("stock per base", MOCK.texts[#MOCK.texts]:find("types on the shelf", 1, true) ~= nil)
local it = items["All bases 90 % supply (advanced)"]
it.fn(it.arg)
check("test button: all bases to 90 %, tier advanced", MOCK.texts[#MOCK.texts]:find("advanced", 1, true) ~= nil)
local other
for _, id in ipairs(war.T.order) do
  if war.state.nodes[id].side == it.arg.side and B.airbases[id] and not war.T.nodes[id].depot then other = id; break end
end
local owh = MOCK.airbases[B.airbases[other]].wh
check("...a plain airbase too, not only the depot: HARMs on its shelf", (owh.items["weapons.missiles.AGM_88C"] or 0) > 0, other)

print("Weapons stock pages (v0.59)")
-- beta feedback: players could not tell how much of each weapon a base had
check("families: AIM-120C -> AIM-120, AGR-20A -> APKWS, Hydra M151 -> Hydra 70",
  B.catalog.weapons.families[B.familyOf("weapons.missiles.AIM_120C")][1] == "AIM-120"
  and B.catalog.weapons.families[B.familyOf("weapons.missiles.AGR_20A")][1] == "APKWS"
  and B.catalog.weapons.families[B.familyOf("weapons.nurs.HYDRA_70_M151")][1] == "Hydra 70")
check("...by DCS category: C-802 is anti-ship, not an S-8 rocket; LS-6 bomb is GPS",
  B.catalog.weapons.families[B.familyOf("weapons.missiles.C_802AK")][1] == "Anti-ship"
  and B.catalog.weapons.families[B.familyOf("weapons.bombs.LS_6")][1] == "GPS bombs (JDAM)")
check("...pods and tanks have no family", B.familyOf("weapons.droptanks.FuelTank_350L") == nil)
B.restockArmoury()
wh.items["weapons.missiles.AGM_88C"] = 10
wh.items["weapons.missiles.AGM_114K"] = 0
local page = B.stockPage("kutaisi", "blue")
check("stock page: counts per family", page:find("AIM-120 100", 1, true) ~= nil, page)
check("...LOW below a quarter of a full shelf, OUT at 0", page:find("HARM / anti-radar 10 LOW", 1, true) ~= nil
  and page:find("Hellfire 0 OUT", 1, true) ~= nil, page)
local hog = MOCK.spawnPlayer(2, "A-10C_2", MOCK.airbases[B.airbases.kutaisi].p.x + 50, MOCK.airbases[B.airbases.kutaisi].p.z, "Hog")
local hp = B.players[hog:getName()]
local spawnText = MOCK.texts[#MOCK.texts]
for _, t in ipairs(MOCK.groupTexts[hp.gid] or {}) do if t:find("Armoury at", 1, true) then spawnText = t end end
check("spawn message names what is low and out", spawnText:find("Low: HARM / anti-radar (10)", 1, true) ~= nil
  and spawnText:find("Out: Hellfire", 1, true) ~= nil, spawnText)
check("F10 > Support > Weapons stock here", MOCK.click(hp.gid, "Weapons stock here")
  and MOCK.texts[#MOCK.texts]:find("WEAPONS STOCK - Kutaisi", 1, true) ~= nil, MOCK.texts[#MOCK.texts])
check("F10 > Support > Where is ... > Hellfire: other bases, not Kutaisi", MOCK.click(hp.gid, "Hellfire")
  and MOCK.texts[#MOCK.texts]:find("WHERE IS Hellfire", 1, true) ~= nil
  and MOCK.texts[#MOCK.texts]:find("km: 100", 1, true) ~= nil
  and MOCK.texts[#MOCK.texts]:find("Kutaisi", 1, true) == nil, MOCK.texts[#MOCK.texts])
local mi = {}
for _, n in ipairs(MOCK.menuItems(hp.gid)) do mi[n] = true end
check("...grouped: Air-to-air, Air-to-ground, Bombs, Rockets", mi["Where is ..."] and mi["Air-to-air"] and mi["Air-to-ground"]
  and mi["Bombs"] and mi["Rockets"])
B.restockArmoury()

print("Without getResourceMap: inventory, then the catalogue")
Warehouse = nil
local list = B.discoverWeapons()
check("falls back to the catalogue's list", B.arm.source ~= "none" and #list >= 100, #list)

print("A day")
for _ = 1, 288 do MOCK.advance(300) end
check("no script errors", errors == 0, errors)

print(string.format("\n%d passed, %d failed", passed, failed))
DCC_EXIT_CODE = failed == 0 and 0 or 1
