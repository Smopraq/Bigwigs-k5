-- Bigwigs-k5 threat meter.
-- A flat panel (same look as the Proximity panel) with the threat of every group member on your current
-- target, plus a warning when you come close to pulling aggro. Lua 5.0 syntax only.
--
-- Sources, best first, per player (the panel names the ones in use):
--  1. KLHTM: the number a player's own KLH Threat Meter broadcasts (addon prefix KLHTM, "t <int>").
--     Used on both clients. A 1.12 player's own number beats the 1.14 engine, which overcounts remote 1.12 players.
--     On 1.12 your own number is read straight from your own KLH Threat Meter, not from a message.
--  2. Engine: UnitDetailedThreatSituation, filled by JimsProxy (ThreatEngine=true) on 1.14.2.
--  3. Estimate: damage 1 point, healing 0.5 point, from combat text. Only a labelled fallback.
-- Between two KLHTM updates (about 3 s apart) a rising number is extended as a TREND for display only.
-- Alerts follow the mob: "mob now on X" comes from the target of your target. The pre-pull warning measures
-- against the server's pull line (110% of the holder's threat in melee, 130% at range).
-- Lua 5.0 syntax only.

BigWigsThreat = BigWigs:NewModule("Threat")
local T = BigWigsThreat
T.revision = 1
T.consoleCmd = "threatmeter"

T.defaultDB = {
	enabled = true,
	rows = 6,
	warn = true,
	warnAt = 90, -- percent of the pull line (110% melee, 130% ranged of the holder's threat)
	switchMsg = true, -- tell me when the mob changes target
	log = false, -- record a threat log in the saved variables (for comparing meters)
	warnSound = true,
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	posx = nil,
	posy = nil,
}

local Compat = BigWigsK5Compat
local PAD = 10
local TITLE_H = 30
local ROW_H = 16
local ROW_GAP = 2
local WIDTH = 200
local MAX_ROWS = 10
local REFRESH = 0.25
local WARN_GAP = 5 -- seconds between two warnings

local roster = {}  -- [name] = unit
local dmg = {}     -- [mob name][player name] = estimated damage threat
local heal = {}    -- [player name] = estimated healing threat
local klh = {}     -- [player name] = {v = last KLHTM number, t = time, rate = rise per second}
local hurt = {}    -- [mob name] = true once that mob was seen below full health (to spot a reset)
local mem = {}     -- [mob name][player name] = {v = last known threat, s = source}; kept while you switch targets
local other = {}   -- [mob name] = unit token of a raid member's target on that mob (for engine queries)
local lastScan = 0
-- KLHTM master target: set raid-wide by an officer ("target <mob>" / "cleartarget"), not per player.
-- While it is set, every KLH Threat Meter counts threat on that mob only (KTM_MasterTarget.lua targetismaster),
-- so the "t" numbers belong to it; without it they are each player's total.
local klhMaster
local lastHolder
local lastMob -- the target the holder belongs to (GUID on 1.14, name on 1.12)
local lastLog = 0
local LOGMAX = 1500
local KLH_AGE = 8 -- seconds a KLHTM number stays valid
local TREND_MAX = 3 -- seconds a rising number is extended
local anchor, rows
local accum = 0
local lastWarn = 0
local warned = false
local demo = false
local active = false -- in combat

T.consoleOptions = {
	type = "group",
	name = "Threat meter",
	desc = "Threat of the group on your target and a warning before you pull aggro. Uses KLH Threat Meter numbers and the 1.14 threat engine; falls back to an estimate.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Show the threat meter",
			desc = "Show the panel in a group while you fight a target.",
			get = function() return T.db.profile.enabled end,
			set = function(v) T.db.profile.enabled = v T:Refresh() end,
		},
		rows = {
			type = "range", order = 2,
			name = "Rows",
			desc = "How many players the list shows. You are always shown.",
			min = 3, max = MAX_ROWS, step = 1,
			get = function() return T.db.profile.rows end,
			set = function(v) T.db.profile.rows = v T:Refresh() end,
		},
		warn = {
			type = "toggle", order = 3,
			name = "Aggro warning",
			desc = "Warn you when your threat comes close to the threat of the player who has aggro.",
			get = function() return T.db.profile.warn end,
			set = function(v) T.db.profile.warn = v end,
		},
		warnAt = {
			type = "range", order = 4,
			name = "Warn at (percent)",
			desc = "Warn when your threat reaches this percent of the pull line: 110% of the holder's threat in melee, 130% at range.",
			min = 50, max = 100, step = 5,
			get = function() return T.db.profile.warnAt end,
			set = function(v) T.db.profile.warnAt = v end,
			disabled = function() return not T.db.profile.warn end,
		},
		switchMsg = {
			type = "toggle", order = 6,
			name = "Mob target change",
			desc = "Show a message when the mob changes to another target.",
			get = function() return T.db.profile.switchMsg end,
			set = function(v) T.db.profile.switchMsg = v end,
		},
		log = {
			type = "toggle", order = 7,
			name = "Record threat log",
			desc = "Records every second: mob, its target and every player's number with its source. Saved on reload or logout.",
			get = function() return T.db.profile.log end,
			set = function(v) T.db.profile.log = v if v then T.db.profile.logdata = {} end end,
		},
		warnSound = {
			type = "toggle", order = 5,
			name = "Warning sound",
			desc = "Play an alarm sound with the warning.",
			get = function() return T.db.profile.warnSound end,
			set = function(v) T.db.profile.warnSound = v end,
			disabled = function() return not T.db.profile.warn end,
		},
	},
}

