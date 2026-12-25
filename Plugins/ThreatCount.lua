-- Bigwigs-k5: counts the player's own threat. One count for both clients, so both show the same number.
-- Rules, talents, gear and boss effects follow KLH Threat Meter 17.35 by Kenco (edited by Sulfuras):
-- KTM_Data.lua (values), KTM_Combat.lua (attacks, heals, power), KTM_My.lua (talents, gear, buffs, resets),
-- KTM_Bosses.lua (boss abilities and events). Differences from KTM, on purpose:
--  * threat is kept per mob, because the server keeps a threat list per mob. Mobs are told apart by the spawn
--    counter in their GUID, which is the same number on both clients: the key of a mob is "Core Hound#00DDA7".
--    1.14.2 always has the GUID, 1.12.1 has it with SuperWoW. A 1.12.1 client without SuperWoW only has names: it
--    counts one total for all mobs with the same name, and a client that has the ids works out the split
--    (Plugins\ThreatWatch.lua);
--  * healing and power gains are split over the mobs you fight, as the server does;
--  * talents and set bonuses have the values of the game's own spell data (1.12.1 Spell.dbc, the spell ids are in
--    the code below) where KTM has other numbers: Feral Instinct adds to the Bear Form bonus (1.45 at 5/5, KTM
--    1.3 x 1.15), Improved Tranquility is 50% per rank (KTM 40%), Shadow Affinity is 8/16/25%, Improved Righteous
--    Fury raises the Righteous Fury bonus by 16/33/50% (KTM adds 0.5), and Netherwind takes 20 from a Fireball,
--    as from an Arcane Missile (KTM 100);
--  * Righteous Fury also raises the threat of the paladin's own heals: it works on the whole Holy school;
--  * Silent Resolve works on Holy, Shadow and Arcane (a Fire, Frost or Nature wand is not lowered), and Shadow
--    Affinity does not work on a wand shot or on Mana Burn;
--  * Plagueheart also lowers the damage over time spells its set bonus names (KTM has a typo there), and a
--    critical hit of one of them is lowered by both parts of the bonus;
--  * Bonescythe works with 6 or more pieces (KTM: exactly 6);
--  * Hamstring and Thunder Clap have their extra threat (LibThreatClassic2 values; both are in the server cores);
--  * a druid's form is read from the power bar (rage or energy): the place of a form on the form bar depends on
--    which forms the druid has learned.
-- Boss yells are no difference: they reset threat exactly when KTM resets (the same texts), or the totals of KTM
-- players would no longer fit (see SPEECH).
-- Plugins\Threat.lua shows and sends the number. Lua 5.0 syntax only.

BigWigsK5ThreatCount = {}
local C = BigWigsK5ThreatCount
local Compat = BigWigsK5Compat
local BS = AceLibrary("Babble-Spell-2.2")

local own = {}    -- [mob key] = threat on that mob
local pool = 0    -- healing and power gains while no mob is known yet: goes to the first one
local seen = {}   -- [mob key] = time of the last hit of the group on it
local known = {}  -- [mob key with id] = time it was last heard of, living mobs only
local recent = {} -- attacks of the last second before combat started
local pend = {}   -- [spell] = {mob, v, t, n}: counted on cast, taken back when it misses
local combat = false
local charmedAt = -10
local fade = 0
local feignResist = -10
local feigning = false
local noThreat = 0 -- Frostfire "Not There": the next spell causes no threat until this time
local shroudEnd, eyeEnd = 0, 0
local rockbiter = 0
local class
local ranks = {}
local mods = {}
local modsAt, gearAt = -100, -100
local twinsAt

------------------------------
--           Mobs           --
------------------------------

-- SuperWoW 1.4 and up: UnitExists returns the GUID as its second value, RAW_COMBATLOG is the combat log with GUIDs.
C.superwow = Compat.isVanilla and (tonumber(SUPERWOW_VERSION or 0) or 0) >= 1.4
C.exact = C.superwow or not Compat.isVanilla -- this client can tell mobs with the same name apart
C.event = nil -- id of the mob in the combat event that is being handled

-- "Creature-0-1-0-0-11673-000000DDA7" (1.14.2) and "0xF130002D9900DDA7" (SuperWoW) -> "00DDA7"
function C.Id(guid)
	if type(guid) ~= "string" then return nil end
	if string.find(guid, "^Creature") or string.find(guid, "^Vehicle") or string.find(guid, "^0[xX][fF]13") then
		return string.upper(string.sub(guid, -6))
	end
	return nil
end

-- the name in a mob key
function C.Name(key)
	if not key then return nil end
	local i = string.find(key, "#", 1, true)
	return i and string.sub(key, 1, i - 1) or key
end

function C.Guid(unit)
	if not Compat.isVanilla then return UnitGUID(unit) end
	if C.superwow then
		local _, guid = UnitExists(unit)
		return guid
	end
	return nil
end

-- "Core Hound#00DDA7", or "Core Hound" when this client cannot know
function C.UnitKey(unit)
	local name = UnitName(unit)
	if not name then return nil end
	local id = C.Id(C.Guid(unit))
	return id and name .. "#" .. id or name
end

-- the mob of the event being handled
function C.Key(name)
	if name and C.event then return name .. "#" .. C.event end
	return name
end

function C.Know(key)
	if key and string.find(key, "#", 1, true) then known[key] = GetTime() end
end

-- living mobs with this name that were heard of in the last minute: how many, and one of them
function C.Count(name)
	local now = GetTime()
	local n, one = 0, nil
	local key, t
	for key, t in pairs(known) do
		if now - t > 60 then known[key] = nil
		elseif C.Name(key) == name then n = n + 1 one = key end
	end
	return n, one
end

function C.Alive(key) return known[key] ~= nil end

------------------------------
--           Data           --
------------------------------

