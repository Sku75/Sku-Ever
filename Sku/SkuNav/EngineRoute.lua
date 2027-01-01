---------------------------------------------------------------------------------------------------------------------------------------
-- Engine route (Forever, 12./13.11.2026): the WowNav engine (NavNetwork.lua) as the way out when Sku has NO route.
--
-- Rules:
--   * Sku's own routes keep absolute priority and stay unchanged. This file never touches a Sku waypoint, link or route.
--   * The engine is only offered for targets that Sku cannot reach (the list entry "Engine-Ziele").
--   * Forever gives no player height. The height comes from a table of Sku waypoints with their floor (Engine_Heights_*.lua);
--     without a clear height there is NO route (better none than the wrong floor).
-- Data: addon SkuPacks (Engine_NavNetwork.lua, Engine_Index.lua and the zone files of small groups) and the load-on-demand addon
-- of a big group (loaded the first time the player is inside that group). Without the data Sku.Engine:Available() is false and
-- nothing here has any effect.
--   Engine_Data_<zone>.lua     the zone's net (WVN7[zoneId])
--   SkuEngineHeights[key]      {x, y, z1[, z2...]} height of Sku waypoints, for the whole group
--   SkuEngineTargets[key]      {x, y, nameDe, nameEn, kindDe[, kindEn]} targets, for the whole group
---------------------------------------------------------------------------------------------------------------------------------------
local MODULE_NAME = "SkuNav"
local L = Sku.L

local Engine = {}
SkuNav.Engine = Engine

local TARGET_FALLBACK_YD = 15   -- [Engine 19.3] nearest bound node for a target without node and floor, at most this far from it (yd)
local HEIGHT_RADIUS = 12      -- yd: Sku waypoints this close to the player tell the floor
local HEIGHT_CELL = 20
local TARGET_SKU_RADIUS = 30  -- yd: a Sku waypoint this close to a target that Sku can reach = Sku has a route there

