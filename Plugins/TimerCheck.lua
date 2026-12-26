-- Bigwigs-k5 timer check.
-- Judges only the bars that count down to a boss's next cast. When such a bar starts again during a fight, the time
-- since the cast before is compared with the bar's own length (from its earliest to its latest moment). If it is off by
-- the threshold or more, the player is told by the chosen ways: chat line, on-screen message (local only, never
-- sent to the raid), sound, and a recolor of the new bar.
-- Which bars: a boss module lists them in nextCastBars: [bar text] = true, or = the text of the bar it belongs to
-- ("Fear Soon..." goes on where "Fear CD" ends). A module without a list: only its bars with an earliest and a latest moment.
-- BigWigsK5TimerLogDB.barSummary keeps one line per bar per raid: how many casts, how many on time, the worst ones.
-- It is shown on the Timer deviations page of the options window.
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

local last = {} -- [module][bar text] = {t = cast time, min = earliest, max = latest next cast}

local SAME_CAST = 3        -- a bar that starts again this soon belongs to the same cast
local SAME_RAID = 6 * 3600 -- a longer break starts a new line in the summary

local function DB()
	if type(BigWigsK5TimerLogDB) ~= "table" then BigWigsK5TimerLogDB = {} end
	if type(BigWigsK5TimerLogDB.barSummary) ~= "table" then BigWigsK5TimerLogDB.barSummary = {} end
	return BigWigsK5TimerLogDB
end

local function Span(min, max)
	if min == max then return string.format("%.1fs", min) end
	return string.format("%.1f-%.1fs", min, max)
end

-- off: seconds early (below 0) or late, nil = on time
local function Remember(boss, text, min, max, off)
	local log = DB().barSummary
	local now = time()
	local e
	for i = table.getn(log), 1, -1 do
		local x = log[i]
		if x.boss == boss and x.bar == text then
			if now - x.last < SAME_RAID then e = x end
			break
		end
	end
	if not e then
		e = {date = date("%Y-%m-%d"), boss = boss, bar = text, casts = 0, early = 0, late = 0}
		table.insert(log, e)
		while table.getn(log) > MAX_LOG do table.remove(log, 1) end
	end
	e.last = now
	e.casts = e.casts + 1
	e.expected = Span(min, max)
	if not off then return end
	off = math.floor(off * 10 + 0.5) / 10
	if off < 0 then
		e.early = e.early + 1
		if not e.worstEarly or off < e.worstEarly then e.worstEarly = off end
	else
		e.late = e.late + 1
		if not e.worstLate or off > e.worstLate then e.worstLate = off end
	end
end

TC.consoleOptions = {
	type = "group",
	name = "Timer deviations",
	desc = "Warns you when a boss timer runs off its standard length.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Check boss timers",
			desc = "Compare every real cast of a boss with the bar that counted down to it.",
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
			desc = "Show the deviation text (chat line and on-screen message) during play. Off: timers are still checked and summed up in the list below.",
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
		header2 = {type = "header", order = 20, name = "Deviation log"},
		clear = {
			type = "execute", order = 21,
			name = "Clear the deviation log",
			desc = "Delete every summary line.",
			danger = true,
			func = function()
				DB().barSummary = {}
				DB().deviations = nil -- the list of single flags that older versions kept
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
	local boss = module:ToString()
	local diff
	if actual < expectedMin then
		diff = actual - expectedMin
	elseif actual > expectedMax then
		diff = actual - expectedMax
	end
	if diff and (math.abs(diff) < p.threshold or (diff < 0 and p.ignoreEarly)) then diff = nil end
	Remember(boss, text, expectedMin, expectedMax, diff)
	if not diff then return end

	local word = diff > 0 and "late" or "early"
	local msg = string.format("%s: %s came %.1fs %s (expected %s, actual %.1fs)", boss, text, math.abs(diff), word, Span(expectedMin, expectedMax), actual)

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
	if type(module) ~= "table" or not module.IsBossModule or not module:IsBossModule() then return end
	if type(text) ~= "string" or type(min) ~= "number" then return end
	local now = GetTime()
	local cast = now
	local judge = true
	local cue = module.barCast and module.barCast[text]
	if cue ~= nil then
		module.barCast[text] = nil
		if cue then cast = cue else judge = false end
	end
	if not TC.db.profile.enabled then return end
	if not module.engaged then
		last[module] = nil
		return
	end

	local main = text
	if module.nextCastBars then
		local listed = module.nextCastBars[text]
		if not listed then return end
		if listed ~= true then main = listed end
	elseif not max then
		return
	end
	-- counted from the cast, also when the bar starts after it
	max = (max or min) + now - cast
	min = min + now - cast

	local bars = last[module]
	if not bars then
		bars = {}
		last[module] = bars
	end
	local prev = bars[main]
	if prev and prev.t == cast then -- the same cast: a "soon" bar goes on, or the bar got its name
		if max > prev.max then prev.max = max end
		return
	end
	if prev and judge and math.abs(cast - prev.t) >= SAME_CAST then
		TC:Report(module, text, prev.min, prev.max, cast - prev.t)
	end
	bars[main] = {t = cast, min = min, max = max}
end

function TC:BigWigs_StartBar(module, text, time)
	Track(module, text, time)
end

function TC:BigWigs_StartIntervalBar(module, text, intervalMin, intervalMax)
	Track(module, text, intervalMin, intervalMax)
end

-- The deviation log for the options window, newest first: the saved entries and the same as one sentence.
function TC:GetLogLines(maxLines)
	local log = DB().barSummary
	local out = {}
	local i = table.getn(log)
	while i >= 1 and table.getn(out) < maxLines do
		local e = log[i]
		local line = string.format("%s, %s. Expected %s seconds: %d of %d on time", e.date, e.boss, e.expected, e.casts - e.early - e.late, e.casts)
		if e.early > 0 then line = line .. string.format(", %d early (worst %.1fs)", e.early, -e.worstEarly) end
		if e.late > 0 then line = line .. string.format(", %d late (worst %.1fs)", e.late, e.worstLate) end
		table.insert(out, {entry = e, text = line .. "."})
		i = i - 1
	end
	return out
end

-- Boss, attempts and kills of every boss in the timer logger (Plugins\TimerLog.lua).
function TC:GetAttemptLines()
	local out = {}
	local db = BigWigsK5TimerLogDB
	if type(db) ~= "table" or type(db.raids) ~= "table" then return out end
	local counts, kills, order = {}, {}, {}
	for i = 1, table.getn(db.raids) do
		local fights = db.raids[i].fights
		for k = 1, table.getn(fights) do
			local b = fights[k].boss
			if not counts[b] then
				counts[b] = 0
				kills[b] = 0
				table.insert(order, b)
			end
			counts[b] = counts[b] + 1
			if fights[k].result == "kill" then kills[b] = kills[b] + 1 end
		end
	end
	table.sort(order)
	for i = 1, table.getn(order) do
		local b = order[i]
		table.insert(out, {b, counts[b], kills[b]})
	end
	return out
end
