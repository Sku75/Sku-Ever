---------------------------------------------------------------------------------------------------------------------------------------
-- Announcement when the player's heal over time on a group member is gone, in combat, on WoW Forever.
-- In combat the aura APIs refuse addons, but a tooltip of one's own, filled with one aura by index
-- (GameTooltip:SetUnitAura, filter HELPFUL|PLAYER), is allowed and its line count stays plain (measured 2026-11-30 on
-- the player; idea: WowVision, retail/groupHealth/dispel.lua, used with the author's permission). So the player's own
-- buffs on a unit can be counted, not named. Which spell it is comes from the player's own cast, whose id stays
-- readable: the unit the cast was aimed at (its name, where the game says it), else the unit whose count rises right
-- after the cast, gets it noted. A falling count on that unit is the noted spell that is gone.
-- Said with the member's Sku number only, never a name.
-- A spell on the player that "Meine Auren" (auraEnd.lua) already announces is left to it.
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local HotWatch = SkuCore:NewModule("HotWatch")
SkuCore.HotWatch = HotWatch

SkuCore:RegisterToggleableModule("HotWatch", function()
	return Sku.deEn("HoT-Ansage", "Heal over time announcement", "Annonce des soins sur la durée")
end)

-- first rank of each spell (higher ranks share the name) and its duration in seconds; breaks: it can end early by itself
local SPELLS = {
	{ id = 774, duration = 12 },		-- Rejuvenation
	{ id = 8936, duration = 21 },		-- Regrowth
	{ id = 139, duration = 15 },		-- Renew
	{ id = 17, duration = 30, breaks = true },	-- Power Word: Shield: unnoted, its breaking would sound like a heal ending
}
local TICK_SECONDS = 0.2
-- how long after a cast a rising count still belongs to it
local RISE_SECONDS = 1.5
-- a drop this close to a spell's end is that spell
local END_SECONDS = 1.5
-- a spell this long past its end is forgotten without a word (the unit was out of sight when it ran out)
local STALE_SECONDS = 5
local MAX_INDEX = 40
local TIP = "SkuHotWatchTooltip"

-- per member GUID: { count = last reading, spells = { [spell name] = { expires, breaks } } }
local gUnits = {}
local gCast = nil		-- the cast waiting for its unit
local gTicker = nil
local gEventFrame = nil
local gTip = nil

local function tPlain(aValue)
	return aValue ~= nil and not Sku.IsSecret(aValue)
end

local function tSpell(aSpellId)
	if not tPlain(aSpellId) then return nil end
	local tName = C_Spell.GetSpellName(aSpellId)
	if not tName then return nil end
	for _, tEntry in ipairs(SPELLS) do
		if C_Spell.GetSpellName(tEntry.id) == tName then
			return { name = tName, duration = tEntry.duration, breaks = tEntry.breaks }
		end
	end
	return nil
end

-- the player and the other group members
local function tUnitList()
	local tList = { "player" }
	if IsInRaid() then
		for x = 1, 40 do
			local tUnit = "raid" .. x
			if UnitExists(tUnit) then
				local tSame = UnitIsUnit(tUnit, "player")
				if tPlain(tSame) and tSame == false then tList[#tList + 1] = tUnit end
			end
		end
	elseif IsInGroup() then
		for x = 1, 4 do
			if UnitExists("party" .. x) then tList[#tList + 1] = "party" .. x end
		end
	end
	return tList
end

-- how many buffs of the player's are on the unit; nil: cannot be said
local function tCount(aUnit)
	if not gTip then gTip = CreateFrame("GameTooltip", TIP, UIParent, "GameTooltipTemplate") end
	for x = 1, MAX_INDEX do
		gTip:ClearLines()
		gTip:SetOwner(UIParent, "ANCHOR_NONE")
		-- pcall: the game may refuse a unit, which only means "cannot be said"
		if not pcall(gTip.SetUnitAura, gTip, aUnit, x, "HELPFUL|PLAYER") then return nil end
		local tLines = gTip:NumLines()
		if Sku.IsSecret(tLines) then return nil end
		if tLines == 0 then return x - 1 end
	end
	return MAX_INDEX
end

local function tReadable(aUnit)
	return aUnit == "player" or (UnitIsConnected(aUnit) and UnitIsVisible(aUnit))
end

local function tNote(aGuid, aCount, aSpell)
	local tState = gUnits[aGuid]
	if not tState then
		tState = { spells = {} }
		gUnits[aGuid] = tState
	end
	tState.count = aCount or tState.count
	tState.spells[aSpell.name] = { expires = GetTime() + aSpell.duration, breaks = aSpell.breaks }
end

-- which of the noted spells a falling count means: one at its end, else one that can break, else the nearest end
local function tTakeGone(aSpells, aNow)
	local tBest, tBestRank, tBestAway
	for tName, tEntry in pairs(aSpells) do
		local tAway = math.abs(tEntry.expires - aNow)
		local tRank = tAway <= END_SECONDS and 1 or (tEntry.breaks and 2 or 3)
		if not tBest or tRank < tBestRank or (tRank == tBestRank and tAway < tBestAway) then
			tBest, tBestRank, tBestAway = tName, tRank, tAway
		end
	end
	if tBest then aSpells[tBest] = nil end
	return tBest
end

local function tSayGone(aSpellName, aUnit)
	local tNumber = SkuCore.Monitor and SkuCore.Monitor.GroupMemberNumber and SkuCore.Monitor.GroupMemberNumber(aUnit)
	local tText = aSpellName .. " " .. Sku.deEn("weg", "gone", "terminé") .. ", "
		.. (tNumber and tostring(tNumber) or Sku.deEn("Gruppenmitglied", "group member", "membre du groupe"))
	dprint("hotWatch", tText)
	SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
end

-- the waiting cast goes to the unit whose count rose
local function tFindRise(aUnits, aNow)
	for _, tUnit in ipairs(aUnits) do
		local tGuid = Sku.SafeGUID(tUnit)
		local tBefore = tGuid and gCast.before[tGuid]
		if tBefore and tReadable(tUnit) then
			local tNow = tCount(tUnit)
			if tNow and tNow > tBefore then
				tNote(tGuid, tNow, gCast.spell)
				gCast = nil
				return
			end
		end
	end
	if aNow > gCast.deadline then
		-- no count rose: a renewal. Without a target name it is clear only if one unit has this spell.
		local tOnly, tHow = nil, 0
		for tGuid, tState in pairs(gUnits) do
			if tState.spells[gCast.spell.name] then tOnly, tHow = tGuid, tHow + 1 end
		end
		if tHow == 1 then tNote(tOnly, nil, gCast.spell) end
		gCast = nil
	end
end

local function tTick()
	if not gCast and not next(gUnits) then return end
	local tNow = GetTime()
	local tUnits = tUnitList()
	if gCast and gCast.deadline then tFindRise(tUnits, tNow) end

	local tMembers = {}
	for _, tUnit in ipairs(tUnits) do
		local tGuid = Sku.SafeGUID(tUnit)
		local tState = tGuid and gUnits[tGuid]
		if tGuid then tMembers[tGuid] = true end
		if tState then
			if UnitIsDeadOrGhost(tUnit) then
				gUnits[tGuid] = nil
			elseif tReadable(tUnit) then
				for tName, tEntry in pairs(tState.spells) do
					if tNow - tEntry.expires > STALE_SECONDS then tState.spells[tName] = nil end
				end
				local tNowCount = tCount(tUnit)
				if tNowCount then
					if tState.count and tNowCount < tState.count then
						for _ = 1, tState.count - tNowCount do
							local tGone = tTakeGone(tState.spells, tNow)
							-- on the player "Meine Auren" may watch the same spell: said once, there
							local tSaidThere = tUnit == "player" and SkuCore.AuraEnd and SkuCore.AuraEnd:Announces(tGone)
							if tGone and InCombatLockdown() and not tSaidThere then tSayGone(tGone, tUnit) end
						end
					end
					tState.count = tNowCount
				end
				if not next(tState.spells) then gUnits[tGuid] = nil end
			end
		end
	end
	for tGuid in pairs(gUnits) do
		if not tMembers[tGuid] then gUnits[tGuid] = nil end
	end
end

-- SENT (cast on its way, nothing applied yet): remember the counts and the target
local function tOnSent(aTargetName, aSpell)
	gCast = { spell = aSpell, before = {} }
	for _, tUnit in ipairs(tUnitList()) do
		local tGuid = Sku.SafeGUID(tUnit)
		if tGuid and tReadable(tUnit) then
			gCast.before[tGuid] = tCount(tUnit)
			if tPlain(aTargetName) and aTargetName ~= "" then
				local tName = Sku.SafeName(tUnit)
				-- the event gives other realms as "Name-Realm"
				if tName and (aTargetName == tName or aTargetName:match("^([^%-]+)%-") == tName) then
					gCast.target = tGuid
				end
			end
		end
	end
end

local function tOnEvent(_, aEvent, aUnit, aSecond, aThird, aFourth)
	-- SENT: unit, target, castGUID, spellID; SUCCEEDED: unit, castGUID, spellID
	if aEvent == "UNIT_SPELLCAST_SENT" then
		local tFound = tSpell(aFourth)
		if tFound then tOnSent(aSecond, tFound) end
		return
	end
	local tFound = tSpell(aThird)
	if not tFound or not gCast or gCast.spell.name ~= tFound.name then return end
	if gCast.target then
		tNote(gCast.target, gCast.before[gCast.target], tFound)
		gCast = nil
	else
		gCast.deadline = GetTime() + RISE_SECONDS
	end
end

function HotWatch:OnEnable()
	gUnits, gCast = {}, nil
	if not gEventFrame then
		gEventFrame = CreateFrame("Frame")
		gEventFrame:SetScript("OnEvent", tOnEvent)
	end
	gEventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	gEventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	if not gTicker then
		gTicker = C_Timer.NewTicker(TICK_SECONDS, tTick)
	end
end

function HotWatch:OnDisable()
	if gEventFrame then gEventFrame:UnregisterAllEvents() end
	if gTicker then
		gTicker:Cancel()
		gTicker = nil
	end
	gUnits, gCast = {}, nil
end
