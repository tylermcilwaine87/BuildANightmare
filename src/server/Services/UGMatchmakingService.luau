--[[
	UGMatchmakingService  (ModuleScript)
	Location: ServerScriptService/Server/Services/UGMatchmakingService

	NIGHTMARE UNDERGROUND ACROSS SERVERS (Config.Underground.Cross).

	THE SHARED QUEUE. A fighter who has searched their own server (UndergroundService's queues)
	for LocalGrace seconds is also posted to a MemoryStore sorted map, one per mode
	("UG_Q_Casual", "UG_Q_Ranked"): a TICKET keyed by user id, sorted by when they started
	searching { U user, J server (JobId), S since (unix), R rating, P placements, K their card,
	C claimed by (a match id) }. Their server refreshes it every TicketRefresh seconds; a ticket
	nobody refreshes is gone after TicketTTL. One ticket per player: duplicates can't exist.

	MAKING A PAIR. Every SearchEvery seconds a server reads the oldest tickets of each mode it
	has fighters in. Only the side with the OLDER ticket starts a pair (so two servers never
	try to pair the same two fighters from both ends); ranked pairs need the rating window
	(UGRankedService:CanPairRatings). It CLAIMS its own ticket, then the other one, each in one
	atomic UpdateAsync (a ticket somebody else claimed first is left alone; a half-made claim is
	undone). Then it reserves an ARENA SERVER (TeleportService:ReserveServer, the same place),
	writes the MATCH RECORD ("UG_M", key = match id: both fighters, their servers and cards,
	who has accepted, State Found / Go / Closed, the access code) and tells the other server
	(MessagingService "UGMatchmaking": Found). A lost message is caught anyway: a server
	refreshing a ticket that somebody claimed reads the record itself.

	MATCH FOUND across servers is UndergroundService's MATCH FOUND with one fighter here: ACCEPT,
	DECLINE, walking away and the ready clock all go through the record (one atomic UpdateAsync
	each, so the two servers can never disagree: the update that completes the pair turns it to
	Go, the first refusal or the clock turns it to Closed). Each server applies what the record
	says and tells the other (Update). Go: each server teleports its own fighter to the arena
	server (TeleportAsync with the access code; TeleportData { UG = { Id, Home } }), retried
	TeleportRetries times. A fighter who can't get there is searching again; the other one is
	sent home by the arena when they don't arrive.

	THE ARENA SERVER (a reserved server: PrivateServerId set, no owner). A fighter arriving is
	checked against the record (it must say Go, with them in it); when both are here, loaded and
	standing, DuelService:StartMatch runs the fight as usual (ranked or casual; UGCross = the
	match id). Nobody else can be here: anyone without a fight to have is sent home. If the
	other fighter hasn't arrived after ArrivalTimeout: no result, back to the hub. A fight still
	going after MaxFight is called off (DuelService:CallOff, a draw). After the fight: REMATCH
	(both asking) fights again here; otherwise everyone goes back to the hub (their own server if
	it still has room, any hub server if not), searching again if they chose QUEUE AGAIN
	(TeleportData UGBack). If the arena server shuts down, everyone in it is sent home first.

	FRIENDS IN OTHER SERVERS: the private duel station's friends list (client GetFriendsOnline)
	-> Invite: checked server-side (they must really be friends), broadcast (Invite); their
	server shows the usual challenge popup (RequestId "X:<id>"; DuelService:Respond routes it
	to AnswerInvite); yes (InviteYes) -> the challenger's server checks they're still free,
	reserves the arena, writes the record (State Go, Kind "Private": never ranked) and both
	are teleported (InviteGo), or it can't (InviteFail).

	PLAYERS IN OTHER SERVERS: every server writes how many are searching here ("UG_Counts",
	key = JobId, gone after CountsTTL); Counts() is everyone else's total, for the queue
	screen; nil when it isn't known.

	STUDIO can't reserve servers or teleport. DevLoopback(true) (Studio only) sends every pair in
	this server through the shared queue as if the two fighters were in different servers,
	and plays the arena part out right here: the whole path is real except the teleport itself.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local UG = Config.Underground
local X = UG.Cross

local UGMatchmakingService = {}

local IS_STUDIO = RunService:IsStudio()
local TOPIC = "UGMatchmaking"
-- (this server, as the shared queue knows it: Studio has no JobId)
local SERVER_ID = game.JobId ~= "" and game.JobId or ("studio-" .. HttpService:GenerateGUID(false))

local services
local loopback = false -- (Studio test: see the header)
local storeRest = {} -- [what] = os.clock(): background MemoryStore work of that kind rests until then after an error
local matchServer = false

local tickets = {} -- [player] = { Kind, Since (unix), Written (os.clock), Match (id once claimed) }
local found = {} -- [match id] = { [userId] = { Player, Other, OtherJob, Kind, Entry, Record } }
local handling = {} -- [match id] = true while a Found is being looked at
local travelling = {} -- [player] = { Id, Until (os.clock) }
local pendingTeleport = {} -- [player] = { Tries, Make, GiveUp }
local homes = {} -- (arena server) [player] = the hub server they came from
local arrivals = {} -- (arena server) [match id] = { Record, Here = { [userId] = player }, Deadline, Started, StartedAt }
local sentInvites = {} -- [invite id] = { Sent, From, To, Expires }: challenges from here
local receivedInvites = {} -- [invite id] = { Received, Target, From, FromName, FromJob, Expires }: challenges to here
local lastInvite = {} -- [player] = os.clock()
local otherCounts = nil -- { Casual, Ranked } searching in other servers (nil: unknown)

local function unixNow(): number
	return DateTime.now().UnixTimestampMillis / 1000
end

local function tell(player: Player, text: string)
	if player.Parent then
		services.DuelService.DuelEvent:FireClient(player, "RequestResult", { Text = text })
	end
end

------------------------------------------------------------------------------------------
-- MemoryStore and messages
------------------------------------------------------------------------------------------
local mapCache = {}
local function sortedMap(name: string)
	local map = mapCache[name]
	if not map then
		map = MemoryStoreService:GetSortedMap("UG_" .. name)
		mapCache[name] = map
	end
	return map
end

-- fn in a pcall. background: the queue's routine work (tickets, scans, counts), which rests a
-- little after an error instead of hammering a store that's struggling. The match record's
-- reads and writes never rest: a fighter is waiting on them.
local function store(what: string, background: boolean, fn)
	if background and os.clock() < (storeRest[what] or 0) then
		return false, "resting"
	end
	local ok, a = pcall(fn)
	if not ok then
		warn(("[UGMatchmaking] %s: %s"):format(what, tostring(a)))
		if background then
			storeRest[what] = os.clock() + 10
		end
		return false, a
	end
	return true, a
end

local function readRecord(id: string)
	for attempt = 1, 3 do
		local ok, record = store("read match", false, function()
			return sortedMap("M"):GetAsync(id)
		end)
		if ok then
			return type(record) == "table" and record or nil
		end
		task.wait(attempt * 0.5)
	end
	return nil
end

local function writeRecord(record): boolean
	local ok = store("write match", false, function()
		sortedMap("M"):SetAsync(record.Id, record, X.MatchTTL)
	end)
	return ok
end

-- One atomic change to the record. action: "Accept" / "Declined" / "Left" / "Timeout".
-- Returns the record as it now stands (nil: it couldn't be reached, or it's gone).
local function updateRecord(id: string, userId: number?, action: string)
	local result = nil
	local ok = store("update match", false, function()
		sortedMap("M"):UpdateAsync(id, function(old)
			result = type(old) == "table" and old or nil
			if not result or old.State ~= "Found" then
				return nil -- (already settled: leave it)
			end
			if action == "Accept" then
				old.Accepted = type(old.Accepted) == "table" and old.Accepted or {}
				old.Accepted[tostring(userId)] = true
				local all = true
				for _, u in old.Users do
					if not old.Accepted[tostring(u)] then
						all = false
					end
				end
				if all then
					old.State = "Go"
				end
			elseif action == "Timeout" then
				if unixNow() < (old.EndsAt or 0) - 1 then
					return nil -- (too early by the shared clock: the other server's clock will settle it)
				end
				old.State = "Closed"
				old.Why = "Timeout"
			else
				old.State = "Closed"
				old.Why = action
				old.By = userId
			end
			result = old
			return old
		end, X.MatchTTL)
	end)
	return ok and result or nil
end

-- (a server's own messages: no need to go round the world; Studio loopback: everything is here)
function UGMatchmakingService:Send(message)
	message.Src = SERVER_ID
	if message.J == SERVER_ID or loopback then
		task.spawn(self.OnMessage, self, message)
		return true
	end
	local ok, err = pcall(MessagingService.PublishAsync, MessagingService, TOPIC, message)
	if not ok then
		warn("[UGMatchmaking] message: " .. tostring(err))
	end
	return ok
end

------------------------------------------------------------------------------------------
-- Cards (the queue screen's fighter: Color3s travel as hex)
------------------------------------------------------------------------------------------
local function packCard(card)
	if type(card) ~= "table" then
		return nil
	end
	local packed = table.clone(card)
	packed.DivisionColor = typeof(card.DivisionColor) == "Color3" and card.DivisionColor:ToHex() or nil
	packed.TitleColor = typeof(card.TitleColor) == "Color3" and card.TitleColor:ToHex() or nil
	return packed
end

local function unpackCard(packed)
	if type(packed) ~= "table" then
		return nil
	end
	local card = table.clone(packed)
	local okD, division = pcall(Color3.fromHex, packed.DivisionColor or "")
	local okT, title = pcall(Color3.fromHex, packed.TitleColor or "")
	card.DivisionColor = (type(packed.DivisionColor) == "string" and okD) and division or nil
	card.TitleColor = (type(packed.TitleColor) == "string" and okT) and title or nil
	return card
end

------------------------------------------------------------------------------------------
-- Tickets
------------------------------------------------------------------------------------------
local function ticketValue(player: Player, t)
	local record = services.UGRankedService:Record(player)
	return {
		U = player.UserId,
		J = SERVER_ID,
		S = t.Since,
		R = record and record.Rating or 1000,
		P = record and record.Placements or 0,
		K = packCard(services.UndergroundService:QueueCard(player)),
	}
end

-- Write or refresh `player`'s ticket. Returns ok, and the match id if somebody has claimed it.
local function writeTicket(player: Player, t): (boolean, string?)
	local value = ticketValue(player, t)
	local claimedBy = nil
	local ok = store("ticket", true, function()
		sortedMap("Q_" .. t.Kind):UpdateAsync(tostring(player.UserId), function(old)
			claimedBy = nil
			if type(old) == "table" and old.C then
				claimedBy = old.C -- (taken: leave it as it is)
				return nil
			end
			return value, t.Since -- (sorted by when they started searching: the oldest first)
		end, X.TicketTTL)
	end)
	if ok then
		t.Written = os.clock()
	end
	return ok, claimedBy
end

local function removeTicket(player: Player, t)
	if tickets[player] == t then
		tickets[player] = nil
	end
	if t.Written then
		task.spawn(store, "remove ticket", false, function()
			sortedMap("Q_" .. t.Kind):RemoveAsync(tostring(player.UserId))
		end)
	end
end

-- Claim a ticket for match `id`: only if it's still there, still in server `job`, unclaimed.
local function claim(kind: string, userId: number, job: string, id: string): boolean
	local won = false
	local ok = store("claim", false, function()
		sortedMap("Q_" .. kind):UpdateAsync(tostring(userId), function(old)
			won = false
			if type(old) ~= "table" or old.C or old.J ~= job then
				return nil
			end
			old.C = id
			won = true
			return old, old.S
		end, X.ClaimTTL)
	end)
	return ok and won
end

local function unclaim(kind: string, userId: number, id: string)
	store("unclaim", false, function()
		sortedMap("Q_" .. kind):UpdateAsync(tostring(userId), function(old)
			if type(old) ~= "table" or old.C ~= id then
				return nil
			end
			old.C = nil
			return old, old.S
		end, X.TicketTTL)
	end)
end

------------------------------------------------------------------------------------------
-- The queue, across servers (hub servers)
------------------------------------------------------------------------------------------
-- Tickets follow this server's queues: posted once a fighter has searched LocalGrace seconds
-- here, refreshed, taken down when they stop searching.
function UGMatchmakingService:Reconcile()
	local here = {}
	local grace = loopback and 0 or X.LocalGrace
	for _, q in services.UndergroundService:QueueSnapshot() do
		local player = q.Player
		here[player] = true
		local t = tickets[player]
		if t and t.Kind ~= q.Kind and not t.Match then
			removeTicket(player, t) -- (switched modes)
			t = nil
		end
		if not t then
			t = { Kind = q.Kind, Since = unixNow() - q.Waited }
			tickets[player] = t
		end
		if not t.Match and q.Waited >= grace and os.clock() - (t.Written or -math.huge) >= X.TicketRefresh then
			local _, claimedBy = writeTicket(player, t)
			if claimedBy and not found[claimedBy] and not handling[claimedBy] then
				task.spawn(self.Claimed, self, player, t, claimedBy)
			end
		end
	end
	for player, t in tickets do
		if not here[player] and not t.Match then
			removeTicket(player, t)
		end
	end
end

-- `player`'s ticket says somebody claimed it for match `id`, and no message said so: the
-- message got lost (look at the record), or that match is long gone (free the ticket).
function UGMatchmakingService:Claimed(player: Player, t, id: string)
	local record = readRecord(id)
	if record and record.State == "Found" and record.Users[2] == player.UserId then
		self:HandleFound(id)
		return
	end
	if tickets[player] == t and not t.Match then
		store("free ticket", false, function()
			sortedMap("Q_" .. t.Kind):RemoveAsync(tostring(player.UserId))
		end)
		t.Written = nil -- (posted again next time round)
	end
end

local function older(sinceA: number, userA: number, sinceB: number, userB: number): boolean
	return sinceA < sinceB or (sinceA == sinceB and userA < userB)
end

function UGMatchmakingService:Fits(kind: string, player: Player, t, v): boolean
	if kind ~= "Ranked" then
		return true
	end
	local record = services.UGRankedService:Record(player)
	if not record then
		return false
	end
	local now = unixNow()
	return services.UGRankedService:CanPairRatings(record.Rating, record.Placements, tonumber(v.R) or 1000, tonumber(v.P) or 0, now - t.Since, now - (tonumber(v.S) or now))
end

function UGMatchmakingService:Search()
	local mine = {}
	for player, t in tickets do
		if t.Written and not t.Match and player.Parent then
			mine[t.Kind] = mine[t.Kind] or {}
			table.insert(mine[t.Kind], player)
		end
	end
	for kind, list in mine do
		local ok, items = store("scan", true, function()
			return sortedMap("Q_" .. kind):GetRangeAsync(Enum.SortDirection.Ascending, X.ScanCount)
		end)
		if ok and type(items) == "table" then
			table.sort(list, function(a, b)
				return (tickets[a] and tickets[a].Since or math.huge) < (tickets[b] and tickets[b].Since or math.huge)
			end)
			local taken = {}
			for _, player in list do
				local t = tickets[player]
				if t and not t.Match and player.Parent then
					for _, item in items do
						local v = item.value
						if type(v) == "table" and type(v.U) == "number" and type(v.J) == "string" and not v.C and not taken[v.U]
							and v.U ~= player.UserId and (v.J ~= SERVER_ID or loopback)
							and older(t.Since, player.UserId, tonumber(v.S) or math.huge, v.U)
							and self:Fits(kind, player, t, v) then
							taken[v.U] = true
							if self:TryMatch(player, t, kind, v) then
								break
							end
						end
					end
				end
			end
		end
	end
end

-- `player` (this server, the older ticket) and ticket `v` (another server): claim both, set
-- the arena up, MATCH FOUND.
function UGMatchmakingService:TryMatch(player: Player, t, kind: string, v): boolean
	local id = HttpService:GenerateGUID(false)
	if not claim(kind, player.UserId, SERVER_ID, id) then
		return false
	end
	if not claim(kind, v.U, v.J, id) then
		unclaim(kind, player.UserId, id)
		return false
	end
	t.Match = id
	local US = services.UndergroundService
	local function undo()
		unclaim(kind, v.U, id)
		unclaim(kind, player.UserId, id)
		t.Match = nil
	end
	local queuedKind, joined = US:TakeForCross(player)
	if queuedKind ~= kind then
		undo()
		if queuedKind then
			US:Requeue(player, queuedKind, joined) -- (switched modes meanwhile: as they were)
		end
		return false
	end
	local code = self:ReserveArena()
	if not code then
		undo()
		US:Requeue(player, kind, joined)
		return false
	end
	local record = {
		Id = id,
		Kind = kind,
		State = "Found",
		Users = { player.UserId, v.U },
		Jobs = { SERVER_ID, v.J },
		Cards = { [tostring(player.UserId)] = packCard(US:QueueCard(player)), [tostring(v.U)] = v.K },
		Accepted = { [tostring(player.UserId)] = false },
		EndsAt = unixNow() + UG.Ready.Time + X.ReadySlack,
		Code = code,
		Made = unixNow(),
	}
	if not writeRecord(record) then
		undo()
		US:Requeue(player, kind, joined)
		return false
	end
	self:Send({ T = "Found", Id = id, J = v.J })
	self:ShowFound(player, record, joined)
	return true
end

-- A reserved server for one fight (Studio can't: a stand-in, the arena plays out here).
function UGMatchmakingService:ReserveArena(): string?
	if IS_STUDIO then
		return "studio"
	end
	local ok, code = pcall(TeleportService.ReserveServer, TeleportService, game.PlaceId)
	if not ok then
		warn("[UGMatchmaking] ReserveServer: " .. tostring(code))
		return nil
	end
	return code
end

-- (the other server) A match made for our fighter, Users[2].
function UGMatchmakingService:HandleFound(id: string)
	if handling[id] then
		return
	end
	handling[id] = true
	local record = readRecord(id)
	local player = record and Players:GetPlayerByUserId(record.Users[2])
	if not record or record.State ~= "Found" or not player or record.Jobs[2] ~= SERVER_ID or (found[id] and found[id][player.UserId]) then
		handling[id] = nil
		return
	end
	local US = services.UndergroundService
	local kind, joined = US:TakeForCross(player)
	if kind ~= record.Kind then
		if kind then
			US:Requeue(player, kind, joined)
		end
		-- (not searching that any more: it's off, and the other fighter goes back to the front)
		updateRecord(id, player.UserId, "Left")
		self:Send({ T = "Update", Id = id, J = record.Jobs[1] })
		handling[id] = nil
		return
	end
	local t = tickets[player]
	if t then
		t.Match = id
	end
	self:ShowFound(player, record, joined)
	handling[id] = nil
end

-- MATCH FOUND for `player` here; the other fighter is in another server.
function UGMatchmakingService:ShowFound(player: Player, record, joined: number?)
	local mine = record.Users[1] == player.UserId and 1 or 2
	local other = 3 - mine
	local f = { Player = player, Other = record.Users[other], OtherJob = record.Jobs[other], Kind = record.Kind, Record = record }
	found[record.Id] = found[record.Id] or {}
	found[record.Id][player.UserId] = f
	f.Entry = services.UndergroundService:Propose(player, nil, record.Kind, {
		Id = record.Id,
		Them = unpackCard(record.Cards and record.Cards[tostring(record.Users[other])]),
		EndsAt = Workspace:GetServerTimeNow() + ((record.EndsAt or unixNow()) - unixNow()),
		Joined = { [player] = joined },
		Decide = function(entry, who, action)
			self:Decide(record.Id, f, who, action)
		end,
		Start = function()
			return self:SendToArena(player, f.Record)
		end,
		OnClosed = function()
			local t = tickets[player]
			if t and t.Match == record.Id then
				removeTicket(player, t) -- (searching again: a fresh ticket)
			end
			if found[record.Id] then
				found[record.Id][player.UserId] = nil
				if next(found[record.Id]) == nil then
					found[record.Id] = nil
				end
			end
		end,
	})
end

-- ACCEPT / DECLINE / walking away / the clock, for a fighter here, through the record.
function UGMatchmakingService:Decide(id: string, f, who: Player?, action: string)
	local record = updateRecord(id, (who or f.Player).UserId, action)
	if not record then
		-- (the record can't be reached: nobody can be sure of the other side, so it's off,
		-- and nobody is to blame for it)
		if f.Entry and not f.Entry.Closed then
			services.UndergroundService:CloseFound(f.Entry, "Error", nil, "The match couldn't be confirmed. Back in the queue, at the front.")
		end
		self:Send({ T = "Update", Id = id, J = f.OtherJob })
		return
	end
	if action == "Timeout" and record.State == "Found" then
		-- (our clock ran a hair ahead of the shared one: again in a moment. If it still won't
		-- settle, the other server is gone: off, nobody to blame)
		f.TimeoutTries = (f.TimeoutTries or 0) + 1
		if f.TimeoutTries <= 3 then
			task.delay(1.5, function()
				if f.Entry and not f.Entry.Closed then
					self:Decide(id, f, nil, "Timeout")
				end
			end)
		elseif f.Entry and not f.Entry.Closed then
			services.UndergroundService:CloseFound(f.Entry, "Error", nil, "The other server stopped answering. Back in the queue, at the front.")
		end
		return
	end
	self:Apply(id, record)
	self:Send({ T = "Update", Id = id, J = f.OtherJob })
end

-- What the record says, applied to the fighters here.
function UGMatchmakingService:Apply(id: string, record)
	local here = found[id]
	if not here then
		return
	end
	local US = services.UndergroundService
	for _, f in table.clone(here) do
		local entry = f.Entry
		if entry and not entry.Closed then
			f.Record = record
			local accepted = type(record.Accepted) == "table" and record.Accepted[tostring(f.Other)] == true
			if entry.Remote and entry.Remote.Accepted ~= accepted then
				entry.Remote.Accepted = accepted
				US:FoundLamps(entry)
			end
			if record.State == "Go" then
				US:CloseFound(entry, "Go")
			elseif record.State == "Closed" then
				local by = record.By == f.Player.UserId and f.Player or nil
				US:CloseFound(entry, record.Why or "Declined", by)
			end
		end
	end
end

-- Off to the arena server.
function UGMatchmakingService:SendToArena(player: Player, record)
	if not record or not record.Code then
		return { Ok = false, Error = "The arena couldn't be reached." }
	end
	travelling[player] = { Id = record.Id, Until = os.clock() + 30 }
	local data = { UG = { Id = record.Id, Home = SERVER_ID } }
	if IS_STUDIO then
		-- (Studio can't teleport: the arena part plays out right here)
		print(("[UGMatchmaking] (Studio) %s would travel to the arena server for %s"):format(player.Name, record.Id))
		task.delay(1.5, function()
			travelling[player] = nil
			if player.Parent then
				self:Arrive(player, data.UG)
			end
		end)
		return { Ok = true }
	end
	self:Teleport(player, function()
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = record.Code
		options:SetTeleportData(data)
		return options
	end, function()
		travelling[player] = nil
		tell(player, "Couldn't reach the arena server.")
		if record.Kind == "Casual" or record.Kind == "Ranked" then
			services.UndergroundService:Join(player, record.Kind)
		end
	end)
	return { Ok = true }
end

------------------------------------------------------------------------------------------
-- Teleports, retried
------------------------------------------------------------------------------------------
function UGMatchmakingService:Teleport(player: Player, make, giveUp)
	local job = { Tries = 0, Make = make, GiveUp = giveUp }
	pendingTeleport[player] = job
	self:TryTeleport(player, job)
end

function UGMatchmakingService:TryTeleport(player: Player, job)
	job.Tries += 1
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, job.Make(job.Tries))
	end)
	if not ok then
		self:TeleportFailed(player, tostring(err))
	end
end

function UGMatchmakingService:TeleportFailed(player: Player, why: string?)
	local job = pendingTeleport[player]
	if not job then
		return
	end
	warn(("[UGMatchmaking] teleport %s (try %d): %s"):format(player.Name, job.Tries, tostring(why)))
	if job.Tries < X.TeleportRetries and player.Parent then
		task.delay(job.Tries * 1.5, function()
			if pendingTeleport[player] == job and player.Parent then
				self:TryTeleport(player, job)
			end
		end)
	else
		pendingTeleport[player] = nil
		if job.GiveUp and player.Parent then
			job.GiveUp(why)
		end
	end
end

------------------------------------------------------------------------------------------
-- The arena server
------------------------------------------------------------------------------------------
local function notifyArrive(player: Player, data)
	if player.Parent then
		services.DuelService.DuelEvent:FireClient(player, "UGArrive", data)
	end
end

function UGMatchmakingService:Arrive(player: Player, ug)
	if type(ug) ~= "table" or type(ug.Id) ~= "string" then
		self:SendHome(player, nil, "There's no fight for you in this arena.")
		return
	end
	homes[player] = type(ug.Home) == "string" and ug.Home or nil
	local a = arrivals[ug.Id]
	if not a then
		local record = readRecord(ug.Id)
		if not record or record.State ~= "Go" then
			self:SendHome(player, nil, "That fight isn't on any more.")
			return
		end
		a = arrivals[ug.Id] -- (the other fighter may have set it up while we read)
		if not a then
			a = { Record = record, Here = {}, Deadline = os.clock() + X.ArrivalTimeout }
			arrivals[ug.Id] = a
		end
	end
	if not table.find(a.Record.Users, player.UserId) then
		self:SendHome(player, nil, "There's no fight for you in this arena.")
		return
	end
	a.Here[player.UserId] = player
	local otherId = a.Record.Users[1] == player.UserId and a.Record.Users[2] or a.Record.Users[1]
	local them = a.Record.Cards and a.Record.Cards[tostring(otherId)]
	notifyArrive(player, {
		Waiting = true,
		Opponent = type(them) == "table" and them.Name or "your opponent",
		Kind = a.Record.Kind,
		Deadline = Workspace:GetServerTimeNow() + math.max(0, a.Deadline - os.clock()),
	})
	self:TryStart(a)
end

-- Both here, loaded and standing: the fight.
function UGMatchmakingService:TryStart(a)
	if a.Started then
		return
	end
	local fighters = {}
	for _, userId in a.Record.Users do
		local player = a.Here[userId]
		if not player or not player.Parent or not services.PlayerDataService:Get(player) or services.DuelService:IsBusy(player) then
			return
		end
		table.insert(fighters, player)
	end
	a.Started = true
	local result = services.DuelService:StartMatch(fighters[1], fighters[2], UG.BestOf, {
		Mode = "Underground",
		UGRanked = a.Record.Kind == "Ranked",
		UGCross = a.Record.Id,
	})
	if not result.Ok then
		a.Started = false -- (try again next tick, until the deadline)
		return
	end
	a.StartedAt = os.clock()
	for _, player in fighters do
		notifyArrive(player, { Done = true })
	end
end

function UGMatchmakingService:ArenaTick()
	for id, a in arrivals do
		if not a.Started then
			self:TryStart(a)
			if not a.Started and os.clock() > a.Deadline then
				arrivals[id] = nil
				local kind = a.Record.Kind
				for _, player in a.Here do
					if player.Parent then
						notifyArrive(player, { Done = true })
						self:SendHome(player, (kind == "Casual" or kind == "Ranked") and kind or nil, "Your opponent didn't make it to the arena. No result: back to the hub.")
					end
				end
			end
		elseif a.StartedAt and os.clock() - a.StartedAt > X.MaxFight then
			-- (a stuck fight)
			local someone = a.Here[a.Record.Users[1]] or a.Here[a.Record.Users[2]]
			local match = someone and services.DuelService:GetMatch(someone)
			if match and match.UGCross == id then
				services.DuelService:CallOff(match)
			end
			a.StartedAt = nil
		end
	end
	-- anyone here with no fight to have goes home
	if matchServer then
		for _, player in Players:GetPlayers() do
			local busy = services.DuelService:GetMatch(player) ~= nil
			local expected = false
			for _, a in arrivals do
				if a.Here[player.UserId] then
					expected = true
				end
			end
			if not busy and not expected and not pendingTeleport[player] and player:GetAttribute("UGArrivedAt") and os.clock() - player:GetAttribute("UGArrivedAt") > 20 then
				self:SendHome(player, nil, nil)
			end
		end
	end
end

-- After the fight (DuelService:Cleanup -> UndergroundService:AfterCleanup).
function UGMatchmakingService:AfterMatch(match)
	local wants = match.UGAfter or {}
	local a, b = match.Players[1], match.Players[2]
	task.defer(function()
		if a and b and a.Parent and b.Parent and wants[a] == "Rematch" and wants[b] == "Rematch" then
			-- (a rematch here is casual: the ladder only comes from the ranked queue)
			local result = services.DuelService:StartMatch(a, b, UG.BestOf, { Mode = "Underground", UGCross = match.UGCross })
			if result.Ok then
				local arrival = arrivals[match.UGCross]
				if arrival then
					arrival.StartedAt = os.clock()
				end
				return
			end
		end
		arrivals[match.UGCross] = nil
		local kind = match.UGRanked and "Ranked" or "Casual"
		task.wait(X.ReturnDelay)
		for _, player in match.Players do
			if player.Parent then
				self:SendHome(player, wants[player] == "Queue" and kind or nil, "Back to the hub...")
			end
		end
	end)
end

-- Back to the hub: the server they came from if it still has room, any hub server if not.
-- requeue: search again on arrival (QUEUE AGAIN).
function UGMatchmakingService:SendHome(player: Player, requeue: string?, text: string?)
	if text then
		tell(player, text)
	end
	if IS_STUDIO then
		print(("[UGMatchmaking] (Studio) %s would go back to the hub%s"):format(player.Name, requeue and (" and search (" .. requeue .. ")") or ""))
		if requeue then
			task.delay(1, function()
				if player.Parent then
					services.UndergroundService:Join(player, requeue)
				end
			end)
		end
		return
	end
	local home = homes[player]
	self:Teleport(player, function(try)
		local options = Instance.new("TeleportOptions")
		if try == 1 and home and home ~= SERVER_ID then
			options.ServerInstanceId = home
		end
		options:SetTeleportData({ UGBack = { Requeue = requeue } })
		return options
	end, function()
		tell(player, "Couldn't get you back to the hub. Rejoin the game to carry on.")
	end)
end

------------------------------------------------------------------------------------------
-- Friends in other servers
------------------------------------------------------------------------------------------
function UGMatchmakingService:Invite(from: Player, targetUserId)
	if type(targetUserId) ~= "number" or targetUserId == from.UserId then
		return { Ok = false, Error = "Invalid challenge." }
	end
	if Players:GetPlayerByUserId(targetUserId) and not loopback then
		return services.DuelService:ChallengeUnderground(from, targetUserId) -- (they're here after all)
	end
	if not X.Enabled or matchServer then
		return { Ok = false, Error = "You can't challenge from here." }
	end
	if os.clock() - (lastInvite[from] or -math.huge) < 8 then
		return { Ok = false, Error = "Wait a moment before challenging again." }
	end
	local busy, why = services.DuelService:IsBusy(from)
	if busy then
		return { Ok = false, Error = "You're " .. (why or "busy") .. "." }
	end
	if not services.DuelService:HasLegalBuild(from) then
		return { Ok = false, Error = "None of your saved Nightmares fit the PvP Power budget (100)." }
	end
	if not IS_STUDIO then
		local ok, isFriend = pcall(from.IsFriendsWith, from, targetUserId)
		if not ok or not isFriend then
			return { Ok = false, Error = "You can only challenge friends in other servers." }
		end
	end
	lastInvite[from] = os.clock()
	local id = HttpService:GenerateGUID(false)
	sentInvites[id] = { Sent = true, From = from, To = targetUserId, Expires = os.clock() + X.InviteTimeout }
	self:Send({ T = "Invite", Id = id, To = targetUserId, From = from.UserId, Name = from.DisplayName, Job = SERVER_ID })
	task.delay(X.InviteTimeout, function()
		local invite = sentInvites[id]
		if invite and invite.Sent then
			sentInvites[id] = nil
			tell(from, "Your friend didn't answer the challenge.")
		end
	end)
	return { Ok = true }
end

-- (DuelService:Respond, RequestId "X:<id>") The challenged friend's answer.
function UGMatchmakingService:AnswerInvite(player: Player, id: string, accept: boolean)
	local invite = receivedInvites[id]
	if not invite or not invite.Received or invite.Target ~= player or os.clock() > invite.Expires then
		return { Ok = false, Error = "That challenge has expired." }
	end
	receivedInvites[id] = nil
	if not accept then
		self:Send({ T = "InviteNo", Id = id, J = invite.FromJob, Text = player.DisplayName .. " declined your challenge." })
		return { Ok = true }
	end
	local busy, why = services.DuelService:IsBusy(player)
	if busy or not services.DuelService:HasLegalBuild(player) then
		local reason = busy and ("You're " .. (why or "busy") .. ".") or "None of your saved Nightmares fit the PvP Power budget (100)."
		self:Send({ T = "InviteNo", Id = id, J = invite.FromJob, Text = player.DisplayName .. " can't fight right now." })
		return { Ok = false, Error = reason }
	end
	services.UndergroundService:Leave(player, nil)
	travelling[player] = { Id = id, Until = os.clock() + 20 } -- (busy while the fight is set up)
	self:Send({ T = "InviteYes", Id = id, J = invite.FromJob, U = player.UserId, Job = SERVER_ID, K = packCard(services.UndergroundService:QueueCard(player)) })
	tell(player, ("Setting up your fight with %s..."):format(invite.FromName))
	return { Ok = true }
end

local function travellerFor(id: string): Player?
	for player, trip in travelling do
		if trip.Id == id then
			return player
		end
	end
	return nil
end

function UGMatchmakingService:OnInvite(m)
	local target = type(m.To) == "number" and Players:GetPlayerByUserId(m.To)
	if not target or (m.Job == SERVER_ID and not loopback) then
		return
	end
	local profile = services.PlayerDataService:Get(target)
	if not profile or (profile.Settings and profile.Settings.AllowDuels == false) then
		self:Send({ T = "InviteNo", Id = m.Id, J = m.Job, Text = target.DisplayName .. " isn't accepting challenges." })
		return
	end
	if services.DuelService:IsBusy(target) then
		self:Send({ T = "InviteNo", Id = m.Id, J = m.Job, Text = target.DisplayName .. " is busy right now." })
		return
	end
	receivedInvites[m.Id] = { Received = true, Target = target, From = m.From, FromName = tostring(m.Name), FromJob = m.Job, Expires = os.clock() + X.InviteTimeout }
	local rival = profile.Underground and profile.Underground.Rivals and profile.Underground.Rivals[tostring(m.From)]
	services.DuelService.DuelEvent:FireClient(target, "Incoming", {
		RequestId = "X:" .. m.Id,
		FromName = tostring(m.Name),
		FromUserId = m.From,
		BestOf = UG.BestOf,
		Mode = "Underground",
		Elsewhere = true, -- (they're in another server: the fight is in an arena server)
		Timeout = X.InviteTimeout,
		Rival = rival and { W = rival.W, L = rival.L, D = rival.D } or nil,
	})
end

function UGMatchmakingService:OnInviteYes(m)
	local invite = sentInvites[m.Id]
	sentInvites[m.Id] = nil
	local function fail(text: string)
		self:Send({ T = "InviteFail", Id = m.Id, J = m.Job, Text = text })
	end
	if not invite or not invite.Sent then
		fail("That challenge had expired.")
		return
	end
	local from = invite.From
	if not from.Parent or services.DuelService:IsBusy(from) or not services.DuelService:HasLegalBuild(from) then
		fail(from.DisplayName .. " can't fight right now.")
		return
	end
	local code = self:ReserveArena()
	if not code then
		fail("The arena couldn't be set up. Try again.")
		tell(from, "The arena couldn't be set up. Try again.")
		return
	end
	local record = {
		Id = m.Id,
		Kind = "Private",
		State = "Go",
		Users = { from.UserId, m.U },
		Jobs = { SERVER_ID, m.Job },
		Cards = { [tostring(from.UserId)] = packCard(services.UndergroundService:QueueCard(from)), [tostring(m.U)] = m.K },
		Accepted = {},
		Code = code,
		Made = unixNow(),
	}
	if not writeRecord(record) then
		fail("The arena couldn't be set up. Try again.")
		tell(from, "The arena couldn't be set up. Try again.")
		return
	end
	services.UndergroundService:Leave(from, nil)
	self:Send({ T = "InviteGo", Id = m.Id, J = m.Job })
	tell(from, "Challenge accepted! Off to the arena...")
	self:SendToArena(from, record)
end

function UGMatchmakingService:OnMessage(m)
	if type(m) ~= "table" or type(m.T) ~= "string" then
		return
	end
	if m.T == "Invite" then
		self:OnInvite(m)
		return
	end
	if m.J ~= SERVER_ID then
		return -- (for another server)
	end
	if m.T == "Found" and type(m.Id) == "string" then
		self:HandleFound(m.Id)
	elseif m.T == "Update" and type(m.Id) == "string" and found[m.Id] then
		local record = readRecord(m.Id)
		if record then
			self:Apply(m.Id, record)
		end
	elseif m.T == "InviteNo" then
		local invite = sentInvites[m.Id]
		if invite and invite.Sent then
			sentInvites[m.Id] = nil
			tell(invite.From, tostring(m.Text or "Your friend declined."))
		end
	elseif m.T == "InviteYes" then
		self:OnInviteYes(m)
	elseif m.T == "InviteGo" then
		local player = travellerFor(m.Id)
		local record = player and readRecord(m.Id)
		if player and record then
			self:SendToArena(player, record)
		elseif player then
			travelling[player] = nil
			tell(player, "The fight couldn't be set up.")
		end
	elseif m.T == "InviteFail" then
		local player = travellerFor(m.Id)
		if player then
			travelling[player] = nil
			tell(player, tostring(m.Text or "The fight couldn't be set up."))
		end
	end
end

------------------------------------------------------------------------------------------
-- Players searching in other servers
------------------------------------------------------------------------------------------
function UGMatchmakingService:PublishCounts()
	local casual, ranked = 0, 0
	for _, q in services.UndergroundService:QueueSnapshot() do
		if q.Kind == "Ranked" then
			ranked += 1
		else
			casual += 1
		end
	end
	store("counts", true, function()
		sortedMap("Counts"):SetAsync(SERVER_ID, { C = casual, R = ranked }, X.CountsTTL)
	end)
	local ok, items = store("counts", true, function()
		return sortedMap("Counts"):GetRangeAsync(Enum.SortDirection.Ascending, 200)
	end)
	if ok and type(items) == "table" then
		local total = { Casual = 0, Ranked = 0 }
		for _, item in items do
			if item.key ~= SERVER_ID and type(item.value) == "table" then
				total.Casual += tonumber(item.value.C) or 0
				total.Ranked += tonumber(item.value.R) or 0
			end
		end
		otherCounts = total
	else
		otherCounts = nil
	end
end

-- How many are searching in other servers, by mode (nil: not known; a mode with nobody: nil).
function UGMatchmakingService:Counts()
	if not otherCounts then
		return nil
	end
	return {
		Casual = otherCounts.Casual > 0 and otherCounts.Casual or nil,
		Ranked = otherCounts.Ranked > 0 and otherCounts.Ranked or nil,
	}
end

------------------------------------------------------------------------------------------
-- Used by other services
------------------------------------------------------------------------------------------
function UGMatchmakingService:IsMatchServer(): boolean
	return matchServer
end

function UGMatchmakingService:LocalPairingOff(): boolean
	return loopback
end

function UGMatchmakingService:IsTravelling(player: Player): boolean
	local trip = travelling[player]
	return trip ~= nil and os.clock() < trip.Until
end

-- (UndergroundService:Leave) They stopped searching: their ticket comes down now.
function UGMatchmakingService:Withdraw(player: Player)
	local t = tickets[player]
	if t and not t.Match then
		removeTicket(player, t)
	end
end

-- Studio only: every pair here goes through the shared queue (see the header).
function UGMatchmakingService:DevLoopback(on: boolean)
	if not IS_STUDIO then
		return false
	end
	loopback = on == true
	return loopback
end

function UGMatchmakingService:DevState()
	local t = {}
	for player, ticket in tickets do
		t[player.Name] = { Kind = ticket.Kind, Written = ticket.Written ~= nil, Match = ticket.Match }
	end
	local a = {}
	for id, arrival in arrivals do
		local here = {}
		for userId in arrival.Here do
			table.insert(here, userId)
		end
		a[id] = { Started = arrival.Started, Here = here }
	end
	return { Tickets = t, Arrivals = a, Counts = otherCounts, Loopback = loopback, MatchServer = matchServer }
end

------------------------------------------------------------------------------------------
function UGMatchmakingService:Init(registry)
	services = registry
end

function UGMatchmakingService:OnJoin(player: Player)
	local ok, joinData = pcall(player.GetJoinData, player)
	local data = ok and type(joinData) == "table" and joinData.TeleportData or nil
	player:SetAttribute("UGArrivedAt", os.clock())
	if matchServer then
		if type(data) == "table" and type(data.UG) == "table" then
			self:Arrive(player, data.UG)
		else
			task.delay(3, function()
				if player.Parent then
					self:SendHome(player, nil, "There's no fight for you in this arena.")
				end
			end)
		end
		return
	end
	-- back from an arena server, QUEUE AGAIN: search as soon as they're standing
	local back = type(data) == "table" and type(data.UGBack) == "table" and data.UGBack or nil
	local requeue = back and (back.Requeue == "Casual" or back.Requeue == "Ranked") and back.Requeue or nil
	if requeue then
		task.spawn(function()
			local deadline = os.clock() + 40
			while player.Parent and os.clock() < deadline do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if services.PlayerDataService:Get(player) and humanoid and humanoid.Health > 0 then
					task.wait(1)
					services.UndergroundService:Join(player, requeue)
					return
				end
				task.wait(0.5)
			end
		end)
	end
end

function UGMatchmakingService:Start()
	matchServer = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	if not X.Enabled then
		return
	end

	task.spawn(function()
		local ok, err = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(packet)
			self:OnMessage(packet and packet.Data)
		end)
		if not ok then
			warn("[UGMatchmaking] subscribe: " .. tostring(err))
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player, _, message)
		self:TeleportFailed(player, message)
	end)

	Players.PlayerAdded:Connect(function(player)
		self:OnJoin(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self.OnJoin, self, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local t = tickets[player]
		if t then
			removeTicket(player, t)
		end
		travelling[player] = nil
		pendingTeleport[player] = nil
		homes[player] = nil
		lastInvite[player] = nil
		for _, a in arrivals do
			if not a.Started and a.Here[player.UserId] == player then
				a.Here[player.UserId] = nil
			end
		end
	end)

	task.spawn(function()
		local beat = 0
		while true do
			task.wait(1)
			beat += 1
			local okTick, err = pcall(function()
				if matchServer or next(arrivals) then
					self:ArenaTick()
				end
				if not matchServer then
					self:Reconcile()
					if beat % X.SearchEvery == 0 then
						self:Search()
					end
					if beat % X.CountsEvery == 1 then
						self:PublishCounts()
					end
				end
				for _, list in { sentInvites, receivedInvites } do
					for id, invite in list do
						if os.clock() > invite.Expires + 5 then
							list[id] = nil
						end
					end
				end
				for player, trip in travelling do
					if os.clock() > trip.Until then
						travelling[player] = nil
					end
				end
			end)
			if not okTick then
				warn("[UGMatchmaking] tick: " .. tostring(err))
			end
		end
	end)

	game:BindToClose(function()
		if IS_STUDIO then
			return
		end
		if matchServer then
			-- (the arena is closing: everyone goes home first)
			for _, player in Players:GetPlayers() do
				self:SendHome(player, nil, "The arena server is closing: back to the hub.")
			end
			local deadline = os.clock() + 20
			while #Players:GetPlayers() > 0 and os.clock() < deadline do
				task.wait(0.5)
			end
		else
			for player, t in tickets do
				removeTicket(player, t)
			end
			pcall(function()
				sortedMap("Counts"):RemoveAsync(SERVER_ID)
			end)
		end
	end)
end

return UGMatchmakingService
