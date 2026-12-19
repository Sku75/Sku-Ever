---------------------------------------------------------------------------------------------------------------------------------------
-- Announcement when the player gains a buff (campfire, food, progress buffs ...), on WoW Forever.
-- No addon may register COMBAT_LOG_EVENT_UNFILTERED there, so the combat log route (SkuChat, SPELL_AURA_APPLIED) never
-- arrives and there was no announcement when a buff was gained. UNIT_AURA is evaluated instead (addedAuras). The
-- feature is off until the player switches it on in the features menu: it speaks every buff gained out of combat,
-- mounts, forms and aspects included.
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local L = Sku.L

local BuffAnnounce = SkuCore:NewModule("BuffAnnounce")
SkuCore.BuffAnnounce = BuffAnnounce

SkuCore:RegisterToggleableModule("BuffAnnounce", function()
	return L["Buff announcements"]
end, nil, true)

-- Campfire: after about a minute sitting at a campfire, "Welcoming Campfire" (1229739) turns into "Camp Benefits"
-- (1229741, Wowhead Forever). That one is always announced, also with the buff announcements switched off; the general
-- announcement leaves it out so it is not said twice. [07.12.2026]
local CAMP_BENEFITS_SPELL_ID = 1229741

-- The same buff is not announced more often than every 20 seconds (standing near a campfire switches it on repeatedly).
local MIN_REPEAT_SECONDS = 20
local gLastSpoken = {}

-- Buffs a shaman totem puts on the party come and go with every totem set and every step in or out of its range and
-- were too much, so they are left out. Aura spell ids of all vanilla ranks: SkuDB/assets/Era/spells.lua (the "<X>"
-- aura next to each "<X> Totem" rank); Grace of Air, Windwall, Tranquil Air and Mana Tide ranks 2-3 are missing
-- there and are taken from Wowhead Classic.
local tTotemAuras = {}
for _, tSpellId in ipairs({
	8076, 8162, 8163, 10441, 25362,         -- Strength of Earth
	8072, 8156, 8157, 10403, 10404, 10405,  -- Stoneskin
	8836, 10626, 25360,                     -- Grace of Air
	15108, 15109, 15110,                    -- Windwall
	25909,                                  -- Tranquil Air
	5672, 6371, 6372, 10460, 10461,         -- Healing Stream
	5677, 10491, 10493, 10494,              -- Mana Spring
	16191, 17355, 17360,                    -- Mana Tide
	8185, 10534, 10535,                     -- Fire Resistance
	8182, 10476, 10477,                     -- Frost Resistance
	10596, 10598, 10599,                    -- Nature Resistance
}) do
	tTotemAuras[tSpellId] = true
end

-- a plain frame: RegisterUnitEvent lets the game send only the player's UNIT_AURA, AceEvent would get every unit's
local tEventFrame = CreateFrame("Frame")

function BuffAnnounce:OnEnable()
	if Sku.IsEventValid("UNIT_AURA") then
		tEventFrame:RegisterUnitEvent("UNIT_AURA", "player")
	end
end

function BuffAnnounce:OnDisable()
	tEventFrame:UnregisterAllEvents()
end

local function tDurationText(aDuration)
	if type(aDuration) ~= "number" or aDuration <= 0 then return "" end
	if aDuration >= 3600 then
		return ", " .. math.floor(aDuration / 3600 + 0.5) .. L[" Stunden"]
	elseif aDuration >= 60 then
		return ", " .. math.floor(aDuration / 60 + 0.5) .. L[" Minuten"]
	end
	return ", " .. math.floor(aDuration + 0.5) .. L[" Sekunden"]
end

-- Food buff "Well Fed" (German "Satt"): many spell ids, one per food strength, so it is recognised by its name. 19705
-- is one of them and gives the name in the client language. Always announced, like the campfire. [14.12.2026]
local tWellFedNames = { ["Well Fed"] = true, ["Satt"] = true }
local function tIsWellFed(aName)
	if Sku.IsSecret(aName) or type(aName) ~= "string" then return false end
	if tWellFedNames[aName] then return true end
	return C_Spell ~= nil and C_Spell.GetSpellName ~= nil and C_Spell.GetSpellName(19705) == aName