------------------------------
--      Roster / data       --
------------------------------

local function Wipe(t)
	for k in pairs(t) do t[k] = nil end
end

local function AddUnit(unit)
	local name = UnitName(unit)
	if name then roster[name] = unit end
end

local function BuildRoster()
	Wipe(roster)
	local n = Compat:GetRaidCount()
	local i
	if n > 0 then
		for i = 1, n do AddUnit("raid" .. i) end
	else
		AddUnit("player")
		for i = 1, Compat:GetPartyCount() do AddUnit("party" .. i) end
	end
end

local function InGroup()
	return Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0
end

local function Hostile()
	return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

------------------------------
--       Text parsing       --
------------------------------

-- "Your X ...", "You ...", "Name's X ...", "Name hits ..." -> source name, rest of the text
local function Split(text)
	local _, e = string.find(text, "^Your ")
	if not e then _, e = string.find(text, "^You ") end
	if e then return UnitName("player"), string.sub(text, e + 1) end
	local _, _, n, r = string.find(text, "^([^%s']+)'s (.+)$")
	if n then return n, r end
	_, _, n, r = string.find(text, "^(%S+) (.+)$")
	return n, r
end

local HITS = {" hits ", " hit ", " crits ", " crit "}

local function Add(mob, who, amount)
	if not mob or not who or not roster[who] then return end
	local m = dmg[mob]
	if not m then m = {} dmg[mob] = m end
	m[who] = (m[who] or 0) + amount
end

