---------------------------------------------------------------------------------------------------------------------------------------
-- Announcement when a tracked aura is gone (a DoT on the target, a buff on the player), on WoW Forever.
-- In combat the aura APIs are closed to addons, but Blizzard's cooldown manager (Blizzard_CooldownViewer) shows the
-- player's Tracked Buffs / Tracked Bars and leaves plain facts on its item frames: whether the aura is up (IsActive),
-- on which unit (auraDataUnit) and its spell ids. This module only reads those facts, never an aura value. What the
-- player puts into the cooldown manager's Tracked Buffs / Tracked Bars is what gets announced.
-- Idea and the frame facts: WowVision (retail/monitors/CdmAuraMonitor.lua), used with the author's permission.
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local L = Sku.L

local AuraEnd = SkuCore:NewModule("AuraEnd")
SkuCore.AuraEnd = AuraEnd

SkuCore:RegisterToggleableModule("AuraEnd", function()
	return Sku.deEn("Aura-Ende-Ansage", "Aura end announcement", "Annonce de fin d'aura")
end)

local VIEWERS = { "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local TICK_SECONDS = 0.5
-- The viewers force their items inactive for a moment after a target change; the ticks right after are not judged.
local QUIET_TICKS = 3

-- Per item frame: what it showed at the last tick. Weak keys: the viewers pool their frames.
local gState = setmetatable({}, { __mode = "k" })
local gQuietTicks = 0
local gTicker = nil
local gEventFrame = nil
local gCommandRegistered = false

local function tPlain(aValue)
	return aValue ~= nil and not Sku.IsSecret(aValue)
end

local function tSpellName(aId)
	if tPlain(aId) and aId ~= 0 and C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(aId)
	end
	return nil
end

-- An equipment slot as a name (the two trinkets by number).
local function tSlotLabel(aSlot)
	if aSlot == 13 or aSlot == 14 then
		return Sku.deEn("Schmuckstück ", "Trinket ", "Bijou ") .. (aSlot - 12)
	end
	return Sku.deEn("Ausrüstungsplatz ", "Equipment slot ", "Emplacement ") .. aSlot
end

function AuraEnd:SlotLabel(aSlot)
	return tSlotLabel(aSlot)
end

-- the equipped item's name, or nil for an empty slot
function AuraEnd:SlotItemName(aSlot)
	local tItemId = GetInventoryItemID and GetInventoryItemID("player", aSlot)
	if tPlain(tItemId) and C_Item and C_Item.GetItemNameByID then
		return C_Item.GetItemNameByID(tItemId)
	end
	return nil
end

-- the cooldown info of an item frame (a table of ids; single ids can be secret while the aura is up)
local function tInfo(aFrame)
	if not aFrame.GetCooldownInfo then return nil end
	local tInfo = aFrame:GetCooldownInfo()
	if type(tInfo) == "table" and not Sku.IsSecret(tInfo) then
		return tInfo
	end
	return nil
end

-- The name the cooldown manager shows the entry under: linked spell, tooltip override, override, base spell.
local ID_KEYS = { "linkedSpellID", "overrideTooltipSpellID", "overrideSpellID", "spellID" }
local function tNameFromInfo(aInfo)
	if type(aInfo) ~= "table" or Sku.IsSecret(aInfo) then return nil end
	for _, tKey in ipairs(ID_KEYS) do
		local tName = tSpellName(aInfo[tKey])
		if tName then return tName end
	end
	-- an equipment entry without a spell: the item, or the slot while it is empty
	if tPlain(aInfo.equipSlot) then
		return AuraEnd:SlotItemName(aInfo.equipSlot) or tSlotLabel(aInfo.equipSlot)
	end
	return nil
end

local function tPlainName(aFrame)
	return tNameFromInfo(tInfo(aFrame))
end

-- The settings window's items (cooldownManagerForever.lua) name an aura the same way, so the sound set there is found.
function AuraEnd:NameFromInfo(aInfo)
	return tNameFromInfo(aInfo)
end

-- Per aura and per state ("missing": it is gone, "applied": it is there): whether it is announced, with which sounds
-- (keys of SkuCore.outputSoundFiles, played in the order chosen; none: then the name is spoken) and whether the name is
-- spoken after the sounds. One sound is stored as its key (as from the start), several as a list.
-- Without a setting "missing" is announced and "applied" is not. The "missing" keys are the ones used from the start.
local KEYS = {
	missing = { sounds = "auraEndSounds", also = "auraEndAlsoSpeak", switch = "auraEndMissingOff", default = true },
	applied = { sounds = "auraAppliedSounds", also = "auraAppliedAlsoSpeak", switch = "auraAppliedOn", default = false },
	-- a spell's cooldown is over (spellReady.lua)
	ready = { sounds = "spellReadySounds", also = "spellReadyAlsoSpeak", switch = "spellReadyOn", default = false },
	-- items (itemWatch.lua): a consumable's buff is gone, a potion can be used again
	itembuff = { sounds = "itemBuffSounds", also = "itemBuffAlsoSpeak", switch = "itemBuffOff", default = true },
	potion = { sounds = "potionSounds", also = "potionAlsoSpeak", switch = "potionOn", default = false },
}

local function tGet(aKey, aName)
	local tTable = SkuSettings:Sub("SkuCore")[aKey]
	return tTable and tTable[aName] or nil
end

local function tSet(aKey, aName, aValue)
	local tDb = SkuSettings:Sub("SkuCore")
	tDb[aKey] = tDb[aKey] or {}
	tDb[aKey][aName] = aValue
end

-- the switch stores only the deviation from the default
function AuraEnd:IsOn(aName, aState)
	local tKeys = KEYS[aState]
	if tGet(tKeys.switch, aName) then return not tKeys.default end
	return tKeys.default
end

function AuraEnd:SetOn(aName, aState, aOn)
	local tKeys = KEYS[aState]
	tSet(tKeys.switch, aName, ((aOn and true or false) ~= tKeys.default) or nil)
end

function AuraEnd:GetSounds(aName, aState)
	local tStored = tGet(KEYS[aState].sounds, aName)
	if type(tStored) == "string" then return { tStored } end
	local tList = {}
	for x = 1, tStored and #tStored or 0 do tList[x] = tStored[x] end
	return tList
end

function AuraEnd:HasSound(aName, aState, aSoundKey)
	for _, tKey in ipairs(AuraEnd:GetSounds(aName, aState)) do
		if tKey == aSoundKey then return true end
	end
	return false
end

-- Adds the sound at the end, or takes it out if it is chosen already; true when it is chosen afterwards.
function AuraEnd:ToggleSound(aName, aState, aSoundKey)
	local tList = AuraEnd:GetSounds(aName, aState)
	local tAdded = true
	for x = #tList, 1, -1 do
		if tList[x] == aSoundKey then
			table.remove(tList, x)
			tAdded = false
		end
	end
	if tAdded then tList[#tList + 1] = aSoundKey end
	local tStored = tList[1]
	if #tList > 1 then tStored = tList end
	tSet(KEYS[aState].sounds, aName, tStored)
	return tAdded
end

function AuraEnd:ClearSounds(aName, aState)
	tSet(KEYS[aState].sounds, aName, nil)
end

function AuraEnd:GetAlsoSpeak(aName, aState)
	return tGet(KEYS[aState].also, aName) == true
end

function AuraEnd:SetAlsoSpeak(aName, aState, aValue)
	tSet(KEYS[aState].also, aName, aValue and true or nil)
end

-- Second result: per item frame, whether its viewer is on screen. A hidden viewer (set to "only in combat", say)
-- unregisters its events, so nothing can be said about its auras.
local function tViewerFrames()
	local tFrames, tOnScreen = {}, {}
	for _, tViewerName in ipairs(VIEWERS) do
		local tViewer = _G[tViewerName]
		if tViewer and tViewer.GetItemFrames then
			local tList = tViewer:GetItemFrames()
			if type(tList) == "table" then
				for _, tFrame in ipairs(tList) do
					tFrames[#tFrames + 1] = tFrame
					tOnScreen[tFrame] = not tViewer.IsVisible or tViewer:IsVisible() == true
				end
			end
		end
	end
	return tFrames, tOnScreen
end

-- Whether the item frame shows its aura right now. A frame that is not drawn shows nothing: a viewer the player
-- shows only in combat unregisters its events, so its items keep stale data.
local function tAuraShown(aFrame)
	local tUnit = aFrame.auraDataUnit
	if not tPlain(tUnit) or aFrame.auraDataCached == nil then return false end
	if aFrame.IsVisible and not aFrame:IsVisible() then return false end
	if aFrame.IsActive then
		return aFrame:IsActive() == true
	end
	return true
end

local function tCooldownId(aFrame)
	local tI = tInfo(aFrame)
	if tI and tPlain(tI.cooldownID) then return tI.cooldownID end
	return nil
end

-- What the module sees, as one line for the debug ring (SkuDebugLog / the error log): each viewer shown or not, and per
-- item frame "name:unit:data:visible:active". Written only when it changes.
local gLastSummary
local function tSummary(aFrames)
	-- cvar: cooldownViewerEnabled (the viewers draw nothing when it is off); setting: the Edit Mode visibility of the
	-- viewer, 0 always / 1 in combat / 2 hidden (Enum.CooldownViewerVisibleSetting)
	local tAvailable = C_CooldownViewer and C_CooldownViewer.IsCooldownViewerAvailable and C_CooldownViewer.IsCooldownViewerAvailable()
	local tParts = { "cvar=" .. tostring(GetCVar("cooldownViewerEnabled")) .. " available=" .. tostring(tAvailable) }
	for _, tViewerName in ipairs(VIEWERS) do
		local tViewer = _G[tViewerName]
		tParts[#tParts + 1] = tViewerName .. "=" .. (tViewer and (tViewer:IsShown() and "shown" or "hidden") or "missing")
			.. (tViewer and (" setting=" .. tostring(tViewer.visibleSetting)) or "")
	end
	-- No call into the settings data provider here (GetOrderedCooldownIDs*, nor the viewers' GetCooldownIDs, which
	-- ask it): those rebuild its cached display data whenever it is dirty, the cache then counts as written by Sku,
	-- and Blizzard's layout switch on level-up / talent change reads it and gets blocked at
	-- C_UnitAuras.SetHiddenGroupBuffs (ADDON_ACTION_BLOCKED, Sku-Ever 0.43). Only plain fields are read below.
	-- inside the viewers: each pool frame as name/cooldownID/shown-or-hidden+Active-or-inactive+unit
	for _, tViewerName in ipairs(VIEWERS) do
		local tViewer = _G[tViewerName]
		if tViewer then
			local tPool = {}
			if tViewer.itemFramePool then
				for tFrame in tViewer.itemFramePool:EnumerateActive() do
					tPool[#tPool + 1] = tostring(tPlainName(tFrame) or "?") .. "/" .. tostring(tCooldownId(tFrame))
						.. "/" .. (tFrame:IsShown() and "s" or "h") .. ((tFrame.IsActive and tFrame:IsActive()) and "A" or "i")
						.. (tPlain(tFrame.auraDataUnit) and tFrame.auraDataUnit or "")
				end
			end
			tParts[#tParts + 1] = "[" .. tViewerName .. " pool=" .. table.concat(tPool, ",") .. "]"
		end
	end
	for _, tFrame in ipairs(aFrames) do
		tParts[#tParts + 1] = tostring(tPlainName(tFrame) or "?")
			.. ":" .. tostring(tPlain(tFrame.auraDataUnit) and tFrame.auraDataUnit or "-")
			.. ":" .. (tFrame.auraDataCached ~= nil and "data" or "nodata")
			.. ":" .. ((tFrame.IsVisible and tFrame:IsVisible()) and "vis" or "hid")
			.. ":" .. ((tFrame.IsActive and tFrame:IsActive()) and "active" or "inactive")
	end
	return table.concat(tParts, " ")
end

-- aSpoken: what is said where the settings are for a whole kind of things (a buff's name under "item buffs")
local function tAnnounce(aName, aState, aSpoken)
	if not AuraEnd:IsOn(aName, aState) then return end
	local tSounds = AuraEnd:GetSounds(aName, aState)
	for _, tSound in ipairs(tSounds) do
		dprint("auraEnd", aName, aState, tSound)
		-- the last argument marks an aura sound: Sku's queue plays them one after the other (as SkuAuras does)
		SkuOptions.Voice:OutputString(tSound, false, true, 0.3, true, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, true)
	end
	if #tSounds == 0 or AuraEnd:GetAlsoSpeak(aName, aState) then
		local tWord
		if aState == "missing" or aState == "itembuff" then
			tWord = Sku.deEn("fehlt", "missing", "manque")
		elseif aState == "ready" or aState == "potion" then
			tWord = Sku.deEn("bereit", "ready", "prêt")
		else
			tWord = Sku.deEn("aktiv", "active", "actif")
		end
		local tText = (aSpoken or aName) .. " " .. tWord
		dprint("auraEnd", tText)
		SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
	end
end

function AuraEnd:Announce(aName, aState, aSpoken)
	tAnnounce(aName, aState, aSpoken)
end

local function tTick()
	local tQuiet = gQuietTicks > 0
	if tQuiet then gQuietTicks = gQuietTicks - 1 end

	local tFrames, tOnScreen = tViewerFrames()
	local tSum = tSummary(tFrames)
	if tSum ~= gLastSummary then
		gLastSummary = tSum
		dprint("auraEnd sees", #tFrames, tSum)
	end

	-- first read every frame: one aura can have two entries under the same name
	local tSeen, tWasShown, tIsShown = {}, {}, {}
	for _, tFrame in ipairs(tFrames) do
		local tState = gState[tFrame]
		if not tState then
			tState = {}
			gState[tFrame] = tState
		end

		local tId = tCooldownId(tFrame)
		local tName = tPlainName(tFrame)
		if tName then tState.name = tName end

		-- the viewer gave the frame another entry: start over without a verdict
		if tId ~= nil and tState.cooldownId ~= nil and tState.cooldownId ~= tId then
			tState.shown = nil
			tState.name = tName
		end
		if tId ~= nil then tState.cooldownId = tId end

		-- nil: nothing can be said (viewer hidden)
		local tShown = nil
		if tOnScreen[tFrame] then tShown = tAuraShown(tFrame) end
		if tState.name then
			if tState.shown then tWasShown[tState.name] = true end
			if tShown then tIsShown[tState.name] = true end
		end
		tSeen[#tSeen + 1] = { state = tState, before = tState.shown, now = tShown }
		tState.shown = tShown
	end

	if tQuiet then return end
	local tSaid = {}
	for _, tEntry in ipairs(tSeen) do
		local tName = tEntry.state.name
		if tName and not tSaid[tName] then
			if tEntry.before == true and tEntry.now == false and not tIsShown[tName] then
				tSaid[tName] = true
				tAnnounce(tName, "missing")
			elseif tEntry.before == false and tEntry.now == true and not tWasShown[tName] then
				tSaid[tName] = true
				tAnnounce(tName, "applied")
			end
		end
	end
end

local function tOnEvent(aFrame, aEvent)
	if aEvent == "PLAYER_REGEN_DISABLED" or aEvent == "PLAYER_REGEN_ENABLED" then
		-- the viewers' state at the start and end of every fight, for the debug ring
		dprint("auraEnd " .. aEvent, tSummary(tViewerFrames()))
		return
	end
	gQuietTicks = QUIET_TICKS
end

-- The cooldown manager draws nothing while its CVar is off (it is off by default; the game's own switch is under
-- Options, Advanced, Cooldown Viewer). Without it there are no tracked items to read.
function AuraEnd:IsViewerEnabled()
	return GetCVar("cooldownViewerEnabled") == "1"
end

function AuraEnd:SetViewerEnabled(aOn)
	SetCVar("cooldownViewerEnabled", aOn and "1" or "0")
	return AuraEnd:IsViewerEnabled() == (aOn and true or false)
end

-- Once per character (the game keeps the switch per character): switch the cooldown manager on if it is off, and say so. After that the player's choice stands.
local function tEnsureViewerOn()
	local tDb = SkuSettings:Sub("SkuCore", nil, "char")
	if tDb.auraEndSwitchedViewerOn or AuraEnd:IsViewerEnabled() then return end
	if InCombatLockdown() then return end
	if AuraEnd:SetViewerEnabled(true) then
		tDb.auraEndSwitchedViewerOn = true
		SkuOptions.Voice:OutputStringBTtts(Sku.deEn("Cooldown Manager eingeschaltet", "Cooldown manager switched on", "Gestionnaire de recharge activé"), false, true, 0.2)
	else
		dprint("auraEnd could not switch the cooldown manager on")
	end
end

function AuraEnd:OnEnable()
	C_Timer.After(5, tEnsureViewerOn)
	gQuietTicks = QUIET_TICKS
	-- /skuaura reads the tracked auras (time left and stacks are only readable out of combat)
	if SkuOptions and SkuOptions.RegisterChatCommand and not gCommandRegistered then
		gCommandRegistered = true
		SkuOptions:RegisterChatCommand("skuaura", function() AuraEnd:SpeakTracked() end)
	end
	if not gEventFrame then
		gEventFrame = CreateFrame("Frame")
		gEventFrame:SetScript("OnEvent", tOnEvent)
	end
	gEventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	gEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	gEventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	gEventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	if not gTicker then
		gTicker = C_Timer.NewTicker(TICK_SECONDS, tTick)
	end
end

function AuraEnd:OnDisable()
	if gEventFrame then gEventFrame:UnregisterAllEvents() end
	if gTicker then
		gTicker:Cancel()
		gTicker = nil
	end
end

-- The text of a font string if the game lets us have it (secret in combat).
local function tTextOf(aFontString)
	if not aFontString or not aFontString.GetText then return nil end
	local tText = aFontString:GetText()
	if tPlain(tText) and tText ~= "" then return tText end
	return nil
end

local function tTimerText(aFrame)
	local tCooldown = aFrame.Cooldown
	if tCooldown and tCooldown.GetCountdownFontString then
		local tText = tTextOf(tCooldown:GetCountdownFontString())
		if tText then return tText end
	end
	if aFrame.Bar then return tTextOf(aFrame.Bar.Duration) end
	return nil
end

local function tStacksText(aFrame)
	if aFrame.GetApplicationsFontString then
		return tTextOf(aFrame:GetApplicationsFontString())
	end
	return nil
end

-- Whether one of the tracked auras is on the player right now (moving entries then makes the game throw an error).
function AuraEnd:HasActivePlayerAura()
	for _, tFrame in ipairs((tViewerFrames())) do
		if tAuraShown(tFrame) and tFrame.auraDataUnit == "player" then return true end
	end
	return false
end

-- What the viewers' item frames read right now: a list of { name, text, rank, id (cooldownID) }.
local function tReadFrames()
	local tRead = {}
	local tFrames, tOnScreen = tViewerFrames()
	for _, tFrame in ipairs(tFrames) do
		local tName = tPlainName(tFrame) or (gState[tFrame] and gState[tFrame].name)
		if tName then
			local tText, tRank
			if not tOnScreen[tFrame] then
				tRank = 1
				tText = tName .. ", " .. Sku.deEn("Anzeige gerade ausgeblendet", "display hidden right now", "affichage masqué")
			elseif tAuraShown(tFrame) then
				tRank = 3
				tText = tName .. ", " .. Sku.deEn("aktiv", "active", "actif")
				local tTimer = tTimerText(tFrame)
				if tTimer then
					tText = tText .. ", " .. tTimer
				elseif C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
					tText = tText .. ", " .. L["not readable in combat"]
				end
				local tStacks = tStacksText(tFrame)
				if tStacks then tText = tText .. ", " .. tStacks end
			else
				tRank = 2
				tText = tName .. " " .. Sku.deEn("fehlt", "missing", "manque")
			end
			tRead[#tRead + 1] = { name = tName, text = tText, rank = tRank, id = tCooldownId(tFrame) }
		end
	end
	return tRead
end

-- Whether this module says it when the aura goes: switched on, and an item frame on screen watches it. Other
-- announcements of the same aura on the player (hotWatch.lua) stay quiet then.
function AuraEnd:Announces(aName)
	if not (SkuCore:IsModuleEnabled("AuraEnd") and AuraEnd:IsViewerEnabled() and AuraEnd:IsOn(aName, "missing")) then
		return false
	end
	for _, tEntry in ipairs(tReadFrames()) do
		if tEntry.name == aName and tEntry.rank >= 2 then return true end
	end
	return false
end

-- Per cooldownID what its entry reads right now ({ text, rank }), for the menu "Meine Auren".
function AuraEnd:GetStatesById()
	local tStates = {}
	for _, tEntry in ipairs(tReadFrames()) do
		if tEntry.id and (not tStates[tEntry.id] or tEntry.rank > tStates[tEntry.id].rank) then
			tStates[tEntry.id] = tEntry
		end
	end
	return tStates
end

-- What the tracked auras read right now, one line per name; of two entries with one name the one that says most wins.
function AuraEnd:GetTrackedTexts()
	local tNames, tLines = {}, {}
	for _, tEntry in ipairs(tReadFrames()) do
		if not tLines[tEntry.name] then
			tNames[#tNames + 1] = tEntry.name
			tLines[tEntry.name] = tEntry
		elseif tEntry.rank > tLines[tEntry.name].rank then
			tLines[tEntry.name] = tEntry
		end
	end
	local tTexts = {}
	for _, tName in ipairs(tNames) do
		tTexts[#tTexts + 1] = tLines[tName].text
	end
	return tTexts
end

function AuraEnd:SpeakTracked()
	if not SkuCore:IsModuleEnabled("AuraEnd") then return end
	local tTexts = AuraEnd:GetTrackedTexts()
	if #tTexts == 0 then
		tTexts[1] = Sku.deEn("Keine verfolgten Auren im Cooldown Manager", "No tracked auras in the cooldown manager", "Aucune aura suivie dans le gestionnaire de recharge")
	end
	SkuOptions.Voice:OutputStringBTtts(table.concat(tTexts, ". "), true, true, 0.2)
end
