-- Bigwigs-k5: counts the threat of the OTHER group members from the combat log, per mob. It is used for
--  * players without any threat meter: the number itself;
--  * players whose meter sends one number for all mobs (KLH Threat Meter, or Big Wigs on a 1.12.1 client without
--    SuperWoW, which cannot tell mobs with the same name apart) and for players whose meter only sends the number on
--    their target (KTMClassic, JimsProxy): which part of it belongs to which mob.
-- The rules are the same as for your own threat (Plugins\ThreatCount.lua). What another player's client does not
-- show is filled in: highest spell rank and the usual threat talents of the class. Stance, forms, blessings and
-- totems are read from the fight itself.
-- Feed: the combat log fields on 1.14.2, the combat text on 1.12.1 (with GUIDs when SuperWoW is there).
-- Lua 5.0 syntax only.

BigWigsK5ThreatWatch = {}
local W = BigWigsK5ThreatWatch
local C = BigWigsK5ThreatCount
local Compat = BigWigsK5Compat

local on = {}    -- [player][mob key] = threat
local sum = {}   -- [player] = all of it, dead mobs included, as KLH Threat Meter counts
local base = {}  -- [player][mob key] = the part of it that came with a taunt: the number of the player who had the mob
local meter = {} -- [player]["*" or mob name] = {b, d, all}: what that player's own meter says about all mobs (or all with one
-- name): b at the start and at the last taunt, d counted here since then, all counted here. (number - b) / d is how
-- much that player's threat differs from the usual talents; info[player].f keeps it.
local info = {}  -- [player] = modifiers
local sent = {}  -- [player] = {v, t, total, on = {[mob key] = {v, e}}}: numbers of players without Big Wigs
local last = {}  -- [player] = time of the last counted event
local since = {} -- [player] = time of the first one
local parsers

-- usual threat talents of a raider (1.12.1 Talent.dbc values at full rank)
local USUAL = {
	WARRIOR = {},
	PRIEST = {silent = 0.8, shadow = 0.75}, -- Silent Resolve 5/5, Shadow Affinity 3/3
	DRUID = {heal = 0.8, feral = 0.15}, -- Subtlety 5/5, Feral Instinct 5/5 (added to the Bear Form bonus)
	MAGE = {arcane = 0.6, frost = 0.7, fire = 0.7}, -- Arcane Subtlety 2/2, Frost Channeling 3/3, Burning Soul 2/2
	SHAMAN = {heal = 0.85}, -- Healing Grace 3/3
	PALADIN = {heal = 0.5, fury = 1.9}, -- Improved Righteous Fury 3/3
	ROGUE = {}, WARLOCK = {}, HUNTER = {},
}
local DEFENSIVE = 1.3 * 1.15 -- Defensive Stance and Defiance 5/5
-- spells that only work in one stance
local STANCE = {
	["Defensive Stance"] = 2, ["Revenge"] = 2, ["Shield Block"] = 2, ["Shield Wall"] = 2, ["Disarm"] = 2, ["Taunt"] = 2,
	["Battle Stance"] = 1, ["Overpower"] = 1, ["Charge"] = 1, ["Mocking Blow"] = 1, ["Thunder Clap"] = 1, ["Retaliation"] = 1,
	["Berserker Stance"] = 3, ["Whirlwind"] = 3, ["Intercept"] = 3, ["Pummel"] = 3, ["Berserker Rage"] = 3, ["Recklessness"] = 3,
}
-- SuperWoW UNIT_CASTEVENT: casts that print no combat text (Spell.dbc)
local CAST_ID = {[7386] = "Sunder Armor", [7405] = "Sunder Armor", [8380] = "Sunder Armor", [11596] = "Sunder Armor",
	[11597] = "Sunder Armor", [71] = "Defensive Stance", [2457] = "Battle Stance", [2458] = "Berserker Stance",
	[2565] = "Shield Block", [871] = "Shield Wall", [18499] = "Berserker Rage", [1719] = "Recklessness", [20230] = "Retaliation",
	[586] = "Fade", [9578] = "Fade", [9579] = "Fade", [9592] = "Fade", [10941] = "Fade", [10942] = "Fade"}