-- "Name's Fireball hits Mob for 100 Fire damage." / "You hit Mob for 100." / "Mob suffers 50 Shadow damage from Name's Corruption."
function T:OnDamage(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local _, _, mob, amt, src = string.find(text, "^(.+) suffers (%d+) .-damage from (.+)$")
	if mob then
		local who
		if string.find(src, "^your ") then
			who = UnitName("player")
		else
			_, _, who = string.find(src, "^([^%s']+)'s ")
		end
		Add(mob, who, tonumber(amt))
		return
	end
	local who, rest = Split(text)
	if not who or not rest then return end
	local s = " " .. rest
	local i
	for i = 1, table.getn(HITS) do
		local a, b = string.find(s, HITS[i], 1, true)
		if a then
			local _, _, tgt, n = string.find(string.sub(s, b + 1), "^(.+) for (%d+)")
			if tgt and tgt ~= "you" then Add(tgt, who, tonumber(n)) end
			return
		end
	end
end

-- "Name's Heal heals Other for 300." / "You gain 30 health from Name's Renew."
function T:OnHeal(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local who, amt
	local _, _, n, src = string.find(text, "gains? (%d+) health from (.+)$")
	if n then
		amt = tonumber(n)
		if string.find(src, "^your ") then
			who = UnitName("player")
		else
			_, _, who = string.find(src, "^([^%s']+)'s ")
		end
	else
		local w, rest = Split(text)
		if w and rest and string.find(rest, " heals ", 1, true) then
			local _, _, h = string.find(rest, " heals .+ for (%d+)")
			if h then who, amt = w, tonumber(h) end
		end
	end
	if who and amt and roster[who] then
		heal[who] = (heal[who] or 0) + amt * 0.5
	end
end

------------------------------
--         Values           --
------------------------------

local hasNative = type(UnitDetailedThreatSituation) == "function"

local function Engine(unit, mobUnit)
	if not hasNative then return nil end
	local ok, tanking, status, scaled, raw, value = pcall(UnitDetailedThreatSituation, unit, mobUnit or "target")
	-- threatValue is 100 x the number meters show (ThreatClassic2 divides it by 100 too); KLHTM numbers are
	-- unscaled, so both must be in the same unit. rawPercent is a percentage and never a threat value.
	if ok and value and value > 0 then return math.floor(value / 100) end
	return nil
end

-- 1.12: the player's own KLH Threat Meter, when it is loaded and running (KTM_Core.lua:37 global klhtm,
-- isloaded/isenabled KTM_Core.lua:83-84).
local function OwnKtm()
	if not Compat.isVanilla or type(klhtm) ~= "table" then return nil end
	if klhtm.isloaded ~= true or klhtm.isenabled == false then return nil end
	if type(klhtm.table) ~= "table" or type(klhtm.table.getraidthreat) ~= "function" then return nil end
	return klhtm
end

-- The raid's master target. Your own KTM knows it best (KTM_MasterTarget.lua:162 setrequest).
local function Master()
	local k = OwnKtm()
	if k and type(k.target) == "table" then return k.target.mastertarget end
	return klhMaster
end

-- Your own number on 1.12, computed the way KTM broadcasts it (KTM_Net.lua:433-437): 0 out of combat,
-- else getraidthreat() rounded (KTM_Tables.lua:171). Like every KLHTM number it belongs to the master target.
local function KlhSelf(mob)
	local k = OwnKtm()
	if not k then return nil end
	local master = Master()
	if master and mob and master ~= mob then return nil end
	local st = type(k.my) == "table" and k.my.states and k.my.states.incombat
	if not st then return nil end
	if st.value ~= true then return 0 end
	local ok, v = pcall(k.table.getraidthreat)
	if ok and type(v) == "number" then return math.floor(0.5 + v) end
	return nil
end

-- KLHTM message: "t <int>", "target <mob>", "cleartarget", "clear"
function T:OnAddon(prefix, msg, channel, sender)
	prefix = prefix or arg1
	if prefix ~= "KLHTM" then return end
	msg = msg or arg2
	sender = sender or arg4
	if type(msg) ~= "string" or type(sender) ~= "string" then return end
	local dash = string.find(sender, "-", 1, true)
	if dash then sender = string.sub(sender, 1, dash - 1) end
	local now = GetTime()
	local _, _, n = string.find(msg, "^t (%-?%d+)")
	if n then
		n = tonumber(n)
		local master = Master()
		if master then
			local mm = mem[master]
			if not mm then mm = {} mem[master] = mm end
			mm[sender] = {v = n, s = "klh"}
		end
		local e = klh[sender]
		if not e then e = {v = n, t = now, rate = 0} klh[sender] = e
		else
			local dt = now - e.t
			local rate = 0
			if dt > 0.2 and dt < 6 and n > e.v then rate = (n - e.v) / dt end
			e.v, e.t, e.rate = n, now, rate
		end
		return
	end
	local _, _, mob = string.find(msg, "^target (.+)$")
	if mob then
		-- The sender's own target wins over the name in the message, as in KTM (KTM_MasterTarget.lua:162-182):
		-- boss modules send short names ("Golemagg", "Sulfuron") that are not the mob's full name.
		BuildRoster()
		local unit = roster[sender]
		local real = unit and UnitName(unit .. "target")
		if real and real ~= UNKNOWN then mob = real end
		klhMaster = mob
	elseif msg == "cleartarget" then
		klhMaster = nil
	elseif msg == "clear" then
		Wipe(klh)
		Wipe(mem)
	end
end

-- Threat reset (Kel'Thuzad Chains, phase 2): forget everything we hold for this fight.
function T:Reset()
	Wipe(dmg)
	Wipe(hurt)
	Wipe(heal)
	Wipe(klh)
	Wipe(mem)
	warned = false
end

-- A mob died: forget what we remembered about it.
function T:OnDeath(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local _, _, mob = string.find(text, "^(.+) dies%.$")
	if not mob then _, _, mob = string.find(text, "^You have slain (.+)!$") end
	if mob then
		mem[mob] = nil
		dmg[mob] = nil
		if mob == klhMaster then klhMaster = nil end -- KTM drops a dead master target too (KTM_MasterTarget.lua bossdeath)
	end
end

-- 1.14: ask the engine about other mobs our group is fighting (raid members' targets), so the numbers
-- are remembered for when you switch to them.
local function ScanOthers()
	if not hasNative then return end
	local now = GetTime()
	if now - lastScan < 1 then return end
	lastScan = now
	Wipe(other)
	local cur = UnitName("target")
	local name, unit
	local count = 0
	for name, unit in pairs(roster) do
		local tu = unit .. "target"
		if UnitExists(tu) and UnitCanAttack("player", tu) and not UnitIsDead(tu) then
			local mob = UnitName(tu)
			if mob and mob ~= cur and not other[mob] and count < 4 then
				other[mob] = tu
				count = count + 1
			end
		end
	end
	local mob, tu
	for mob, tu in pairs(other) do
		local m = mem[mob]
		if not m then m = {} mem[mob] = m end
		for name, unit in pairs(roster) do
			local v = Engine(unit, tu)
			if v then m[name] = {v = v, s = "engine"} end
		end
	end
end

local function Klh(name, mob, now)
	local e = klh[name]
	if not e or now - e.t > KLH_AGE then return nil end
	local master = Master()
	if master and mob and master ~= mob then return nil end
	local dt = now - e.t
	if dt > TREND_MAX then dt = TREND_MAX end
	return e.v + e.rate * dt
end

-- Fills list[name] = threat and src[name] = "klh"/"engine"/"est"/"kept" for every player.
-- Returns the aggro holder (target of your target) or nil.
local function Collect(list, src)
	local mob = UnitName("target")
	local holder = UnitExists("targettarget") and UnitName("targettarget") or nil
	-- The estimate adds up combat text for the whole fight. A mob that heals back to full health has reset its
	-- threat table (evade / dummy reset), so the estimate for it starts again from zero.
	if mob and UnitHealthMax("target") and UnitHealthMax("target") > 0 then
		if UnitHealth("target") < UnitHealthMax("target") then
			hurt[mob] = true
		elseif hurt[mob] then
			hurt[mob] = nil
			dmg[mob] = nil
		end
	end
	local m = mob and dmg[mob]
	local now = GetTime()
	local name, unit
	for name, unit in pairs(roster) do
		local v
		local s = "klh"
		if name == UnitName("player") then
			-- your own live number: your KTM on 1.12, the engine on 1.14 (a KLHTM message runs seconds behind)
			v = KlhSelf(mob)
			if not v then
				v = Engine(unit)
				if v then s = "engine" end
			end
		end
		if not v then v = Klh(name, mob, now) end
		-- players who send nothing come from the engine
		if not v then
			v = Engine(unit)
			s = "engine"
		end
		if not v then
			v = ((m and m[name]) or 0) + (heal[name] or 0)
			if v <= 0 then v = nil end
			s = "est"
		end
		if mob then
			local mm = mem[mob]
			if v and s ~= "est" then
				-- live number: remember it for this mob
				if not mm then mm = {} mem[mob] = mm end
				mm[name] = {v = v, s = s}
			elseif mm and mm[name] and (not v or mm[name].v > v) then
				-- no live number: show what we knew last
				v = mm[name].v
				s = "kept"
			end
		end
		if v then list[name] = v src[name] = s end
	end
	return holder
end

local function SourceLabel(src)
	local k, v
	local a, b, c, d = false, false, false, false
	for k, v in pairs(src) do
		if v == "klh" then a = true elseif v == "engine" then b = true elseif v == "kept" then d = true else c = true end
	end
	local t = ""
	if a then t = t .. "KLHTM " end
	if b then t = t .. "engine " end
	if c then t = t .. "estimate " end
	if d then t = t .. "last known" end
	return t
end

------------------------------
--         The panel        --
------------------------------

local function ClassColor(unit)
	local _, file = UnitClass(unit)
	local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
	if c then return c.r, c.g, c.b end
	return 0.6, 0.6, 0.6
end

function T:SetupFrames()
	if anchor then return end
	local S = BigWigsK5Config
	local f = CreateFrame("Frame", "BigWigsThreatAnchor", UIParent)
	f:Hide()
	f:SetWidth(WIDTH)
	f:SetHeight(TITLE_H + 3 * (ROW_H + ROW_GAP) + 8)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(frame) frame = frame or this frame:StartMoving() end)
	f:SetScript("OnDragStop", function(frame)
		frame = frame or this
		frame:StopMovingOrSizing()
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		T:SavePosition()
	end)
	f.title = S.Panel(f, "Threat")
	f:SetAccent(S.COLOR.accent[1], S.COLOR.accent[2], S.COLOR.accent[3])
	f.note = S.Text(f, GameFontHighlightSmall)
	f.note:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -10)
	f.note:SetJustifyH("RIGHT")
	f.note:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
	S.CloseButton(f, function() T.db.profile.enabled = false T:Refresh() end)
	f.scalebadge = S.ScaleWheel(f,
		function() return T.db.profile.scale or 1 end,
		function(v) T.db.profile.scale = v T:ApplyScale() end, 28, true)
	f.grip = S.DragGrip(f)
	f.grip:SetParent(f.scalebadge)
	f.grip:SetPoint("RIGHT", f.scalebadge, "LEFT", -6, 0)
	-- The refresh runs on its own frame: Refresh hides the panel, and a hidden frame gets no OnUpdate,
	-- so a driver on the panel itself could never show it again.
	local d = CreateFrame("Frame", nil, UIParent)
	d:SetScript("OnUpdate", function(a1, a2)
		accum = accum + (a2 or arg1 or 0)
		if accum >= REFRESH then
			accum = 0
			T:Refresh()
		end
	end)

	rows = {}
	local i
	for i = 1, MAX_ROWS do
		local r = CreateFrame("Frame", nil, f)
		r:SetWidth(WIDTH - 2 * PAD)
		r:SetHeight(ROW_H)
		r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TITLE_H + (i - 1) * (ROW_H + ROW_GAP)))
		r.bg = S.Tex(r, "BACKGROUND", S.COLOR.control, 0.7)
		r.bg:SetAllPoints(r)
		r.fill = S.Tex(r, "ARTWORK", S.COLOR.accent, 0.85)
		r.fill:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
		r.fill:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.fill:SetWidth(1)
		r.name = S.Text(r, GameFontHighlightSmall)
		r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
		r.pct = S.Text(r, GameFontHighlightSmall)
		r.pct:SetPoint("RIGHT", r, "RIGHT", -4, 0)
		r.pct:SetJustifyH("RIGHT")
		r.val = S.Text(r, GameFontHighlightSmall)
		r.val:SetPoint("RIGHT", r, "RIGHT", -40, 0)
		r.val:SetJustifyH("RIGHT")
		r:Hide()
		rows[i] = r
	end
	anchor = f
	self:ScaleFrames(self:CurrentScale())
	local x, y = self.db.profile.posx, self.db.profile.posy
	if x and y then
		local s = f:GetEffectiveScale()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 400)
	end
