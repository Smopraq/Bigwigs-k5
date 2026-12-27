-- Bigwigs-k5 res panel.
-- A flat panel (same look as the threat panel) that shows, while group members are dead, who is ressing whom,
-- and in which order to res: Shamans (Paladins for Alliance), then Priests, then Druids, then everybody else.
-- Under it the running Rebirth and Ankh (Reincarnation) cooldowns of the group.
-- Res casts and cooldowns are sent the way CT_RaidAssist and oRA2 send them (prefix "CTRA"; CT_RAMenu.lua
-- CT_RA_SpellStartCast/SpellEndCast, CT_RaidAssist.lua CT_RA_ParseMessage and the UseSoulstone hook, oRA2
-- Participant\Resurrection.lua and Participant\CoolDown.lua), so K5, CTRA and oRA2 users see each other:
--   "RES <name>"  I started a res on <name>        "RESNO"     my res cast ended
--   "RESSED"      I have a res waiting to accept   "NORESSED"  I declined it
--   "CANRES"      I can res myself (Soulstone or Ankh)
--   "CD 1 <min>"  my Rebirth is ready in <min> minutes, "CD 2 <min>" the same for my Ankh
-- K5 stays silent while CT_RaidAssist or oRA2 of the same player already sends these.
-- Cooldowns (1.12.1 Spell.dbc): Rebirth 20484-20748 RecoveryTime 1800000 ms (30 min); Reincarnation 21169 3600000 ms
-- (60 min), Improved Reincarnation 16184 / 16209 take 600000 / 1200000 ms off (aura 107, basepoints -600001 / -1200001).
-- Lua 5.0 syntax only (no "#", no "...", no "%" operator).

local Compat = BigWigsK5Compat
local BS = AceLibrary("Babble-Spell-2.2")
local vanilla = Compat.isVanilla

BigWigsRes = BigWigs:NewModule("Res")
local R = BigWigsRes
R.revision = 1
R.consoleCmd = "respanel"

R.defaultDB = {
	enabled = true,
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	posx = nil,
	posy = nil,
}

local hidden = false -- the panel's X: hidden until the next fight starts (not saved; the option is the off switch)

R.consoleOptions = {
	type = "group",
	name = "Res panel",
	desc = "Shows who is ressing whom while group members are dead, which classes to res first, and the Rebirth and Ankh timers.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Show the res panel",
			desc = "Show the panel in a group while a group member is dead.",
			-- off while the panel is closed with its X, so one click brings it back at once (the saved option stays on)
			get = function() return R.db.profile.enabled and not hidden end,
			set = function(v) R.db.profile.enabled = v hidden = false R:Refresh() end,
		},
	},
}

