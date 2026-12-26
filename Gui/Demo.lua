-- Bigwigs-k5 config mode (was demo mode; the global and file names stay BigWigsK5Demo and Demo.lua).
-- Shows every anchor (bars, emphasized bars, messages, warning sign, the proximity panel with its Frost Blast rows, the threat meter, the raid target bar) and keeps
-- every test bar on screen: each bar restarts just before it runs out, so bars still count down, move
-- to the emphasized anchor and flash, but never disappear. Messages, warning signs and sounds play in
-- a loop. Every display setting can be changed and seen live outside a raid. The anchors keep their own
-- drag-to-move code and save their position on drop (Plugins\Bars.lua, Messages.lua, WarningSign.lua,
-- Proximity.lua, FrostBlast.lua); the mouse wheel over an anchor scales it (Gui\ConfigWindow.lua
-- C.ScaleWheel). Messages use noRaidSay, so nothing is sent to the raid (Plugins\RaidWarn.lua:230).
-- Lua 5.0 syntax only.

BigWigsK5Demo = BigWigs:NewModule("Config mode")
local Demo = BigWigsK5Demo
Demo.revision = 2

local LOOP_SECONDS = 24
local RESTART_EARLY = 0.3 -- seconds before the end at which a bar is restarted
local running = false

-- {text, seconds, icon, colored}. Bars over 15 seconds start on the normal anchor and move to the
-- emphasized anchor at 10 seconds left (Plugins\Bars.lua BigWigs_StartBar); the 9 second bar starts
-- on the emphasized anchor.
local BARS = {
	{"Config: Long timer", 30, "Spell_Shadow_ShadowBolt"},
	{"Config: Enrage", 25, "Spell_Shadow_UnholyFrenzy"},
	{"Config: Colored bar", 20, "Spell_Nature_ResistNature", true},
	{"Config: Emphasized bar", 9, "Spell_Fire_Fireball"},
}
local INTERVAL_BAR = "Config: Interval bar (12-18s)"
local INTERVAL_MIN, INTERVAL_MAX = 12, 18

local MESSAGES = {
	{0, "Config: Important message", "Important", "Alert"},
	{2.5, "Config: Urgent message", "Urgent", "Alarm"},
	{5, "Config: Attention message", "Attention", "Long"},
	{7.5, "Config: Positive message", "Positive", "Info"},
	{10, "Config: Personal message", "Personal", "Beware"},
	{12.5, "Config: Boss killed message", "Bosskill", "Victory"},
}

function Demo:IsRunning()
	return running
end

function Demo:Toggle(on)
	if on then self:Start() else self:Stop() end
end

local function ShowAnchors()
	Demo:TriggerEvent("BigWigs_ShowAnchors")
	if BigWigsWarningSign and BigWigsWarningSign.ShowAnchor then BigWigsWarningSign:ShowAnchor() end
end

local function StopIntervalBar()
	-- Interval bars are started by the Bars plugin itself (Plugins\Bars.lua BigWigs_StartIntervalBar).
	if BigWigsBars then Demo:TriggerEvent("BigWigs_StopBar", BigWigsBars, INTERVAL_BAR) end
end

function Demo:StartBar(i)
	if not running then return end
	local b = BARS[i]
	self:RemoveBar(b[1])
	if b[4] then
		self:Bar(b[1], b[2], b[3], true, "Green", "Yellow", "Red")
	else
		self:Bar(b[1], b[2], b[3])
	end
end

function Demo:StartIntervalBar()
	if not running then return end
	StopIntervalBar()
	self:IntervalBar(INTERVAL_BAR, INTERVAL_MIN, INTERVAL_MAX, "Spell_Nature_Lightning")
end

function Demo:Cycle()
	if not running then return end
	ShowAnchors()
	for i = 1, table.getn(MESSAGES) do
		local m = MESSAGES[i]
		if m[1] == 0 then
			self:Message(m[2], m[3], true, m[4])
		else
			self:DelayedMessage(m[1], m[2], m[3], true, m[4])
		end
	end
	-- Warning sign on screen for 20 of the 24 loop seconds, so every style can be judged.
	self:DelayedWarningSign(1, "Spell_Fire_Fireball", 20, "demo")
	if BigWigsFrostBlast and BigWigsFrostBlast.TestFBFrame then BigWigsFrostBlast:TestFBFrame(true) end
end

function Demo:Start()
	if running then return end
	if not BigWigs:IsActive() then BigWigs:ToggleActive(true) end
	if not BigWigs:IsModuleActive(self) then BigWigs:ToggleModuleActive(self, true) end
	running = true
	BigWigs:Proximity()
	if BigWigsThreat and BigWigsThreat.SetDemo then BigWigsThreat:SetDemo(true) end
	if BigWigsRes and BigWigsRes.SetDemo then BigWigsRes:SetDemo(true) end
	if BigWigsRaidTargets and BigWigsRaidTargets.SetDemo then BigWigsRaidTargets:SetDemo(true) end
	for i = 1, table.getn(BARS) do
		self:StartBar(i)
		self:ScheduleRepeatingEvent("BigWigsK5ConfigBar" .. i, self.StartBar, BARS[i][2] - RESTART_EARLY, self, i)
	end
	self:StartIntervalBar()
	self:ScheduleRepeatingEvent("BigWigsK5ConfigInterval", self.StartIntervalBar, INTERVAL_MAX - RESTART_EARLY, self)
	self:Cycle()
	self:ScheduleRepeatingEvent("BigWigsK5DemoLoop", self.Cycle, LOOP_SECONDS, self)
	if BigWigsK5Config and BigWigsK5Config.ShowConfigRows then BigWigsK5Config.ShowConfigRows(true) end
	if BigWigsK5Config and BigWigsK5Config.RefreshScaleRows then BigWigsK5Config.RefreshScaleRows() end
	BigWigs:Print("Config mode on. Drag the anchors to move them and scroll the mouse wheel over an anchor to scale it (Shift for fine steps, Ctrl for its opacity); positions, scales and opacities are saved.")
end

function Demo:Stop()
	if not running then return end
	running = false
	self:CancelScheduledEvent("BigWigsK5DemoLoop")
	self:CancelScheduledEvent("BigWigsK5ConfigInterval")
	for i = 1, table.getn(BARS) do
		self:CancelScheduledEvent("BigWigsK5ConfigBar" .. i)
		self:RemoveBar(BARS[i][1])
	end
	for i = 1, table.getn(MESSAGES) do
		self:CancelDelayedMessage(MESSAGES[i][2])
	end
	self:CancelDelayedWarningSign("Spell_Fire_Fireball", "demo")
	StopIntervalBar()
	self:RemoveWarningSign("Spell_Fire_Fireball", true)
	BigWigs:RemoveProximity()
	if BigWigsThreat and BigWigsThreat.SetDemo then BigWigsThreat:SetDemo(false) end
	if BigWigsRes and BigWigsRes.SetDemo then BigWigsRes:SetDemo(false) end
	if BigWigsRaidTargets and BigWigsRaidTargets.SetDemo then BigWigsRaidTargets:SetDemo(false) end
	if BigWigsFrostBlast and BigWigsFrostBlast.FBClose then BigWigsFrostBlast:FBClose() end
	self:TriggerEvent("BigWigs_HideAnchors")
	if BigWigsWarningSign and BigWigsWarningSign.HideAnchor then BigWigsWarningSign:HideAnchor() end
	if BigWigsK5Config and BigWigsK5Config.ShowConfigRows then BigWigsK5Config.ShowConfigRows(false) end
	BigWigs:Print("Config mode off.")
end

function Demo:OnDisable()
	running = false
end
