---------------------------------------------------------------------------------------------------------------------------------------
-- Professions window on WoW Forever, built from the crafting API.
-- Forever uses Blizzard's new crafting window (Blizzard_Professions, ProfessionsFrame) for ALL professions, cooking,
-- first aid and fishing included. The old TradeSkillFrame/CraftFrame that SkuCore/LocalMenu.lua is built on do not exist
-- there. So the menu is built from C_TradeSkillUI without reading or clicking a single Blizzard widget:
--   GetBaseProfessionInfo              profession and level
--   GetFilteredRecipeIDs, GetRecipeInfo, GetCategoryInfo   recipes (learned ones only) and their categories
--   GetCraftableCount, GetRecipeSchematic                  how often a recipe can be made, reagents
--   GetRecipeRequirements, GetRecipeDescription            requirements and description
--   CraftRecipe, CraftEnchant, CraftSalvage                crafting
-- The layout is that of the old windows (SkuCore:AddResourceFilterToggle, AddRecipeCategories and RecipeListSignature
-- come from LocalMenu.lua): the filter "resources available", then the categories (foldable) with their recipes.
-- Every recipe has a submenu (create / create all); Shift-Down reads reagents, requirements, description and the
-- tooltip of the result item.
-- Not covered: recrafting and recipes with selectable reagent qualities.
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local L = Sku.L

local DIFFICULTY = {
	[Enum.TradeskillRelativeDifficulty.Optimal] = "optimal",
	[Enum.TradeskillRelativeDifficulty.Medium] = "medium",
	[Enum.TradeskillRelativeDifficulty.Easy] = "easy",
	[Enum.TradeskillRelativeDifficulty.Trivial] = "trivial",
}

local function tSpeak(aText)
	SkuOptions.Voice:OutputStringBTtts(aText, false, true, 0.1)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Reagents in possession. Blizzard counts reagents from the bank only while the game allows it (ReagentsFromBankAllowed,
-- that is with the bank open; see ItemUtil.GetCraftingReagentCount). C_TradeSkillUI.GetCraftableCount also counted
-- leather that only lay in the bank. So Sku counts itself: normally only what the character carries, with the bank
-- open (when Blizzard allows it) the bank too.
local function tCountInPossession(aItemId, aIncludeBank)
	return C_Item.GetItemCount(aItemId, aIncludeBank, false, aIncludeBank, aIncludeBank) or 0
end

