-- Bigwigs-k5: the adds of a boss get their raid icons automatically, with the selector of EnemyFramesKronos.
--
-- Option "Mark boss adds and trash automatically", off by default. While it is off this file registers, sends and
-- sets nothing. While it is on and a boss module with an add list runs (module.markmobs, Core.lua), every add of
-- that boss gets its own raid icon: skull first, then cross, square, moon, triangle, diamond, circle, star (8 down
-- to 1, the order of the game's own menu, 1.14.2 unitpopup.lua:231). An add that has an icon keeps it, and an icon
-- that is on a living mob or on a player is never taken away.
--
-- Settings: the order of the icons and which of them are used (profile.icons, M.ReadIcons), how many mobs have an
-- icon at most (profile.max: while that many mobs have one, whoever set it, no other mob is marked), bosses whose
-- adds are not marked (profile.bossoff) and a list of trash mobs to mark in every zone (profile.trash). The icons
-- and the maximum also count for "Mark enemies under the mouse" (Plugins\RaidTargets.lua).
--
-- The server's rules (vmangos GroupHandler.cpp:435-457 and Group.cpp:1252-1269, cmangos GroupHandler.cpp:444-471
-- and Group.cpp:576-594): only the raid leader and the assistants may set an icon, a mob has one icon and an icon
-- is on one mob, and every change goes to the whole raid, the sender included (RAID_TARGET_UPDATE).
--
-- How an add is found:
--   Both clients: the own target, the unit under the mouse and the target of every raid member.
--   1.14.2 with the proxy mod (the selector, Libs\BossSlot\BossSlot.lua): also every add with a nameplate and
--   every add in the combat log, so adds that nobody targets. The combat log names the mob's GUID and shows
--   whether it has an icon (raid flags, COMBATLOG_OBJECT_RAIDTARGET1-8 = 1, 2, 4 ... 128). The proxy puts that
--   exact mob in boss slot 2, which makes it a unit ("boss1" to "boss5", whichever then has its GUID). The mob
--   is read there (alive, no icon), the icon is set on that unit and the slot is emptied. Slot 1 is the one of
--   EnemyFramesKronos. The game's own boss frames are kept hidden the way EnemyFramesKronos does it
--   (Targeting.lua HideBossFrame): the first boss frame updates all five (1.14.2 targetframe.lua:163-174).
--
-- One mark at a time. An icon is sent only for a unit that was read in the same moment (alive, no icon), and the
-- next one is sent when the icon shows on that mob. When it cannot be seen there, the next one is sent 1 second
-- after the icon was sent if the server's answer came in (an icon in the raid changed), and after 3 seconds at
-- the latest. On 1.14.2 everything is kept by the mob's GUID. 1.12.1 has no GUID for a mob, so there the wait is
-- what keeps a mob that is seen through two units from getting two icons.
--
-- An icon comes free when its mob dies: on 1.14.2 by the mob's GUID (UNIT_DIED in the combat log). On 1.12.1 when
-- the dead mob is seen with the icon, and else by the death line of a mob of that name: when all eight icons are
-- in use, such a line frees the icon of a mob of that name that was not seen alive since, the one seen last
-- first. The icon of a trash mob comes free with its death line at once, so every pack starts with the first icon,
-- and an icon on a mob that is no boss add is forgotten when nothing was seen of that mob for FORGET seconds.
-- Everything is forgotten when the boss module restarts after a wipe, when this player becomes or stops being
-- leader or assistant, and with a trash list also when the zone changes.
--
-- One client marks. Every raid leader or assistant with the option on could mark, so the clients agree on one:
-- a client that sees an add to mark sends a claim (addon message BWK5AddMarks) and the sender of the last claim
-- is the one that marks. The server hands the raid's addon messages to everybody in one order, the sender
-- included, so every client knows the same sender. The claim is sent after the fraction of the own clock, which
-- differs on every computer, and a client that got somebody's claim in that time sends none. The marking starts
-- 1 second after the last claim. A client claims when nobody has, and also when it has an add to mark and no icon
-- in the raid changed for 3 seconds: the marking client is away, out of range or cannot see that add. A client
-- sends one claim in 3 seconds at most. BWK5AddMarksOff: the marking client turned the option off.
-- Lua 5.0 syntax only (no "#", no "...", no "%" operator).

local Compat = BigWigsK5Compat
local vanilla = Compat.isVanilla

BigWigsAddMarks = BigWigs:NewModule("AddMarks")
local M = BigWigsAddMarks
M.revision = 1
M.consoleCmd = "addmarks"

