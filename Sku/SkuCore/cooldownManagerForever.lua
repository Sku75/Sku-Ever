---------------------------------------------------------------------------------------------------------------------------------------
-- Cooldown manager settings window (CooldownViewerSettings, /cdm) on WoW Forever.
-- This is where the player decides which spells and auras the cooldown manager shows: Tracked Buffs and Tracked Bars
-- hold the auras that auraEnd.lua announces. The window is made of item frames in categories; the menu lists the tabs
-- (Spells, Auras), the categories and their items, and offers for each item the same moves as the item's own context
-- menu: Blizzard's CooldownViewerSettingsItemMixin:AssignToCategory with the categories from
-- CooldownViewerSettings:GetValidAssignmentCategories, checked by the layout manager's GetCooldownCategoryChangeStatus.
-- Not in the menu: search, the gear menu, layouts, alerts and the Group Buffs tab.
-- Changes made from addon code taint the cooldown viewers' data, which breaks their aura handling in combat until the
-- interface is reloaded (WowVision measured this in game and does the same: it asks for a reload). So every change says
-- so, and the menu has a Reload Interface entry.
-- Source: Blizzard_CooldownViewer (Retail 12.x); WowVision retail/cooldownManager.lua for what is worth operating.
---------------------------------------------------------------------------------------------------------------------------------------
if not Sku.isForever then return end

local L = Sku.L

local function tSay(aText)
	SkuOptions.Voice:OutputStringBTtts(aText, true, true, 0.2)
end

-- Entry in a list; a second label on the same level gets a number (otherwise one overwrites the other).
local function tAdd(aParentChilds, aLabel, aEntry)
	aLabel = SkuUtil:Unescape(tostring(aLabel or "?"))
	local tKey, tN = aLabel, 1
	while aParentChilds[tKey] do
		tN = tN + 1
		tKey = aLabel .. " #" .. tN
	end
	aEntry.textFirstLine = tKey
	table.insert(aParentChilds, tKey)
	aParentChilds[tKey] = aEntry
	return aEntry
end

local function tText(aParentChilds, aLabel)
	tAdd(aParentChilds, aLabel, {
		frameName = "CooldownViewerSettings",
		RoC = "Child",
		type = "Text",
		obj = CooldownViewerSettings,
		textFull = "",
		childs = {},
	})
end

local function tAction(aParentChilds, aLabel, aFunc, aIdentity)
	return tAdd(aParentChilds, aLabel, {
		frameName = "CooldownViewerSettingsAction",
		RoC = "Child",
		type = "Button",
		obj = CooldownViewerSettings,
		textFull = "",
		childs = {},
		func = aFunc,
		click = aFunc ~= nil,
		skuIdentity = aIdentity,
	})
end

local function tGroup(aParentChilds, aLabel, aIdentity)
	return tAdd(aParentChilds, aLabel, {
		frameName = "CooldownViewerSettingsGroup",
		RoC = "Child",
		type = "Button",
		obj = CooldownViewerSettings,
		textFull = "",
		childs = {},
		skuIdentity = aIdentity,
	})
end

local gChanged = false
local gHideHooked = false

local function tReloadHint()
	return Sku.deEn(
		"Änderungen gelten erst nach dem Neuladen der Oberfläche. Lade vor dem nächsten Kampf neu, mit dem Eintrag Oberfläche neu laden.",
		"Changes only apply after the interface is reloaded. Reload before the next fight, with the entry Reload interface.",
		"Les changements ne s'appliquent qu'après le rechargement de l'interface. Rechargez avant le prochain combat avec l'entrée Recharger l'interface.")
end

local function tMarkChanged()
	if not gChanged then
		gChanged = true
		tSay(tReloadHint())
	end
end