-- mult: threat per point of damage. r: flat threat per rank; ranks that are not listed scale down from the highest.
local SPELL = {
	["Heroic Strike"] = {r = {[8] = 145, [9] = 173}},
	["Shield Slam"] = {r = {[4] = 250}},
	["Revenge"] = {r = {[5] = 315, [6] = 355}},
	["Shield Bash"] = {r = {[3] = 180}},
	["Sunder Armor"] = {r = {[5] = 260}, cast = true},
	["Cleave"] = {r = {[5] = 100}},
	["Hamstring"] = {r = {[3] = 145}},
	["Thunder Clap"] = {r = {[6] = 130}},
	["Feint"] = {r = {-150, -240, -390, -600, -800}, cast = true},
	["Maul"] = {mult = 1.75},
	["Swipe"] = {mult = 1.75},
	["Cower"] = {r = {-240, -390, -600}, cast = true},
	["Searing Pain"] = {mult = 2},
	["Earth Shock"] = {mult = 2},
	["Mind Blast"] = {mult = 2},
	["Holy Shield"] = {mult = 1.2},
	["Distracting Shot"] = {r = {110, 160, 250, 350, 465, 600}, cast = true},
	["Fade"] = {r = {55, 155, 285, 440, 620, 820}},
	["Thunderfury"] = {flat = 241},
	["Taunt"] = {taunt = true},
	["Growl"] = {taunt = true},
}
local ROCKBITER = {6, 10, 16, 27, 41, 55, 72} -- threat per second of weapon speed, per rank
local ROCKBITER_ID = {[29] = 1, [6] = 2, [1] = 3, [503] = 4, [1663] = 5, [683] = 6, [1664] = 7} -- SpellItemEnchantment.dbc

-- Spell.dbc 21879 (Netherwind, 3 pieces): -10000 on Frostbolt and Scorch, -2000 on Fireball, -2000 on Arcane Missiles.
-- KTM measured 100 and 20 for the first and the last (KTM_Combat.lua:368-373), so Fireball is 20 too.
local NETHERWIND = {["Frostbolt"] = 100, ["Scorch"] = 100, ["Fireball"] = 20, ["Arcane Missiles"] = 20}
local DESTRUCTION = {["Shadow Bolt"] = 1, ["Immolate"] = 1, ["Conflagrate"] = 1, ["Searing Pain"] = 1,
	["Rain of Fire"] = 1, ["Soul Fire"] = 1, ["Shadowburn"] = 1, ["Hellfire"] = 1}
local PLAGUEHEART = {["Corruption"] = 1, ["Immolate"] = 1, ["Curse of Agony"] = 1, ["Siphon Life"] = 1}
local BONESCYTHE = {["Sinister Strike"] = 1, ["Backstab"] = 1, ["Eviscerate"] = 1, ["Hemorrhage"] = 1}
local NO_HEAL = {["Holy Nova"] = 1, ["Siphon Life"] = 1, ["Drain Life"] = 1, ["Death Coil"] = 1}
-- the paladin's heals: all of the Holy school (Spell.dbc), so Righteous Fury raises their threat too
local HOLY_HEAL = {["Holy Light"] = 1, ["Flash of Light"] = 1, ["Holy Shock"] = 1, ["Lay on Hands"] = 1,
	["Seal of Light"] = 1, ["Judgement of Light"] = 1}
-- talent values per rank (Spell.dbc): Shadow Affinity 15318, 15272, 15320; Improved Righteous Fury 20468-20470
local SHADOW_AFFINITY = {0.92, 0.84, 0.75}
local RIGHTEOUS_FURY = {0.16, 0.33, 0.5}
-- Shadow spells of a priest that Shadow Affinity does not name: the wand (Spell.dbc 5019, no class) and Mana Burn
local NO_AFFINITY = {["Shoot"] = 1, ["Mana Burn"] = 1}

-- tab and index are the 1.12.1 order (KTM_Data.lua talentinfo, same as Talent.dbc); the name is tried first
local TALENT = {
	["Defiance"] = {3, 9}, ["Silent Resolve"] = {1, 3}, ["Shadow Affinity"] = {3, 3}, ["Subtlety"] = {3, 8},
	["Feral Instinct"] = {2, 3}, ["Improved Tranquility"] = {3, 13}, ["Master Demonologist"] = {2, 15},
	["Arcane Subtlety"] = {1, 1}, ["Frost Channeling"] = {3, 12}, ["Burning Soul"] = {2, 9},
	["Improved Righteous Fury"] = {2, 7}, ["Healing Grace"] = {3, 9}, ["Sleight of Hand"] = {3, 3},
}
-- head, shoulder, chest, waist, legs, feet, wrist, hands
local SLOT = {1, 3, 5, 6, 7, 8, 9, 10}
local SETS = {
	might = {16866, 16868, 16865, 16864, 16867, 16862, 16861, 16863},
	bloodfang = {16908, 16832, 16905, 16910, 16909, 16906, 16911, 16907},
	arcanist = {16795, 16797, 16798, 16802, 16796, 16800, 16799, 16801},
	netherwind = {16914, 16917, 16916, 16818, 16915, 16912, 16918, 16913},
	nemesis = {16929, 16932, 16931, 16933, 16930, 16927, 16934, 16928},
	bonescythe = {22478, 22479, 22476, 22482, 22477, 22480, 22483, 22481},
	plagueheart = {22506, 22507, 22504, 22510, 22505, 22508, 22511, 22509},
}

-- boss abilities that change your threat on the boss: {multiplier, extra threat}
local BOSS_HIT = {
	["Knock Away"] = {0.5, 0, Onyxia = {0.75, 0}}, -- Onyxia: -25% (vmangos boss_onyxia.cpp:400, cmangos SpellEffects.cpp 19633)
	["Wing Buffet"] = {0.5, 0, Onyxia = {1, 0}},
	["Hateful Strike"] = {1, 1000},
	["Sand Blast"] = {0, 0},
}
local MARKS = {["Mark of Blaumeux"] = 1, ["Mark of Korth'azz"] = 1, ["Mark of Mograine"] = 1, ["Mark of Zeliek"] = 1}
-- Boss yells and emotes, as KTM handles them (KTM_Bosses.lua:55-150, texts KTM_enUS.lua:160-173).
-- reset: the phase starts with a clean threat list. master: the speaker becomes the master target on every client,
-- nothing is sent (KTM_MasterTarget.lua:23-35 automastertarget); a name instead of true is used as it is.
local SPEECH = {
	{"flee as the controlling power of the orb is drained", reset = true, master = "Razorgore the Untamed"},
	{"It seems you'll need another lesson", reset = true},
	{"fill me with your RAGE", reset = true, master = true},
	{"Impudent fool! I will kill you myself!", reset = true, master = true},
	{"Come, little ones", reset = true},
	-- Nefarian lands. This must stay KTM's own text, although the server says "BURN! You wretches! BURN!" (cmangos
	-- scriptdev2 text -1469009, Raids\BWL\Nefarian.lua landed_trigger) and so it never matches: KTM players do not
	-- reset there, and their total keeps what they did in phase 1. A reset of Big Wigs alone would put that whole
	-- total on Nefarian. Without it every number on Nefarian is right, because threat is counted per mob.
	{"Burn, you wretches! Burn!", reset = true, master = true},
	{"EAT YOUR BONES", reset = true}, {"BREAK YOU!", reset = true}, {"KILL!", reset = true},
	{"Die, trespasser!", master = true}, {"Glory to the master!", master = true}, {"Your life is forfeit!", master = true},
	{"Pray for mercy!", reset = true, master = true},
}