M.defaultDB = {
	enabled = false,
	icons = "87654321", -- the icons, first to last; "-" before an icon: not used
	max = 8,
	-- bossoff: {[module.bossSync] = true}, trash: {mob name, ...}; both are made when something is put in
}

-- Reads profile.icons: a list of {icon, on}, always all eight.
function M.ReadIcons(text)
	local list, known, on = {}, {}, true
	local i
	for i = 1, string.len(text or "") do
		local c = string.sub(text, i, i)
		local icon = tonumber(c)
		if c == "-" then
			on = false
		else
			if icon and icon >= 1 and icon <= 8 and not known[icon] then
				known[icon] = true
				table.insert(list, {icon, on})
			end
			on = true
		end
	end
	for i = 8, 1, -1 do
		if not known[i] then table.insert(list, {i, true}) end
	end
	return list
end

-- The rows of the page with the bosses: a switch for each boss with adds, under the name of its raid.
local function BossRows()
	local rows = {}
	local name, module
	for name, module in BigWigs:IterateModules() do
		if module.markmobs and module:IsBossModule() then
			local key = module.bossSync
			local mobs = module.markmobs
			if type(mobs) == "string" then mobs = {mobs} end
			local rank = BigWigsK5Config.BossRank(key) or 100000
			local raid = math.floor(rank / 100) * 100
			rows[key] = {
				type = "toggle", order = rank,
				name = module.translatedName or key,
				desc = "Marks: " .. table.concat(mobs, ", ") .. ".",
				get = function() return not (M.db.profile.bossoff and M.db.profile.bossoff[key]) end,
				set = function(v)
					if not M.db.profile.bossoff then M.db.profile.bossoff = {} end
					M.db.profile.bossoff[key] = not v and true or nil
					M:Modules()
				end,
			}
			if type(module.zonename) == "string" then
				rows["raid" .. raid] = {type = "header", order = raid, name = module.zonename}
			end
		end
	end
	return rows
end

-- The rows of the page with the trash list.
local function TrashRows()
	local rows = {
		target = {
			type = "execute", order = 1,
			name = "Add your target",
			desc = "Puts the mob you have targeted on the list.",
			func = function()
				if not UnitExists("target") or UnitIsPlayer("target") or UnitPlayerControlled("target") then
					BigWigs:Print("Target a mob first.")
					return
				end
				M:AddTrash(UnitName("target"))
			end,
		},
		typed = {
			type = "text", order = 2,
			name = "Add a name",
			desc = "Type the full name of the mob and press Enter, for example Molten Giant. Capital letters don't matter.",
			get = function() return "" end,
			set = function(v) M:AddTrash(v) end,
		},
		list = {type = "header", order = 3, name = "Marked trash"},
	}
	local trash = M.db.profile.trash or {}
	local i
	for i = 1, table.getn(trash) do
		local name = trash[i]
		rows["mob" .. i] = {
			type = "execute", order = 3 + i, button = "Remove", danger = true,
			name = name,
			desc = "Takes this mob off the list.",
			func = function() M:RemoveTrash(name) end,
		}
	end
	if table.getn(trash) == 0 then
		rows.none = {type = "description", order = 4, name = "No mobs on the list yet."}
	end
	return rows
end

M.consoleOptions = {
	type = "group",
	name = "Automarker",
	desc = "Raid icons on boss adds and trash, set automatically.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Mark boss adds and trash automatically",
			desc = "Puts a raid icon on every add of a boss, for the bosses with adds from Molten Core to Naxxramas, and on the trash mobs on your list. You must be raid leader or assistant. When several players have this on, one of them marks. On 1.14.2 with the optional proxy patch the selector also marks adds that nobody targets.",
			get = function() return M.db.profile.enabled end,
			set = function(v) M.db.profile.enabled = v M:Toggled() end,
		},
		bosses = {
			type = "group", order = 2, cmdHidden = true,
			name = "Bosses",
			guiName = "Boss adds",
			desc = "Choose the bosses whose adds are marked.",
			disabled = function() return not M.db.profile.enabled end,
			args = {},
			guiArgs = BossRows, -- options window: the rows, made when the page is shown
		},
		trash = {
			type = "group", order = 3, cmdHidden = true,
			name = "Trash",
			guiName = "Trash list",
			desc = "Your own list of trash mobs to mark.",
			disabled = function() return not M.db.profile.enabled end,
			args = {},
			guiArgs = TrashRows,
		},
		icons = {
			type = "text", order = 4, cmdHidden = true,
			name = "Icons: drag to sort, click to turn off",
			desc = "The first free icon from the left is used. Drag an icon to another place to change the order. Click one to stop using it, and again to use it. Counts for boss adds, trash and enemies under the mouse.",
			usage = "",
			icons = M.ReadIcons, -- options window: a row with the eight icons
			get = function() return M.db.profile.icons end,
			set = function(v) M.db.profile.icons = v end,
		},
		max = {
			type = "range", order = 5,
			name = "Marked mobs at most",
			desc = "While this many mobs have a raid icon, no other mob is marked. Icons you set by hand count too. Counts for boss adds, trash and enemies under the mouse.",
			min = 1, max = 8, step = 1,
			get = function() return M.db.profile.max end,
			set = function(v) M.db.profile.max = v end,
		},
		-- a line of text in the options window; the command line does not list it. 1.14.2 only: is the proxy patch active
		selector = Compat:ExactTargetingLine(6),
	},
}