end

local function tOnUnitAura(aFrame, aEvent, aUnit, aInfo)
	if type(aInfo) ~= "table" then return end
	-- In combat even isFullUpdate can be secret; testing it would throw.
	if Sku.IsSecret(aInfo.isFullUpdate) or aInfo.isFullUpdate then return end
	local tAdded = aInfo.addedAuras
	if type(tAdded) ~= "table" then return end

	local tNow = GetTime()
	for _, tAura in ipairs(tAdded) do
		-- In combat aura values can be secret: such entries are skipped.
		if not (Sku.IsSecret(tAura.name) or Sku.IsSecret(tAura.isHelpful) or Sku.IsSecret(tAura.spellId)) then
			-- Improved Rested bonus (1229451): the game marks it as harmful, but it is a buff.
			local tIsBuff = (tAura.isHelpful == true or tAura.spellId == 1229451) and tAura.spellId ~= CAMP_BENEFITS_SPELL_ID
				and tAura.spellId ~= 1229739 and tAura.spellId ~= 1289723 -- campfire in reach: own announcement below
			local tName = tAura.name
			if tIsBuff and not tTotemAuras[tAura.spellId] and not tIsWellFed(tName)
					and not (BuffAnnounce_IsRestBuff and BuffAnnounce_IsRestBuff(tName)) and type(tName) == "string" and tName ~= "" then
				local tKey = tAura.spellId or tName
				if not (gLastSpoken[tKey] and (tNow - gLastSpoken[tKey]) < MIN_REPEAT_SECONDS) then
					gLastSpoken[tKey] = tNow
					local tText = L["Buff gained"] .. ": " .. tName
					if not Sku.IsSecret(tAura.duration) then
						tText = tText .. tDurationText(tAura.duration)
					end
					dprint("buffAnnounce", tText)
					SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
				end
			end
		end
	end
end
tEventFrame:SetScript("OnEvent", tOnUnitAura)

-- Campfire: announced on its own frame, independent of the buff announcement switch.
local gCampSpokenAt = 0
local tCampFrame = CreateFrame("Frame")
if Sku.IsEventValid("UNIT_AURA") then
	tCampFrame:RegisterUnitEvent("UNIT_AURA", "player")
end
tCampFrame:SetScript("OnEvent", function(aFrame, aEvent, aUnit, aInfo)
	if type(aInfo) ~= "table" then return end
	if Sku.IsSecret(aInfo.isFullUpdate) or aInfo.isFullUpdate then return end
	local tAdded = aInfo.addedAuras
	if type(tAdded) ~= "table" then return end
	for _, tAura in ipairs(tAdded) do
		if not Sku.IsSecret(tAura.spellId) and tAura.spellId == CAMP_BENEFITS_SPELL_ID then
			local tNow = GetTime()
			if tNow - gCampSpokenAt >= 60 then
				gCampSpokenAt = tNow
				local tText = Sku.deEn("Lagerfeuer-Buff erhalten", "Campfire buff gained", "Bonus du feu de camp obtenu")
				if not Sku.IsSecret(tAura.name) and type(tAura.name) == "string" and tAura.name ~= "" then
					tText = tText .. ": " .. tAura.name
				end
				dprint("campfireBuff", tText)
				SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
			end
			return
		end
	end
end)

-- Well Fed: new buff, or eating again while it is still running (then the client only reports an update).
local gWellFedSpokenAt = 0
local function tSayWellFed(aAura)
	if type(aAura) ~= "table" or not tIsWellFed(aAura.name) then return end
	local tNow = GetTime()
	if tNow - gWellFedSpokenAt < MIN_REPEAT_SECONDS then return end
	gWellFedSpokenAt = tNow
	local tText = Sku.deEn("Satt-Buff erhalten", "Well Fed buff gained", "Bonus Bien nourri obtenu")
	if not Sku.IsSecret(aAura.duration) then
		tText = tText .. tDurationText(aAura.duration)
	end
	dprint("wellFedBuff", tText)
	SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