-- localized spell name -> English name
local ENGLISH = {}
local function Learn(t)
	local name
	for name in pairs(t) do
		ENGLISH[BS:HasTranslation(name) and BS[name] or name] = name
	end
end
Learn(SPELL) Learn(NETHERWIND) Learn(DESTRUCTION) Learn(PLAGUEHEART) Learn(BONESCYTHE) Learn(NO_HEAL)
Learn(HOLY_HEAL) Learn(NO_AFFINITY)
Learn({["Vanish"] = 1, ["Life Tap"] = 1, ["Tranquility"] = 1, ["Blood Siphon"] = 1, ["Arcane Shroud"] = 1,
	["The Eye of Diminution"] = 1, ["Not There"] = 1, ["Knock Away"] = 1, ["Wing Buffet"] = 1})
local function En(name) return name and (ENGLISH[name] or name) end

------------------------------
--     Talents and gear     --
------------------------------

local function Talent(name)
	local want = BS:HasTranslation(name) and BS[name] or name
	local tab, i
	for tab = 1, 3 do
		for i = 1, GetNumTalents(tab) or 0 do
			local n, _, _, _, rank = GetTalentInfo(tab, i)
			if n and (n == want or n == name) then return rank or 0 end
		end
	end
	if not Compat.isVanilla then return 0 end
	local info = TALENT[name]
	local _, _, _, _, rank = GetTalentInfo(info[1], info[2])
	return rank or 0
end

local function Pieces(set)
	local ids = SETS[set]
	local n = 0
	local i
	for i = 1, 8 do
		local link = GetInventoryItemLink("player", SLOT[i])
		if link and string.find(link, "item:" .. ids[i] .. ":", 1, true) then n = n + 1 end
	end
	return n
end

local function Enchant(slot)
	local _, _, e = string.find(GetInventoryItemLink("player", slot) or "", "item:%d+:(%d+)")
	return e
end

local function Buff(icon)
	local i
	for i = 1, 40 do
		local tex = Compat:AuraIcon("player", i)
		if not tex then return false end
		if Compat:SameIcon(tex, "Interface\\Icons\\" .. icon) then return true end
	end
	return false
end

local function Stance()
	local i
	for i = 1, GetNumShapeshiftForms() or 0 do
		local _, b, c = GetShapeshiftFormInfo(i)
		-- 1.12: texture, name, active. 1.14.2: texture, active, castable (stancebar.lua:67)
		local on = c
		if not Compat.isVanilla then on = b end
		if on == 1 or on == true then return i end
	end
	return 0
end

-- flat threat of the highest rank, for players whose spell book is not known
function C.TopFlat(name)
	local s = SPELL[name]
	if not s then return 0 end
	if s.flat then return s.flat end
	local top, k, v = 0
	for k, v in pairs(s.r or {}) do if k > top then top = k end end
	return top > 0 and s.r[top] or 0
end
C.En = En
C.SPELL = SPELL
C.NO_HEAL = NO_HEAL
C.BOSS_HIT = BOSS_HIT

-- talents, set pieces, enchants and spell ranks: every 10 seconds
local function ReadGear(now)
	gearAt = now
	if not class then
		local _, c = UnitClass("player")
		class = c
	end
	local m = mods
	m.global = 1
	if Enchant(10) == "2613" then m.global = m.global * 1.02 end -- gloves: +2% threat
	if Enchant(15) == "2621" then m.global = m.global * 0.98 end -- cloak: -2% threat
	if class == "WARRIOR" then
		m.defiance = 1 + 0.03 * Talent("Defiance")
		m.sunder = Pieces("might") == 8 and 1.15 or 1
	elseif class == "ROGUE" then
		m.feint = (Pieces("bloodfang") > 4 and 1.25 or 1) + 0.1 * Talent("Sleight of Hand")
		m.bonescythe = Pieces("bonescythe") >= 6
	elseif class == "PRIEST" then
		m.silent = 1 - 0.04 * Talent("Silent Resolve")
		m.shadow = SHADOW_AFFINITY[Talent("Shadow Affinity")] or 1
	elseif class == "DRUID" then
		m.heal = 1 - 0.04 * Talent("Subtlety")
		-- Feral Instinct (Spell.dbc 16947-16951) adds 3 per rank to the +30% of Bear Form (21178): 1.45 at 5/5,
		-- as LibThreatClassic2 Druid.lua has it. The two are not multiplied.
		m.feral = 0.03 * Talent("Feral Instinct")
		m.tranq = 1 - 0.5 * Talent("Improved Tranquility") -- Spell.dbc 17123, 17124: -50%, -100%
	elseif class == "MAGE" then
		if Pieces("arcanist") == 8 then m.global = m.global * 0.85 end
		m.netherwind = Pieces("netherwind") > 2
		m.arcane = 1 - 0.2 * Talent("Arcane Subtlety")
		m.frost = 1 - 0.1 * Talent("Frost Channeling")
		m.fire = 1 - 0.15 * Talent("Burning Soul")
	elseif class == "WARLOCK" then
		m.demon = 1 - 0.04 * Talent("Master Demonologist")
		m.nemesis = Pieces("nemesis") == 8
		m.plague = Pieces("plagueheart") >= 6
	elseif class == "SHAMAN" then
		m.heal = 1 - 0.05 * Talent("Healing Grace")
	elseif class == "PALADIN" then
		m.heal = 0.5
		-- Righteous Fury (Spell.dbc 25780): +60% on the Holy school. Improved Righteous Fury raises that bonus.
		m.fury = 1 + 0.6 * (1 + (RIGHTEOUS_FURY[Talent("Improved Righteous Fury")] or 0))
	end
	local i = 1
	while true do
		local name, rank
		if GetSpellName then name, rank = GetSpellName(i, "spell") else name, rank = GetSpellBookItemName(i, "spell") end
		if not name then break end
		local s = SPELL[En(name)]
		if s and s.r then
			local _, _, n = string.find(rank or "", "(%d+)")
			n = tonumber(n)
			if n then ranks[En(name)] = n end
		end
		i = i + 1
	end
