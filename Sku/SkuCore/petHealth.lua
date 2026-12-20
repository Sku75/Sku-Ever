---------------------------------------------------------------------------------------------------------------------------------------
-- Pet health by key (SKU_KEY_PETHEALTH, no default key, set in the key menu; dispatched in SkuZOptions/Core.lua like
-- SKU_KEY_TARGETHEALTH, so it also works in combat). Spoken as "Pet <percent>", rounded up like Blizzard's combat audio
-- alerts (CombatAudioAlertManagerMixin:GetUnitHealthPercent: math.ceil): a living pet is never "0".
-- On WoW Forever the pet's health is a secret value: Sku cannot read, compare or calculate with it, only hand it to the
-- speech output (SkuVoice:SpeakSecretText). The rounding then comes from a curve, the only arithmetic allowed on a secret.
---------------------------------------------------------------------------------------------------------------------------------------
local L = Sku.L

-- [0, 1] -> [0.999, 100.999]; "%d" cuts the fraction, so this is math.ceil of the percentage (a dead pet stays 0, 0.4 % becomes 1).
local tCeilTo100

function SkuCore:SpeakPetHealth()
	if not UnitExists("pet") then
		SkuOptions.Voice:OutputStringBTtts(L["No pet"], true, true, 0.2)
		return
	end
	local tMax = UnitHealthMax("pet")
	local tHealth = UnitHealth("pet")
	-- Either value can be secret on its own: the max can be readable while the current health is not.
	if Sku.IsSecret(tMax) or Sku.IsSecret(tHealth) then
		if not tCeilTo100 then
			tCeilTo100 = C_CurveUtil.CreateCurve()
			tCeilTo100:SetType(Enum.LuaCurveType.Linear)
			tCeilTo100:AddPoint(0.0, 0.999)
			tCeilTo100:AddPoint(1.0, 100.999)
		end
		SkuOptions.Voice:SpeakSecretText(L["Pet %d"], UnitHealthPercent("pet", true, tCeilTo100))
		return
	end
	local tPercent = tMax > 0 and math.ceil(tHealth / tMax * 100) or 0
	SkuOptions.Voice:OutputStringBTtts(string.format(L["Pet %d"], tPercent), true, true, 0.2)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Automatic announcement in combat (WoW Forever only, setting petHealthAuto, default on): while the player is in combat and has a
-- living pet, the pet's health is spoken every PET_HEALTH_AUTO_INTERVAL seconds, the first time a few seconds after the fight
-- starts. The value is secret, so it cannot be compared against a threshold ("only below 50 %"); a fixed interval is the only
-- thing that can be decided without reading it. The key (SKU_KEY_PETHEALTH) works as before, whatever this setting says.
---------------------------------------------------------------------------------------------------------------------------------------
local PET_HEALTH_AUTO_INTERVAL = 10   -- default; the player can choose one of PET_HEALTH_INTERVALS (setting petHealthInterval)
local PET_HEALTH_AUTO_FIRST = 4
local PET_HEALTH_INTERVALS = {5, 10, 15, 20}

local function tPetHealthInterval()
	if not (SkuSettings and SkuSettings.Get) then return PET_HEALTH_AUTO_INTERVAL end
	local tOk, tVal = pcall(SkuSettings.Get, SkuSettings, "SkuCore", "petHealthInterval")
	if not tOk or type(tVal) ~= "number" then return PET_HEALTH_AUTO_INTERVAL end
	for _, v in ipairs(PET_HEALTH_INTERVALS) do
		if v == tVal then return tVal end
	end
	return PET_HEALTH_AUTO_INTERVAL
end

local function tPetHealthAutoEnabled()
	if not Sku.isForever then return false end
	if not (SkuSettings and SkuSettings.Get) then return true end
	local tOk, tVal = pcall(SkuSettings.Get, SkuSettings, "SkuCore", "petHealthAuto")
	if not tOk then return true end
	return tVal ~= false
end

local tPetHealthTicker
local tPetHealthFirst

