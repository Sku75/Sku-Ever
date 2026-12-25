---------------------------------------------------------------------------------------------------------------------------------------
-- Collections window (CollectionsJournal) on WoW Forever.
-- Forever has Blizzard's collections window (Blizzard_Collections, variant "Camelot") with five tabs: Mounts, Pets, Toy box,
-- Heirlooms and Wardrobe (Camelot/Blizzard_CollectionsTabs.xml). The keys TOGGLECOLLECTIONS, ...MOUNTJOURNAL, ...PETJOURNAL,
-- ...TOYBOX and ...WARDROBE open it, /skusammlung opens it from Sku. Like the professions window the menu is built from the
-- API, not from Blizzard's widgets (the lists there are scroll boxes with recycled buttons):
--   Mounts       C_MountJournal   list (display order), summon / dismiss, favorite, put on the cursor, filters
--   Pets         C_PetJournal     list, summon / dismiss, favorite, put on the cursor, filters
--   Toy box      C_ToyBox         list, use, favorite, put on the cursor, filters
--   Heirlooms    C_Heirloom       list, create (into the bags), upgrade, filters
--   Wardrobe     C_TransmogCollection   the categories with the number of collected appearances (read only)
-- Choices that follow Blizzard's own window: the filters are the ones of the journals (collected / not collected, and for the
-- heirlooms the class), the list order is the journals' display order, the Camelot constants are respected (no "summon random
-- pet": BLIZZARD_COLLECTIONS_PETS_SHOW_SUMMON_RANDOM is false there).
-- Using a toy is a protected action: Blizzard's toy button is a secure button of type "toy". So every toy gets a named secure
-- proxy button and the menu's Enter key is bound straight to it (directClickButton), as in trainerForever.lua.
-- Every function used is looked up before it is called. What is missing is said in the menu and written to the debug log, and
-- "/skusammlung diag" writes a table of all functions (present or not) to SkuOptionsDB.collectionsProbe.
-- Hooked up in SkuCore/Core.lua (interactFramesListManual, interactFramesList, friendlyFrameNames).
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local tr = Sku.deEn
local FRAME_NAME = "CollectionsJournal"

---------------------------------------------------------------------------------------------------------------------------------------
-- helpers

local function tSay(aText)
	SkuOptions.Voice:OutputStringBTtts(aText, true, true, 0.1, nil, nil, nil, 1)
end

-- a text from the game: not secret, no escape codes
local function tClean(aText)
	if type(aText) ~= "string" then return "" end
	if Sku.IsSecret and Sku.IsSecret(aText) then return "" end
	return SkuUtil:Unescape(aText) or ""
end

-- Blizzard's own (localized) word where the client has it, else ours
local function tWord(aGlobalName, aDe, aEn, aFr)
	local tValue = _G[aGlobalName]
	if type(tValue) == "string" and tValue ~= "" then return tValue end
	return tr(aDe, aEn, aFr)
end