end

-- buffs and stance: at most once per second, and only when something is counted
local function Mods()
	local now = GetTime()
	if now - gearAt >= 10 then ReadGear(now) modsAt = -100 end
	if now - modsAt < 1 then return end
	modsAt = now
	local m = mods
	local g = m.global
	if Buff("Spell_Nature_Brilliance") then g = g * 0.8 end -- Tranquil Air
	if Buff("Spell_Holy_SealOfSalvation") or Buff("Spell_Holy_GreaterBlessingofSalvation") then g = g * 0.7 end
	if now < shroudEnd then g = g * 0.3 end
	if now < eyeEnd then g = g * 0.65 end
	if class == "WARRIOR" then
		g = g * (Stance() == 2 and 1.3 * m.defiance or 0.8)
	elseif class == "DRUID" then
		-- rage is Bear Form, energy is Cat Form. The place of a form on the form bar is not used: it depends on
		-- which forms the druid has learned (ThreatWatch.lua reads the other druids the same way).
		local power = UnitPowerType("player")
		if power == 1 then g = g * (1.3 + m.feral) elseif power == 3 then g = g * 0.71 end
	elseif class == "ROGUE" then
		g = g * 0.71
	elseif class == "WARLOCK" then
		if UnitCreatureFamily("pet") == "Imp" then g = g * m.demon end
	elseif class == "PALADIN" then
		m.furyOn = Buff("Spell_Holy_SealOfFury")
	elseif class == "SHAMAN" then
		local has, _, _, id = GetWeaponEnchantInfo()
		if not has then rockbiter = 0
		elseif not Compat.isVanilla then rockbiter = ROCKBITER_ID[id] or 0 end
	end
	m.now = g
end

-- flat threat of a spell at your rank
local function Flat(name)
	local s = SPELL[name]
	if s.flat then return s.flat end
	local rank = ranks[name]
	if not s.r or not rank then return 0 end
	if s.r[rank] then return s.r[rank] end
	local top = 0
	local k
	for k in pairs(s.r) do if k > top then top = k end end
	if rank > top then return s.r[top] end
	return math.floor(s.r[top] * rank / top)
end

------------------------------
--         Counting         --
------------------------------

function C:Value(mob)
	local v = (mob and own[mob] or 0) - fade
	if v < 0 then v = 0 end
	return v
end

local function Put(mob, v)
	if UnitIsCharmed("player") then return end
	if not combat then
		table.insert(recent, {GetTime(), mob, v})
		return
	end
	if mob then own[mob] = (own[mob] or 0) + v else pool = pool + v end
end

local function Single(mob, v)
	if C.IsFriend and C.IsFriend(C.Name(mob)) then return 0 end -- a reflected spell, Goblin Sapper Charge, mind control
	if v < 0 and C:Value(mob) + v < 0 then v = -C:Value(mob) end
	C:Seen(mob)
	Put(mob, v)
	return v
end

-- calls f(mob, part) for every mob the group fights; the parts add up to 1. Returns the number of mobs.
local shares = {}
function C:Split(f)
	local n, latest = 0, 0
	local mob, t
	for mob in pairs(shares) do shares[mob] = nil end
	-- hit in the last 15 seconds, counted from the last hit on any mob (Onyxia in the air, Ragnaros submerged)
	for mob, t in pairs(seen) do
		if t > latest then latest = t end
	end
	for mob, t in pairs(seen) do
		if latest - t < 15 then
			-- without ids one name can stand for more mobs: players with ids told how many there are
			local c = C.exact and 1 or C.Count(mob)
			if c < 1 then c = 1 end
			shares[mob] = c
			n = n + c
		end
	end
	for mob, t in pairs(shares) do f(mob, t / n) end
	return n
end

local poolV
local function PoolPart(mob, part) Put(mob, poolV * part) end
local function Pool(v)
	poolV = v
	if C:Split(PoolPart) == 0 then Put(nil, v) end
end

-- the group hit this mob: it takes part in the split of healing threat
function C:Seen(mob)
	seen[mob] = GetTime()
	C.Know(mob)
	if combat and pool ~= 0 then
		own[mob] = (own[mob] or 0) + pool
		pool = 0
	end
end

-- Threat of one attack. m: modifiers, flat: function(spell) -> flat threat. Also used for the other players
-- (Plugins\ThreatWatch.lua).
function C.AttackThreat(m, class, name, dmg, crit, school, dot, flat)
	local s = name and not dot and SPELL[name]
	local v = dmg
	if s and s.mult then v = dmg * s.mult
	elseif s and not s.cast and not s.taunt then v = dmg + flat(name) end
	if name == "white" and m.weapon then v = v + m.weapon end
	v = v * m.now
	if class == "PRIEST" then
		-- Silent Resolve (Spell.dbc 14523-14787) lowers the threat of three schools: Holy, Shadow and Arcane
		if school == "holy" or school == "shadow" or school == "arcane" then v = v * m.silent end
		-- Shadow Affinity lowers the priest's own Shadow spells
		if school == "shadow" and not NO_AFFINITY[name] then v = v * m.shadow end
		if name == "Holy Nova" then v = 0 end
	elseif class == "MAGE" then
		if school == "arcane" then v = v * m.arcane
		elseif school == "frost" then v = v * m.frost
		elseif school == "fire" then v = v * m.fire end
		if m.netherwind and not dot and NETHERWIND[name] then
			v = v - NETHERWIND[name]
			if v < 0 then v = 0 end
		end
	elseif class == "WARLOCK" then
		if m.nemesis and DESTRUCTION[name] then v = v * 0.8 end
		-- Plagueheart, 6 pieces (Spell.dbc 28746): -25% on spell critical hits and -25% on four spells. Both count
		-- for a critical Immolate (LibThreatClassic2 Warlock.lua does the same).
		if m.plague and name ~= "white" then
			if crit then v = v * 0.75 end
			if PLAGUEHEART[name] then v = v * 0.75 end
		end
	elseif class == "ROGUE" then
		if m.bonescythe and BONESCYTHE[name] then v = v * 0.92 end
	elseif class == "PALADIN" then
		if school == "holy" and m.furyOn then v = v * m.fury end
	end
	if name == "Blood Siphon" then v = 0 end
	return v