local SCAN = 0.5     -- seconds between two looks at the units
local WAIT = 1       -- seconds a mark waits for the server's answer, or the selector for its boss unit
local SETTLE = 1     -- seconds between the last claim and the first mark of its sender
-- seconds without an icon change after which a client with an add to mark claims; also the longest wait for the
-- server's answer, and the time between two claims of one client
local TAKEOVER = 3
local RETRY = 5     -- seconds until the selector tries a mob again that it did not reach
local SLOT = 2       -- the boss slot of this addon (EnemyFramesKronos uses 1)
local FORGET = 300   -- seconds until an icon on a mob that is no boss add is forgotten when nothing was seen of it
local KILLED = 3     -- 1.12.1: a death line belongs to a marked trash mob seen this many seconds ago at most
local SYNC_CLAIM = "BWK5AddMarks"
local SYNC_OFF = "BWK5AddMarksOff"

local RAID, RAIDTARGET, PLATE, BOSS = {}, {}, {}, {}
do
	local i
	for i = 1, 40 do
		RAID[i] = "raid" .. i
		RAIDTARGET[i] = "raid" .. i .. "target"
		PLATE[i] = "nameplate" .. i
	end
	for i = 1, 5 do
		BOSS[i] = "boss" .. i
	end
end

-- Everything this file remembers, in one table (a Lua 5.0 function reaches 32 outer locals at most).
local S = {
	started = false,  -- the option is on
	watching = false, -- a boss module with an add list runs in this zone
	act = false,      -- and this player is in a raid as leader or assistant
	names = {},       -- [mob name] = true: the adds to mark, and the trash mobs of the list that were seen
	trash = nil,      -- [mob name in small letters] = true: the trash list, nil when it is empty
	fromTrash = {},   -- [mob name] = true: this name in names is from the trash list
	zone = nil,       -- the zone of the last look at the boss modules
	deathText = {},   -- 1.12.1: [death line of the combat log] = mob name
	held = {},        -- [icon] = {id, name, at, seen}: who has the icon. id: the GUID on 1.14.2; on 1.12.1 the
	                  -- name for a player and false for a mob. at: when it was given or first seen, seen: when
	                  -- it was last seen on that mob or player
	deaths = {},      -- 1.12.1: [mob name] = {time of a death line, ...}
	known = {},       -- 1.14.2: [GUID] = mob name: an add without icon that only the selector reaches
	queue = {},       -- 1.14.2: those GUIDs, oldest first
	dead = {},        -- 1.14.2: [GUID] = true: this mob died
	failed = {},      -- 1.14.2: [GUID] = when the selector did not reach this mob; it is tried again RETRY later
	pending = nil,    -- the mark that waits: {unit, slot, id, name, icon, sent, at, ok, heard}
	owner = nil,      -- the raid member whose client marks
	claimed = 0,      -- when the last claim came
	asked = nil,      -- when this client sent its last claim
	want = false,     -- the last look found an add to mark, and this client is not the one that marks
	quiet = nil,      -- since when that is so without any icon change
	me = nil,         -- own name
	lib = nil,        -- 1.14.2: the BossSlot library
	selector = false, -- the proxy answered: the selector works
}

local function Bare(name)
	if not name then return nil end
	local dash = string.find(name, "-", 1, true)
	if dash then return string.sub(name, 1, dash - 1) end
	return name
end

------------------------------
--      Who gets an icon    --
------------------------------

local function AddName(name)
	S.names[name] = true
	if vanilla then
		S.deathText[string.format(UNITDIESOTHER, name)] = name
		S.deathText[string.format(SELFKILLOTHER, name)] = name
		S.deathText[string.format(UNITDESTROYEDOTHER, name)] = name
	end