end

function T:CurrentScale()
	return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale()
end

function T:ScaleFrames(scale)
	if anchor then anchor:SetScale(scale) end
end

function T:ApplyScale()
	if not anchor then return end
	local scale = self:CurrentScale()
	BigWigsK5Config.SetScaleKeepTopLeft(anchor, scale)
	self:ScaleFrames(scale)
	if self.db.profile.posx and self.db.profile.posy then self:SavePosition() end
end

function T:SavePosition()
	if not anchor then return end
	local s = anchor:GetEffectiveScale()
	self.db.profile.posx = anchor:GetLeft() * s
	self.db.profile.posy = anchor:GetTop() * s
end

local DEMO = {
	{"Tankadin", 1000, 0.96, 0.55, 0.73},
	{"Magefire", 910, 0.41, 0.8, 0.94},
	{"Stabsworth", 760, 1, 0.96, 0.41},
	{"Lockjaw", 540, 0.58, 0.51, 0.79},
	{"Shotgun", 430, 0.67, 0.83, 0.45},
	{"Healbot", 190, 1, 1, 1},
}

local function NumText(v)
	if v >= 10000 then return math.floor(v / 1000 + 0.5) .. "k" end
	if v >= 1000 then return (math.floor(v / 100 + 0.5) / 10) .. "k" end
	return tostring(math.floor(v + 0.5))
