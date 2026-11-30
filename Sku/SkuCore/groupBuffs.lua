---------------------------------------------------------------------------------------------------------------------------------------
-- Announcement when a buff the player put on a group member is gone, on WoW Forever. Out of combat only: there the aura
-- values are open to addons, in combat they are secret. A buff that runs out during a fight is said right after it.
-- Only the player's own buffs (filter HELPFUL|PLAYER) that last a minute or longer count: shorter ones are heals over
-- time and shields, and auras without a duration (paladin auras, totems) come and go with the range.
-- The GUID of party and raid members is readable (secret only for units outside the group).
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local GroupBuffs = SkuCore:NewModule("GroupBuffs")
SkuCore.GroupBuffs = GroupBuffs

SkuCore:RegisterToggleableModule("GroupBuffs", function()
	return Sku.deEn("Gruppenbuff-Ansage", "Group buff announcement", "Annonce des améliorations de groupe")
end)

local TICK_SECONDS = 1
local MIN_DURATION = 60
-- right after a loading screen the auras of the others may not have arrived yet
local QUIET_SECONDS = 5
local MAX_AURAS = 80

-- per member GUID: the names of the player's buffs seen on it at the last readable look
local gMemory = {}
local gQuietUntil = 0
local gTicker = nil
local gEventFrame = nil

local function tSecretNow()
	return InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) or false
end

-- the other group members' unit tokens
local function tUnits()
	local tList = {}
	if IsInRaid() then
		for x = 1, 40 do
			local tUnit = "raid" .. x
			if UnitExists(tUnit) and not UnitIsUnit(tUnit, "player") then tList[#tList + 1] = tUnit end
		end
	elseif IsInGroup() then
		for x = 1, 4 do
			if UnitExists("party" .. x) then tList[#tList + 1] = "party" .. x end
		end
	end
	return tList
end

-- the number Sku uses for the member everywhere (the key that targets it); no names, as the player wishes
local function tMember(aUnit)
	local tNumber = SkuCore.Monitor and SkuCore.Monitor.GroupMemberNumber and SkuCore.Monitor.GroupMemberNumber(aUnit)
	return tNumber and tostring(tNumber) or Sku.deEn("Gruppenmitglied", "group member", "membre du groupe")
end

-- the player's long buffs on the unit as a set of names; nil: something is secret, nothing can be said
local function tBuffsOn(aUnit)
	local tNames = {}
	for x = 1, MAX_AURAS do
		local tAura = C_UnitAuras.GetAuraDataByIndex(aUnit, x, "HELPFUL|PLAYER")
		if tAura == nil then break end
		if Sku.IsSecret(tAura) or Sku.IsSecret(tAura.name) or Sku.IsSecret(tAura.duration) then return nil end
		if tAura.name and (tAura.duration or 0) >= MIN_DURATION then
			tNames[tAura.name] = true
		end
	end
	return tNames
end

local function tScan()
	if tSecretNow() or GetTime() < gQuietUntil then return end

	local tMembers = {}
	-- per buff name the members it is gone from, in the order found
	local tLostNames, tLostBy = {}, {}
	for _, tUnit in ipairs(tUnits()) do
		local tGuid = Sku.SafeGUID(tUnit)
		if tGuid then
			tMembers[tGuid] = true
			-- dead, offline or too far away: keep what was seen and look again later
			if UnitIsConnected(tUnit) and UnitIsVisible(tUnit) and not UnitIsDeadOrGhost(tUnit) then
				local tNow = tBuffsOn(tUnit)
				if tNow then
					local tBefore = gMemory[tGuid]
					if tBefore then
						-- a new buff of the player's on the same member: one was exchanged for another
						local tExchanged = false
						for tName in pairs(tNow) do
							if not tBefore[tName] then tExchanged = true end
						end
						if not tExchanged then
							for tName in pairs(tBefore) do
								if not tNow[tName] then
									if not tLostBy[tName] then
										tLostBy[tName] = {}
										tLostNames[#tLostNames + 1] = tName
									end
									table.insert(tLostBy[tName], tMember(tUnit))
								end
							end
						end
					end
					gMemory[tGuid] = tNow
				end
			end
		end
	end

	-- whoever left the group is forgotten
	for tGuid in pairs(gMemory) do
		if not tMembers[tGuid] then gMemory[tGuid] = nil end
	end

	if #tLostNames == 0 then return end
	table.sort(tLostNames)
	local tTexts = {}
	for _, tName in ipairs(tLostNames) do
		tTexts[#tTexts + 1] = tName .. " " .. Sku.deEn("fehlt bei ", "missing on ", "manque sur ") .. table.concat(tLostBy[tName], ", ")
	end
	local tText = table.concat(tTexts, ". ")
	dprint("groupBuffs", tText)
	SkuOptions.Voice:OutputStringBTtts(tText, false, true, 0.2)
end

local function tOnEvent()
	gQuietUntil = GetTime() + QUIET_SECONDS
end

function GroupBuffs:OnEnable()
	gMemory = {}
	gQuietUntil = GetTime() + QUIET_SECONDS
	if not gEventFrame then
		gEventFrame = CreateFrame("Frame")
		gEventFrame:SetScript("OnEvent", tOnEvent)
	end
	gEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	if not gTicker then
		gTicker = C_Timer.NewTicker(TICK_SECONDS, tScan)
	end
end

function GroupBuffs:OnDisable()
	if gEventFrame then gEventFrame:UnregisterAllEvents() end
	if gTicker then
		gTicker:Cancel()
		gTicker = nil
	end
	gMemory = {}
end