local function tPetHealthAutoStop()
	if tPetHealthTicker then tPetHealthTicker:Cancel() tPetHealthTicker = nil end
	if tPetHealthFirst then tPetHealthFirst:Cancel() tPetHealthFirst = nil end
end

local function tPetHealthAutoTick()
	if not UnitAffectingCombat("player") then
		tPetHealthAutoStop()
		return
	end
	if not UnitExists("pet") then return end
	local tDead = UnitIsDead("pet")
	if not Sku.IsSecret(tDead) and tDead then return end
	if tPetHealthAutoEnabled() then
		SkuCore:SpeakPetHealth()
	end
end

local tPetHealthAutoFrame = CreateFrame("Frame")
tPetHealthAutoFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
tPetHealthAutoFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
tPetHealthAutoFrame:SetScript("OnEvent", function(self, aEvent)
	tPetHealthAutoStop()
	if aEvent == "PLAYER_REGEN_DISABLED" and tPetHealthAutoEnabled() then
		tPetHealthFirst = C_Timer.NewTimer(PET_HEALTH_AUTO_FIRST, function()
			tPetHealthFirst = nil
			tPetHealthAutoTick()
			if UnitAffectingCombat("player") then
				tPetHealthTicker = C_Timer.NewTicker(tPetHealthInterval(), tPetHealthAutoTick)
			end
		end)
	end
end)

-- Einstellungen -> Allgemein: "Pet-Gesundheit im Kampf automatisch ansagen" (only offered on Forever).
function SkuCore.PetHealthAutoMenuBuilder(aParentEntry)
	if not Sku.isForever then return end
	local tNewMenuEntry = SkuOptions:InjectMenuItems(aParentEntry, {
		Sku.deEn("Pet-Gesundheit im Kampf automatisch ansagen",
			"Announce pet health automatically in combat",
			"Annoncer automatiquement la santé du familier en combat"),
	}, SkuGenericMenuItem)
	tNewMenuEntry.sorting = true
	tNewMenuEntry.GetCurrentValue = function(self, aValue, aName)
		if tPetHealthAutoEnabled() == true then
			return L["Yes"]
		else
			return L["No"]
		end
	end
	tNewMenuEntry.OnAction = function(self, aValue, aName)
		if aName == L["No"] then
			SkuSettings:Set("SkuCore", "petHealthAuto", false)
		elseif aName == L["Yes"] then
			SkuSettings:Set("SkuCore", "petHealthAuto", true)
		end
	end
	SkuOptions:MakeInPlaceToggle(tNewMenuEntry, L["No"], L["Yes"])

	-- Interval between the announcements (5, 10, 15 or 20 seconds). Takes effect with the next fight.
	local function tLabel(aSeconds)
		return aSeconds..Sku.deEn(" Sekunden", " seconds", " secondes")
	end
	local tIntervalEntry = SkuOptions:InjectMenuItems(aParentEntry, {
		Sku.deEn("Pet-Gesundheit im Kampf: Abstand der Ansagen",
			"Pet health in combat: time between announcements",
			"Santé du familier en combat : intervalle entre les annonces"),
	}, SkuGenericMenuItem)
	tIntervalEntry.sorting = true
	tIntervalEntry.isSelect = true
	tIntervalEntry.dynamic = true
	tIntervalEntry.GetCurrentValue = function(self, aValue, aName)
		return tLabel(tPetHealthInterval())
	end
	tIntervalEntry.OnAction = function(self, aValue, aName)
		local tSeconds = tonumber(string.match(tostring(aName or ""), "%d+"))
		for _, v in ipairs(PET_HEALTH_INTERVALS) do
			if v == tSeconds then
				SkuSettings:Set("SkuCore", "petHealthInterval", v)
				return
			end
		end
	end
	tIntervalEntry.BuildChildren = function(self)
		for _, v in ipairs(PET_HEALTH_INTERVALS) do
			SkuOptions:InjectMenuItems(self, {tLabel(v)}, SkuGenericMenuItem)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Party health in Sku's voice (WoW Forever only, per character, default off). Blizzard's party health monitor keeps