local ICON = "Interface\\Icons\\"
local function Info(who)
	local p = info[who]
	if not p then
		p = {at = -100}
		info[who] = p
	end
	local now = GetTime()
	if now - p.at < 3 then return p end
	p.at = now
	local unit = C.Roster[who]
	local _, class = UnitClass(unit)
	if class ~= p.class then
		p.class = class
		local k, v
		for k, v in pairs(USUAL[class] or {}) do p[k] = v end
	end
	local g = 1
	p.furyOn = nil
	local i
	for i = 1, 40 do
		local icon = Compat:AuraIcon(unit, i)
		if not icon then break end
		if Compat:SameIcon(icon, ICON .. "Spell_Nature_Brilliance") then g = g * 0.8
		elseif Compat:SameIcon(icon, ICON .. "Spell_Holy_SealOfSalvation") or Compat:SameIcon(icon, ICON .. "Spell_Holy_GreaterBlessingofSalvation") then g = g * 0.7
		elseif class == "PALADIN" and Compat:SameIcon(icon, ICON .. "Spell_Holy_SealOfFury") then p.furyOn = true end
	end
	p.buffs = g
	return p
end

local SetStance
local function Mods(who)
	local p = Info(who)
	if p.class == "WARRIOR" and not p.stance and not p.tank and not p.dealer then
		local unit = C.Roster[who]
		if UnitExists(unit .. "targettarget") and UnitIsUnit(unit .. "targettarget", unit) then SetStance(p, who, 2, true) end
	end
	local g = p.buffs
	if p.class == "WARRIOR" then g = g * ((p.stance or p.tank and 2) == 2 and DEFENSIVE or 0.8)
	elseif p.class == "DRUID" then
		local power = UnitPowerType(C.Roster[who])
		if power == 1 then g = g * (1.3 + p.feral) elseif power == 3 then g = g * 0.71 end
	elseif p.class == "ROGUE" then g = g * 0.71 end
	p.now = g
	return p
end

------------------------------
--         Counting         --
------------------------------

-- jump: not something this player did to the mob (a taunt, a boss ability), so a meter with one number for more mobs
-- may take it up differently: its next number is the new start
local function Put(who, mob, v, jump)
	local t = on[who]
	if not t then
		t = {}
		on[who], base[who], meter[who], sum[who] = t, {}, {["*"] = {b = 0, d = 0, all = 0}}, 0
		if not since[who] then since[who] = GetTime() end
	end
	local old = t[mob] or 0
	if old + v < 0 then v = -old end
	local n = C.Name(mob)
	t[mob] = old + v
	sum[who] = sum[who] + v
	local all = meter[who]
	if not all[n] then all[n] = {b = 0, d = 0, all = 0} end
	all["*"].all = all["*"].all + v
	all[n].all = all[n].all + v
	if jump then
		base[who][mob] = t[mob]
		all["*"].b, all["*"].d, all["*"].at = nil, 0, GetTime()
		all[n].b, all[n].d, all[n].at = nil, 0, GetTime()
	else
		all["*"].d = all["*"].d + v
		all[n].d = all[n].d + v
	end
end

local function Multiply(who, f)
	local t, k, v = on[who]
	if not t then return end
	local b = base[who]
	for k, v in pairs(t) do t[k] = (b[k] or 0) + (v - (b[k] or 0)) * f end
	if sent[who] then for k, v in pairs(sent[who].on) do v.e = (b[k] or 0) + (v.e - (b[k] or 0)) * f end end
	for k, v in pairs(meter[who]) do v.d, v.all = v.d * f, v.all * f end
	sum[who] = sum[who] * f
	if info[who].f then info[who].f = info[who].f / f end
end

