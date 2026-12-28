-- Bigwigs-k5: the adds of a boss get their raid icons automatically, with the selector of EnemyFramesKronos.
--
-- Option "Mark boss adds and trash automatically", off by default. While it is off this file sends and sets nothing,
-- except while the Mark button runs (see "The Mark button" below) or a boss module with its own switch (see below).
-- While it is on and a boss module with an add list runs (module.markmobs, Core.lua), every add of that boss gets its own raid icon: skull first, then
-- cross, square, moon, triangle, diamond, circle, star (8 down to 1, the order of the game's own menu, 1.14.2
-- unitpopup.lua:231). An add that has an icon keeps it, and an icon that is on a living mob or on a player is never
-- taken away.
--
-- A boss module with its own switch for this (module.markswitch, Core.lua: "Place icon" of Ayamiss) follows that switch:
-- its adds are marked while the switch is on and the module runs, also while the option here is off. With the switch
-- off the Mark button can still mark them by hand.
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
--
-- The Mark button on the raid target bar (Plugins\RaidTargets.lua) starts the same marking by hand, for one boss or
-- one trash pack, also while the option is off. Detect says what the raid is at: a boss with adds that is fought, else
-- what the own target is, else what most raid members target, else the mob under the mouse. The trash packs are in
-- Plugins\TrashPacks.lua, and a mob on the trash list counts too. A name can be in several packs: of those the ones
-- count that hold the most of the names seen in the last few seconds. MarkNow starts the marking, and Press, the click
-- on the button, starts it, and turns it off while marking runs, whatever the target is. It also ends when the boss
-- module turns off (the boss died) or restarts (a wipe),
-- when no mob of the pack is left, when the raid was in combat with it and is out of combat (for a minute while the boss
-- module still runs the fight: on Razorgore the raid can drop combat between the waves), when the zone changes, or when
-- this player is no longer leader or assistant. A pack with stay (Plugins\TrashPacks.lua: the Suppression Room) does not end
-- when its mobs are gone or the raid is out of combat, however long: the next ones come later. A click ends it, the zone,
-- or the loss of leader or assistant.
-- Lua 5.0 syntax only (no "#", no "...", no "%" operator).

local Compat = BigWigsK5Compat
local vanilla = Compat.isVanilla
local BZ = AceLibrary("Babble-Zone-2.2")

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

-- Are the adds of this boss not to be marked? A module with its own switch keeps it there, else profile.bossoff has it.
local function BossOff(module)
	if module.markswitch then return not module.db.profile[module.markswitch] end
	return M.db.profile.bossoff and M.db.profile.bossoff[module.bossSync]
end

-- Does a boss module run that marks its adds by its own switch?
local function OwnSwitch()
	local name, module
	for name, module in BigWigs:IterateModules() do
		if module.markswitch and module.markmobs and BigWigs:IsModuleActive(module) and not BossOff(module) then return true end
	end
	return false
end