-- deciding WHO is announced (its list CombatAudioAlertManager.partyHealthInfo.unitInfo, so its threshold and dead check
-- apply); its own speech is set to volume 0 and Sku speaks the member number instead, with pitch, speed and the pause
-- before the next one following the health. Health is secret: it only ever goes through curves into the SAPI tags of the
-- spoken text. The next number is spoken when the previous one (pause included) has finished.
---------------------------------------------------------------------------------------------------------------------------------------
local GV_WORDS = {"one", "two", "three", "four", "five"}
local GV_UNITS = {"player", "party1", "party2", "party3", "party4"} -- Blizzard's order: "one" is the player
local GV_VOLUMES = {100, 80, 60, 40, 20}
local GV_TIMEOUT = 14 -- longer than the longest pause (level 1, slowest frequency: 10.5 s)
-- After a stop (Sku stops whatever speaks for a key press or a priority line) the number may be gone without any event:
-- go on this many seconds later. The word itself is over by then, only its pause could still run.
local GV_AFTER_STOP = 1.5
-- How urgent the voice gets (setting urgencyLevel, 1 .. 5): curve points {health, value}. rate and pitch are the SAPI
-- scales, level is the loudness in percent, pause the milliseconds after the number (Blizzard's frequency setting scales
-- it), echoes the loudness of the same number said again (silent above the limit: the health is secret, so the repetition
-- is always in the text and only its loudness can follow it).
-- Measured with David: the pitch stops at -10 and 10, and above rate 7 a word gets so short that it is also much quieter.
local GV_URGENCY = {
	{
		rate = {{0, 0}, {1, -5}}, pitch = {{0, 0}, {1, -10}}, level = {{0, 90}, {1, 60}},
		pause = {{0, 1800}, {1, 7000}},
	},
	{
		rate = {{0, 3}, {1, -3}}, pitch = {{0, 6}, {1, -10}}, level = {{0, 100}, {1, 75}},
		pause = {{0, 700}, {1, 4600}},
	},
	{
		rate = {{0, 6}, {0.5, 3}, {0.7, 0}, {1, -3}}, pitch = {{0, 10}, {0.3, 8}, {0.5, 3}, {0.7, -3}, {1, -10}},
		level = {{0, 100}, {0.5, 100}, {0.7, 90}, {1, 75}}, pause = {{0, 50}, {0.3, 250}, {0.5, 900}, {0.7, 2200}, {1, 4000}},
	},
	{
		rate = {{0, 6}, {0.5, 4}, {0.7, 1}, {1, -3}}, pitch = {{0, 10}, {0.3, 9}, {0.5, 4}, {0.7, -2}, {1, -10}},
		level = {{0, 100}, {0.5, 100}, {0.7, 90}, {1, 75}}, pause = {{0, 50}, {0.3, 150}, {0.5, 600}, {0.7, 1900}, {1, 3700}},
		echoes = {{{0, 100}, {0.4, 100}, {0.41, 0}, {1, 0}}},
	},
	{
		rate = {{0, 7}, {0.5, 6}, {0.7, 4}, {1, 0}}, pitch = {{0, 10}, {0.3, 10}, {0.5, 8}, {0.7, 3}, {1, -8}},
		level = {{0, 100}, {1, 100}}, pause = {{0, 0}, {0.45, 0}, {0.5, 100}, {0.7, 500}, {1, 2000}},
		echoes = {{{0, 100}, {0.7, 100}, {0.71, 0}, {1, 0}}, {{0, 100}, {0.45, 100}, {0.46, 0}, {1, 0}}},
	},
}
local GV_URGENCY_DEFAULT = 3
-- Speed of the row (key SKU_KEY_DOMONITORPARTYHEALTH2CONTI), 1 slow .. 10 fast
local GV_ROW_SPEEDS = 10
local GV_ROW_SPEED_DEFAULT = 6
-- a spoken number is over after this many seconds at the latest; what follows is only its pause
local GV_WORD_SECONDS = 0.45