end

function C.HealThreat(m, class, name, amount)
	local v = amount * m.now * 0.5
	if class == "PRIEST" then v = v * m.silent
	elseif m.heal then v = v * m.heal end
	if name == "Tranquility" and m.tranq then v = v * m.tranq end
	-- Righteous Fury raises the threat of the Holy school (Spell.dbc 25780), and a paladin's heals are Holy:
	-- the server cores and LibThreatClassic2 (ThreatClassModuleCore.lua parseHeal) count them with it
	if class == "PALADIN" and m.furyOn and HOLY_HEAL[name] then v = v * m.fury end
	return v
end

function C.CastThreat(m, name, flat)
	local v = flat(name) * m.now
	if name == "Sunder Armor" then v = v * (m.sunder or 1) elseif name == "Feint" then v = v * (m.feint or 1) end
	return v
end

-- Melee or ranged for the pull point (Plugins/Threat.lua: 110% in melee, 130% at range): your own last attack
-- decides. A melee swing or a physical melee ability counts as melee; a ranged shot, a spell with a school or a
-- direct heal counts as ranged. A spell line less than 0.5 s after a melee hit is a weapon proc (poison, seal,
-- Thunderfury) and changes nothing. Ticks and damage shields change nothing. Before your first attack: melee.
-- The same rule for every other raid member, from their lines in your combat log (ThreatWatch.lua W:Hit, W.Log,
-- H.heal), so the threat panel can show each player's bar against that player's own pull point.
local SHOT = {["Auto Shot"] = 1, ["Shoot"] = 1, ["Shoot Bow"] = 1, ["Shoot Gun"] = 1, ["Shoot Crossbow"] = 1,
	["Throw"] = 1, ["Multi-Shot"] = 1, ["Aimed Shot"] = 1, ["Scatter Shot"] = 1}
local meleeAt, ranged = {}, {} -- [player name] = time of the last melee hit, true while the last attack was ranged
local function Did(melee, who)
	who = who or UnitName("player")
	local now = GetTime()
	if melee then ranged[who], meleeAt[who] = nil, now elseif now - (meleeAt[who] or 0) > 0.5 then ranged[who] = true end
end
-- who: a player name; nil is you
function C.Melee(who) return not ranged[who or UnitName("player")] end
-- an attack of who (nil is you). name: English spell name, "white" or "shield"; school: lower case English name or nil
function C.Did(name, school, dot, who)
	if not dot and name ~= "shield" then
		Did(name == "white" or ((not school or school == "physical") and not SHOT[name]), who)
	end
end
-- a direct heal of who (nil is you)
function C.DidHeal(who) Did(false, who) end

-- name: English spell name, "white", "shield" or nil. school: lower case English name
local function Attack(name, mob, dmg, crit, school, dot)
	C.Did(name, school, dot)
	Mods()
	mods.weapon = rockbiter > 0 and ROCKBITER[rockbiter] * UnitAttackSpeed("player") or nil
	local v = C.AttackThreat(mods, class, name, dmg, crit, school, dot, Flat)
	if class == "MAGE" and name ~= "white" and GetTime() < noThreat then
		v = 0
		noThreat = 0
	end
	Single(C.Key(mob), v)
end

-- a spell that counts when it is cast (Sunder Armor, Feint, Cower, Distracting Shot, Taunt, Growl)
local function Cast(name, mob)
	local s = SPELL[name]
	if not s or not mob then return end
	local v
	if s.taunt then
		-- you get the threat of the player the mob was on, when that is more than yours (KTM_Combat.lua taunt)
		local holder = C.UnitKey("target") == mob and UnitName("targettarget")
		local his = holder and C.GetThreat and C.GetThreat(holder, mob)
		local mine = C.OwnPart and C.OwnPart(mob) or C:Value(mob)
		if not his or his <= mine then return end
		v = his - mine
	elseif s.cast then
		Mods()
		v = C.CastThreat(mods, name, Flat)
	else
		return
	end
	v = Single(mob, v)
	local now = GetTime()
	local p = pend[name]
	if not p or now - p.t > 2 or p.mob ~= mob then
		p = {mob = mob, n = 0}
		pend[name] = p
	end
	p.v, p.t, p.n = v, now, p.n + 1
end

-- the spell missed or could not be cast
local function Retract(name)
	local p = pend[name]
	if not p or p.n < 1 or GetTime() - p.t > 2 then return end
	p.n = p.n - 1
	Single(p.mob, -p.v)
end

local function Heal(name, target, amount)
	if UnitName("target") == target and UnitIsEnemy("player", "target") then return end
	Mods()
	-- 1.12 writes the full heal, and the line comes before the health changes: take off the overheal.
	-- 1.14.2 text already has it taken off (CombatTranslator.lua).
	if Compat.isVanilla then
		local unit = C.GetUnit and C.GetUnit(target)
		if unit then
			local room = UnitHealthMax(unit) - UnitHealth(unit)
			if amount > room then amount = room end
		end
	end
	if amount <= 0 or NO_HEAL[name] then return end
	Pool(C.HealThreat(mods, class, name, amount))
end

local function Power(name, amount, kind)
	if name == "Life Tap" then return end
	local room = (UnitPowerMax or UnitManaMax)("player") - (UnitPower or UnitMana)("player")
	if amount > room then amount = room end
	if kind == "mana" then Pool(amount * 0.5)
	elseif kind == "rage" or kind == "energy" then Pool(amount * 5) end
end

-- Threat wipe: Vanish, Feign Death, your death, boss phases, "clear" from an officer.
function C:Reset()
	C.wiped = true -- Plugins\Threat.lua sends a zero first: it clears your number on every mob
	local k
	for k in pairs(own) do own[k] = nil end
	for k in pairs(pend) do pend[k] = nil end
	pool = 0
	fade = 0