end

local function Paint(list, holder, label, me)
	local S = BigWigsK5Config
	local sorted = {}
	local name, v
	for name, v in pairs(list) do table.insert(sorted, {name = name, v = v}) end
	table.sort(sorted, function(a, b) return a.v > b.v end)
	local n = table.getn(sorted)
	local want = T.db.profile.rows
	if want > MAX_ROWS then want = MAX_ROWS end
	-- reference: the aggro holder's threat, else the highest value
	local ref = (holder and list[holder]) or 0
	if n > 0 and sorted[1].v > ref then ref = sorted[1].v end
	if ref <= 0 then ref = 1 end
	local shown = n < want and n or want
	local i
	for i = 1, MAX_ROWS do
		local r = rows[i]
		local e = sorted[i]
		-- keep yourself on the list even when outside the top rows
		if i == shown and shown < n then
			local j
			for j = shown, n do
				if sorted[j].name == me then e = sorted[j] break end
			end
		end
		if i <= shown and e then
			local unit = roster[e.name]
			local cr, cg, cb = 0.6, 0.6, 0.6
			if unit then cr, cg, cb = ClassColor(unit) end
			if e.demoColor then cr, cg, cb = e.demoColor[1], e.demoColor[2], e.demoColor[3] end
			S.Solid(r.fill, cr, cg, cb, e.name == me and 0.95 or 0.7)
			local frac = e.v / ref
			if frac > 1 then frac = 1 end
			r.fill:SetWidth(math.max(1, (WIDTH - 2 * PAD) * frac))
			r.name:SetText(e.name .. (e.name == holder and "  *" or ""))
			local p = math.floor(e.v / ref * 100 + 0.5)
			if p > 999 then p = 999 end
			r.pct:SetText(p .. "%")
			r.val:SetText(NumText(e.v))
			r:Show()
		else
			r:Hide()
		end
	end
	anchor:SetHeight(TITLE_H + math.max(shown, 1) * (ROW_H + ROW_GAP) + 6)
	anchor.note:SetText(label or "")
	return ref