local gvBusy, gvBusyUntil, gvLast, gvSpokenAt, gvRowRunning = false, 0, 0, 0, false
local gvTicker
local gvCurves = {}

local function gvCfg()
	local t = SkuSettings:Sub("SkuCore", nil, "char")
	if type(t.groupVoice) ~= "table" then t.groupVoice = {enabled = false, volume = 100} end
	return t.groupVoice
end

local function gvDiag()
	local g = SkuSettings:Sub("SkuCore", nil, "global")
	if type(g.groupVoiceDiag) ~= "table" then g.groupVoiceDiag = {spoken = 0, finished = 0, timeouts = 0, stopped = 0, maxListed = 0} end
	g.groupVoiceDiag.stopped = g.groupVoiceDiag.stopped or 0
	return g.groupVoiceDiag
end

local function gvVoice()
	local tVoices = C_VoiceChat.GetTtsVoices() or {}
	local tWanted = gvCfg().voice
	for _, v in ipairs(tVoices) do
		if v.name == tWanted then return v end
	end
	for _, tName in ipairs({"David Desktop", "David"}) do
		for _, v in ipairs(tVoices) do
			if string.find(v.name, tName, 1, true) then return v end
		end
	end
end

local function gvList()
	local tManager = CombatAudioAlertManager
	local tInfo = tManager and tManager.partyHealthInfo
	return tInfo and tInfo.unitInfo
end

local function gvUrgency()
	local tCfg = gvCfg()
	if tCfg.urgency then -- 0.95 had three levels, now 2 to 4
		tCfg.urgencyLevel = tCfg.urgencyLevel or tCfg.urgency + 1
		tCfg.urgency = nil
	end
	local tValue = tCfg.urgencyLevel
	return GV_URGENCY[tValue] and tValue or GV_URGENCY_DEFAULT
end

local function gvRowSpeed()
	local tValue = tonumber(gvCfg().rowSpeed) or GV_ROW_SPEED_DEFAULT
	return math.min(GV_ROW_SPEEDS, math.max(1, tValue))
end

local function gvCurve(aKey, aPoints, aScale)
	local tCurve = gvCurves[aKey]
	if not tCurve then
		tCurve = C_CurveUtil.CreateCurve()
		tCurve:SetType(Enum.LuaCurveType.Linear)
		for _, tPoint in ipairs(aPoints) do
			tCurve:AddPoint(tPoint[1], tPoint[2] * (aScale or 1))
		end
		gvCurves[aKey] = tCurve
	end
	return tCurve
end

-- Scaled 1.5 .. 0.5 by the player's frequency setting, like Blizzard's interval (GetPartyHealthUpdateFrequency).
local function gvPauseCurve()
	local tMin, tMax = Constants.CAAConstants.CAAFrequencyMin, Constants.CAAConstants.CAAFrequencyMax
	local tSetting = tonumber(GetCVar("CAAPartyHealthFrequency")) or 0
	local tScale = 1.5 - (tSetting - tMin) / (tMax - tMin)
	return gvCurve("pause"..gvUrgency().."/"..tostring(tSetting), GV_URGENCY[gvUrgency()].pause, tScale)
end

-- One number as SAPI text. aEval(curve) gives the (secret) value of a curve for the member's health.
local function gvNumberText(aWord, aEval, aWithPause)
	local tKey, tSet = gvUrgency(), GV_URGENCY[gvUrgency()]
	local tRate, tPitch = aEval(gvCurve("rate"..tKey, tSet.rate)), aEval(gvCurve("pitch"..tKey, tSet.pitch))
	local tEcho = ""
	for x, tPoints in ipairs(tSet.echoes or {}) do
		tEcho = string.format('%s<silence msec="40"/><volume level="%d">%s</volume>', tEcho, aEval(gvCurve("echo"..x.."/"..tKey, tPoints)), aWord)
	end
	local tPause = 0
	if aWithPause then tPause = aEval(gvPauseCurve()) end
	return string.format('<rate absspeed="%d"><pitch absmiddle="%d"><volume level="%d">%s</volume>%s</pitch></rate><silence msec="%d"/>',
		tRate, tPitch, aEval(gvCurve("level"..tKey, tSet.level)), aWord, tEcho, tPause)