end

function C:Scale(mult, add, mob)
	local k
	if mob then
		local v = self:Value(mob)
		own[mob] = (own[mob] or 0) + v * mult + add - v
		return
	end
	for k in pairs(own) do own[k] = own[k] * mult end
	pool = pool * mult
end

function C:Died(mob)
	own[mob] = nil
	seen[mob] = nil
	known[mob] = nil
end

------------------------------
--       Combat text        --
------------------------------

local HANDLER = {}
function HANDLER.white(mob, dmg) Attack("white", mob, dmg) end
function HANDLER.hit(spell, mob, dmg, school) Attack(En(spell), mob, dmg, false, C.School(school)) end
function HANDLER.crit(spell, mob, dmg, school) Attack(En(spell), mob, dmg, true, C.School(school)) end
function HANDLER.shield(dmg, school, mob) Attack("shield", mob, dmg, false, C.School(school)) end
function HANDLER.dot(mob, dmg, school, spell) Attack(En(spell), mob, dmg, false, C.School(school), true) end
function HANDLER.cast(spell, mob)
	-- 1.12 never prints a line for Sunder Armor; it is counted from the key press (C:Press)
	if Compat.isVanilla and En(spell) == "Sunder Armor" then return end
	Cast(En(spell), C.Key(mob))
end
function HANDLER.perform(spell) if En(spell) == "Vanish" then C:Reset() end end
function HANDLER.miss(spell) Retract(En(spell)) end
function HANDLER.healself(spell, amount) Did(false) Heal(En(spell), UnitName("player"), amount) end
function HANDLER.hotself(amount, spell) Heal(En(spell), UnitName("player"), amount) end
function HANDLER.heal(spell, target, amount) Did(false) Heal(En(spell), target, amount) end
function HANDLER.hot(target, amount, spell) Heal(En(spell), target, amount) end
function HANDLER.power(amount, kind, spell) Power(En(spell), amount, string.lower(kind)) end
function HANDLER.none() end
function HANDLER.buff(buff)
	buff = En(buff)
	local now = GetTime()
	if buff == "Fade" then
		if now - gearAt >= 10 then ReadGear(now) end
		fade = Flat("Fade")
	elseif buff == "Arcane Shroud" then shroudEnd = now + 20 modsAt = -100
	elseif buff == "The Eye of Diminution" then eyeEnd = now + 20 modsAt = -100
	elseif buff == "Not There" then noThreat = now + 8 end
end
function HANDLER.fades(buff)
	buff = En(buff)
	if buff == "Fade" then
		fade = 0
	elseif buff == "Arcane Shroud" then shroudEnd = 0 modsAt = -100
	elseif buff == "The Eye of Diminution" then eyeEnd = 0 modsAt = -100
	elseif buff == "Not There" then noThreat = 0 end
end
function HANDLER.enchant(spell)
	local _, _, n = string.find(spell, "^Rockbiter (%d)$")
	n = tonumber(n)
	rockbiter = ROCKBITER[n or 0] and n or 0
end
local function BossHit(mob, spell, missed)
	if spell == "Wrath of Ragnaros" then C:Event("wrathofragnaros") return end
	local b = not missed and BOSS_HIT[En(spell)]
	if not b then return end
	if b[mob] then b = b[mob] end
	C:Scale(b[1], b[2], C.Key(mob))
end
function HANDLER.bosshit(mob, spell) BossHit(mob, spell) end
function HANDLER.bossmiss(mob, spell) BossHit(mob, spell, true) end
function HANDLER.debuff(name) if MARKS[name] then C:Event("fourhorsemenmark") end end
function HANDLER.mobcast(mob, spell)
	if spell == "Gate of Shazzrah" then C:Event("shazzrahgate")
	elseif spell == "Twin Teleport" then C:Event("twinteleport") end
end
function HANDLER.mobbuff(mob, spell) if spell == "Blink" and mob == "Noth the Plaguebringer" then C:Event("nothblink") end end