end

-- Is this a mob to mark? A trash mob of the list goes in S.names with its real name when it is seen first.
local function Wanted(name)
	if S.names[name] then return true end
	if not S.trash or not S.trash[string.lower(name)] then return false end
	AddName(name)
	S.fromTrash[name] = true
	return true
end

-- The icons in use, first to last, and how many mobs may have one. Plugins\RaidTargets.lua uses it too.
function M:Icons()
	local all = self.ReadIcons(self.db.profile.icons)
	local list = {}
	local i
	for i = 1, table.getn(all) do
		if all[i][2] then table.insert(list, all[i][1]) end
	end
	return list, self.db.profile.max or 8
end

------------------------------
--      Who has an icon     --
------------------------------

local function Unqueue(id)
	local k
	for k = 1, table.getn(S.queue) do
		if S.queue[k] == id then
			table.remove(S.queue, k)
			return
		end
	end
end

local function Unknow(id)
	if S.known[id] then
		S.known[id] = nil
		Unqueue(id)
	end
end

-- 1.14.2: an add without icon that no unit to mark shows. The selector takes them in this order. True: it is new.
local function Know(id, name, now)
	if S.known[id] or S.dead[id] then return false end
	local failed = S.failed[id]
	if failed then
		if now - failed < RETRY then return false end
		S.failed[id] = nil
	end
	S.known[id] = name
	table.insert(S.queue, id)
	return true
end

-- The icons on record for this mob or player are free again, except keep and the icon of the mark that waits.
local function Drop(id, keep)
	if not id then return end
	local p = S.pending
	local i
	for i = 1, 8 do
		local h = S.held[i]
		if h and h.id == id and i ~= keep and not (p and p.icon == i) then S.held[i] = nil end
	end
end

-- 1.12.1: did a mob of this name die since this time? take: that death line is used up.
local function DeathSince(name, at, take)
	local list = S.deaths[name]
	if not list then return false end
	local k
	for k = 1, table.getn(list) do
		if list[k] >= at then
			if take then table.remove(list, k) end
			return true
		end
	end
	return false
end

-- A unit or a combat log line shows this icon on a mob or player.
local function Shown(icon, id, name, isDead, now)
	local p = S.pending
	if p and p.icon == icon then
		-- the icon of the mark that waits: only its own mob showing it means something
		if id and id == p.id and not isDead then p.ok = true end
		return
	end
	local h = S.held[icon]
	if isDead then
		-- the mob with this icon is dead: the icon is free (1.12.1: and its death line is used up)
		if h and not h.id and h.name == name then DeathSince(name, h.seen, true) end
		S.held[icon] = nil
		return
	end
	if h and h.id == id and h.name == name then
		h.seen = now
	else
		S.held[icon] = {id = id, name = name, at = now, seen = now}
	end
	Drop(id, icon)
	if id and S.known[id] then Unknow(id) end
end

local function OnMob(h)
	if vanilla then return not h.id end
	return not (h.id and string.find(h.id, "^Player%-"))
end

-- The first icon in use that is on nobody, or nil; also nil while the most mobs that may have an icon have one.
-- 1.12.1 only: a mob has no id there, so when there is none an icon comes back with a death line: the icon of a
-- mob of the dead mob's name that is not in sight alive now and was not seen alive since that line. A mob that is
-- being killed is in sight until it dies, so of several the one seen last is taken. That death line is used up.
local function FreeIcon(now)
	local list, max = M:Icons()
	local use = {}
	local i
	for i = 1, table.getn(list) do use[list[i]] = true end
	while true do
		local free
		for i = 1, table.getn(list) do
			if not free and not S.held[list[i]] then free = list[i] end
		end
		local marked = 0
		for i = 1, 8 do
			if S.held[i] and OnMob(S.held[i]) then marked = marked + 1 end
		end
		if free and marked < max then return free end
		if not vanilla then return nil end
		local best
		for i = 8, 1, -1 do
			local h = S.held[i]
			if h and not h.id and h.seen ~= now and (use[i] or marked >= max) and DeathSince(h.name, h.seen)
				and (not best or h.seen > S.held[best].seen) then
				best = i
			end
		end
		if not best then return nil end
		DeathSince(S.held[best].name, S.held[best].seen, true)
		S.held[best] = nil
	end
end

------------------------------
--      The mark that waits --
------------------------------

