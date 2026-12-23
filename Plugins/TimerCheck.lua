-- Bigwigs-k5 timer deviation alerts.
-- When a boss module starts a bar with the same text again during a fight, the time since the previous
-- start is compared with the previous bar's own length (its standard timer). If the difference reaches
-- the threshold, the player is told by the chosen ways: chat line, on-screen message (local only, never
-- sent to the raid), sound, and a recolor of the new bar. Interval bars count as on time anywhere inside
-- their window (min to max). Every deviation is stored in BigWigsK5TimerLogDB.deviations and shown on the
-- Timer deviations page of the options window. The records of a fight are cleared when combat ends.
-- Lua 5.0 syntax only.

BigWigsTimerCheck = BigWigs:NewModule("Timer deviations")
local TC = BigWigsTimerCheck
TC.revision = 1
TC.consoleCmd = "timercheck"

local MAX_LOG = 200
local SOUNDS = {"Alert", "Alarm", "Beep", "Beware", "Info", "Long", "RunAway", "Victory"}

TC.defaultDB = {
	enabled = true,
	threshold = 2,
	chat = true,
	screen = true,
	sound = false,
	soundName = "Info",
	recolor = true,
	colorR = 1,
	colorG = 0.45,
	colorB = 0.1,
	ignoreEarly = false,
	debug = false,
}

local last = {} -- [module][text] = {t = start time, min = expected, max = expected or interval max}

local function DB()
	if type(BigWigsK5TimerLogDB) ~= "table" then BigWigsK5TimerLogDB = {} end
	if type(BigWigsK5TimerLogDB.deviations) ~= "table" then BigWigsK5TimerLogDB.deviations = {} end
	return BigWigsK5TimerLogDB
end

TC.consoleOptions = {
	type = "group",
	name = "Timer deviations",
	desc = "Warns you when a boss timer runs off its standard length.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Check boss timers",
			desc = "Compare every restarted boss bar with the length of the bar before it.",
			get = function() return TC.db.profile.enabled end,
			set = function(v) TC.db.profile.enabled = v end,
		},
		threshold = {
			type = "range", order = 2,
			name = "Threshold (seconds)",
			desc = "Report a timer only when it is at least this many seconds early or late.",
			min = 0.5, max = 15, step = 0.5,
			get = function() return TC.db.profile.threshold end,
			set = function(v) TC.db.profile.threshold = v end,
		},
		ignoreEarly = {
			type = "toggle", order = 3,
			name = "Only report late timers",
			desc = "Do not report timers that came early.",
			get = function() return TC.db.profile.ignoreEarly end,
			set = function(v) TC.db.profile.ignoreEarly = v end,
		},
		header1 = {type = "header", order = 10, name = "Debug text"},
		debug = {
			type = "toggle", order = 10.5,
			name = "Debug mode",
			desc = "Show the deviation text (chat line and on-screen message) during play. Off: timers are still checked and every deviation is still recorded in the list below.",
			get = function() return TC.db.profile.debug end,
			set = function(v) TC.db.profile.debug = v end,
		},
		chat = {
			type = "toggle", order = 11,
			name = "Chat line",
			desc = "Print the deviation in your chat window.",
			get = function() return TC.db.profile.chat end,
			set = function(v) TC.db.profile.chat = v end,
			disabled = function() return not TC.db.profile.debug end,
		},
		screen = {
			type = "toggle", order = 12,
			name = "On-screen message",
			desc = "Show the deviation as a Big Wigs message. Only you see it; it is never sent to the raid.",
			get = function() return TC.db.profile.screen end,
			set = function(v) TC.db.profile.screen = v end,
			disabled = function() return not TC.db.profile.debug end,
		},
		sound = {
			type = "toggle", order = 13,
			name = "Sound",
			desc = "Play a sound when a deviation is found.",
			get = function() return TC.db.profile.sound end,
			set = function(v) TC.db.profile.sound = v end,
		},
		soundName = {
			type = "text", order = 14,
			name = "Sound to play",
			desc = "The sound played for a deviation.",
			validate = SOUNDS,
			get = function() return TC.db.profile.soundName end,
			set = function(v) TC.db.profile.soundName = v end,
			disabled = function() return not TC.db.profile.sound end,
		},
		recolor = {
			type = "toggle", order = 15,
			name = "Recolor the bar",
			desc = "Give the restarted bar the color below, so you see that its timer ran off.",
			get = function() return TC.db.profile.recolor end,
			set = function(v) TC.db.profile.recolor = v end,
		},
		color = {
			type = "color", order = 16,
			name = "Bar color",
			desc = "Color of a bar whose timer ran off.",
			get = function() return TC.db.profile.colorR, TC.db.profile.colorG, TC.db.profile.colorB end,
			set = function(r, g, b) TC.db.profile.colorR, TC.db.profile.colorG, TC.db.profile.colorB = r, g, b end,
			disabled = function() return not TC.db.profile.recolor end,
		},
		header2 = {type = "header", order = 20},
		clear = {
			type = "execute", order = 21,
			name = "Clear the deviation log",
			desc = "Delete every recorded deviation.",
			func = function()
				DB().deviations = {}
				BigWigs:Print("Timer deviation log cleared.")
			end,
		},
	},
}