local PREFIX = "CTRA"
local PAD = 10
local TITLE_H = 30
local ROW_H = 16
local ROW_GAP = 2
local WIDTH = 210
local MAX_ROWS = 16
local REFRESH = 0.25
local RES_MAX = 15 -- seconds a "RES" counts without its "RESNO" (a res cast takes 10 s at most)
local WAIT_MAX = 70 -- seconds a waiting res counts: the accept popup times out after 60 s (StaticPopup.lua RESURRECT timeout)
local REBIRTH_CD = 1800
local ANKH_CD = 3600
-- The Ankh use in the 1.14.2 combat log is "Reincarnation" 21169 (SPELL_CAST_SUCCESS after the shaman's UNIT_DIED).
-- The client hands addons spell id 0, so it is matched by name, and only while the own death is the last thing seen:
-- 20608 "Reincarnation" (the passive) is cast without a death (L's logs 12 to 23 December: 15 x 21169, 2 x 20608).
local FEIGN = "Interface\\Icons\\Ability_Rogue_FeignDeath" -- Feign Death 5384, SpellIcon 857 (1.12.1 DBC)
local FEIGN_ID = 5384

local RES = {[BS["Resurrection"]] = true, [BS["Redemption"]] = true, [BS["Ancestral Spirit"]] = true, [BS["Rebirth"]] = true}
local REBIRTH = BS["Rebirth"]

-- res order by class: Shamans (Horde) and Paladins (Alliance) first, then Priests, then Druids
local RANK = {SHAMAN = 1, PALADIN = 1, PRIEST = 2, DRUID = 3}

local anchor, rows
local accum = 0
local demo = false
local me
local ressers = {}  -- [caster] = {target, at}
local waiting = {}  -- [name] = time the waiting res runs out
local selfres = {}  -- [name] = true: can res themself
local cds = {}      -- [name] = {k = 1 (Rebirth) or 2 (Ankh), e = GetTime() when ready}
local wasRaid = false

local function Bare(name)
	if not name then return nil end
	local dash = string.find(name, "-", 1, true)
	if dash then return string.sub(name, 1, dash - 1) end
	return name
end

local function Floor(v) return math.floor(v) end
local function Clock(s)
	s = math.ceil(s)
	local m = Floor(s / 60)
	return string.format("%d:%02d", m, s - m * 60)
end

------------------------------
--          Group           --
------------------------------

local function Units()
	local list = {}
	local i
	local n = Compat:GetRaidCount()
	if n > 0 then
		for i = 1, n do table.insert(list, "raid" .. i) end
		return list
	end
	table.insert(list, "player")
	for i = 1, Compat:GetPartyCount() do table.insert(list, "party" .. i) end
	return list
end

local function InGroup() return Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0 end

local function UnitFor(name)
	if not name then return nil end
	local list = Units()
	local i
	for i = 1, table.getn(list) do
		if UnitName(list[i]) == name then return list[i] end
	end
	return nil
end

local function Feigning(unit)
	local i
	for i = 1, 32 do
		if vanilla then
			local icon = UnitBuff(unit, i)
			if not icon then return false end
			if icon == FEIGN then return true end
		else
			local name, _, _, _, _, _, _, _, _, id = UnitBuff(unit, i)
			if not name then return false end
			if id == FEIGN_ID then return true end
		end
	end
	return false
end

local function Dead(unit)
	return UnitIsDeadOrGhost(unit) and not Feigning(unit)
end

-- the channel group members read (Plugins\HealSender.lua Channel): 1.12.1 RAID, which a party also gets;
-- 1.14.2 RAID or PARTY. Nothing in a battleground.
local function Channel()
	if BigWigs.InBattleground and BigWigs:InBattleground() then return nil end
	if vanilla then
		if InGroup() then return "RAID" end
		return nil
	end
	if Compat:GetRaidCount() > 0 then return "RAID" end
	if Compat:GetPartyCount() > 0 then return "PARTY" end
	return nil
end

-- CT_RaidAssist sends all of these itself; oRA2 sends the res lines (Participant\Resurrection.lua) and the
-- cooldown lines (Participant\CoolDown.lua) in a raid
local function OraOn(mod)
	return Compat:GetRaidCount() > 0 and type(oRA) == "table" and type(mod) == "table" and type(oRA.IsModuleActive) == "function"
		and oRA:IsModuleActive(mod) and true or false
end
local function OtherSends(cd)
	if type(CT_RA_AddMessage) == "function" then return true end
	if cd then return OraOn(oRAPCoolDown) end
	return OraOn(oRAPResurrection)
end

local function Send(msg, cd)
	if OtherSends(cd) then return end
	local ch = Channel()
	if not ch then return end
	Compat:SendAddonMessage(PREFIX, msg, ch)
end

------------------------------
--        Cooldowns         --
------------------------------

local function Save()
	local c = R.db.char
	local list = {}
	local now = GetTime()
	local name, v
	for name, v in pairs(cds) do
		if v.e > now then list[name] = {k = v.k, e = v.e} end
	end
	c.rescd = {at = now, list = list}
end

-- known cooldowns survive a reload: GetTime() runs on across it. A saved time later than now means the clock
-- started over (a new computer session), and then nothing saved is used.
local function Load()
	local c = R.db.char.rescd
	if type(c) ~= "table" or type(c.at) ~= "number" or type(c.list) ~= "table" then return end
	local now = GetTime()
	if now < c.at or now - c.at > ANKH_CD then return end
	local name, v
	for name, v in pairs(c.list) do
		if type(v) == "table" and type(v.e) == "number" and v.e > now and v.e - now <= ANKH_CD then cds[name] = {k = v.k, e = v.e} end
	end
end

-- a cooldown from a "CD k min" line; minutes are rounded up by the sender, so a known end less than a minute
-- before the new one is the same cooldown, measured more exactly
local function SetCd(name, k, secs)
	local now = GetTime()
	local e = now + secs
	local old = cds[name]
	if old and old.k == k and old.e <= e + 0.5 and old.e > e - 60 then return end
	cds[name] = {k = k, e = e}
	Save()
end

local function Minutes(secs) return math.ceil(secs / 60) end

local function AnkhCd()
	local cd = ANKH_CD
	local t, i
	for t = 1, GetNumTalentTabs() do
		for i = 1, GetNumTalents(t) do
			local name, _, _, _, rank = GetTalentInfo(t, i)
			if name == BS["Improved Reincarnation"] then return cd - (rank or 0) * 600 end
		end
	end
	return cd
end

local function OwnCd(k, secs)
	cds[me] = {k = k, e = GetTime() + secs}
	Save()
	Send("CD " .. k .. " " .. Minutes(secs), true)
end

------------------------------
--         Receive          --
------------------------------

local function Line(msg, sender, now)
	local _, _, who = string.find(msg, "^RES (.+)$")
	if who then
		ressers[sender] = {target = who, at = now}
		return
	end
	if msg == "RESNO" then ressers[sender] = nil return end
	if msg == "RESSED" then waiting[sender] = now + WAIT_MAX return end
	if msg == "NORESSED" then waiting[sender] = nil return end
	if msg == "CANRES" then selfres[sender] = true return end
	local _, _, k, m = string.find(msg, "^CD (%d+) (%d+)$")
	if k == "1" or k == "2" then SetCd(sender, tonumber(k), tonumber(m) * 60) end
end

function R:CHAT_MSG_ADDON(prefix, msg, channel, sender)
	if prefix ~= PREFIX or type(msg) ~= "string" then return end
	if channel ~= "RAID" and channel ~= "PARTY" then return end
	sender = Bare(sender)
	if not UnitFor(sender) then return end
	local now = GetTime()
	local s = 1
	while true do
		local p = string.find(msg, "#", s, true)
		if not p then Line(string.sub(msg, s), sender, now) break end
		Line(string.sub(msg, s, p - 1), sender, now)
		s = p + 1
	end
	self:Refresh()
end

-- a player who joins a raid (or reloads in one) asks for the running cooldowns; every player with a running
-- Rebirth or Ankh of their own answers once, spread over 0.5 to 2.5 s
function R:BigWigs_RecvSync(sync, rest, nick)
	if sync ~= "BWK5ResCdAsk" or Bare(nick) == me then return end
	local c = cds[me]
	if not c or c.e <= GetTime() then return end
	self:ScheduleEvent("BigWigsResCdAnswer", function()
		local o = cds[me]
		local left = o and o.e - GetTime()
		if left and left > 0 then Send("CD " .. o.k .. " " .. Minutes(left), true) end
	end, 0.5 + math.random() * 2)
end

------------------------------
--       Own casts          --
------------------------------

local cast -- the res being cast: {name, target}

local function StartRes(name, target)
	cast = {name = name, target = target}
	ressers[me] = {target = target, at = GetTime()}
	Send("RES " .. target)
	R:Refresh()
end

local function EndRes()
	if not cast then return end
	cast = nil
	ressers[me] = nil
	Send("RESNO")
	R:Refresh()
end

-- 1.12.1: the target of a res comes from the cast calls (the same hooks as CT_RaidAssist CT_RADetectSpells.lua,
-- oRA2 Participant\Resurrection.lua and Plugins\HealSender.lua Enable112). The hooks call the original first.
local pend = {}
local failedAt

local function Busy() return pend.name and pend.at == GetTime() and not SpellIsTargeting() end
local function Failed()
	if failedAt == GetTime() then failedAt = nil return true end
	return false
end
local function Pick(unit)
	if pend.name and not pend.target and UnitExists(unit) and UnitIsPlayer(unit) then pend.target = UnitName(unit) end
end
local function Chose(name)
	if not name or not RES[name] then return end
	pend.name, pend.target, pend.at = name, nil, GetTime()
	if not SpellIsTargeting() and UnitExists("target") and UnitIsPlayer("target") and not UnitCanAttack("player", "target") then
		Pick("target")
	end
end

local function RebirthSlot()
	local i = 1
	local s = GetSpellName(i, BOOKTYPE_SPELL or "spell")
	while s do
		if s == REBIRTH then return i end
		i = i + 1
		s = GetSpellName(i, BOOKTYPE_SPELL or "spell")
	end
	return nil
end

function R:CheckRebirth()
	local slot = RebirthSlot()
	if not slot then return end
	local start, dur = GetSpellCooldown(slot, BOOKTYPE_SPELL or "spell")
	if start and dur and dur > 60 then
		local left = start + dur - GetTime()
		if left > 0 then OwnCd(1, left) end
	end
end

function R:Hook112()
	if self.hooked then return end
	self.hooked = true
	local tip = CreateFrame("GameTooltip", "BigWigsK5ResTip", nil, "GameTooltipTemplate")
	tip:SetOwner(WorldFrame, "ANCHOR_NONE")
	local G = getfenv(0)

	local oCastSpell = G.CastSpell
	G.CastSpell = function(id, book)
		local a, b = oCastSpell(id, book)
		if Failed() or Busy() then return a, b end
		Chose(GetSpellName(id, book))
		return a, b
	end

	local oCastSpellByName = G.CastSpellByName
	G.CastSpellByName = function(text, onSelf)
		local a, b = oCastSpellByName(text, onSelf)
		if Failed() or type(text) ~= "string" or Busy() then return a, b end
		local _, _, name = string.find(text, "^([^%(]+)")
		Chose(name)
		return a, b
	end

	local oUseAction = G.UseAction
	G.UseAction = function(slot, checkCursor, onSelf)
		tip:ClearLines()
		tip:SetAction(slot)
		local left = getglobal("BigWigsK5ResTipTextLeft1")
		local name = left and left:GetText()
		local a, b = oUseAction(slot, checkCursor, onSelf)
		-- a macro is left alone: its CastSpellByName call is seen by the hook above
		if Failed() or GetActionText(slot) or Busy() then return a, b end
		Chose(name)
		return a, b
	end

	local oSpellTargetUnit = G.SpellTargetUnit
	G.SpellTargetUnit = function(unit)
		local targeting = SpellIsTargeting()
		local a, b = oSpellTargetUnit(unit)
		if targeting and pend.name and not SpellIsTargeting() then Pick(unit) end
		return a, b
	end

	local oTargetUnit = G.TargetUnit
	G.TargetUnit = function(unit)
		if pend.name and SpellIsTargeting() then Pick(unit) end
		return oTargetUnit(unit)
	end

	local oSpellStopTargeting = G.SpellStopTargeting
	G.SpellStopTargeting = function()
		local a, b = oSpellStopTargeting()
		pend.name, pend.target = nil, nil
		return a, b
	end

	-- a click on a corpse while the res waits for its target (the corpse tooltip names it, as in CT_RaidAssist)
	local oMouseDown = WorldFrame:GetScript("OnMouseDown")
	WorldFrame:SetScript("OnMouseDown", function(a1, a2, a3)
		if pend.name and SpellIsTargeting() then
			local unit = "mouseover"
			local line = GameTooltipTextLeft1
			if line and line:IsVisible() and line:GetText() then
				local _, _, who = string.find(line:GetText(), "^Corpse of (.+)$")
				if who then unit = UnitFor(who) or unit end
			end
			if UnitExists(unit) then Pick(unit) end
		end
		if oMouseDown then return oMouseDown(a1, a2, a3) end
	end)

	-- Ankh: the death popup calls UseSoulstone; HasSoulstone names the Ankh "Reincarnation" (CT_RaidAssist.lua
	-- CT_RA_newUseSoulstone, oRA2 Participant\CoolDown.lua UseSoulstone)
	local oUseSoulstone = G.UseSoulstone
	if type(oUseSoulstone) == "function" then
		G.UseSoulstone = function(a1, a2)
			local text = HasSoulstone()
			local x, y = oUseSoulstone(a1, a2)
			if text == BS["Reincarnation"] then OwnCd(2, AnkhCd()) end
			return x, y
		end
	end

	local oDecline = G.DeclineResurrect
	if type(oDecline) == "function" then
		G.DeclineResurrect = function(a1, a2)
			local x, y = oDecline(a1, a2)
			Send("NORESSED")
			return x, y
		end
	end
end

function R:SPELLCAST_START(name)
	if not pend.name or pend.name ~= name or not pend.target then
		pend.name, pend.target = nil, nil
		return
	end
	local target = pend.target
	pend.name, pend.target = nil, nil
	StartRes(name, target)
end

function R:SPELLCAST_STOP()
	pend.name, pend.target = nil, nil
	local was = cast and cast.name
	EndRes()
	-- the cast went off: the spell book shows the real cooldown (SpellBookFrame.lua GetSpellCooldown)
	if was == REBIRTH then self:ScheduleEvent("BigWigsResRebirth", self.CheckRebirth, 0.5, self) end
end

function R:SPELLCAST_FAILED()
	failedAt = GetTime()
	pend.name, pend.target = nil, nil
	EndRes()
end

function R:SPELLCAST_INTERRUPTED()
	pend.name, pend.target = nil, nil
	EndRes()
end

-- 1.14.2: UNIT_SPELLCAST_SENT names the target (as Plugins\HealSender.lua Enable114 reads it)
local sent

function R:UNIT_SPELLCAST_SENT(unit, target, castGUID, id)
	if unit ~= "player" then return end
	local name = GetSpellInfo(id)
	if not name or not RES[name] or not target or target == "" then sent = nil return end
	sent = {id = id, name = name, target = Bare(target)}
end

function R:UNIT_SPELLCAST_START(unit, castGUID, id)
	if unit ~= "player" then return end
	if not sent or sent.id ~= id then sent = nil return end
	local s = sent
	sent = nil
	StartRes(s.name, s.target)
end

function R:UNIT_SPELLCAST_STOP(unit, castGUID, id)
	if unit ~= "player" then return end
	EndRes()
end

-- 1.14.2 combat log (L's logs: SPELL_CAST_SUCCESS names the res target; the own Rebirth; the Ankh 21169 the shaman
-- casts on themself after dying)
local playerGUID
local ownDied -- the own UNIT_DIED came, and no own cast since
function R:COMBAT_LOG_EVENT_UNFILTERED()
	local _, sub, _, sGUID, sName, _, _, dGUID, dName, _, _, _, name = CombatLogGetCurrentEventInfo()
	if sub == "UNIT_DIED" and dGUID == playerGUID then ownDied = true return end
	if sub ~= "SPELL_CAST_SUCCESS" then return end
	if sGUID == playerGUID then
		if name == REBIRTH then OwnCd(1, REBIRTH_CD)
		elseif name == BS["Reincarnation"] and ownDied then OwnCd(2, AnkhCd()) end
		ownDied = nil
	end
	if name and RES[name] and dName then
		local d = Bare(dName)
		local u = UnitFor(d)
		if u and Dead(u) and UnitFor(Bare(sName)) then
			waiting[d] = GetTime() + WAIT_MAX
			self:Refresh()
		end
	end
end

-- a res is waiting for me to accept it (both clients fire RESURRECT_REQUEST: 1.12.1 UIParent.lua,
-- 1.14.2 interface_vanilla\framexml\uiparent.lua)
function R:RESURRECT_REQUEST()
	if not InGroup() then return end
	waiting[me] = GetTime() + WAIT_MAX
	Send("RESSED")
	self:Refresh()
end

-- I can res myself: 1.12.1 HasSoulstone (StaticPopup.lua DEATH), 1.14.2 C_DeathInfo.GetSelfResurrectOptions
-- (interface\framexml\staticpopup.lua OnResurrectButtonClick)
function R:PLAYER_DEAD()
	if not InGroup() then return end
	local can = false
	if vanilla then
		can = HasSoulstone() and true or false
	elseif C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions then
		local opts = C_DeathInfo.GetSelfResurrectOptions()
		local i
		if opts then for i = 1, table.getn(opts) do if opts[i].canUse then can = true end end end
	end
	if can then
		selfres[me] = true
		Send("CANRES")
	end
	self:Refresh()
end

------------------------------
--          Panel           --
------------------------------

function R:SetupFrames()
	if anchor then return end
	local S = BigWigsK5Config
	local f = CreateFrame("Frame", "BigWigsResAnchor", UIParent)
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
		R:SavePosition()
	end)
	f.title = S.Panel(f, "Res")
	-- the X hides the panel until the next fight or until "Show the res panel" is switched on again; only that
	-- option turns it off for good. S:Refresh: an open options window shows the switch as it is now.
	f.close = S.CloseButton(f, function() hidden = true R:Refresh() S:Refresh() end)
	f.note = S.Text(f, GameFontHighlightSmall)
	f.note:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -10)
	f.note:SetJustifyH("RIGHT")
	f.note:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
	f.scalebadge = S.ScaleWheel(f,
		function() return R.db.profile.scale or 1 end,
		function(v) R.db.profile.scale = v R:ApplyScale() end, 28, true,
		function() return R:CurrentOpacity() end,
		function(v) R.db.profile.opacity = v R:ApplyOpacity() end)
	f.grip = S.DragGrip(f)
	f.grip:SetParent(f.scalebadge)
	f.grip:SetPoint("RIGHT", f.scalebadge, "LEFT", -6, 0)
	-- the refresh runs on its own frame: a hidden panel gets no OnUpdate (as Plugins\Threat.lua)
	local d = CreateFrame("Frame", nil, UIParent)
	d:SetScript("OnUpdate", function(a1, a2)
		accum = accum + (a2 or arg1 or 0)
		if accum >= REFRESH then
			accum = 0
			R:Tick()
			R:Refresh()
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
		-- res first: an accent strip on the left of a row whose class is ressed first and who has no res yet
		r.mark = S.Tex(r, "ARTWORK", S.COLOR.accent, 1)
		r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
		r.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.mark:SetWidth(2)
		r.name = S.Text(r, GameFontHighlightSmall)
		r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
		r.name:SetWidth(92)
		r.name:SetHeight(ROW_H)
		r.info = S.Text(r, GameFontHighlightSmall)
		r.info:SetPoint("RIGHT", r, "RIGHT", -4, 0)
		r.info:SetWidth(96)
		r.info:SetHeight(ROW_H)
		r.info:SetJustifyH("RIGHT")
		r:Hide()
		rows[i] = r
	end
	anchor = f
	self:ScaleFrames(self:CurrentScale())
	self:ApplyOpacity()
	local x, y = self.db.profile.posx, self.db.profile.posy
	if x and y then
		local s = f:GetEffectiveScale()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 700)
	end
