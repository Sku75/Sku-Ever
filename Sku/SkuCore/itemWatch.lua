---------------------------------------------------------------------------------------------------------------------------------------
-- Items, on WoW Forever: says when a buff from food, an elixir, a flask or another consumable is gone from the player,
-- and when a potion can be used again.
-- A buff counts as one from an item if it is the food buff ("Well Fed") or its spell is the use spell of a consumable
-- that has been in the bags, and it lasts a minute or longer. Aura values are secret in combat, so a buff that runs
-- out during a fight is said right after it. Item cooldowns are asked directly (C_Item.GetItemCooldown, not marked
-- secret in Blizzard's documentation).
-- The settings are AuraEnd's, under the states "itembuff" and "potion" (menu: cooldownManagerForever.lua).
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local ItemWatch = {}
SkuCore.ItemWatch = ItemWatch

ItemWatch.BUFFS = "itemBuffs"
ItemWatch.POTIONS = "potions"

local TICK_SECONDS = 1
local MIN_BUFF_SECONDS = 60
local MIN_COOLDOWN_SECONDS = 2
local QUIET_SECONDS = 5
local CONSUMABLE_CLASS = 0
local POTION_SUBCLASS = 1
local WELL_FED_SPELL = 19705
local BACKPACK, LAST_BAG = 0, 4

-- the potions that have been in the bags (item ids): the last one drunk still tells the cooldown
local gPotions = {}
local gBuffs = nil		-- the item buffs seen at the last readable look, as a set of names
local gCooling = false
local gQuietUntil = 0
local gTicker = nil

local function tPlain(aValue)
	return aValue ~= nil and not Sku.IsSecret(aValue)
end

-- use spells of consumables, remembered per character
local function tItemSpells()
	local tDb = SkuSettings:Sub("SkuCore", nil, "char")
	tDb.itemBuffSpells = tDb.itemBuffSpells or {}
	return tDb.itemBuffSpells
end

local function tScanBags()
	local tSpells = tItemSpells()
	for tBag = BACKPACK, LAST_BAG do
		for tSlot = 1, (C_Container.GetContainerNumSlots(tBag) or 0) do
			local tItemId = C_Container.GetContainerItemID(tBag, tSlot)
			if tPlain(tItemId) then
				local _, _, _, _, _, tClass, tSubClass = C_Item.GetItemInfoInstant(tItemId)
				if tClass == CONSUMABLE_CLASS then
					-- nil while the client has not loaded the item yet: the next scan gets it
					local _, tSpellId = C_Item.GetItemSpell(tItemId)
					if tPlain(tSpellId) then tSpells[tSpellId] = true end
					if tSubClass == POTION_SUBCLASS then gPotions[tItemId] = true end
				end
			end
		end
	end
end

local function tIsWellFed(aName)
	return aName == C_Spell.GetSpellName(WELL_FED_SPELL) or aName == Sku.deEn("Satt", "Well Fed", "Bien nourri")
end

-- the item buffs on the player as a set of names; nil: something is secret, nothing can be said
local function tReadBuffs()
	local tSpells = tItemSpells()
	local tNames = {}
	for x = 1, 80 do
		local tAura = C_UnitAuras.GetAuraDataByIndex("player", x, "HELPFUL")
		if tAura == nil then break end
		if Sku.IsSecret(tAura) or Sku.IsSecret(tAura.name) or Sku.IsSecret(tAura.spellId) or Sku.IsSecret(tAura.duration) then
			return nil
		end
		if tAura.name and (tAura.duration or 0) >= MIN_BUFF_SECONDS
			and (tSpells[tAura.spellId] or tIsWellFed(tAura.name)) then
			tNames[tAura.name] = true
		end
	end
	return tNames
end

local function tCheckBuffs()
	if InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return end
	-- death takes the buffs: said once the player is alive again
	if UnitIsDeadOrGhost("player") then return end
	local tNow = tReadBuffs()
	if not tNow then return end
	local tGone = {}
	for tName in pairs(gBuffs or {}) do
		if not tNow[tName] then tGone[#tGone + 1] = tName end
	end
	gBuffs = tNow
	table.sort(tGone)
	for _, tName in ipairs(tGone) do
		SkuCore.AuraEnd:Announce(ItemWatch.BUFFS, "itembuff", tName)
	end
end

local function tCheckPotions()
	local tCooling, tKnown = false, false
	for tItemId in pairs(gPotions) do
		local tStart, tDuration, tEnable = C_Item.GetItemCooldown(tItemId)
		if tPlain(tStart) and tPlain(tDuration) and tPlain(tEnable) then
			tKnown = true
			if tEnable == false or tEnable == 0 then
				-- used, the cooldown has not started yet
				if tStart > 0 then tCooling = true end
			elseif tDuration > MIN_COOLDOWN_SECONDS and tStart + tDuration > GetTime() then
				tCooling = true
			end
		end
	end
	if not tKnown then return end
	local tWas = gCooling
	gCooling = tCooling
	if tWas and not tCooling then
		SkuCore.AuraEnd:Announce(ItemWatch.POTIONS, "potion", Sku.deEn("Trank", "Potion", "Potion"))
	end
end

local function tTick()
	if GetTime() < gQuietUntil then return end
	tCheckBuffs()
	tCheckPotions()
end

local function tOnEvent(_, aEvent)
	if aEvent == "PLAYER_ENTERING_WORLD" then
		gQuietUntil = GetTime() + QUIET_SECONDS
		if not gTicker then
			gTicker = C_Timer.NewTicker(TICK_SECONDS, tTick)
		end
	end
	if gTicker then tScanBags() end
end

local tFrame = CreateFrame("Frame")
tFrame:SetScript("OnEvent", tOnEvent)
tFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
tFrame:RegisterEvent("BAG_UPDATE_DELAYED")
