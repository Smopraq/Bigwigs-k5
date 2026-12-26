assert(BigWigs, "BigWigs not found!")

------------------------------
--      Are you local?      --
------------------------------

local throt, times = {}, {}
local playerName = nil

-- Syncs that stand for a real boss cast (module:CastSync). The cast governs the bar:
--   your own client saw the cast: the bar restarts from it; no sync that came earlier can block that.
--   it did not: the syncs of two or more players within GROUP seconds govern. One sync alone, or syncs that
--   come sooner than the shortest real gap between two casts, never move the bar.
local GROUP = 2
local castGap = {}   -- [sync] = shortest real gap between two casts, from the combat logs
local spread = {}    -- [sync] = true: sent some time after the cast; enough senders make the rest stay quiet
local ownCast = {}   -- [sync] = when your own client last saw the cast
local governed = {}  -- [sync] = when a cast last moved the bar
local group = {}     -- [sync] = {t = first arrival, who = {[sender] = true}, n = number of senders}

local coreSyncs = {
	["BossEngaged"] = 5,
}

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsComm = BigWigs:NewModule("Comm")

------------------------------
--      Initialization      --
------------------------------

function BigWigsComm:OnRegister()
	playerName = UnitName("player")

	for k, v in pairs(coreSyncs) do
		self:BigWigs_ThrottleSync(k, v)
	end
end

function BigWigsComm:OnEnable()
	self:RegisterEvent("CHAT_MSG_ADDON")
	self:RegisterEvent("BigWigs_SendSync")
	self:RegisterEvent("BigWigs_ThrottleSync")
	self:RegisterEvent("BigWigs_CastSync")
end


------------------------------
--      Event Handlers      --
------------------------------

function BigWigsComm:CHAT_MSG_ADDON(prefix, message, type, sender)
	if prefix ~= "BigWigs" or type ~= "RAID" then return end

	local _, _, sync, rest = string.find(message, "(%S+)%s*(.*)$")
	if not sync then return end

	if castGap[sync] then
		self:OthersCast(sync, rest, sender)
		return
	end

	if throt[sync] == nil then throt[sync] = 1 end
	if throt[sync] == 0 or not times[sync] or (times[sync] + throt[sync]) <= GetTime() then
		self:TriggerEvent("BigWigs_RecvSync", sync, rest, sender)
		times[sync] = GetTime()
	end
end


function BigWigsComm:BigWigs_SendSync(msg)
	local _, _, sync, rest = string.find(msg, "(%S+)%s*(.*)$")

	if not sync then return end

	if castGap[sync] then
		self:OwnCast(sync, rest, msg)
		return
	end

	if throt[sync] == nil then throt[sync] = 1 end
	if throt[sync] == 0 or not times[sync] or (times[sync] + throt[sync]) <= GetTime() then
		BigWigsK5Compat:SendAddonMessage("BigWigs", msg, "RAID")
		self:CHAT_MSG_ADDON("BigWigs", msg, "RAID", playerName)
	end
end


-- Your own client saw the cast. Only its own earlier line counts as the same cast (the throttle).
function BigWigsComm:OwnCast(sync, rest, msg)
	local now = GetTime()
	if ownCast[sync] and now - ownCast[sync] < (throt[sync] or 1) then return end
	ownCast[sync] = now

	local byGroup = governed[sync]
	if spread[sync] and byGroup and now - byGroup < castGap[sync] then return end
	BigWigsK5Compat:SendAddonMessage("BigWigs", msg, "RAID")

	-- the group's syncs for this same cast were a moment faster: the bar already runs from it
	if byGroup and now - byGroup < GROUP then return end
	governed[sync] = now
	self:TriggerEvent("BigWigs_RecvSync", sync, rest, playerName)
end

-- Another player's client saw the cast.
function BigWigsComm:OthersCast(sync, rest, sender)
	if not sender then return end
	sender = string.gsub(sender, "%-.*", "") -- 1.14.2 adds the realm
	if sender == (playerName or UnitName("player")) then return end

	local now = GetTime()
	local gap = castGap[sync]
	if governed[sync] and now - governed[sync] < gap then return end

	local g = group[sync]
	if not g or now - g.t > GROUP then
		g = {t = now, who = {}, n = 0}
		group[sync] = g
	end
	if g.who[sender] then return end
	g.who[sender] = true
	g.n = g.n + 1
	if g.n < 2 then return end

	group[sync] = nil
	governed[sync] = now
	self:TriggerEvent("BigWigs_RecvSync", sync, rest, sender)
end

function BigWigsComm:BigWigs_CastSync(sync, gap, isSpread)
	castGap[sync] = gap
	spread[sync] = isSpread
	ownCast[sync], governed[sync], group[sync] = nil, nil, nil
end

-- a new fight: casts of the attempt before it count for nothing
function BigWigsComm:ResetCasts()
	for sync in pairs(castGap) do
		ownCast[sync], governed[sync], group[sync] = nil, nil, nil
	end
end

function BigWigsComm:BigWigs_ThrottleSync(msg, time)
	assert(msg, "No message passed")
	throt[msg] = time
end

function BigWigsComm:GetThrottleTable() return throt end
function BigWigsComm:GetTimesTable() return times end