-- drop: the icon it kept for its mob is free again
local function EndJob(drop)
	local p = S.pending
	if not p then return end
	S.pending = nil
	if drop and p.sent and S.held[p.icon] and S.held[p.icon].id == p.id then S.held[p.icon] = nil end
	if p.slot then
		S.lib.Clear(SLOT)
		Unknow(p.id)
	end
end

-- 1.14.2: this mob died.
local function Died(id)
	local p = S.pending
	if p and p.id == id then EndJob(true) end
	Drop(id)
	S.dead[id] = true
	Unknow(id)
end

-- Reads one unit: its icon goes on record. Returns the name and the id of an add of the boss that is alive and
-- has no icon.
local function Look(unit, now)
	if not UnitExists(unit) then return nil end
	local name = UnitName(unit)
	if not name then return nil end
	local player = UnitIsPlayer(unit) and true or false
	local id
	if vanilla then
		id = player and name or false
	else
		id = UnitGUID(unit) or false
	end
	-- a player keeps an icon when dead; a dead mob's icon is free
	local isDead = not player and UnitIsDead(unit) and true or false
	local icon = GetRaidTargetIndex(unit)
	if icon == 0 then icon = nil end
	if not vanilla and id and not player then
		if isDead then
			if not S.dead[id] then Died(id) end
		else
			S.dead[id] = nil
		end
	end
	if icon then
		Shown(icon, id, name, isDead, now)
	else
		Drop(id)
	end
	if icon or isDead or player or not Wanted(name) or UnitPlayerControlled(unit) then return nil end
	return name, id
end

-- 1.14.2: the boss unit that has this mob now. The game picks the number, so all five are read.
local function BossUnit(id)
	local i
	for i = 1, 5 do
		if UnitGUID(BOSS[i]) == id then return BOSS[i] end
	end
	return nil
end

local function Send(unit, id, name, icon, now)
	SetRaidTarget(unit, icon)
	S.held[icon] = {id = id, name = name, at = now, seen = now}
end

-- True while a mark waits: the selector for its boss unit, or a sent icon for the server's answer.
local function Waiting(now)
	local p = S.pending
	if not p then return false end
	local unit = p.unit
	if p.slot then
		unit = BossUnit(p.id)
		if not p.sent then
			if unit and UnitExists(unit) then
				-- the mob is a unit now: read it, and mark it when it is an add that still needs an icon
				local name, id = Look(unit, now)
				local icon = name and id == p.id and FreeIcon(now)
				if not icon then
					-- alive and without icon, but not to mark now (a player controls it): later again
					if not name and not GetRaidTargetIndex(unit) and not UnitIsDead(unit) then S.failed[p.id] = now end
					EndJob()
					return false
				end
				Send(unit, p.id, p.name, icon, now)
				p.icon, p.sent, p.at = icon, true, now
				return true
			end
			if now - p.at < WAIT then return true end
			S.failed[p.id] = now
			EndJob()
			return false
		end
	end
	if not p.ok and unit and UnitExists(unit) and GetRaidTargetIndex(unit) == p.icon then
		if vanilla then
			p.ok = UnitName(unit) == p.name
		else
			p.ok = UnitGUID(unit) == p.id
		end
	end
	local waited = now - p.at
	if p.ok or (waited >= WAIT and (p.heard or waited >= TAKEOVER)) then
		EndJob()
		return false
	end
	return true
end

local function Forget()
	EndJob()
	S.held, S.deaths, S.known, S.queue, S.dead, S.failed = {}, {}, {}, {}, {}, {}
	S.want, S.quiet = false, nil
end

------------------------------
--      The selector        --
------------------------------

local function HideBossFrames()
	local i
	for i = 1, 5 do
		local frame = getglobal("Boss" .. i .. "TargetFrame")
		if frame then
			frame:UnregisterAllEvents()
			if frame:IsShown() and not InCombatLockdown() then frame:Hide() end
		end
	end
end

-- Reads whether the proxy answered.
function M:Selector()
	if vanilla or not S.started then return end
	if not S.selector and S.lib and S.lib.IsReady() then
		S.selector = true
		if self:IsEventRegistered("CHAT_MSG_ADDON") then self:UnregisterEvent("CHAT_MSG_ADDON") end
	end
	if S.selector then HideBossFrames() end
end

-- The proxy's answer has prefix "JP". The library reads it in the same moment, so look one frame later.
function M:CHAT_MSG_ADDON(prefix)
	if prefix == "JP" and not S.selector then
		self:ScheduleEvent("BigWigsAddMarksSelector", self.Selector, 0, self)
	end
end