-- this player's threat on this mob, corrected with the player's own meter
local function Scaled(who, mob)
	local v, b = on[who][mob] or 0, base[who][mob] or 0
	return b + (v - b) * (info[who] and info[who].f or 1)
end

-- the number of a meter that counts more mobs together
local function Learn(who, key, v)
	local m = meter[who] and meter[who][key]
	if not m then return end
	local p = Info(who)
	local f = p.f or 1
	if not m.b or m.at and GetTime() - m.at < 1.5 then -- just after a taunt the number can still be from before it
		m.b = math.max(0, v - f * m.d)
	elseif m.d >= 300 and not (p.fadeEnd and GetTime() < p.fadeEnd + 1) then
		f = (v - m.b) / m.d
		if f > 0.4 and f < 2.5 then p.f = f else m.b, m.d, m.unseen = v, 0, true end -- did much out of range of this client
	end
end

-- The first sign of a warrior's stance also says in which stance everything before it was done.
-- guess: the mob is on this warrior, so it is most likely the tank; the first real sign decides.
SetStance = function(p, who, s, guess)
	if not p.stance then
		if s == 2 and not p.tank then Multiply(who, DEFENSIVE / 0.8) elseif s ~= 2 and p.tank then Multiply(who, 0.8 / DEFENSIVE) end
	end
	if guess then p.tank = true else p.stance = s end
end
local function Stance(who, spell)
	local s = STANCE[spell]
	if not s then
		-- talents of a damage dealer: having a mob on you does not make you the tank
		if (spell == "Bloodthirst" or spell == "Mortal Strike") and info[who] and not info[who].stance then info[who].dealer = true end
		return
	end
	info[who] = info[who] or {at = -100}
	SetStance(info[who], who, s)
end

function W:Hit(who, spell, mob, dmg, crit, school, dot)
	last[who] = GetTime()
	C.Did(spell, school, dot, who) -- melee or ranged (ThreatCount.lua C.Melee)
	C:Seen(mob)
	Stance(who, spell)
	local m = Mods(who)
	Put(who, mob, C.AttackThreat(m, m.class, spell, dmg, crit, school, dot, C.TopFlat))
end

local part, partWho = 0
local function Part(mob, share) Put(partWho, mob, part * share) end
function W:Heal(who, spell, amount)
	if amount <= 0 or C.NO_HEAL[spell] then return end
	last[who] = GetTime()
	local m = Mods(who)
	part, partWho = C.HealThreat(m, m.class, spell, amount), who
	C:Split(Part)
end

function W:Power(who, spell, amount, kind)
	if spell == "Life Tap" or amount <= 0 then return end
	if kind == "mana" then part = amount * 0.5 elseif kind == "rage" or kind == "energy" then part = amount * 5 else return end
	last[who] = GetTime()
	partWho = who
	C:Split(Part)
end

function W:Cast(who, spell, mob)
	last[who] = GetTime()
	Stance(who, spell)
	if spell == "Vanish" or spell == "Feign Death" then self:Wipe(who) return end
	if spell == "Fade" then Info(who).fadeEnd = GetTime() + 10 return end -- ten seconds (Spell.dbc)
	local s = C.SPELL[spell]
	if not s or not mob then return end
	if s.taunt then
		local holder = C.HolderOf(mob)
		local his = holder and holder ~= who and C.ThreatOf(holder, mob)
		local v = on[who] and on[who][mob] or 0
		v = his and his - v or 0
		if v <= 0 then return end
		part = v
	elseif s.cast then
		part = C.CastThreat(Mods(who), spell, C.TopFlat)
	else
		return
	end
	local p = info[who] or Info(who)
	if p.miss == spell and GetTime() - p.missAt < 0.3 then
		p.miss = nil
		return
	end
	p.cast, p.castAt, p.castV = spell, GetTime(), part
	Put(who, mob, part, s.taunt)
end