-- The game writes the layout when the settings window is hidden (CooldownViewerSettingsMixin:OnHide ->
-- CheckSaveCurrentLayout). A reload with the window still open, or a move never followed by closing it, lost the change
-- (measured 2026-11-09: after a reload the viewers' provider still had the old 7 entries). So save as the close would.
-- Not CooldownViewerSettings:CheckSaveCurrentLayout: for the first change of a character it opens Blizzard's rename
-- dialog, whose edit box takes every key until Escape. The new layout keeps the name the game gave it.
local function tSaveLayout()
	local tFrame = CooldownViewerSettings
	local tManager = tFrame and tFrame.GetLayoutManager and tFrame:GetLayoutManager()
	if tManager and tManager:HasPendingChanges() then
		local tLayout = tManager:GetActiveLayout()
		if tLayout and CooldownManagerLayout_IsDefaultLayout(tLayout) then
			CooldownManagerLayout_SetIsDefault(tLayout, false)
		end
		tFrame:SaveCurrentLayout()
	end
end

local function tReload()
	tSaveLayout()
	if C_UI and C_UI.Reload then
		C_UI.Reload()
	else
		ReloadUI()
	end
end

local function tActiveFrames(aPool)
	local tFrames = {}
	if aPool then
		for tFrame in aPool:EnumerateActive() do
			tFrames[#tFrames + 1] = tFrame
		end
	end
	return tFrames
end

local function tItemName(aItem)
	local tName = aItem.GetNameText and aItem:GetNameText()
	if type(tName) ~= "string" or tName == "" then
		local tInfo = aItem.GetCooldownInfo and aItem:GetCooldownInfo()
		local tSpellId = tInfo and (tInfo.overrideTooltipSpellID or tInfo.overrideSpellID or tInfo.spellID)
		tName = tSpellId and C_Spell.GetSpellName(tSpellId) or "?"
	end
	return tName
end

-- The sounds Sku ships (SkuCore.outputSoundFiles: key -> "aura;sound#name"), sorted by name once.
local gSoundList
local function tSoundList()
	if not gSoundList then
		gSoundList = {}
		for tKey, tFriendly in pairs(SkuCore.outputSoundFiles or {}) do
			-- full = the entry name the menu plays on hover (templates.lua OnEnter finds "aura;sound#<name>")
			gSoundList[#gSoundList + 1] = { key = tKey, full = tostring(tFriendly), name = tostring(tFriendly):match("#(.*)$") or tostring(tFriendly) }
		end
		table.sort(gSoundList, function(a, b) return a.name < b.name end)
	end
	return gSoundList
end

local function tSoundName(aKey)
	for _, tSound in ipairs(tSoundList()) do
		if tSound.key == aKey then return tSound.name end
	end
	return aKey
end

-- the chosen sounds as one line, in the order they play
local function tSoundNames(aKeys)
	local tNames = {}
	for x, tKey in ipairs(aKeys) do tNames[x] = tSoundName(tKey) end
	return table.concat(tNames, ", ")
end

local function tPlaySample(aKey)
	SkuOptions.Voice:OutputString(aKey, true, true, 0.3, true)
end

-- The announcement of one state of an aura ("missing" or "applied"): the entry reads its current setting; inside are
-- the switch, the name option and the list of sounds. Enter on a sound picks it, which also switches the state on.
local STATE_LABELS = {
	missing = function() return Sku.deEn("Ansage wenn weg", "Announcement when gone", "Annonce quand disparue") end,
	applied = function() return Sku.deEn("Ansage wenn aktiv", "Announcement when active", "Annonce quand active") end,
	ready = function() return Sku.deEn("Ansage wieder bereit", "Announcement ready again", "Annonce de nouveau prêt") end,
	itembuff = function() return Sku.deEn("Ansage wenn weg", "Announcement when gone", "Annonce quand disparue") end,
	potion = function() return Sku.deEn("Ansage wieder bereit", "Announcement ready again", "Annonce de nouveau prêt") end,
}

local function tSoundGroup(aParentChilds, aAuraName, aId, aState)
	if not aAuraName or not SkuCore.AuraEnd then return end
	local tAuraEnd = SkuCore.AuraEnd
	local tOn = tAuraEnd:IsOn(aAuraName, aState)
	local tCurrent = tAuraEnd:GetSounds(aAuraName, aState)
	local tAlso = tAuraEnd:GetAlsoSpeak(aAuraName, aState)
	local tValue
	if not tOn then
		tValue = Sku.deEn("aus", "off", "non")
	elseif #tCurrent > 0 then
		tValue = tSoundNames(tCurrent) .. ", " .. Sku.deEn("Name zusätzlich", "name too", "nom aussi") .. " "
			.. (tAlso and Sku.deEn("an", "on", "oui") or Sku.deEn("aus", "off", "non"))
	else
		tValue = Sku.deEn("Name wird gesprochen", "name is spoken", "le nom est dit")
	end
	local tGroupEntry = tGroup(aParentChilds, STATE_LABELS[aState]() .. ": " .. tValue, "cdmsound:" .. aState .. ":" .. tostring(aId))
	tAction(tGroupEntry.childs, Sku.deEn("Diese Ansage ist ", "This announcement is ", "Cette annonce est ")
		.. (tOn and Sku.deEn("an", "on", "activée") or Sku.deEn("aus", "off", "désactivée"))
		.. ", " .. Sku.deEn("Enter schaltet um", "Enter switches", "Entrée bascule"), function()
		tAuraEnd:SetOn(aAuraName, aState, not tOn)
		tSay(not tOn and Sku.deEn("Ansage an", "Announcement on", "Annonce activée")
			or Sku.deEn("Ansage aus", "Announcement off", "Annonce désactivée"))
	end)
	tAction(tGroupEntry.childs, Sku.deEn("Name zusätzlich zum Sound sprechen", "Also speak the name after the sound", "Dire aussi le nom après le son")
		.. ": " .. (tAlso and Sku.deEn("an", "on", "oui") or Sku.deEn("aus", "off", "non")), function()
		tAuraEnd:SetAlsoSpeak(aAuraName, aState, not tAlso)
		tSay(not tAlso and Sku.deEn("Name wird zusätzlich gesprochen", "Name is spoken too", "Le nom est dit aussi")
			or Sku.deEn("Nur der Sound", "Sound only", "Son seulement"))
	end)
	tAction(tGroupEntry.childs, Sku.deEn("Kein Sound, Name sprechen", "No sound, speak the name", "Pas de son, dire le nom"), function()
		tAuraEnd:ClearSounds(aAuraName, aState)
		tAuraEnd:SetOn(aAuraName, aState, true)
		tSay(Sku.deEn("Name wird gesprochen", "Name is spoken", "Le nom est dit"))
	end)
	for _, tSound in ipairs(tSoundList()) do
		local tKey = tSound.key
		-- Named like Sku's own sound list ("aura;sound#brass 1"): the menu plays it when the cursor lands on it. Enter
		-- only confirms the pick. A plain action (no click), so the entry keeps the menu's own OnEnter.
		tAdd(tGroupEntry.childs, tSound.full, {
			frameName = "CooldownViewerSettingsAction",
			RoC = "Child",
			type = "Button",
			obj = CooldownViewerSettings,
			textFull = "",
			childs = {},
			func = function()
				if tAuraEnd:ToggleSound(aAuraName, aState, tKey) then
					tAuraEnd:SetOn(aAuraName, aState, true)
					tSay(Sku.deEn("Gewählt", "Chosen", "Choisi"))
				else
					tSay(Sku.deEn("Abgewählt", "Removed", "Retiré"))
				end
			end,
		})
	end
end

-- One item: its name (the moves are inside) and what the game says about it.
local function tItem(aParentChilds, aFrame, aItem)
	local tLabel = tItemName(aItem)
	if aItem.IsKnown and not aItem:IsKnown() then
		tLabel = tLabel .. ", " .. Sku.deEn("nicht gelernt", "not learned", "non appris")
	end
	local tId = aItem:GetCooldownID()
	local tEntry = tGroup(aParentChilds, tLabel, "cdmitem:" .. tostring(tId))

	if SkuCore.AuraEnd and SkuCore.AuraEnd:HasActivePlayerAura() then
		tText(tEntry.childs, "Text: " .. Sku.deEn(
			"Achtung, ein verfolgter Buff ist aktiv. Verschiebe besser erst, wenn er weg ist, sonst meldet das Spiel einen Fehler.",
			"Careful, a tracked buff is active. Better move once it is gone, otherwise the game reports an error.",
			"Attention, une amélioration suivie est active. Déplacez plutôt après sa disparition, sinon le jeu signale une erreur."))
	end

	local tLayout = aFrame:GetLayoutManager()
	local tCategories = aFrame:GetValidAssignmentCategories(aItem)
	for _, tCategory in ipairs(tCategories) do
		local tMoveLabel = tCategory:GetCategoryAssignmentText()
		local tStatus = tLayout and tLayout:GetCooldownCategoryChangeStatus(tId, tCategory:GetCategory())
		if tStatus == (Enum.CooldownLayoutStatus and Enum.CooldownLayoutStatus.Success) then
			tAction(tEntry.childs, tMoveLabel, function()
				-- Die Viewer (BuffIcon u.a.) brauchen die neue Sicht erst nach dem Neuladen. Live aktualisieren
				-- liefe unter Sku-Taint und wirft Fehler (secret/forbidden). Darum die Meldung "Daten geaendert"
				-- an die Viewer sperren; das Einstellungsfenster zeichnet sich selbst neu.
				local tLayout = CooldownViewerSettings and CooldownViewerSettings.GetLayoutManager
					and CooldownViewerSettings:GetLayoutManager()
				if tLayout and tLayout.LockNotifications then tLayout:LockNotifications() end
				aItem:AssignToCategory(tCategory)
				tSaveLayout()
				if tLayout and tLayout.UnlockNotifications then
					tLayout.needsNotificationAfterUnlock = false
					tLayout:UnlockNotifications()
				end
				tSay(Sku.deEn("Verschoben", "Moved", "Déplacé"))
				tMarkChanged()
			end)
		else
			tAction(tEntry.childs, tMoveLabel .. ", " .. Sku.deEn("nicht möglich", "not possible", "impossible"), nil)
		end
	end
	if #tEntry.childs == 0 then
		tText(tEntry.childs, "Text: " .. Sku.deEn("Keine Verschiebung möglich", "No move possible", "Aucun déplacement possible"))
	end

	-- the sound for "this aura is gone" (auraEnd.lua): without one the name is spoken
	local tAuraName = SkuCore.AuraEnd and SkuCore.AuraEnd:NameFromInfo(aItem.GetCooldownInfo and aItem:GetCooldownInfo()) or tItemName(aItem)
	tSoundGroup(tEntry.childs, tAuraName, tId, "missing")
	tSoundGroup(tEntry.childs, tAuraName, tId, "applied")
end

local function tCategory(aParentChilds, aFrame, aCategory)
	local tObject = aCategory:GetCategoryObject()
	local tTitle = tObject and tObject:GetTitle() or "?"
	local tKey = tostring(tObject and tObject:GetCategory())
	local tEntry = tGroup(aParentChilds, tTitle, "cdmcat:" .. tKey)

	dprint("cdm category", tTitle, tKey, aCategory:IsCollapsed() and "collapsed" or "open", "mode", tostring(aFrame.displayMode))
	if aCategory:IsCollapsed() then
		tAction(tEntry.childs, Sku.deEn("Ausgeklappt anzeigen", "Expand", "Déplier"), function()
			aCategory:ToggleCollapsed()
		end)
		return
	end

	local tItems = tActiveFrames(aCategory.itemPool)
	table.sort(tItems, function(a, b) return (a:GetOrderIndex() or 0) < (b:GetOrderIndex() or 0) end)
	local tCount = 0
	for _, tItemFrame in ipairs(tItems) do
		if not tItemFrame:IsEmptyCategory() then
			dprint("cdm item", tTitle, tItemName(tItemFrame))
			tItem(tEntry.childs, aFrame, tItemFrame)
			tCount = tCount + 1
		end
	end
	dprint("cdm category items", tTitle, tCount)
	if tCount == 0 then
		tText(tEntry.childs, "Text: " .. Sku.deEn("Leer", "Empty", "Vide"))
	end
end

function SkuCore:Build_CooldownViewerSettings(aParentChilds)
	local tFrame = CooldownViewerSettings

	if not gHideHooked then
		gHideHooked = true
		tFrame:HookScript("OnHide", function()
			if gChanged then tSay(tReloadHint()) end
		end)
	end

	-- tabs (Group Buffs is left out)
	for _, tTab in ipairs(tFrame.TabButtons or {}) do
		if tTab:IsShown() and tTab.displayMode ~= "groupBuffs" and not tTab.isTabDisabled then
			local tLabel = L["Tab"] .. " " .. tostring(tTab.normalTooltipText or tTab.tooltipText or tTab.displayMode)
			local tSelected = (tFrame.displayMode == tTab.displayMode)
			if tSelected then tLabel = tLabel .. " (" .. L["selected"] .. ")" end
			local tMode = tTab.displayMode
			tAction(aParentChilds, tLabel, (not tSelected) and function() tFrame:SetDisplayMode(tMode) end or nil, "cdmtab:" .. tostring(tMode))
		end
	end

	-- categories, top to bottom as the window draws them
	if tFrame.displayMode ~= "groupBuffs" then
		local tCategories = tActiveFrames(tFrame.categoryPool)
		table.sort(tCategories, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
		for _, tCategoryFrame in ipairs(tCategories) do
			tCategory(aParentChilds, tFrame, tCategoryFrame)
		end
	end

	if tFrame.UndoButton and tFrame.UndoButton:IsShown() then
		tAction(aParentChilds, Sku.deEn("Änderungen zurücknehmen", "Revert changes", "Annuler les changements"), function()
			tFrame.UndoButton:Click()
		end)
	end
	tText(aParentChilds, "Text: " .. Sku.deEn(
		"Hinweis: nur verschieben, wenn kein verfolgter Buff aktiv ist, und vor dem nächsten Kampf neu laden.",
		"Note: only move entries while no tracked buff is active, and reload before the next fight.",
		"Remarque : ne déplacez que sans amélioration suivie active, et rechargez avant le prochain combat."))
	tAction(aParentChilds, Sku.deEn("Oberfläche neu laden", "Reload interface", "Recharger l'interface"), tReload)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Root menu entry "Cooldown Manager": opens the settings window (what /cdm does), whose menu is built above. The window
-- lives in Blizzard_CooldownViewer, loaded on demand if it is not there yet.
local function tOpenWindow()
	if not CooldownViewerSettings and C_AddOns and C_AddOns.LoadAddOn then
		C_AddOns.LoadAddOn("Blizzard_CooldownViewer")
	end
	if not CooldownViewerSettings then
		tSay(Sku.deEn("Der Cooldown Manager ist nicht verfügbar", "The cooldown manager is not available", "Le gestionnaire de recharge n'est pas disponible"))
		return
	end
	SkuOptions:CloseMenu()
	-- a frame later: the menu has to be closed before the window is up, or the window menu is built under it
	C_Timer.After(0.1, function()
		if not CooldownViewerSettings:IsVisible() then
			CooldownViewerSettings:ShowUIPanel()
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- "Meine Auren" and "Aura hinzufügen": the same moves as in the window, arranged by what the player wants to do, without
-- opening it. The lists come from the settings data provider's cached table, read as plain fields only: calling the
-- provider to read would rebuild a dirty cache as Sku and get Blizzard's layout switch blocked (see auraEnd.lua). Only a
-- change goes through the provider (like the window's own move), and every change asks for a reload.
local function tDisplayData()
	local tProvider = CooldownViewerSettings and CooldownViewerSettings.dataProvider
	return tProvider and tProvider.displayData
end

local function tCategoryIn(aCategory, ...)
	for x = 1, select("#", ...) do
		if aCategory == Enum.CooldownViewerCategory[select(x, ...)] then return true end
	end
	return false
end

local function tIsTracked(aCategory)
	return tCategoryIn(aCategory, "TrackedBuff", "TrackedBar")
end

-- auras the cooldown manager knows but does not show: the hidden ones and those still listed under the items
local function tIsAddable(aCategory)
	return tCategoryIn(aCategory, "HiddenPassive", "EquipSlotTracked", "SpecAgnosticTracked")
end

-- One entry per aura name: { name, ids, known }; learned ones first, then by name. nil: no data yet.
local function tAuraList(aFilter)
	local tData = tDisplayData()
	if not tData or not tData.orderedCooldownIDs then return nil end
	local tList, tByName = {}, {}
	for _, tId in ipairs(tData.orderedCooldownIDs) do
		local tInfo = tData.cooldownInfoByID[tId]
		if tInfo and aFilter(tInfo.category) and not (CDM_HIDE_INVISIBLE_ITEMS and tInfo.isInvisible) then
			local tName = SkuCore.AuraEnd:NameFromInfo(tInfo)
			if tName then
				local tAura = tByName[tName]
				if not tAura then
					tAura = { name = tName, ids = {}, known = false }
					tByName[tName] = tAura
					tList[#tList + 1] = tAura
				end
				tAura.ids[#tAura.ids + 1] = tId
				if tInfo.isKnown ~= false then tAura.known = true end
			end
		end
	end
	table.sort(tList, function(a, b)
		if a.known ~= b.known then return a.known end
		return a.name < b.name
	end)
	return tList
end

-- Move the entries and save, as the window's own move does; the viewers are told nothing (they need the reload anyway).
local function tAssign(aIds, aCategoryFor)
	if InCombatLockdown() then
		tSay(Sku.deEn("Im Kampf nicht möglich", "Not possible in combat", "Impossible en combat"))
		return false
	end
	local tProvider = CooldownViewerSettings and CooldownViewerSettings.GetDataProvider and CooldownViewerSettings:GetDataProvider()
	local tLayout = tProvider and CooldownViewerSettings:GetLayoutManager()
	if not tLayout or not tLayout:IsLoaded() then
		tSay(Sku.deEn("Der Cooldown Manager ist noch nicht bereit", "The cooldown manager is not ready yet", "Le gestionnaire de recharge n'est pas encore prêt"))
		return false
	end
	local tOk = true
	tLayout:LockNotifications()
	for _, tId in ipairs(aIds) do
		local tCategory = aCategoryFor(tId)
		local tStatus = tProvider:SetCooldownToCategory(tId, tCategory)
		dprint("cdm assign", tId, tCategory, "status", tostring(tStatus))
		if tStatus ~= Enum.CooldownLayoutStatus.Success then tOk = false end
	end
	tSaveLayout()
	tLayout.needsNotificationAfterUnlock = false
	tLayout:UnlockNotifications()
	if not tOk then
		tSay(Sku.deEn("Das Spiel erlaubt die Änderung nicht. Vielleicht sind alle Layouts des Cooldown Managers belegt.",
			"The game does not allow the change. Maybe all cooldown manager layouts are in use.",
			"Le jeu refuse la modification. Tous les agencements sont peut-être utilisés."))
		return false
	end
	gChanged = true
	return true
end

local function tSayChanged(aText)
	tSay(aText .. ". " .. Sku.deEn("Gilt nach dem Neuladen der Oberfläche, bitte vor dem nächsten Kampf.",
		"Applies after reloading the interface, please before the next fight.",
		"Effectif après le rechargement de l'interface, avant le prochain combat."))
end

local function tNode(aParent, aName)
	return SkuOptions:InjectMenuItems(aParent, {aName}, SkuGenericMenuItem)
end

local function tLabelNode(aParent, aName)
	local tEntry = tNode(aParent, aName)
	tEntry.OnAction = function() end
	return tEntry
end

-- Always the last entry of the cooldown manager's lists, so it is found in one place; it says when a change waits.
local function tMenuReload(aParent)
	local function tLabel()
		local tText = Sku.deEn("Oberfläche neu laden", "Reload interface", "Recharger l'interface")
		if gChanged then
			tText = tText .. ", " .. Sku.deEn("Änderung offen", "change pending", "modification en attente")
		end
		return tText
	end
	local tEntry = tNode(aParent, tLabel())
	tEntry.RefreshLiveName = function(self) self.name = tLabel() end
	tEntry.OnAction = function() tReload() end
end

local function tActiveBuffWarning(aParent)
	if SkuCore.AuraEnd:HasActivePlayerAura() then
		tLabelNode(aParent, Sku.deEn(
			"Achtung, ein verfolgter Buff ist aktiv. Ändere besser erst, wenn er weg ist, sonst meldet das Spiel einen Fehler.",
			"Careful, a tracked buff is active. Better change once it is gone, otherwise the game reports an error.",
			"Attention, une amélioration suivie est active. Modifiez plutôt après sa disparition, sinon le jeu signale une erreur."))
	end
end

local function tNotLoadedText()
	return Sku.deEn("Die Daten des Cooldown Managers sind noch nicht geladen. Öffne einmal das Spielfenster.",
		"The cooldown manager data is not loaded yet. Open the game window once.",
		"Les données du gestionnaire ne sont pas encore chargées. Ouvrez la fenêtre du jeu une fois.")
end

-- while the game's cooldown manager is off it watches nothing, and the lists show the state from before
local function tViewerOffWarning(aParent)
	if not SkuCore.AuraEnd:IsViewerEnabled() then
		tLabelNode(aParent, Sku.deEn(
			"Achtung, der Cooldown Manager ist aus. Auren werden erst angesagt, wenn du ihn einschaltest.",
			"Careful, the cooldown manager is off. Auras are only announced once you switch it on.",
			"Attention, le gestionnaire de recharge est désactivé. Les auras ne sont annoncées qu'une fois activé."))
	end
end

-- "Ansage wenn weg/aktiv" of one aura: on/off, sound, name too.
local function tAnnounceNode(aParent, aName, aState)
	local tAuraEnd = SkuCore.AuraEnd
	local function tSummaryName()
		local tValue
		local tSounds = tAuraEnd:GetSounds(aName, aState)
		if not tAuraEnd:IsOn(aName, aState) then
			tValue = Sku.deEn("aus", "off", "non")
		elseif #tSounds == 0 then
			tValue = Sku.deEn("an, Name wird gesprochen", "on, name is spoken", "oui, le nom est dit")
		else
			tValue = Sku.deEn("an, ", "on, ", "oui, ") .. tSoundNames(tSounds)
		end
		return STATE_LABELS[aState]() .. ": " .. tValue
	end
	local tGroupNode = tNode(aParent, tSummaryName())
	tGroupNode.dynamic = true
	tGroupNode.RefreshLiveName = function(self) self.name = tSummaryName() end
	tGroupNode.BuildChildren = function(self)
		SkuOptions:MakeToggleNode(tNode(self, STATE_LABELS[aState]()), {
			label = STATE_LABELS[aState](),
			onLabel = Sku.deEn("an", "on", "oui"),
			offLabel = Sku.deEn("aus", "off", "non"),
			get = function() return tAuraEnd:IsOn(aName, aState) end,
			set = function(_, aOn) tAuraEnd:SetOn(aName, aState, aOn) end,
		})

		-- Several sounds: Enter adds or removes one and stays; they play in the order chosen.
		local function tSoundLabel()
			local tChosen = tAuraEnd:GetSounds(aName, aState)
			return "Sounds: " .. (#tChosen > 0 and tSoundNames(tChosen) or Sku.deEn("keiner", "none", "aucun"))
		end
		local tSoundMenu = tNode(self, tSoundLabel())
		tSoundMenu.dynamic = true
		tSoundMenu.RefreshLiveName = function(s) s.name = tSoundLabel() end
		tSoundMenu.BuildChildren = function(s)
			local tClear = tNode(s, Sku.deEn("Alle Sounds abwählen, Name sprechen", "Remove all sounds, speak the name", "Retirer tous les sons, dire le nom"))
			tClear.actionInPlace = true
			tClear.OnAction = function()
				tAuraEnd:ClearSounds(aName, aState)
				tSay(Sku.deEn("Alle abgewählt", "All removed", "Tous retirés"))
			end
			-- named like Sku's own sound list ("aura;sound#brass 1") plus the state, so the menu plays them on hover
			for _, tSound in ipairs(tSoundList()) do
				local function tLabel()
					if tAuraEnd:HasSound(aName, aState, tSound.key) then
						return tSound.full .. ";" .. Sku.deEn("ausgewählt", "selected", "choisi")
					end
					return tSound.full
				end
				local tEntry = tNode(s, tLabel())
				tEntry.actionInPlace = true
				tEntry.auraOutputKey = tSound.key
				tEntry.RefreshLiveName = function(e) e.name = tLabel() end
				tEntry.OnAction = function(e)
					if tAuraEnd:ToggleSound(aName, aState, tSound.key) then
						tAuraEnd:SetOn(aName, aState, true)
					end
					e:RefreshLiveName()
				end
			end
		end

		local tAlsoLabel = Sku.deEn("Name zusätzlich zum Sound sprechen", "Also speak the name after the sound", "Dire aussi le nom après le son")
		SkuOptions:MakeToggleNode(tNode(self, tAlsoLabel), {
			label = tAlsoLabel,
			onLabel = Sku.deEn("an", "on", "oui"),
			offLabel = Sku.deEn("aus", "off", "non"),
			get = function() return tAuraEnd:GetAlsoSpeak(aName, aState) end,
			set = function(_, aOn) tAuraEnd:SetAlsoSpeak(aName, aState, aOn) end,
		})
	end
end

local function tAuraStateText(aAura, aStates)
	local tBest
	for _, tId in ipairs(aAura.ids) do
		local tState = aStates[tId]
		if tState and (not tBest or tState.rank > tBest.rank) then tBest = tState end
	end
	if tBest then return tBest.text end
	if gChanged then
		return aAura.name .. ", " .. Sku.deEn("Stand erst nach dem Neuladen", "state after reload", "état après rechargement")
	end
	return aAura.name .. ", " .. Sku.deEn("wird gerade nicht angezeigt", "not displayed right now", "pas affichée")
end

-- Back to where the entry came from: hidden auras, or the items for an item aura.
local function tUntrackedCategory(aId)
	local tData = tDisplayData()
	local tDefault = tData and tData.cooldownDefaultsByID and tData.cooldownDefaultsByID[aId]
	if tDefault and tCategoryIn(tDefault.category, "EquipSlotTracked", "SpecAgnosticTracked") then
		return tDefault.category
	end
	return Enum.CooldownViewerCategory.HiddenPassive
end

local function tMenuMyAuras(aParent)
	local tMine = tNode(aParent, Sku.deEn("Meine Auren", "My auras", "Mes auras"))
	tMine.dynamic = true
	local function tBuildMine(self)
		if not SkuCore:IsModuleEnabled("AuraEnd") then
			tLabelNode(self, Sku.deEn("Aura-Ende-Ansage ist ausgeschaltet", "Aura end announcement is switched off", "L'annonce de fin d'aura est désactivée"))
		end
		tViewerOffWarning(self)
		local tList = tAuraList(tIsTracked)
		if not tList then
			tLabelNode(self, tNotLoadedText())
			return
		end
		-- only what the character can: an unlearned entry shows up once it is learned (learned ones are listed first)
		while #tList > 0 and not tList[#tList].known do
			table.remove(tList)
		end
		if #tList == 0 then
			tLabelNode(self, Sku.deEn("Noch keine Aura, nimm eine unter Aura hinzufügen auf", "No aura yet, add one under Add aura", "Aucune aura, ajoutez-en une"))
			return
		end
		local tStates = SkuCore.AuraEnd:GetStatesById()
		for _, tAura in ipairs(tList) do
			local tEntry = tNode(self, tAuraStateText(tAura, tStates))
			tEntry.dynamic = true
			tEntry.BuildChildren = function(s)
				tAnnounceNode(s, tAura.name, "missing")
				tAnnounceNode(s, tAura.name, "applied")
				tActiveBuffWarning(s)
				tNode(s, Sku.deEn("Nicht mehr überwachen", "Stop watching", "Ne plus surveiller")).OnAction = function()
					if tAssign(tAura.ids, tUntrackedCategory) then
						tSayChanged(tAura.name .. " " .. Sku.deEn("wird nicht mehr überwacht", "is no longer watched", "n'est plus surveillée"))
					end
				end
				tMenuReload(s)
			end
		end
	end
	tMine.BuildChildren = function(self)
		tBuildMine(self)
		tMenuReload(self)
	end
end

local function tMenuAddAura(aParent)
	local tAddNode = tNode(aParent, Sku.deEn("Aura hinzufügen", "Add aura", "Ajouter une aura"))
	tAddNode.dynamic = true
	tAddNode.BuildChildren = function(self)
		tViewerOffWarning(self)
		local tList = tAuraList(tIsAddable)
		if not tList then
			tLabelNode(self, tNotLoadedText())
		elseif #tList == 0 then
			tLabelNode(self, Sku.deEn("Keine weiteren Auren verfügbar", "No more auras available", "Aucune autre aura disponible"))
		else
			tActiveBuffWarning(self)
			for _, tAura in ipairs(tList) do
				local tLabel = tAura.name
				if not tAura.known then
					tLabel = tLabel .. ", " .. Sku.deEn("nicht gelernt", "not learned", "non appris")
				end
				-- inside: take it up, and set right away what will be heard of it
				local tAdded = false
				local tEntry = tNode(self, tLabel)
				tEntry.dynamic = true
				tEntry.RefreshLiveName = function(s)
					s.name = tAdded and (tAura.name .. ", " .. Sku.deEn("aufgenommen", "added", "ajoutée")) or tLabel
				end
				tEntry.BuildChildren = function(s)
					if tAdded then
						tLabelNode(s, Sku.deEn("Ist aufgenommen", "Is added", "Est ajoutée"))
					else
						tNode(s, Sku.deEn("Aura aufnehmen", "Add this aura", "Ajouter cette aura")).OnAction = function()
							if tAssign(tAura.ids, function() return Enum.CooldownViewerCategory.TrackedBuff end) then
								tAdded = true
								tSayChanged(tAura.name .. " " .. Sku.deEn("aufgenommen", "added", "ajoutée"))
							end
						end
					end
					tAnnounceNode(s, tAura.name, "missing")
					tAnnounceNode(s, tAura.name, "applied")
					tMenuReload(s)
				end
			end
		end
		tMenuReload(self)
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- "Meine Zauber": per spell (and equipped item) with a cooldown whether "ready again" is announced (spellReady.lua).
-- The announcement does not depend on what the cooldown manager displays, so nothing is moved here.
local function tIsSpellEntry(aCategory)
	return tCategoryIn(aCategory, "Essential", "Utility", "HiddenActive", "EquipSlotEssential", "SpecAgnosticEssential")
end

-- whether the game knows a cooldown of its own for the entry (its alert editor asks the same)
local function tHasCooldown(aId)
	if not (C_CooldownViewer and C_CooldownViewer.GetValidAlertTypes and Enum.CooldownViewerAlertEventType) then return true end
	local tTypes = C_CooldownViewer.GetValidAlertTypes(aId)
	if type(tTypes) ~= "table" then return true end
	for _, tType in ipairs(tTypes) do
		if tType == Enum.CooldownViewerAlertEventType.Available or tType == Enum.CooldownViewerAlertEventType.OnCooldown then
			return true
		end
	end
	return false
end

-- { key (the setting and the spoken name), label }, sorted by name; nil: no data yet
local function tSpellList()
	local tData = tDisplayData()
	if not tData or not tData.orderedCooldownIDs then return nil end
	local tList, tSeen = {}, {}
	for _, tId in ipairs(tData.orderedCooldownIDs) do
		local tInfo = tData.cooldownInfoByID[tId]
		if tInfo and tIsSpellEntry(tInfo.category) and tInfo.isKnown ~= false
			and not (CDM_HIDE_INVISIBLE_ITEMS and tInfo.isInvisible) then
			local tKey, tLabel
			if tInfo.equipSlot then
				-- the setting belongs to the slot, whatever is worn in it
				tKey = SkuCore.AuraEnd:SlotLabel(tInfo.equipSlot)
				local tItem = SkuCore.AuraEnd:SlotItemName(tInfo.equipSlot)
				tLabel = tItem and (tKey .. ", " .. tItem) or nil
			elseif tHasCooldown(tId) then
				tKey = SkuCore.AuraEnd:NameFromInfo(tInfo)
				tLabel = tKey
			end
			if tKey and tLabel and not tSeen[tKey] then
				tSeen[tKey] = true
				tList[#tList + 1] = { key = tKey, label = tLabel, item = tInfo.equipSlot ~= nil }
			end
		end
	end
	table.sort(tList, function(a, b) return a.key < b.key end)
	return tList
end

-- one entry with its announcement: the label says when it is on, inside are the settings
local function tWatchEntry(aParent, aKey, aLabel, aState)
	local function tLabel()
		if SkuCore.AuraEnd:IsOn(aKey, aState) then
			return aLabel .. ", " .. Sku.deEn("Ansage an", "announced", "annoncé")
		end
		return aLabel
	end
	local tEntry = tNode(aParent, tLabel())
	tEntry.dynamic = true
	tEntry.RefreshLiveName = function(s) s.name = tLabel() end
	tEntry.BuildChildren = function(s)
		tAnnounceNode(s, aKey, aState)
		tMenuReload(s)
	end
end

local function tMenuMySpells(aParent)
	local tMine = tNode(aParent, Sku.deEn("Meine Zauber", "My spells", "Mes sorts"))
	tMine.dynamic = true
	tMine.BuildChildren = function(self)
		local tAll = tSpellList()
		local tList = {}
		for _, tSpell in ipairs(tAll or {}) do
			if not (tSpell.item and SkuCore.ItemWatch) then tList[#tList + 1] = tSpell end
		end
		if not tAll then
			tLabelNode(self, tNotLoadedText())
		elseif #tList == 0 then
			tLabelNode(self, Sku.deEn("Keine Zauber mit Abklingzeit", "No spells with a cooldown", "Aucun sort avec recharge"))
		else
			for _, tSpell in ipairs(tList) do
				tWatchEntry(self, tSpell.key, tSpell.label, "ready")
			end
		end
		tMenuReload(self)
	end
end

-- "Meine Gegenstaende": consumables (itemWatch.lua) and the equipped items with a cooldown (spellReady.lua)
local function tMenuMyItems(aParent)
	local tMine = tNode(aParent, Sku.deEn("Meine Gegenstände", "My items", "Mes objets"))
	tMine.dynamic = true
	tMine.BuildChildren = function(self)
		tWatchEntry(self, SkuCore.ItemWatch.BUFFS,
			Sku.deEn("Essen, Elixiere und Fläschchen", "Food, elixirs and flasks", "Nourriture, élixirs et flacons"), "itembuff")
		tWatchEntry(self, SkuCore.ItemWatch.POTIONS, Sku.deEn("Tränke", "Potions", "Potions"), "potion")
		for _, tEntry in ipairs(tSpellList() or {}) do
			if tEntry.item then tWatchEntry(self, tEntry.key, tEntry.label, "ready") end
		end
		tMenuReload(self)
	end
end

SkuMenu:RegisterModule("CooldownManager", {
	label = function() return Sku.deEn("Cooldown Manager", "Cooldown manager", "Gestionnaire de recharge") end,
	build = function(entry)
		if SkuCore.AuraEnd then
			tMenuMyAuras(entry)
			tMenuAddAura(entry)
			if SkuCore.SpellReady then tMenuMySpells(entry) end
			if SkuCore.ItemWatch then tMenuMyItems(entry) end
		end

		-- the game's switch for the whole cooldown manager (CVar cooldownViewerEnabled)
		if SkuCore.AuraEnd then
			local tOn = SkuCore.AuraEnd:IsViewerEnabled()
			local tSwitch = SkuOptions:InjectMenuItems(entry, {Sku.deEn("Cooldown Manager ist ", "Cooldown manager is ", "Le gestionnaire de recharge est ")
				.. (tOn and Sku.deEn("an", "on", "activé") or Sku.deEn("aus", "off", "désactivé"))
				.. ", " .. Sku.deEn("Enter schaltet um", "Enter switches", "Entrée bascule")}, SkuGenericMenuItem)
			tSwitch.OnAction = function()
				local tNow = SkuCore.AuraEnd:IsViewerEnabled()
				if InCombatLockdown() then
					tSay(Sku.deEn("Im Kampf nicht möglich", "Not possible in combat", "Impossible en combat"))
					return
				end
				if SkuCore.AuraEnd:SetViewerEnabled(not tNow) then
					tSay(not tNow and Sku.deEn("Cooldown Manager an", "Cooldown manager on", "Gestionnaire activé")
						or Sku.deEn("Cooldown Manager aus", "Cooldown manager off", "Gestionnaire désactivé"))
				else
					tSay(Sku.deEn("Das Spiel erlaubt es gerade nicht", "The game does not allow it right now", "Le jeu ne le permet pas pour l'instant"))
				end
			end
		end

		local tOpen = SkuOptions:InjectMenuItems(entry, {Sku.deEn("Spielfenster öffnen", "Open game window", "Ouvrir la fenêtre du jeu")}, SkuGenericMenuItem)
		tOpen.OnAction = function() tOpenWindow() end
		tMenuReload(entry)
	end,
})

-- in the root menu just before Einstellungen
for tIndex, tId in ipairs(SkuMenu.rootLayout) do
	if tId == "Einstellungen" then
		table.insert(SkuMenu.rootLayout, tIndex, "CooldownManager")
		break
	end
end