-- event -> {handler, name of the game's text template}. First match wins.
local LINES = {
	COMBAT_SELF_HITS = {"white", "COMBATHITSELFOTHER", "white", "COMBATHITCRITSELFOTHER"},
	SPELL_DAMAGESHIELDS_ON_SELF = {"shield", "DAMAGESHIELDSELFOTHER"},
	SPELL_SELF_DAMAGE = {"hit", "SPELLLOGSCHOOLSELFOTHER", "crit", "SPELLLOGCRITSCHOOLSELFOTHER", "hit", "SPELLLOGSELFOTHER",
		"crit", "SPELLLOGCRITSELFOTHER", "cast", "SPELLPERFORMGOSELFTARGETTED", "cast", "SPELLCASTGOSELFTARGETTED",
		"miss", "SPELLMISSSELFOTHER", "miss", "SPELLDODGEDSELFOTHER", "miss", "SPELLPARRIEDSELFOTHER",
		"miss", "SPELLBLOCKEDSELFOTHER", "miss", "SPELLRESISTSELFOTHER", "miss", "SPELLIMMUNESELFOTHER",
		"miss", "SPELLEVADEDSELFOTHER", "miss", "SPELLDEFLECTEDSELFOTHER", "miss", "SPELLREFLECTSELFOTHER",
		"perform", "SIMPLEPERFORMSELFSELF", "perform", "SPELLCASTGOSELF"},
	SPELL_FAILED_LOCALPLAYER = {"miss", "SPELLFAILPERFORMSELF", "miss", "SPELLFAILCASTSELF"},
	SPELL_PERIODIC_CREATURE_DAMAGE = {"dot", "PERIODICAURADAMAGESELFOTHER"},
	SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS = {"hot", "PERIODICAURAHEALSELFOTHER"},
	SPELL_PERIODIC_PARTY_BUFFS = {"hot", "PERIODICAURAHEALSELFOTHER"},
	SPELL_PERIODIC_SELF_BUFFS = {"none", "PERIODICAURAHEALOTHERSELF", "hot", "PERIODICAURAHEALSELFOTHER",
		"hotself", "PERIODICAURAHEALSELFSELF", "none", "POWERGAINOTHERSELF", "power", "POWERGAINSELFSELF", "buff", "AURAADDEDSELFHELPFUL"},
	SPELL_SELF_BUFF = {"healself", "HEALEDCRITSELFSELF", "healself", "HEALEDSELFSELF", "heal", "HEALEDCRITSELFOTHER",
		"heal", "HEALEDSELFOTHER", "power", "POWERGAINSELFSELF", "perform", "SIMPLEPERFORMSELFSELF", "perform", "SPELLCASTGOSELF"},
	SPELL_AURA_GONE_SELF = {"fades", "AURAREMOVEDSELF"},
	SPELL_ITEM_ENCHANTMENTS = {"enchant", "ITEMENCHANTMENTADDSELFSELF"},
	SPELL_PERIODIC_SELF_DAMAGE = {"debuff", "AURAAPPLICATIONADDEDSELFHARMFUL", "debuff", "AURAADDEDSELFHARMFUL"},
	SPELL_CREATURE_VS_SELF_DAMAGE = {"bossmiss", "SPELLRESISTOTHERSELF", "bosshit", "SPELLLOGSCHOOLOTHERSELF",
		"bosshit", "SPELLLOGCRITSCHOOLOTHERSELF", "bosshit", "SPELLLOGABSORBOTHERSELF", "bosshit", "SPELLLOGOTHERSELF",
		"bosshit", "SPELLLOGCRITOTHERSELF", "bosshit", "SPELLBLOCKEDOTHERSELF"},
	SPELL_CREATURE_VS_CREATURE_DAMAGE = {"mobcast", "SPELLCASTGOOTHER"},
	SPELL_PERIODIC_CREATURE_BUFFS = {"hot", "PERIODICAURAHEALSELFOTHER", "mobbuff", "AURAADDEDOTHERHELPFUL"}, -- the heal: on your pet
}
C.events = LINES

local SCHOOLS = {"holy", "fire", "nature", "frost", "shadow", "arcane"}
local schoolKey = {}

-- "%s's %s hits you for %d." -> "^(.+)'s (.+) hits you for (%d+)%." plus the argument order ("%2$s" in other languages)
local function Pattern(fmt)
	local order, num = {}, {}
	local n = 0
	local p = string.gsub(fmt, "([%^%(%)%.%[%]%*%+%-%?])", "%%%1")
	p = string.gsub(p, "%%(%d?)%$?([sd])", function(i, kind)
		n = n + 1
		i = tonumber(i) or n
		order[n] = i
		num[n] = kind == "d"
		return kind == "d" and "(%d+)" or "(.+)"
	end)
	return {p = "^" .. p, order = order, num = num, n = n}
end

-- {event = {handler, name of the text template, ...}} -> {["CHAT_MSG_" .. event] = {pattern, ...}}
-- players: the owner of a spell is a player, so the first 's ends the name ("Bob's Night Dragon's Breath heals Bob for 400.")
function C.Parsers(lines, players)
	local templates = BigWigsK5CombatTranslator and BigWigsK5CombatTranslator.templates
	local out = {}
	local ev, list, i
	for ev, list in pairs(lines) do
		local t = {}
		for i = 1, table.getn(list), 2 do
			local fmt
			if templates then fmt = templates[list[i + 1]] else fmt = getglobal(list[i + 1]) end
			if fmt then
				local p = Pattern(fmt)
				p.kind = list[i]
				if players then p.p = string.gsub(p.p, "%(%.%+%)( ?'s )", "(.-)%1") end
				table.insert(t, p)
			end
		end
		out["CHAT_MSG_" .. ev] = t
	end
	return out
end

-- Other addons change the game's texts (AdvancedVanillaCombatLog writes "Bob 's Fireball"): true when they did
local texts
local function TextsChanged()
	local t = ""
	local ev, list, i
	for ev, list in pairs(LINES) do
		for i = 2, table.getn(list), 2 do t = t .. (getglobal(list[i]) or "") end
	end
	t = t .. (SPELLLOGSCHOOLOTHEROTHER or "") .. (HEALEDOTHEROTHER or "") .. (PERIODICAURAHEALOTHEROTHER or "")
	if t == texts then return false end
	texts = t
	return true
end

local parsers = {}
-- called at login and when a fight starts. Returns true when the patterns are new.
function C:Setup()
	if next(parsers) and not (Compat.isVanilla and TextsChanged()) then return false end
	if not texts then TextsChanged() end
	local i
	for i = 1, table.getn(SCHOOLS) do
		schoolKey[SCHOOLS[i]] = SCHOOLS[i]
		local loc = getglobal("SPELL_SCHOOL" .. i .. "_CAP")
		if loc then schoolKey[string.lower(loc)] = SCHOOLS[i] end
	end
	parsers = C.Parsers(LINES)
	return true
end
function C.School(name) return name and (schoolKey[string.lower(name)] or string.lower(name)) end

local got, arg4 = {}, {}
-- Finds the first pattern of the list that fits and calls its handler with the arguments of the text.
function C.Parse(list, handler, text)
	if not list or type(text) ~= "string" then return end
	local i, k
	for i = 1, table.getn(list) do
		local p = list[i]
		local hit
		hit, _, got[1], got[2], got[3], got[4], got[5] = string.find(text, p.p)
		if hit then
			arg4[1], arg4[2], arg4[3], arg4[4], arg4[5] = nil, nil, nil, nil, nil
			for k = 1, p.n do
				arg4[p.order[k]] = p.num[k] and tonumber(got[k]) or got[k]
			end
			handler[p.kind](arg4[1], arg4[2], arg4[3], arg4[4], arg4[5])
			return
		end
	end
end

function C:Text(ev, text) C.Parse(parsers[ev], HANDLER, text) end

-- speaker: arg2 of CHAT_MSG_MONSTER_YELL / _EMOTE, the boss' name on both clients
function C:Yell(text, speaker)
	if type(text) ~= "string" then return end
	local i
	for i = 1, table.getn(SPEECH) do
		local t = SPEECH[i]
		if string.find(text, t[1], 1, true) then
			if t.reset then
				self:Reset()
				if C.AllReset then C.AllReset() end
			end
			local name = t.master == true and speaker or t.master
			if type(name) == "string" and name ~= "" and C.AutoMaster then C.AutoMaster(name) end
			return true
		end
	end
end

------------------------------
--       Boss events        --
------------------------------

-- Some players are out of range of these, so they are sent to the group ("KLHTM", "event <id>"). An event
-- counts when you saw it yourself or when two others report it within a second (KTM_Bosses.lua reportevent).
local EVENTS = {shazzrahgate = 1, twinteleport = 1, wrathofragnaros = 1, nothblink = 1, fourhorsemenmark = 1, bossdeath = 1}
local lastEvent, reporter, reportAt = {}, {}, {}

function C:Event(id)
	if GetTime() < (lastEvent[id] or -10) + 5 then return end
	if C.Send then C.Send("event " .. id) end
	self:Reported(id, UnitName("player"))
end

function C:Reported(id, who)
	if not EVENTS[id] then return end
	local now = GetTime()
	if now < (lastEvent[id] or -10) + 5 then return end
	if who ~= UnitName("player") then
		if not reporter[id] or reporter[id] == who or now - reportAt[id] > 1 then
			reporter[id], reportAt[id] = who, now
			return
		end
	end
	lastEvent[id] = now
	reporter[id] = nil
	if id == "bossdeath" then
		-- the world boss master target died: it is cleared (KTM_Bosses.lua:433-434, KTM_MasterTarget.lua:41-50)
		if C.MasterDied then C.MasterDied() end
		return
	end
	if id == "fourhorsemenmark" then
		self:Scale(0.5, 0)
		if C.AllReset then C.AllReset(0.5) end
	else
		self:Reset()
		if C.AllReset then C.AllReset() end
		if id == "twinteleport" then twinsAt = now end
	end
end

-- Twin Emperors: after a teleport the nearest player gets some threat. The emperor that targets you shows it (KTM: 2000).
local function Twins(now)
	if now < twinsAt + 0.5 then return end
	if now > twinsAt + 5.5 then twinsAt = nil return end
	local i
	for i = 1, Compat:GetRaidCount() do
		local u = "raid" .. i .. "target"
		if UnitExists(u) and UnitClassification(u) == "worldboss" and UnitIsUnit(u .. "target", "player") then
			Single(C.UnitKey(u), 2000)
			twinsAt = nil
			return
		end
	end
end

------------------------------
--       Combat state       --
------------------------------

local saved
local loadedAt

-- what to keep through /reload: the server keeps your threat, so the count must not start over
function C:Export()
	if not combat then return nil end
	local t = {who = UnitName("player"), t = time(), pool = pool, fade = fade, own = {}}
	local k, v
	for k, v in pairs(own) do t.own[k] = v end
	return t
end

function C:Import(t)
	loadedAt = GetTime()
	saved = nil
	if type(t) == "table" and t.who == UnitName("player") and type(t.own) == "table" and time() - (t.t or 0) <= 60 then saved = t end
end

-- calls f(mob, threat) for every mob you hit
function C:Each(f)
	local mob
	for mob in pairs(own) do f(mob, self:Value(mob)) end
end

-- A group member still had your last number (game crash, no saved count).
function C:Adopt(mob, v)
	own[mob] = (own[mob] or 0) + v
end

function C:InCombat() return combat end

-- called four times per second and on entering or leaving combat
function C:Tick()
	local now = GetTime()
	local charmed = UnitIsCharmed("player")
	if charmed then charmedAt = now end
	local on = UnitAffectingCombat("player") and true or false
	local started
	if on and not combat then
		combat = true
		if C:Setup() and C.NewTexts then C.NewTexts() end
		if now - charmedAt > 2 then
			self:Reset()
			started = "new"
			if saved then
				local k, v
				for k, v in pairs(saved.own) do own[k] = v end
				pool, fade = saved.pool or 0, saved.fade or 0
				started = "kept"
			elseif loadedAt and now - loadedAt < 5 then
				started = "late"
			end
			local i
			for i = 1, table.getn(recent) do
				local r = recent[i]
				if now - r[1] <= 1 then
					if r[2] then own[r[2]] = (own[r[2]] or 0) + r[3] else pool = pool + r[3] end
				end
			end
		end
		saved = nil
		recent = {}
	elseif combat and not on and not charmed and now - charmedAt > 2 then
		combat = false
		self:Reset()
		local k
		for k in pairs(seen) do seen[k] = nil end
	end
	if not combat and table.getn(recent) > 0 and now - recent[table.getn(recent)][1] > 1 then recent = {} end
	if saved and not on and now - loadedAt > 5 then saved = nil end
	if not class then ReadGear(now) end
	if class == "HUNTER" then
		local f = Buff("Ability_Rogue_FeignDeath")
		if f and not feigning and now - feignResist > 1 then self:Reset() end
		feigning = f
	end
	if twinsAt then Twins(now) end
	return started
end

function C:FeignResisted() feignResist = GetTime() end

------------------------------
--       Sunder (1.12)      --
------------------------------

-- 1.12 prints nothing when Sunder Armor lands. Like KTM, it counts when you press it off cooldown on an enemy,
-- and is taken back when the game says it failed, missed or was dodged, parried or blocked.
function C:Press()
	if not UnitCanAttack("player", "target") then return end
	Cast("Sunder Armor", C.UnitKey("target"))
end

local hooked
function C:HookSunder()
	if hooked or not Compat.isVanilla then return end
	local _, c = UnitClass("player")
	if c ~= "WARRIOR" then return end
	hooked = true
	local name = BS:HasTranslation("Sunder Armor") and BS["Sunder Armor"] or "Sunder Armor"
	local useAction, castByName = UseAction, CastSpellByName
	UseAction = function(slot, a, b)
		if C.active and slot and not GetActionText(slot) and GetActionTexture(slot) == "Interface\\Icons\\Ability_Warrior_Sunder"
			and GetActionCooldown(slot) == 0 then C:Press() end
		return useAction(slot, a, b)
	end
	local index
	CastSpellByName = function(spell, a)
		if C.active and type(spell) == "string" and string.find(spell, name, 1, true) == 1 then
			if not index or GetSpellName(index, "spell") ~= name then
				index = nil
				local i = 1
				while GetSpellName(i, "spell") do
					if GetSpellName(i, "spell") == name then index = i break end
					i = i + 1
				end
			end
			if index and GetSpellCooldown(index, "spell") == 0 then C:Press() end
		end
		return castByName(spell, a)
	end
end