-- The cast was dodged, parried, missed or resisted: take it back. The two lines can come in either order, and a
-- 1.12.1 client without SuperWoW sees only the miss of a Sunder Armor.
function W:Miss(who, spell, mob)
	local s = C.SPELL[spell]
	if not s or not (s.cast or s.taunt) then return end
	local p = Info(who)
	if p.cast == spell and GetTime() - p.castAt < 1 then
		p.cast = nil
		Put(who, mob, -p.castV, s.taunt)
	else
		p.miss, p.missAt = spell, GetTime()
	end
end

-- a boss ability that takes threat away from the player it hits
function W:Struck(who, spell, mob)
	local b = C.BOSS_HIT[spell]
	if not b or not on[who] then return end
	b = b[C.Name(mob)] or b
	local v = on[who][mob] or 0
	Put(who, mob, v * b[1] + b[2] - v, true)
end

------------------------------
--          Resets          --
------------------------------

function W:Wipe(who)
	on[who], sum[who], base[who], meter[who], sent[who] = nil, nil, nil, nil, nil
end

function W:WipeAll(mult)
	local who, t, k
	if mult then
		for who, t in pairs(on) do
			for k in pairs(t) do t[k] = t[k] * mult end
			for k in pairs(base[who]) do base[who][k] = base[who][k] * mult end
			for k in pairs(meter[who]) do
				local m = meter[who][k]
				m.b, m.d, m.all = m.b and m.b * mult, m.d * mult, m.all * mult
			end
			sum[who] = sum[who] * mult
		end
		return
	end
	for who in pairs(on) do self:Wipe(who) end
end

-- The mob is dead. A meter with one number for all mobs keeps what was done to it, so the totals stay;
-- the total per name starts again when the last one of that name is dead (as C:Died on a client without ids).
function W:Died(mob)
	local name = C.Name(mob)
	local left = C.Count(name)
	local who, t
	for who, t in pairs(on) do
		t[mob], base[who][mob] = nil, nil
		if left == 0 then meter[who][name] = nil end
	end
	for who, t in pairs(sent) do t.on[mob] = nil end
end

-- the mob healed to full: it starts again, and nobody gets credit for what was done before
function W:Evaded(mob)
	local who, t
	for who, t in pairs(on) do if t[mob] then Put(who, mob, -t[mob], true) end end
end

-- out of combat: nothing left
function W:Left(who)
	if on[who] and GetTime() - (last[who] or 0) > 3 then self:Wipe(who) end
end

------------------------------
--     Numbers of others    --
------------------------------

-- A number from a player without Big Wigs. KLH Threat Meter sends one total for all mobs, KTMClassic and JimsProxy
-- the number on the player's target. KLH Threat Meter gives itself away: it repeats a number that did not change,
-- and it sends twice per second; the others never do (KTM_Net.lua, KtmThreatOriginator.cs, LibThreatClassic2.lua).
-- master: the master target, the only mob KLH Threat Meter counts then.
function W:Number(who, v, mob, master)
	local now = GetTime()
	local e = sent[who]
	if not e then
		e = {on = {}, total = info[who] and info[who].total}
		sent[who] = e
	end
	if e.v and (e.v == v or now - e.t < 0.9) then
		e.total = true
		info[who] = info[who] or {at = -100}
		info[who].total = true
	end
	e.v, e.t = v, now
	local t = on[who]
	if not t then
		if mob then e.on[mob] = {v = v, e = 0} end
		return
	end
	local here = mob and t[mob] or 0
	if not e.total and here > 0 and sum[who] > here * 1.3 then
		-- no proof yet: which reading fits what this player did?
		local m = meter[who]["*"]
		local a, b = v / here, v / (m.b and m.b + m.d or sum[who])
		if a > 0 then
			if a < 1 then a = 1 / a end
			if b < 1 then b = 1 / b end
			e.guess = b < a
		end
	end
	if e.total or e.guess then Learn(who, master or "*", v) end
	if mob then e.on[mob] = {v = v, e = here} end
end

