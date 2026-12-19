---------------------------------------------------------------------------------------------------------------------------------------
-- Back to the previous route (Forever, 19.12.2026): Alt+Shift+F8, SKU_KEY_RESUMEROUTE.
--
-- Walking to quick waypoint 1..3 (Alt+Shift+F5..F7 as a route, Shift+F5..F7 as the bare beacon; the finds of the gather watch lie
-- there) is a DETOUR. The navigation that ran before the first detour is remembered, further detours change nothing. The key computes a
-- new way from where the player stands to the old target.
--
-- Only names and coordinates are remembered: the points of an engine route are temporary waypoints, deleted when the route ends.
-- Forgotten when the player starts another navigation, after resuming, and at every loading screen (routes end there as well).
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local L = Sku.L
local BESIDE_YD = 15   -- yd: this close to the target no route is searched, as in StartRouteToQuickWP

local tSaved           -- the navigation before the first detour: {kind, route, name, x, y, z, points}
local tDetourRoute     -- the route table of the running detour (nil while the detour is the bare beacon of a quick waypoint)
local tLastRoute       -- {metapaths, entry} of the route that was started or advanced last
local tStarting        -- "detour" or "resume" while one of them is being started

local function tNav()
	return SkuSettings:Sub("SkuNav")
end

local function tSay(aText)
	SkuOptions.Voice:OutputStringBTtts(aText, false, true, 0.3, true)
end

local function tSayNoRoute()
	tSay(Sku.deEn("Keine Route gefunden", "No route found", "Aucun itinéraire trouvé"))
end

-- distance, x and y of the player; nil without a position
local function tDistanceTo(aX, aY)
	local px, py = UnitPosition("player")
	if type(px) ~= "number" then return nil end
	return SkuNav:Distance(px, py, aX, aY), px, py
end

-- Is this navigation a detour? With a route its table tells, without one the name of the waypoint.
local function tIsDetour(aMetapaths, aWpName)
	if aMetapaths then return aMetapaths == tDetourRoute end
	for x = 1, 3 do
		if aWpName == L["Quick waypoint"] .. ";" .. x then return true end
	end
	return false
end

-- Runs aFn (which starts a navigation) marked as a detour or as the way back, see the SelectWP hook below.
local function tStartAs(aWhat, aFn)
	tStarting = aWhat
	local tOk, tResult = pcall(aFn)
	tStarting = nil
	if not tOk then error(tResult, 0) end
	return tResult
end

function SkuNav:StartAsDetour(aFn)
	return tStartAs("detour", aFn)
end

function SkuNav:ForgetBeforeDetour()
	tSaved, tDetourRoute = nil, nil
end

-- The route that is being followed. The target lists of the route menu write their own data (without pathWps) into the fields of the
-- running route: then the route is the one that was started or advanced last.
local function tRunningRoute()
	if tNav().metapathFollowing ~= true then return nil end
	local tMetapaths, tRoute = SkuNav:RunningRoute()
	if not tMetapaths and tLastRoute then return tLastRoute.metapaths, tLastRoute.entry end
	return tMetapaths, tRoute
end