-- For the raid target bar (Plugins\RaidTargets.lua). Its click needs its mob to be the only one in a boss slot, so
-- the selector gives up its slot when the mouse comes on the bar and leaves it alone until the mouse is gone.
M.HideBossFrames = HideBossFrames

function M:FreeSlot()
	if S.pending and S.pending.slot then EndJob() end
end

-- True: this add gets its icon from here.
function M:Wants(name)
	return S.act and Wanted(name) or false
end

------------------------------
--      Looking and marking --
------------------------------

-- Looks at every unit: the icons in use, and the first add without one (its unit, name and id).
local function LookAll(now)
	local unit, name, id
	local a, b = Look("target", now)
	if a then unit, name, id = "target", a, b end
	a, b = Look("mouseover", now)
	if a and not unit then unit, name, id = "mouseover", a, b end
	local i
	for i = 1, Compat:GetRaidCount() do
		a, b = Look(RAIDTARGET[i], now)
		if a and not unit then unit, name, id = RAIDTARGET[i], a, b end
		Look(RAID[i], now)
	end
	if not vanilla then
		for i = 1, 40 do
			a, b = Look(PLATE[i], now)
			if a and b and S.selector then Know(b, a, now) end
		end
	end
	return unit, name, id
end

function M:Scan()
	if not S.started then return end
	local now = GetTime()
	local n = Compat:GetRaidCount()
	if n == 0 then S.owner = nil end
	local act = S.watching and n > 0 and Compat:IsRaidLeaderOrOfficer() and true or false
	if act ~= S.act then
		-- this player may set icons from now on, or no longer: what was known about icons and adds is old
		S.act = act
		Forget()
	end
	if not act then return end
	if S.lib and not S.selector and S.lib.IsReady() then self:Selector() end

	local unit, name, id = LookAll(now)
	if S.trash then
		-- the trash list works all night: an icon on a mob that went away must not stay in use
		local i
		for i = 1, 8 do
			local h = S.held[i]
			if h and now - h.seen > FORGET and (S.fromTrash[h.name] or not S.names[h.name]) then S.held[i] = nil end
		end
	end

	if Waiting(now) then return end

	-- the next add: one that a unit shows, else (1.14.2) the oldest one that only the selector reaches
	if not unit and S.selector then
		id = S.queue[1]
		name = id and S.known[id]
	end
	local icon = name and FreeIcon(now)
	if not icon then
		S.want, S.quiet = false, nil
		return
	end

	-- one client marks
	if S.owner ~= S.me then
		S.want = true
		if not S.quiet then S.quiet = now end
		if not S.owner or now - S.quiet >= TAKEOVER then self:Claim(now) end
		return
	end
	S.want, S.quiet = false, nil
	if now - S.claimed < SETTLE then return end

	if unit then
		Send(unit, id, name, icon, now)
		S.pending = {unit = unit, id = id, name = name, icon = icon, sent = true, at = now}
		if id then Unknow(id) end
	elseif not (BigWigsRaidTargets and BigWigsRaidTargets:UsesSlot()) and S.lib.Set(SLOT, id) ~= false then
		S.pending = {slot = true, id = id, name = name, sent = false, at = now}
	end
end

-- Something changed (a target, the mouse, a nameplate, a boss slot, an icon): look in the next frame, once. Not in
-- the event itself: when an icon goes to a mob that has another one, the server sends two messages, first the old
-- icon off and then the new one on (vmangos Group.cpp:1252-1269), and between the two that mob shows no icon.
function M:Soon()
	if S.act and not self:IsEventScheduled("BigWigsAddMarksLook") then
		self:ScheduleEvent("BigWigsAddMarksLook", self.Scan, 0, self)
	end
end

-- an icon in the raid changed: the marking client is at work, and the server's answer to a sent icon is in
function M:IconChanged()
	S.quiet = nil
	local p = S.pending
	if p and p.sent then p.heard = true end
	self:Soon()
end

-- 1.14.2 combat log: who died, which mobs have an icon, and the adds without one. True: an add is new to the
-- selector.
local function Logged(id, name, flags, now)
	if not id or not name or type(flags) ~= "number" or S.dead[id] then return false end
	local low = flags - math.floor(flags / 256) * 256
	local i, flag = 1, 1
	while i <= 8 do
		if low == flag then
			Shown(i, id, name, false, now)
			return false
		end
		i, flag = i + 1, flag * 2
	end
	local p = S.pending
	if p and p.id == id then return false end -- its icon is on the way
	Drop(id)
	return S.selector and Wanted(name) and string.find(id, "^Creature%-") and Know(id, name, now) or false