-- A number from a Big Wigs player on a 1.12.1 client without SuperWoW: for all mobs with this name.
function W:NameNumber(who, name, v)
	if info[who] then Learn(who, name, v) end
end

-- one number for more mobs: the part of this mob
local function Split(who, mob, have, key)
	local here = on[who][mob] or 0
	if here <= 0 then return 0 end -- the number is from the others, or from one that died
	local v, m = Scaled(who, mob), meter[who][key]
	-- this client did not see everything: divide the number by what it did see
	if not m then return nil end
	if W.late or m.unseen then return have * here / math.max(m.all, here) end
	if m.b and math.abs(m.b + m.d * (info[who] and info[who].f or 1) - v) <= v * 0.02 then return have end -- it is all on this mob
	local p = info[who]
	if p and p.fadeEnd and GetTime() < p.fadeEnd then v = math.max(0, v - C.TopFlat("Fade")) end
	return v
end

-- Threat of this player on this mob. have: the number this player sent for it, if any; name: that number is the
-- total of all mobs with this name. Returns nil when nothing is known that is better than "have".
function W:Value(who, mob, have, name)
	local t = on[who]
	if not t then
		if have and not name and sent[who] and next(sent[who].on) and not sent[who].on[mob] then return 0 end -- a number for another mob
		return nil
	end
	local here = t[mob] or 0
	if not have then
		local p = info[who]
		if p and p.fadeEnd and GetTime() < p.fadeEnd then here = math.max(0, here - C.TopFlat("Fade")) end
		return here
	end
	if name then return Split(who, mob, have, name) end
	local e = sent[who]
	if not e or sum[who] <= 0 then return nil end
	if e.total or e.guess then return Split(who, mob, have, "*") end
	-- JimsProxy does not know the threat talents of mages (ThreatTracker.cs GetTalentMultiplier), and it also replaces
	-- the number KTMClassic sends. The own count with the usual talents is closer.
	local _, class = UnitClass(C.Roster[who])
	if class == "MAGE" then return here, true end
	local k = e.on[mob]
	if k then
		-- their own number from when they had this mob as target, plus what they did since
		local more = here - k.e
		if more < 0 then more = 0 end
		return k.v + more
	end
	return here
end

function W:Since(who) return since[who] or GetTime() end

------------------------------
--           Feed           --
------------------------------

local function Player(name)
	return name and C.Roster[name] and name ~= UnitName("player") and name or nil
end

-- 1.14.2: the fields of COMBAT_LOG_EVENT_UNFILTERED (CombatTranslator.lua)
local SCHOOL = {[1] = "physical", [2] = "holy", [4] = "fire", [8] = "nature", [16] = "frost", [32] = "shadow", [64] = "arcane"}
local POWER = {[0] = "mana", [1] = "rage", [3] = "energy"}
function W.Log(sub, sGUID, src, dGUID, dst, p1, p2, p3, p4, p5, p6, p7, p10)
	local who = Player(src)
	local id = C.Id(dGUID)
	local mob = id and dst .. "#" .. id
	if who then
		if sub == "SWING_DAMAGE" then
			if mob then W:Hit(who, "white", mob, p1 or 0, p7, SCHOOL[p3]) end
		elseif sub == "SPELL_DAMAGE" or sub == "RANGE_DAMAGE" then
			if mob then W:Hit(who, C.En(p2), mob, p4 or 0, p10, SCHOOL[p6]) end
		elseif sub == "SPELL_PERIODIC_DAMAGE" then
			if mob then W:Hit(who, C.En(p2), mob, p4 or 0, nil, SCHOOL[p6], true) end
		elseif sub == "DAMAGE_SHIELD" then
			if mob then W:Hit(who, "shield", mob, p4 or 0, nil, SCHOOL[p6]) end
		elseif sub == "SPELL_HEAL" or sub == "SPELL_PERIODIC_HEAL" then
			if sub == "SPELL_HEAL" then C.DidHeal(who) end
			W:Heal(who, C.En(p2), (p4 or 0) - (p5 or 0))
		elseif sub == "SPELL_ENERGIZE" or sub == "SPELL_PERIODIC_ENERGIZE" then
			if src == dst then W:Power(who, C.En(p2), p4 or 0, POWER[p6]) end
		elseif sub == "SPELL_CAST_SUCCESS" then W:Cast(who, C.En(p2), mob)
		elseif sub == "SPELL_MISSED" then
			if mob then W:Miss(who, C.En(p2), mob) end
		end
		return
	end
	if sub == "SPELL_DAMAGE" or sub == "SPELL_MISSED" and p4 == "ABSORB" then
		who = Player(dst)
		id = who and C.Id(sGUID)
		if id then W:Struck(who, C.En(p2), src .. "#" .. id) end
	end
