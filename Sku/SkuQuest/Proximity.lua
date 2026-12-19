---------------------------------------------------------------------------------------------------------------------------------------
-- SkuQuest Proximity.lua
-- The arithmetic behind "Sortierungsoptionen" in "Aktuelle Quests": how far away is the turn-in or the open objective of a quest, in which
-- order do the quests stand, and what does an entry say. The same for the targets inside a quest ("Annahme", "Ziel", "Abgabe"),
-- at the end of the file. No menu code and no state: it reads SkuDB, SkuNav.Geo and the quest log and
-- returns plain values. The menus are built in SkuQuest/Options.lua.
--
-- Also here, because both need it: which objectives of a quest are still open. The quest target key (SkuQuest/QuestTarget.lua) uses it.
--
-- The idea of the distances comes from ZenqFR's companion addon SkuQuestNearby; the mechanics are built natively (no Questie, no
-- GatherMate2, no second addon).
--
-- Every recorded spot on the continent of the player counts, and the nearest one wins. SkuNav:WorldFromMap is plain arithmetic on
-- Forever, so the whole quest log takes about a millisecond.
--
-- With the distance comes the compass direction to the same spot: 60 and 75 meters say nothing about whether two quests lie on one
-- way. The compass, not the clock: the clock depends on where the player faces and is wrong after the next turn.
--
-- A nil distance always means "cannot be resolved" (gap in the data, other continent), never 0 and never infinite: an invented
-- distance would be worse than none.
---------------------------------------------------------------------------------------------------------------------------------------

local L = Sku.L
-- WoW: Forever has no global GetQuestLogTitle, see Sku/Compat.lua
local GetQuestLogTitle = Sku.Compat.GetQuestLogTitle

SkuQuest = SkuQuest or LibStub("AceAddon-3.0"):NewAddon("SkuQuest", "AceConsole-3.0", "AceEvent-3.0")

SkuQuest.Proximity = SkuQuest.Proximity or {}
local P = SkuQuest.Proximity

---------------------------------------------------------------------------------------------------------------------------------------
-- The player once per build. nil when there can be no correct distances: without a world position (instance, battleground), and in
-- the first seconds after login while SkuDB is still being built (half the data would give wrong distances).
function P:GetPlayerContext()
	for _, tFamily in ipairs({"quests", "creatures", "objects", "items"}) do
		if not Sku:IsDataReady("skudb."..tFamily) then return nil end
	end
	local tX, tY, _, tContinentId = UnitPosition("player")
	if not tX or not tY or not tContinentId then return nil end
	return {
		playerX = tX,
		playerY = tY,
		continentId = tContinentId,
		-- [areaId] = its map, or false for a zone without a comparable position
		uiMapIds = {},
	}
end

-- The map of a zone. false on another continent: its world coordinates belong to another map, a distance would be nonsense.
local function tAreaUiMap(aCtx, aAreaId)
	local tUiMapId = aCtx.uiMapIds[aAreaId]
	if tUiMapId == nil then
		local _, _, tContinentId = SkuNav.Geo:GetAreaData(aAreaId)
		tUiMapId = tContinentId == aCtx.continentId and SkuNav.Geo:GetUiMapIdFromAreaId(aAreaId) or false
		aCtx.uiMapIds[aAreaId] = tUiMapId
	end
	return tUiMapId
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Distance (whole meters) and compass direction ("" when there is none) to the nearest spot of a collection of spawn tables
-- ({[areaId] = {{x, y}, ...}}), or nil.
local function tNearestSpot(aCtx, aSpawnTables)
	local tBestSq, tBestX, tBestY
	for i = 1, #aSpawnTables do
		for tAreaId, tSpots in pairs(aSpawnTables[i]) do
			local tUiMapId = tAreaUiMap(aCtx, tAreaId)
			if tUiMapId then
				for x = 1, #tSpots do
					local tMapX, tMapY = tSpots[x][1], tSpots[x][2]
					if tMapX and tMapY and tMapX ~= -1 and tMapY ~= -1 then
						local tX, tY = SkuNav:WorldFromMap(tUiMapId, tMapX / 100, tMapY / 100)
						if tX then
							local tSq = (tX - aCtx.playerX) ^ 2 + (tY - aCtx.playerY) ^ 2
							if not tBestSq or tSq < tBestSq then tBestSq, tBestX, tBestY = tSq, tX, tY end
						end
					end
				end
			end
		end
	end
	if not tBestSq then return nil end
	return math.floor(math.sqrt(tBestSq) + 0.5), SkuNav.Geo:GetDirectionToAsString(tBestX, tBestY)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Appends the IDs of a list to another one; the entries are plain IDs or {ID, text} pairs.