-- Reagent slots of a recipe (they do not change): { { qty = n, itemIds = { ... } }, ... }, basic reagents only.
local gRecipeSlots = {}
local function tRecipeSlots(aRecipeId)
	if gRecipeSlots[aRecipeId] ~= nil then return gRecipeSlots[aRecipeId] or nil end
	local tSlots
	local tSchem = C_TradeSkillUI.GetRecipeSchematic(aRecipeId, false)
	if tSchem then
		tSlots = {}
		for _, tSlot in ipairs(tSchem.reagentSlotSchematics or {}) do
			if tSlot.reagentType == Enum.CraftingReagentType.Basic and (tSlot.quantityRequired or 0) > 0 then
				local tIds = {}
				for _, tRe in ipairs(tSlot.reagents or {}) do
					if tRe.itemID then tIds[#tIds + 1] = tRe.itemID end
				end
				if #tIds > 0 then tSlots[#tSlots + 1] = { qty = tSlot.quantityRequired, itemIds = tIds } end
			end
		end
	end
	gRecipeSlots[aRecipeId] = tSlots or false
	return tSlots
end

-- How often the recipe can be made with the reagents at hand (basic reagents only; recipes without them, and
-- enchanting, salvaging and recrafting, fall back to Blizzard's count).
local function tCraftableCount(aRecipeId, aKind)
	if not aKind then
		local tSlots = tRecipeSlots(aRecipeId)
		if tSlots and #tSlots > 0 then
			local tIncludeBank = ReagentsFromBankAllowed()
			local tBest
			for _, tSlot in ipairs(tSlots) do
				local tHave = 0
				for _, tId in ipairs(tSlot.itemIds) do tHave = tHave + tCountInPossession(tId, tIncludeBank) end
				local tN = math.floor(tHave / tSlot.qty)
				if not tBest or tN < tBest then tBest = tN end
			end
			return tBest or 0
		end
	end
	return C_TradeSkillUI.GetCraftableCount(aRecipeId) or 0
end

---------------------------------------------------------------------------------------------------------------------------------------
-- The recipe list as a flat list of headers (skillType "header") and recipes
-- { index = recipeID, name, skillType = difficulty, avail = count, kind }.
-- [Filter by difficulty] One switch per difficulty (orange, yellow, green, grey), per character and profession: on = shown
-- (default), off = left out of the list. The key is the same one the other recipe filter uses (profession name).
-- 0.98 had one switch "hide grey recipes" (hideGreyRecipes): it becomes grey off.
local function tProfKey()
	local tBase = C_TradeSkillUI.GetBaseProfessionInfo()
	if tBase and type(tBase.professionName) == "string" and tBase.professionName ~= "" then return tBase.professionName end
	return "ProfessionsFrame"
end
local function tHiddenDifficulties(aProf)
	local t = SkuSettings and SkuSettings:Sub("SkuCore", nil, "char")
	if not t then return {} end
	t.hiddenRecipeDifficulty = t.hiddenRecipeDifficulty or {}
	if type(t.hideGreyRecipes) == "table" then
		for tProf, tHide in pairs(t.hideGreyRecipes) do
			if tHide == true then
				t.hiddenRecipeDifficulty[tProf] = t.hiddenRecipeDifficulty[tProf] or {}
				t.hiddenRecipeDifficulty[tProf].trivial = true
			end
		end
		t.hideGreyRecipes = nil
	end
	t.hiddenRecipeDifficulty[aProf] = t.hiddenRecipeDifficulty[aProf] or {}
	return t.hiddenRecipeDifficulty[aProf]
end
function SkuCore:GetRecipeDifficultyShown(aProf, aDifficulty)
	return tHiddenDifficulties(aProf)[aDifficulty] ~= true
end
function SkuCore:SetRecipeDifficultyShown(aProf, aDifficulty, aShown)
	tHiddenDifficulties(aProf)[aDifficulty] = (not aShown) and true or nil
end

function SkuCore:ReadProfessionsList()
	local tList = {}
	local tHidden = tHiddenDifficulties(tProfKey())
	local tIds = C_TradeSkillUI.GetFilteredRecipeIDs()
	-- For some professions (skinning: "Sonnen") GetFilteredRecipeIDs gives 0 although GetAllRecipeIDs knows the
	-- recipes (Blizzard's window filter acts before the list is there). Then take all recipes; only learned ones
	-- are kept below anyway.
	if #tIds == 0 then
		local tAll = C_TradeSkillUI.GetAllRecipeIDs()
		if #tAll > 0 then
			dprint("ProfList", "filtered 0, taking all recipes", #tAll)
			tIds = tAll
		end
	end

	local tGroups, tOrder = {}, {}
	for _, tId in ipairs(tIds) do
		local tInfo = C_TradeSkillUI.GetRecipeInfo(tId)
		-- learned recipes only; Blizzard's filter "show unlearned" must not fill the menu
		if tInfo and tInfo.learned ~= false and type(tInfo.name) == "string" and tInfo.name ~= ""
			and not tHidden[DIFFICULTY[tInfo.relativeDifficulty] or ""] then
			local tCatName = ""
			if tInfo.categoryID then
				local tCat = C_TradeSkillUI.GetCategoryInfo(tInfo.categoryID)
				if tCat and type(tCat.name) == "string" then tCatName = tCat.name end
			end
			if not tGroups[tCatName] then
				tGroups[tCatName] = {}
				tOrder[#tOrder + 1] = tCatName
			end
			local tKind = (tInfo.isEnchantingRecipe and "enchant") or (tInfo.isSalvageRecipe and "salvage") or (tInfo.isRecraft and "recraft") or nil
			local g = tGroups[tCatName]
			g[#g + 1] = {
				index = tId,
				name = SkuUtil:Unescape(tInfo.name),
				skillType = DIFFICULTY[tInfo.relativeDifficulty] or "",
				avail = tCraftableCount(tId, tKind),
				kind = tKind,
			}
		end
	end

	for _, tCatName in ipairs(tOrder) do
		if tCatName ~= "" then
			tList[#tList + 1] = { name = SkuUtil:Unescape(tCatName), skillType = "header", avail = 0 }
		end
		for _, r in ipairs(tGroups[tCatName]) do
			tList[#tList + 1] = r
		end
	end
	return tList
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Item names. C_Item.GetItemNameByID gives nothing for items that are not cached (and does not ask for them), which left
-- "wird abgerufen" for reagents. C_Item.GetItemInfo also asks the server for the item; the tooltip text is the last resort.
local function tItemName(aItemId)
	if not aItemId then return nil end
	local tName = C_Item.GetItemNameByID(aItemId) or C_Item.GetItemInfo(aItemId)
	if type(tName) == "string" and tName ~= "" then return tName end
	local tLines = SkuCore:TooltipDataLines(C_TooltipInfo.GetItemByID(aItemId))
	if tLines then return tLines[1] end
	C_Item.RequestLoadItemDataByID(aItemId)
	return nil
end

-- A finished text (all names known) holds as long as the list does not change (the signature contains the craftable
-- counts, so also the reagents in possession). A second Shift-Down on the same recipe then builds nothing again.
local gTextCache = {}

-- The text of a recipe (Shift-Down). Returns the text and whether it is incomplete (an item name was not cached yet;
-- the next press builds again).
function SkuCore:ProfessionRecipeText(aRecipeId)
	if not aRecipeId then return "", false end
	local tSigNow = SkuCore.recipeListSig.prof
	local tCached = gTextCache[aRecipeId]
	if tCached and tCached.sig == tSigNow then return tCached.text, false end

	local tIncomplete = false
	local tOut = {}

	local tInfo = C_TradeSkillUI.GetRecipeInfo(aRecipeId)
	if tInfo and tInfo.name then
		tOut[#tOut + 1] = SkuUtil:Unescape(tInfo.name)
	end

	-- requirements (tool, vicinity of a place, ...)
	for _, tReq in ipairs(C_TradeSkillUI.GetRecipeRequirements(aRecipeId) or {}) do
		if type(tReq.name) == "string" and tReq.name ~= "" then
			tOut[#tOut + 1] = SkuUtil:Unescape(tReq.name) .. ((tReq.met == false) and (" (" .. L["missing"] .. ")") or "")
		end
	end

	-- reagents: name, have/needed. A slot with several quality tiers reads "A / B / C".
	local tSchem = C_TradeSkillUI.GetRecipeSchematic(aRecipeId, false)
	local tOutputItemId
	if tSchem then
		tOutputItemId = tSchem.outputItemID
		for _, tSlot in ipairs(tSchem.reagentSlotSchematics or {}) do
			if tSlot.reagentType == Enum.CraftingReagentType.Basic and (tSlot.quantityRequired or 0) > 0 then
				local tNames, tHave = {}, 0
				for _, tRe in ipairs(tSlot.reagents or {}) do
					if tRe.itemID then
						local tName = tItemName(tRe.itemID)
						if tName then
							tNames[#tNames + 1] = tName
						else
							tIncomplete = true
						end
						tHave = tHave + tCountInPossession(tRe.itemID, ReagentsFromBankAllowed())
					end
				end
				local tNameText = (#tNames > 0) and table.concat(tNames, " / ") or L["wird abgerufen"]
				tOut[#tOut + 1] = SkuUtil:Unescape(tNameText) .. " " .. tHave .. "/" .. tSlot.quantityRequired
			end
		end
	end

	-- description
	local tDesc = C_TradeSkillUI.GetRecipeDescription(aRecipeId, {})
	if type(tDesc) == "string" and tDesc ~= "" then
		tOut[#tOut + 1] = L["description"] .. ": " .. SkuUtil:Unescape(tDesc)
	end

	-- the result item: full tooltip from Blizzard's tooltip data (the scanning tooltip has no SetHyperlink on Forever)
	if tOutputItemId then
		local tLines = SkuCore:TooltipDataLines(C_TooltipInfo.GetItemByID(tOutputItemId))
		if tLines then
			tOut[#tOut + 1] = L["gegenstand"] .. ":"
			tOut[#tOut + 1] = SkuUtil:Unescape(table.concat(tLines, "\r\n"))
		else
			tIncomplete = true
			C_Item.RequestLoadItemDataByID(tOutputItemId)
		end
	end

	local tText = table.concat(tOut, "\r\n")
	if not tIncomplete then gTextCache[aRecipeId] = { sig = tSigNow, text = tText } end
	return tText, tIncomplete
end

-- Preload: after the menu is built, the reagents and result items of all recipes are asked from the server in small
-- batches, so that their names and tooltips are there at Shift-Down (otherwise they come with the server's answer, the
-- text is incomplete and needs a second press). A new build stops a running pass.
local gWarmGeneration = 0
local function tWarmUp(aIds)
	gWarmGeneration = gWarmGeneration + 1
	local tGeneration = gWarmGeneration
	local tBatch = 4
	local function tStep(aPos)
		if tGeneration ~= gWarmGeneration then return end
		for i = aPos, math.min(aPos + tBatch - 1, #aIds) do
			local tSchem = C_TradeSkillUI.GetRecipeSchematic(aIds[i], false)
			if tSchem then
				if tSchem.outputItemID then C_Item.RequestLoadItemDataByID(tSchem.outputItemID) end
				for _, tSlot in ipairs(tSchem.reagentSlotSchematics or {}) do
					for _, tRe in ipairs(tSlot.reagents or {}) do
						if tRe.itemID then C_Item.RequestLoadItemDataByID(tRe.itemID) end
					end
				end
			end
		end
		if aPos + tBatch <= #aIds then
			C_Timer.After(0.2, function() tStep(aPos + tBatch) end)
		end
	end
	tStep(1)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Crafting. CraftRecipe is not protected on Forever (only "AllowedWhenUntainted" for secret arguments); it runs from
-- the key press of the menu.
function SkuCore:ProfessionsCraft(aRecipeId, aCount)
	C_TradeSkillUI.CraftRecipe(aRecipeId, aCount or 1)
end

-- Enchanting and salvaging need a target item. Both go through CraftEnchant/CraftSalvage with an ItemLocation of the
-- target (Blizzard does it the same way: ProfessionsRecipeTransactionMixin:CraftEnchant/CraftSalvage). The target list
-- is only computed when the recipe's submenu opens (lazyChilds), not at every menu build.
function SkuCore:ProfessionsCraftOnTarget(aKind, aRecipeId, aItemGuid, aCount)
	local tLoc = C_Item.GetItemLocation(aItemGuid)
	if not tLoc then
		tSpeak(L["Item no longer available"])
		return
	end
	if aKind == "enchant" then
		C_TradeSkillUI.CraftEnchant(aRecipeId, aCount or 1, {}, tLoc, false)
	elseif aKind == "salvage" then
		C_TradeSkillUI.CraftSalvage(aRecipeId, aCount or 1, tLoc, {}, false)
	end
end

local function tLinkName(aLink)
	if type(aLink) ~= "string" then return nil end
	local tName = aLink:match("%[(.-)%]")
	if tName and tName ~= "" then return SkuUtil:Unescape(tName) end
	return nil
end

local function tInfoNode(aText)
	return { frameName = "", RoC = "Child", type = "Text", textFirstLine = aText, textFull = "", noMenuNumbers = true, childs = {} }
end

local function tTargetActionNode(aLabel, aFunc)
	return { frameName = "", RoC = "Child", type = "Button", textFirstLine = aLabel, textFull = "",
		noMenuNumbers = true, childs = {}, directAction = true, func = aFunc }
end

-- Enchanting the trade partner's item. GetEnchantItems only lists what the player owns, and an item in the trade window
-- has no ItemLocation, so CraftEnchant cannot take it. The game's own way: start the enchant without a target, then the
-- waiting spell is applied by a click on the partner's slot 7 ("will not be traded"); only that slot can be enchanted.
-- Both steps run in ONE macro on the key press. The click on the slot stays a secure /click, only the start is Sku code.
local TRADE_ENCHANT_SLOT_ID = 7

local function tTradeOpen()
	return _G["TradeFrame"] ~= nil and _G["TradeFrame"]:IsVisible() == true
end

-- First step, called by the macro.
function SkuEnchantTradeStart(aRecipeId)
	if not tTradeOpen() or not GetTradeTargetItemInfo(TRADE_ENCHANT_SLOT_ID) then return end
	C_TradeSkillUI.CraftRecipe(aRecipeId, 1)
	dprint("enchant trade start", aRecipeId, "targeting=" .. tostring(SpellIsTargeting()), "casting=" .. tostring(UnitCastingInfo("player") ~= nil))
	if not SpellIsTargeting() and not UnitCastingInfo("player") then
		C_TradeSkillUI.CraftEnchant(aRecipeId, 1, {}, nil, false)
		dprint("enchant trade start 2", aRecipeId, "targeting=" .. tostring(SpellIsTargeting()))
	end
end

-- true from the Enter on the trade item until the cast is done or the trade ends.
local gTradeEnchant = false

-- The entry with this identity on the cursor's level, or nil.
local function tOnLevel(aIdentity)
	local tLevel = SkuOptions.currentMenuPosition and SkuOptions.currentMenuPosition.parent
	for _, tNode in ipairs(tLevel and tLevel.children or {}) do
		if tNode.skuIdentity == aIdentity then return tNode end
	end
	return nil
end

-- After the macro: if the spell still waits for its target, the game did not take the item.
local function tEnchantTradeCheck(aRecipeId)
	gTradeEnchant = true
	C_Timer.After(0.3, function()
		local tPopup = (StaticPopup1 and StaticPopup1:IsShown()) == true
		dprint("enchant trade check", aRecipeId, "targeting=" .. tostring(SpellIsTargeting()), "casting=" .. tostring(UnitCastingInfo("player") ~= nil),
			"trade=" .. tostring(tTradeOpen()), "professions=" .. tostring(ProfessionsFrame and ProfessionsFrame:IsVisible()), "popup=" .. tostring(tPopup))
		if SpellIsTargeting() and not tPopup then
			gTradeEnchant = false
			tSpeak(L["The item in the trade window was not accepted"])
		end
	end)
end

-- The cast is done: put the cursor on "trade", so that a second Enter accepts. Only if it is still in the target list.
local function tEnchantTradeDone()
	gTradeEnchant = false
	C_Timer.After(0.5, function()
		if not tTradeOpen() or not SkuOptions:IsMenuOpen() then return end
		local tNode = tOnLevel("enchanttrade:accept")
		dprint("enchant trade done", "found=" .. tostring(tNode ~= nil))
		if not tNode then return end
		SkuOptions.currentMenuPosition = tNode
		if tNode.OnEnter then pcall(function() tNode:OnEnter() end) end
		SkuOptions:VocalizeCurrentMenuName()
	end)
end

-- The game's questions (replace the old enchant, item becomes soulbound) take the cursor out of the target list, and
-- when they close, CheckFrames does not know the way back and lands on the first window ("bags"). So the place is
-- remembered when a question opens over the list, whether before or after the cast. When it closes, CheckFrames calls
-- ProfessionsRestoreAfterPopup before it reads the cursor, and then rebuilds and speaks that place.
-- { node = the entry left, accept = the entry "trade", kids = their level, yes = replace confirmed, till = armed until }
local gPopupBack

local function tPopupShown()
	for i = 1, 3 do
		local tPopup = _G["StaticPopup" .. i]
		if tPopup and tPopup:IsShown() then return true end
	end
	return false
end

local function tOnPopupShow()
	if not tTradeOpen() then return end
	local tAccept = tOnLevel("enchanttrade:accept")
	if tAccept then
		local tPos = SkuOptions.currentMenuPosition
		gPopupBack = { node = tPos, accept = tAccept, kids = tPos.parent.children }
	elseif gPopupBack then
		gPopupBack.till = nil	-- a second question right after the first
	end
	dprint("enchant trade popup", "remembered=" .. tostring(tAccept ~= nil))
end

local function tOnPopupHide()
	if gPopupBack then gPopupBack.till = GetTime() + 3 end
end

local function tOnReplace()
	if gPopupBack then gPopupBack.yes = true end
end

for i = 1, 3 do
	local tPopup = _G["StaticPopup" .. i]
	if tPopup then
		tPopup:HookScript("OnShow", tOnPopupShow)
		tPopup:HookScript("OnHide", tOnPopupHide)
	end
end
for _, tName in ipairs({ "ReplaceTradeEnchant", "ReplaceEnchant", "ReplaceTradeskillEnchant" }) do
	if C_Item[tName] then hooksecurefunc(C_Item, tName, tOnReplace) end
end

function SkuCore:ProfessionsRestoreAfterPopup()
	local tBack = gPopupBack
	if not tBack or not tBack.till or tPopupShown() then return end
	gPopupBack = nil
	if GetTime() > tBack.till or not tTradeOpen() then return end
	local tNode = tBack.yes and tBack.accept or tBack.node
	tNode.parent.children = tBack.kids
	SkuOptions.currentMenuPosition = tNode
	dprint("enchant trade popup closed", "yes=" .. tostring(tBack.yes == true), "to=" .. tostring(tNode.name))
end

local tTradeEventFrame = CreateFrame("Frame")
tTradeEventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
tTradeEventFrame:RegisterEvent("TRADE_CLOSED")
tTradeEventFrame:SetScript("OnEvent", function(_, aEvent)
	if aEvent == "UNIT_SPELLCAST_SUCCEEDED" then
		if gTradeEnchant then tEnchantTradeDone() end
		return
	end
	gTradeEnchant, gPopupBack = false, nil
	-- The trade entries vanish and the player's own items move up to their place; a further Enter would enchant one of
	-- them. So the cursor goes back to the recipe before the menu is rebuilt.
	local tPos = SkuOptions.currentMenuPosition
	if tPos and type(tPos.skuIdentity) == "string" and tPos.skuIdentity:find("^enchanttrade:") and tPos.parent then
		SkuOptions.currentMenuPosition = tPos.parent
		if tPos.parent.OnEnter then pcall(function() tPos.parent:OnEnter() end) end
	end
end)

-- The entries for the open trade window, on top of the target list. The list follows the trade by itself
-- (SkuCore:TradeMenuRefresh rebuilds the open window menus on every change of a trade slot); "refresh" is the reserve.
local function tAddTradeTargets(aChilds, aRecipeId)
	if not tTradeOpen() then return end

	local tRefresh = L["Refresh window"]
	aChilds[#aChilds + 1] = tRefresh
	aChilds[tRefresh] = { frameName = "", RoC = "Child", type = "Button", textFirstLine = tRefresh, textFull = "",
		noMenuNumbers = true, childs = {}, skuIdentity = "enchanttrade:refresh", actionInPlace = true,
		func = function()
			SkuCore:CheckFrames(nil, nil, true)
			C_Timer.After(0.35, function() SkuOptions:VocalizeCurrentMenuName() end)
		end }

	local tNode
	local tName = GetTradeTargetItemInfo(TRADE_ENCHANT_SLOT_ID)
	if tName then
		tNode = tTargetActionNode(string.format(L["Trade window: %s from %s"], tName, SkuCore:TradePartnerName()),
			function() tEnchantTradeCheck(aRecipeId) end)
		tNode.actionInPlace = true
		tNode.macrotext = "/stopspelltarget\n/run SkuEnchantTradeStart(" .. aRecipeId .. ")\n/click TradeRecipientItem7ItemButton LeftButton"
	else
		local tOther = false
		for i = 1, TRADE_ENCHANT_SLOT_ID - 1 do
			if GetTradeTargetItemInfo(i) then tOther = true break end
		end
		tNode = tInfoNode(tOther and L["Trade window: the item must be in the slot will not be traded"] or L["Trade window: no item to enchant"])
	end
	tNode.skuIdentity = "enchanttrade:item"
	aChilds[#aChilds + 1] = tNode.textFirstLine
	aChilds[tNode.textFirstLine] = tNode

	-- the "trade" button of the trade window, so that no window change is needed after enchanting
	local tAccept = L["TRADE_Accept"]
	aChilds[#aChilds + 1] = tAccept
	aChilds[tAccept] = { frameName = "", RoC = "Child", type = "Button", textFirstLine = tAccept, textFull = "",
		noMenuNumbers = true, childs = {}, skuIdentity = "enchanttrade:accept", actionInPlace = true,
		func = function()
			-- accepting now would trade without the enchant
			if UnitCastingInfo("player") then
				C_Timer.After(0.35, function() tSpeak(L["The enchant is still being cast"]) end)
				return
			end
			SkuCore:TradeAcceptFromMenu(0.35)
		end }
end

-- Target items for enchanting: the trade partner's item, then Blizzard's own list (fitting level and slot, equipped or
-- in the bags).
local function tBuildEnchantTargets(aRecipeId)
	local tChilds, tSeen = {}, {}
	tAddTradeTargets(tChilds, aRecipeId)
	for _, tGuid in ipairs(C_TradeSkillUI.GetEnchantItems(aRecipeId, {}) or {}) do
		local tName = tLinkName(C_Item.GetItemLinkByGUID(tGuid)) or L["wird abgerufen"]
		local tWhere = L["in bags"]
		local tLoc = C_Item.GetItemLocation(tGuid)
		if tLoc and tLoc:IsEquipmentSlot() then tWhere = L["equipped"] end
		local tLabel = tName .. " (" .. tWhere .. ")"
		tSeen[tLabel] = (tSeen[tLabel] or 0) + 1
		if tSeen[tLabel] > 1 then tLabel = tLabel .. " " .. tSeen[tLabel] end
		local tGuidNow = tGuid
		tChilds[#tChilds + 1] = tLabel
		tChilds[tLabel] = tTargetActionNode(tLabel, function() SkuCore:ProfessionsCraftOnTarget("enchant", aRecipeId, tGuidNow, 1) end)
	end
	if #tChilds == 0 then
		local tText = L["No suitable item"]
		tChilds[1] = tText
		tChilds[tText] = tInfoNode(tText)
	end
	return tChilds
end

-- Target items for salvaging: items the recipe can salvage that the player owns, in sufficient quantity.
local function tBuildSalvageTargets(aRecipeId)
	local tChilds, tSeen = {}, {}
	local tNeeded = 1
	local tSchem = C_TradeSkillUI.GetRecipeSchematic(aRecipeId, false)
	if tSchem and tSchem.quantityMax and tSchem.quantityMax > 0 then tNeeded = tSchem.quantityMax end
	local tItemIds = C_TradeSkillUI.GetSalvagableItemIDs(aRecipeId)
	for _, tT in ipairs(C_TradeSkillUI.GetCraftingTargetItems(tItemIds or {}) or {}) do
		local tCasts = math.floor((tT.quantity or 0) / tNeeded)
		if tCasts >= 1 and tT.itemGUID then
			local tName = tLinkName(tT.hyperlink) or tItemName(tT.itemID) or L["wird abgerufen"]
			local tLabel = tName .. " x" .. tT.quantity
			tSeen[tLabel] = (tSeen[tLabel] or 0) + 1
			if tSeen[tLabel] > 1 then tLabel = tLabel .. " " .. tSeen[tLabel] end
			local tGuid = tT.itemGUID
			-- one entry with the actions below it: salvage (once) and, where several casts are possible, all
			local tNode = { frameName = "", RoC = "Child", type = "Button", textFirstLine = tLabel, textFull = "",
				noMenuNumbers = true, childs = {} }
			local tOne = L["Salvage"]
			tNode.childs[#tNode.childs + 1] = tOne
			tNode.childs[tOne] = tTargetActionNode(tOne, function() SkuCore:ProfessionsCraftOnTarget("salvage", aRecipeId, tGuid, 1) end)
			if tCasts > 1 then
				local tAll = L["Salvage all"] .. " (" .. tCasts .. ")"
				tNode.childs[#tNode.childs + 1] = tAll
				tNode.childs[tAll] = tTargetActionNode(tAll, function() SkuCore:ProfessionsCraftOnTarget("salvage", aRecipeId, tGuid, tCasts) end)
			end
			tChilds[#tChilds + 1] = tLabel
			tChilds[tLabel] = tNode
		end
	end
	if #tChilds == 0 then
		local tText = L["No suitable item"]
		tChilds[1] = tText
		tChilds[tText] = tInfoNode(tText)
	end
	return tChilds
end

-- The actions below a recipe. Returns a function that delivers the children later, for enchanting and salvaging only.
local function tAddCraftActions(aChilds, aRecipe)
	local function tAdd(aLabel, aCount)
		table.insert(aChilds, aLabel)
		aChilds[aLabel] = tTargetActionNode(aLabel, function() SkuCore:ProfessionsCraft(aRecipe.index, aCount) end)
	end
	if aRecipe.kind == "enchant" then
		return function() return tBuildEnchantTargets(aRecipe.index) end
	elseif aRecipe.kind == "salvage" then
		return function() return tBuildSalvageTargets(aRecipe.index) end
	elseif aRecipe.kind == "recraft" then
		local tNote = L["Recrafting is not supported here yet"]
		table.insert(aChilds, tNote)
		aChilds[tNote] = tInfoNode(tNote)
		return nil
	end
	tAdd(L["Create"], 1)
	if aRecipe.avail > 1 then
		tAdd(L["Create all"] .. " (" .. aRecipe.avail .. ")", aRecipe.avail)
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------------------------
-- The menu
function SkuCore:Build_ProfessionsFrame(aParentChilds)
	local tFrameName = "ProfessionsFrame"

	-- title: profession and level
	local tProfName, tTitle = nil, L["Professions"]
	local tBase = C_TradeSkillUI.GetBaseProfessionInfo()
	if tBase and type(tBase.professionName) == "string" and tBase.professionName ~= "" then
		tProfName = tBase.professionName
		tTitle = tProfName
		if tBase.skillLevel and tBase.maxSkillLevel and tBase.maxSkillLevel > 0 then
			tTitle = tTitle .. " " .. tBase.skillLevel .. "/" .. tBase.maxSkillLevel
		end
	end
	tTitle = SkuUtil:Unescape(tTitle)
	table.insert(aParentChilds, tTitle)
	aParentChilds[tTitle] = {
		frameName = tFrameName, RoC = "Child", type = "FontString", obj = _G[tFrameName],
		textFirstLine = tTitle, textFull = "", childs = {},
	}

	-- button "Filter": the switch "resources available" (same setting as in the old windows) and one switch per difficulty
	local tProf = tProfName or tFrameName
	local tFilterOn = SkuCore:GetResourceFilterState(tProf)
	local tFilterLabel = Sku.deEn("Filter", "Filter", "Filtre")
	table.insert(aParentChilds, tFilterLabel)
	aParentChilds[tFilterLabel] = {
		frameName = "", RoC = "Child", type = "Button", obj = _G["UIParent"],
		textFirstLine = tFilterLabel, textFull = "", childs = {}, skuIdentity = "profFilter",
	}
	local tFilterChilds = aParentChilds[tFilterLabel].childs
	SkuCore:AddResourceFilterToggle(tFilterChilds, tProf)
	for _, tDifficulty in ipairs({"optimal", "medium", "easy", "trivial"}) do
		local tLabel = L[tDifficulty]
		table.insert(tFilterChilds, tLabel)
		tFilterChilds[tLabel] = {
			frameName = "", RoC = "Child", type = "Button", obj = _G["UIParent"],
			textFirstLine = tLabel, textFull = "", childs = {}, skuIdentity = "profFilter:"..tDifficulty,
			toggle = {
				label = tLabel,
				get = function() return SkuCore:GetRecipeDifficultyShown(tProf, tDifficulty) end,
				set = function(_, aVal) SkuCore:SetRecipeDifficultyShown(tProf, tDifficulty, aVal) end,
				onChange = function() SkuCore:CheckFrames(nil, nil, true) end,
			},
		}
	end

	-- the categories and recipes are built like those of the old windows (LocalMenu.lua); the recipes get the craft
	-- actions below them instead of Blizzard's selection function
	local tList = SkuCore:ReadProfessionsList()
	SkuCore.recipeListSig.prof = SkuCore:RecipeListSignature("prof", tList)
	local tWarmIds = {}
	SkuCore:AddRecipeCategories(aParentChilds, "prof", tList, tFilterOn, tProf, function(aNode, aRecipe)
		aNode.func, aNode.click = nil, nil
		-- the label carries the count and changes with it, so pin the cursor by recipe
		aNode.skuIdentity = "recipe:" .. aRecipe.index
		aNode.lazyChilds = tAddCraftActions(aNode.childs, aRecipe)
		tWarmIds[#tWarmIds + 1] = aRecipe.index
	end)

	-- names and tooltips are preloaded in the background (see tWarmUp)
	if #tWarmIds > 0 then
		C_Timer.After(0.3, function() tWarmUp(tWarmIds) end)
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Update: the list behind the open window changed (crafted, recipe learned, material moved). Debounced, and only if what
-- WE show changes -- an unconditional rebuild broke the navigation once elsewhere (see the comment at the events in
-- Core.lua).
function SkuCore:RefreshProfessionsMenu()
	if not (ProfessionsFrame and ProfessionsFrame:IsVisible()) then return end
	if SkuCore:RecipeListSignature("prof", SkuCore:ReadProfessionsList()) == SkuCore.recipeListSig.prof then return end
	if not SkuOptions:IsMenuOpen() then return end
	SkuCore:RefreshWindowMenuQuietly()
end

local gRefreshPending = false
function SkuCore.PROFESSIONS_LIST_UPDATE(aEvent)
	if gRefreshPending == true then return end
	gRefreshPending = true
	C_Timer.After(0.3, function()
		gRefreshPending = false
		SkuCore:RefreshProfessionsMenu()
	end)
end