end

-- 1.12.1: the combat text about others
local H = {}
local function Mob(name) return not C.Roster[name] and C.Key(name) or nil end
local function Hit(who, spell, mob, dmg, crit, school, dot)
	who, mob = Player(who), Mob(mob)
	if who and mob then W:Hit(who, spell, mob, dmg, crit, C.School(school), dot) end
end
function H.white(who, mob, dmg) Hit(who, "white", mob, dmg) end
function H.hit(who, spell, mob, dmg, school) Hit(who, C.En(spell), mob, dmg, false, school) end
function H.crit(who, spell, mob, dmg, school) Hit(who, C.En(spell), mob, dmg, true, school) end
function H.dot(mob, dmg, school, who, spell) Hit(who, C.En(spell), mob, dmg, false, school, true) end
function H.shield(who, dmg, school, mob) Hit(who, "shield", mob, dmg, false, school) end
function H.cast(who, spell, mob)
	who = Player(who)
	if who then W:Cast(who, C.En(spell), Mob(mob)) end
end
function H.perform(who, spell)
	who = Player(who)
	if who then W:Cast(who, C.En(spell)) end
end
function H.miss(who, spell, mob)
	who, mob = Player(who), Mob(mob)
	if who and mob then W:Miss(who, C.En(spell), mob) end
end
-- the line has the full heal and comes before the health changes
local function Heal(who, spell, target, amount)
	who = Player(who)
	if not who then return end
	local unit = C.GetUnit(target)
	if not unit then return end
	local room = UnitHealthMax(unit) - UnitHealth(unit)
	if amount > room then amount = room end
	W:Heal(who, C.En(spell), amount)
end
-- a direct heal counts as ranged (ThreatCount.lua C.Melee); ticks do not
local function Direct(who) if Player(who) then C.DidHeal(who) end end
function H.heal(who, spell, target, amount) Direct(who) Heal(who, spell, target, amount) end
function H.healme(who, spell, amount) Direct(who) Heal(who, spell, UnitName("player"), amount) end
function H.hot(target, amount, who, spell) Heal(who, spell, target, amount) end
function H.hotme(amount, who, spell) Heal(who, spell, UnitName("player"), amount) end
function H.power(target, amount, kind, who, spell)
	who = target == who and Player(who)
	if who then W:Power(who, C.En(spell), amount, string.lower(kind)) end
end
function H.gain(who, spell)
	who = Player(who)
	if who then Stance(who, C.En(spell)) end
end
function H.struck(mob, spell, who)
	who, mob = Player(who), Mob(mob)
	if who and mob then W:Struck(who, C.En(spell), mob) end
end
function H.none() end