end

local function gvDone()
	gvBusy, gvRowRunning = false, false
	gvDiag().finished = gvDiag().finished + 1
end

local function gvStopped()
	if not gvBusy then return end
	gvRowRunning = false -- the key may start the row again at once
	local tUntil = GetTime() + GV_AFTER_STOP
	if tUntil < gvBusyUntil then
		gvBusyUntil = tUntil
		gvDiag().stopped = gvDiag().stopped + 1
	end
end

-- true = spoken, false = not now (Sku's own line is just starting), nil = no voice
local function gvSpeak(aIndex, aWithPause)
	local tVoice = gvVoice()
	if not tVoice then return nil end
	local tUnit = GV_UNITS[aIndex]
	local tText = gvNumberText(GV_WORDS[aIndex], function(aCurve) return UnitHealthPercent(tUnit, true, aCurve) end, aWithPause)
	-- beside Sku's queue: the pause must not hold back Sku's other speech
	return SkuOptions.Voice:SpeakOverlap(tVoice.voiceID, tText, gvCfg().volume or 100, gvDone, gvStopped)
end

local function gvPump()
	local tList = gvList()
	if not tList then return end
	local tCount = 0
	for _ in pairs(tList) do tCount = tCount + 1 end
	if tCount == 0 then return end
	local tDiag = gvDiag()
	if tCount > tDiag.maxListed then tDiag.maxListed = tCount end
	if gvBusy then
		if GetTime() < gvBusyUntil then return end
		tDiag.timeouts = tDiag.timeouts + 1
		gvBusy, gvRowRunning = false, false
	end
	for x = 1, #GV_UNITS do
		local tIndex = (gvLast + x - 1) % #GV_UNITS + 1
		if tList[GV_UNITS[tIndex]] then
			-- busy before the call: the events can arrive inside it
			gvBusy, gvBusyUntil = true, GetTime() + GV_TIMEOUT
			if gvSpeak(tIndex, true) then
				gvLast, gvSpokenAt = tIndex, GetTime()
				tDiag.spoken = tDiag.spoken + 1
			else
				gvBusy = false -- the same one again with the next tick
			end
			return
		end
	end
end

-- A text of several numbers as one utterance. The monitor waits until it is over (gvBusy); a number that is being spoken
-- right now is let finish first. aEstimate = its length in seconds, in case the finish is never reported.
local gvRowPending = false
local function gvSpeakRow(aBuildText, aEstimate)
	if gvRowPending or (gvRowRunning and GetTime() < gvBusyUntil) then return end
	if not gvVoice() then
		SkuOptions.Voice:OutputStringBTtts(Sku.deEn("Stimme nicht gefunden", "Voice not found", "Voix introuvable"), true, true, 0.2)
		return
	end
	gvRowPending = true
	gvBusy, gvBusyUntil = true, GetTime() + 2 -- no new number from the monitor while waiting
	local tTries = 0
	local function tTry()
		gvRowPending = false
		gvBusy, gvRowRunning, gvBusyUntil = true, true, GetTime() + aEstimate
		if SkuOptions.Voice:SpeakOverlap(gvVoice().voiceID, aBuildText(), gvCfg().volume or 100, gvDone, gvStopped) then return end
		gvRowRunning = false
		tTries = tTries + 1
		if tTries > 20 then gvBusy = false return end
		gvRowPending = true
		C_Timer.After(0.05, tTry)
	end
	local tWait = gvSpokenAt + GV_WORD_SECONDS - GetTime()
	if tWait > 0 then C_Timer.After(tWait, tTry) else tTry() end
end

-- Key SKU_KEY_DOMONITORPARTYHEALTH2CONTI on Forever: every living member once, in order, whatever the health. The pitch
-- follows the health, the speed is the player's setting (rowSpeed) and the same for all.
function SkuCore:GroupVoiceRow()
	if not Sku.isForever or not SkuSettings then return end
	local tMembers = {}
	for tIndex, tUnit in ipairs(GV_UNITS) do
		if UnitExists(tUnit) and UnitIsConnected(tUnit) and not UnitIsDeadOrGhost(tUnit) then
			tMembers[#tMembers + 1] = tIndex
		end
	end
	if #tMembers == 0 then return end
	local tSpeed = gvRowSpeed()
	local tRate = math.floor(-4 + (tSpeed - 1) * 14 / (GV_ROW_SPEEDS - 1) + 0.5)
	local tGap = math.floor((GV_ROW_SPEEDS - tSpeed) * 60 + 0.5)
	gvSpeakRow(function()
		local tText = ""
		for _, tIndex in ipairs(tMembers) do
			-- format, not "..": the text is secret from the first number on
			tText = string.format('%s<rate absspeed="%d"><pitch absmiddle="%d">%s</pitch></rate><silence msec="%d"/>', tText, tRate,
				UnitHealthPercent(GV_UNITS[tIndex], true, gvCurve("pitch"..gvUrgency(), GV_URGENCY[gvUrgency()].pitch)), GV_WORDS[tIndex], tGap)
		end
		return tText
	end, #tMembers * (0.85 - 0.05 * tSpeed + tGap / 1000) + 0.5)
end

-- Menu: "one" at 100, 70, 50, 30 and 10 percent with the pauses of the monitor
local function gvSample()
	gvSpeakRow(function()
		local tText = ""
		for _, tHealth in ipairs({1, 0.7, 0.5, 0.3, 0.1}) do
			tText = tText..gvNumberText(GV_WORDS[1], function(aCurve) return aCurve:Evaluate(tHealth) end, true)
		end
		return tText
	end, 60)
end

-- Blizzard's volume is one setting for the whole account, Sku's switch is per character: remember the volume when
-- muting and give it back on a character (or after switching) that has Sku's voice off.
local function gvApply()
	if not (Sku.isForever and C_CombatAudioAlert and SkuSettings) then return end
	local tCategory = Enum.CombatAudioAlertCategory.PartyHealth
	local g = SkuSettings:Sub("SkuCore", nil, "global")
	local tActive = gvCfg().enabled == true and gvList() ~= nil and gvVoice() ~= nil
	if tActive then
		local tVolume = C_CombatAudioAlert.GetCategoryVolume(tCategory)
		if tVolume > 0 then
			g.groupVoiceBlizzVolume = tVolume
			C_CombatAudioAlert.SetCategoryVolume(tCategory, 0)
		end
		if not gvTicker then gvTicker = C_Timer.NewTicker(0.2, gvPump) end
	else
		if gvTicker then gvTicker:Cancel() gvTicker = nil end
		gvBusy = false
		if g.groupVoiceBlizzVolume then
			C_CombatAudioAlert.SetCategoryVolume(tCategory, g.groupVoiceBlizzVolume)
			g.groupVoiceBlizzVolume = nil
		end
	end
end

if Sku.isForever then
	local tFrame = CreateFrame("Frame")
	tFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	tFrame:SetScript("OnEvent", function()
		C_Timer.After(5, gvApply)
	end)
end

-- Monitor -> Gesundheit und Ressourcen -> Gruppen Gesundheit Sku Stimme
function SkuCore.GroupVoiceMenuBuilder(aParentEntry)
	if not Sku.isForever then return end
	local tOnOff = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Aktiviert", "Enabled", "Activé")}, SkuGenericMenuItem)
	tOnOff.sorting = true
	tOnOff.GetCurrentValue = function()
		return gvCfg().enabled and L["Yes"] or L["No"]
	end
	tOnOff.OnAction = function(self, aValue, aName)
		if aName == L["No"] then
			gvCfg().enabled = false
		elseif aName == L["Yes"] then
			gvCfg().enabled = true
		end
		gvApply()
	end
	SkuOptions:MakeInPlaceToggle(tOnOff, L["No"], L["Yes"])

	local tVoiceEntry = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Stimme", "Voice", "Voix")}, SkuGenericMenuItem)
	tVoiceEntry.isSelect = true
	tVoiceEntry.dynamic = true
	tVoiceEntry.GetCurrentValue = function()
		local v = gvVoice()
		return v and v.name or L["Empty"]
	end
	tVoiceEntry.OnAction = function(self, aValue, aName)
		for _, v in ipairs(C_VoiceChat.GetTtsVoices() or {}) do
			if v.name == aName then gvCfg().voice = v.name end
		end
		gvApply()
	end
	tVoiceEntry.BuildChildren = function(self)
		for _, v in ipairs(C_VoiceChat.GetTtsVoices() or {}) do
			SkuOptions:InjectMenuItems(self, {v.name}, SkuGenericMenuItem)
		end
	end

	local tVolumeEntry = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Lautstärke", "Volume", "Volume")}, SkuGenericMenuItem)
	tVolumeEntry.isSelect = true
	tVolumeEntry.dynamic = true
	tVolumeEntry.GetCurrentValue = function()
		return tostring(gvCfg().volume or 100)
	end
	tVolumeEntry.OnAction = function(self, aValue, aName)
		local tVolume = tonumber(aName)
		if tVolume then gvCfg().volume = tVolume end
	end
	tVolumeEntry.BuildChildren = function(self)
		for _, v in ipairs(GV_VOLUMES) do
			SkuOptions:InjectMenuItems(self, {tostring(v)}, SkuGenericMenuItem)
		end
	end

	local tUrgencyNames = {
		Sku.deEn("Stufe 1, sehr ruhig", "Level 1, very calm", "Niveau 1, très calme"),
		Sku.deEn("Stufe 2, ruhig", "Level 2, calm", "Niveau 2, calme"),
		Sku.deEn("Stufe 3, dringend", "Level 3, urgent", "Niveau 3, urgent"),
		Sku.deEn("Stufe 4, Alarm, unter 40 Prozent doppelt", "Level 4, alarm, twice below 40 percent", "Niveau 4, alarme, deux fois sous 40 pour cent"),
		Sku.deEn("Stufe 5, extrem, unter 70 Prozent doppelt, unter 45 Prozent dreifach", "Level 5, extreme, twice below 70 percent, three times below 45 percent", "Niveau 5, extrême, deux fois sous 70 pour cent, trois fois sous 45 pour cent"),
	}
	local tUrgencyEntry = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Dringlichkeit bei wenig Leben", "Urgency at low health", "Urgence à faible santé")}, SkuGenericMenuItem)
	tUrgencyEntry.isSelect = true
	tUrgencyEntry.dynamic = true
	tUrgencyEntry.GetCurrentValue = function()
		return tUrgencyNames[gvUrgency()]
	end
	tUrgencyEntry.OnAction = function(self, aValue, aName)
		for x, tName in ipairs(tUrgencyNames) do
			if tName == aName then gvCfg().urgencyLevel = x end
		end
	end
	tUrgencyEntry.BuildChildren = function(self)
		for _, tName in ipairs(tUrgencyNames) do
			SkuOptions:InjectMenuItems(self, {tName}, SkuGenericMenuItem)
		end
	end

	local tSampleEntry = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Hörprobe von vollem zu wenig Leben", "Sample from full to low health", "Essai de pleine à faible santé")}, SkuGenericMenuItem)
	tSampleEntry.OnAction = function()
		C_Timer.After(2, gvSample)
	end

	local tRowEntry = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Geschwindigkeit der Gruppenreihe", "Speed of the group row", "Vitesse de la série du groupe")}, SkuGenericMenuItem)
	tRowEntry.isSelect = true
	tRowEntry.dynamic = true
	tRowEntry.GetCurrentValue = function()
		return tostring(gvRowSpeed())
	end
	tRowEntry.OnAction = function(self, aValue, aName)
		if tonumber(aName) then gvCfg().rowSpeed = tonumber(aName) end
	end
	tRowEntry.BuildChildren = function(self)
		for x = 1, GV_ROW_SPEEDS do
			SkuOptions:InjectMenuItems(self, {tostring(x)}, SkuGenericMenuItem)
		end
	end

	-- speaks "one" with the player's own health, without the pause: works without a group
	local tTest = SkuOptions:InjectMenuItems(aParentEntry, {Sku.deEn("Testansage mit meinem Leben", "Test with my health", "Essai avec ma santé")}, SkuGenericMenuItem)
	tTest.OnAction = function()
		C_Timer.After(2, function()
			if gvSpeak(1, false) == nil then
				SkuOptions.Voice:OutputStringBTtts(Sku.deEn("Stimme nicht gefunden", "Voice not found", "Voix introuvable"), true, true, 0.2)
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Blizzard's party health monitor per character (WoW Forever only). The setting (CVar CAAPartyHealthPercent, "0" = off)
-- belongs to the whole account: remember it per character at logout and set it again at login. A character without a
-- remembered value starts with the monitor off. The threshold the account had before the first such character is kept
-- (groupMonitorDefault): the key switches the monitor on with it.
---------------------------------------------------------------------------------------------------------------------------------------
if Sku.isForever then
	local CVAR = "CAAPartyHealthPercent"
	local tRestored = false
	local tFrame = CreateFrame("Frame")
	tFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	tFrame:RegisterEvent("PLAYER_LOGOUT")
	tFrame:SetScript("OnEvent", function(self, aEvent)
		if aEvent == "PLAYER_LOGOUT" then
			-- not before the restore, or another character's value would be saved for this one
			if tRestored then
				local tChar = SkuSettings:Sub("SkuCore", nil, "char")
				tChar.groupMonitorPercent = GetCVar(CVAR)
				if tChar.groupMonitorPercent ~= "0" then tChar.groupMonitorLast = tChar.groupMonitorPercent end
			end
			return
		end
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		C_Timer.After(2, function()
			if GetCVar(CVAR) == nil then return end
			local tChar, tGlobal = SkuSettings:Sub("SkuCore", nil, "char"), SkuSettings:Sub("SkuCore", nil, "global")
			if tGlobal.groupMonitorDefault == nil then
				tGlobal.groupMonitorDefault = GetCVar(CVAR) ~= "0" and GetCVar(CVAR) or "1"
			end
			SetCVar(CVAR, tChar.groupMonitorPercent or "0")
			tRestored = true
		end)
	end)
end

-- Key SKU_KEY_GROUPMONITOR: party monitor off ("single announcements": Blizzard's own health speaks again) or back on
-- with the threshold this character used last, or else the one the account had ("1" = under 100 %, if none). Remembered
-- per character.
function SkuCore:ToggleGroupMonitor()
	if not Sku.isForever then return end
	local CVAR = "CAAPartyHealthPercent"
	local tValue = GetCVar(CVAR)
	if tValue == nil then return end
	local tChar = SkuSettings:Sub("SkuCore", nil, "char")
	local tText
	if tValue ~= "0" then
		tChar.groupMonitorLast = tValue
		SetCVar(CVAR, "0")
		tText = Sku.deEn("Einzelansage", "Single announcements", "Annonces individuelles")
	else
		SetCVar(CVAR, tChar.groupMonitorLast or SkuSettings:Sub("SkuCore", nil, "global").groupMonitorDefault or "1")
		tText = Sku.deEn("Gruppenansage", "Group announcements", "Annonces de groupe")
	end
	tChar.groupMonitorPercent = GetCVar(CVAR)
	SkuOptions.Voice:OutputStringBTtts(tText, true, true, 0.2)
end