end

function T:ShowDemo()
	local list, holder = {}, "Tankadin"
	local k
	for k = 1, table.getn(DEMO) do list[DEMO[k][1]] = DEMO[k][2] end
	-- Paint reads class colors from the roster; the demo supplies its own through demoColor.
	local me = "Healbot"
	Paint(list, holder, "demo", me)
	for k = 1, MAX_ROWS do
		local r = rows[k]
		if DEMO[k] and r:IsShown() then
			BigWigsK5Config.Solid(r.fill, DEMO[k][3], DEMO[k][4], DEMO[k][5], 0.7)
		end
	end
end

------------------------------
--         Refresh          --
------------------------------

function T:Refresh()
	if not anchor then self:SetupFrames() end
	if demo then
		anchor:Show()
		self:ShowDemo()
		return
	end
	if not self.db.profile.enabled or not active or not InGroup() or not Hostile() then
		anchor:Hide()
		warned = false
		return
	end
	BuildRoster()
	local list, src = {}, {}
	ScanOthers()
	local holder = Collect(list, src)
	local me = UnitName("player")
	if not next(list) then
		anchor:Hide()
		return
	end
	anchor:Show()
	local ref = Paint(list, holder, SourceLabel(src), me)
	local now = GetTime()
	-- mob changed target. Switching your own target to another mob is no change: only take its holder.
	-- A mob with no target for a moment (casting) keeps the last holder, so a switch through it still shows.
	local mobKey = (UnitGUID and UnitGUID("target")) or UnitName("target")
	if mobKey ~= lastMob then
		lastMob = mobKey
		lastHolder = holder
	elseif holder and holder ~= lastHolder then
		if lastHolder and self.db.profile.switchMsg then
			self:Message(UnitName("target") .. " now on " .. (holder == me and "YOU" or holder), holder == me and "Urgent" or "Attention")
		end
		lastHolder = holder
		warned = false
	end
	-- pre-pull warning: measured against the pull line of the holder's threat
	local mine = list[me] or 0
	local line = 0
	if holder and holder ~= me and list[holder] then
		local melee = false
		local ok, r = pcall(CheckInteractDistance, "target", 3)
		if ok and r then melee = true end
		line = list[holder] * (melee and 1.1 or 1.3)
	end
	local pct = line > 0 and mine / line * 100 or 0
	local close = self.db.profile.warn and line > 0 and mine > 0 and pct >= self.db.profile.warnAt
	if close then
		anchor:SetAccent(1, 0.2, 0.2)
		if not warned or now - lastWarn >= WARN_GAP then
			warned = true
			lastWarn = now
			self:Message("Threat: ease off, you are at " .. math.floor(pct + 0.5) .. "% of the pull line", "Urgent", true,
				self.db.profile.warnSound and "Alarm" or nil)
		end
	else
		local c = BigWigsK5Config.COLOR.accent
		anchor:SetAccent(c[1], c[2], c[3])
		if warned and pct < self.db.profile.warnAt - 10 then warned = false end
	end
	-- optional log, once a second
	local d = self.db.profile.logdata
	if self.db.profile.log and d and now - lastLog >= 1 and table.getn(d) < LOGMAX then
		lastLog = now
		local t = date("%H:%M:%S") .. ";" .. (UnitName("target") or "?") .. ";" .. (holder or "-")
		local name, v
		for name, v in pairs(list) do t = t .. ";" .. name .. "=" .. math.floor(v) .. src[name] end
		table.insert(d, t)
	end