local DAMAGE = {"hit", "SPELLLOGSCHOOLOTHEROTHER", "crit", "SPELLLOGCRITSCHOOLOTHEROTHER", "hit", "SPELLLOGOTHEROTHER",
	"crit", "SPELLLOGCRITOTHEROTHER", "cast", "SPELLPERFORMGOOTHERTARGETTED", "cast", "SPELLCASTGOOTHERTARGETTED",
	"miss", "SPELLMISSOTHEROTHER", "miss", "SPELLDODGEDOTHEROTHER", "miss", "SPELLPARRIEDOTHEROTHER", "miss", "SPELLBLOCKEDOTHEROTHER",
	"miss", "SPELLRESISTOTHEROTHER", "miss", "SPELLIMMUNEOTHEROTHER", "miss", "SPELLEVADEDOTHEROTHER", "miss", "SPELLDEFLECTEDOTHEROTHER",
	"miss", "SPELLREFLECTOTHEROTHER",
	"perform", "SIMPLEPERFORMOTHEROTHER", "perform", "SPELLPERFORMGOOTHER", "perform", "SPELLCASTGOOTHER"}
local WHITE = {"white", "COMBATHITOTHEROTHER", "white", "COMBATHITCRITOTHEROTHER"}
local HEAL = {"healme", "HEALEDCRITOTHERSELF", "heal", "HEALEDCRITOTHEROTHER", "healme", "HEALEDOTHERSELF", "heal", "HEALEDOTHEROTHER",
	"power", "POWERGAINOTHEROTHER", "perform", "SPELLPERFORMGOOTHER", "perform", "SPELLCASTGOOTHER"}
local HOT = {"hotme", "PERIODICAURAHEALOTHERSELF", "none", "PERIODICAURAHEALSELFSELF", "none", "PERIODICAURAHEALSELFOTHER",
	"hot", "PERIODICAURAHEALOTHEROTHER", "none", "POWERGAINOTHERSELF", "none", "POWERGAINSELFSELF", "power", "POWERGAINOTHEROTHER",
	"gain", "AURAADDEDOTHERHELPFUL"}
local STRUCK = {"struck", "SPELLLOGSCHOOLOTHEROTHER", "struck", "SPELLLOGCRITSCHOOLOTHEROTHER", "struck", "SPELLLOGOTHEROTHER",
	"struck", "SPELLLOGCRITOTHEROTHER", "struck", "SPELLLOGABSORBOTHEROTHER"}
W.events = {
	SPELL_PARTY_DAMAGE = DAMAGE, SPELL_FRIENDLYPLAYER_DAMAGE = DAMAGE,
	COMBAT_PARTY_HITS = WHITE, COMBAT_FRIENDLYPLAYER_HITS = WHITE,
	SPELL_PERIODIC_CREATURE_DAMAGE = {"none", "PERIODICAURADAMAGESELFOTHER", "dot", "PERIODICAURADAMAGEOTHEROTHER"},
	SPELL_DAMAGESHIELDS_ON_OTHERS = {"shield", "DAMAGESHIELDOTHEROTHER"},
	SPELL_PARTY_BUFF = HEAL, SPELL_FRIENDLYPLAYER_BUFF = HEAL,
	SPELL_PERIODIC_SELF_BUFFS = HOT, SPELL_PERIODIC_PARTY_BUFFS = HOT, SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS = HOT,
	SPELL_PERIODIC_CREATURE_BUFFS = {"hot", "PERIODICAURAHEALOTHEROTHER"}, -- pets
	SPELL_CREATURE_VS_PARTY_DAMAGE = STRUCK, SPELL_CREATURE_VS_CREATURE_DAMAGE = STRUCK,
}

function W:Setup() parsers = Compat.isVanilla and C.Parsers(self.events, true) or {} end

function W:Text(ev, text)
	local list = parsers and parsers[ev]
	if not list then return end
	if self.events[string.sub(ev, 10)] == STRUCK then
		-- these events are mostly mob damage: only the few abilities that matter
		local found, name
		for name in pairs(C.BOSS_HIT) do
			if string.find(text, name, 1, true) then found = true end
		end
		if not found then return end
	end
	C.Parse(list, H, text)
end

-- SuperWoW: casts without combat text
function W:CastEvent(who, mob, id)
	who = Player(who)
	if who and CAST_ID[id] then self:Cast(who, CAST_ID[id], mob) end
end