end

function M:COMBAT_LOG_EVENT_UNFILTERED()
	if not S.act then return end
	local _, sub, _, sGUID, sName, _, sRaidFlags, dGUID, dName, _, dRaidFlags = CombatLogGetCurrentEventInfo()
	if sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" or sub == "UNIT_DISSIPATES" then
		-- a player keeps an icon when dead
		if dGUID and not string.find(dGUID, "^Player%-") then Died(dGUID) end
		return
	end
	local now = GetTime()
	local new = Logged(sGUID, sName, sRaidFlags, now)
	if Logged(dGUID, dName, dRaidFlags, now) or new then self:Soon() end
end

-- 1.12.1 combat log: the death line of an add (UNITDIESOTHER "%s dies.", SELFKILLOTHER "You have slain %s!",
-- UNITDESTROYEDOTHER "%s is destroyed."; FrameXML GlobalStrings.lua:4423, 3406, 4422)
function M:DeathLine(msg)
	local name = S.deathText[msg]
	if not name or not S.act then return end
	local list = S.deaths[name]
	if not list then
		list = {}
		S.deaths[name] = list
	end
	local now = GetTime()
	table.insert(list, now)
	if table.getn(list) > 40 then table.remove(list, 1) end
	if not S.fromTrash[name] then return end
	-- trash: the icon comes free at once. When the dead mob is still in sight, the look frees it and uses up the line.
	LookAll(now)
	if not DeathSince(name, now) then return end
	local best, i
	for i = 1, 8 do
		local h = S.held[i]
		if h and not h.id and h.name == name and h.seen ~= now and now - h.seen <= KILLED
			and (not best or h.seen > S.held[best].seen) then
			best = i
		end
	end
	if best then
		DeathSince(name, now, true)
		S.held[best] = nil
	end
end

------------------------------
--      One client marks    --
------------------------------

function M:Claim(now)
	if self:IsEventScheduled("BigWigsAddMarksClaim") then return end
	if S.asked and now - S.asked < TAKEOVER then return end -- the last one may still be on its way
	self:ScheduleEvent("BigWigsAddMarksClaim", self.SendClaim, now - math.floor(now), self)
end

function M:SendClaim()
	if not S.act or not S.want or S.owner == S.me then return end
	local now = GetTime()
	-- a client that got a claim in the meantime sends none
	if S.owner and (not S.quiet or now - S.quiet < TAKEOVER) then return end
	S.asked = now
	-- not BigWigs_SendSync: that hands the message to this client at once, before the server's order is known
	Compat:SendAddonMessage("BigWigs", SYNC_CLAIM, "RAID")
end

function M:BigWigs_RecvSync(sync, rest, nick)
	if sync == SYNC_CLAIM then
		nick = Bare(nick)
		if not nick then return end
		S.owner = nick
		S.claimed = GetTime()
		S.quiet = nil
	elseif sync == SYNC_OFF then
		if Bare(nick) == S.owner then S.owner = nil end
	end
end

-- every claim counts: no throttle on these two (Plugins\Comm.lua)
function M:Throttles()
	self:TriggerEvent("BigWigs_ThrottleSync", SYNC_CLAIM, 0)
	self:TriggerEvent("BigWigs_ThrottleSync", SYNC_OFF, 0)
end

------------------------------
--      On and off          --
------------------------------