local function tAppendIds(aList, aSource)
	if type(aSource) ~= "table" then return end
	for _, v in pairs(aSource) do
		local tId = type(v) == "table" and v[1] or v
		if type(tId) == "number" then aList[#aList + 1] = tId end
	end
end

local function tHasEntries(aList)
	return type(aList) == "table" and next(aList) ~= nil
end

local function tAddSpawnTables(aTables, aIds, aData, aSpawnKey)
	for i = 1, #aIds do
		local tSpawns = aData[aIds[i]] and aData[aIds[i]][aSpawnKey]
		if type(tSpawns) == "table" then aTables[#aTables + 1] = tSpawns end
	end
end

local function tSpawnTablesFor(aNpcIds, aObjectIds)
	local tTables = {}
	tAddSpawnTables(tTables, aNpcIds, SkuDB.NpcData.Data, SkuDB.NpcData.Keys["spawns"])
	tAddSpawnTables(tTables, aObjectIds, SkuDB.objectDataTBC, SkuDB.objectKeys["spawns"])
	return tTables
end

-- A field of a quest in SkuDB, nil also for a quest SkuDB does not know.
local function tQuestField(aQuestId, aKey)
	local tData = SkuDB.questDataTBC[aQuestId]
	return tData and tData[SkuDB.questKeys[aKey]]
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Sources of a needed item, the same way SkuQuest/Core takes for the waypoints: creatures and objects that drop it, and creatures
-- that drop an item it comes out of (one level deep).
local function tCollectItemSources(aItemId, aNpcIds, aObjectIds)
	local tItemData = SkuDB.itemDataTBC[aItemId]
	if not tItemData then return end
	tAppendIds(aNpcIds, tItemData[SkuDB.itemKeys["npcDrops"]])
	tAppendIds(aObjectIds, tItemData[SkuDB.itemKeys["objectDrops"]])
	for _, tSubItemId in ipairs(tItemData[SkuDB.itemKeys["itemDrops"]] or {}) do
		local tSubData = SkuDB.itemDataTBC[tSubItemId]
		tAppendIds(aNpcIds, tSubData and tSubData[SkuDB.itemKeys["npcDrops"]])
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- The progress lines of the game: {{kind, text, isFinished}, ...}
local function tReadProgress(aLogIndex)
	local tLines = {}
	for j = 1, GetNumQuestLeaderBoards(aLogIndex) or 0 do
		local tText, tKind, tFinished = GetQuestLogLeaderBoard(j, aLogIndex)
		if tKind then
			tLines[#tLines + 1] = {kind = tKind, text = tText, isFinished = tFinished and true or false}
		end
	end
	return tLines
end

-- Only the letters and digits of a text, without the counter, case and accents: "Nachtsäbler-Fangzahn: 3/3" and
-- "Nachtsäblerfangzahn" become the same, "XT:4" and "XT:9" stay different. Read at call time: SkuOptions loads after this file.
local function tPlain(aText)
	local tText = string.gsub(aText or "", "%d+%s*/%s*%d+", "")
	return (string.gsub(string.lower(SkuOptions.FoldAccents(tText)), "[^a-z0-9]", ""))
end

-- What the game writes behind the name of a creature: "Gnoll der Moosfelle getötet: 3/15"
local KILLED_WORDS = {"", "getotet", "slain", "killed", "tue", "tues", "vaincu", "vaincus"}

local function tLineNames(aLine, aName)
	if aName == "" then return false end
	for _, tWord in ipairs(KILLED_WORDS) do
		if aLine == aName..tWord then return true end
	end
	return false
end

local function tName(aTable, aId)
	local tEntry = aTable and ((aTable[Sku.Loc] and aTable[Sku.Loc][aId]) or (aTable["enUS"] and aTable["enUS"][aId]))
	if type(tEntry) == "table" then tEntry = tEntry[1] end
	return type(tEntry) == "string" and tEntry or nil
end

-- aNameId: whose name the progress line carries
local function tAddObjective(aObjectives, aKind, aNames, aIds, aNameId, aText)
	local tObjective = {kind = aKind, ids = aIds, names = {}}
	tObjective.names[tPlain(tName(aNames, aNameId))] = true
	if type(aText) == "string" then tObjective.names[tPlain(aText)] = true end
	aObjectives[#aObjectives + 1] = tObjective
end

-- aSource: a list of IDs or {ID, text}
local function tAddList(aObjectives, aSource, aKind, aNames)
	for _, v in pairs(aSource or {}) do
		local tId, tText = v, nil
		if type(v) == "table" then tId, tText = v[1], v[2] end
		if type(tId) == "number" then tAddObjective(aObjectives, aKind, aNames, {tId}, tId, tText) end
	end
end

-- The objectives of a quest in SkuDB as {{kind, ids, names}, ...}. A shared counter ("8 of these three kinds") is one objective.
local function tReadObjectives(aQuestId)
	local tObjectives = {}
	local tLists = tQuestField(aQuestId, "objectives") or {}
	tAddList(tObjectives, tLists[1], "monster", SkuDB.NpcData.Names)
	tAddList(tObjectives, tLists[2], "object", SkuDB.objectLookup)
	tAddList(tObjectives, tLists[3], "item", SkuDB.itemLookup)
	local tCredit = tLists[5]
	if tHasEntries(tCredit) then
		-- two layouts: {{ids}, base, text} or a list of these; the data pack for Forever has another number behind it, not a creature
		local tFirst = tCredit[1]
		local tGroups = type(tFirst) == "table" and type(tFirst[1]) == "number" and {tCredit} or tCredit
		for _, tGroup in pairs(tGroups) do
			local tIds = {}
			tAppendIds(tIds, tGroup[1])
			tAppendIds(tIds, {tGroup[2]})
			-- the line carries the base creature or the text: the name of any other member proves nothing about the counter
			if #tIds > 0 then tAddObjective(tObjectives, "monster", SkuDB.NpcData.Names, tIds, tGroup[2], tGroup[3]) end
		end
	end
	return tObjectives
end

-- Marks the objectives of one kind that are done for certain (isDone). The order of SkuDB's objectives and of the progress lines is
-- tied nowhere, so they are matched by name; if exactly one objective and one line are left over, they belong together. Whatever
-- stays uncertain counts as open: a creature that is still needed must never drop out.
local function tMarkDone(aObjectives, aLines)
	local tFinished = 0
	for _, tLine in ipairs(aLines) do
		if tLine.isFinished then tFinished = tFinished + 1 end
	end
	if tFinished == 0 then return end
	-- fewer lines than objectives: the game names some of them under another kind, these lines say nothing about those
	if tFinished == #aLines and #aLines >= #aObjectives then
		for _, tObjective in ipairs(aObjectives) do tObjective.isDone = true end
		return
	end
	local tLeftObjectives, tLeftLines, tUsed = {}, {}, {}
	local function tMatch(aObjective)
		local tIsShared = #aObjective.ids > 1
		local tFound, tAllFinished = false, true
		for tIndex, tLine in ipairs(aLines) do
			for tObjectiveName in pairs(aObjective.names) do
				if tLineNames(tPlain(tLine.text), tObjectiveName) then
					-- a line that already names a single creature proves nothing about a shared counter of the same name
					if not tLine.isFinished or (tIsShared and tUsed[tIndex]) then tAllFinished = false end
					tFound, tUsed[tIndex] = true, true
					break
				end
			end
		end
		if tFound then
			aObjective.isDone = tAllFinished
		else
			tLeftObjectives[#tLeftObjectives + 1] = aObjective
		end
	end
	for _, tObjective in ipairs(aObjectives) do
		if #tObjective.ids == 1 then tMatch(tObjective) end
	end
	for _, tObjective in ipairs(aObjectives) do
		if #tObjective.ids > 1 then tMatch(tObjective) end
	end
	for tIndex, tLine in ipairs(aLines) do
		if not tUsed[tIndex] then tLeftLines[#tLeftLines + 1] = tLine end
	end
	if #tLeftObjectives == 1 and #tLeftLines == 1 then
		tLeftObjectives[1].isDone = tLeftLines[1].isFinished
	end
end

local function tObjectivesWithState(aQuestId, aLines)
	local tObjectives = tReadObjectives(aQuestId)
	local tByKind = {}
	for _, tObjective in ipairs(tObjectives) do
		tByKind[tObjective.kind] = tByKind[tObjective.kind] or {}
		table.insert(tByKind[tObjective.kind], tObjective)
	end
	for tKind, tOfKind in pairs(tByKind) do
		local tLines = {}
		for _, tLine in ipairs(aLines) do
			if tLine.kind == tKind then tLines[#tLines + 1] = tLine end
		end
		tMarkDone(tOfKind, tLines)
	end
	return tObjectives, tByKind
end

-- The creatures and objects of an objective; for an item those it comes from.
local function tCollectSources(aObjective, aNpcIds, aObjectIds)
	if aObjective.kind == "monster" then
		tAppendIds(aNpcIds, aObjective.ids)
	elseif aObjective.kind == "object" then
		tAppendIds(aObjectIds, aObjective.ids)
	else
		for _, tItemId in ipairs(aObjective.ids) do
			tCollectItemSources(tItemId, aNpcIds, aObjectIds)
		end
	end
end

-- The creatures (IDs) a quest still needs, to kill or for what they drop: those of every objective that is not done for certain.
function P:GetOpenCreatures(aQuestId, aLogIndex)
	local tNpcIds = {}
	for _, tObjective in ipairs((tObjectivesWithState(aQuestId, tReadProgress(aLogIndex)))) do
		if not tObjective.isDone then tCollectSources(tObjective, tNpcIds, {}) end
	end
	return tNpcIds
end

-- Changes whenever an objective of the quest gets done or the game delivers its text late, not with every step of progress.
function P:GetProgressKey(aLogIndex)
	local tKey = ""
	for _, tLine in ipairs(tReadProgress(aLogIndex)) do
		tKey = tKey..tPlain(tLine.text)..(tLine.isFinished and "1" or "0")
	end
	return tKey
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Which kinds of objectives count for the distance: {monster = bool, object = bool, item = bool, trigger = bool}.
-- A kind the quest has a list for counts while one of its lines is open. An open line of any other kind ("event", "log", or "object"
-- in a quest without an object list) means the trigger spot. Without a trigger spot it can only mean a list the game does not name.
-- If the game names nothing open, everything counts. One rare case stays wrong: the trigger spot is done and SkuDB lacks the list of
-- another open objective, then the trigger spot still counts.
-- Second value: the game names an open objective at all.
local function tCountingKinds(aLines, aHasList, aHasTriggerSpots)
	local tOpen = {} -- [kind] = true/false for the kinds with a list, nil = the game does not name it
	local tOtherOpen, tAnyOpen = false, false
	for _, tLine in ipairs(aLines) do
		tAnyOpen = tAnyOpen or not tLine.isFinished
		if aHasList[tLine.kind] then
			tOpen[tLine.kind] = tOpen[tLine.kind] or not tLine.isFinished
		elseif not tLine.isFinished then
			tOtherOpen = true
		end
	end
	local tKinds = {trigger = tOtherOpen or not tAnyOpen}
	for tKind in pairs(aHasList) do
		tKinds[tKind] = tOpen[tKind] or not tAnyOpen or (tOtherOpen and not aHasTriggerSpots and tOpen[tKind] == nil)
	end
	return tKinds, tAnyOpen
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Distance and direction to where a quest is handed in (creatures and objects), or nil.
function P:GetTurnInDistance(aCtx, aQuestId)
	local tFinishedBy = tQuestField(aQuestId, "finishedBy") or {}
	local tNpcIds, tObjectIds = {}, {}
	tAppendIds(tNpcIds, tFinishedBy[1])
	tAppendIds(tObjectIds, tFinishedBy[2])
	return tNearestSpot(aCtx, tSpawnTablesFor(tNpcIds, tObjectIds))
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Distance and direction to the nearest open objective, or nil.
function P:GetObjectiveDistance(aCtx, aQuestId, aLogIndex)
	local tTriggerEnd = tQuestField(aQuestId, "triggerEnd")
	local tTriggerSpots = tTriggerEnd and tTriggerEnd[2]
	local tLines = tReadProgress(aLogIndex)
	local tObjectives, tByKind = tObjectivesWithState(aQuestId, tLines)
	local tKinds, tAnyOpen = tCountingKinds(tLines, tByKind, tTriggerSpots ~= nil)

	local tNpcIds, tObjectIds = {}, {}
	for _, tObjective in ipairs(tObjectives) do
		if tKinds[tObjective.kind] and not (tAnyOpen and tObjective.isDone) then
			tCollectSources(tObjective, tNpcIds, tObjectIds)
		end
	end

	local tTables = tSpawnTablesFor(tNpcIds, tObjectIds)
	if tKinds.trigger and tTriggerSpots then
		-- an exploration objective: a fixed spot, stored in the layout of a spawn table
		tTables[#tTables + 1] = tTriggerSpots
	end
	return tNearestSpot(aCtx, tTables)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- A quest without an objective in SkuDB only sends the player to somebody: its turn-in is what is to be done. The progress lines of
-- the game do not tell this: on Forever many "bring this to ..." quests have one, and they can arrive late after login.
local function tHasObjectives(aQuestId)
	if tQuestField(aQuestId, "triggerEnd") then return true end
	for _, tList in pairs(tQuestField(aQuestId, "objectives") or {}) do
		if tHasEntries(tList) then return true end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------------------------
-- The distance that counts for a quest in a sort mode other than alphabetical. aIsComplete: 1 = complete, -1 = failed, nil = open.
-- Returns: distance or nil, direction, true when it leads to the turn-in although the entry of an open quest suggests an objective.
function P:GetSortDistance(aCtx, aQuestId, aLogIndex, aIsComplete, aMode)
	if aIsComplete == -1 then return nil end
	if aIsComplete == 1 or aMode == "turnin" then
		return self:GetTurnInDistance(aCtx, aQuestId)
	end
	if tHasObjectives(aQuestId) then
		return self:GetObjectiveDistance(aCtx, aQuestId, aLogIndex)
	end
	local tDistance, tDirection = self:GetTurnInDistance(aCtx, aQuestId)
	return tDistance, tDirection, true
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Which block of the list a quest belongs to; failed quests always come last.
local function tSortGroup(aIsComplete, aMode)
	if aMode == "alphabetical" then return 1 end
	if aIsComplete == -1 then return 3 end
	if aMode == "turnin" then return aIsComplete == 1 and 1 or 2 end
	if aMode == "objective" then return aIsComplete == 1 and 2 or 1 end
	return 1
end

-- Sorts the rows of the quest log in place: block, then distance (unknown last), then name, then place in the quest log.
-- Row: {isComplete, distance, sortName, logIndex}.
function P:SortRows(aRows, aMode)
	table.sort(aRows, function(a, b)
		local tGroupA, tGroupB = tSortGroup(a.isComplete, aMode), tSortGroup(b.isComplete, aMode)
		if tGroupA ~= tGroupB then return tGroupA < tGroupB end
		if a.distance ~= b.distance then
			if not a.distance then return false end
			if not b.distance then return true end
			return a.distance < b.distance
		end
		if a.sortName ~= b.sortName then return a.sortName < b.sortName end
		return a.logIndex < b.logIndex
	end)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- What follows the quest name in an entry: ";120 Meter;nord", ";Questabgabe;200 Meter;west", ";Entfernung unbekannt" or nothing.
-- The direction is there from one meter on, on purpose independent of showGlobalDirectionInWaypointLists.
-- aHasContext: distances were computed (never in alphabetical order). Without a position no quest has one, and saying so on every entry
-- helps nobody.
function P:GetDistanceText(aRow, aHasContext)
	if aRow.isComplete == -1 or not aHasContext then return "" end
	if not aRow.distance then return ";"..L["Entfernung unbekannt"] end
	local tHasDirection = aRow.distance > 0 and (aRow.direction or "") ~= ""
	return (aRow.isTurnIn and ";"..L["Questabgabe"] or "")..";"..aRow.distance..L[";Meter"]..(tHasDirection and ";"..aRow.direction or "")
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Distance and direction to the nearest spot of one target, or nil. aSpots: a list of spawn tables, or {worldX, worldY} for a waypoint.
function P:GetNearestSpot(aCtx, aSpots)
	if aSpots.worldX then
		local tDistance = math.sqrt((aSpots.worldX - aCtx.playerX) ^ 2 + (aSpots.worldY - aCtx.playerY) ^ 2)
		return math.floor(tDistance + 0.5), SkuNav.Geo:GetDirectionToAsString(aSpots.worldX, aSpots.worldY)
	end
	return tNearestSpot(aCtx, aSpots)
end

-- the objective kinds of the game for the group types of SkuQuest:GetQuestTargetGroups
local KIND_BY_GROUP_TYPE = {creature = "monster", object = "object", item = "item"}

-- Parts the groups of SkuQuest:GetQuestTargetGroups into those with open and those with done targets. Done is only what is done for
-- certain, see tMarkDone; an ID that also belongs to an open objective is open. aLogIndex nil: nothing is done.
function P:SplitTargetGroups(aGroups, aQuestId, aLogIndex)
	if not aLogIndex then return aGroups, {} end
	local _, _, _, _, _, tIsComplete = GetQuestLogTitle(aLogIndex)
	if tIsComplete == 1 then return {}, aGroups end

	local tLines = tReadProgress(aLogIndex)
	-- [kind][id] = true only if every objective with this ID is done
	local tDoneIds = {monster = {}, object = {}, item = {}}
	for _, tObjective in ipairs((tObjectivesWithState(aQuestId, tLines))) do
		local tIds = tDoneIds[tObjective.kind]
		for _, tId in ipairs(tObjective.ids) do
			tIds[tId] = tIds[tId] ~= false and tObjective.isDone or false
		end
	end
	-- the trigger spot has no name to match: it is done when the game has "event" lines (nil: none) and all of them are finished
	local tIsEventDone
	for _, tLine in ipairs(tLines) do
		if tLine.kind == "event" then tIsEventDone = tIsEventDone ~= false and tLine.isFinished end
	end

	local tOpenGroups, tDoneGroups = {}, {}
	for _, tGroup in ipairs(aGroups) do
		local tKind = KIND_BY_GROUP_TYPE[tGroup.type]
		local tOpen, tDone = {}, {}
		for _, tTarget in ipairs(tGroup.targets) do
			local tIsDone = tIsEventDone
			if tKind then tIsDone = tDoneIds[tKind][tTarget] end
			table.insert(tIsDone and tDone or tOpen, tTarget)
		end
		tOpenGroups[#tOpenGroups + 1] = {targets = tOpen, type = tGroup.type}
		tDoneGroups[#tDoneGroups + 1] = {targets = tDone, type = tGroup.type}
	end
	return tOpenGroups, tDoneGroups
end

-- Sorts the targets of a quest in place: open before done, then by distance, then unknown distance, then other continent, then by name.
-- Row: {name, isDone, isOtherContinent, distance, direction}. Without a position the last three are missing: the names decide.
function P:SortTargets(aRows)
	for _, tRow in ipairs(aRows) do
		tRow.sortName = string.lower(SkuOptions.FoldAccents(tRow.name))
		tRow.sortGroup = (tRow.isDone and 10 or 0) + (tRow.isOtherContinent and 3 or tRow.distance and 1 or 2)
	end
	table.sort(aRows, function(a, b)
		if a.sortGroup ~= b.sortGroup then return a.sortGroup < b.sortGroup end
		if a.distance ~= b.distance then return (a.distance or 0) < (b.distance or 0) end
		if a.sortName ~= b.sortName then return a.sortName < b.sortName end
		return a.name < b.name
	end)
end

-- What the entry of a target says: "(Fertig) Gnoll;120 Meter;nord", "Gnoll;Anderer Kontinent", "Gnoll;Entfernung unbekannt" or the name.
function P:GetTargetText(aRow, aHasContext)
	local tText = (aRow.isDone and L["(Fertig) "] or "")..aRow.name
	if aRow.isOtherContinent then return tText..";"..L["Anderer Kontinent"] end
	return tText..self:GetDistanceText(aRow, aHasContext)
end