function TC:OnEnable()
	self:RegisterEvent("BigWigs_StartBar")
	self:RegisterEvent("BigWigs_StartIntervalBar")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
end

function TC:PLAYER_REGEN_ENABLED()
	for k in pairs(last) do last[k] = nil end
end

local function Recolor(id)
	local cb = AceLibrary:HasInstance("CandyBar-2.1") and AceLibrary("CandyBar-2.1")
	local h = cb and cb.var and cb.var.handlers and cb.var.handlers[id]
	if not h or not h.frame or not h.frame.statusbar then return end
	local p = TC.db.profile
	h.gradient = nil
	h.color = {p.colorR, p.colorG, p.colorB, 1}
	h.frame.statusbar:SetStatusBarColor(p.colorR, p.colorG, p.colorB, 1)
end

function TC:Report(module, text, expectedMin, expectedMax, actual)
	local p = self.db.profile
	local diff
	if actual < expectedMin then
		diff = actual - expectedMin
	elseif actual > expectedMax then
		diff = actual - expectedMax
	else
		return
	end
	if math.abs(diff) < p.threshold then return end
	if diff < 0 and p.ignoreEarly then return end

	local boss = module and module.ToString and module:ToString() or "?"
	local expectedText
	if expectedMin == expectedMax then
		expectedText = string.format("%.1fs", expectedMin)
	else
		expectedText = string.format("%.1f-%.1fs", expectedMin, expectedMax)
	end
	local word = diff > 0 and "late" or "early"
	local msg = string.format("%s: %s came %.1fs %s (expected %s, actual %.1fs)", boss, text, math.abs(diff), word, expectedText, actual)

	local log = DB().deviations
	table.insert(log, {
		date = date and date("%Y-%m-%d %H:%M") or "",
		boss = boss,
		bar = text,
		expected = expectedText,
		actual = string.format("%.1f", actual),
		diff = string.format("%+.1f", diff),
	})
	while table.getn(log) > MAX_LOG do table.remove(log, 1) end

	if p.debug and p.chat then
		DEFAULT_CHAT_FRAME:AddMessage("|cff4daeffBig Wigs timer|r " .. msg)
	end
	if p.debug and p.screen then
		self:Message(string.format("Timer %s %.1fs: %s", word, math.abs(diff), text), "Attention", true, false)
	end
	if p.sound then
		self:Sound(p.soundName)
	end
	if p.recolor then
		local id = "BigWigsBar " .. text
		self:ScheduleEvent("BigWigsTimerCheckColor" .. text, Recolor, 0.1, id)
	end
end

local function Track(module, text, min, max)
	if not TC.db.profile.enabled then return end
	if type(module) ~= "table" or not module.IsBossModule or not module:IsBossModule() then return end
	if not module.engaged then
		last[module] = nil
		return
	end
	if type(text) ~= "string" or type(min) ~= "number" then return end
	-- A boss module lists bars that are no timers to check here (for example a buff duration bar).
	if type(module.timerCheckIgnore) == "table" and module.timerCheckIgnore[text] then return end
	local now = GetTime()
	local bars = last[module]
	if not bars then
		bars = {}
		last[module] = bars
	end
	local prev = bars[text]
	if prev then
		TC:Report(module, text, prev.min, prev.max, now - prev.t)
	end
	bars[text] = {t = now, min = min, max = max or min}
end

function TC:BigWigs_StartBar(module, text, time)
	-- The Bars plugin starts the bar of an interval bar itself (Plugins\Bars.lua:668); that one is
	-- handled in BigWigs_StartIntervalBar.
	if module == BigWigsBars then return end
	Track(module, text, time, time)
end

function TC:BigWigs_StartIntervalBar(module, text, intervalMin, intervalMax)
	Track(module, text, intervalMin, intervalMax)
end

-- Lines for the options window, newest first.
function TC:GetLogLines(maxLines)
	local log = DB().deviations
	local out = {}
	local n = table.getn(log)
	local i = n
	while i >= 1 and table.getn(out) < maxLines do
		local e = log[i]
		table.insert(out, string.format("%s  %s  |cffffffff%s|r  expected %s, actual %ss (%ss)", e.date or "", e.boss or "?", e.bar or "?", e.expected or "?", e.actual or "?", e.diff or "?"))
		i = i - 1
	end
	return out
end

-- One line per boss with the number of attempts in the timer logger (Plugins\TimerLog.lua).
function TC:GetAttemptLines()
	local out = {}
	local db = BigWigsK5TimerLogDB
	if type(db) ~= "table" or type(db.attempts) ~= "table" then return out end
	local counts, kills, order = {}, {}, {}
	for i = 1, table.getn(db.attempts) do
		local a = db.attempts[i]
		local b = a.boss or "?"
		if not counts[b] then
			counts[b] = 0
			kills[b] = 0
			table.insert(order, b)
		end
		counts[b] = counts[b] + 1
		if a.result == "kill" then kills[b] = kills[b] + 1 end
	end
	table.sort(order)
	for i = 1, table.getn(order) do
		local b = order[i]
		table.insert(out, string.format("%s: %d attempts logged, %d kills", b, counts[b], kills[b]))
	end
	return out
end