end

function R:CurrentScale() return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale() end

function R:CurrentOpacity()
	local v = self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

function R:ApplyOpacity() if anchor then anchor:SetAlpha(self:CurrentOpacity()) end end

function R:ScaleFrames(scale) if anchor then anchor:SetScale(scale) end end

function R:ApplyScale()
	if not anchor then return end
	local scale = self:CurrentScale()
	BigWigsK5Config.SetScaleKeepTopLeft(anchor, scale)
	self:ScaleFrames(scale)
	if self.db.profile.posx and self.db.profile.posy then self:SavePosition() end
end

function R:SavePosition()
	if not anchor then return end
	local s = anchor:GetEffectiveScale()
	self.db.profile.posx = anchor:GetLeft() * s
	self.db.profile.posy = anchor:GetTop() * s
end

local function ClassColor(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then return c.r, c.g, c.b end
	return 0.6, 0.6, 0.6
end

-- the plain-word order line: Shamans or Paladins by faction
local function OrderText()
	local first = UnitFactionGroup("player") == "Alliance" and "Paladins" or "Shamans"
	return "Res first: " .. first .. " > Priests > Druids"
end

-- one entry per row: {kind = "note" | "dead" | "head" | "cd" | "more", ...}
local function Paint(list, deadCount)
	local S = BigWigsK5Config
	local n = table.getn(list)
	if n > MAX_ROWS then n = MAX_ROWS end
	local i
	for i = 1, MAX_ROWS do
		local r = rows[i]
		local e = list[i]
		if i <= n and e then
			r.mark:Hide()
			r.bg:Show()
			r.info:SetText("")
			r.info:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
			if e.kind == "note" or e.kind == "head" or e.kind == "more" then
				r.bg:Hide()
				r.name:SetWidth(WIDTH - 2 * PAD - 8)
				r.name:SetText(e.text)
				r.name:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
			else
				r.name:SetWidth(92)
				r.name:SetText(e.name)
				r.name:SetTextColor(ClassColor(e.class))
				r.info:SetText(e.info or "")
				if e.color then r.info:SetTextColor(e.color[1], e.color[2], e.color[3]) end
				if e.first then r.mark:Show() end
			end
			r:Show()
		else
			r:Hide()
		end
	end
	anchor:SetHeight(TITLE_H + (n > 0 and n or 1) * (ROW_H + ROW_GAP) + 6)
	anchor.note:SetText(deadCount .. " dead")
end

local GREEN = {0.35, 0.9, 0.4}
local WARN = {1, 0.55, 0.15}
local MUTED = {0.55, 0.58, 0.66}

-- the rows of the dead and of the cooldowns: list of {name, class}, ressers, waiting, selfres and cds
local function Build(dead, now)
	local list = {}
	local i, k
	-- who is ressing whom
	local by = {}
	for k, v in pairs(ressers) do
		if v.at + RES_MAX > now then
			by[v.target] = by[v.target] or {}
			table.insert(by[v.target], k)
		end
	end
	local anyFirst = false
	for i = 1, table.getn(dead) do
		local d = dead[i]
		local who = by[d.name]
		if who then
			table.sort(who)
			if table.getn(who) == 1 then
				d.info, d.color = who[1] .. " ressing", GREEN
			else
				d.info, d.color = table.concat(who, " + "), WARN
			end
		elseif waiting[d.name] and waiting[d.name] > now then
			d.info, d.color = "res waiting", GREEN
		elseif selfres[d.name] then
			d.info, d.color = "self res", MUTED
		end
		d.first = RANK[d.class] ~= nil and d.info == nil
		if d.first then anyFirst = true end
	end
	table.sort(dead, function(a, b)
		local ra, rb = RANK[a.class] or 4, RANK[b.class] or 4
		if ra ~= rb then return ra < rb end
		return a.name < b.name
	end)
	if anyFirst then table.insert(list, {kind = "note", text = OrderText()}) end
	local cdl = {}
	for k, v in pairs(cds) do
		local u = UnitFor(k)
		if v.e > now and u then
			local _, class = UnitClass(u)
			table.insert(cdl, {kind = "cd", name = k, class = class, left = v.e - now,
				info = (v.k == 1 and "Rebirth " or "Ankh ") .. Clock(v.e - now)})
		end
	end
	table.sort(cdl, function(a, b) return a.left < b.left end)
	local room = MAX_ROWS - table.getn(list) - (table.getn(cdl) > 0 and (table.getn(cdl) + 1) or 0)
	if room < 4 then room = 4 end
	local nd = table.getn(dead)
	for i = 1, nd do
		if i == room and nd > room then
			table.insert(list, {kind = "more", text = "+" .. (nd - room + 1) .. " more dead"})
			break
		end
		dead[i].kind = "dead"
		table.insert(list, dead[i])
	end
	if table.getn(cdl) > 0 then
		table.insert(list, {kind = "head", text = "Battle res and Ankh"})
		for i = 1, table.getn(cdl) do table.insert(list, cdl[i]) end
	end
	return list
end

local DEMO_DEAD = {
	{"Earthbinder", "SHAMAN"}, {"Lightwell", "PRIEST"}, {"Holyguy", "PRIEST"}, {"Treehug", "DRUID"},
	{"Tankadin", "WARRIOR"}, {"Magefire", "MAGE"}, {"Stabsworth", "ROGUE"},
}

function R:ShowDemo()
	local dead = {}
	local i
	for i = 1, table.getn(DEMO_DEAD) do table.insert(dead, {name = DEMO_DEAD[i][1], class = DEMO_DEAD[i][2]}) end
	local now = GetTime()
	local saveR, saveW, saveS, saveC = ressers, waiting, selfres, cds
	ressers = {Healbot = {target = "Earthbinder", at = now}, Priesty = {target = "Tankadin", at = now}, Shamy = {target = "Tankadin", at = now}}
	waiting = {Lightwell = now + 30}
	selfres = {}
	cds = {}
	local list = Build(dead, now)
	ressers, waiting, selfres, cds = saveR, saveW, saveS, saveC
	-- sample timers (the demo names are not in the group, so they are added here)
	table.insert(list, {kind = "head", text = "Battle res and Ankh"})
	table.insert(list, {kind = "cd", name = "Treehug", class = "DRUID", info = "Rebirth " .. Clock(1450)})
	table.insert(list, {kind = "cd", name = "Shamy", class = "SHAMAN", info = "Ankh " .. Clock(2462)})
	Paint(list, table.getn(dead))
end

-- Config mode: a panel whose option is off shows "Res panel off" in red over faded rows, so it is
-- clear that it will not show. Rows and title go back when the option is on or config mode ends.
local function OffLook(off)
	local S = BigWigsK5Config
	local a = off and 0.35 or 1
	local k
	for k = 1, MAX_ROWS do rows[k]:SetAlpha(a) end
	if off then
		anchor.title:SetText("Res panel off")
		anchor.title:SetTextColor(1, 0.3, 0.3)
		anchor.note:SetText("")
	else
		anchor.title:SetText("Res")
		anchor.title:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
	end
end

-- clean up what is over: casts without their end line, waiting res that timed out, players alive again
function R:Tick()
	local now = GetTime()
	local k, v
	for k, v in pairs(ressers) do
		local u = UnitFor(v.target)
		if v.at + RES_MAX <= now or not UnitFor(k) or (u and not UnitIsDeadOrGhost(u)) then ressers[k] = nil end
	end
	for k, v in pairs(waiting) do
		local u = UnitFor(k)
		if v <= now or not u or not UnitIsDeadOrGhost(u) then waiting[k] = nil end
	end
	for k in pairs(selfres) do
		local u = UnitFor(k)
		if not u or not UnitIsDeadOrGhost(u) then selfres[k] = nil end
	end
	for k, v in pairs(cds) do
		if v.e <= now then cds[k] = nil end
	end
	-- joined a raid: ask for the running cooldowns once
	local raid = Compat:GetRaidCount() > 0
	if raid and not wasRaid then self:ScheduleEvent("BigWigsResCdAsk", function() R:TriggerEvent("BigWigs_SendSync", "BWK5ResCdAsk") end, 3) end
	wasRaid = raid
end

function R:Refresh()
	if not anchor then self:SetupFrames() end
	if demo then
		anchor:Show()
		self:ShowDemo()
		OffLook(not self.db.profile.enabled)
		return
	end
	if not self.db.profile.enabled or hidden or not InGroup() then
		anchor:Hide()
		return
	end
	local dead = {}
	local list = Units()
	local i
	for i = 1, table.getn(list) do
		local u = list[i]
		if UnitExists(u) and Dead(u) then
			local _, class = UnitClass(u)
			table.insert(dead, {name = UnitName(u), class = class})
		end
	end
	if table.getn(dead) == 0 then
		anchor:Hide()
		return
	end
	Paint(Build(dead, GetTime()), table.getn(dead))
	anchor:Show()
end

-- Config mode (Gui\Demo.lua): the panel shows sample rows so position and scale can be set
function R:SetDemo(on)
	demo = on and true or false
	if not anchor then self:SetupFrames() end
	if not demo then OffLook(false) end
	self:Refresh()
end

function R:PLAYER_REGEN_DISABLED()
	if hidden then -- a new fight shows the panel again after its X
		hidden = false
		BigWigsK5Config:Refresh()
	end
end

function R:OnEnable()
	me = UnitName("player")
	Compat:RegisterAddonPrefix(PREFIX)
	Load()
	self:RegisterEvent("CHAT_MSG_ADDON")
	self:RegisterEvent("BigWigs_RecvSync")
	self:RegisterEvent("RESURRECT_REQUEST")
	self:RegisterEvent("PLAYER_DEAD")
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	if vanilla then
		self:RegisterEvent("SPELLCAST_START")
		self:RegisterEvent("SPELLCAST_STOP")
		self:RegisterEvent("SPELLCAST_FAILED")
		self:RegisterEvent("SPELLCAST_INTERRUPTED")
		self:Hook112()
	else
		playerGUID = UnitGUID("player")
		self:RegisterEvent("UNIT_SPELLCAST_SENT")
		self:RegisterEvent("UNIT_SPELLCAST_START")
		self:RegisterEvent("UNIT_SPELLCAST_STOP")
		self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
		if not self.hooked and type(DeclineResurrect) == "function" then
			self.hooked = true
			hooksecurefunc("DeclineResurrect", function() Send("NORESSED") end)
		end
	end
	wasRaid = false
	self:SetupFrames()
end

function R:OnDisable()
	if anchor then anchor:Hide() end
end