-- The rows of the page with the bosses: a switch for each boss with adds, under the name of its raid.
local function BossRows()
	local rows = {}
	local name, module
	for name, module in BigWigs:IterateModules() do
		if module.markmobs and module:IsBossModule() and not module.trashMod then
			local key = module.bossSync
			local boss = module
			local mobs = module.markmobs
			if type(mobs) == "string" then mobs = {mobs} end
			local rank = BigWigsK5Config.BossRank(key) or 100000
			local raid = math.floor(rank / 100) * 100
			rows[key] = {
				type = "toggle", order = rank,
				name = module.translatedName or key,
				desc = "Marks: " .. table.concat(mobs, ", ") .. ".",
				get = function() return not BossOff(boss) end,
				set = function(v)
					if boss.markswitch then
						boss.db.profile[boss.markswitch] = v and true or false
					else
						if not M.db.profile.bossoff then M.db.profile.bossoff = {} end
						M.db.profile.bossoff[key] = not v and true or nil
					end
					M:Toggled()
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
			desc = "Puts a raid icon on every add of a boss, for the bosses with adds from Molten Core to Naxxramas, and on the trash mobs on your list and the elites in the Suppression Room. You must be raid leader or assistant. When several players have this on, one of them marks. On 1.14.2 with the optional proxy patch the selector also marks adds that nobody targets.",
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
local OUT = 5        -- the Mark button: seconds the raid is out of combat after a fight until the marking ends
local CALM = 60      -- the same while the boss module still runs the fight, as Raids\BWL\Razorgore.lua waits
local GONE = 3       -- the Mark button: seconds without a mob of the pack, after its marked mobs died, until it ends
local RECENT = 5     -- seconds a seen trash name helps to tell the pack
local HOLD = 10      -- seconds a detected boss or pack stays when nobody has it as target any more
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
	started = false,  -- the option is on, a boss module marks by its own switch, or the Mark button runs
	manual = nil,     -- what the Mark button marks: {boss, active, title, list, names, zone, seen, had, fought, out, stay}
	watching = false, -- a boss module with an add list runs in this zone
	act = false,      -- and this player is in a raid as leader or assistant
	names = {},       -- [mob name] = true: the adds to mark, and the trash mobs of the list that were seen
	trash = nil,      -- [mob name in small letters] = true: the trash list, nil when it is empty
	fromTrash = {},   -- [mob name] = true: this name in names is trash, not a boss add
	gone = {},        -- [mob name] = seconds without a sign of the mob until its icon is free again (module.markgone)
	auto = {},        -- [mob name] = true: trash that the automatic marking takes from a trash module (markmobs)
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
	if S.manual and not player and not isDead and S.manual.names[name] then
		S.manual.seen = now
		if UnitAffectingCombat(unit) then S.manual.fought = true end
	end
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

local function RaidInCombat()
	if UnitAffectingCombat("player") then return true end
	local i
	for i = 1, Compat:GetRaidCount() do
		if UnitAffectingCombat(RAID[i]) then return true end
	end
	return false
end

-- Is what the Mark button marks over?
local function ManualOver(now)
	local m = S.manual
	if m.stay then return false end
	local engaged = m.boss and m.boss.engaged
	if engaged then m.fought = true end
	if RaidInCombat() then
		m.out = nil
	elseif m.fought then
		if not m.out then m.out = now end
		if now - m.out >= (engaged and CALM or OUT) then return true end
	end
	if m.boss then return false end -- the boss module tells (Modules, Reboot)
	local i
	for i = 1, 8 do
		local h = S.held[i]
		if h and OnMob(h) and m.names[h.name] then
			m.had = true
			return false
		end
	end
	return now - m.seen >= (m.had and GONE or FORGET)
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
	if not act then
		if S.manual then self:EndManual() end
		return
	end
	if S.lib and not S.selector and S.lib.IsReady() then self:Selector() end

	local unit, name, id = LookAll(now)
	if next(S.fromTrash) or S.trash or S.manual then
		-- the trash list works all night: an icon on a mob that went away must not stay in use
		local i
		for i = 1, 8 do
			local h = S.held[i]
			if h and now - h.seen > (S.gone[h.name] or FORGET) and (S.fromTrash[h.name] or not S.names[h.name]) then S.held[i] = nil end
		end
	end

	if S.manual and ManualOver(now) then
		self:EndManual()
		return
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
local START_EVENTS = {"BigWigs_RecvSync", "BigWigs_CoreEnabled", "BigWigs_RebootModule", "ZONE_CHANGED_NEW_AREA"}
local START_HANDLERS = {"BigWigs_RecvSync", "Throttles", "Reboot", "Modules"}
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
	S.names, S.deathText, S.fromTrash, S.gone, S.auto, S.trash = {}, {}, {}, {}, {}, nil
	local manual = S.manual
	if manual then
		local active = manual.boss and BigWigs:IsModuleActive(manual.boss)
		if (zone ~= manual.zone and zone ~= "") or (manual.active and not active) then
			self:EndManual()
			return
		end
		if active then manual.active = true end
	end
	local auto = self.db.profile.enabled
	local any = false
	local name, module
	for name, module in BigWigs:IterateModules() do
		local mobs = module.markmobs
		if mobs and (auto or module.markswitch) and module:IsBossModule() and BigWigs:IsModuleActive(module) and not BossOff(module)
			and BigWigs:ZoneIsTrigger(module, zone) then
			if type(mobs) == "string" then mobs = {mobs} end
			for _, mob in pairs(mobs) do
				AddName(mob)
				if module.trashMod then S.fromTrash[mob], S.auto[mob] = true, true end
				if module.markgone then S.fromTrash[mob], S.gone[mob] = true, module.markgone end
				any = true
			end
		end
	end
	local trash = self.db.profile.trash or {}
	local i
	for i = 1, auto and table.getn(trash) or 0 do
		if not S.trash then S.trash = {} end
		S.trash[string.lower(trash[i])] = true
		any = true
	end
	if manual then
		for i = 1, table.getn(manual.list) do
			local mob = manual.list[i]
			if not S.names[mob] then
				AddName(mob)
				if not manual.boss then S.fromTrash[mob] = true end
				if manual.boss and manual.boss.markgone then S.fromTrash[mob], S.gone[mob] = true, manual.boss.markgone end
			end
		end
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
function M:Reboot(name)
	local boss = S.manual and S.manual.boss
	if boss and (name == boss:ToString() or name == boss.bossSync) then
		self:EndManual()
	else
		Forget()
	end
end

------------------------------
--      The Mark button     --
------------------------------

-- What Detect remembers. zone: the zone it is for. bosses: the boss modules with adds of that zone. packs: [mob name]
-- = the packs with that mob. seen: [trash name] = when. found: {boss or nil, mob, title, list, names}, at: when it was
-- last seen, looked: when the units were read last.
local D = {looked = 0, at = 0}

local function NewZone(zone)
	D.zone, D.found, D.seen, D.bosses, D.packs = zone, nil, {}, {}, {}
	local name, module
	for name, module in BigWigs:IterateModules() do
		if module.markmobs and module:IsBossModule() and not module.trashMod and BigWigs:ZoneIsTrigger(module, zone) then
			table.insert(D.bosses, module)
		end
	end
	local list = BigWigsK5TrashPacks[BZ:HasReverseTranslation(zone) and BZ:GetReverseTranslation(zone) or zone] or {}
	local i, k
	for i = 1, table.getn(list) do
		for k = 1, table.getn(list[i]) do
			local mob = list[i][k]
			if not D.packs[mob] then D.packs[mob] = {} end
			table.insert(D.packs[mob], list[i])
		end
	end
end

-- Is this mob on the trash list?
local function Listed(name)
	local trash = M.db.profile.trash or {}
	local i
	for i = 1, table.getn(trash) do
		if string.lower(trash[i]) == string.lower(name) then return true end
	end
	return false
end

-- Does the Mark button leave this boss alone? Not for its own switch: a click on "Active" turns that off, and the next
-- click must be able to start again.
local function Hidden(module)
	return not module.markswitch and BossOff(module)
end

local function Adds(module)
	local mobs = module.markmobs
	if type(mobs) == "string" then mobs = {mobs} end
	return mobs
end

-- What this unit belongs to: a boss module, the name of a trash mob, or nil.
local function Spot(unit, now)
	if not UnitExists(unit) or UnitIsPlayer(unit) or UnitPlayerControlled(unit) or UnitIsDead(unit) then return nil end
	local name = UnitName(unit)
	if not name then return nil end
	local i
	for i = 1, table.getn(D.bosses) do
		if not Hidden(D.bosses[i]) and BigWigs:MobIsTrigger(D.bosses[i], name) then return D.bosses[i] end
	end
	if not UnitCanAttack("player", unit) then return nil end
	if D.packs[name] or Listed(name) then
		D.seen[name] = now
		return name
	end
	for i = 1, table.getn(D.bosses) do
		if not Hidden(D.bosses[i]) then
			for _, mob in pairs(Adds(D.bosses[i])) do
				if mob == name then return D.bosses[i] end
			end
		end
	end
	return nil
end

local function Found(boss, mob, title)
	return {boss = boss, mob = mob, title = title, list = {}, names = {}}
end

local function AddTo(found, name)
	if found.names[name] then return end
	found.names[name] = true
	table.insert(found.list, name)
end

local function FoundBoss(module)
	local found = Found(module, nil, module.translatedName or module:ToString())
	for _, mob in pairs(Adds(module)) do AddTo(found, mob) end
	return found
end

local function FoundTrash(name, now)
	local found = Found(nil, name, "Trash pack")
	AddTo(found, name)
	local packs = D.packs[name] or {}
	local best, score = 0, {}
	local i, k
	for i = 1, table.getn(packs) do
		score[i] = 0
		for k = 1, table.getn(packs[i]) do
			local at = D.seen[packs[i][k]]
			if at and now - at <= RECENT then score[i] = score[i] + 1 end
		end
		if score[i] > best then best = score[i] end
	end
	for i = 1, table.getn(packs) do
		if score[i] == best then
			for k = 1, table.getn(packs[i]) do AddTo(found, packs[i][k]) end
			if packs[i].stay then found.stay = true end
		end
	end
	for mob, at in pairs(D.seen) do
		if now - at <= RECENT and Listed(mob) then AddTo(found, mob) end
	end
	return found
end

-- The same mobs as before: what is shown stays as it is, whichever of them is the target now.
local function Same(a, b)
	if not a or a.boss ~= b.boss or table.getn(a.list) ~= table.getn(b.list) then return false end
	local i
	for i = 1, table.getn(b.list) do
		if not a.names[b.list[i]] then return false end
	end
	return true
end

local function Read(now)
	local i
	local what
	for i = 1, table.getn(D.bosses) do
		local module = D.bosses[i]
		if not what and module.engaged and not Hidden(module) and BigWigs:IsModuleActive(module) then what = module end
	end
	local target = Spot("target", now)
	local most, votes = nil, {}
	for i = 1, Compat:GetRaidCount() do
		local spot = Spot(RAIDTARGET[i], now)
		if spot then
			votes[spot] = (votes[spot] or 0) + 1
			if not most or votes[spot] > votes[most] then most = spot end
		end
	end
	local mouse = Spot("mouseover", now)
	what = what or target or most or mouse
	if what then
		local found = type(what) == "string" and FoundTrash(what, now) or FoundBoss(what)
		if Same(D.found, found) then D.found.mob = found.mob else D.found = found end
		D.at = now
	elseif D.found and now - D.at > HOLD then
		D.found = nil
	end
end

-- True: the automatic marking already takes care of these mobs.
local function Automatic(found)
	if not S.act then return false end
	if found.boss then
		return (M.db.profile.enabled or found.boss.markswitch) and not BossOff(found.boss) and BigWigs:IsModuleActive(found.boss)
			and true or false
	end
	if not M.db.profile.enabled then return false end
	local i
	for i = 1, table.getn(found.list) do
		if not Listed(found.list[i]) and not S.auto[found.list[i]] then return false end
	end
	return true
end

-- The own switch of this boss module off, when what was found is a boss that has one.
local function SwitchOff(found)
	local boss = found and found.boss
	if boss and boss.markswitch then boss.db.profile[boss.markswitch] = false end
end

-- For the raid target bar: the boss or trash pack ({title, list}) or nil, whether marking runs, and whether a click on
-- the button also turns the automatic marking off. While the Mark button's marking runs, it is what that marks, also
-- when the raid is at something else.
function M:Detect()
	local zone = GetRealZoneText()
	if zone ~= D.zone then NewZone(zone) end
	local now = GetTime()
	if now - D.looked >= SCAN or now < D.looked then
		D.looked = now
		Read(now)
	end
	local found, manual = D.found, S.manual
	local auto = found and Automatic(found) or manual and Automatic(manual) or false
	if manual then return manual, true, auto end
	return found, auto, auto
end

-- The Mark button: marks what was detected.
function M:MarkNow()
	local found = D.found or S.manual
	if not found or Compat:GetRaidCount() == 0 or not Compat:IsRaidLeaderOrOfficer() or not BigWigs:IsModuleActive(self) then return end
	S.manual = {
		boss = found.boss, title = found.title, list = found.list, names = found.names,
		zone = GetRealZoneText(), seen = GetTime(), stay = found.stay,
	}
	if S.owner ~= S.me then S.owner = nil end -- who presses the button marks: claim at the first mob
	S.asked = nil
	if S.started then
		Forget()
		self:Modules()
		self:Scan()
	else
		self:Start()
	end
end

-- A click on the button. While marking runs: off. When the automatic marking takes care of these mobs its option goes
-- off too, and the own switch of the boss ("Place icon" of Ayamiss), else it would go on with them at once.
-- What the raid is at stays detected, so the next click can start.
function M:Press()
	local found, marking, auto = self:Detect()
	if not marking then
		self:MarkNow()
		return
	end
	found = D.found or found
	if auto then
		self.db.profile.enabled = false
		SwitchOff(found)
		SwitchOff(S.manual)
	end
	if S.manual then self:EndManual() else self:Toggled() end
	D.found, D.at = found, GetTime()
	if auto and BigWigsK5Config and BigWigsK5Config.Refresh then BigWigsK5Config:Refresh() end
end

-- What the Mark button marked is over: back to the automatic marking, or off.
function M:EndManual()
	S.manual, D.found = nil, nil
	Forget()
	self:Toggled()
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
	S.names, S.deathText, S.fromTrash, S.gone, S.auto, S.trash, S.zone = {}, {}, {}, {}, {}, nil, nil
end

-- the option or the own switch of a boss module changed, or a module started or stopped
function M:Toggled()
	if (self.db.profile.enabled or S.manual or OwnSwitch()) and BigWigs:IsModuleActive(self) then
		if S.started then self:Modules() else self:Start() end
	else
		self:Stop()
	end
end

function M:OnEnable()
	self:RegisterEvent("Ace2_AddonEnabled", "Toggled")
	self:RegisterEvent("Ace2_AddonDisabled", "Toggled")
	if self.db.profile.enabled or OwnSwitch() then self:Start() end
end

function M:OnDisable()
	S.manual = nil
	self:Stop()
end