local WATCH_EVENTS = {"RAID_TARGET_UPDATE", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED"}
local WATCH_HANDLERS = {"IconChanged", "Soon", "Soon"}
if vanilla then
	table.insert(WATCH_EVENTS, "CHAT_MSG_COMBAT_HOSTILE_DEATH")
	table.insert(WATCH_HANDLERS, "DeathLine")
else
	table.insert(WATCH_EVENTS, "COMBAT_LOG_EVENT_UNFILTERED")
	table.insert(WATCH_HANDLERS, "COMBAT_LOG_EVENT_UNFILTERED")
	table.insert(WATCH_EVENTS, "NAME_PLATE_UNIT_ADDED")
	table.insert(WATCH_HANDLERS, "Soon")
	table.insert(WATCH_EVENTS, "INSTANCE_ENCOUNTER_ENGAGE_UNIT")
	table.insert(WATCH_HANDLERS, "Soon")
end
local START_EVENTS = {"BigWigs_RecvSync", "BigWigs_CoreEnabled", "BigWigs_RebootModule", "Ace2_AddonEnabled", "Ace2_AddonDisabled", "ZONE_CHANGED_NEW_AREA"}
local START_HANDLERS = {"BigWigs_RecvSync", "Throttles", "Reboot", "Modules", "Modules", "Modules"}
if not vanilla then
	table.insert(START_EVENTS, "PLAYER_REGEN_ENABLED")
	table.insert(START_HANDLERS, "Selector")
end

local function Register(self, events, handlers, on)
	local i
	for i = 1, table.getn(events) do
		if on then
			self:RegisterEvent(events[i], handlers[i])
		elseif self:IsEventRegistered(events[i]) then
			self:UnregisterEvent(events[i])
		end
	end
end

-- on: a boss module with an add list runs in this zone
function M:Watch(on)
	if on == S.watching then return end
	S.watching = on
	Forget()
	Register(self, WATCH_EVENTS, WATCH_HANDLERS, on)
	if on then
		self:Scan() -- look at once, not at the next half second
	else
		S.act = false
	end
end

-- The mobs to mark: the add lists of the running boss modules of this zone, and the trash list.
function M:Modules()
	if not S.started then return end
	local zone = GetRealZoneText()
	if S.trash and zone ~= S.zone then Forget() end
	S.zone = zone
	S.names, S.deathText, S.fromTrash, S.trash = {}, {}, {}, nil
	local off = self.db.profile.bossoff or {}
	local any = false
	local name, module
	for name, module in BigWigs:IterateModules() do
		local mobs = module.markmobs
		if mobs and module:IsBossModule() and not off[module.bossSync] and BigWigs:IsModuleActive(module)
			and BigWigs:ZoneIsTrigger(module, zone) then
			if type(mobs) == "string" then mobs = {mobs} end
			for _, mob in pairs(mobs) do
				AddName(mob)
				any = true
			end
		end
	end
	local trash = self.db.profile.trash or {}
	local i
	for i = 1, table.getn(trash) do
		if not S.trash then S.trash = {} end
		S.trash[string.lower(trash[i])] = true
		any = true
	end
	self:Watch(any)
end

-- The trash list. Capital letters make no difference, and a name is on it once.
function M:AddTrash(name)
	name = string.gsub(name or "", "^%s*(.-)%s*$", "%1")
	if name == "" then return end
	if not self.db.profile.trash then self.db.profile.trash = {} end
	local trash = self.db.profile.trash
	local i
	for i = 1, table.getn(trash) do
		if string.lower(trash[i]) == string.lower(name) then return end
	end
	table.insert(trash, name)
	self:Modules()
end

function M:RemoveTrash(name)
	local trash = self.db.profile.trash or {}
	local i
	for i = table.getn(trash), 1, -1 do
		if trash[i] == name then table.remove(trash, i) end
	end
	self:Modules()
end

-- The boss module restarted (a wipe): nothing that was known about icons and adds holds any more.
function M:Reboot()
	Forget()
end

function M:Start()
	if S.started then return end
	S.started = true
	S.me = UnitName("player")
	Register(self, START_EVENTS, START_HANDLERS, true)
	self:Throttles()
	if not vanilla then
		S.lib = Compat:BossSlot()
		if S.lib and not S.lib.IsReady() then self:RegisterEvent("CHAT_MSG_ADDON") end
		self:Selector()
	end
	self:ScheduleRepeatingEvent("BigWigsAddMarksScan", self.Scan, SCAN, self)
	self:Modules()
end

function M:Stop()
	if not S.started then return end
	if S.owner == S.me and Compat:GetRaidCount() > 0 then
		Compat:SendAddonMessage("BigWigs", SYNC_OFF, "RAID")
	end
	self:Watch(false)
	Register(self, START_EVENTS, START_HANDLERS, false)
	if self:IsEventRegistered("CHAT_MSG_ADDON") then self:UnregisterEvent("CHAT_MSG_ADDON") end
	self:CancelScheduledEvent("BigWigsAddMarksScan")
	self:CancelScheduledEvent("BigWigsAddMarksLook")
	self:CancelScheduledEvent("BigWigsAddMarksClaim")
	self:CancelScheduledEvent("BigWigsAddMarksSelector")
	S.started, S.selector, S.owner, S.claimed, S.asked = false, false, nil, 0, nil
	S.names, S.deathText, S.fromTrash, S.trash, S.zone = {}, {}, {}, nil, nil
end

-- the option changed
function M:Toggled()
	if self.db.profile.enabled and BigWigs:IsModuleActive(self) then
		self:Start()
	else
		self:Stop()
	end
end

function M:OnEnable()
	if self.db.profile.enabled then self:Start() end
end

function M:OnDisable()
	self:Stop()
end