end

------------------------------
--          Events          --
------------------------------

local DAMAGE_EVENTS = {
	"SPELL_SELF_DAMAGE", "SPELL_PARTY_DAMAGE", "SPELL_FRIENDLYPLAYER_DAMAGE",
	"COMBAT_SELF_HITS", "COMBAT_PARTY_HITS", "COMBAT_FRIENDLYPLAYER_HITS",
	"SPELL_PERIODIC_SELF_DAMAGE", "SPELL_PERIODIC_PARTY_DAMAGE",
	"SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "SPELL_PERIODIC_CREATURE_DAMAGE",
}
local HEAL_EVENTS = {
	"SPELL_SELF_BUFF", "SPELL_PARTY_BUFF", "SPELL_FRIENDLYPLAYER_BUFF",
	"SPELL_PERIODIC_SELF_BUFFS", "SPELL_PERIODIC_PARTY_BUFFS", "SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS",
}

function T:OnEnable()
	local i
	for i = 1, table.getn(DAMAGE_EVENTS) do self:RegisterEvent("CHAT_MSG_" .. DAMAGE_EVENTS[i], "OnDamage") end
	for i = 1, table.getn(HEAL_EVENTS) do self:RegisterEvent("CHAT_MSG_" .. HEAL_EVENTS[i], "OnHeal") end
	Compat:RegisterAddonPrefix("KLHTM")
	self:RegisterEvent("CHAT_MSG_ADDON", "OnAddon")
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "OnDeath")
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	active = UnitAffectingCombat and UnitAffectingCombat("player") and true or false
	self:SetupFrames()
end

function T:OnDisable()
	if anchor then anchor:Hide() end
end

function T:PLAYER_REGEN_DISABLED()
	active = true
	Wipe(mem)
	Wipe(dmg)
	Wipe(hurt)
	Wipe(heal)
	lastHolder = nil
	warned = false
	BuildRoster()
end

function T:PLAYER_REGEN_ENABLED()
	active = false
	Wipe(mem)
	Wipe(dmg)
	Wipe(heal)
	warned = false
	self:Refresh()
end

-- Config mode (Gui\Demo.lua): the panel shows sample rows so position and scale can be set.
function T:SetDemo(on)
	demo = on and true or false
	if not anchor then self:SetupFrames() end
	self:Refresh()
end