-- Groups of engine zones that hang together by seams. key = id under which the group's heights and targets are stored.
-- addon = load-on-demand addon with the group's data (the zone nets are big: loaded only when the player is in the group).
-- The list comes from the DATA (SkuEngineGroups in SkuPacks/Engine_Index.lua, written by the build from navpack/groups.json): a new group
-- or a changed zone list needs no change of this file. The built-in list is only the fallback for an Engine_Index.lua without that table.
local GROUPS_FALLBACK = {
	{key = 84, zones = {84, 37, 52, 49, 1431}, addon = "SkuEngineEK"},   -- Stormwind City, Elwynn Forest, Westfall, Redridge Mountains, Duskwood
	{key = 87, zones = {87, 27, 1432, 1437}, addon = "SkuEngineZW"},   -- Ironforge, Dun Morogh, Loch Modan, Wetlands
	{key = 1457, zones = {1457, 57}, addon = "SkuEngineKD"},   -- Darnassus, Teldrassil
}
-- resolved on every use, not at file load: SkuPacks (Engine_Index.lua) may be loaded after this file
local function tGroups()
	local t = _G.SkuEngineGroups
	return (type(t) == "table" and #t > 0) and t or GROUPS_FALLBACK
end

local tIndexLoaded
local tGrids = {}
local tLoadTried = {}
local tLastZ
-- [Walked height, Forever 01.12.2026] The game gives no height. Outside the wv areas the last known height is now carried ONLY along
-- ground the player really walks: every step it moves to the floor of the map that continues the one before (stairs, ramps). Where
-- that chain breaks (teleport, flight, loading screen, a way the map has no continuing floor for) it is FORGOTTEN and the floor
-- question comes, instead of an old value picking a floor elsewhere (Booty Bay tavern, floors 16/23/28: routes into the walls).
-- It starts again where the map has exactly one floor, by a floor the player picks, along an engine route and at an NPC talk.
local WALK_JUMP_YD = 15    -- farther between two looks = not walked
local WALK_TOL = 2.5       -- yd of height a continuing floor may differ, plus WALK_SLOPE per yd walked, at most WALK_TOL_MAX
local WALK_SLOPE = 1.0
local WALK_TOL_MAX = 3.5
local WALK_LOST_YD = 3     -- yd walked over floors that do not continue the height: forgotten
local WALK_HOLE_YD = 8     -- yd walked where the map has no floor at all: forgotten
local WALK_FOUND_YD = 1    -- yd walked with exactly one floor: that is the height
local tWalk = {one = 0, set = {}}   -- set: the floors the player may be on, each {z =, miss =}; tLastZ only where there is ONE
-- [Route beside walking, Forever 01.12.2026] While an engine route is followed its height (tWalk.route) only DECIDES among the
-- floors the walk allows; it never removes one. Walking beside or under a stair the route takes, the other floor stays possible.
local function tHasFloor(z)
	if #tWalk.set == 0 then return true end
	for _, h in ipairs(tWalk.set) do
		if math.abs(h.z - z) <= 3 then return true end
	end
	return false
end
local function tCurrent()
	if tWalk.route and tHasFloor(tWalk.route) then
		tLastZ = tWalk.route
	else
		tLastZ = (#tWalk.set == 1) and tWalk.set[1].z or nil
	end
end
local function tSetLastZ(z, x, y)
	tLastZ = z
	tWalk.x, tWalk.y = x, y
	tWalk.set = {{z = z, miss = 0}}
	tWalk.route = nil
end
local function tForgetZ()
	tLastZ = nil
	tWalk.one, tWalk.set, tWalk.route = 0, {}, nil
end

local function tNet()
	return _G.WowVisionNavigationNavNetwork
end

local function tLog(...)
	if dprint then dprint("engineRoute", ...) end
end

-- [Swimming, Engine 18.20, 12.12.2026] The engine data has a water network of its own (water cells, swimming links, exits to the shore),
-- used only when the engine is told that the player swims (WowVision does). Sku did not tell it: in open water there is no land floor, so
-- the player counted as outside the engine's map (no targets, no route); over a lake bed the route started on the ground of the lake.
local function tSwimming()
	return ((IsSwimming and IsSwimming() == true) or (IsSubmerged and IsSubmerged() == true)) and true or false
end
local WATER_NEAR_YD = 32     -- one water cell
local WATER_STARTS = 4       -- water points tried as the start, the shore exits come on top

-- The starts of a swimming player, best first; nil when not swimming or the data has no water in reach (then the land rules apply).
local function tWaterStarts(x, y)
	if not tSwimming() then return nil end
	local N = tNet()
	if not N.StartBindings then return nil end
	local tAll = N.StartBindings(x, y, nil, {swimming = true})
	if not tAll then
		-- water on two levels at this point: from the upper one down
		tAll = {}
		local tBands = N.HeightBands(x, y, {swimming = true}) or {}
		for i = #tBands, 1, -1 do
			for _, b in ipairs(N.StartBindings(x, y, tBands[i].zMax, {swimming = true}) or {}) do tAll[#tAll + 1] = b end
		end
	end
	local rList, tWet = {}, 0
	for _, b in ipairs(tAll) do
		if b.choice == "water_exit" then
			rList[#rList + 1] = b
		elseif tWet < WATER_STARTS then
			tWet = tWet + 1
			rList[#rList + 1] = b
		end
	end
	if #rList == 0 then return nil end
	return rList
end

-- engine and index present on this client?
function Engine:Available()
	if not Sku.isForever then return false end
	local N = tNet()
	if not (N and N.LoadIndex and N.Bind and N.Route) then return false end
	if type(_G.WVN7Index) ~= "table" then return false end
	if not tIndexLoaded then
		tIndexLoaded = N.LoadIndex(_G.WVN7Index) and true or false
	end
	return tIndexLoaded
end

local function tHasData(aGroup)
	return (_G.SkuEngineTargets and _G.SkuEngineTargets[aGroup.key] and _G.SkuEngineHeights and _G.SkuEngineHeights[aGroup.key]) and true or false
end

-- data of the group on this client? A load-on-demand addon is loaded the first time it is needed (once; not in combat).
local function tDataReady(aGroup)
	if tHasData(aGroup) then return true end
	if aGroup.addon and not tLoadTried[aGroup.addon] then
		if InCombatLockdown and InCombatLockdown() then return false end
		tLoadTried[aGroup.addon] = true
		local tLoad = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
		if tLoad then tLoad(aGroup.addon) end
		tLog("loaded addon", aGroup.addon, tHasData(aGroup))
		return tHasData(aGroup)
	end
	return false
end

-- all zones of the group loaded into the engine
-- [Unload, 15.11.2026] Only the zones of the PLAYER's group stay decoded: the decoded copy is ~85 % of a zone's memory and is rebuilt from the
-- raw data in well under a second (raw tables stay, they cannot be reloaded). Zones of other groups are dropped here, when the player's
-- group is loaded (never in combat). Memory stays at one group instead of growing with every group visited in a session.
local tGroupSeen = {}
local function tUnloadOtherGroups(aGroup)
	local N = tNet()
	if not (N.zones and N.decoded) then return end
	if Engine.job then return end   -- [Engine 19.1] a pending search uses its zones
	local tKeep = {}
	for _, z in ipairs(aGroup.zones) do tKeep[z] = true end
	-- [Forever, 20.11.2026] Hysteresis: a group used in the last 90 s stays decoded. Travelling along a border (flight, ship, riding) flips the
	-- player's group back and forth; unloading and decoding the zones again at every flip made every list/route build take seconds.
	local tNow = GetTime and GetTime() or 0
	tGroupSeen[aGroup.key] = tNow
	for _, g in ipairs(tGroups()) do
		if g ~= aGroup and tGroupSeen[g.key] and tNow - tGroupSeen[g.key] < 90 then
			for _, z in ipairs(g.zones) do tKeep[z] = true end
		end
	end
	-- [Forever, 20.11.2026] The zones whose box holds the player's position stay too: the engine loads them itself when it asks for the floors at
	-- the position (HeightBands), also zones of a NEIGHBOUR group where the boxes overlap. Dropping them here made the next call load and
	-- decode them again, every second, for as long as the player stood on such a border (seconds per call, "script ran too long").
	local tPx, tPy = UnitPosition("player")
	if type(tPx) == "number" and type(tPy) == "number" and N.ZonesForPoint then
		for _, z in ipairs(N.ZonesForPoint(tPx, tPy) or {}) do tKeep[z] = true end
	end
	local tDropped
	for z in pairs(N.zones) do
		if not tKeep[z] then tDropped = tDropped or {} tDropped[#tDropped + 1] = z end
	end
	if not tDropped then return end
	for _, z in ipairs(tDropped) do N.zones[z] = nil N.decoded[z] = nil end
	local tActions = 0
	for _, zone in pairs(N.zones) do tActions = tActions + #(zone.actions or {}) end
	N.actionCount = tActions
	N.generation = N.generation + 1
	if N.DiscardVirtual then N.DiscardVirtual() end
	tLog("unloaded zones", table.concat(tDropped, ","))
end

local function tLoadGroup(aGroup)
	local N = tNet()
	if not (InCombatLockdown and InCombatLockdown()) then tUnloadOtherGroups(aGroup) end
	for _, z in ipairs(aGroup.zones) do
		if not (N.zones and N.zones[z]) then N.LoadZone(z) end
	end
end

-- [Zone choice, 15.11.2026] The zone boxes of the index are rectangles: they overlap at the borders of neighbouring zones (Searing Gorge /
-- Dun Morogh) and, across continents, share world coordinates. So (1) the player's continent (4th value of UnitPosition = native map id)
-- limits the zones to that continent (if that leaves nothing, the limit is dropped: the value may be unreliable on a client) and
-- (2) of several zones the one the point lies DEEPEST in (distance to the box edge relative to the box size) comes first.
-- aNoSort: only the membership of the zones matters (no depth order); aMap: the player's native map id already read by the caller
-- (false = none), so that a loop over many points does not ask UnitPosition for every point.
local function tZonesAt(x, y, aNoSort, aMap)
	local N = tNet()
	local tMap = aMap
	if tMap == nil then
		local _, _, _, tM = UnitPosition("player")
		tMap = tM
	end
	N.activeMapId = type(tMap) == "number" and tMap or nil
	local rZones = N.ZonesForPoint(x, y) or {}
	if #rZones == 0 and N.activeMapId ~= nil then
		N.activeMapId = nil
		rZones = N.ZonesForPoint(x, y) or {}
	end
	if #rZones > 1 and N.index and not aNoSort then
		local function tDepth(id)
			local tBest = -1e9
			for _, box in pairs((N.index[id] and N.index[id].worldBoxes) or {}) do
				if x >= box.xmin and x <= box.xmax and y >= box.ymin and y <= box.ymax then
					local tMargin = math.min(x - box.xmin, box.xmax - x, y - box.ymin, box.ymax - y)
					local tSize = math.sqrt((box.xmax - box.xmin) * (box.ymax - box.ymin))
					if tMargin / tSize > tBest then tBest = tMargin / tSize end
				end
			end
			return tBest
		end
		local tD = {}
		for _, id in ipairs(rZones) do tD[id] = tDepth(id) end
		table.sort(rZones, function(a, b) if tD[a] ~= tD[b] then return tD[a] > tD[b] end return a < b end)
	end
	return rZones
end

-- The group (with data) the world position lies in, or nil.
local function tGroupAt(x, y)
	local N = tNet()
	for _, id in ipairs(tZonesAt(x, y)) do
		for _, g in ipairs(tGroups()) do
			for _, z in ipairs(g.zones) do
				if id == z then
					if tDataReady(g) then return g end
					return nil
				end
			end
		end
	end
	return nil
end

-- The group a world point lies in WITHOUT loading its data addon (a point in another group must not make us load that group's big
-- addon: only the player's own group is loaded).
local function tGroupOf(x, y)
	local N = tNet()
	for _, id in ipairs(tZonesAt(x, y)) do
		for _, g in ipairs(tGroups()) do
			for _, z in ipairs(g.zones) do
				if id == z then return g end
			end
		end
	end
	return nil
end

-- does ANY zone whose box holds the point belong to the group? (a target in an overlap of two boxes belongs to the player's group if
-- one of its candidate zones does)
local function tInGroup(aGroup, x, y, aMap)
	for _, id in ipairs(tZonesAt(x, y, true, aMap)) do
		for _, z in ipairs(aGroup.zones) do
			if id == z then return true end
		end
	end
	return false
end

-- [WV area inside a group, 16.11.2026] A group flagged wv is WV-only everywhere; a group with a wvbox {xmin, ymin, xmax, ymax} (world
-- yards) is WV-only only inside that box (Dalaran Crater inside the old-world group NB: Sku has no network there, the rest of the group
-- stays as it was). Every wv decision for a point goes through this function.
local function tWvAt(aGroup, x, y)
	if aGroup and aGroup.wv then return true end
	if type(x) ~= "number" or type(y) ~= "number" then return false end
	-- the box is looked up over ALL groups: its zone boxes overlap the neighbours' (Silverpine, Hillsbrad), so the group a point
	-- resolves to need not be the group that owns the wvbox
	for _, g in ipairs(tGroups()) do
		local b = g.wvbox
		if b and x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4] then return true end
	end
	return false
end

-- same group as the player (the engine only routes inside one group)
local function tInZone(x, y)
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return false end
	local tG = tGroupOf(px, py)
	return tG ~= nil and tInGroup(tG, x, y) and tDataReady(tG)
end

-- The group of the PLAYER's position: the zone boxes of the index are rectangles (they reach into zones that have no data), so
-- the map must really have a floor at that point; otherwise the engine is not offered there.
local function tPlayerGroupAt(x, y)
	local tGroup = tGroupAt(x, y)
	if not tGroup then return nil end
	tLoadGroup(tGroup)
	local N = tNet()
	-- [Swimming] a swimmer stands on no land floor: water in reach counts as the map having a floor here
	if #(N.HeightBands(x, y) or {}) == 0 and not (tSwimming() and #(N.CellsWithin(x, y, WATER_NEAR_YD, {2}) or {}) > 0) then return nil end
	return tGroup
end

-- [Neighbour groups, Engine 18.15, 05.12.2026] The engine routed only inside the player's group. Where Sku has no route across a group
-- border (Redridge -> Riverglades, a new area: Sku has no network there at all), the way could not be built although the WowNav data joins
-- the two nets by seams (Redridge has 14 to Riverglades). Log 05.12.2026 14:40: "no route" to Riverglades targets from Lakeshire.
-- Now a target in a NEIGHBOUR group (one joined to the player's group by seams of the index) loads that group as well, at the moment
-- the route is asked for (never for a list: lists stay as fast as before), and the route runs across the seams. The neighbour stays
-- decoded by the 90 s rule of tUnloadOtherGroups like a group just visited, so it is dropped again when not needed.
-- Which groups are neighbours comes from the DATA (seams of WVN7Index): a new group needs no change here.
local tNeighbourMap
local function tNeighbours(aGroup)
	if not tNeighbourMap then
		local tByZone = {}
		for _, g in ipairs(tGroups()) do
			for _, z in ipairs(g.zones) do tByZone[z] = g end
		end
		local tSet = {}
		local function tJoin(g1, g2)
			if not (g1 and g2) or g1 == g2 then return end
			tSet[g1] = tSet[g1] or {}
			tSet[g2] = tSet[g2] or {}
			tSet[g1][g2], tSet[g2][g1] = true, true
		end
		for _, tCont in pairs(type(_G.WVN7Index) == "table" and _G.WVN7Index or {}) do
			for tZoneId, tRow in pairs(type(tCont) == "table" and tCont.zones or {}) do
				for _, s in ipairs(type(tRow) == "table" and tRow.seams or {}) do
					-- the other side: a zone id (link seam) or a node id (zone id * 10^7 + node)
					local tOther = s.bz or (type(s.b) == "number" and math.floor(s.b / 1e7)) or nil
					tJoin(tByZone[tZoneId], tByZone[tOther])
				end
			end
		end
		tNeighbourMap = {}
		for g, tOthers in pairs(tSet) do
			local tList = {}
			for o in pairs(tOthers) do tList[#tList + 1] = o end
			table.sort(tList, function(a, b) return a.key < b.key end)
			tNeighbourMap[g] = tList
		end
	end
	return tNeighbourMap[aGroup] or {}
end

-- The neighbour groups seen from where the player stands. At a group border the zone boxes overlap: the player's group may resolve
-- to the group next door (Borgus Stoutarm, Burning Steppes, resolves to Redridge = EK), whose neighbours are not those of the ground
-- the player stands on (Burning Steppes borders Ironforge's group ZW, Redridge does not). So every group with a zone box at the
-- player's position counts, with its neighbours. The player's own group is never in the list.
local function tPlayerNeighbours(aGroup, px, py)
	local tSet, rList = {[aGroup] = true}, {}
	local function tAdd(g)
		if g and not tSet[g] then tSet[g] = true rList[#rList + 1] = g end
	end
	for _, g in ipairs(tNeighbours(aGroup)) do tAdd(g) end
	for _, id in ipairs(tZonesAt(px, py, true)) do
		for _, g in ipairs(tGroups()) do
			for _, z in ipairs(g.zones) do
				if z == id and g ~= aGroup then
					tAdd(g)
					for _, n in ipairs(tNeighbours(g)) do tAdd(n) end
				end
			end
		end
	end
	table.sort(rList, function(a, b) return a.key < b.key end)
	return rList
end

-- has one of the group's own zones a floor at (x, y)? (the zone boxes overlap: a point in the box of a Redridge zone can lie where only
-- the Riverglades net has ground)
local function tOwnFloorAt(aGroup, x, y)
	local tOwn = {}
	for _, z in ipairs(aGroup.zones) do tOwn[z] = true end
	for _, b in ipairs(tNet().HeightBands(x, y) or {}) do
		if b.zone and tOwn[b.zone.id] then return true end
	end
	return false
end

-- The neighbour groups a route to (x, y) needs: none when the player's group has ground there; otherwise the neighbours whose zones hold
-- the point. Nothing is loaded here.
local function tNeighbourGroupsFor(aGroup, x, y, px, py)
	if tInGroup(aGroup, x, y) and tOwnFloorAt(aGroup, x, y) then return {} end
	local r = {}
	for _, g in ipairs(tPlayerNeighbours(aGroup, px, py)) do
		if tInGroup(g, x, y) then r[#r + 1] = g end
	end
	return r
end

-- load a neighbour group's data and zones (not in combat: an addon cannot be loaded then). true when its zones are ready.
local function tLoadNeighbour(aGroup)
	if not tDataReady(aGroup) then return false end
	local N = tNet()
	tGroupSeen[aGroup.key] = GetTime and GetTime() or 0
	local tNew
	for _, z in ipairs(aGroup.zones) do
		if not (N.zones and N.zones[z]) then N.LoadZone(z) tNew = true end
	end
	if tNew then tLog("neighbour group loaded", aGroup.name or aGroup.key) end
	return true
end
Engine.Neighbours = function(_, aGroup) return tNeighbours(aGroup) end

local function tBuildGrid(aGroup)
	if tGrids[aGroup.key] then return tGrids[aGroup.key] end
	local tGrid = {}
	tGrids[aGroup.key] = tGrid
	for _, p in ipairs(_G.SkuEngineHeights[aGroup.key] or {}) do
		local k = math.floor(p[1] / HEIGHT_CELL) * 65536 + math.floor(p[2] / HEIGHT_CELL)
		tGrid[k] = tGrid[k] or {}
		tGrid[k][#tGrid[k] + 1] = p
	end
	return tGrid
end

-- Is this world point in a zone the engine data covers?
function Engine:PointInZone(x, y)
	return self:Available() and type(x) == "number" and type(y) == "number" and tInZone(x, y)
end

-- Height of the last engine route at the player's position (x, y): the z of the route point nearest in the plane, when it lies within
-- 8 yd and no other route point of a different height (more than 4 yd) lies about as near (a spiral: ambiguous again). nil otherwise.
function Engine:RouteHeightAt(x, y)
	local tLast = self.lastRoute
	if not (tLast and tLast.pts and tLast.zs) then return nil end
	local tBestD, tBestZ
	for i, p in ipairs(tLast.pts) do
		local z = tLast.zs[i]
		if z then
			local d = math.sqrt((p[1] - x) ^ 2 + (p[2] - y) ^ 2)
			if not tBestD or d < tBestD then tBestD, tBestZ = d, z end
		end
	end
	if not tBestD or tBestD > 8 then return nil end
	for i, p in ipairs(tLast.pts) do
		local z = tLast.zs[i]
		if z and math.abs(z - tBestZ) > 4 and math.sqrt((p[1] - x) ^ 2 + (p[2] - y) ^ 2) <= tBestD + 3 then return nil end
	end
	return tBestZ
end

-- Is the player in a group flagged wv (new Forever areas where the engine takes everything from WV and Sku has no network)?
function Engine:PlayerInWvGroup()
	if not self:Available() then return false end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return false end
	local tGroup = tGroupAt(px, py)
	return tGroup and tWvAt(tGroup, px, py) or false
end

-- Can the engine route from where the player stands to (x, y), i.e. do both lie in the same engine group?
function Engine:SameGroup(x, y)
	if not self:Available() then return false end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" or type(x) ~= "number" then return false end
	local tGroup = tPlayerGroupAt(px, py)
	return (tGroup ~= nil and tInGroup(tGroup, x, y)) and true or false
end

-- Is the player in a zone the engine data covers?
function Engine:PlayerInZone()
	if not self:Available() then return false end
	local px, py = UnitPosition("player")
	return type(px) == "number" and type(py) == "number" and tPlayerGroupAt(px, py) ~= nil
end

-- [Buried terrain, Forever 27.11.2026] The map data of Stormwind also holds the terrain UNDER the city model (about 57-61 yd,
-- below the streets). Nobody can walk there, but it counted as a floor: the player was put under the city and sent on long detours.
-- Such a floor is dropped when a floor at least `above` yd higher lies at the same point. Alone it stays (terrain outside the walls).
-- `keep` are boxes {x1, x2, y1, y2} where a low floor under a higher one is real (the way down to the harbour).
local BURIED_TERRAIN = {
	{ zone = 84, box = {-9140, -8330, 260, 1160}, zMin = 56.5, zMax = 61, above = 15, keep = { {-8560, -8440, 960, 1060} } },
}
local function tInBox(x, y, b)
	return x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4]
end
local function tFloorBands(N, x, y)
	local bands = N.HeightBands(x, y) or {}
	if #bands < 2 then return bands end
	for _, tRule in ipairs(BURIED_TERRAIN) do
		local tOn = N.zones and N.zones[tRule.zone] and tInBox(x, y, tRule.box)
		for _, tKeep in ipairs(tRule.keep) do
			if tInBox(x, y, tKeep) then tOn = false end
		end
		if tOn then
			local tOut = {}
			for _, band in ipairs(bands) do
				local tBuried = false
				if band.zMin >= tRule.zMin and band.zMax <= tRule.zMax then
					for _, other in ipairs(bands) do
						if other.zMin >= band.zMax + tRule.above then tBuried = true break end
					end
				end
				if not tBuried then tOut[#tOut + 1] = band end
			end
			bands = tOut
		end
	end
	return bands
end
Engine.FloorBands = function(_, x, y) return tFloorBands(tNet(), x, y) end

-- Height of the player's floor. Forever gives no height, so: the floors the map has at (x, y) (engine bands) are matched with the
-- floors of the Sku waypoints around (Engine_Heights): a band that no nearby Sku waypoint can stand on is out. Exactly one band
-- left = the floor. Several left: the one nearest to the last known height (within 6 yd). Nothing clear: nil (no route).
function Engine:PlayerHeight(x, y, aGroup)
	local N = tNet()
	aGroup = aGroup or tGroupAt(x, y)
	if not aGroup then return nil end
	tLoadGroup(aGroup)
	local bands = tFloorBands(N, x, y)
	if #bands == 0 then return nil end
	-- floors that count as one layer (bands at most 2 yd apart) are merged by the engine's own rule inside Bind; here: distinct bands
	local grid = tBuildGrid(aGroup)
	local cx, cy = math.floor(x / HEIGHT_CELL), math.floor(y / HEIGHT_CELL)
	local zs = {}
	for _, radius in ipairs({HEIGHT_RADIUS, HEIGHT_RADIUS * 2}) do
		for dx = -1, 1 do
			for dy = -1, 1 do
				for _, p in ipairs(grid[(cx + dx) * 65536 + (cy + dy)] or {}) do
					if (p[1] - x) ^ 2 + (p[2] - y) ^ 2 <= radius ^ 2 then
						for i = 3, #p do zs[#zs + 1] = p[i] end
					end
				end
			end
		end
		if #zs > 0 then break end
	end
	local left = {}
	for _, band in ipairs(bands) do
		local supported = (#zs == 0)
		for _, z in ipairs(zs) do
			if z >= band.zMin - 3 and z <= band.zMax + 3 then supported = true break end
		end
		if supported then left[#left + 1] = (band.zMin + band.zMax) / 2 end
	end
	-- [Floor fallback, Forever 13.11.2026] no band fits the heights of the Sku waypoints around (their heights do not match the map there,
	-- e.g. at the Hall of Thanes): then ALL floors of the map at this point are possible and the floor question is asked, instead of
	-- "height unknown" without any choice.
	if #left == 0 then
		for _, band in ipairs(bands) do left[#left + 1] = (band.zMin + band.zMax) / 2 end
	end
	table.sort(left)
	-- layers at most 2 yd apart are the same
	local layers = {}
	for _, z in ipairs(left) do
		if #layers > 0 and z - layers[#layers] <= 2 then layers[#layers] = (layers[#layers] + z) / 2 else layers[#layers + 1] = z end
	end
	if #layers == 1 then
		tSetLastZ(layers[1], x, y)
		return layers[1], "clear"
	end
	-- [WV-only areas, 16.11.2026] as WV does (ReadMe, "Bind the start"): where the height is unknown and floors are stacked, the RUNNING
	-- ROUTE decides first (the player stands on the floor of the point of the last route nearest to him), then the last known height,
	-- then the floor question. Only for groups flagged wv (elsewhere the last known height, which follows the player along
	-- an engine route, see Engine:TrackHeight).
	if #layers > 1 and tWvAt(aGroup, x, y) then
		local tRz = self:RouteHeightAt(x, y)
		if tRz then
			local best, bd
			for _, z in ipairs(layers) do
				local dz = math.abs(z - tRz)
				if not bd or dz < bd then best, bd = z, dz end
			end
			if bd <= 6 then
				tSetLastZ(best, x, y)
				return best, "route"
			end
		end
	end
	-- not walked to here (a jump the ticker has not seen yet): the old height says nothing
	if tLastZ and tWalk.x and not tWvAt(aGroup, x, y) and (tWalk.x - x) ^ 2 + (tWalk.y - y) ^ 2 > WALK_JUMP_YD ^ 2 then tForgetZ() end
	if #layers > 1 and tLastZ then
		local best, bd
		for _, z in ipairs(layers) do
			local dz = math.abs(z - tLastZ)
			if not bd or dz < bd then best, bd = z, dz end
		end
		if bd <= 6 then
			return best, "last"
		end
	end
	if #layers > 1 then return nil, "ambiguous", layers end
	return nil
end

-- Do two engine routes start the same way? The positions along the first TRUNK_LEN yards of both are compared point by point
-- (nearest point of the other route within TRUNK_TOL yd).
local TRUNK_LEN, TRUNK_TOL = 40, 3
local function tRoutesAgree(N, aR1, aR2)
	local function tPoints(r)
		local out, acc, lx, ly = {}, 0, nil, nil
		for _, id in ipairs(r.path) do
			local x, y = N.Position(id)
			if x and y then
				if lx then acc = acc + math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2) end
				out[#out + 1] = {x, y, acc}
				lx, ly = x, y
				if acc >= TRUNK_LEN then break end
			end
		end
		return out
	end
	local p1, p2 = tPoints(aR1), tPoints(aR2)
	for _, a in ipairs(p1) do
		local ok = false
		for _, b in ipairs(p2) do
			if (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 <= TRUNK_TOL ^ 2 then ok = true break end
		end
		if not ok then return false end
	end
	return true
end

-- one look of the walked height (ticker, see below)
function Engine:WalkHeight()
	if not self:Available() then return end
	local px, py, _, map = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" or (UnitOnTaxi and UnitOnTaxi("player")) then
		if tWalk.x then tForgetZ() tWalk.x = nil end
		return
	end
	local step = tWalk.x and math.sqrt((px - tWalk.x) ^ 2 + (py - tWalk.y) ^ 2)
	local jumped = step and (step > WALK_JUMP_YD or (tWalk.map and map ~= tWalk.map))
	tWalk.map = map
	if step and not jumped and step < 0.3 then return end
	local group = tGroupOf(px, py)   -- sets the player's continent for the zone boxes, loads nothing
	tWalk.x, tWalk.y = px, py
	if tWvAt(group, px, py) then return end   -- wv areas keep their own rules (as WowVision)
	if jumped then tForgetZ() return end
	if not step then return end
	local N = tNet()
	local loaded = true   -- the walked height never decodes a zone itself (no hitch while walking): only zones already there
	for _, id in ipairs(N.ZonesForPoint(px, py) or {}) do
		if not (N.zones and N.zones[id]) and type(_G.WVN7) == "table" and _G.WVN7[id] then loaded = false end
	end
	local bands = {}
	if group and loaded and tHasData(group) then bands = tFloorBands(N, px, py) end
	if #tWalk.set > 0 then
		-- every floor the player may be on goes on to EVERY floor of the map that continues it: on a stair over a floor both stay
		-- possible, and with two possible floors nothing is guessed (the floor question comes)
		local new = {}
		local function add(z, miss)
			for _, h in ipairs(new) do
				if math.abs(h.z - z) <= 2 then
					if miss < h.miss then h.z, h.miss = z, miss end
					return
				end
			end
			new[#new + 1] = {z = z, miss = miss}
		end
		for _, h in ipairs(tWalk.set) do
			local tol = math.min(WALK_TOL_MAX, WALK_TOL + WALK_SLOPE * (step + h.miss))
			local found = false
			for _, b in ipairs(bands) do
				if math.max(b.zMin - h.z, 0, h.z - b.zMax) <= tol then
					found = true
					add((b.zMin + b.zMax) / 2, 0)
				end
			end
			if not found and h.miss + step <= (#bands > 0 and WALK_LOST_YD or WALK_HOLE_YD) then add(h.z, h.miss + step) end
		end
		tWalk.set = new
		tCurrent()
		if #new > 0 then return end
		tLog("walked height lost", px, py)
		tWalk.one = 0
	end
	local lo, hi
	local one = #bands > 0
	for _, b in ipairs(bands) do   -- sorted by zMin; bands at most 2 yd apart are one floor
		if not lo then
			lo, hi = b.zMin, b.zMax
		elseif b.zMin - hi > 2 then
			one = false
			break
		else
			hi = math.max(hi, b.zMax)
		end
	end
	if one and hi - lo <= 12 then
		tWalk.one = tWalk.one + step
		if tWalk.one >= WALK_FOUND_YD then tSetLastZ((lo + hi) / 2, px, py) end
	else
		tWalk.one = 0
	end
end

if Sku.isForever and C_Timer and C_Timer.NewTicker then
	C_Timer.NewTicker(0.2, function() Engine:WalkHeight() end)
end

-- the walked height as it is (tests, debug log)
function Engine:WalkedZ()
	return tLastZ
end

-- The floors the player could stand on right now, lowest first, when the height is unclear (several floors at the position and none
-- decided by the last known height); otherwise nil. The target lists use it to offer the floor question after the target pick.
function Engine:FloorChoices()
	if not self:Available() or tSwimming() then return nil end   -- no floor question in the water
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return nil end
	local _, _, tLayers = self:PlayerHeight(px, py, tGroup)
	return tLayers
end

-- [Entry points, Forever 13.11.2026] The engine entry points of the route lists: the nearest named engine targets (the catalog targets
-- that Sku does not cover, the same ones the target lists offer: dungeon entrances, landings, quest givers, ...), at most aMax, one per
-- name. As the entry points of Sku are the nearest waypoints. Returns {{x, y, name, kind, dist}, ...}, nearest first. (The engine
-- routes from where the player stands; the entry point only names the place and carries the floor question.)
function Engine:EntryPoints(aMax, aNearAll)
	-- [Quest book speed, 15.11.2026] ~65 ms per call and called again for every step through the quest menu: kept for 10 s while the
	-- player stands on the same spot (the result only depends on the position).
	local px, py = UnitPosition("player")
	local tC = self.entryPointsCache
	-- [Forever, 27.11.2026] at a new NPC the engine takes over there are no Sku entry points: then these stand for them,
	-- so they are the NEAREST targets, those Sku knows included (else only far crates and wreckage were left, Menethil)
	-- [Forever, 29.11.2026] aNearAll: the same where only the TARGETS are such NPCs (no Sku entry points either)
	local tSpot = aNearAll or (SkuNav.AtEngineOnlySpot and SkuNav:AtEngineOnlySpot()) or false
	if tC and tC.x == px and tC.y == py and tC.max == aMax and tC.spot == tSpot and (GetTime() - tC.time) < 10 then
		return tC.list
	end
	local rList, tSeen = {}, {}
	for _, t in ipairs(self:ListTargets(tSpot and {} or nil)) do
		local tKey = string.lower(t.name)
		-- at the spot a unit comes twice (catalog "Name (Role)" and Sku "Name;Role;..."): once is enough
		if tSpot then tKey = string.match(tKey, "^[^;]*"):gsub("%s*%(.*$", "") end
		if not tSeen[tKey] then
			tSeen[tKey] = true
			rList[#rList + 1] = t
			if #rList >= aMax then break end
		end
	end
	if type(px) == "number" and type(py) == "number" then
		self.entryPointsCache = {x = px, y = py, max = aMax, spot = tSpot, time = GetTime(), list = rList}
	end
	return rList
end

-- [Target floor, 15.11.2026] The catalog target a route goal stands for. Its node carries the floor of the NPC. A goal from a Sku
-- waypoint (quest book "Annahme", route lists) has no height and its position differs a little from the catalog (map percent, rounding),
-- so the exact match (0.5 yd) failed and the route went to the nearest of ALL floors at (x, y): a tower with 7 floors (Tower of Azora)
-- ended on the wrong floor. Now: the exact match first; else the nearest catalog target of the SAME NAME within SNAP_YD.
-- [Floor fixes, Engine 19.5, 23.12.2026] Targets that stand at one x/y on several floors in OLD groups (no WV floor list there) and whose floor
-- is known. The route ends on this floor. All other such targets keep the node the engine took before (the highest one: right for
-- Sylessa in Menethil, wrong for Maret Firetend in Aerie Peak: her second node, z 131.6, is a thin 0.2 yd surface above the trainers' floor).
-- {name (English, as in the catalog), x, y, z of the floor}
local FLOOR_FIXES = {
	{"Farseer Maret Firetend (Shaman Trainer)", 373.3, -2129.4, 120.8},
	-- [Engine 19.9, 01.01.2027] Theramore, Jaina's tower: the guard of the quest "The Return of the King?" (95198) stands on the top floor next
	-- to Archmage Tervosh (node z 65.4); the engine took the node of the floor below (z 56.5, the stair landing) and the route ended there
	{"Theramore Guard", -3755.3, -4461.0, 65.4},
}
local function tFloorFix(aCat)
	for _, f in ipairs(FLOOR_FIXES) do
		if (aCat[3] == f[1] or aCat[4] == f[1]) and math.abs(aCat[1] - f[2]) < 1 and math.abs(aCat[2] - f[3]) < 1 then return f[4] end
	end
end
-- [Special targets, 15.11.2026] Targets the catalog does not have (no NPC, no node of the engine): {x, y, nameDe, nameEn, kindDe, kindEn,
-- nil, z}. They are added to the catalog of their group. The 8th field is the height of the floor the target lies on: the route ends on
-- that floor (without it the shortest of all floors at (x, y) wins, which is the wrong one where floors lie on top of each other).
local EXTRA_TARGETS = {}   -- empty: the only entry (warlock summoning circle, Stormwind) was tried in the game on 15.11.2026 and taken out again
local tExtrasDone = {}
-- [WV-only areas, 16.11.2026] WV asks for the floor of a TARGET that has no fixed node of its own and lies over several walkable floors
-- (ReadMe, targets, field l). Here the question is the target list itself: such a target is offered once per floor, "<name>, floor n of N"
-- ("<name>, Ebene n von N"), with the height of the floor as 8th field (the route ends on that floor). Only for groups flagged wv.
-- [Multi-node targets, 16.11.2026] A target can have SEVERAL fixed nodes at its coordinates (one per floor, e.g. Constable Aonda in Zephras:
-- 814.9 and 826.7). WV (TargetResolver, levels) asks which one; the engine used to take only the lowest. This lists them, lowest first:
-- { {zone, i, z}, ... } (public API only: one TargetNodeAt per height band of the point).
local function tNodesAt(aGroup, x, y)
	local N = tNet()
	local rList, tSeen = {}, {}
	if not (N and N.TargetNodeAt and N.HeightBands) then return rList end
	local tMids = {}
	for _, b in ipairs(N.HeightBands(x, y) or {}) do tMids[#tMids + 1] = (b.zMin + b.zMax) / 2 end
	for _, z in ipairs(aGroup.zones) do
		local zone = N.zones and N.zones[z]
		if zone then
			for _, m in ipairs(tMids) do
				local i = N.TargetNodeAt(zone, x, y, m, 3)
				if i and not tSeen[z .. ":" .. i] then
					tSeen[z .. ":" .. i] = true
					rList[#rList + 1] = {zone = zone, i = i, z = zone.z[i]}
				end
			end
		end
	end
	table.sort(rList, function(a, b) return a.z < b.z end)
	return rList
end

-- [Target floors, Engine 18.19, 09.12.2026] The heights of the floors a target stands on at (x, y), lowest first, or nil when it has one
-- floor only. Two cases: several fixed target nodes at the point (their heights), or no node there and several height bands (the
-- middle of each band). One place for the target lists (tExpandTargetFloors) and the quest book (Engine:TargetFloors).
local function tFloorHeights(aGroup, x, y)
	local N = tNet()
	local tHasNode = false
	for _, z in ipairs(aGroup.zones) do
		local zone = N.zones and N.zones[z]
		if zone and N.TargetNodeAt and N.TargetNodeAt(zone, x, y, nil, 3) then tHasNode = true break end
	end
	local tNodes = tHasNode and tNodesAt(aGroup, x, y) or {}
	if #tNodes > 1 then
		local rZ = {}
		for i, n in ipairs(tNodes) do rZ[i] = n.z end
		return rZ
	elseif not tHasNode then
		local tMids = {}
		for _, b in ipairs(N.HeightBands(x, y) or {}) do tMids[#tMids + 1] = (b.zMin + b.zMax) / 2 end
		table.sort(tMids)
		local tLayers = {}
		for _, z in ipairs(tMids) do
			if #tLayers > 0 and z - tLayers[#tLayers] <= 2 then tLayers[#tLayers] = (tLayers[#tLayers] + z) / 2 else tLayers[#tLayers + 1] = z end
		end
		if #tLayers > 1 then return tLayers end
	end
	return nil
end

local function tExpandTargetFloors(aGroup, aList)
	local rNew, tSplit = {}, 0
	for _, t in ipairs(aList) do
		local tDone = false
		if not t[8] and tWvAt(aGroup, t[1], t[2]) then
			local tZs = tFloorHeights(aGroup, t[1], t[2])
			if tZs then
				-- several floors: one entry per floor, its height as 8th field (Route ends on that floor)
				for i, z in ipairs(tZs) do
					rNew[#rNew + 1] = {t[1], t[2], t[3]..", Ebene "..i.." von "..#tZs, t[4]..", floor "..i.." of "..#tZs, t[5], t[6], t[7], z}
				end
				tDone, tSplit = true, tSplit + 1
			end
		end
		if not tDone then rNew[#rNew + 1] = t end
	end
	if tSplit > 0 then
		for i = #aList, 1, -1 do aList[i] = nil end
		for i, t in ipairs(rNew) do aList[i] = t end
	end
	tLog("targetFloors", "split", tSplit)
end

local function tEnsureExtras(aGroup)
	local tList = _G.SkuEngineTargets and _G.SkuEngineTargets[aGroup.key]
	if not tList or tExtrasDone[tList] then return end
	tExtrasDone[tList] = true
	for _, t in ipairs(EXTRA_TARGETS[aGroup.key] or {}) do tList[#tList + 1] = t end
	if aGroup.wv or aGroup.wvbox then tExpandTargetFloors(aGroup, tList) end
end

local SNAP_YD = 10
local function tSnapNorm(aName)
	local r = string.lower(aName)
	r = string.gsub(r, "[%(%)]", " ")
	r = string.gsub(r, "%s+", " ")
	return (string.gsub(string.gsub(r, "^ ", ""), " $", ""))
end
local function tCatalogTargetFor(aGroup, aTx, aTy, aName)
	tEnsureExtras(aGroup)
	local tList = _G.SkuEngineTargets and _G.SkuEngineTargets[aGroup.key] or {}
	local tFirstMatch
	for _, t in ipairs(tList) do
		if math.abs(t[1] - aTx) < 0.5 and math.abs(t[2] - aTy) < 0.5 then
			if not tWvAt(aGroup, t[1], t[2]) then return t end
			-- wv groups: one target may stand once per floor at the same (x, y): the entry of the picked name decides
			tFirstMatch = tFirstMatch or t
			if type(aName) == "string" then
				local tPick = string.match(string.match(aName, "([^#]*)$") or aName, "^([^;]*)")
				if tPick and (tSnapNorm(tPick) == tSnapNorm(t[3]) or tSnapNorm(tPick) == tSnapNorm(t[4])) then return t end
			end
		end
	end
	if tFirstMatch then return tFirstMatch end
	if type(aName) ~= "string" then return nil end
	local tFirst = string.match(string.match(aName, "([^#]*)$") or aName, "^([^;]*)")
	if not tFirst or tFirst == "" then return nil end
	local tKey = tSnapNorm(tFirst)
	local tBest, tBestD
	for _, t in ipairs(tList) do
		local d = (t[1] - aTx) ^ 2 + (t[2] - aTy) ^ 2
		if d <= SNAP_YD ^ 2 and (not tBestD or d < tBestD) then
			for _, tCat in ipairs({t[3], t[4]}) do
				local tBase = string.match(tCat, "^(.-)%s*%(")
				if tSnapNorm(tCat) == tKey or (tBase and tSnapNorm(tBase) == tKey) then
					tBest, tBestD = t, d
					break
				end
			end
		end
	end
	return tBest
end

-- [Floor names, Forever 01.12.2026] A player who does not know the floor knows who stands near: the nearest NPC of the catalog
-- (one fixed floor, at most NAME_YD away) on the floor z, or nil.
local NAME_YD = 30
local NAME_KINDS = {"H\195\164ndler", "h\195\164ndler", "Questgeber", "Gastwirt", "lehrer", "meister", "Vendor", "Quest giver", "Innkeeper", "Trainer", "Banker"}
function Engine:FloorName(z)
	if not self:Available() then return nil end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return nil end
	tEnsureExtras(tGroup)
	local tNear = {}
	for _, t in ipairs(_G.SkuEngineTargets and _G.SkuEngineTargets[tGroup.key] or {}) do
		local d = (t[1] - px) ^ 2 + (t[2] - py) ^ 2
		if d <= NAME_YD ^ 2 then tNear[#tNear + 1] = {t = t, d = d} end
	end
	table.sort(tNear, function(a, b) return a.d < b.d end)
	for _, n in ipairs(tNear) do
		local t = n.t
		-- only people one can talk to (their kind says so), no objects, monsters or places
		local tKind = tostring(t[5] or "") .. ";" .. tostring(t[6] or "")
		local tPerson = false
		for _, k in ipairs(NAME_KINDS) do
			if tKind:find(k, 1, true) then tPerson = true break end
		end
		if tPerson then
			local tNodes = tNodesAt(tGroup, t[1], t[2])
			if #tNodes == 1 and math.abs(tNodes[1].z - z) <= 2.5 then
				local tName = (Sku.Loc == "deDE") and t[3] or t[4]
				return (tName:gsub("%s*%(.*$", ""))
			end
		end
	end
	return nil
end

-- [Height anchor, Forever 01.12.2026] Whoever talks to an NPC stands on its floor. A talk window of an NPC of the catalog that has
-- exactly ONE fixed node (one floor) sets the last known height. Returns the height, or nil when the NPC says nothing about it.
local TALK_YD = 10
function Engine:AnchorAtNpc(aName)
	if not self:Available() or type(aName) ~= "string" or aName == "" then return nil end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return nil end
	tEnsureExtras(tGroup)
	local tKey = tSnapNorm(aName)
	local tBest, tBestD
	for _, t in ipairs(_G.SkuEngineTargets and _G.SkuEngineTargets[tGroup.key] or {}) do
		local d = (t[1] - px) ^ 2 + (t[2] - py) ^ 2
		if d <= TALK_YD ^ 2 and (not tBestD or d < tBestD) then
			for _, tCat in ipairs({t[3], t[4]}) do
				local tBase = string.match(tCat, "^(.-)%s*%(")
				if tSnapNorm(tCat) == tKey or (tBase and tSnapNorm(tBase) == tKey) then
					tBest, tBestD = t, d
					break
				end
			end
		end
	end
	if not tBest then return nil end
	local tNodes = tNodesAt(tGroup, tBest[1], tBest[2])
	if #tNodes ~= 1 then return nil end
	local z = tNodes[1].z
	-- the player's floor: the one of the map at his position NEAREST to the node (none within 3 yd: the NPC says nothing)
	local tFloor, tOff
	for _, band in ipairs(tFloorBands(tNet(), px, py)) do
		local tMid = (band.zMin + band.zMax) / 2
		if z >= band.zMin - 3 and z <= band.zMax + 3 and (not tOff or math.abs(tMid - z) < tOff) then
			tFloor, tOff = tMid, math.abs(tMid - z)
		end
	end
	if not tFloor then return nil end
	tSetLastZ(tFloor, px, py)
	self.mutedRoute = self.lastRoute
	tLog("height anchor npc", aName, tFloor)
	return tFloor
end

-- Is the target at (x, y) clearly on ANOTHER floor than the player? false whenever either height is not known.
local OTHER_FLOOR_YD = 4
function Engine:OnOtherFloor(x, y, aName)
	if not self:Available() or type(x) ~= "number" or tSwimming() then return false end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return false end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return false end
	local pz = self:PlayerHeight(px, py, tGroup)
	if not pz then return false end
	local tCat = tCatalogTargetFor(tGroup, x, y, aName)
	if not tCat then return false end
	local tNodes = tNodesAt(tGroup, tCat[1], tCat[2])
	for _, n in ipairs(tNodes) do
		if math.abs(n.z - pz) <= OTHER_FLOOR_YD then return false end
	end
	return #tNodes > 0
end

if Sku.isForever and CreateFrame then
	local tTalkFrame = CreateFrame("Frame")
	for _, tEvent in ipairs({"GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW", "TRAINER_SHOW"}) do
		tTalkFrame:RegisterEvent(tEvent)
	end
	tTalkFrame:SetScript("OnEvent", function()
		if InCombatLockdown and InCombatLockdown() then return end
		local tName = UnitName("npc")
		if Sku.IsSecret and Sku.IsSecret(tName) then return end
		Engine:AnchorAtNpc(tName)
	end)
end

-- Engine route from the player's position to a target (x, y). Returns a list of world points {{x, y}, ...} or nil, reason.
-- aName (optional): the name of the target (Sku waypoint name or catalog name), to find its catalog target when the position is a bit off.
-- Heights of the fixed nodes at a point when it has SEVERAL (WV areas only, the target stands on more than one floor), else nil.
-- [Target floors, Engine 18.19, 09.12.2026] The quest book asks with the position of a Sku waypoint (a few hundredths off the catalog) and
-- its name: the floors are taken from the split entries of the target list ("... Ebene i von N", 8th field) next to that position with
-- that name, the same entries the lists offer. Only when the catalog has none, the floors at the exact point (tFloorHeights).
-- aName (optional): Sku waypoint name or catalog name; without it only entries within 0.5 yd count.
function Engine:TargetFloors(aX, aY, aName)
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup or not tWvAt(tGroup, aX, aY) then return nil end
	tLoadGroup(tGroup)
	tEnsureExtras(tGroup)
	local tKey
	if type(aName) == "string" then
		local tFirst = string.match(string.match(aName, "([^#]*)$") or aName, "^([^;]*)")
		if tFirst and tFirst ~= "" then tKey = tSnapNorm(tFirst) end
	end
	local tRadius = tKey and 3 or 0.5
	local rZ, tSeen = {}, {}
	for _, t in ipairs(_G.SkuEngineTargets and _G.SkuEngineTargets[tGroup.key] or {}) do
		if t[8] and (t[1] - aX) ^ 2 + (t[2] - aY) ^ 2 <= tRadius ^ 2 then
			local tOk = not tKey
			if tKey then
				for _, tCat in ipairs({t[3], t[4]}) do
					-- the floor suffix is not part of the name
					local tPlain = string.gsub(string.gsub(tCat, ", Ebene %d+ von %d+$", ""), ", floor %d+ of %d+$", "")
					local tBase = string.match(tPlain, "^(.-)%s*%(")
					if tSnapNorm(tPlain) == tKey or (tBase and tSnapNorm(tBase) == tKey) then tOk = true break end
				end
			end
			if tOk and not tSeen[t[8]] then
				tSeen[t[8]] = true
				rZ[#rZ + 1] = t[8]
			end
		end
	end
	if #rZ > 1 then
		table.sort(rZ)
		return rZ
	end
	return tFloorHeights(tGroup, aX, aY)
end

-- [Safe routes, Forever 26.11.2026] WowNav's "safe routes" (NavNetwork SetSafety): a route may be up to SAFE_PERCENT longer than the
-- shortest one to pass fewer yards near the places where monsters usually stand (SkuEngineDanger, Engine_Danger_<group>.lua).
-- Only in the new areas (group wv / inside a wvbox), only out of combat (several searches per route = more script time) and only
-- with the setting SkuNav.engineSafeRoutes on. Everywhere else the engine plans exactly as before.
local SAFE_PERCENT = 50
-- [Engine 19, 13.12.2026] like WowVision (TargetCatalog HighLevelRadius): a creature HIGH_LEVEL_GAP levels or more above the player
-- notices from further away and is passed at HIGH_LEVEL_RADIUS instead of the engine's 20 yd. 5th field of a row = its highest level.
local HIGH_LEVEL_GAP, HIGH_LEVEL_RADIUS = 5, 45
local tLevelUp          -- the level of PLAYER_LEVEL_UP: UnitLevel can still give the old one for a moment
local function tPlayerLevel()
	local tLevel = UnitLevel and UnitLevel("player")
	if type(tLevel) ~= "number" or tLevel <= 0 then tLevel = nil end
	if tLevelUp and (not tLevel or tLevel < tLevelUp) then return tLevelUp end
	return tLevel
end
-- [Engine 19] the letter of the OTHER faction, as QuestieDB writes it in friendlyToFaction
local tEnemyLetter = {Alliance = "H", Horde = "A"}
local function tEnemy()
	local tFaction = UnitFactionGroup and UnitFactionGroup("player")
	return tFaction and tEnemyLetter[tFaction] or nil
end
-- row[6] = who the creature is friendly to (WowVision FactionDanger): the other faction only = dangerous (guards), our own side or
-- both = not dangerous; rows without it are monsters and count. NPC rows are only in the data when friendly to one faction.
local function tDangerSource(aZoneId)
	local tRows = _G.SkuEngineDanger and _G.SkuEngineDanger[aZoneId]
	if not tRows then return nil end
	local tLevel, tOther = tPlayerLevel(), tEnemy()
	local tList = {}
	for i = 1, #tRows do
		local r = tRows[i]
		if not r[6] or r[6] == tOther then
			local tHigh = tLevel and r[5] and r[5] >= tLevel + HIGH_LEVEL_GAP
			tList[#tList + 1] = {x = r[1], y = r[2], z = r[3] or nil, name = r[4], radius = tHigh and HIGH_LEVEL_RADIUS or nil}
		end
	end
	-- the engine keeps a table while this token stays: it changes with the player's level and faction
	return aZoneId .. "/" .. (tLevel or 0) .. "/" .. (tOther or "?"), tList
end
-- after a level-up the tables are dropped and built again in the background
if Sku.isForever and CreateFrame then
	local tLevelFrame = CreateFrame("Frame")
	tLevelFrame:RegisterEvent("PLAYER_LEVEL_UP")
	tLevelFrame:SetScript("OnEvent", function(_, _, aLevel)
		tLevelUp = aLevel
		local N = _G.WowVisionNavigationNavNetwork
		if not N or not N.zones then return end
		for _, zone in pairs(N.zones) do zone.danger = nil end
	end)
end
-- aTgtGroup: the group of the target when it lies in a neighbour group (Engine 18.15), else nil (= the player's group)
local function tSafeWanted(aGroup, aPx, aPy, aTx, aTy, aTgtGroup)
	if Engine.noSafety then return false end   -- [Engine 19.1] reachability checks only
	if SkuSettings:Sub("SkuNav").engineSafeRoutes == false then return false end
	if InCombatLockdown and InCombatLockdown() then return false end
	-- [Corpse run, Engine 18.17] monsters do not attack a ghost: the way to the corpse is the shortest one
	if UnitIsGhost and UnitIsGhost("player") then return false end
	-- [Engine 19] new areas as before; the old world only with its own setting (default off: the search takes about three times as
	-- long there). Sku's own routes are never touched.
	if SkuSettings:Sub("SkuNav").engineSafeRoutesOld == true then return true end
	return tWvAt(aGroup, aPx, aPy) or tWvAt(aTgtGroup or aGroup, aTx, aTy)
end

-- [Safe routes, Forever 26.11.2026] The first safe route of an area had to prepare the monster data of its zones (BuildDanger), a wait
-- of seconds. That is done in the background after the zones of the player's group are loaded: about 3 ms per frame, never in combat.
local tDangerBusy
-- [Engine 19, 13.12.2026] a table is ready once all its links are counted (the engine builds it in steps)
local function tDangerReady(aZone)
	return aZone.danger ~= nil and aZone.danger.nextLink == nil
end
local function tPrepareDanger(aGroup)
	local N = tNet()
	if tDangerBusy == aGroup.key or not N.BuildDangerInSteps or not C_Timer then return end
	if SkuSettings:Sub("SkuNav").engineSafeRoutes == false then return end
	local tZones = {}
	for _, z in ipairs(aGroup.zones) do
		if _G.SkuEngineDanger and _G.SkuEngineDanger[z] and N.zones and N.zones[z] and not tDangerReady(N.zones[z]) then tZones[#tZones + 1] = z end
	end
	if #tZones == 0 then return end
	tDangerBusy = aGroup.key
	local i = 1
	local function tStep()
		if InCombatLockdown and InCombatLockdown() then C_Timer.After(1, tStep) return end
		-- the engine builds only while safe routes are on; the setting of the running route is put back right after
		local tOld = N.safety
		N.DangerSource = tDangerSource
		N.SetSafety(SAFE_PERCENT)
		local ok, done = pcall(N.BuildDangerInSteps, tZones[i], 3, debugprofilestop)
		N.SetSafety(tOld)
		if ok and done == false then C_Timer.After(0, tStep) return end
		if ok and i < #tZones then i = i + 1 C_Timer.After(0, tStep) return end
		tDangerBusy = nil
		tLog("safe route", ok and "monster data prepared" or "prepare error", ok and aGroup.key or tostring(done), #tZones)
	end
	C_Timer.After(0, tStep)
end
Engine.PrepareDanger = function(_, aGroup) tPrepareDanger(aGroup) end

-- [Stair repair, Forever 26.11.2026] Some links of the network climb a narrow stair in one long straight line. Walking with
-- "turn to waypoint" (a rest error of up to 3 degrees stays) then ends beside the stair top, wedged in a corner. The network has
-- nodes along those stairs: they are put back into the route as intermediate points. Matched by coordinates and heights, so a
-- new data build that no longer has such a segment leaves the route untouched.
--   top    = the upper end of the long segment
--   chain  = nodes of the stair, from the bottom to the top (each neighbours linked in the network); the last one is always used
--   offAxis = how far (yd) the lower end of the segment may lie beside the line from the first chain node to the top
local STAIR_REPAIRS = {
	-- Stormwind, Trade District, way up to the flight master (Dungar Longdrink)
	{ top = {-8850.9, 525.8, 106.3}, chain = { {-8835.5, 542.6, 97.4}, {-8843.2, 532.2, 102.9}, {-8847.7, 527.0, 106.2} }, offAxis = 4 },
	-- [Engine 19.9, 01.01.2027] Theramore, Jaina's tower (Dustwallow Marsh): narrow spiral stair, the link from the landing (-3752.6, -4445.9, z 51.2)
	-- to (-3749.0, -4452.9, z 55.3) is one straight 8 yd piece; the player was held by the railing at its start (~50 s, log 01.01.2027)
	{ top = {-3749.0, -4452.9, 55.3}, chain = { {-3750.5, -4448.3, 52.0}, {-3750.1, -4449.5, 52.5}, {-3751.1, -4452.3, 54.1} }, offAxis = 4 },
}
local function tStairBottom(aRepair, aPoint, aZ)
	local tTop, tFirst = aRepair.top, aRepair.chain[1]
	if aZ > tTop[3] - 1.5 then return false end
	-- on the stair side of the top (not past it), close to the axis of the stair
	local ax, ay = tFirst[1] - tTop[1], tFirst[2] - tTop[2]
	local tLen = math.sqrt(ax * ax + ay * ay)
	local px, py = aPoint[1] - tTop[1], aPoint[2] - tTop[2]
	local tAlong = (px * ax + py * ay) / tLen
	return tAlong > 3 and tAlong < 60 and math.abs(px * ay - py * ax) / tLen <= aRepair.offAxis
end
local function tRepairStairs(aPts, aZs)
	for _, tRepair in ipairs(STAIR_REPAIRS) do
		local tTop = tRepair.top
		local function tIsTop(i)
			return aZs[i] and math.abs(aZs[i] - tTop[3]) <= 1.5 and (aPts[i][1] - tTop[1]) ^ 2 + (aPts[i][2] - tTop[2]) ^ 2 <= 4 ^ 2
		end
		local i = 1
		while i < #aPts do
			local tUp = tIsTop(i + 1) and aZs[i] and tStairBottom(tRepair, aPts[i], aZs[i])
			local tDown = not tUp and tIsTop(i) and aZs[i + 1] and tStairBottom(tRepair, aPts[i + 1], aZs[i + 1])
			if tUp or tDown then
				local tLow, tHigh = tUp and i or i + 1, tUp and i + 1 or i
				local tAdd = {}
				for n, c in ipairs(tRepair.chain) do
					-- only the nodes above the lower end, and none that nearly coincides with an end of the segment
					if (n == #tRepair.chain or c[3] > aZs[tLow] + 0.8)
						and (c[1] - aPts[tLow][1]) ^ 2 + (c[2] - aPts[tLow][2]) ^ 2 >= 4
						and (c[1] - aPts[tHigh][1]) ^ 2 + (c[2] - aPts[tHigh][2]) ^ 2 >= 4 then
						tAdd[#tAdd + 1] = c
					end
				end
				for n = 1, #tAdd do
					local c = tUp and tAdd[n] or tAdd[#tAdd - n + 1]
					table.insert(aPts, i + n, {c[1], c[2]})
					table.insert(aZs, i + n, c[3])
				end
				if #tAdd > 0 then tLog("stair repair", tUp and "up" or "down", "points added", #tAdd) end
				i = i + #tAdd
			end
			i = i + 1
		end
	end
end
Engine.RepairStairs = function(_, aPts, aZs) tRepairStairs(aPts, aZs) end

-- [Walk-in portals, Forever 27.11.2026] After WoW_NavigationData 5a1290b (WowVision route.lua, Route.triggerPoint): a portal the
-- player walks into is a link of the route, but its start node may lie outside the portal's trigger (Rut'theran to Darnassus:
-- 11 yd from the centre of the 10 yd trigger). The route then goes on to the activation point of the data inside the trigger.
local function tInVolume(v, x, y, z)
	if type(v) ~= "table" or type(v.x) ~= "number" or type(v.y) ~= "number" or type(v.z) ~= "number" then return false end
	local dx, dy, dz = x - v.x, y - v.y, z - v.z
	if v.type == "sphere" or (v.type == nil and type(v.radius) == "number") then
		return type(v.radius) == "number" and v.radius > 0 and dx * dx + dy * dy + dz * dz <= v.radius * v.radius
	end
	if v.half_x and v.half_y and v.half_z and v.yaw_radians then
		local c, s = math.cos(v.yaw_radians), math.sin(v.yaw_radians)
		return math.abs(c * dx + s * dy) <= v.half_x and math.abs(-s * dx + c * dy) <= v.half_y and math.abs(dz) <= v.half_z
	end
	return false
end
-- Sku counts a point as reached 1 yd before it, and the activation point lies only 0.4 yd inside the trigger. So a round
-- trigger's point is moved towards its centre, to half the radius at most: the player is inside before the point is reached.
local function tDeeper(v, c)
	local x, y = c.x, c.y
	local dx, dy = x - v.x, y - v.y
	local d = math.sqrt(dx * dx + dy * dy)
	if type(v.radius) == "number" and d > v.radius * 0.5 then
		local f = v.radius * 0.5 / d
		x, y = v.x + dx * f, v.y + dy * f
	end
	return {x = x, y = y, z = c.z}
end
-- The activation point of the walk-in portal that leads from node aFrom to node aTo, or nil.
local function tPortalPoint(N, aFrom, aTo)
	for _, zone in pairs(N.zones or {}) do
		local tActions = zone.actionsFrom and zone.actionsFrom[aFrom - zone.base]
		for _, action in ipairs(tActions or {}) do
			if action.toNode == aTo and type(action.activation) == "table" and action.activation.mode == "walk_into_volume" then
				local px, py = N.Position(aFrom)
				local tTol = (N.TARGET_XY_TOLERANCE or 0.05) + 0.001
				for _, c in ipairs(zone.captures or {}) do
					if c.activationMode == "walk_into_trigger" and c.facilityRole == "entrance"
						and type(c.activationPreX) == "number" and type(c.activationPreY) == "number"
						and math.abs(c.activationPreX - px) <= tTol and math.abs(c.activationPreY - py) <= tTol
						and type(c.x) == "number" and type(c.y) == "number" and type(c.z) == "number"
						and tInVolume(action.sourceVolume, c.x, c.y, c.z) then
						return tDeeper(action.sourceVolume, c)
					end
				end
			end
		end
	end
end

-- [Narrow doors, Forever 29.11.2026] The net links nodes diagonally past the frame of some narrow doors; the player collides there
-- (Northshire Abbey, room of Marshal McBride). A route through such a door goes over two walkable net points, one on each side.
-- {room = {x, y}, hall = {x, y}, z = height}
-- Stormwind, bow and arrow vendor (29.11.2026): a straight barrier the net does not know, passable only at its end. There the side of a
-- point is decided by the line of the logged collisions: edge = {x1, y1, x2, y2}, room = everything above (line - behind).
local NARROW_DOORS = {
	{room = {-8904.5, -160.1}, hall = {-8905.0, -157.7}, z = 82.0},
	{room = {-8799.1, 709.6}, hall = {-8799.1, 706.8}, z = 103.2, edge = {-8798.5, 709.0, -8791.5, 708.3}, behind = 0.25},
}
local DOOR_REACH, DOOR_HALL, DOOR_CLEAR = 9, 1.0, 4
local function tNarrowDoors(pts, zs, px, py, pz)
	for _, d in ipairs(NARROW_DOORS) do
		local cx, cy = (d.room[1] + d.hall[1]) / 2, (d.room[2] + d.hall[2]) / 2
		local nx, ny = d.hall[1] - d.room[1], d.hall[2] - d.room[2]
		local nl = math.sqrt(nx * nx + ny * ny)
		nx, ny = nx / nl, ny / nl
		local function side(x, y)
			local e = d.edge
			if e then return (e[2] + (x - e[1]) * (e[4] - e[2]) / (e[3] - e[1]) - d.behind) - y end
			return ((x - cx) * nx + (y - cy) * ny) - DOOR_HALL
		end
		local function near(x, y) return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) end
		local i, ax, ay, az = 1, px, py, pz
		while i <= #pts do
			local bx, by, bz = pts[i][1], pts[i][2], zs[i]
			local sa, sb = side(ax, ay), side(bx, by)
			if (sa < 0) ~= (sb < 0) and az and bz and math.abs(az - d.z) <= 3 and math.abs(bz - d.z) <= 3 then
				local f = sa / (sa - sb)
				if near(ax + (bx - ax) * f, ay + (by - ay) * f) <= DOOR_REACH then
					-- drop the points of the route right at the door, then put the two door points in
					while i > 1 and near(pts[i - 1][1], pts[i - 1][2]) <= DOOR_CLEAR do
						table.remove(pts, i - 1) table.remove(zs, i - 1) i = i - 1
					end
					while i < #pts and near(pts[i][1], pts[i][2]) <= DOOR_CLEAR do
						table.remove(pts, i) table.remove(zs, i)
					end
					local first, second = d.room, d.hall
					if sa >= 0 then first, second = d.hall, d.room end
					table.insert(pts, i, {second[1], second[2]}) table.insert(zs, i, d.z)
					if math.sqrt((px - first[1]) ^ 2 + (py - first[2]) ^ 2) > 1 or i > 1 then
						table.insert(pts, i, {first[1], first[2]}) table.insert(zs, i, d.z)
					end
					tLog("narrow door", math.floor(cx), math.floor(cy))
					break
				end
			end
			ax, ay, az = bx, by, bz
			i = i + 1
		end
	end
end

function Engine:Route(aTx, aTy, aFloorZ, aName, aTargetZ)
	self.lastSafeDetour = nil
	if not self:Available() then return nil, "unavailable" end
	-- [Engine 19.1] a route asked for directly while one is pending: the pending one is dropped (shared search settings)
	if self.job and coroutine.running() ~= self.job.thread then self:CancelBackground() end
	local N = tNet()
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil, "no_position" end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return nil, "wrong_zone" end
	tLoadGroup(tGroup)
	-- [Neighbour groups, Engine 18.15] a target in a neighbour group: that group is loaded too and the route crosses the seams
	local tExtra = tNeighbourGroupsFor(tGroup, aTx, aTy, px, py)
	if #tExtra == 0 and not tInGroup(tGroup, aTx, aTy) then return nil, "wrong_zone" end
	local tZones = {}
	for _, z in ipairs(tGroup.zones) do tZones[#tZones + 1] = z end
	local tTgtGroup
	for _, g in ipairs(tExtra) do
		if tLoadNeighbour(g) then
			tTgtGroup = tTgtGroup or g
			for _, z in ipairs(g.zones) do tZones[#tZones + 1] = z end
		end
	end
	if #tExtra > 0 and not tTgtGroup and not tInGroup(tGroup, aTx, aTy) then return nil, "wrong_zone" end
	-- safety is set for every call: off while the floor of the player is worked out (height question, "same start" rule)
	local tSafe = N.SetSafety and tSafeWanted(tGroup, px, py, aTx, aTy, tTgtGroup)
	if tSafe and tTgtGroup then
		-- the monster data of a neighbour is prepared in the background (seconds if built inside the route): until it is ready, this
		-- route is the shortest one
		for _, z in ipairs(tTgtGroup.zones) do
			if _G.SkuEngineDanger and _G.SkuEngineDanger[z] and N.zones and N.zones[z] and not tDangerReady(N.zones[z]) then
				tSafe = false
				tPrepareDanger(tTgtGroup)
				break
			end
		end
	end
	-- [Engine 19] setting "fewest zone changes" (default off)
	if N.SetFewestZoneChanges then N.SetFewestZoneChanges(SkuSettings:Sub("SkuNav").engineFewestZoneChanges == true) end
	local tCatGroup = tTgtGroup or tGroup
	local tPoints
	local function tSetSafe(aOn, aStartZ)
		if not N.SetSafety then return end
		N.DangerSource = tDangerSource
		N.SetSafety(aOn and SAFE_PERCENT or 0)
		-- [Engine 19.1] old areas: the light (faster) safety search
		N.safetyLight = aOn and not (tWvAt(tGroup, px, py) or tWvAt(tTgtGroup or tGroup, aTx, aTy)) or false
		tPoints = aOn and {{x = px, y = py, z = aStartZ}, {x = aTx, y = aTy}} or nil
	end
	local function tSearch(aStart, aGoal)
		return N.Route(aStart, aGoal, nil, nil, nil, nil, tPoints)
	end
	tSetSafe(false)
	local pz, how, tLayers
	local tWater = tWaterStarts(px, py)   -- [Swimming] then no floor of the land map decides
	if aFloorZ and not tWater then
		-- the player named the floor (floor question after the target pick): that height counts, and it is remembered as the last known one
		pz, how = aFloorZ, "chosen"
		tSetLastZ(aFloorZ, px, py)
	else
		pz, how, tLayers = self:PlayerHeight(px, py, tGroup)
	end
	if not tWater and not pz and not tLayers then return nil, "height_unknown" end
	-- the best route from a bound start to the target (every floor of the map at the target is tried, the shortest wins)
	local tCat = tCatalogTargetFor(tCatGroup, aTx, aTy, aName) or (tTgtGroup and tCatalogTargetFor(tGroup, aTx, aTy, aName)) or nil
	-- [Engine 19.1] several candidate goals (floors) in an old area: find the shortest without safety, then ONE safe search to it
	local function tShortestOf(start, goals, best)
		local tLight = N.safetyLight and #goals > 1
		if tLight then N.SetSafety(0) end
		local tWinner
		for _, goal in ipairs(goals) do
			local r = tSearch(start, goal)
			if r and (not best or r.length < best.length) then best, tWinner = r, goal end
		end
		if tLight then
			N.SetSafety(SAFE_PERCENT)
			if tWinner then best = tSearch(start, tWinner) or best end
		end
		return best
	end
	local function tBestFrom(start)
		local best
		-- a target of the catalog (landing, boarding point on the ship, fishing spot, ...) has a node of its own at its coordinates
		-- (the dock model of the engine): the route ends exactly on it, no cell is needed there
		if tCat then
			local t = tCat
			local tWv = tWvAt(tCatGroup, t[1], t[2])
			local tFix = (not tWv) and tFloorFix(t) or nil
			local tMulti = (tWv or tFix) and tNodesAt(tCatGroup, t[1], t[2]) or {}
			local tPick
			if #tMulti > 1 then
				-- several nodes (floors) at the target, WV areas (and the floor fixes of old groups): the floor of the picked entry decides
				-- (8th field, within 6 yd); a goal without a picked floor (quest book name) takes the shortest route of all nodes
				local tTz = aTargetZ or t[8] or tFix
				if tTz then
					for _, n in ipairs(tMulti) do
						if math.abs(n.z - tTz) <= 6 and (not tPick or math.abs(n.z - tTz) < math.abs(tPick.z - tTz)) then tPick = n end
					end
				end
			end
			if #tMulti > 1 and (tWv or tPick) then
				local tGoals = {}
				for _, n in ipairs(tPick and {tPick} or tMulti) do
					tGoals[#tGoals + 1] = N.NodeTargetBinding(n.zone, n.i, t[1], t[2], "target_node")
				end
				best = tShortestOf(start, tGoals, best)
			else
				for _, z in ipairs(tZones) do
					local zone = N.zones and N.zones[z]
					local i = zone and N.TargetNodeAt and N.TargetNodeAt(zone, t[1], t[2], nil, 3)
					if i then
						local goal = N.NodeTargetBinding(zone, i, t[1], t[2], "target_node")
						local r = tSearch(start, goal)
						if r and (not best or r.length < best.length) then best = r end
						break
					end
				end
			end
		end
		local tBands = not best and tFloorBands(N, aTx, aTy) or {}
		-- [Target floors, Engine 18.19] the floor named by the picked entry (aTargetZ) counts here too, not only that of the catalog entry
		local tWantZ = aTargetZ or (tCat and tCat[8])
		if tWantZ and #tBands > 1 then
			-- special target with its own floor: only the floor of that height (within 6 yd)
			local tOne, tOneD
			for _, band in ipairs(tBands) do
				local d = math.abs((band.zMin + band.zMax) / 2 - tWantZ)
				if not tOneD or d < tOneD then tOne, tOneD = band, d end
			end
			if tOne and tOneD <= 6 then tBands = {tOne} end
		end
		local tGoals = {}
		for _, band in ipairs(tBands) do
			local goal = N.Bind(aTx, aTy, (band.zMin + band.zMax) / 2)
			if goal then tGoals[#tGoals + 1] = goal end
		end
		-- [Engine 19.3] a target with no node of its own AND no floor at its exact point (a boat on the shore: the map has a hole under
		-- the model, ground all around) had no goal at all and the answer was "no route" although the way to the spot exists. Then the
		-- node the engine binds nearest to the target counts as the goal, when it lies within TARGET_FALLBACK_YD of the target.
		-- Only for a target that would otherwise have no goal: a target with a node or a floor is never changed.
		if #tGoals == 0 and not best then
			local goal = N.Bind(aTx, aTy, aTargetZ or (tCat and tCat[8]) or nil)
			if goal and (goal.airDistance or 1e9) <= TARGET_FALLBACK_YD then tGoals[1] = goal end
		end
		best = tShortestOf(start, tGoals, best)
		return best
	end
	local best
	for _, start in ipairs(tWater or {}) do
		tSetSafe(tSafe, start.z)
		best = tBestFrom(start)
		if best then pz, how = start.z, "swimming" break end
	end
	-- Water without a way out in the data (no checked shore exit): the land rules as before (a route from the ground below)
	if not best then tSetSafe(false) end
	if best then
		-- swimming start found
	elseif pz then
		local start, why = N.Bind(px, py, pz)
		if not start then return nil, why or "no_start" end
		tSetSafe(tSafe, pz)
		best = tBestFrom(start)
	elseif not tLayers then
		return nil, "no_route"
	else
		-- the floor of the player is not clear. Like the WowVision resolver: a question only where there is a choice. Every floor
		-- the player could stand on is tried as the start; if the target can be reached from ONE of them, the route goes from
		-- that one (no choice); from several: the floor stays unclear (a wrong floor could send the player the wrong way).
		local tAll = {}
		for _, z in ipairs(tLayers) do
			local start = N.Bind(px, py, z)
			local r = start and tBestFrom(start)
			if r then tAll[#tAll + 1] = {r = r, z = z} end
		end
		if #tAll == 0 then return nil, "no_route" end
		if #tAll > 1 then
			-- several floors reach the target: it does not matter which one the player stands on when the routes from all of them
			-- start the same way (the first TRUNK_LEN yards of the path agree within TRUNK_TOL yd); otherwise the floor stays unclear
			local tFirst = tAll[1]
			for i = 2, #tAll do
				if not tRoutesAgree(N, tFirst.r, tAll[i].r) then return nil, "height_unknown" end
			end
			table.sort(tAll, function(a, b) return a.r.length < b.r.length end)
		end
		best, pz = tAll[1].r, tAll[1].z
		how = #tAll == 1 and "only floor" or "same start"
		if tSafe then
			-- the floor is decided (with the shortest routes), now the safer route from that floor
			tSetSafe(true, pz)
			local start = N.Bind(px, py, pz)
			best = start and tBestFrom(start) or best
		end
	end
	tSetSafe(false)
	if not best then return nil, "no_route" end
	if best.pass == "s" and best.lengthA then
		self.lastSafeDetour = best.length - best.lengthA
		tLog("safe route", "detour", math.floor(self.lastSafeDetour), "near monsters", math.floor(best.danger or 0), "shortest", math.floor(best.dangerA or 0))
	end
	local pts, zs = {}, {}
	for tIndex, id in ipairs(best.path) do
		local x, y, z = N.Position(id)
		if x and y then
			local last = pts[#pts]
			if not last or math.sqrt((last[1] - x) ^ 2 + (last[2] - y) ^ 2) >= 2 then
				pts[#pts + 1] = {x, y}
				zs[#pts] = z   -- height of the point (kept apart: Sku reads only x, y of the points)
			end
			local tNext = best.path[tIndex + 1]
			local tPortal = tNext and tPortalPoint(N, id, tNext)
			if tPortal then
				pts[#pts + 1] = {tPortal.x, tPortal.y}
				zs[#pts] = tPortal.z
				tLog("portal point", math.floor(tPortal.x), math.floor(tPortal.y))
			end
		end
	end
	tRepairStairs(pts, zs)
	tNarrowDoors(pts, zs, px, py, pz)
	tLog("route", "length", math.floor(best.length), "points", #pts, "height", pz, how, tTgtGroup and ("neighbour " .. tostring(tTgtGroup.name or tTgtGroup.key)) or "")
	return pts, nil, best.length, zs
end

-- Positions of ALL named Sku waypoints (targets) of the engine zones, whatever area or route they belong to. A WV target counts as
-- "Sku has it" when one of these lies within TARGET_SKU_RADIUS: the engine only fills in where Sku offers nothing.
local namedCache, namedCacheTime, namedCacheGroup
local namedVersion = 0   -- counts the changes of Sku waypoints: a list collected in the background is only kept if none happened meanwhile
local namedWarming = false
local namedRetries = 0
local namedHooked = false
-- the cached list is dropped as soon as a (non-temporary, non-quick) waypoint is created or deleted, so it is never out of date
local function tNamedDirty(self, aName, ...)
	if type(aName) == "string" then
		local tLow = string.lower(aName)
		if string.find(tLow, "^schnellwegpunkt") or string.find(tLow, "^quick waypoint") then return end
	end
	namedCache = nil
	namedVersion = namedVersion + 1
end
local function tHookNamed()
	if namedHooked or not hooksecurefunc then return end
	namedHooked = true
	hooksecurefunc(SkuNav, "CreateWaypoint", function(self, aName, aX, aY, aSize, aForce, aIsTemp)
		if not aIsTemp then tNamedDirty(self, aName) end
	end)
	hooksecurefunc(SkuNav, "DeleteWaypoint", function(self, aName, aIsTemp)
		if not aIsTemp then tNamedDirty(self, aName) end
	end)
end
-- Placeholder NPCs of the capital cities (class trainer / vendor "pedestal" markers with 1 hit point, [DND]): they cannot be spoken
-- to, so they are never offered as an engine target. Skus own lists are left as they are.
local GHOST_NPCS = {26007, 26075, 26258, 26307, 26309, 26324, 26325, 26326, 26327, 26328, 26329, 26330, 26331, 26332, 26724, 26738, 26739,
	26740, 26741, 26742, 26743, 26744, 26745, 26747, 26748, 26749, 26751, 26752, 26753, 26754, 26755, 26756, 26757, 26758, 26759,
	26760, 26765}
local tGhostNames
local function tIsGhostName(aWaypointName)
	if not tGhostNames then
		tGhostNames = {}
		local tData = SkuDB and SkuDB.NpcData and SkuDB.NpcData.Data
		local tNames = SkuDB and SkuDB.NpcData and SkuDB.NpcData.Names and SkuDB.NpcData.Names[Sku.Loc]
		if not tData then tGhostNames = nil return false end
		for _, id in ipairs(GHOST_NPCS) do
			local tRow = tData[id]
			if tRow and tRow[1] then tGhostNames[string.lower(tRow[1])] = true end
			local tLoc = tNames and tNames[id]
			if type(tLoc) == "table" and tLoc[1] then tGhostNames[string.lower(tLoc[1])] = true end
		end
	end
	local tFirst = string.match(aWaypointName, "^([^;]*);")
	return tFirst ~= nil and tGhostNames[string.lower(tFirst)] == true
end

-- one waypoint name: does it count (not an "auto" waypoint, not a quick waypoint, not an engine entry, not a placeholder NPC) and does it lie
-- in the player's group? Then its position is added. Shared by the direct and the background collection so both give the same list.
-- [Unreachable same-name waypoints, Engine 19.6] aList.linked = positions of ALL Sku waypoints that carry links (auto route nodes too):
-- a named waypoint without links of its own (a creature/object spawn, ~94k of them) is reached by Sku only through the nearest linked
-- one and then in a straight line. Entry 4 of a named position says whether the waypoint is linked itself.
local function tHasLinks(aData)
	local tL = aData.links
	return tL and tL.byId and next(tL.byId) ~= nil or false
end
local function tNamedConsider(aName, aList, aAutoLen, aGroup, aMap)
	local tLow = string.lower(aName)
	local tIsAuto = string.sub(aName, 1, aAutoLen) == L["auto"].." "
	if string.sub(aName, -7) ~= ";Engine" and not string.find(tLow, "^schnellwegpunkt") and not string.find(tLow, "^quick waypoint") then
		local tD = SkuNav:GetWaypointData2(aName)
		if tD and tD.worldX and tInGroup(aGroup, tD.worldX, tD.worldY, aMap) then
			local tLinked = tHasLinks(tD)
			if tLinked then
				local tLk = aList.linked
				if not tLk then tLk = {} aList.linked = tLk end
				tLk[#tLk + 1] = {tD.worldX, tD.worldY}
			end
			if not tIsAuto and not tIsGhostName(aName) then
				aList[#aList + 1] = {tD.worldX, tD.worldY, aName, tLinked}
			end
		end
	end
end

-- the player's group (without loading anything) and map id, resolved ONCE for the whole collection: the loop runs over ~50,000 Sku
-- waypoints, asking UnitPosition and searching the zones for each one took seconds on the client (15.11.2026)
local function tNamedContext()
	local tPx, tPy, _, tPMap = UnitPosition("player")
	if type(tPx) ~= "number" or type(tPy) ~= "number" then return nil end
	local tPG = tGroupOf(tPx, tPy)
	if not tPG then return nil end
	return tPG, tPMap or false
end

-- [21.11.2026] No expiry any more. The list was dropped after 600 s and the next call collected it in ONE piece (1687 ms, 15704 entries,
-- log 14:48:28 "Cache abgelaufen" = the hang in the game). Now it stays valid until a Sku waypoint is created/deleted (tNamedDirty) or the
-- group changes, and after 600 s it is only REFRESHED in the background (WarmNamedPositions(true), ~3 ms per frame) while the old list
-- keeps being served. WowVision works the same way: nothing that searches runs longer than a frame's budget.
local NAMED_REFRESH_S = 600
local function tNamedCacheValid(aGroup)
	return namedCache and namedCacheTime and namedCacheGroup == aGroup.key
end

function Engine:SkuNamedPositions()
	tHookNamed()
	local tPG, tPMap = tNamedContext()
	if tPG and tNamedCacheValid(tPG) then
		if GetTime() - namedCacheTime > NAMED_REFRESH_S and not namedWarming then
			namedRetries = 0
			C_Timer.After(0, function() Engine:WarmNamedPositions(true) end)   -- background refresh, the old list is served meanwhile
		end
		return namedCache
	end
	local rPos = {}
	local tList, tState, tInit = SkuNav:ListWaypoints2(false)
	if not tList then return rPos end
	if not (tPG and tDataReady(tPG)) then return rPos end
	local tAutoLen = string.len(L["auto"]) + 1
	for _, v in tList, tState, tInit do
		tNamedConsider(v, rPos, tAutoLen, tPG, tPMap)
	end
	-- an empty result means Sku's waypoint cache is not ready yet: do not keep it
	if #rPos > 0 then namedCache, namedCacheTime, namedCacheGroup = rPos, GetTime(), tPG.key end
	return rPos
end

-- The same collection in the background: a few milliseconds per frame instead of one hang of seconds (used by the warm-up after login /
-- zone change). The result is dropped if the group changed, a Sku waypoint was created or deleted, or a direct call filled the cache meanwhile.
function Engine:WarmNamedPositions(aRefresh)
	tHookNamed()
	if namedWarming then return end
	local tPG, tPMap = tNamedContext()
	if not tPG or (tNamedCacheValid(tPG) and not aRefresh) then return end
	if InCombatLockdown and InCombatLockdown() then return end
	if not tDataReady(tPG) then return end
	local tList, tState, tInit = SkuNav:ListWaypoints2(false)
	if not tList then return end
	local tNames = {}
	for _, v in tList, tState, tInit do tNames[#tNames + 1] = v end
	local tAutoLen = string.len(L["auto"]) + 1
	local tVersion, tI, tN, rPos = namedVersion, 1, #tNames, {}
	namedWarming = true
	local function tStep()
		if namedVersion ~= tVersion then   -- a waypoint changed (Sku is still building its own): the list is out of date, try again later (3 times)
			namedWarming = false
			if namedRetries < 3 then namedRetries = namedRetries + 1 C_Timer.After(5, function() Engine:WarmNamedPositions() end) end
			return
		end
		if InCombatLockdown and InCombatLockdown() then C_Timer.After(1, tStep) return end   -- wait, nothing is done in combat
		local tNowG = tNamedContext()
		if not tNowG or tNowG.key ~= tPG.key then namedWarming = false return end   -- the player left the group
		local tStart = debugprofilestop and debugprofilestop() or 0
		while tI <= tN do
			tNamedConsider(tNames[tI], rPos, tAutoLen, tPG, tPMap)
			tI = tI + 1
			if debugprofilestop and tI % 64 == 0 and debugprofilestop() - tStart > 3 then break end   -- ~3 ms per frame
		end
		if tI <= tN then C_Timer.After(0, tStep) return end
		namedWarming = false
		if #rPos > 0 and (aRefresh or not tNamedCacheValid(tPG)) then namedCache, namedCacheTime, namedCacheGroup = rPos, GetTime(), tPG.key end
		tLog("named positions collected", #rPos, aRefresh and "refresh" or "warm")
	end
	C_Timer.After(0, tStep)
end

-- spatial grid of {x, y} positions (cell = TARGET_SKU_RADIUS) so that "is a Sku waypoint within the radius?" is not a scan of all
local function tPosGrid(aLists)
	local rGrid = {}
	for _, tList in ipairs(aLists) do
		for i = 1, #tList do
			local w = tList[i]
			local k = math.floor(w[1] / TARGET_SKU_RADIUS) * 65536 + math.floor(w[2] / TARGET_SKU_RADIUS)
			local c = rGrid[k]
			if not c then c = {} rGrid[k] = c end
			c[#c + 1] = w
		end
	end
	return rGrid
end

local function tNearGrid(aGrid, x, y)
	local cx, cy = math.floor(x / TARGET_SKU_RADIUS), math.floor(y / TARGET_SKU_RADIUS)
	for dx = -1, 1 do
		for dy = -1, 1 do
			local c = aGrid[(cx + dx) * 65536 + (cy + dy)]
			if c then
				for i = 1, #c do
					local w = c[i]
					if (w[1] - x) ^ 2 + (w[2] - y) ^ 2 <= TARGET_SKU_RADIUS ^ 2 then return true end
				end
			end
		end
	end
	return false
end

-- One entry per name and kind, the one nearest to the player (as Sku's own unit lists do: the way goes to the nearest one).
-- Same limit as Sku's own route lists (routesMaxDistance): what is farther away than that is not offered. The straight line is
-- never longer than the way, so this is the generous side of that limit.
local function tMaxDistance()
	local tMax = SkuSettings and SkuSettings:Sub("SkuNav").routesMaxDistance
	return type(tMax) == "number" and tMax or nil
end

-- RULE (13.11.2026): the radius test must not hide the targets that matter most. Sku makes a waypoint of EVERY object (braziers,
-- banners ...), so some waypoint nearly always lies within TARGET_SKU_RADIUS.
--   * kinds Sku's own data does not have at all (dungeon entrances, public transport = landings, ships, trams): always offered.
--   * quest giver targets (kind "Questgeber...") and targets that are the goal of a quest (7th field = 1: monsters, objects, kill credits;
--     set by navpack/mark_questtargets.py): hidden only by a Sku waypoint of the SAME name within the radius (a true duplicate).
local ALWAYS_OFFER_KINDS = {Dungeoneingang = true, Verkehr = true, Sonderziel = true}

-- Names are compared without brackets and case: the catalog says "Thor (Greifenmeister)", Sku's own waypoint says "Thor Greifenmeister"
-- (14.11.2026: the Gryphon Master stood twice in the lists).
local function tNormName(aName)
	local r = string.lower(aName)
	r = string.gsub(r, "[%(%)]", " ")
	r = string.gsub(r, "%s+", " ")
	return (string.gsub(r, "^ ", ""):gsub(" $", ""))
end

local namedByNameFor, namedByName
local function tNamedByName(aNamed)
	if namedByNameFor ~= aNamed then
		namedByNameFor, namedByName = aNamed, {}
		for i = 1, #aNamed do
			local w = aNamed[i]
			local tFirst = string.match(w[3], "^([^;]*)")
			if tFirst then
				local k = tNormName(tFirst)
				local c = namedByName[k]
				if not c then c = {} namedByName[k] = c end
				c[#c + 1] = w
			end
		end
	end
	return namedByName
end

-- grid of the linked Sku waypoints of a named-positions list (built once per list)
local linkGridFor, linkGrid
local function tLinkGrid(aNamed)
	if linkGridFor ~= aNamed then
		linkGridFor = aNamed
		linkGrid = tPosGrid({aNamed.linked or {}})
	end
	return linkGrid
end

-- [Unreachable same-name waypoints, Engine 19.6] a same-name Sku waypoint only counts as "Sku has a way there" when it is linked itself
-- or a linked waypoint lies within TARGET_SKU_RADIUS of it. Otherwise Sku's way ends far away and runs the rest in a straight line
-- (log 24.12.2026: Glitzerfinder Narf in the Northshire mine, ~105 m): the engine target stays in the list.
local function tSkuReaches(aNamed, w)
	if w[4] or not aNamed.linked or #aNamed.linked == 0 then return true end   -- no link data (list not ready): as before
	return tNearGrid(tLinkGrid(aNamed), w[1], w[2])
end

local function tSameNameNear(aByName, t, aNamed)
	for _, tName in ipairs({t[3], t[4]}) do
		local tBase = string.match(tName, "^(.-)%s*%(")
		for _, tKey in ipairs({tNormName(tName), tBase and tNormName(tBase) or false}) do
		local c = tKey and aByName[tKey]
		if c then
			for i = 1, #c do
				local w = c[i]
				if (w[1] - t[1]) ^ 2 + (w[2] - t[2]) ^ 2 <= TARGET_SKU_RADIUS ^ 2 and tSkuReaches(aNamed, w) then return true end
			end
		end
		end
	end
	return false
end

-- [Multi-floor NPCs, 15.11.2026] An NPC (quest giver, trainer, vendor ...) that stands where the map has several floors (Tower of Azora:
-- the enchanting trainer is on the top floor) is ALSO offered as an engine target when Sku has a waypoint for it: Sku's way to its
-- waypoint (no height) can end on the wrong floor, the engine way ends on the NPC's own floor. Only in the target lists (aReachable given).
local NON_NPC_KINDS = {Sonderziel = true, Kreatur = true, Objekt = true, Kraut = true, Erzvorkommen = true, Angelplatz = true, Portal = true}
local tMultiFloorCache = setmetatable({}, {__mode = "k"})
local function tMultiFloor(t)
	local c = tMultiFloorCache[t]
	if c == nil then
		local tBands = tNet().HeightBands(t[1], t[2]) or {}
		local tMids = {}
		for _, b in ipairs(tBands) do tMids[#tMids + 1] = (b.zMin + b.zMax) / 2 end
		table.sort(tMids)
		local tLayers = 0
		for i, z in ipairs(tMids) do
			if i == 1 or z - tMids[i - 1] > 2 then tLayers = tLayers + 1 end
		end
		c = tLayers > 1
		tMultiFloorCache[t] = c
	end
	return c
end

-- [Flight masters named like Sku's, 05.12.2026] Sku names a flight master "Name;Role;Area" (Ariena Stormfeather;Greifenmeisterin;
-- Rotkammgebirge); the catalog says "Name (Role)" without the area (05.12.: the new flight masters should say where they are,
-- as Sku's do). A flight master is recognised by its English role (same rule as navpack/flugmeister.py); the area name comes from
-- Sku's own area table.
local FLIGHT_ROLES_EN = {"Gryphon Master", "Wind Rider Master", "Hippogryph Master", "Bat Handler", "Flight Master", "Flight Mistress"}
local function tIsFlightMaster(aNameEn)
	local tRole = type(aNameEn) == "string" and string.match(aNameEn, "%(([^()]*)%)%s*$")
	if not tRole then return false end
	for _, r in ipairs(FLIGHT_ROLES_EN) do
		if string.sub(tRole, -#r) == r then return true end
	end
	return false
end
local tAreaNameCache = {}
local function tAreaName(aUiMap)
	local c = tAreaNameCache[aUiMap]
	if c == nil then
		local tExt = SkuDB and SkuDB.ExternalMapID and SkuDB.ExternalMapID[aUiMap]
		local tArea = tExt and SkuDB.InternalAreaTable and SkuDB.InternalAreaTable[tExt.AreaId]
		c = tArea and tArea.AreaName_lang and tArea.AreaName_lang[Sku.Loc] or false
		tAreaNameCache[aUiMap] = c
	end
	return c or nil
end
-- the area of a flight master: 7th field of its entry in SkuEngineFlight (the zone whose NET has ground there, worked out by the
-- build: the zone boxes overlap at the borders, the box of Elwynn holds the flight master of Stormwind)
local function tFlightArea(aGroup, x, y)
	for _, t in ipairs((type(_G.SkuEngineFlight) == "table" and _G.SkuEngineFlight[aGroup.key]) or {}) do
		if t[7] and math.abs(t[1] - x) < 0.5 and math.abs(t[2] - y) < 0.5 then return tAreaName(t[7]) end
	end
	return nil
end
-- list entry {name = "Name (Role)", kind} -> name "Name;Role;Area", kind "" (the list then reads "...;Greifenmeisterin;Flusslande;;Engine").
-- Without a known area the entry stays as it is.
local function tSkuStyleFlight(b, aGroup)
	local tBase, tRole = string.match(b.name, "^(.-)%s*%(([^()]*)%)%s*$")
	local tArea = tBase and tFlightArea(aGroup, b.x, b.y)
	if tBase and tRole and tArea then
		b.name = tBase .. ";" .. tRole .. ";" .. tArea
		b.kind = ""
	end
end

-- aOnlyName (optional, Ctrl-Z "next waypoint of the same name", 26.12.2026): only the targets of exactly this name, EVERY spawn of
-- it (not just the nearest one as in the lists), so that the next unvisited spawn can be picked.
local function tTargetsWithoutSku(aGroup, aGrid, px, py, aMaxDist, aNamed, aMultiFloor, aOnlyName)
	local rBest, rOrder = {}, {}
	tEnsureExtras(aGroup)
	for _, t in ipairs(_G.SkuEngineTargets[aGroup.key] or {}) do
		if not aOnlyName or ((Sku.Loc == "deDE") and t[3] or t[4]) == aOnlyName then
		local tShow
		if tWvAt(aGroup, t[1], t[2]) or ALWAYS_OFFER_KINDS[t[5]] then
			-- [WV-only areas, 16.11.2026] a group flagged wv (new Forever areas where Sku has no routes of its own: the data pack's spawns
			-- there hang on no network) takes EVERY target from WV: no radius test against Sku waypoints.
			tShow = true
		elseif aNamed and (t[7] == 1 or string.sub(t[5], 1, 10) == "Questgeber") then
			tShow = not tSameNameNear(tNamedByName(aNamed), t, aNamed)
		else
			tShow = not tNearGrid(aGrid, t[1], t[2])
		end
		if not tShow and aMultiFloor and not NON_NPC_KINDS[t[5]] and tMultiFloor(t) then tShow = true end
		if tShow then
			local tName = (Sku.Loc == "deDE") and t[3] or t[4]
			local tKind = (Sku.Loc == "deDE") and t[5] or (t[6] or t[5])
			local tKey = tName.."\1"..tKind
			if aOnlyName then tKey = tKey.."\1"..t[1]..":"..t[2] end   -- every spawn is its own entry
			local d = math.sqrt((t[1] - px) ^ 2 + (t[2] - py) ^ 2)
			local b = rBest[tKey]
			if aMaxDist and d > aMaxDist then
				-- too far
			elseif not b then
				b = {x = t[1], y = t[2], name = tName, kind = tKind, dist = d, flight = tIsFlightMaster(t[4]) or nil}
				rBest[tKey] = b
				rOrder[#rOrder + 1] = b
			elseif d < b.dist then
				b.x, b.y, b.dist = t[1], t[2], d
			end
		end
		end   -- aOnlyName
	end
	return rOrder
end

-- [Forever, 27.11.2026] a new NPC the engine takes over: when its catalog target stands in the list already, its
-- hidden Sku waypoint is not offered a second time
local function tOfferedByCatalog(aList, w)
	if not (SkuNav.IsEngineOnlyWp and SkuNav:IsEngineOnlyWp(w[3])) then return false end
	local tKey = tNormName(string.match(w[3], "^([^;]*)"))
	for _, t in ipairs(aList) do
		if (t.x - w[1]) ^ 2 + (t.y - w[2]) ^ 2 <= 25
			and (tNormName(t.name) == tKey or tNormName(string.match(t.name, "^(.-)%s*%(") or t.name) == tKey) then
			return true
		end
	end
	return false
end

-- [Forever, Fundstellen-Wache, 11.12.2026] known herb and ore spawns of the player's group around a point, nearest first (for
-- SkuCore/minimapScanner.lua). Loads the group's data addon only, no zone is decoded.
function Engine:GatherSpawns(aHerbs, aOre, px, py, aRadius)
	local rList, tSeen = {}, {}
	local tNameField = (Sku.Loc == "deDE") and 3 or 4
	if not self:Available() then return rList end
	local tGroup = tGroupAt(px, py)
	if not tGroup then return rList end
	local tMax = aRadius * aRadius
	for _, t in ipairs((_G.SkuEngineTargets and _G.SkuEngineTargets[tGroup.key]) or {}) do
		if (aHerbs and t[5] == "Kraut") or (aOre and t[5] == "Erzvorkommen") then
			local d = (t[1] - px) ^ 2 + (t[2] - py) ^ 2
			local k = t[1] .. ":" .. t[2]
			if d <= tMax then
				if not tSeen[k] then
					tSeen[k] = {x = t[1], y = t[2], d = d, names = {}}
					rList[#rList + 1] = tSeen[k]
				end
				tSeen[k].names[t[tNameField]] = true
			end
		end
	end
	table.sort(rList, function(a, b) return a.d < b.d end)
	return rList
end

-- Targets of this group that Sku cannot reach. aReachable = set of Sku waypoint names that Sku can reach from the player
-- (from the route list's own search); a target counts as reachable by Sku when such a waypoint lies near it.
function Engine:ListTargets(aReachable)
	local rList = {}
	if not self:Available() then return rList end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" then return rList end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return rList end
	local tSkuNear = {}
	if aReachable then
		for tName in pairs(aReachable) do
			local tData = SkuNav:GetWaypointData2(tName)
			if tData and tData.worldX then
				tSkuNear[#tSkuNear + 1] = {tData.worldX, tData.worldY}
			end
		end
	end
	local tNamed = self:SkuNamedPositions()
	local tMaxDist = tMaxDistance()
	for _, t in ipairs(tTargetsWithoutSku(tGroup, tPosGrid({tSkuNear, tNamed}), px, py, tMaxDist, tNamed, aReachable ~= nil)) do
		t.dist = math.floor(t.dist)
		rList[#rList + 1] = t
	end
	local tFlightOwn = {}   -- flight masters of the own catalog: named like Sku's at the end (the name checks below need the catalog name)
	for _, t in ipairs(rList) do
		if t.flight then tFlightOwn[#tFlightOwn + 1] = t end
	end
	-- [Neighbour flight masters, Engine 18.15, 05.12.2026] the flight masters of the neighbour groups (SkuEngineFlight in Engine_Index.lua,
	-- a small list: the neighbours' data addons are NOT loaded for the list). Engine:Route loads the neighbour when one is picked.
	-- Not offered when Sku reaches it itself (a reachable Sku waypoint within TARGET_SKU_RADIUS) or the list has it already.
	-- Same distance limit as every other target list (routesMaxDistance, Sku's own rule): a way across two big groups (up to 10 km)
	-- took up to 5 s to compute offline, far more in the game.
	if aReachable and type(_G.SkuEngineFlight) == "table" then
		local tReachGrid = tPosGrid({tSkuNear})
		local tHave = {}
		for _, t in ipairs(rList) do tHave[tNormName(string.match(t.name, "^(.-)%s*%(") or t.name)] = true end
		-- one entry per name, the nearest (as the other target lists: the way goes to the nearest one)
		local tBest, tOrder = {}, {}
		for _, g in ipairs(tPlayerNeighbours(tGroup, px, py)) do
			for _, t in ipairs(_G.SkuEngineFlight[g.key] or {}) do
				local tName = (Sku.Loc == "deDE") and t[3] or t[4]
				local tKey = tNormName(string.match(tName, "^(.-)%s*%(") or tName)
				local d = math.sqrt((t[1] - px) ^ 2 + (t[2] - py) ^ 2)
				if not tHave[tKey] and not (tMaxDist and d > tMaxDist) and not tNearGrid(tReachGrid, t[1], t[2]) then
					local b = tBest[tKey]
					if not b then
						b = {x = t[1], y = t[2], name = tName, kind = (Sku.Loc == "deDE") and t[5] or (t[6] or t[5]), dist = d, group = g}
						tBest[tKey] = b
						tOrder[#tOrder + 1] = b
					elseif d < b.dist then
						b.x, b.y, b.dist = t[1], t[2], d
					end
				end
			end
		end
		for _, b in ipairs(tOrder) do
			b.dist = math.floor(b.dist)
			tSkuStyleFlight(b, b.group)
			b.group = nil
			rList[#rList + 1] = b
		end
	end
	-- Sku's own targets that Sku cannot reach from this entry point (e.g. the harbor is an island of Sku's net): the engine
	-- walks there. Only when the caller gave the reachable set; a target Sku reaches is never added.
	-- Sku names every spawn of a unit by its own waypoint ("Name;Role;Area;3;75.6;9.6"): of the spawns of one name only the nearest
	-- one is offered (as with the catalog targets above), otherwise the list holds thousands of entries.
	if aReachable and not tGroup.wv then   -- not in WV-only areas: the engine targets above already cover every spawn there
		local tBest, tOrder = {}, {}
		for _, w in ipairs(tNamed) do
			local d = (w[1] - px) ^ 2 + (w[2] - py) ^ 2
			if not aReachable[w[3]] and not (tMaxDist and d > tMaxDist ^ 2) and not tWvAt(tGroup, w[1], w[2])
				and not tOfferedByCatalog(rList, w) then
				local tKey = string.gsub(w[3], ";%d+;[%d%.]+;[%d%.]+$", "")
				local b = tBest[tKey]
				if not b then
					b = {x = w[1], y = w[2], name = w[3], kind = "", d2 = d}
					tBest[tKey] = b
					tOrder[#tOrder + 1] = b
				elseif d < b.d2 then
					b.x, b.y, b.name, b.d2 = w[1], w[2], w[3], d
				end
			end
		end
		for _, b in ipairs(tOrder) do
			b.dist = math.floor(math.sqrt(b.d2))
			b.d2 = nil
			rList[#rList + 1] = b
		end
	end
	for _, t in ipairs(tFlightOwn) do tSkuStyleFlight(t, tGroup) t.flight = nil end
	table.sort(rList, function(a, b) return a.dist < b.dist end)
	return rList
end

-- Called by SkuNav.RouteFollowOnAction when the picked list entry is an engine target. Fills the data that the unit route
-- ("Einheiten Route") follows (world points) and returns true; otherwise says why not and returns false.
-- [Back, Forever 15.11.2026] "Reverse route" (Ctrl-Shift-Z) of Sku walks the waypoints of the route backwards. The way points of an
-- engine route are temporary waypoints ("Einheiten;Route;n"); they are deleted when the route ends, so Sku's reverse data points at
-- nothing and the key stays silent. The engine therefore keeps the points of its last route and, when Sku's reverse data is gone,
-- walks them back as a new engine route (the points reversed, from the one nearest to the player).
local tReverseHooked = false
local function tHookReverse()
	if tReverseHooked or type(SkuNav.StartReverseRtFollow) ~= "function" then return end
	tReverseHooked = true
	local tOrig = SkuNav.StartReverseRtFollow
	SkuNav.StartReverseRtFollow = function(self, ...)
		local tRev = SkuNav.ReverseRt and SkuNav.ReverseRt.meta
		local tSkuOk = tRev and tRev.metapathFollowingStart and SkuNav:GetWaypointData2(tRev.metapathFollowingStart)
		if not tSkuOk and Engine.lastRoute and Engine:ReverseFollow() then return end
		return tOrig(self, ...)
	end
end

-- the last engine route backwards, from the point nearest to the player (a tie goes to the later point). Returns true when started.
function Engine:ReverseFollow()
	local tLast = self.lastRoute
	local px, py = UnitPosition("player")
	if not tLast or type(px) ~= "number" or type(py) ~= "number" then return false end
	local tBest, tBestD
	for i, p in ipairs(tLast.pts) do
		local d = (p[1] - px) ^ 2 + (p[2] - py) ^ 2
		if not tBestD or d <= tBestD then tBest, tBestD = i, d end
	end
	if not tBest or tBestD > 40 ^ 2 then return false end
	local rev, revZ = {}, {}
	for i = tBest, 1, -1 do rev[#rev + 1] = {tLast.pts[i][1], tLast.pts[i][2]}; revZ[#rev] = tLast.zs and tLast.zs[i] end
	if #rev < 2 then return false end
	tLog("reverse", "points", #rev)
	SkuNav.RouteFollowOnAction({name = "Engine"}, {engineTarget = {points = rev, zs = revZ, x = rev[#rev][1], y = rev[#rev][2], name = "Engine"}}, "Engine")
	return true
end

-- [Height along the route, Forever 27.11.2026] As WowVision (HeightAnchor): while an engine route is followed, the height
-- advances with the player along the current leg and is kept as the last known one after the route ends (arrival, or
-- walking it only partly). So the next route or entry list starts on the right floor, wherever in the game. Without a
-- route there is nothing to follow (the game gives no height).
local TRACK_MAX_YD = 15
-- the route's height counts only where the map has such a floor under the player (or no floor at all): a route started on a wrong
-- floor does not carry its height on. Outside the wv areas it is only the preference among the walked floors (tCurrent).
local function tSetFromRoute(z, x, y)
	if not tWvAt(tGroupOf(x, y), x, y) then
		local bands = tFloorBands(tNet(), x, y)
		local fits = #bands == 0
		for _, b in ipairs(bands) do
			if z >= b.zMin - 3 and z <= b.zMax + 3 then fits = true break end
		end
		tWalk.route = fits and z or nil
		tWalk.x, tWalk.y = x, y
		tCurrent()
		return
	end
	tSetLastZ(z, x, y)
end
local function tDropRoutePreference()
	if tWalk.route then
		tWalk.route = nil
		tCurrent()
	end
end
-- arrived = the follow had come to its last leg (the final point may be passed between two looks); not merely: near the end in the
-- plane, a floor above or below
local ARRIVE_YD = 5
local tTrackedRoute, tTrackedWp, tTrackTicker
function Engine:TrackHeight()
	local tLast = self.lastRoute
	if not (tLast and tLast.pts and tLast.zs) then return end
	if tLast == self.mutedRoute then tTrackedRoute = nil return end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return end
	local function tDist(p) return math.sqrt((p[1] - px) ^ 2 + (p[2] - py) ^ 2) end
	if SkuNav.IsFollowingEngineRoute and SkuNav:IsFollowingEngineRoute() then
		local n = SkuSettings:Sub("SkuNav").metapathFollowingCurrentWp
		local b, bz = n and tLast.pts[n], n and tLast.zs[n]
		if not (b and bz) then return end
		tTrackedRoute, tTrackedWp = tLast, n
		local a, az = tLast.pts[n - 1], tLast.zs[n - 1]
		if not (a and az) then
			if tDist(b) <= 5 then tSetFromRoute(bz, px, py) end   -- first leg: the start height of the route counts until the first point
			return
		end
		-- distance to the leg: a player who left the route keeps the last height
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l2 = dx * dx + dy * dy
		local t = l2 > 0.0001 and math.max(0, math.min(1, ((px - a[1]) * dx + (py - a[2]) * dy) / l2)) or 1
		if math.sqrt((a[1] + t * dx - px) ^ 2 + (a[2] + t * dy - py) ^ 2) > TRACK_MAX_YD then tDropRoutePreference() return end
		local da, db = tDist(a), tDist(b)
		tSetFromRoute((da + db > 0) and (az + (bz - az) * da / (da + db)) or bz, px, py)
	elseif tTrackedRoute == tLast then
		tTrackedRoute = nil
		local e, ez = tLast.pts[#tLast.pts], tLast.zs[#tLast.pts]
		if e and ez and (tTrackedWp or 0) >= #tLast.pts - 1 and tDist(e) <= ARRIVE_YD and (tWvAt(tGroupOf(px, py), px, py) or tHasFloor(ez)) then
			tSetLastZ(ez, px, py)   -- arrived
		else
			tDropRoutePreference()
		end
	end
end

local function tStartTracking()
	if not tTrackTicker and C_Timer and C_Timer.NewTicker then
		tTrackTicker = C_Timer.NewTicker(0.5, function() Engine:TrackHeight() end)
	end
end

function Engine:PrepareFollow(aTarget)
	local pts, why, tZs
	if aTarget.points then
		pts = {}   -- the way back: the points are given (reversed route), nothing to compute
		for i, p in ipairs(aTarget.points) do pts[i] = {p[1], p[2]} end
		tZs = aTarget.zs
	else
		local _
		if aTarget.computed then   -- [Engine 19.1] computed in the background (FollowLater)
			pts, why, tZs, self.lastSafeDetour = aTarget.computed.pts, aTarget.computed.why, aTarget.computed.zs, aTarget.computed.detour
		else
			pts, why, _, tZs = self:Route(aTarget.x, aTarget.y, aTarget.floorZ, aTarget.name, aTarget.targetZ)
		end
	end
	if not pts then
		SkuOptions.Voice:OutputStringBTtts(L["Error"], false, true, 0.3, true)
		-- plain texts, no new Sku.L keys (the locale library raises an error for a missing key)
		local tDe = (Sku.Loc == "deDE")
		local tText = {
			height_unknown = tDe and "Engine Route: Hoehe unklar" or "Engine route: height unclear",
			wrong_zone = tDe and "Engine Route: nicht in diesem Gebiet" or "Engine route: not in this area",
			no_route = tDe and "Engine Route: keine Route gefunden" or "Engine route: no route found",
		}
		SkuOptions.Voice:OutputStringBTtts(tText[why] or tText.no_route, false, true, 0.3, true)
		tLog("no route", tostring(why))
		return false
	end
	-- the last point is the target itself
	if not aTarget.points then
		pts[#pts + 1] = {aTarget.x, aTarget.y}
		if tZs then tZs[#pts] = tZs[#pts - 1] end   -- the target stands on the floor of the last route node
	end
	-- kept for "reverse route" (see above); the heights of the points are kept too (floor of the running route, PlayerHeight)
	local tKeep = {}
	for i, p in ipairs(pts) do tKeep[i] = {p[1], p[2]} end
	-- the name of the target too, for the way back after a detour (Detour.lua); a reversed route has none
	self.lastRoute = {pts = tKeep, zs = tZs, name = aTarget.name ~= "Engine" and aTarget.name or nil}
	-- [26.12.2026] Ctrl-Z (next waypoint of the same name) at the end of this route
	if not aTarget.points and type(aTarget.name) == "string" and aTarget.name ~= "Engine" and aTarget.x and aTarget.y then
		self:RememberSpawn(aTarget.name, aTarget.kind, aTarget.x, aTarget.y)
	end
	tHookReverse()
	tStartTracking()
	if not aTarget.points and self.lastSafeDetour and self.lastSafeDetour >= 1 then
		local tDetour = math.floor(self.lastSafeDetour + 0.5)
		SkuOptions.Voice:OutputStringBTtts((Sku.Loc == "deDE") and ("Sichere Route, " .. tDetour .. " Meter Umweg")
			or ("Safe route, " .. tDetour .. " yards longer"), false, true, 0.3, true)
	end
	SkuSettings:Sub("SkuNav").metapathFollowingUnitDbWaypoint = true
	SkuSettings:Sub("SkuNav").metapathFollowingUnitDbWaypointData = pts
	SkuNav.engineWorldPoints = true
	return true
end

-- [Engine 19.1, background] A route picked by the player is computed in time slices (N.Job: the engine's searches yield), so the game
-- does not hang. A route that is ready within the first slice starts at once, as before; a longer one says so and starts when done.
-- Only one at a time, the newest wins: another route, another selected waypoint or the end of following drops the pending one.
local JOB_FIRST_MS, JOB_SLICE_MS, JOB_SAY_AFTER = 40, 20, 0.7   -- ms, ms, seconds
local tJobFrame

function Engine:CancelBackground()
	if not self.job then return end
	self.job, self.jobRoute = nil, nil
	if tJobFrame then tJobFrame:SetScript("OnUpdate", nil) end
	local N = tNet()
	if N.SetSafety then N.SetSafety(0) end   -- the dropped search may have left the safe routes switched on
	N.safetyLight = false
	tLog("background route dropped")
end

-- fn (returns ONE value) runs in slices, aDone(value) afterwards (nil after an error)
function Engine:InBackground(fn, aDone)
	self:CancelBackground()
	local N = tNet()
	if not (N.Job and CreateFrame and debugprofilestop) then return aDone(fn()) end
	local tJob = N.Job(fn)
	self.job = tJob
	self.jobRoute = SkuNav:RunningRoute()   -- it runs on until the new route is there
	local function tStep(aBudget)
		local tFinished, tResult, tError = tJob:Step(aBudget, debugprofilestop)
		if not tFinished then return false end
		self.job = nil
		if tJobFrame then tJobFrame:SetScript("OnUpdate", nil) end
		if tResult == nil and tError then
			tLog("background route error", tostring(tError))
			if N.SetSafety then N.SetSafety(0) end
			N.safetyLight = false
		end
		aDone(tResult)
		return true
	end
	if tStep(JOB_FIRST_MS) then return end
	local tSince, tSaid = GetTime(), false
	tJobFrame = tJobFrame or CreateFrame("Frame")
	tJobFrame:SetScript("OnUpdate", function()
		if self.job ~= tJob or tStep(JOB_SLICE_MS) then return end
		if not tSaid and GetTime() - tSince > JOB_SAY_AFTER then
			tSaid = true
			SkuOptions.Voice:OutputStringBTtts((Sku.Loc == "deDE") and "Route wird berechnet" or "Calculating route", false, true, 0.3, true)
		end
	end)
end

-- Called by SkuNav.RouteFollowOnAction before PrepareFollow. true: taken over, aStart(target with the computed route) is called
-- when the route is there (at once for a short one). false: nothing to compute (the way back, an already computed target).
function Engine:FollowLater(aTarget, aStart)
	if aTarget.points or aTarget.computed or not self:Available() then return false end
	self:InBackground(function()
		local pts, why, _, zs = Engine:Route(aTarget.x, aTarget.y, aTarget.floorZ, aTarget.name, aTarget.targetZ)
		return {pts = pts, why = why, zs = zs, detour = Engine.lastSafeDetour}
	end, function(aResult)
		local tCopy = {}
		for k, v in pairs(aTarget) do tCopy[k] = v end
		tCopy.computed = aResult or {why = "no_route"}
		aStart(tCopy)
	end)
	return true
end

-- a pending route is dropped when the player ends following or selects a waypoint in the meantime
if Sku.isForever and SkuNav.EndFollowingWpOrRt and SkuNav.SelectWP then
	local tSkuEnd, tSkuSelect, tSkuCancel = SkuNav.EndFollowingWpOrRt, SkuNav.SelectWP, SkuNav.CancelNavigationSilent
	SkuNav.EndFollowingWpOrRt = function(self, ...)
		Engine:CancelBackground()
		return tSkuEnd(self, ...)
	end
	SkuNav.SelectWP = function(self, aWpName, ...)
		-- the next point of the route that was running when the computation started is no new choice (19.12.2026: it silently dropped the
		-- route keys of the quick waypoints when they were pressed while walking)
		if aWpName and aWpName ~= "" and not (Engine.jobRoute and SkuNav:RunningRoute() == Engine.jobRoute) then Engine:CancelBackground() end
		-- [26.12.2026] Ctrl-Z picked the next engine spawn of a name: it becomes the temporary waypoint now
		local tNext = Engine.nextSpawn
		if tNext and aWpName == tNext.name then
			Engine.nextSpawn = nil
			if GetTime() - tNext.time < 5 then Engine:MaterializeSpawn(tNext) end
		end
		return tSkuSelect(self, aWpName, ...)
	end
	SkuNav.CancelNavigationSilent = function(self, ...)
		local tPending = Engine.job ~= nil
		Engine:CancelBackground()
		return tSkuCancel(self, ...) or tPending
	end
end

-- Shift-F9 list (waypoints of the current map): targets of the group that have NO Sku waypoint near (aSkuPositions = list of {x, y} of
-- every waypoint Sku offers on this map). Returns {key = list entry name, x, y, dist}. The entry is made a real (temporary)
-- waypoint only when it is picked (EnsureTempWaypoint), so Sku's data stays as it is.
Engine.pendingWaypoints = {}
function Engine:ListWaypointTargets(aSkuPositions)
	local rList = {}
	Engine.pendingWaypoints = {}
	if not self:PlayerInZone() then return rList end
	local px, py = UnitPosition("player")
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return rList end
	aSkuPositions = aSkuPositions or {}
	local tNamedAll = self:SkuNamedPositions()
	for _, t in ipairs(tTargetsWithoutSku(tGroup, tPosGrid({aSkuPositions, tNamedAll}), px, py, nil, tNamedAll)) do
		local name = t.name..";"..t.kind..";Engine"
		local entry = {key = name, x = t.x, y = t.y, dist = math.floor(t.dist)}
		rList[#rList + 1] = entry
		Engine.pendingWaypoints[name] = entry
	end
	return rList
end

-- Called when a waypoint list entry is picked: if it is an engine target, make it a temporary waypoint (like Sku's own
-- temporary waypoints of the unit routes) so that Sku can select and follow it. Returns true when it did.
function Engine:EnsureTempWaypoint(aName)
	local entry = Engine.pendingWaypoints[aName]
	if not entry then return false end
	Engine.nextSpawn = nil
	-- [26.12.2026] a temporary waypoint of this name may stand at ANOTHER spawn (Ctrl-Z picked the next spawn of the name): it is
	-- only reused when it stands where the list entry says
	local tOld = SkuNav:GetWaypointData2(aName)
	if tOld and tOld.worldX and (tOld.worldX - entry.x) ^ 2 + (tOld.worldY - entry.y) ^ 2 <= 1 then
		Engine.lastSpawn = {name = aName, x = entry.x, y = entry.y}
		return true
	end
	SkuNav:ClearWaypointsTemporary()
	local tName = SkuNav:CreateWaypoint(aName, entry.x, entry.y, 1, true, true)
	if not tName then return false end
	SkuSettings:Sub("SkuNav").WaypointsTemporary = SkuSettings:Sub("SkuNav").WaypointsTemporary or {}
	SkuSettings:Sub("SkuNav").WaypointsTemporary[#SkuSettings:Sub("SkuNav").WaypointsTemporary + 1] = tName
	Engine.lastSpawn = {name = aName, x = entry.x, y = entry.y}
	return true
end

---------------------------------------------------------------------------------------------------------------------------------------
-- [Ctrl-Z "select next waypoint of the same name", Engine, 26.12.2026]
-- Sku's key (SKU_KEY_SELECTNEXTBASEWAYPOINT, SkuNav:GetClosestWaypointFromBaseName) walks Sku's own waypoints of the same base name,
-- nearest unvisited first. An engine target (list entry "Name;Kind;Engine", or an engine route to it) is no Sku waypoint, so the key
-- found nothing after one. Now the engine's other spawns of the same name (the ones Sku has no waypoint for, as in the lists) are
-- candidates as well: the nearest one that was not visited wins; if Sku has a candidate too, the nearer of the two wins (a tie goes
-- to Sku). Sku's own function and Core.lua stay as they are; this wraps it (see below). The picked spawn becomes a temporary
-- waypoint only when it is really selected (SelectWP hook), like a list entry.
-- Visited (as Sku's own memory, same settings): the spawn the player stood at (within SPAWN_REACHED_YD) when asking for the next one.
Engine.visitedSpawns = {}
Engine.lastSpawn = nil    -- {name = "Name;Kind;Engine", x, y}: the engine target the player went to last
Engine.nextSpawn = nil    -- {name, x, y, time}: picked by the key, not yet selected
local SPAWN_REACHED_YD = 15

local function tSpawnKey(x, y)
	return string.format("%.1f:%.1f", x, y)
end

local function tSpawnVisited(aKey)
	local tNav = SkuSettings:Sub("SkuNav")
	if not tNav.trackVisited then return false end
	local tTime = Engine.visitedSpawns[aKey]
	if not tTime then return false end
	local tExpire = ((tNav.timeForVisitedToExpire or 1) - 1) * 60
	if tExpire == 0 then return true end   -- 0 = refresh disabled (as Sku's own)
	if GetServerTime() - tTime > tExpire then
		Engine.visitedSpawns[aKey] = nil
		return false
	end
	return true
end

-- an engine route to a target (PrepareFollow): the key must work at its end as after a Sku waypoint
function Engine:RememberSpawn(aName, aKind, x, y)
	local tFull = aName .. ";" .. (aKind or "") .. ";Engine"
	self.lastSpawn = {name = tFull, x = x, y = y}
	self.nextSpawn = nil
	SkuNav.lastSelectedWaypointFullName = tFull
end

-- The nearest not yet visited engine spawn of the base name, not the one the player came from. Returns the list-style name and the
-- distance; remembers the pick in Engine.nextSpawn. nil when there is none (or no engine data here).
function Engine:NextSpawnByName(aBaseName, aOriginName)
	self.nextSpawn = nil
	if not (aBaseName and self:Available()) then return nil end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return nil end
	local tGroup = tPlayerGroupAt(px, py)
	if not tGroup then return nil end
	tEnsureExtras(tGroup)
	-- cheap test first: most names have no engine spawn at all, then no position list is built
	local tHas = false
	for _, t in ipairs((type(_G.SkuEngineTargets) == "table" and _G.SkuEngineTargets[tGroup.key]) or {}) do
		if ((Sku.Loc == "deDE") and t[3] or t[4]) == aBaseName then tHas = true break end
	end
	if not tHas then return nil end
	local tOrigin = self.lastSpawn
	if tOrigin and tOrigin.name ~= aOriginName then tOrigin = nil end
	local tOriginKey = tOrigin and tSpawnKey(tOrigin.x, tOrigin.y)
	if tOrigin and (tOrigin.x - px) ^ 2 + (tOrigin.y - py) ^ 2 <= SPAWN_REACHED_YD ^ 2 then
		self.visitedSpawns[tOriginKey] = GetServerTime()   -- the player stands at it: visited
	end
	local tNamed = self:SkuNamedPositions()
	local tList = tTargetsWithoutSku(tGroup, tPosGrid({tNamed}), px, py, tMaxDistance(), tNamed, false, aBaseName)
	table.sort(tList, function(a, b) return a.dist < b.dist end)
	for _, t in ipairs(tList) do
		local tKey = tSpawnKey(t.x, t.y)
		if tKey ~= tOriginKey and not tSpawnVisited(tKey) then
			self.nextSpawn = {name = t.name .. ";" .. t.kind .. ";Engine", x = t.x, y = t.y, time = GetTime()}
			return self.nextSpawn.name, t.dist
		end
	end
	return nil
end

-- the picked spawn becomes the temporary waypoint (replaces the old temporary ones, as a list pick does)
function Engine:MaterializeSpawn(aSpawn)
	SkuNav:ClearWaypointsTemporary()
	local tName = SkuNav:CreateWaypoint(aSpawn.name, aSpawn.x, aSpawn.y, 1, true, true)
	if not tName then return false end
	SkuSettings:Sub("SkuNav").WaypointsTemporary = SkuSettings:Sub("SkuNav").WaypointsTemporary or {}
	SkuSettings:Sub("SkuNav").WaypointsTemporary[#SkuSettings:Sub("SkuNav").WaypointsTemporary + 1] = tName
	self.lastSpawn = {name = aSpawn.name, x = aSpawn.x, y = aSpawn.y}
	return true
end

if Sku.isForever and SkuNav.GetClosestWaypointFromBaseName then
	local tSkuClosest = SkuNav.GetClosestWaypointFromBaseName
	SkuNav.GetClosestWaypointFromBaseName = function(self, aBaseName, aOriginName, ...)
		local tSkuName = tSkuClosest(self, aBaseName, aOriginName, ...)
		local tEngName, tEngDist = Engine:NextSpawnByName(aBaseName, aOriginName)
		if not tEngName then return tSkuName end
		if tSkuName then
			local px, py = UnitPosition("player")
			local tData = SkuNav:GetWaypointData2(tSkuName)
			if not (tData and tData.worldX and type(px) == "number")
				or SkuNav:Distance(px, py, tData.worldX, tData.worldY) <= tEngDist then
				Engine.nextSpawn = nil
				return tSkuName
			end
		end
		return tEngName
	end
end

-- Warm-up: after logging in or changing the zone, inside a group with engine data, load the data and decode the zones one after
-- the other in the background, so that the first list does not hang (loading the big addon and decoding the zone nets takes
-- a second or more). Elsewhere nothing is loaded. Not in combat.
function Engine:Preload()
	if not self:Available() then return end
	if InCombatLockdown and InCombatLockdown() then return end
	local px, py = UnitPosition("player")
	if type(px) ~= "number" or type(py) ~= "number" then return end
	local tGroup = tGroupAt(px, py)   -- loads the data addon the first time
	if not tGroup then return end
	local N = tNet()
	for i, z in ipairs(tGroup.zones) do
		C_Timer.After((i - 1) * 0.5, function()
			if not (N.zones and N.zones[z]) then N.LoadZone(z) end
		end)
	end
	C_Timer.After(#tGroup.zones * 0.5, function() tBuildGrid(tGroup) end)
	C_Timer.After(#tGroup.zones * 0.5 + 1, function() Engine:PrepareDanger(tGroup) end)
	-- the names of Sku's waypoints take ~0.4 s to collect: do it now, not when the first list is opened (kept 10 minutes)
	C_Timer.After(#tGroup.zones * 0.5 + 6, function()
		namedRetries = 0
		Engine:WarmNamedPositions()
	end)
end

if Sku.isForever and CreateFrame and C_Timer then
	local tPreloadFrame = CreateFrame("Frame")
	tPreloadFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	tPreloadFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	tPreloadFrame:SetScript("OnEvent", function()
		C_Timer.After(8, function()
			if not Engine.__revisionLogged then
				-- shadow number of the engine (data + code), never spoken: only in the debug log, see navpack/engine-staende/README.md
				Engine.__revisionLogged = true
				dprint("engine revision", tostring(_G.SkuEngineRevision or "?"))
			end
			Engine:Preload()
		end)
	end)
end

-- [Forever, 20.11.2026] Warm-up also when the player's group changes WITHOUT a zone event (zone boxes of neighbouring groups overlap; flights,
-- ships and riding along a border cross them silently). ZONE_CHANGED_NEW_AREA alone left the new group cold until the first list was opened
-- (loading and decoding the zones: a second or more). Checked every 3 s with the cheap box test (no addon is loaded for the check); the
-- warm-up itself is Engine:Preload (idempotent: loaded zones, grid and name cache are kept). Not in combat. Memory stays at the player's group
-- (plus a group used in the last 90 s, see tUnloadOtherGroups).
if Sku.isForever and C_Timer and C_Timer.NewTicker then
	local tLastKey
	C_Timer.NewTicker(3, function()
		if InCombatLockdown and InCombatLockdown() then return end
		if not Engine:Available() then return end
		local px, py = UnitPosition("player")
		if type(px) ~= "number" or type(py) ~= "number" then return end
		local tG = tGroupOf(px, py)
		local tKey = tG and tG.key or nil
		if tKey == tLastKey then return end
		tLastKey = tKey
		if tKey then C_Timer.After(1, function() Engine:Preload() end) end
	end)
end

-- [Forever, 12.12.2026] a route to a point without a picked floor: where the player's floor is unclear every floor at the player
-- is tried, the shortest route wins. The last point is the target itself. Used by the corpse run, the route keys of the quick
-- waypoints and the way back after a detour.
function Engine.AnyFloorRoute(x, y, aName, aTargetZ)
	local pts, why, len, zs = Engine:Route(x, y, nil, aName, aTargetZ)
	if not pts and why == "height_unknown" then
		for _, z in ipairs(Engine:FloorChoices() or {}) do
			local p2, _, l2, z2 = Engine:Route(x, y, type(z) == "table" and z.z or z, aName, aTargetZ)
			if p2 and (not len or l2 < len) then pts, len, zs = p2, l2, z2 end
		end
	end
	if pts then
		pts[#pts + 1] = {x, y}
		if zs then zs[#pts] = zs[#pts - 1] end
	end
	return pts, why, len, zs
end

-- [Forever, 12.12.2026] Alt+Shift+F5..F7: walk to quick waypoint 1..3 on a route instead of the straight beacon (the finds of the
-- gather watch lie there). Engine route first, it ends on the point itself; where the engine has none, Sku's close route.
if Sku.isForever then
	local DIRECT_YD = 15   -- yd: this close the beacon is enough
	function SkuNav:StartRouteToQuickWP(aNumber)
		local tName = L["Quick waypoint"] .. ";" .. aNumber
		local tSet = SkuSettings:Sub("SkuNav")
		local wp = SkuNav:GetWaypointData2(tName)
		local px, py = UnitPosition("player")
		if tSet.routeRecording == true or not (wp and wp.worldX and type(px) == "number") then
			SkuOptions.Voice:OutputStringBTtts(L["Error"], false, true, 0.3, true)
			return
		end
		local x, y = wp.worldX, wp.worldY
		SkuNav:RememberBeforeDetour()
		if math.sqrt((x - px) ^ 2 + (y - py) ^ 2) < DIRECT_YD then
			SkuNav:EndFollowingWpOrRt()
			SkuNav:StartAsDetour(function() SkuNav:SelectWP(tName) end)
			return
		end
		if Engine:PlayerInZone() and Engine:PointInZone(x, y) then
			Engine:InBackground(function()
				local pts, why, len, zs = Engine.AnyFloorRoute(x, y)
				return {pts = pts, why = why, len = len, zs = zs}
			end, function(aResult)
			local pts, why, len, zs
			if aResult then pts, why, len, zs = aResult.pts, aResult.why, aResult.len, aResult.zs end
			if pts then
				tLog("quick waypoint route", aNumber, "length", math.floor(len or 0), "points", #pts)
				SkuNav:StartAsDetour(function() SkuNav.RouteFollowOnAction({name = tName}, {engineTarget = {points = pts, zs = zs}}, tName) end)
				return
			end
			tLog("quick waypoint route: no engine route", tostring(why))
			self:CloseRouteToQuickWP(tName)
			end)
			return
		end
		self:CloseRouteToQuickWP(tName)
	end

	function SkuNav:CloseRouteToQuickWP(tName)
		SkuNav:EndFollowingWpOrRt()
		if SkuNav:StartAsDetour(function() return SkuNav:StartCloseRouteToWaypoint(tName) end) then
			SkuOptions.Voice:OutputStringBTtts(L["Metaroute folgen gestartet"], false, true, 0.2)
			SkuDispatcher:TriggerSkuEvent("SKU_CLOSEROUTE_STARTED")
		else
			SkuOptions.Voice:OutputStringBTtts((Sku.Loc == "deDE") and "Keine Route gefunden" or "No route found", false, true, 0.3, true)
		end
	end
end

-- [Corpse run, Engine 18.17, 05.12.2026] Sku's corpse run (SkuNav:ProcessPlayerDead) only knows Sku's own routes. Where Sku has none
-- (the new areas: Flusslande, ...), it selects the corpse (Quick waypoint 4) as one single waypoint: a straight line of up to thousands
-- of yards, through mountains and water. Then the engine computes the way to the corpse, as for a picked engine target; the route
-- replaces the straight line. Sku's own route to the corpse (where it has one) stays as it is. Once per death; no route -> the straight
-- line of Sku stays, nothing is said.
if Sku.isForever and SkuNav.ProcessPlayerDead then
	local CORPSE_MIN = 30   -- yd: a corpse this close needs no route
	local tCorpseTried = false
	-- [Engine 19.7, 26.12.2026] Error "SkuNav/Core.lua:2741: attempt to index field '?' (a nil value)" at death (Tanaris, after an engine
	-- route to a quest giver): Sku's ProcessPlayerDead ends the running route but keeps metapathFollowingTarget (the last point of
	-- that route, here "Einheiten;Route;15"), then reads it as the target of the corpse run: its route to the corpse does not
	-- contain it, so the list entry is nil and the call stops before the corpse waypoint is announced (and before this hook's
	-- engine route below). Whatever route is ended while the player is a ghost leaves no target behind; the corpse run sets its own.
	hooksecurefunc(SkuNav, "EndFollowingWpOrRt", function()
		if UnitIsGhost("player") then
			local tSet = SkuSettings:Sub("SkuNav")
			tSet.metapathFollowingTarget = nil
			tSet.metapathFollowingEndTarget = nil
		end
	end)
	local tSkuDead = SkuNav.ProcessPlayerDead
	local tPending = false   -- Sku chose the straight line, the engine route is still to be started
	SkuNav.ProcessPlayerDead = function(self, ...)
		local tGhost = UnitIsGhost("player")
		if not tGhost then tCorpseTried, tPending = false, false end
		local tSet = SkuSettings:Sub("SkuNav")
		-- [Engine 19.2] dying while a route is being followed: PLAYER_DEAD only deselects, metapathFollowing stays set until Sku ends
		-- that route itself in the call below. So only the selection counts here.
		local tFree = tSet.selectedWaypoint == ""
		-- [Engine 19.7] no route running: the target of the last route is left over and means nothing (see the hook above)
		if tGhost and tFree and tSet.metapathFollowing ~= true then
			tSet.metapathFollowingTarget = nil
			tSet.metapathFollowingEndTarget = nil
		end
		local r = tSkuDead(self, ...)
		local tQuick = L["Quick waypoint"] .. ";4"
		local tOnLine = tSet.selectedWaypoint == tQuick and tSet.metapathFollowing ~= true
		if tGhost and tFree and tOnLine and not tCorpseTried then tPending = true end
		if not (tPending and tOnLine) then
			tPending = false   -- another waypoint or route was picked meanwhile: that one stays
			return r
		end
		-- after a /reload as a ghost Sku's waypoint data are still being built: the route points of the engine route are Sku waypoints,
		-- so the route waits for them (the straight line of Sku guides until then)
		if SkuNav.wpCacheReady ~= true then return r end
		tPending = false
		tCorpseTried = true
		local wp = SkuNav:GetWaypointData2(tQuick)
		local px, py = UnitPosition("player")
		if not (wp and wp.worldX and type(px) == "number" and Engine:Available()) then return r end
		if math.sqrt((wp.worldX - px) ^ 2 + (wp.worldY - py) ^ 2) < CORPSE_MIN then return r end
		local pts, why, len, zs = Engine.AnyFloorRoute(wp.worldX, wp.worldY)
		if not pts then
			tLog("corpse run: no route", tostring(why))
			return r
		end
		tLog("corpse run", "length", math.floor(len or 0), "points", #pts)
		-- RouteFollowOnAction is the select action of a menu entry: it is called with the entry as self (Options.lua reads self.name)
		SkuNav.RouteFollowOnAction({name = tQuick}, {engineTarget = {points = pts, zs = zs}}, tQuick)
		return r
	end
end