end

local tWellFedFrame = CreateFrame("Frame")
if Sku.IsEventValid("UNIT_AURA") then
	tWellFedFrame:RegisterUnitEvent("UNIT_AURA", "player")
end
tWellFedFrame:SetScript("OnEvent", function(aFrame, aEvent, aUnit, aInfo)
	if type(aInfo) ~= "table" then return end
	if Sku.IsSecret(aInfo.isFullUpdate) or aInfo.isFullUpdate then return end
	if type(aInfo.addedAuras) == "table" then
		for _, tAura in ipairs(aInfo.addedAuras) do
			tSayWellFed(tAura)
		end
	end
	if type(aInfo.updatedAuraInstanceIDs) == "table" and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
		and not InCombatLockdown() then
		for _, tId in ipairs(aInfo.updatedAuraInstanceIDs) do
			if not Sku.IsSecret(tId) then
				tSayWellFed(C_UnitAuras.GetAuraDataByAuraInstanceID("player", tId))
			end
		end
	end
end)

-- Campfire in reach: "Welcoming Campfire" (1229739, at NPC fires 1289723) is put on the player at a fire, before the
-- camp benefits (spell data: 20 yards). Always announced, so the player knows that sitting down pays off. It runs for
-- one minute only and may come back right away while the player stays at the fire, so it is announced again only
-- after it was gone for a while. [16.12.2026]
local tCampNearSpells = { [1229739] = true, [1289723] = true }
local CAMP_NEAR_GONE_SECONDS = 15
local gCampNearIds = {}
local gCampNearGoneAt, gCampNearSpokenAt = 0, 0

local tCampNearFrame = CreateFrame("Frame")
if Sku.IsEventValid("UNIT_AURA") then
	tCampNearFrame:RegisterUnitEvent("UNIT_AURA", "player")
end
tCampNearFrame:SetScript("OnEvent", function(aFrame, aEvent, aUnit, aInfo)
	if type(aInfo) ~= "table" then return end
	if Sku.IsSecret(aInfo.isFullUpdate) then return end
	-- after a full update (zoning) the old instance ids are worthless
	if aInfo.isFullUpdate then gCampNearIds = {} return end
	local tNow = GetTime()

	if type(aInfo.removedAuraInstanceIDs) == "table" then
		for _, tId in ipairs(aInfo.removedAuraInstanceIDs) do
			if not Sku.IsSecret(tId) and gCampNearIds[tId] then
				gCampNearIds[tId] = nil
				gCampNearGoneAt = tNow
				dprint("campfireNear", "gone")
			end
		end
	end

	if type(aInfo.addedAuras) ~= "table" then return end
	for _, tAura in ipairs(aInfo.addedAuras) do
		if not Sku.IsSecret(tAura.spellId) and tCampNearSpells[tAura.spellId] then
			if not Sku.IsSecret(tAura.auraInstanceID) and tAura.auraInstanceID then
				gCampNearIds[tAura.auraInstanceID] = true
			end
			dprint("campfireNear", "added", tAura.spellId)
			if tNow - gCampNearGoneAt >= CAMP_NEAR_GONE_SECONDS and tNow - gCampNearSpokenAt >= MIN_REPEAT_SECONDS then
				gCampNearSpokenAt = tNow
				local tText = Sku.deEn("Lagerfeuer in Reichweite, hinsetzen", "Campfire in reach, sit down",
					"Feu de camp à portée, asseyez-vous")
				SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
			end
			return
		end
	end
end)