local function tJoin(aParts, aSeparator)
	local tOut = {}
	for _, tPart in ipairs(aParts) do
		if tPart ~= nil and tPart ~= "" then tOut[#tOut + 1] = tPart end
	end
	return table.concat(tOut, aSeparator or ", ")
end

-- Entry in a list; a second label on the same level gets a number (otherwise one overwrites the other).
local function tAdd(aList, aLabel, aEntry, aIndex)
	local tLabel, tN = aLabel, 1
	while aList[tLabel] ~= nil do
		tN = tN + 1
		tLabel = aLabel .. " #" .. tN
	end
	aEntry.textFirstLine = tLabel
	aEntry.frameName = FRAME_NAME
	aEntry.RoC = "Child"
	aEntry.type = aEntry.type or "Button"
	aEntry.childs = aEntry.childs or {}
	aEntry.textFull = aEntry.textFull or ""
	table.insert(aList, aIndex or (#aList + 1), tLabel)
	aList[tLabel] = aEntry
	return aEntry
end

local function tText(aList, aText)
	return tAdd(aList, aText, { type = "Text", noMenuNumbers = true })
end

-- A click entry: Enter runs aFunc, the cursor stays on it across the quiet refresh that follows (pinned by aIdentity).
local function tClickEntry(aList, aLabel, aFunc, aIdentity, aFull)
	return tAdd(aList, aLabel, {
		type = "Button", obj = nil, func = aFunc, click = true, quietClick = true,
		skuIdentity = aIdentity, textFull = aFull or "",
	})
end

-- An action inside a submenu: Enter runs it, then the quiet refresh (the state words in the labels follow).
local function tActionEntry(aList, aLabel, aFunc, aIdentity)
	local tEntry = tClickEntry(aList, aLabel, aFunc, aIdentity)
	tEntry.noMenuNumbers = true
	return tEntry
end

local function tRefresh()
	if SkuCore.RefreshWindowMenuQuietly then SkuCore:RefreshWindowMenuQuietly() end
end

-- A function of the game, or nil. Everything the menu calls goes through this: what Forever does not have is said, not thrown.
local function tFn(aTableName, aName)
	local tTable = _G[aTableName]
	if type(tTable) == "table" and type(tTable[aName]) == "function" then return tTable[aName] end
	return nil
end

-- The tooltip text of a journal entry (mount, pet, toy, heirloom) as Blizzard's tooltip has it: its lines without the name line.
-- aGetter is the name of the C_TooltipInfo function; Forever's scanning tooltip has no SetHyperlink, the tooltip data gives the text.
local function tTooltipFull(aGetter, aID)
	local tGet = tFn("C_TooltipInfo", aGetter)
	if not (tGet and SkuCore.TooltipDataLines and aID) then return "" end
	local tLines = SkuCore:TooltipDataLines(tGet(aID))
	if not tLines then return "" end
	local tOut = {}
	for i = 2, #tLines do tOut[#tOut + 1] = tClean(tLines[i]) end
	return tJoin(tOut, "\r\n")
end

-- the names of the functions missing from aTableName (list of names)
local function tMissing(aTableName, aNames)
	local tList = {}
	for _, tName in ipairs(aNames) do
		if not tFn(aTableName, tName) then tList[#tList + 1] = aTableName .. "." .. tName end
	end
	return tList
end

-- Events fired by the menu's own reads (the toy refilter) are not changes to rebuild for.
local gIgnoreEventsUntil, gLastRefilter = 0, -100

local gReportedMissing = {}
local function tReportMissing(aTabKey, aMissing)
	if gReportedMissing[aTabKey] then return end
	gReportedMissing[aTabKey] = true
	dprint("collections", aTabKey, "missing:", table.concat(aMissing, ", "))
end

local function tNotAvailable(aList, aTabName)
	tText(aList, tr(aTabName .. " ist in diesem Spiel nicht verfügbar",
		aTabName .. " is not available in this game", aTabName .. " n'est pas disponible dans ce jeu"))
end

local function tSwitch(aList, aLabel, aGet, aSet, aIdentity)
	return tAdd(aList, aLabel, {
		type = "Button", obj = nil, skuIdentity = aIdentity, noMenuNumbers = true,
		toggle = {
			label = aLabel,
			get = aGet,
			set = function(_, aValue) aSet(aValue) end,
			onChange = function() SkuCore:CheckFrames(nil, nil, true) end,
		},
	})
end

-- "x of y"
local function tOf(aHave, aTotal)
	return string.format(tr("%d von %d gesammelt", "%d of %d collected", "%d sur %d collectés"), aHave or 0, aTotal or 0)
end

local COLLECTED = tWord("COLLECTED", "Gesammelt", "Collected", "Collectés")
local NOT_COLLECTED = tWord("NOT_COLLECTED", "Nicht gesammelt", "Not collected", "Non collectés")
local FAVORITE = tr("Favorit", "favorite", "favori")
local ACTIVE = tr("aktiv", "active", "actif")
local NOT_USABLE = tr("nicht verwendbar", "not usable", "inutilisable")
local NOT_OWNED = tr("nicht gesammelt", "not collected", "non collecté")
local IN_COMBAT = tr("im Kampf nicht möglich", "not possible in combat", "impossible en combat")
local TO_CURSOR = tr("Auf den Cursor nehmen, zum Ablegen auf der Aktionsleiste",
	"Pick up onto the cursor, to place on an action bar", "Prendre au curseur, pour le placer sur une barre d'action")

---------------------------------------------------------------------------------------------------------------------------------------
-- Mounts

local MOUNT_FUNCS = { "GetNumDisplayedMounts", "GetDisplayedMountInfo", "GetMountInfoByID", "SummonByID", "Dismiss" }

local function tMountDisplayIndex(aMountID)
	local tCount = C_MountJournal.GetNumDisplayedMounts() or 0
	local tGetID = tFn("C_MountJournal", "GetDisplayedMountID")
	for i = 1, tCount do
		local tID = tGetID and tGetID(i) or select(12, C_MountJournal.GetDisplayedMountInfo(i))
		if tID == aMountID then return i end
	end
	return nil
end

-- name, state words and full text of one mount (from its id, so it stays right when the filters change the display order)
local function tMountTexts(aMountID)
	local tName, tSpellID, _, tActive, tUsable, _, tFavorite, _, _, _, tCollected = C_MountJournal.GetMountInfoByID(aMountID)
	if not tName then return nil end
	local tFanfare = tFn("C_MountJournal", "NeedsFanfare")
	local tNew = tCollected and tFanfare and tFanfare(aMountID) or false
	local tParts = { tClean(tName) }
	if tActive then tParts[#tParts + 1] = ACTIVE end
	if tFavorite then tParts[#tParts + 1] = FAVORITE end
	if tNew then tParts[#tParts + 1] = tr("neu, noch nicht ausgepackt", "new, not unwrapped yet", "nouveau, pas encore déballé") end
	if not tCollected then
		tParts[#tParts + 1] = NOT_OWNED
	elseif not tUsable and not tNew then
		tParts[#tParts + 1] = NOT_USABLE
	end
	local tFull = {}
	local tExtra = tFn("C_MountJournal", "GetMountInfoExtraByID")
	if tExtra then
		local _, tDescription, tSource = tExtra(aMountID)
		tFull[#tFull + 1] = tClean(tSource)
		tFull[#tFull + 1] = tClean(tDescription)
	end
	if tJoin(tFull, "") == "" then
		-- the journal has no text for it: the tooltip of the mount's spell has it
		tFull[#tFull + 1] = tTooltipFull("GetMountBySpellID", tSpellID)
	end
	if tCollected and not tUsable then
		local tUsability = tFn("C_MountJournal", "GetMountUsabilityByID")
		if tUsability then
			local _, tError = tUsability(aMountID, true)
			tFull[#tFull + 1] = tClean(tError)
		end
	end
	return table.concat(tParts, ", "), tJoin(tFull, "\r\n"), tCollected, tActive
end

local function tUseMount(aMountID)
	local tName, _, _, tActive, tUsable, _, _, _, _, _, tCollected = C_MountJournal.GetMountInfoByID(aMountID)
	if not tName then return end
	if not tCollected then tSay(tClean(tName) .. ", " .. NOT_OWNED) return end
	local tFanfare = tFn("C_MountJournal", "NeedsFanfare")
	if tFanfare and tFanfare(aMountID) then
		-- new: Blizzard plays the unwrap animation and then clears the flag; the animation is not needed for that
		local tClear = tFn("C_MountJournal", "ClearFanfare")
		if tClear then
			tClear(aMountID)
			tSay(tFanfare(aMountID) and tr("konnte nicht ausgepackt werden", "could not be unwrapped", "n'a pas pu être déballé")
				or tr("ausgepackt", "unwrapped", "déballé"))
		end
		return
	end
	if tActive then
		C_MountJournal.Dismiss()
		return
	end
	if not tUsable then
		local tUsability = tFn("C_MountJournal", "GetMountUsabilityByID")
		local tError
		if tUsability then _, tError = tUsability(aMountID, true) end
		tSay(tJoin({ tClean(tName), NOT_USABLE, tClean(tError) }))
		return
	end
	C_MountJournal.SummonByID(aMountID)
end

local function tMountEntry(aList, aMountID)
	local tName, tFull, tIsCollected = tMountTexts(aMountID)
	if not tName then return end
	-- an entry with a submenu (right arrow) keeps its label from the build; the rebuild after every action and after
	-- the mount state changes (tOnCollectionChanged) brings it up to date
	local tEntry = tClickEntry(aList, tName, function() tUseMount(aMountID) end, "mount:" .. aMountID, tFull)
	if not tIsCollected then
		-- nothing to set for a mount not collected: a leaf, read live
		tEntry.liveName = function()
			local tLabel, tNowFull = tMountTexts(aMountID)
			return tLabel, tNowFull
		end
		return
	end
	local tSub = tEntry.childs
	tActionEntry(tSub, tr("Rufen oder Entlassen", "Summon or dismiss", "Invoquer ou renvoyer"), function() tUseMount(aMountID) end, "mount:use:" .. aMountID)
	local tSetFavorite = tFn("C_MountJournal", "SetIsFavorite")
	if tSetFavorite and tFn("C_MountJournal", "GetIsFavorite") then
		tActionEntry(tSub, tr("Favorit umschalten", "Toggle favorite", "Basculer favori"), function()
			local tIndex = tMountDisplayIndex(aMountID)
			if not tIndex then return end
			local tWas, tCan = C_MountJournal.GetIsFavorite(tIndex)
			if tCan == false then tSay(tr("kann nicht zum Favoriten gemacht werden", "cannot be made a favorite", "ne peut pas devenir favori")) return end
			tSetFavorite(tIndex, not tWas)
			local tNow = C_MountJournal.GetIsFavorite(tIndex)
			if tNow == tWas then
				tSay(tr("Favorit konnte nicht geändert werden", "favorite could not be changed", "le favori n'a pas pu être changé"))
			else
				tSay(tNow and FAVORITE or tr("kein Favorit mehr", "no longer a favorite", "n'est plus favori"))
			end
		end, "mount:fav:" .. aMountID)
	end
	local tPickup = tFn("C_MountJournal", "Pickup")
	if tPickup then
		tActionEntry(tSub, TO_CURSOR, function()
			local tIndex = tMountDisplayIndex(aMountID)
			if tIndex then tPickup(tIndex) end
			tSay(GetCursorInfo() and tr("auf dem Cursor", "on the cursor", "sur le curseur")
				or tr("konnte nicht aufgenommen werden", "could not be picked up", "n'a pas pu être pris"))
		end, "mount:pick:" .. aMountID)
	end
end

local function tBuildMounts(aList)
	local tMissingList = tMissing("C_MountJournal", MOUNT_FUNCS)
	if #tMissingList > 0 then tReportMissing("mounts", tMissingList) tNotAvailable(aList, tWord("MOUNTS", "Reittiere", "Mounts", "Montures")) return end

	local tGetFilter, tSetFilter = tFn("C_MountJournal", "GetCollectedFilterSetting"), tFn("C_MountJournal", "SetCollectedFilterSetting")
	if tGetFilter and tSetFilter and LE_MOUNT_JOURNAL_FILTER_COLLECTED then
		tSwitch(aList, COLLECTED, function() return tGetFilter(LE_MOUNT_JOURNAL_FILTER_COLLECTED) end,
			function(aValue) tSetFilter(LE_MOUNT_JOURNAL_FILTER_COLLECTED, aValue) end, "mountfilter:collected")
		tSwitch(aList, NOT_COLLECTED, function() return tGetFilter(LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED) end,
			function(aValue) tSetFilter(LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED, aValue) end, "mountfilter:notcollected")
	end

	local tCount = C_MountJournal.GetNumDisplayedMounts() or 0
	if tCount == 0 then
		tText(aList, tr("keine Reittiere in dieser Ansicht", "no mounts in this view", "aucune monture dans cette vue"))
		return
	end
	for i = 1, tCount do
		local tID = select(12, C_MountJournal.GetDisplayedMountInfo(i))
		if tID then tMountEntry(aList, tID) end
	end
end

local function tMountsHeadline()
	local tIDs = tFn("C_MountJournal", "GetMountIDs")
	if not tIDs or not tFn("C_MountJournal", "GetMountInfoByID") then return nil end
	local tHave, tTotal = 0, 0
	for _, tID in ipairs(tIDs() or {}) do
		local _, _, _, _, _, _, _, _, _, tHide, tCollected = C_MountJournal.GetMountInfoByID(tID)
		if tHide ~= true then
			tTotal = tTotal + 1
			if tCollected then tHave = tHave + 1 end
		end
	end
	return tOf(tHave, tTotal)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Pets

local PET_FUNCS = { "GetNumPets", "GetPetInfoByIndex", "SummonPetByGUID", "IsCurrentlySummoned" }

local function tPetIndexOf(aPetID)
	local tCount = C_PetJournal.GetNumPets() or 0
	for i = 1, tCount do
		if C_PetJournal.GetPetInfoByIndex(i) == aPetID then return i end
	end
	return nil
end

local function tPetLabel(aIndex)
	local tPetID, tSpeciesID, tOwned, tCustom, _, tFavorite, tRevoked, tName = C_PetJournal.GetPetInfoByIndex(aIndex)
	if not tName then return nil end
	local tParts = { tClean(tCustom and tCustom ~= "" and tCustom or tName) }
	if tCustom and tCustom ~= "" and tName then tParts[#tParts + 1] = tClean(tName) end
	if tPetID and tFn("C_PetJournal", "IsCurrentlySummoned") and C_PetJournal.IsCurrentlySummoned(tPetID) then tParts[#tParts + 1] = ACTIVE end
	if tFavorite then tParts[#tParts + 1] = FAVORITE end
	local tFanfare = tFn("C_PetJournal", "PetNeedsFanfare")
	if tPetID and tFanfare and tFanfare(tPetID) then
		tParts[#tParts + 1] = tr("neu, noch nicht ausgepackt", "new, not unwrapped yet", "nouveau, pas encore déballé")
	end
	if not tOwned then
		tParts[#tParts + 1] = NOT_OWNED
	elseif tRevoked then
		tParts[#tParts + 1] = tr("gesperrt", "revoked", "révoqué")
	end
	return table.concat(tParts, ", "), tPetID, tOwned, tRevoked
end

local function tPetFull(aIndex)
	local tPetID, tSpeciesID = C_PetJournal.GetPetInfoByIndex(aIndex)
	local tSummonInfo = tFn("C_PetJournal", "GetPetSummonInfo")
	local tFull = {}
	if tPetID and tSummonInfo then
		local tSummonable, _, tErrorText = tSummonInfo(tPetID)
		if not tSummonable then tFull[#tFull + 1] = tClean(tErrorText) end
	end
	local tByPetID, tBySpecies = tFn("C_PetJournal", "GetPetInfoByPetID"), tFn("C_PetJournal", "GetPetInfoBySpeciesID")
	if tPetID and tByPetID then
		-- speciesID, customName, level, xp, maxXp, displayID, isFavorite, name, icon, petType, creatureID, sourceText, description
		local _, _, _, _, _, _, _, _, _, _, _, tSourceText, tDescription = tByPetID(tPetID)
		tFull[#tFull + 1] = tClean(tSourceText)
		tFull[#tFull + 1] = tClean(tDescription)
	elseif tSpeciesID and tBySpecies then
		-- name, icon, petType, creatureID, sourceText, description
		local _, _, _, _, tSourceText, tDescription = tBySpecies(tSpeciesID)
		tFull[#tFull + 1] = tClean(tSourceText)
		tFull[#tFull + 1] = tClean(tDescription)
	end
	if tJoin(tFull, "") == "" and tPetID then
		tFull[#tFull + 1] = tTooltipFull("GetCompanionPet", tPetID)
	end
	return tJoin(tFull, "\r\n")
end

local function tUsePet(aPetID, aName)
	local tFanfare = tFn("C_PetJournal", "PetNeedsFanfare")
	if tFanfare and tFanfare(aPetID) then
		local tClear = tFn("C_PetJournal", "ClearFanfare")
		if tClear then
			tClear(aPetID)
			tSay(tFanfare(aPetID) and tr("konnte nicht ausgepackt werden", "could not be unwrapped", "n'a pas pu être déballé")
				or tr("ausgepackt", "unwrapped", "déballé"))
		end
		return
	end
	if C_PetJournal.IsCurrentlySummoned(aPetID) then
		local tDismiss = tFn("C_PetJournal", "DismissSummonedPet")
		if tDismiss then tDismiss(aPetID) else C_PetJournal.SummonPetByGUID(aPetID) end
		return
	end
	local tSummonInfo = tFn("C_PetJournal", "GetPetSummonInfo")
	if tSummonInfo then
		local tSummonable, _, tErrorText = tSummonInfo(aPetID)
		if not tSummonable then
			tSay(tJoin({ aName, tClean(tErrorText) ~= "" and tClean(tErrorText) or NOT_USABLE }))
			return
		end
	end
	C_PetJournal.SummonPetByGUID(aPetID)
end

local function tPetEntry(aList, aIndex)
	local tLabel, tPetID, tOwned, tRevoked = tPetLabel(aIndex)
	if not tLabel then return end
	local tIdentity = tPetID and ("pet:" .. tostring(tPetID)) or ("petspecies:" .. tostring(select(2, C_PetJournal.GetPetInfoByIndex(aIndex))))
	local tName = tClean(select(8, C_PetJournal.GetPetInfoByIndex(aIndex)))
	if not (tPetID and tOwned) then
		-- not collected: nothing to do with it but to read it
		tClickEntry(aList, tLabel, function() tSay(tLabel) end, tIdentity, tPetFull(aIndex))
		return
	end
	local tEntry = tClickEntry(aList, tLabel, function() tUsePet(tPetID, tName) end, tIdentity, tPetFull(aIndex))
	if tRevoked then
		tEntry.liveName = function()
			local tIndex = tPetIndexOf(tPetID)
			if not tIndex then return nil end
			return (tPetLabel(tIndex)), tPetFull(tIndex)
		end
		return
	end
	local tSub = tEntry.childs
	tActionEntry(tSub, tr("Rufen oder Entlassen", "Summon or dismiss", "Invoquer ou renvoyer"), function() tUsePet(tPetID, tName) end, "pet:use:" .. tostring(tPetID))
	if tFn("C_PetJournal", "SetFavorite") and tFn("C_PetJournal", "PetIsFavorite") then
		tActionEntry(tSub, tr("Favorit umschalten", "Toggle favorite", "Basculer favori"), function()
			if tFn("C_PetJournal", "IsJournalUnlocked") and not C_PetJournal.IsJournalUnlocked() then
				tSay(tr("im Moment nicht möglich", "not possible right now", "impossible pour le moment"))
				return
			end
			local tWas = C_PetJournal.PetIsFavorite(tPetID)
			C_PetJournal.SetFavorite(tPetID, tWas and 0 or 1)
			local tNow = C_PetJournal.PetIsFavorite(tPetID)
			if tNow == tWas then
				tSay(tr("Favorit konnte nicht geändert werden", "favorite could not be changed", "le favori n'a pas pu être changé"))
			else
				tSay(tNow and FAVORITE or tr("kein Favorit mehr", "no longer a favorite", "n'est plus favori"))
			end
		end, "pet:fav:" .. tostring(tPetID))
	end
	if tFn("C_PetJournal", "PickupPet") then
		tActionEntry(tSub, TO_CURSOR, function()
			C_PetJournal.PickupPet(tPetID)
			tSay(GetCursorInfo() and tr("auf dem Cursor", "on the cursor", "sur le curseur")
				or tr("konnte nicht aufgenommen werden", "could not be picked up", "n'a pas pu être pris"))
		end, "pet:pick:" .. tostring(tPetID))
	end
end

local function tBuildPets(aList)
	local tMissingList = tMissing("C_PetJournal", PET_FUNCS)
	if #tMissingList > 0 then tReportMissing("pets", tMissingList) tNotAvailable(aList, tWord("PET_JOURNAL", "Haustiere", "Pets", "Mascottes")) return end

	local tIsChecked, tSetChecked = tFn("C_PetJournal", "IsFilterChecked"), tFn("C_PetJournal", "SetFilterChecked")
	if tIsChecked and tSetChecked and LE_PET_JOURNAL_FILTER_COLLECTED then
		tSwitch(aList, COLLECTED, function() return tIsChecked(LE_PET_JOURNAL_FILTER_COLLECTED) end,
			function(aValue) tSetChecked(LE_PET_JOURNAL_FILTER_COLLECTED, aValue) end, "petfilter:collected")
		tSwitch(aList, NOT_COLLECTED, function() return tIsChecked(LE_PET_JOURNAL_FILTER_NOT_COLLECTED) end,
			function(aValue) tSetChecked(LE_PET_JOURNAL_FILTER_NOT_COLLECTED, aValue) end, "petfilter:notcollected")
	end

	local tCount = C_PetJournal.GetNumPets() or 0
	if tCount == 0 then
		tText(aList, tr("keine Haustiere in dieser Ansicht", "no pets in this view", "aucune mascotte dans cette vue"))
		return
	end
	for i = 1, tCount do
		tPetEntry(aList, i)
	end
end

local function tPetsHeadline()
	local tNum = tFn("C_PetJournal", "GetNumPets")
	if not tNum then return nil end
	local _, tOwned = tNum()
	return string.format(tr("%d gesammelt", "%d collected", "%d collectés"), tOwned or 0)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Toy box

local TOY_FUNCS = { "GetNumFilteredToys", "GetToyFromIndex", "GetToyInfo" }

local function tToyHave(aItemID)
	return PlayerHasToy and PlayerHasToy(aItemID) or false
end

local function tToyCooldown(aItemID)
	local tStart, tDuration = 0, 0
	if C_Item and C_Item.GetItemCooldown then
		tStart, tDuration = C_Item.GetItemCooldown(aItemID)
	elseif GetItemCooldown then
		tStart, tDuration = GetItemCooldown(aItemID)
	end
	if Sku.IsSecret and (Sku.IsSecret(tStart) or Sku.IsSecret(tDuration)) then return nil end
	if type(tStart) == "number" and type(tDuration) == "number" and tStart > 0 and tDuration > 1.5 then
		local tLeft = tStart + tDuration - GetTime()
		if tLeft > 0 then return tLeft end
	end
	return nil
end

local function tToyTexts(aItemID)
	local _, tName, _, tFavorite, tFanfare = C_ToyBox.GetToyInfo(aItemID)
	if not tName or tName == "" then tName = tostring(aItemID) end
	local tHave = tToyHave(aItemID)
	local tParts = { tClean(tName) }
	if tFavorite then tParts[#tParts + 1] = FAVORITE end
	if tHave and tFanfare then tParts[#tParts + 1] = tr("neu, noch nicht ausgepackt", "new, not unwrapped yet", "nouveau, pas encore déballé") end
	if not tHave then tParts[#tParts + 1] = NOT_OWNED end
	local tLeft = tHave and tToyCooldown(aItemID)
	if tLeft then
		tParts[#tParts + 1] = string.format(tr("Abklingzeit %d Sekunden", "cooldown %d seconds", "recharge %d secondes"), math.ceil(tLeft))
	end
	return table.concat(tParts, ", "), tHave, tFanfare, tTooltipFull("GetToyByItemID", aItemID)
end

-- The toy's secure button (type "toy"): the menu's Enter key is bound to it while the entry has the cursor. Created once
-- per toy and out of combat (a secure frame cannot be set up in combat).
local function tToyProxy(aItemID)
	local tName = "SkuCollToy" .. aItemID
	local tProxy = _G[tName]
	if tProxy and tProxy.skuCollToy then return tName end
	if InCombatLockdown() then return nil end
	tProxy = CreateFrame("Button", tName, UIParent, "SecureActionButtonTemplate")
	tProxy.skuCollToy = true
	-- key down only, as the trainer proxies: one press must be one use
	tProxy:RegisterForClicks("AnyDown")
	tProxy:SetAttribute("type", "toy")
	tProxy:SetAttribute("toy", aItemID)
	-- the secure click gives no answer: look at the toy's cooldown a moment later and say whether it was used
	tProxy:HookScript("PostClick", function()
		C_Timer.After(0.4, function()
			local tLeft = tToyCooldown(aItemID)
			if tLeft then
				tSay(string.format(tr("benutzt, Abklingzeit %d Sekunden", "used, cooldown %d seconds", "utilisé, recharge %d secondes"), math.ceil(tLeft)))
			else
				-- the game gave no error: say what is known about why, and keep it for the log
				local tReasons = {}
				if InCombatLockdown() then tReasons[#tReasons + 1] = tr("im Kampf", "in combat", "en combat") end
				local tUsable = tFn("C_Item", "IsUsableItem")
				if tUsable and tUsable(aItemID) == false then
					tReasons[#tReasons + 1] = tr("Gegenstand im Moment nicht benutzbar", "item not usable right now", "objet inutilisable pour le moment")
				end
				local tIndoors = _G.IsIndoors and IsIndoors()
				if tIndoors then tReasons[#tReasons + 1] = tr("in Gebäuden", "indoors", "en intérieur") end
				SkuOptionsDB = SkuOptionsDB or {}
				SkuOptionsDB.collectionsToyTry = { time = date("%Y-%m-%d %H:%M:%S"), itemID = aItemID, usable = tUsable and tUsable(aItemID), indoors = tIndoors, combat = InCombatLockdown() and true or false }
				tSay(tJoin({ tr("nicht benutzt", "not used", "pas utilisé"), tJoin(tReasons, ", ") }))
			end
		end)
	end)
	return tName
end

local function tToyEntry(aList, aItemID)
	local tLabel, tHave, tFanfare, tToyFull = tToyTexts(aItemID)
	local tEntry
	if tHave and not tFanfare then
		local tProxy = tToyProxy(aItemID)
		if tProxy then
			tEntry = tAdd(aList, tLabel, {
				type = "Button", obj = nil, skuIdentity = "toy:" .. aItemID, noMenuNumbers = true,
				directAction = true, directClickButton = tProxy, func = function() end,
			})
		else
			tEntry = tClickEntry(aList, tLabel, function() tSay(IN_COMBAT) end, "toy:" .. aItemID)
		end
	elseif tHave and tFanfare then
		tEntry = tClickEntry(aList, tLabel, function()
			local tClear = tFn("C_ToyBoxInfo", "ClearFanfare")
			if not tClear then return end
			tClear(aItemID)
			local _, _, tStillNew = tToyTexts(aItemID)
			tSay(tStillNew and tr("konnte nicht ausgepackt werden", "could not be unwrapped", "n'a pas pu être déballé")
				or tr("ausgepackt", "unwrapped", "déballé"))
		end, "toy:" .. aItemID)
	else
		tEntry = tClickEntry(aList, tLabel, function() tSay(tLabel) end, "toy:" .. aItemID)
	end
	-- the cooldown is read when the entry gets the cursor
	tEntry.textFull = tToyFull or ""
	tEntry.liveName = function()
		local tNowLabel, _, _, tNowFull = tToyTexts(aItemID)
		return tNowLabel, tNowFull
	end
end

-- "Manage": favorite and cursor, per toy (Blizzard has them on the right mouse button of the toy; the entry itself is the use)
local function tBuildToyManage(aList)
	local tSetFavorite, tGetFavorite = tFn("C_ToyBox", "SetIsFavorite"), tFn("C_ToyBox", "GetIsFavorite")
	local tPickup = tFn("C_ToyBox", "PickupToyBoxItem")
	local tCount = C_ToyBox.GetNumFilteredToys() or 0
	local tAny = false
	for i = 1, tCount do
		local tItemID = C_ToyBox.GetToyFromIndex(i)
		if tItemID and tItemID ~= -1 and tToyHave(tItemID) then
			tAny = true
			local tEntry = tAdd(aList, (tToyTexts(tItemID)), { type = "Button", obj = nil, skuIdentity = "toyman:" .. tItemID, childs = {} })
			if tSetFavorite and tGetFavorite then
				tActionEntry(tEntry.childs, tr("Favorit umschalten", "Toggle favorite", "Basculer favori"), function()
					local tWas = tGetFavorite(tItemID)
					tSetFavorite(tItemID, not tWas)
					local tNow = tGetFavorite(tItemID)
					if tNow == tWas then
						tSay(tr("Favorit konnte nicht geändert werden", "favorite could not be changed", "le favori n'a pas pu être changé"))
					else
						tSay(tNow and FAVORITE or tr("kein Favorit mehr", "no longer a favorite", "n'est plus favori"))
					end
				end, "toyman:fav:" .. tItemID)
			end
			if tPickup then
				tActionEntry(tEntry.childs, TO_CURSOR, function()
					tPickup(tItemID)
					tSay(GetCursorInfo() and tr("auf dem Cursor", "on the cursor", "sur le curseur")
						or tr("konnte nicht aufgenommen werden", "could not be picked up", "n'a pas pu être pris"))
				end, "toyman:pick:" .. tItemID)
			end
		end
	end
	if not tAny then
		tText(aList, tr("keine gesammelten Spielzeuge in dieser Ansicht", "no collected toys in this view", "aucun jouet collecté dans cette vue"))
	end
end

local function tBuildToys(aList)
	local tMissingList = tMissing("C_ToyBox", TOY_FUNCS)
	if #tMissingList > 0 then tReportMissing("toys", tMissingList) tNotAvailable(aList, tWord("TOY_BOX", "Spielzeugkiste", "Toy Box", "Boîte à jouets")) return end

	-- Blizzard's toy box refilters when it is shown; the list is only current after that
	local tRefilter = tFn("C_ToyBox", "ForceToyRefilter")
	if tRefilter and GetTime() > gLastRefilter + 10 then
		gLastRefilter = GetTime()
		-- the refilter itself fires TOYS_UPDATED; that must not rebuild the window (it would throw the cursor out of the list
		-- and the next build would refilter again)
		gIgnoreEventsUntil = GetTime() + 2
		tRefilter()
	end

	local tGetCollected, tSetCollected = tFn("C_ToyBox", "GetCollectedShown"), tFn("C_ToyBox", "SetCollectedShown")
	local tGetUncollected, tSetUncollected = tFn("C_ToyBox", "GetUncollectedShown"), tFn("C_ToyBox", "SetUncollectedShown")
	if tGetCollected and tSetCollected then
		tSwitch(aList, COLLECTED, function() return tGetCollected() end, tSetCollected, "toyfilter:collected")
	end
	if tGetUncollected and tSetUncollected then
		tSwitch(aList, NOT_COLLECTED, function() return tGetUncollected() end, tSetUncollected, "toyfilter:notcollected")
	end

	local tCount = C_ToyBox.GetNumFilteredToys() or 0
	if tCount == 0 then
		tText(aList, tr("keine Spielzeuge in dieser Ansicht", "no toys in this view", "aucun jouet dans cette vue"))
		return
	end
	tAdd(aList, tr("Favoriten und Cursor", "Favorites and cursor", "Favoris et curseur"), {
		type = "Button", obj = nil, skuIdentity = "toymanage", childs = {},
		lazyChilds = function()
			local tList = {}
			tBuildToyManage(tList)
			return tList
		end,
	})
	for i = 1, tCount do
		local tItemID = C_ToyBox.GetToyFromIndex(i)
		if tItemID and tItemID ~= -1 then tToyEntry(aList, tItemID) end
	end
end

local function tToysHeadline()
	local tLearned, tTotal = tFn("C_ToyBox", "GetNumLearnedDisplayedToys"), tFn("C_ToyBox", "GetNumTotalDisplayedToys")
	if not (tLearned and tTotal) then return nil end
	return tOf(tLearned(), tTotal())
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Heirlooms

local HEIRLOOM_FUNCS = { "GetNumDisplayedHeirlooms", "GetHeirloomItemIDFromDisplayedIndex", "GetHeirloomInfo", "PlayerHasHeirloom" }

local function tHeirloomTexts(aItemID)
	local tName, _, tPvP, _, tUpgrade, tSource, _, _, tMinLevel, tMaxLevel = C_Heirloom.GetHeirloomInfo(aItemID)
	if not tName then return nil end
	local tHave = C_Heirloom.PlayerHasHeirloom(aItemID)
	local tParts = { tClean(tName) }
	if tPvP then tParts[#tParts + 1] = tWord("HEIRLOOMS_PVP", "PvP", "PvP", "JcJ") end
	if tHave then
		local tMaxUpgrade = tFn("C_Heirloom", "GetHeirloomMaxUpgradeLevel")
		local tMax = tMaxUpgrade and tMaxUpgrade(aItemID)
		if tUpgrade and tMax and tMax > 0 then
			tParts[#tParts + 1] = string.format(tr("Aufwertung %d von %d", "upgrade %d of %d", "amélioration %d sur %d"), tUpgrade, tMax)
		end
	else
		tParts[#tParts + 1] = NOT_OWNED
	end
	local tFull = {}
	tFull[#tFull + 1] = tClean(tSource)
	if tMinLevel and tMaxLevel then
		tFull[#tFull + 1] = string.format(tr("für Stufe %s bis %s", "for level %s to %s", "pour le niveau %s à %s"), tostring(tMinLevel), tostring(tMaxLevel))
	end
	tFull[#tFull + 1] = tTooltipFull("GetHeirloomByItemID", aItemID)
	return table.concat(tParts, ", "), tJoin(tFull, "\r\n"), tHave
end

local function tHeirloomUse(aItemID)
	-- an upgrade item waiting on the cursor: the click upgrades (as Blizzard's button), otherwise it creates the heirloom
	if SpellCanTargetItemID and SpellCanTargetItemID() then
		local tPending = tFn("C_Heirloom", "IsPendingHeirloomUpgrade")
		if tPending and tPending() and tFn("C_Heirloom", "UpgradeHeirloom") then
			C_Heirloom.UpgradeHeirloom(aItemID)
			tSay(tr("Aufwertung angefragt", "upgrade requested", "amélioration demandée"))
		else
			tSay(tr("das kann hier nicht aufgewertet werden", "cannot be upgraded here", "ne peut pas être amélioré ici"))
		end
		return
	end
	if not C_Heirloom.PlayerHasHeirloom(aItemID) then
		tSay(tr("nicht gesammelt", "not collected", "non collecté"))
		return
	end
	if tFn("C_Heirloom", "CreateHeirloom") then
		C_Heirloom.CreateHeirloom(aItemID)
		tSay(tr("in die Taschen angefragt", "requested into the bags", "demandé dans les sacs"))
	end
end

local function tBuildHeirlooms(aList)
	local tMissingList = tMissing("C_Heirloom", HEIRLOOM_FUNCS)
	if #tMissingList > 0 then tReportMissing("heirlooms", tMissingList) tNotAvailable(aList, tWord("HEIRLOOMS", "Erbstücke", "Heirlooms", "Héritages")) return end

	local tGetCollected, tSetCollected = tFn("C_Heirloom", "GetCollectedHeirloomFilter"), tFn("C_Heirloom", "SetCollectedHeirloomFilter")
	local tGetUncollected, tSetUncollected = tFn("C_Heirloom", "GetUncollectedHeirloomFilter"), tFn("C_Heirloom", "SetUncollectedHeirloomFilter")
	if tGetCollected and tSetCollected then
		tSwitch(aList, COLLECTED, function() return tGetCollected() end, tSetCollected, "heirloomfilter:collected")
	end
	if tGetUncollected and tSetUncollected then
		tSwitch(aList, NOT_COLLECTED, function() return tGetUncollected() end, tSetUncollected, "heirloomfilter:notcollected")
	end
	-- the class filter of Blizzard's window: all classes or the own one
	local tGetClass, tSetClass = tFn("C_Heirloom", "GetClassAndSpecFilters"), tFn("C_Heirloom", "SetClassAndSpecFilters")
	if tGetClass and tSetClass and UNSPECIFIED_CLASS_FILTER ~= nil and UNSPECIFIED_SPEC_FILTER ~= nil then
		local tOwnClass = select(3, UnitClass("player"))
		tSwitch(aList, tr("Nur meine Klasse", "Only my class", "Seulement ma classe"),
			function() return (tGetClass()) ~= UNSPECIFIED_CLASS_FILTER end,
			function(aValue) tSetClass(aValue and tOwnClass or UNSPECIFIED_CLASS_FILTER, UNSPECIFIED_SPEC_FILTER) end,
			"heirloomfilter:class")
	end

	local tCount = C_Heirloom.GetNumDisplayedHeirlooms() or 0
	if tCount == 0 then
		tText(aList, tr("keine Erbstücke in dieser Ansicht", "no heirlooms in this view", "aucun héritage dans cette vue"))
		return
	end
	for i = 1, tCount do
		local tItemID = C_Heirloom.GetHeirloomItemIDFromDisplayedIndex(i)
		local tLabel, tFull, tHave = tItemID and tHeirloomTexts(tItemID)
		if tLabel then
			local tEntry = tClickEntry(aList, tLabel, function() tHeirloomUse(tItemID) end, "heirloom:" .. tItemID, tFull)
			tEntry.liveName = function()
				local tNow, tNowFull = tHeirloomTexts(tItemID)
				return tNow, tNowFull
			end
		end
	end
end

local function tHeirloomsHeadline()
	-- the displayed list is counted: the journal's own total follows its filters too
	local tCountFn = tFn("C_Heirloom", "GetNumDisplayedHeirlooms")
	local tFor = tFn("C_Heirloom", "GetHeirloomItemIDFromDisplayedIndex")
	local tHas = tFn("C_Heirloom", "PlayerHasHeirloom")
	if not (tCountFn and tFor and tHas) then return nil end
	local tHave, tTotal = 0, tCountFn() or 0
	for i = 1, tTotal do
		local tID = tFor(i)
		if tID and tHas(tID) then tHave = tHave + 1 end
	end
	return tOf(tHave, tTotal)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Wardrobe (appearances). Camelot shows only what is collected (WardrobeCollectionFrameMixin:InitItemsFilterButtonSetupMenu
-- sets collected shown and uncollected hidden), so the menu lists the categories with the number of collected appearances.
-- Read only: trying on and the sets stay in Blizzard's window.

local function tBuildWardrobe(aList)
	local tInfo, tCollected = tFn("C_TransmogCollection", "GetCategoryInfo"), tFn("C_TransmogCollection", "GetCategoryCollectedCount")
	if not (tInfo and tCollected) or not Enum or not Enum.TransmogCollectionType then
		tReportMissing("wardrobe", { "C_TransmogCollection.GetCategoryInfo", "C_TransmogCollection.GetCategoryCollectedCount" })
		tNotAvailable(aList, tWord("WARDROBE", "Transmog-Schrank", "Wardrobe", "Garde-robe"))
		return
	end
	local tLast = (Enum.TransmogCollectionTypeMeta and Enum.TransmogCollectionTypeMeta.NumValues or 0) - 1
	local tAny = false
	for tCategory = 0, tLast do
		local tName = tInfo(tCategory)
		if tName and tName ~= "" then
			local tCount = tCollected(tCategory) or 0
			if tCount > 0 then
				tAny = true
				tAdd(aList, string.format("%s, %d", tClean(tName), tCount), {
					type = "Text", noMenuNumbers = true, skuIdentity = "wardrobe:" .. tCategory,
					textFull = string.format(tr("%d gesammelte Aussehen", "%d collected appearances", "%d apparences collectées"), tCount),
				})
			end
		end
	end
	if not tAny then
		tText(aList, tr("noch keine Aussehen gesammelt", "no appearances collected yet", "aucune apparence collectée pour le moment"))
	end
end

local function tWardrobeHeadline()
	local tInfo, tCollected = tFn("C_TransmogCollection", "GetCategoryInfo"), tFn("C_TransmogCollection", "GetCategoryCollectedCount")
	if not (tInfo and tCollected) or not Enum or not Enum.TransmogCollectionTypeMeta then return nil end
	local tSum = 0
	for tCategory = 0, Enum.TransmogCollectionTypeMeta.NumValues - 1 do
		if tInfo(tCategory) then tSum = tSum + (tCollected(tCategory) or 0) end
	end
	return string.format(tr("%d Aussehen gesammelt", "%d appearances collected", "%d apparences collectées"), tSum)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- The menu

local TABS = {
	{ id = 1, key = "mounts", name = function() return tWord("MOUNTS", "Reittiere", "Mounts", "Montures") end, build = tBuildMounts, headline = tMountsHeadline },
	{ id = 2, key = "pets", name = function() return tWord("PET_JOURNAL", "Haustiere", "Pets", "Mascottes") end, build = tBuildPets, headline = tPetsHeadline },
	{ id = 3, key = "toys", name = function() return tWord("TOY_BOX", "Spielzeugkiste", "Toy Box", "Boîte à jouets") end, build = tBuildToys, headline = tToysHeadline },
	{ id = 4, key = "heirlooms", name = function() return tWord("HEIRLOOMS", "Erbstücke", "Heirlooms", "Héritages") end, build = tBuildHeirlooms, headline = tHeirloomsHeadline },
	{ id = 5, key = "wardrobe", name = function() return tWord("WARDROBE", "Transmog-Schrank", "Wardrobe", "Garde-robe") end, build = tBuildWardrobe, headline = tWardrobeHeadline },
}

-- a tab Blizzard's window would not show (nothing collected while only collected things are shown)
local function tTabValid(aId)
	if type(CollectionsJournal_ValidateTab) ~= "function" then return true end
	local tOk, tValid = pcall(CollectionsJournal_ValidateTab, aId)
	return not tOk or tValid ~= false
end

-- A throw in one tab must not take the whole window menu with it (an error in a manual builder leaves the menu empty): it
-- goes to the error handler (BugGrabber, Sku's error log) and the tab says so.
local function tBuildTab(aTab)
	local tList = {}
	local tOk = xpcall(aTab.build, geterrorhandler(), tList)
	if not tOk then
		tList = {}
		tText(tList, tr("konnte nicht aufgebaut werden, der Fehler steht im Fehlerprotokoll",
			"could not be built, the error is in the error log", "n'a pas pu être construit, l'erreur est dans le journal"))
		return tList
	end
	-- the number collected leads the list (an entry with a submenu has no live name, so it is not in the tab's own label)
	local tHeadOk, tHeadline = pcall(aTab.headline)
	if tHeadOk and tHeadline then tText(tList, tHeadline) table.insert(tList, 1, table.remove(tList)) end
	return tList
end

function SkuCore:Build_CollectionsJournal(aParentChilds)
	for _, tTab in ipairs(TABS) do
		if tTabValid(tTab.id) then
			tAdd(aParentChilds, tTab.name(), {
				type = "Button", obj = nil, skuIdentity = "coll:" .. tTab.key, textFull = "", childs = {},
				lazyChilds = function() return tBuildTab(tTab) end,
			})
		end
	end
	if #aParentChilds == 0 then
		tText(aParentChilds, tWord("COLLECTIONS", "Sammlungen", "Collections", "Collections"))
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- What changes behind the open window: a new mount, pet, toy or heirloom, a mount or companion called or sent away. One quiet
-- rebuild, debounced; it keeps the cursor on its entry by identity and speaks only when the cursor ends up elsewhere. (The
-- state words of an entry with a submenu are from the build, so "active" needs this rebuild; entries without a submenu read
-- theirs live.)
local gRefreshPending = false
local function tOnCollectionChanged(_, aEvent, aArg1, aArg2)
	if GetTime() < gIgnoreEventsUntil then return end
	-- TOYS_UPDATED(itemID, new, fanfare) also fires for every refilter and every list read: only a NEW toy changes the list
	if aEvent == "TOYS_UPDATED" and not aArg2 then return end
	-- HEIRLOOMS_UPDATED without an item is a general refresh of the list, not a change
	if aEvent == "HEIRLOOMS_UPDATED" and type(aArg1) ~= "number" then return end
	if gRefreshPending then return end
	if not (CollectionsJournal and CollectionsJournal:IsVisible()) then return end
	gRefreshPending = true
	C_Timer.After(0.5, function()
		gRefreshPending = false
		if CollectionsJournal and CollectionsJournal:IsVisible() then tRefresh() end
	end)
end

local tEventFrame = CreateFrame("Frame")
local tRegistered, tRefused = {}, {}
for _, tEvent in ipairs({ "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "PET_JOURNAL_PET_DELETED", "TOYS_UPDATED", "HEIRLOOMS_UPDATED",
	"PLAYER_MOUNT_DISPLAY_CHANGED", "COMPANION_UPDATE" }) do
	-- an event this client does not know raises an error on RegisterEvent: ask first
	if not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid(tEvent) then
		tEventFrame:RegisterEvent(tEvent)
		tRegistered[#tRegistered + 1] = tEvent
	else
		tRefused[#tRefused + 1] = tEvent
	end
end
tEventFrame:SetScript("OnEvent", tOnCollectionChanged)
dprint("collections", "events registered:", table.concat(tRegistered, ","), "unknown:", table.concat(tRefused, ","))

---------------------------------------------------------------------------------------------------------------------------------------
-- Default key: the collections window on P, as in the standard game. Forever ships TOGGLECOLLECTIONS without a key, and a
-- blind player cannot find the key binding list, so Sku sets it once per character: only when the command has no key yet AND P
-- is free or still on the spell book from Sku's old standard (a key used for anything else is never taken), never in combat, and never again afterwards, so a key the
-- player removes or moves stays as the player left it. The result is remembered per character in SkuOptionsDB.collectionsKeyP.
local DEFAULT_KEY = "P"
function SkuCore:CollectionsEnsureDefaultKey()
	if InCombatLockdown() or type(GetBindingKey) ~= "function" or type(GetBindingAction) ~= "function" or type(SetBinding) ~= "function" then
		return false
	end
	SkuOptionsDB = SkuOptionsDB or {}
	SkuOptionsDB.collectionsKeyP = SkuOptionsDB.collectionsKeyP or {}
	local tChar = UnitGUID and UnitGUID("player") or "player"
	if SkuOptionsDB.collectionsKeyP[tChar] then return false end
	if GetBindingKey("TOGGLECOLLECTIONS") ~= nil then
		SkuOptionsDB.collectionsKeyP[tChar] = "has key"
		return false
	end
	local tAction = GetBindingAction(DEFAULT_KEY, true)
	-- Sku's old standard gave P to the spell book, which has no Sku menu: that one is handed over, anything else is kept
	if tAction ~= nil and tAction ~= "" and tAction ~= "TOGGLESPELLBOOK" then
		SkuOptionsDB.collectionsKeyP[tChar] = "key taken: " .. tostring(tAction)
		dprint("collections", "default key", DEFAULT_KEY, "is taken by", tAction)
		return false
	end
	local tOk = SetBinding(DEFAULT_KEY, "TOGGLECOLLECTIONS")
	if tOk then
		SkuCore:SaveBindings()
		SkuOptionsDB.collectionsKeyP[tChar] = "set"
		tSay(tr("Sammlung liegt jetzt auf P", "Collections are now on P", "Les collections sont maintenant sur P"))
	else
		SkuOptionsDB.collectionsKeyP[tChar] = "refused"
	end
	dprint("collections", "default key", DEFAULT_KEY, "ok=", tOk)
	return tOk and true or false
end
-- The standard key layout (first start of the account, and "Alles zuruecksetzen" in the key menu) is SkuCore:ResetBindings. Sku's
-- own table for it (SkuDefaultBindings, data.lua) is shared with the other clients, so for Forever the window gets its key here,
-- after the table has been applied: P is the collections window (Sku's table gave P to the spell book, which has no Sku menu).
if type(SkuCore.ResetBindings) == "function" and not SkuCore.collectionsResetBindingsWrapped then
	SkuCore.collectionsResetBindingsWrapped = true
	local tOrigResetBindings = SkuCore.ResetBindings
	function SkuCore:ResetBindings(...)
		tOrigResetBindings(self, ...)
		if not InCombatLockdown() and SetBinding(DEFAULT_KEY, "TOGGLECOLLECTIONS") then
			SkuCore:SaveBindings()
		end
	end
end
local tKeyFrame = CreateFrame("Frame")
tKeyFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
tKeyFrame:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_ENTERING_WORLD")
	C_Timer.After(8, function() SkuCore:CollectionsEnsureDefaultKey() end)
end)

---------------------------------------------------------------------------------------------------------------------------------------
-- Access: the keys open the window; /skusammlung opens it from Sku regardless of the key binding. "/skusammlung diag" checks
-- every function the menu uses and writes the result to SkuOptionsDB.collectionsProbe (read from the saved variables), and
-- says the number of missing ones.
local PROBE = {
	C_MountJournal = { "GetNumDisplayedMounts", "GetDisplayedMountInfo", "GetDisplayedMountID", "GetMountInfoByID", "GetMountInfoExtraByID",
		"GetMountIDs", "GetMountUsabilityByID", "SummonByID", "Dismiss", "SetIsFavorite", "GetIsFavorite", "Pickup", "NeedsFanfare",
		"ClearFanfare", "GetCollectedFilterSetting", "SetCollectedFilterSetting" },
	C_PetJournal = { "GetNumPets", "GetPetInfoByIndex", "GetPetInfoByPetID", "GetPetSummonInfo", "SummonPetByGUID", "DismissSummonedPet",
		"IsCurrentlySummoned", "SetFavorite", "PetIsFavorite", "PickupPet", "PetNeedsFanfare", "ClearFanfare", "IsJournalUnlocked",
		"IsFilterChecked", "SetFilterChecked" },
	C_ToyBox = { "GetNumFilteredToys", "GetToyFromIndex", "GetToyInfo", "ForceToyRefilter", "GetIsFavorite", "SetIsFavorite",
		"PickupToyBoxItem", "GetCollectedShown", "SetCollectedShown", "GetUncollectedShown", "SetUncollectedShown",
		"GetNumLearnedDisplayedToys", "GetNumTotalDisplayedToys" },
	C_ToyBoxInfo = { "ClearFanfare", "HasAnyToy" },
	C_Heirloom = { "GetNumDisplayedHeirlooms", "GetHeirloomItemIDFromDisplayedIndex", "GetHeirloomInfo", "PlayerHasHeirloom",
		"GetHeirloomMaxUpgradeLevel", "CreateHeirloom", "UpgradeHeirloom", "IsPendingHeirloomUpgrade", "GetCollectedHeirloomFilter",
		"SetCollectedHeirloomFilter", "GetUncollectedHeirloomFilter", "SetUncollectedHeirloomFilter", "GetClassAndSpecFilters",
		"SetClassAndSpecFilters" },
	C_TransmogCollection = { "GetCategoryInfo", "GetCategoryCollectedCount", "GetCategoryTotal" },
}
local PROBE_GLOBALS = { "PlayerHasToy", "UseToy", "ToggleCollectionsJournal", "CollectionsJournal_ValidateTab", "SpellCanTargetItemID",
	"LE_MOUNT_JOURNAL_FILTER_COLLECTED", "LE_MOUNT_JOURNAL_FILTER_NOT_COLLECTED", "LE_PET_JOURNAL_FILTER_COLLECTED",
	"LE_PET_JOURNAL_FILTER_NOT_COLLECTED", "UNSPECIFIED_CLASS_FILTER", "UNSPECIFIED_SPEC_FILTER" }

local function tProbe()
	local tLines, tMissingCount = {}, 0
	for tTable, tNames in pairs(PROBE) do
		for _, tName in ipairs(tNames) do
			local tHas = tFn(tTable, tName) ~= nil
			if not tHas then tMissingCount = tMissingCount + 1 end
			tLines[#tLines + 1] = (tHas and "ok      " or "MISSING ") .. tTable .. "." .. tName
		end
	end
	for _, tName in ipairs(PROBE_GLOBALS) do
		local tHas = _G[tName] ~= nil
		if not tHas then tMissingCount = tMissingCount + 1 end
		tLines[#tLines + 1] = (tHas and "ok      " or "MISSING ") .. tName
	end
	table.sort(tLines)
	-- counts as the journals report them, to see that the data is there
	local tNumbers = {}
	local function tNote(aLabel, aFunc)
		local tOk, a, b = pcall(aFunc)
		tNumbers[#tNumbers + 1] = aLabel .. " = " .. (tOk and (tostring(a) .. (b ~= nil and (", " .. tostring(b)) or "")) or ("ERROR " .. tostring(a)))
	end
	if tFn("C_MountJournal", "GetNumMounts") then tNote("mounts total", C_MountJournal.GetNumMounts) end
	if tFn("C_MountJournal", "GetNumDisplayedMounts") then tNote("mounts displayed", C_MountJournal.GetNumDisplayedMounts) end
	if tFn("C_PetJournal", "GetNumPets") then tNote("pets total, owned", C_PetJournal.GetNumPets) end
	if tFn("C_ToyBox", "GetNumFilteredToys") then tNote("toys filtered", C_ToyBox.GetNumFilteredToys) end
	if tFn("C_ToyBox", "GetNumTotalDisplayedToys") then tNote("toys total displayed", C_ToyBox.GetNumTotalDisplayedToys) end
	if tFn("C_Heirloom", "GetNumDisplayedHeirlooms") then tNote("heirlooms displayed", C_Heirloom.GetNumDisplayedHeirlooms) end
	if CollectionsJournal ~= nil then tNote("journal tabs", function() return CollectionsJournal.TabContainer and #CollectionsJournal.TabContainer.Tabs end) end
	SkuOptionsDB = SkuOptionsDB or {}
	SkuOptionsDB.collectionsProbe = { time = date("%Y-%m-%d %H:%M:%S"), missing = tMissingCount, lines = tLines, numbers = tNumbers }
	return tMissingCount
end

SLASH_SKUSAMMLUNG1 = "/skusammlung"
SlashCmdList["SKUSAMMLUNG"] = function(aMsg)
	if type(aMsg) == "string" and aMsg:lower():find("diag", 1, true) then
		local tMissingCount = tProbe()
		tSay(string.format(tr("Prüfung der Sammlungsfunktionen geschrieben, %d fehlen", "Collections check written, %d missing",
			"Vérification des collections écrite, %d manquent"), tMissingCount))
		return
	end
	if type(ToggleCollectionsJournal) == "function" then
		ToggleCollectionsJournal()
	else
		tSay(tr("Das Sammlungsfenster gibt es in diesem Spiel nicht", "There is no collections window in this game",
			"Il n'y a pas de fenêtre de collections dans ce jeu"))
	end
end