-- What runs now, as it has to be remembered; nil when nothing runs or a detour runs already.
local function tCurrent()
	local tSelected = tNav().selectedWaypoint
	local tGatherTarget, tGatherWaits
	if SkuCore.GatherRoute then tGatherTarget, tGatherWaits = SkuCore.GatherRoute:CurrentTarget() end
	-- Without a selected waypoint nothing runs, whatever the route fields say (an ended corpse run leaves them behind). Only a gather
	-- route waits like that while its node is being gathered; it may be active in the background only, so a remembered route goes first.
	if not tSelected or tSelected == "" then return tGatherWaits and not tSaved and {kind = "gather"} or nil end

	local tMetapaths, tRoute = tRunningRoute()
	if tIsDetour(tMetapaths, tSelected) then return nil end
	if not tMetapaths and tNav().metapathFollowing == true then return nil end   -- a route without a way: no target known
	local tWps = tRoute and tRoute.pathWps
	local tName = tWps and tWps[#tWps] or tSelected
	-- a gather route stays active when another navigation runs: it counts only when the way leads to its node
	if tGatherTarget and tName == tGatherTarget then return {kind = "gather", route = tMetapaths} end
	local tWp = SkuNav:GetWaypointData2(tName)
	if not tWp then return nil end
	local rSaved = {kind = "single", route = tMetapaths, name = tName, x = tWp.worldX, y = tWp.worldY}
	if not tMetapaths then return rSaved end

	if tRoute.patrol or (not tRoute.engineRoute and string.find(tName, L["Einheiten;Route;"], 1, true) == 1) then
		-- the patrol of a unit: the way is the point, not its end
		rSaved.kind = "patrol"
		rSaved.points = {}
		for x = tNav().metapathFollowingCurrentWp or 1, #tWps do
			local tPoint = SkuNav:GetWaypointData2(tWps[x])
			if tPoint then rSaved.points[#rSaved.points + 1] = {tPoint.worldX, tPoint.worldY} end
		end
	elseif tRoute.engineRoute then
		rSaved.kind = "engine"
		local tEngineRoute = SkuNav.Engine.lastRoute
		rSaved.name = tEngineRoute and tEngineRoute.name
		rSaved.z = tEngineRoute and tEngineRoute.zs and tEngineRoute.zs[#tEngineRoute.pts]
	else
		rSaved.kind = "sku"
	end
	return rSaved
end

-- Called before a detour starts, while the old navigation still runs.
function SkuNav:RememberBeforeDetour()
	if tNav().routeRecording == true or UnitIsDeadOrGhost("player") then return end
	local tNow = tCurrent()
	if tNow then
		tSaved = tNow
		dprint("detour: remembered", tNow.kind, tostring(tNow.name))
	end
end

-- Every navigation starts and advances through SelectWP. One that is neither the detour nor the remembered route (it runs on while the
-- detour is being computed) nor the way back was started by the player: the remembered one is forgotten. The corpse run does not count.
local tSelectWP = SkuNav.SelectWP
SkuNav.SelectWP = function(self, aWpName, ...)
	if aWpName and aWpName ~= "" then
		local tMetapaths, tRoute = SkuNav:RunningRoute()
		tLastRoute = tMetapaths and {metapaths = tMetapaths, entry = tRoute} or nil
		if tStarting == "detour" then
			tDetourRoute = tMetapaths
		elseif tSaved and not tStarting and not UnitIsDeadOrGhost("player")
			and not tIsDetour(tMetapaths, aWpName) and not (tMetapaths and tMetapaths == tSaved.route) then
			dprint("detour: forgotten, new navigation", aWpName)
			SkuNav:ForgetBeforeDetour()
		end
	end
	return tSelectWP(self, aWpName, ...)
end

-- The running detour ends without "following stopped": the way back was announced already.
local function tEndSilent()
	local tS = tNav()
	tS.metapathFollowing = nil
	tS.metapathFollowingTargetName = nil
	SkuNav:SelectWP("", true)
end

local function tFollowPoints(aPoints, aHeights, aName)
	tEndSilent()
	SkuNav.RouteFollowOnAction({name = aName}, {engineTarget = {points = aPoints, zs = aHeights, name = aName}}, aName or "")
	return tNav().metapathFollowing == true
end

-- aStart returns true when the old navigation runs again. Otherwise it stays remembered.
local function tResumeWith(aStart)
	if tStartAs("resume", aStart) then
		SkuNav:ForgetBeforeDetour()
	else
		tSayNoRoute()
	end
end

-- One way back per kind of navigation. A waypoint that still exists but lies elsewhere now (the quick waypoints are set again and
-- again) is no target any more: then the remembered place counts.
local tResume = {}

local function tMoved(aSaved)
	local tWp = SkuNav:GetWaypointData2(aSaved.name)
	return tWp ~= nil and SkuNav:Distance(tWp.worldX, tWp.worldY, aSaved.x, aSaved.y) > 1
end

function tResume.engine(aSaved)
	local tDistance, px, py = tDistanceTo(aSaved.x, aSaved.y)
	if not tDistance then
		tSayNoRoute()
		return
	end
	if tDistance < BESIDE_YD then
		tResumeWith(function()
			return tFollowPoints({{px, py}, {aSaved.x, aSaved.y}}, aSaved.z and {aSaved.z, aSaved.z}, aSaved.name)
		end)
		return
	end
	local Engine = SkuNav.Engine
	Engine:InBackground(function()
		local pts, why, _, zs = Engine.AnyFloorRoute(aSaved.x, aSaved.y, aSaved.name, aSaved.z)
		return {pts = pts, why = why, zs = zs}
	end, function(aResult)
		if tSaved ~= aSaved then return end   -- forgotten meanwhile
		aResult = aResult or {}
		if not aResult.pts then
			dprint("detour: no way back", tostring(aResult.why))
			tSayNoRoute()
			return
		end
		tResumeWith(function() return tFollowPoints(aResult.pts, aResult.zs, aSaved.name) end)
	end)
end

function tResume.sku(aSaved)
	local tDistance = tDistanceTo(aSaved.x, aSaved.y)
	if tMoved(aSaved) then
		tResume.engine(aSaved)
	elseif tDistance and tDistance < BESIDE_YD and SkuNav:GetWaypointData2(aSaved.name) then
		tResume.single(aSaved)
	elseif tStartAs("resume", function() return SkuNav:StartCloseRouteToWaypoint(aSaved.name) end) then
		tNav().metapathFollowingTargetName = nil
		SkuNav:ClearWaypointsTemporary()   -- the points of the detour
		SkuNav:ForgetBeforeDetour()
		SkuOptions.Voice:OutputStringBTtts(L["Metaroute folgen gestartet"], false, true, 0.2)
		SkuDispatcher:TriggerSkuEvent("SKU_CLOSEROUTE_STARTED")
	else
		tResume.engine(aSaved)
	end
end

function tResume.single(aSaved)
	if tMoved(aSaved) then
		tResume.engine(aSaved)
		return
	end
	tResumeWith(function()
		tEndSilent()
		if not SkuNav:GetWaypointData2(aSaved.name) then
			-- an engine target of the waypoint list: a temporary waypoint, deleted meanwhile
			SkuNav.Engine.pendingWaypoints[aSaved.name] = {x = aSaved.x, y = aSaved.y}
			SkuNav.Engine:EnsureTempWaypoint(aSaved.name)
		end
		SkuNav:SelectWP(aSaved.name, true)
		return tNav().selectedWaypoint == aSaved.name
	end)
end

function tResume.patrol(aSaved)
	local tFirst, tFirstDistance, px, py
	for i, tPoint in ipairs(aSaved.points) do
		local tDistance, x, y = tDistanceTo(tPoint[1], tPoint[2])
		if tDistance and (not tFirstDistance or tDistance < tFirstDistance) then
			tFirst, tFirstDistance, px, py = i, tDistance, x, y
		end
	end
	tResumeWith(function()
		if not tFirst then return false end
		local tPoints = {}
		for i = tFirst, #aSaved.points do tPoints[#tPoints + 1] = aSaved.points[i] end
		if #tPoints == 1 then table.insert(tPoints, 1, {px, py}) end   -- a route has at least two points
		if not tFollowPoints(tPoints) then return false end
		local _, tRoute = SkuNav:RunningRoute()
		tRoute.patrol = true   -- it runs as an engine route now; the next detour has to know better
		return true
	end)
end

function tResume.gather()
	tResumeWith(function()
		SkuCore.GatherRoute:PickNextTarget(false)
		return true
	end)
end

function SkuNav:ResumeBeforeDetour()
	if tNav().routeRecording == true then
		tSay(L["Error"])
		tSay(L["Recording in progress"])
		return
	end
	if tSaved and tSaved.kind == "gather" and not SkuCore.GatherRoute:IsActive() then SkuNav:ForgetBeforeDetour() end
	if not tSaved then
		tSay(Sku.deEn("Keine vorherige Route", "No previous route", "Aucun itinéraire précédent"))
		return
	end
	dprint("detour: back to", tSaved.kind, tostring(tSaved.name))
	tSay(Sku.deEn("Zurück zur vorherigen Route", "Back to the previous route", "Retour à l'itinéraire précédent"))
	tResume[tSaved.kind](tSaved)
end