-- Cozy Sleeping Bag: resting in it gives "Well-Rested" (German "Gut erholt"), one buff that grows from 1 to 3 percent
-- experience, one step per minute. Each step is announced. No spell id is known, so the buff is recognised by its
-- name; the percentage is read from its tooltip, else from the aura values. The same percentage is announced again
-- only when the buff was renewed (end time moved by more than 5 minutes). [16.12.2026]
local tRestNames = { ["Well-Rested"] = true, ["Well Rested"] = true, ["Gut erholt"] = true }
local REST_RENEW_SECONDS = 300
local gRestPercent, gRestExpires = 0, 0

function BuffAnnounce_IsRestBuff(aName)
	return not Sku.IsSecret(aName) and type(aName) == "string" and tRestNames[aName] == true
end

local function tRestPercent(aAura)
	if C_TooltipInfo and C_TooltipInfo.GetUnitBuffByAuraInstanceID and not Sku.IsSecret(aAura.auraInstanceID) then
		local tData = C_TooltipInfo.GetUnitBuffByAuraInstanceID("player", aAura.auraInstanceID)
		for _, tLine in ipairs(type(tData) == "table" and tData.lines or {}) do
			if not Sku.IsSecret(tLine.leftText) and type(tLine.leftText) == "string" then
				local tPercent = tonumber(tLine.leftText:match("(%d+)%s*%%"))
				if tPercent then return tPercent end
			end
		end
	end
	local tPoint = type(aAura.points) == "table" and aAura.points[1]
	if tPoint and not Sku.IsSecret(tPoint) and tPoint >= 1 and tPoint <= 3 then return tPoint end
	if not Sku.IsSecret(aAura.applications) and type(aAura.applications) == "number" and aAura.applications >= 1 then
		return aAura.applications
	end
	return 1
end

-- aSilent: only remember the current state (login, zoning)
-- The game can hide auras out of combat too (encounter, instance restrictions), and reading a hidden one raises an error
-- for addons. So it is asked first; while anything stays unread, the remembered state is kept.
local function tCheckRest(aSilent)
	if InCombatLockdown() or not (C_UnitAuras and C_UnitAuras.GetBuffDataByIndex) then return end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end
	local tHidden = false
	for i = 1, 60 do
		local tAura
		if C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
			and C_Secrets.ShouldUnitAuraIndexBeSecret("player", i, "HELPFUL") then
			tHidden = true
		else
			tAura = C_UnitAuras.GetBuffDataByIndex("player", i)
			if not tAura then break end
		end
		if tAura and BuffAnnounce_IsRestBuff(tAura.name) then
			local tPercent = tRestPercent(tAura)
			local tExpires = (not Sku.IsSecret(tAura.expirationTime) and tAura.expirationTime) or 0
			local tNew = tPercent > gRestPercent or tExpires - gRestExpires > REST_RENEW_SECONDS
			if tNew and not aSilent then
				local tText = Sku.deEn("Schlafsack-Bonus " .. tPercent .. " Prozent",
					"Sleeping bag bonus " .. tPercent .. " percent", "Bonus du sac de couchage " .. tPercent .. " pour cent")
				dprint("sleepingBagBuff", tText, "applications", tAura.applications, "spellId", tAura.spellId)
				SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
			end
			gRestPercent, gRestExpires = tPercent, tExpires
			return
		end
	end
	if not tHidden then
		gRestPercent, gRestExpires = 0, 0
	end
end

local tRestFrame = CreateFrame("Frame")
if Sku.IsEventValid("UNIT_AURA") then
	tRestFrame:RegisterUnitEvent("UNIT_AURA", "player")
end
tRestFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
tRestFrame:SetScript("OnEvent", function(aFrame, aEvent, aUnit, aInfo)
	if aEvent == "PLAYER_ENTERING_WORLD" then
		C_Timer.After(2, function() tCheckRest(true) end)
		return
	end
	local tFull = type(aInfo) == "table" and not Sku.IsSecret(aInfo.isFullUpdate) and aInfo.isFullUpdate
	tCheckRest(tFull and true or false)
end)
