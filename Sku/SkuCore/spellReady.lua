---------------------------------------------------------------------------------------------------------------------------------------
-- "Spell ready again" on WoW Forever: says when the cooldown of a watched spell or equipped item is over.
-- In combat the cooldown times are secret, but a spell's cooldown info keeps two plain facts: isActive, and isOnGCD,
-- which can only be trusted while SPELL_UPDATE_COOLDOWN is handled and is true when only the global cooldown runs. The
-- client sends no event when a cooldown ends, so the plain flag is polled. Another action can lock a spell for a moment
-- (a wand shot) without the global cooldown's mark: such a cooldown counts only if the player has just cast the spell,
-- or it lasts longer than a lockout.
-- A spell is announced only after the player has cast it: spells can share a cooldown (using one also locks the other),
-- and a spell that was not used must stay silent.
-- Idea and these facts: WowVision (retail/monitors/SpellCooldownMonitor.lua), used with the author's permission.
-- Which spells are watched, and with which sounds, is set in the menu (cooldownManagerForever.lua) and stored through
-- AuraEnd's settings under the state "ready". Not covered: items that are only known as a cooldown category (potions).
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local SpellReady = {}
SkuCore.SpellReady = SpellReady

local TICK_SECONDS = 0.2
local LOCKOUT_SECONDS = 2

-- per watched name: cooling (nil until first read), gcdOnly, since, castAt
local gState = {}
local gTicker = nil
local gSlotByLabel = nil
-- spells the player has cast and whose cooldown is not announced yet; kept over loading screens
local gUsed = {}

local function tSlotOf(aName)
	if not gSlotByLabel then
		gSlotByLabel = {}
		for tSlot = 1, 19 do
			gSlotByLabel[SkuCore.AuraEnd:SlotLabel(tSlot)] = tSlot
		end
	end
	return gSlotByLabel[aName]
end

local function tStateOf(aName)
	local tState = gState[aName]
	if not tState then
		tState = {}
		gState[aName] = tState
	end
	return tState
end

local function tWatched()
	return SkuSettings:Sub("SkuCore").spellReadyOn or {}
end

-- The cooldown now: active (true/false, nil: nothing can be said) and its length if it is readable.
local function tRead(aName)
	local tSlot = tSlotOf(aName)
	if tSlot then
		local tStart, tDuration, tEnable = GetInventoryItemCooldown("player", tSlot)
		if tStart == nil or Sku.IsSecret(tStart) or Sku.IsSecret(tDuration) or Sku.IsSecret(tEnable) then return nil end
		return tEnable ~= 0 and tDuration > LOCKOUT_SECONDS and tStart + tDuration > GetTime(), tDuration
	end
	-- by name: that is the highest rank the character knows
	local tInfo = C_Spell.GetSpellCooldown(aName)
	if not tInfo or Sku.IsSecret(tInfo.isActive) then return nil end
	return tInfo.isActive == true, tInfo.duration
end

local function tEvaluate(aName)
	local tState = tStateOf(aName)
	local tActive, tDuration = tRead(aName)
	if tActive == nil then return end

	local tCooling = tState.cooling
	if not tActive then
		tState.since, tState.gcdOnly = nil, false
		tCooling = false
	elseif tState.gcdOnly then
		-- a cast that only started the global cooldown says nothing about what comes later
		tState.castAt = nil
		tCooling = false
	elseif not tCooling then
		local tNow = GetTime()
		tState.since = tState.since or tNow
		if tState.castAt and tNow - tState.castAt <= LOCKOUT_SECONDS then
			tCooling = true
		elseif tDuration ~= nil and not Sku.IsSecret(tDuration) then
			tCooling = tDuration > LOCKOUT_SECONDS
		else
			tCooling = tNow - tState.since >= LOCKOUT_SECONDS
		end
	end

	-- equipped items have no cast of their own to go by
	if tCooling and not gUsed[aName] and not tSlotOf(aName) then
		tCooling = false
	end

	local tWas = tState.cooling
	tState.cooling = tCooling and true or false
	if tWas and not tState.cooling then
		tState.castAt, tState.since = nil, nil
		gUsed[aName] = nil
		SkuCore.AuraEnd:Announce(aName, "ready")
	end
end

local function tTick()
	local tOn = tWatched()
	for tName in pairs(gState) do
		if not tOn[tName] then gState[tName] = nil end
	end
	for tName, tIsOn in pairs(tOn) do
		if tIsOn then tEvaluate(tName) end
	end
end

local function tOnEvent(_, aEvent, aUnit, _, aSpellId)
	if aEvent == "PLAYER_ENTERING_WORLD" then
		gState = {}
		if not gTicker then
			gTicker = C_Timer.NewTicker(TICK_SECONDS, tTick)
		end
		return
	end
	if not gTicker then return end
	if aEvent == "UNIT_SPELLCAST_SUCCEEDED" then
		if aSpellId == nil or Sku.IsSecret(aSpellId) then return end
		local tName = C_Spell.GetSpellName(aSpellId)
		-- only noted: whether this is more than the global cooldown says the cooldown event
		if tName and tWatched()[tName] then
			tStateOf(tName).castAt = GetTime()
			gUsed[tName] = true
		end
		return
	end
	-- SPELL_UPDATE_COOLDOWN: the only moment isOnGCD can be trusted
	for tName, tIsOn in pairs(tWatched()) do
		if tIsOn and not tSlotOf(tName) then
			local tInfo = C_Spell.GetSpellCooldown(tName)
			if tInfo and not Sku.IsSecret(tInfo.isActive) and not Sku.IsSecret(tInfo.isOnGCD) then
				tStateOf(tName).gcdOnly = tInfo.isActive == true and tInfo.isOnGCD == true
			end
			tEvaluate(tName)
		end
	end
end

local tFrame = CreateFrame("Frame")
tFrame:SetScript("OnEvent", tOnEvent)
tFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
tFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
tFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
