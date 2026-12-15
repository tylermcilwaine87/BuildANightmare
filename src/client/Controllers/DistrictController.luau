--[[
	DistrictController  (ModuleScript)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/DistrictController

	Client side of NIGHTMARE UNDERGROUND — THE FIGHTING DISTRICT (World/District):
	  * the advertising screens on the facade (tag UGScreen): cycling fight-night ads
	  * the PRIVATE DUEL station (prompt UGPrivateDuel): everyone else in the server, with a
	    CHALLENGE button each (DuelRequest "UGChallenge"; they answer the usual duel popup)
	  * the FIGHTER STATS terminal (prompt UGStats): your Underground record and career numbers
	    (profile.Underground)
	The rest of the district's stations are other controllers' prompts (UndergroundQueue,
	OpenWorkshop) or the server's (UGRankedQueue, UGPractice).
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local UGRank = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UGRankDefinitions"))
local UGCosmetics = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UGCosmetics"))
local Monetization = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MonetizationDefinitions"))
local IS_STUDIO = game:GetService("RunService"):IsStudio()

local DistrictController = {}

local localPlayer = Players.LocalPlayer
local C = UIKit.Colors
local RGB = Color3.fromRGB
local RED, GOLD, STEEL = RGB(255, 60, 70), RGB(255, 200, 80), RGB(18, 16, 20)

local controllers
local ui = {}
local awaitingRobux = nil -- "Kind:Id" bought with Robux, until the profile shows it (then the panels redraw)

-- The Robux product for an Underground cosmetic, when it can be bought right now (live ids;
-- Studio sells the Id = 0 ones as free test purchases).
local function robuxFor(kind: string, id: string)
	local product = Monetization.ForUGCosmetic(kind, id)
	if product and (product.Id ~= 0 or IS_STUDIO) then
		return product
	end
	return nil
end

local function buyWithRobux(product)
	awaitingRobux = product.UGCosmetic
	controllers.ShopController:Buy(product)
end

function DistrictController:Init(registry)
	controllers = registry
end

------------------------------------------------------------------------------------------
-- The advertising screens
------------------------------------------------------------------------------------------
local ADS = {
	{ "TONIGHT", "TWO NIGHTMARES ENTER\nONE WALKS OUT", RED },
	{ "YOU ARE YOUR NIGHTMARE", "No Handler. No commands.\nYour hands, its fists.", RGB(255, 235, 235) },
	{ "BEST OF 3", "KNOCKOUTS · TKOs · THE JUDGE'S CARD", GOLD },
	{ "RANKED SEASON 1", "Rust → Iron → Steel → Chrome\n→ Titanium → Mythic → LEGEND", RGB(150, 210, 255) },
	{ "IRONJAW  31-0", "Can anyone take the belt?", RED },
	{ "PARRY · SLIP · COUNTER", "Read them. Make them miss.\nMake them pay.", RGB(120, 255, 150) },
}

local function startScreens()
	local screens = {}
	local function add(panel: Instance)
		local gui = panel:FindFirstChild("Screen")
		if not gui or screens[panel] then
			return
		end
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.42)
		title.Position = UDim2.fromScale(0, 0.06)
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.Parent = gui
		local body = Instance.new("TextLabel")
		body.BackgroundTransparency = 1
		body.Size = UDim2.fromScale(0.94, 0.44)
		body.Position = UDim2.fromScale(0.03, 0.52)
		body.Font = Enum.Font.GothamBold
		body.TextScaled = true
		body.TextColor3 = RGB(230, 225, 232)
		body.Parent = gui
		screens[panel] = { Title = title, Body = body, Offset = math.random(0, #ADS - 1) }
	end
	for _, panel in CollectionService:GetTagged("UGScreen") do
		add(panel)
	end
	CollectionService:GetInstanceAddedSignal("UGScreen"):Connect(add)
	task.spawn(function()
		local index = 0
		while true do
			index += 1
			for panel, screen in screens do
				if not panel.Parent then
					screens[panel] = nil
					continue
				end
				local ad = ADS[(index + screen.Offset) % #ADS + 1]
				screen.Title.Text = ad[1]
				screen.Title.TextColor3 = ad[3]
				screen.Body.Text = ad[2]
				screen.Title.TextTransparency = 1
				TweenService:Create(screen.Title, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
			end
			task.wait(4.5)
		end
	end)
end

------------------------------------------------------------------------------------------
-- The station panels
------------------------------------------------------------------------------------------
local function panel(title: string, color: Color3, size: Vector2?)
	local gui = UIKit.New("ScreenGui", { Name = "DistrictGui", ResetOnSpawn = false, DisplayOrder = 25, Enabled = false, Parent = localPlayer:WaitForChild("PlayerGui") })
	local frame = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size and size.X or 460, size and size.Y or 420), BackgroundColor3 = STEEL, BackgroundTransparency = 0.04, Parent = gui }, { UIKit.Corner(8), UIKit.Stroke(color, 2, 0.1) })
	UIKit.AutoScale(frame)
	local heading = UIKit.Label({ Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -80, 0, 34), Font = UIKit.FontDisplay, TextColor3 = color, MaxTextSize = 30, Text = title, Parent = frame })
	UIKit.Button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(40, 32), Text = "X", MaxTextSize = 18, Parent = frame }, function()
		gui.Enabled = false
	end)
	local body = UIKit.New("Frame", { Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 1, -68), BackgroundTransparency = 1, Parent = frame })
	return gui, body, heading
end

-- PRIVATE DUEL: everyone else here, a CHALLENGE button each.
function DistrictController:OpenDuel()
	if not ui.Duel then
		local gui, body = panel("PRIVATE DUEL", RGB(200, 120, 255))
		ui.Duel = gui
		ui.DuelNote = UIKit.Label({ Size = UDim2.new(1, 0, 0, 40), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13, TextWrapped = true, Parent = body,
			Text = "Challenge someone in this server to a NIGHTMARE UNDERGROUND fight: 1v1, best of 3, you both fight AS your Nightmares. Never ranked." })
		ui.DuelList = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -76), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = body }, { UIKit.List(6) })
		ui.DuelMessage = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Warn, MaxTextSize = 14, Parent = body })
	end
	for _, child in ui.DuelList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local count = 0
	-- RIVALS first: anyone here you've fought before, with your record against them
	local profile = controllers.ClientState.Profile
	local rivals = profile and profile.Underground and profile.Underground.Rivals or {}
	local others = {}
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer then
			table.insert(others, player)
		end
	end
	table.sort(others, function(a, b)
		local ra, rb = rivals[tostring(a.UserId)], rivals[tostring(b.UserId)]
		if (ra ~= nil) ~= (rb ~= nil) then
			return ra ~= nil
		end
		return a.DisplayName < b.DisplayName
	end)
	for _, player in others do
		do
			count += 1
			local rival = rivals[tostring(player.UserId)]
			local row = UIKit.New("Frame", { Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = rival and RGB(70, 34, 44) or C.PanelLight, LayoutOrder = count, Parent = ui.DuelList }, { UIKit.Corner(6) })
			UIKit.Label({ Text = player.DisplayName, Position = UDim2.fromOffset(10, rival and 2 or 0), Size = UDim2.new(0.48, -10, rival and 0.55 or 1, 0), MaxTextSize = 16, Parent = row })
			if rival then
				UIKit.Label({ Text = ("RIVAL  ·  you're %d-%d-%d against them"):format(rival.W or 0, rival.L or 0, rival.D or 0), Position = UDim2.new(0, 10, 0.55, 0), Size = UDim2.new(0.48, -10, 0.4, 0), TextColor3 = RGB(255, 120, 140), Font = UIKit.FontSmall, MaxTextSize = 12, Parent = row })
			end
			UIKit.Button({ Text = "CARD", Position = UDim2.new(0.5, 0, 0.14, 0), Size = UDim2.new(0.2, 0, 0.72, 0), BackgroundColor3 = RGB(40, 50, 70), MaxTextSize = 14, Parent = row }, function()
				self:OpenCard(player.UserId) -- (their fighter card)
			end)
			UIKit.Button({ Text = "CHALLENGE", Position = UDim2.new(0.72, 0, 0.14, 0), Size = UDim2.new(0.27, 0, 0.72, 0), BackgroundColor3 = RGB(140, 60, 190), MaxTextSize = 14, Parent = row }, function()
				ui.DuelMessage.Text = "Sending..."
				local result = controllers.PvPController:Request("UGChallenge", player.UserId)
				ui.DuelMessage.Text = result.Ok and ("Challenge sent to %s: waiting for them to accept."):format(player.DisplayName) or (result.Error or "Couldn't send.")
				ui.DuelMessage.TextColor3 = result.Ok and C.Good or C.Bad
			end)
		end
	end
	if count == 0 then
		UIKit.Label({ Text = "Nobody else is here yet.", Size = UDim2.new(1, -8, 0, 40), TextColor3 = C.SubText, MaxTextSize = 15, LayoutOrder = 1, Parent = ui.DuelList })
	end
	-- FRIENDS IN OTHER SERVERS of this game: a challenge takes you both to an arena server
	-- (UGMatchmakingService; the server checks you really are friends)
	local list = ui.DuelList
	task.spawn(function()
		local ok, friends = pcall(localPlayer.GetFriendsOnline, localPlayer, 50)
		if not ok or type(friends) ~= "table" or not list.Parent then
			return
		end
		local elsewhere = {}
		for _, friend in friends do
			if friend.PlaceId == game.PlaceId and friend.GameId and friend.GameId ~= game.JobId and not Players:GetPlayerByUserId(friend.VisitorId) then
				table.insert(elsewhere, friend)
			end
		end
		if #elsewhere == 0 then
			return
		end
		UIKit.Label({ Text = "FRIENDS IN OTHER SERVERS", Size = UDim2.new(1, -8, 0, 26), TextColor3 = RGB(200, 160, 255), Font = UIKit.FontSmall, MaxTextSize = 13, LayoutOrder = 1000, Parent = list })
		for i, friend in elsewhere do
			local name = friend.DisplayName or friend.UserName or "Friend"
			local rival = rivals[tostring(friend.VisitorId)]
			local row = UIKit.New("Frame", { Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = RGB(44, 36, 60), LayoutOrder = 1000 + i, Parent = list }, { UIKit.Corner(6) })
			UIKit.Label({ Text = name, Position = UDim2.fromOffset(10, 2), Size = UDim2.new(0.66, -10, 0.55, 0), MaxTextSize = 16, Parent = row })
			UIKit.Label({ Text = rival and ("another server  ·  RIVAL  %d-%d-%d"):format(rival.W or 0, rival.L or 0, rival.D or 0) or "in another server", Position = UDim2.new(0, 10, 0.55, 0), Size = UDim2.new(0.66, -10, 0.4, 0), TextColor3 = C.SubText, Font = UIKit.FontSmall, MaxTextSize = 12, Parent = row })
			UIKit.Button({ Text = "CHALLENGE", Position = UDim2.new(0.72, 0, 0.14, 0), Size = UDim2.new(0.27, 0, 0.72, 0), BackgroundColor3 = RGB(110, 60, 170), MaxTextSize = 14, Parent = row }, function()
				ui.DuelMessage.Text = "Sending..."
				local result = controllers.PvPController:Request("UGChallengeFriend", friend.VisitorId)
				ui.DuelMessage.Text = result.Ok and ("Challenge sent to %s in their server: waiting for them to accept."):format(name) or (result.Error or "Couldn't send.")
				ui.DuelMessage.TextColor3 = result.Ok and C.Good or C.Bad
			end)
		end
	end)
	ui.DuelMessage.Text = ""
	ui.Duel.Enabled = true
end

-- FIGHTER STATS: your record and career numbers.
local STAT_LINES = {
	{ "FIGHTS", "Fights" }, { "WINS", "Wins" }, { "LOSSES", "Losses" }, { "DRAWS", "Draws" },
	{ "KNOCKOUTS", "KOs" }, { "TKOs", "TKOs" }, { "KNOCKDOWNS SCORED", "Knockdowns" },
	{ "STRIKES LANDED", "Landed" }, { "STRIKES THROWN", "Thrown" }, { "POWER SHOTS LANDED", "Power" },
	{ "COMBOS", "Combos" }, { "COUNTERS", "Counters" }, { "PARRIES", "Parries" }, { "SLIPS", "Slips" },
	{ "DAMAGE DEALT", "Damage" }, { "RANKED FIGHTS", "RankedFights" },
}

-- the ranked card's badge: "◆◆◆ STEEL" in the division's colour
local function badgeText(division): string
	return ("%s  %s"):format(division.Badge, division.Name)
end

function DistrictController:OpenStats()
	if not ui.Stats then
		local gui, body = panel("FIGHTER STATS", RGB(120, 220, 255), Vector2.new(820, 470))
		ui.Stats = gui
		-- LEFT: the career numbers
		local left = UIKit.New("Frame", { Size = UDim2.new(0, 360, 1, 0), BackgroundTransparency = 1, Parent = body })
		UIKit.Label({ Size = UDim2.new(1, 0, 0, 20), TextColor3 = C.SubText, MaxTextSize = 13, Text = "CAREER", Parent = left })
		ui.StatRows = {}
		for i, line in STAT_LINES do
			local y = 22 + (i - 1) * 20
			if i % 2 == 1 then
				UIKit.New("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = RGB(255, 255, 255), BackgroundTransparency = 0.95, BorderSizePixel = 0, Parent = left })
			end
			UIKit.Label({ Position = UDim2.fromOffset(8, y), Size = UDim2.new(0.6, 0, 0, 20), Font = UIKit.FontBody, TextColor3 = C.SubText, MaxTextSize = 13, Text = line[1], Parent = left })
			ui.StatRows[i] = UIKit.Label({ Position = UDim2.new(0.6, 0, 0, y), Size = UDim2.new(0.4, -8, 0, 20), TextXAlignment = Enum.TextXAlignment.Right, Font = UIKit.FontSmall, TextColor3 = C.Text, MaxTextSize = 14, Parent = left })
		end
		ui.StatAccuracy = UIKit.Label({ Position = UDim2.fromOffset(0, 22 + #STAT_LINES * 20 + 4), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, MaxTextSize = 15, Parent = left })
		UIKit.Button({ Position = UDim2.fromOffset(0, 22 + #STAT_LINES * 20 + 30), Size = UDim2.new(0.5, -4, 0, 30), BackgroundColor3 = RGB(60, 40, 30), TextColor3 = GOLD, MaxTextSize = 15, Text = "LOCKER ROOM", Parent = left }, function()
			self:OpenLocker()
		end)
		UIKit.Button({ Position = UDim2.new(0.5, 4, 0, 22 + #STAT_LINES * 20 + 30), Size = UDim2.new(0.5, -4, 0, 30), BackgroundColor3 = RGB(40, 50, 70), TextColor3 = RGB(150, 210, 255), MaxTextSize = 15, Text = "FIGHTER CARD", Parent = left }, function()
			self:OpenCard(nil)
		end)

		-- RIGHT: the ranked league card
		local right = UIKit.New("Frame", { Position = UDim2.fromOffset(380, 0), Size = UDim2.new(1, -380, 1, 0), BackgroundTransparency = 1, Parent = body })
		ui.RankSeason = UIKit.Label({ Size = UDim2.new(1, 0, 0, 20), TextColor3 = C.SubText, MaxTextSize = 13, Parent = right })
		ui.RankBadge = UIKit.Label({ Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 40), Font = UIKit.FontDisplay, MaxTextSize = 36, Parent = right })
		ui.RankRating = UIKit.Label({ Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 20), Font = UIKit.FontSmall, TextColor3 = C.Text, MaxTextSize = 16, Parent = right })
		ui.RankBar = UIKit.Bar({ Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 12), Color = GOLD, Parent = right })
		ui.RankBar.Label.Visible = false
		ui.RankNext = UIKit.Label({ Position = UDim2.fromOffset(0, 102), Size = UDim2.new(1, 0, 0, 18), Font = UIKit.FontBody, TextColor3 = C.SubText, MaxTextSize = 12, Parent = right })
		ui.RankRecord = UIKit.Label({ Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 20), Font = UIKit.FontSmall, TextColor3 = C.Text, MaxTextSize = 14, Parent = right })
		UIKit.Label({ Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 18), TextColor3 = C.SubText, MaxTextSize = 12, Text = "RECENT RANKED FIGHTS", Parent = right })
		ui.RankHistory = {}
		for i = 1, 6 do
			ui.RankHistory[i] = UIKit.Label({ Position = UDim2.fromOffset(0, 168 + (i - 1) * 18), Size = UDim2.new(1, 0, 0, 18), Font = UIKit.FontBody, TextColor3 = C.Text, MaxTextSize = 12, Parent = right })
		end
		UIKit.Label({ Position = UDim2.fromOffset(0, 282), Size = UDim2.new(1, 0, 0, 18), TextColor3 = C.SubText, MaxTextSize = 12, Text = "YOUR TITLES  (shown over your head and on your fight plate)", Parent = right })
		ui.TitleList = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(0, 302), Size = UDim2.new(1, 0, 1, -302), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = right }, { UIKit.List(4) })
	end
	local profile = controllers.ClientState.Profile
	local ug = profile and profile.Underground or {}
	for i, line in STAT_LINES do
		ui.StatRows[i].Text = tostring(math.floor((ug[line[2]] or 0) + 0.5))
	end
	local thrown, landed = ug.Thrown or 0, ug.Landed or 0
	-- (records from before the career numbers were kept have wins and losses but no Fights)
	local decided = (ug.Wins or 0) + (ug.Losses or 0) + (ug.Draws or 0)
	ui.StatRows[1].Text = tostring(math.max(ug.Fights or 0, decided))
	local winRate = decided > 0 and ("WIN RATE %d%%"):format(math.floor((ug.Wins or 0) / decided * 100 + 0.5)) or nil
	if thrown > 0 then
		ui.StatAccuracy.Text = ("ACCURACY %d%%%s"):format(math.floor(math.min(1, landed / thrown) * 100 + 0.5), winRate and ("  ·  " .. winRate) or "")
	else
		ui.StatAccuracy.Text = winRate or "No fights yet: the terminals are on the left wall."
	end

	-- the ranked card
	local ranked = profile and profile.UGRanked or UGRank.NewRecord()
	local division = UGRank.ById[ranked.Division] or UGRank.DivisionFor(ranked.Rating or UGRank.StartRating)
	local seasonLeft = math.max(0, UGRank.Season.EndsAt - os.time())
	ui.RankSeason.Text = ("RANKED LEAGUE  ·  %s  ·  %d days left"):format(UGRank.Season.Name, math.floor(seasonLeft / 86400))
	if (ranked.Placements or 0) > 0 then
		local total = math.max(ranked.PlacementsTotal or UGRank.Placements, ranked.Placements)
		ui.RankBadge.Text = ("PLACEMENTS  %d / %d"):format(total - ranked.Placements, total)
		ui.RankBadge.TextColor3 = C.Text
		ui.RankRating.Text = ("%d placement fight%s left before your division shows"):format(ranked.Placements, ranked.Placements == 1 and "" or "s")
		UIKit.SetBar(ui.RankBar, total - ranked.Placements, total)
		ui.RankBar.Fill.BackgroundColor3 = GOLD
		ui.RankNext.Text = "Placement fights move your rating twice as far."
	else
		ui.RankBadge.Text = badgeText(division)
		ui.RankBadge.TextColor3 = division.Color
		ui.RankRating.Text = ("RATING %d   ·   PEAK %d"):format(ranked.Rating, ranked.Peak or ranked.Rating)
		local progress, nextDivision = UGRank.Progress(ranked.Rating, division.Id)
		UIKit.SetBar(ui.RankBar, progress, 1)
		ui.RankBar.Fill.BackgroundColor3 = division.Color
		ui.RankNext.Text = nextDivision and ("%d to %s (%d)"):format(nextDivision.Min - ranked.Rating, nextDivision.Name, nextDivision.Min) or "The top of the ladder."
	end
	ui.RankRecord.Text = ("%d W  ·  %d L  ·  %d D    STREAK %d  ·  BEST %d"):format(ranked.Wins or 0, ranked.Losses or 0, ranked.Draws or 0, ranked.Streak or 0, ranked.BestStreak or 0)
	for i, label in ui.RankHistory do
		local fight = ranked.History and ranked.History[i]
		if fight then
			label.Text = ("%s  vs %s   %s%d  →  %d"):format(fight.Result == "Win" and "WON" or fight.Result == "Loss" and "LOST" or "DREW", tostring(fight.Opponent), (fight.Delta or 0) >= 0 and "+" or "", fight.Delta or 0, fight.Rating or 0)
			label.TextColor3 = fight.Result == "Win" and RGB(120, 255, 150) or fight.Result == "Loss" and RGB(255, 110, 110) or C.Text
		else
			label.Text = i == 1 and "None yet: the gold terminals start a ranked fight." or ""
			label.TextColor3 = C.SubText
		end
	end
	-- the titles you've earned: click one to wear it, click it again to take it off
	for _, child in ui.TitleList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local owned = {}
	for id in ranked.Titles or {} do
		local title = UGRank.TitleFor(id)
		if title then
			table.insert(owned, title)
		end
	end
	table.sort(owned, function(a, b)
		return a.Rank > b.Rank
	end)
	for index, title in owned do
		local wearing = ranked.Title == title.Id
		UIKit.Button({ LayoutOrder = index, Size = UDim2.new(1, -8, 0, 30), BackgroundColor3 = wearing and RGB(60, 52, 30) or C.PanelLight, TextColor3 = title.Color, MaxTextSize = 14,
			Text = (wearing and "✓ " or "") .. title.Text, Parent = ui.TitleList }, function()
			controllers.PvPController:Request("UGTitle", (not wearing) and title.Id or nil)
			task.delay(0.5, function()
				self:OpenStats()
			end)
		end)
	end
	if #owned == 0 then
		UIKit.Label({ Size = UDim2.new(1, -8, 0, 36), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 12, TextWrapped = true, Parent = ui.TitleList,
			Text = "None yet. Each season ends with a title for the division you finished in; the top 20 and the champion get more." })
	end
	ui.Stats.Enabled = true
end

-- THE LOCKER ROOM: the entrance your Nightmare makes before round 1 and the pose it strikes
-- when it wins (UGCosmetics). Earned by fighting; locked ones show how far you are.
function DistrictController:OpenLocker()
	if not ui.Locker then
		local gui, body = panel("THE LOCKER ROOM", GOLD, Vector2.new(860, 500))
		ui.Locker = gui
		ui.LockerNote = UIKit.Label({ Size = UDim2.new(1, 0, 0, 20), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13, Parent = body,
			Text = "Cosmetic only: they change how your fights look, never how they go." })
		ui.LockerCols = {}
		for i, heading in { "YOUR ENTRANCE  (before round 1)", "YOUR VICTORY POSE" } do
			local col = UIKit.New("Frame", { Position = UDim2.new((i - 1) * 0.5, i == 1 and 0 or 8, 0, 26), Size = UDim2.new(0.5, -8, 1, -56), BackgroundTransparency = 1, Parent = body })
			UIKit.Label({ Size = UDim2.new(1, 0, 0, 20), TextColor3 = GOLD, MaxTextSize = 14, Text = heading, Parent = col })
			ui.LockerCols[i] = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 1, -24), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = col }, { UIKit.List(6) })
		end
		ui.LockerMessage = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Warn, MaxTextSize = 14, Parent = body })
	end
	local profile = controllers.ClientState.Profile
	local career = profile and profile.Underground or {}
	for i, kind in { "Intro", "Victory" } do
		local list = ui.LockerCols[i]
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local defs = kind == "Intro" and UGCosmetics.Intros or UGCosmetics.Victories
		local wearing = (kind == "Intro" and UGCosmetics.IntroFor(profile) or UGCosmetics.VictoryFor(profile)).Id
		for order, def in defs do
			local unlocked, have, need = UGCosmetics.Progress(def, profile)
			local isOn = def.Id == wearing
			local row = UIKit.New("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 68), BackgroundColor3 = isOn and RGB(60, 50, 26) or C.PanelLight, BackgroundTransparency = unlocked and 0 or 0.4, Parent = list }, { UIKit.Corner(6), isOn and UIKit.Stroke(GOLD, 2, 0) or nil })
			UIKit.Label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -130, 0, 22), TextColor3 = unlocked and C.Text or C.SubText, MaxTextSize = 16, Text = def.Name, Parent = row })
			UIKit.Label({ Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -130, 0, 38), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
				Text = unlocked and def.Desc or ("🔒 %s  (%d / %d)"):format(def.Unlock.Text, have, need), Parent = row })
			if isOn then
				UIKit.Label({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(110, 30), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLD, MaxTextSize = 15, Text = "✓ WEARING", Parent = row })
			elseif unlocked then
				UIKit.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 32), Text = "WEAR", MaxTextSize = 15, Parent = row }, function()
					local reply = controllers.PvPController:Request("UGCosmetic", kind, def.Id)
					if reply and reply.Ok then
						ui.LockerMessage.Text = ""
						task.delay(0.4, function()
							self:OpenLocker()
						end)
					else
						ui.LockerMessage.Text = reply and reply.Error or "Couldn't change that."
					end
				end)
			elseif def.Price then
				-- (not earned yet: it can be bought with coins instead, or with Robux)
				local product = robuxFor(kind, def.Id)
				if product then
					UIKit.Button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 36), Size = UDim2.fromOffset(120, 28), BackgroundColor3 = RGB(30, 120, 60), Text = ("R$ %d"):format(product.Price), MaxTextSize = 14, Parent = row }, function()
						ui.LockerMessage.Text = ""
						buyWithRobux(product)
					end)
				end
				UIKit.Button({ AnchorPoint = Vector2.new(1, product and 0 or 0.5), Position = product and UDim2.new(1, -10, 0, 4) or UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, product and 28 or 32), BackgroundColor3 = RGB(120, 90, 20), Text = ("BUY  %d"):format(def.Price), MaxTextSize = 14, Parent = row }, function()
					local reply = controllers.PvPController:Request("UGBuy", kind, def.Id)
					if reply and reply.Ok then
						ui.LockerMessage.Text = ""
						task.delay(0.4, function()
							self:OpenLocker()
						end)
					else
						ui.LockerMessage.Text = reply and reply.Error or "Couldn't buy that."
					end
				end)
			end
		end
	end
	ui.Locker.Enabled = true
end

-- WATCH LIVE: every Underground fight going on in this server, a WATCH button each
-- (DuelRequest "UGSpectate": UndergroundService stands you in that arena's spectators' box).
function DistrictController:OpenWatch()
	if not ui.Watch then
		local gui, body = panel("WATCH LIVE", RGB(255, 90, 110), Vector2.new(560, 420))
		ui.Watch = gui
		UIKit.Label({ Size = UDim2.new(1, 0, 0, 34), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13, TextWrapped = true, Parent = body,
			Text = "Real fights going on right now. You watch from the arena's spectators' box: pick your camera, leave whenever you like." })
		ui.WatchList = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -70), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = body }, { UIKit.List(6) })
		ui.WatchMessage = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Warn, MaxTextSize = 14, Parent = body })
	end
	for _, child in ui.WatchList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	ui.WatchMessage.Text = ""
	local reply = controllers.PvPController:Request("UGLive")
	local list = reply and reply.Ok and reply.List or {}
	for order, fight in list do
		local row = UIKit.New("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 58), BackgroundColor3 = C.PanelLight, Parent = ui.WatchList }, { UIKit.Corner(6) })
		UIKit.Label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -130, 0, 24), TextColor3 = C.Text, MaxTextSize = 17,
			Text = ("%s  vs  %s"):format(string.upper(fight.Names[1] or "?"), string.upper(fight.Names[2] or "?")), Parent = row })
		local stage = fight.State == "Live" and ("ROUND %d / %d"):format(math.max(fight.Round or 1, 1), fight.BestOf or 3) or (fight.State == "Intro" and "THE ENTRANCES" or (fight.State == "Prep" and "PICKING NIGHTMARES" or (fight.State == "Countdown" and "IN THEIR CORNERS" or "BETWEEN ROUNDS")))
		UIKit.Label({ Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -130, 0, 20), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13,
			Text = ("%s%s  ·  %s  ·  %d – %d"):format(fight.Ranked and "RANKED  ·  " or "", fight.Arena or "Underground", stage, fight.Score[1] or 0, fight.Score[2] or 0), Parent = row })
		UIKit.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 34), BackgroundColor3 = RGB(140, 40, 56), Text = "WATCH", MaxTextSize = 16, Parent = row }, function()
			local result = controllers.PvPController:Request("UGSpectate", fight.Id)
			if result and result.Ok then
				ui.Watch.Enabled = false
			else
				ui.WatchMessage.Text = result and result.Error or "Couldn't watch that fight."
			end
		end)
	end
	if #list == 0 then
		UIKit.Label({ Size = UDim2.new(1, -8, 0, 40), TextColor3 = C.SubText, MaxTextSize = 15, Text = "Nobody is fighting right now. The screens light up when someone is.", TextWrapped = true, Parent = ui.WatchList })
	end
	ui.Watch.Enabled = true
end

-- THE UNDERGROUND TOURNAMENT (UGTournamentService): sign up, and the bracket as it's played.
-- The server sends "UGTourney" whenever it changes while the panel is open (or you're in it).
local ORANGE = RGB(255, 170, 60)

function DistrictController:OpenTourney()
	if not ui.Tourney then
		local gui, body = panel("THE UNDERGROUND TOURNAMENT", ORANGE, Vector2.new(900, 520))
		ui.Tourney = gui
		ui.TourneyState = UIKit.Label({ Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Text, MaxTextSize = 17, Parent = body })
		ui.TourneyNote = UIKit.Label({ Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 20), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13, Parent = body })
		ui.TourneyBody = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 1, -100), BackgroundTransparency = 1, ClipsDescendants = true, Parent = body })
		ui.TourneyButtons = UIKit.New("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = body })
		ui.TourneyMessage = UIKit.Label({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, -6), Size = UDim2.new(0.5, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Warn, MaxTextSize = 14, Parent = body })
		gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled then
				controllers.PvPController:Request("UGTourney", "Unwatch")
			end
		end)
	end
	ui.TourneyMessage.Text = ""
	local reply = controllers.PvPController:Request("UGTourney", "Watch")
	self:TourneyUpdate(reply and reply.State or { Phase = "None" })
	ui.Tourney.Enabled = true
end

local function tourneyButton(text: string, x: number, color: Color3?, action: string)
	UIKit.Button({ Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(150, 38), BackgroundColor3 = color, Text = text, MaxTextSize = 15, Parent = ui.TourneyButtons }, function()
		local reply = controllers.PvPController:Request("UGTourney", action)
		ui.TourneyMessage.Text = (reply and not reply.Ok) and (reply.Error or "Couldn't do that.") or ""
	end)
end

function DistrictController:TourneyUpdate(state)
	if not ui.Tourney or type(state) ~= "table" then
		return
	end
	for _, holder in { ui.TourneyBody, ui.TourneyButtons } do
		for _, child in holder:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end
	local phase = state.Phase
	if phase == "None" or phase == "Signup" then
		local entrants = state.Entrants or {}
		local label = state.Kind == "Championship" and "THE NIGHTMARE CHAMPIONSHIP" or "SIGN-UPS OPEN"
		ui.TourneyState.Text = phase == "None" and ("SIGN-UPS OPEN  ·  nobody yet" .. (state.ChampionshipLive and "  ·  THE NIGHTMARE CHAMPIONSHIP IS ON" or "")) or ("%s  ·  %d / %d fighters  ·  host: %s"):format(label, #entrants, state.Size or 8, state.Host or "?")
		ui.TourneyState.TextColor3 = state.Kind == "Championship" and RGB(255, 150, 60) or C.Text
		ui.TourneyNote.Text = ("Knockout, best of 3 every fight, never ranked. The host starts it with %d or more; it starts by itself at %d.%s"):format(state.Minimum or 4, state.Size or 8, state.Champion and ("   Last champion: " .. state.Champion) or "")
		local grid = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = ui.TourneyBody }, { UIKit.Grid and UIKit.Grid(UDim2.fromOffset(200, 36), UDim2.fromOffset(8, 8)) or nil })
		if not grid:FindFirstChildOfClass("UIGridLayout") then
			local layout = Instance.new("UIGridLayout")
			layout.CellSize, layout.CellPadding = UDim2.fromOffset(200, 36), UDim2.fromOffset(8, 8)
			layout.Parent = grid
		end
		for i, name in entrants do
			UIKit.Label({ LayoutOrder = i, BackgroundColor3 = C.PanelLight, BackgroundTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Text, MaxTextSize = 15, Text = ("%d.  %s"):format(i, string.upper(name)), Parent = grid })
		end
		if state.Joined then
			tourneyButton("LEAVE", 0, RGB(110, 40, 50), "Leave")
			if state.IsHost then
				tourneyButton(("START  (%d)"):format(#entrants), 160, RGB(40, 110, 50), "Start")
			end
		else
			if phase == "None" or state.Kind ~= "Championship" then
				tourneyButton(phase == "None" and "OPEN TOURNAMENT" or "SIGN UP", 0, RGB(150, 90, 20), "Join")
			end
			-- (the weekend's NIGHTMARE CHAMPIONSHIP: high-ranked fighters only)
			if (phase == "None" and state.ChampionshipLive) or state.Kind == "Championship" then
				if state.CanChampionship ~= false then
					tourneyButton(phase == "None" and "CHAMPIONSHIP" or "SIGN UP", phase == "None" and 160 or 0, RGB(170, 70, 20), "JoinChampionship")
				end
			end
		end
		return
	end
	-- the bracket: one column a round, the winners in gold
	local rounds = state.Rounds or {}
	local total = 1
	while 2 ^ total < (#(rounds[1] or {}) * 2) do
		total += 1
	end
	if phase == "Done" then
		ui.TourneyState.Text = ("%s:  %s"):format(state.Kind == "Championship" and "NIGHTMARE CHAMPION" or "CHAMPION", string.upper(state.Champion or "nobody"))
		ui.TourneyState.TextColor3 = GOLD
		ui.TourneyNote.Text = "The bracket stays up for a minute, then sign-ups open again."
	else
		ui.TourneyState.TextColor3 = C.Text
		local fightsLeft = #(rounds[state.Round] or {})
		ui.TourneyState.Text = fightsLeft == 1 and "THE FINAL" or ("ROUND %d OF %d"):format(state.Round or 1, total)
		ui.TourneyNote.Text = state.NextAt and ("Next round in %d seconds"):format(math.max(0, math.ceil(state.NextAt - workspace:GetServerTimeNow()))) or "Watch any fight from the WATCH LIVE terminal by the stands."
	end
	local columnWidth = 1 / math.max(total, 1)
	for r = 1, total do
		local fights = rounds[r]
		local count = #(rounds[1] or {}) / (2 ^ (r - 1))
		local column = UIKit.New("Frame", { Position = UDim2.new(columnWidth * (r - 1), 4, 0, 0), Size = UDim2.new(columnWidth, -8, 1, 0), BackgroundTransparency = 1, Parent = ui.TourneyBody })
		UIKit.Label({ Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = ORANGE, MaxTextSize = 13, Text = r == total and "FINAL" or (r == total - 1 and "SEMI-FINALS" or ("ROUND %d"):format(r)), Parent = column })
		for i = 1, count do
			local fight = fights and fights[i]
			local slotHeight = (1 / count)
			local box = UIKit.New("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, slotHeight * (i - 0.5), 10), Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.PanelLight, Parent = column }, { UIKit.Corner(5) })
			for k, who in { fight and fight.A or "—", fight and fight.B or "—" } do
				local won = fight and fight.Winner and fight.Winner == who
				UIKit.Label({ Position = UDim2.fromOffset(8, (k - 1) * 24 + 3), Size = UDim2.new(1, -16, 0, 22), MaxTextSize = 14, TextColor3 = won and GOLD or (fight and fight.Winner and C.SubText or C.Text),
					Text = (won and "★ " or "") .. string.upper(who), Parent = box })
			end
			if fight and fight.Status == "Fighting" then
				UIKit.Label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 2), Size = UDim2.fromOffset(60, 14), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = RED, MaxTextSize = 11, Text = "● LIVE", Parent = box })
			end
		end
	end
	if state.Joined and phase == "Running" then
		tourneyButton("WITHDRAW", 0, RGB(110, 40, 50), "Leave")
	end
end

-- THE CHAMPION'S CHALLENGE (UGChallengeService): the ladder of AI champions, bottom to top.
-- FIGHT on the next one up, or again on any you've beaten.
function DistrictController:OpenChampion()
	if not ui.Champion then
		local gui, body = panel("THE CHAMPION'S CHALLENGE", RGB(255, 80, 60), Vector2.new(640, 520))
		ui.Champion = gui
		UIKit.Label({ Size = UDim2.new(1, 0, 0, 36), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 13, TextWrapped = true, Parent = body,
			Text = "Five AI champions, one fight each, every one harder: they read your shots, guard, slip and counter. One round: knock them out, stop them, or have more left at the bell." })
		ui.ChampionList = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -72), BackgroundTransparency = 1, Parent = body }, { UIKit.List(6) })
		ui.ChampionMessage = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Warn, MaxTextSize = 14, Parent = body })
	end
	for _, child in ui.ChampionList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	ui.ChampionMessage.Text = ""
	local reply = controllers.PvPController:Request("UGChampion", "State")
	local rungs = reply and reply.Ok and reply.Rungs or {}
	-- (the top of the ladder at the top)
	for i = #rungs, 1, -1 do
		local rung = rungs[i]
		local row = UIKit.New("Frame", { LayoutOrder = #rungs - i, Size = UDim2.new(1, -8, 0, 64), BackgroundColor3 = rung.Next and RGB(70, 30, 26) or C.PanelLight, BackgroundTransparency = rung.Locked and 0.45 or 0, Parent = ui.ChampionList }, { UIKit.Corner(6), rung.Next and UIKit.Stroke(RGB(255, 80, 60), 2, 0) or nil })
		UIKit.Label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -150, 0, 26), MaxTextSize = 19, TextColor3 = rung.Beaten and GOLD or (rung.Locked and C.SubText or C.Text),
			Text = ("%d.  %s%s"):format(i, rung.Beaten and "✓ " or (rung.Locked and "🔒 " or ""), rung.Name), Parent = row })
		UIKit.Label({ Position = UDim2.fromOffset(10, 32), Size = UDim2.new(1, -150, 0, 24), Font = UIKit.FontBody, MaxTextSize = 13, TextColor3 = C.SubText,
			Text = ("%s  ·  %s"):format(rung.Nick or "", rung.Beaten and "beaten" or ("first win: +" .. tostring(rung.Prize) .. " coins")), Parent = row })
		if not rung.Locked then
			UIKit.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, 38), BackgroundColor3 = rung.Next and RGB(160, 50, 40) or RGB(70, 60, 60), Text = rung.Next and "FIGHT" or "REMATCH", MaxTextSize = 16, Parent = row }, function()
				local result = controllers.PvPController:Request("UGChampion", "Fight", i)
				if result and result.Ok then
					ui.Champion.Enabled = false
				else
					ui.ChampionMessage.Text = result and result.Error or "Couldn't start that fight."
				end
			end)
		end
	end
	ui.Champion.Enabled = true
end

-- THE FIGHTER CARD: yours (the Fighter Stats terminal: pick its background) or anyone's in the
-- server (the Private Duel station's CARD). A turning portrait of their Nightmare, their
-- name, title, division, record and what they've won (UndergroundService:CardData).
local function cardPattern(parent: Instance, card)
	if card.Pattern == "Rings" then
		for i = 1, 4 do
			local size = 120 + i * 90
			local ring = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.82, 0.2), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent }, { UIKit.Stroke(card.Trim, 2, 0.55 + i * 0.08) })
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0) -- (a true circle)
			round.Parent = ring
		end
	elseif card.Pattern == "Stripes" then
		for i = 0, 7 do
			UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 60 + i * 90, 0.5, 0), Size = UDim2.fromOffset(18, 700), Rotation = 30, BackgroundColor3 = card.Trim, BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = parent })
		end
	elseif card.Pattern == "Grid" then
		for i = 0, 12 do
			UIKit.New("Frame", { Position = UDim2.new(i / 12, 0, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = card.Trim, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = parent })
			UIKit.New("Frame", { Position = UDim2.new(0, 0, i / 12, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = card.Trim, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = parent })
		end
	elseif card.Pattern == "Rays" then
		for i = 0, 11 do
			UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.2, 0.45), Size = UDim2.fromOffset(26, 600), Rotation = i * 30, BackgroundColor3 = card.Trim, BackgroundTransparency = 0.86, BorderSizePixel = 0, Parent = parent })
		end
	end
end

local function portraitOf(userId: number): Model?
	for _, model in CollectionService:GetTagged("Nightmare") do
		if model:GetAttribute("OwnerUserId") == userId and model.Parent then
			return model
		end
	end
	return nil
end

function DistrictController:OpenCard(userId: number?)
	if not ui.Card then
		local gui, body, heading = panel("FIGHTER CARD", RGB(150, 210, 255), Vector2.new(700, 620))
		ui.Card, ui.CardHeading = gui, heading
		ui.CardHolder = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 360), BackgroundTransparency = 1, Parent = body })
		ui.CardPicker = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(0, 372), Size = UDim2.new(1, 0, 1, -400), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.X, Parent = body })
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = ui.CardPicker
		ui.CardMessage = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 22), TextColor3 = C.Warn, MaxTextSize = 13, Parent = body })
		gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled and ui.CardSpin then
				ui.CardSpin:Disconnect()
				ui.CardSpin = nil
			end
		end)
	end
	for _, holder in { ui.CardHolder, ui.CardPicker } do
		for _, child in holder:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end
	if ui.CardSpin then
		ui.CardSpin:Disconnect()
		ui.CardSpin = nil
	end
	ui.CardMessage.Text = ""
	local data = controllers.PvPController:Request("UGCard", userId)
	if not data or not data.Ok then
		ui.CardMessage.Text = data and data.Error or "Couldn't load that card."
		ui.Card.Enabled = true
		return
	end
	local mine = data.UserId == localPlayer.UserId
	ui.CardMine = mine
	ui.CardHeading.Text = mine and "YOUR FIGHTER CARD" or "FIGHTER CARD"
	local card = UGCosmetics.CardById[data.Card] or UGCosmetics.CardById[UGCosmetics.DefaultCard]

	-- the card: its background, trim and pattern
	local face = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(640, 360), BackgroundColor3 = card.Bottom, BackgroundTransparency = 0, ClipsDescendants = true, Parent = ui.CardHolder }, { UIKit.Corner(14), UIKit.Stroke(card.Trim, 3, 0) })
	-- (the two-tone: the top colour fading down into the bottom one)
	local glowTop = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = card.Top, BackgroundTransparency = 0, BorderSizePixel = 0, Parent = face }, { UIKit.Corner(14) })
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new(0, 1)
	gradient.Rotation = 90
	gradient.Parent = glowTop
	cardPattern(face, card)

	-- the portrait: their Nightmare, turning
	local view = UIKit.New("ViewportFrame", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(230, 328), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, Ambient = Color3.fromRGB(170, 170, 180), LightColor = Color3.fromRGB(255, 245, 230), LightDirection = Vector3.new(-1, -1, -1), Parent = face }, { UIKit.Corner(10), UIKit.Stroke(card.Trim, 2, 0.3) })
	local source = portraitOf(data.UserId)
	local clone = nil
	if source then
		local ok, result = pcall(function()
			source.Archivable = true
			return source:Clone()
		end)
		clone = ok and result or nil
	end
	if clone then
		for _, d in clone:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		local cam = Instance.new("Camera")
		cam.FieldOfView = 35
		cam.Parent = view
		view.CurrentCamera = cam
		clone.Parent = view
		clone:PivotTo(CFrame.new())
		local size = clone:GetExtentsSize()
		local distance = math.max(size.Y, size.X) * 1.9 + 3
		cam.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.08, -distance), Vector3.new(0, size.Y * 0.05, 0))
		local started = os.clock()
		ui.CardSpin = game:GetService("RunService").RenderStepped:Connect(function()
			local t = os.clock() - started
			clone:PivotTo(CFrame.Angles(0, t * 0.6, 0) * CFrame.new(0, math.sin(t * 2) * 0.15, 0))
		end)
	else
		UIKit.Label({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.SubText, MaxTextSize = 13, Text = "(their Nightmare isn't nearby)", Parent = view })
	end

	-- the words
	local right = UIKit.New("Frame", { Position = UDim2.fromOffset(262, 16), Size = UDim2.new(1, -278, 1, -32), BackgroundTransparency = 1, Parent = face })
	local function line(y: number, h: number, text: string, color: Color3, size: number, font)
		UIKit.Label({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), Text = text, TextColor3 = color, MaxTextSize = size, Font = font, TextStrokeTransparency = 0.4, Parent = right })
	end
	line(0, 44, string.upper(data.Name or "?"), Color3.new(1, 1, 1), 40, UIKit.FontDisplay)
	line(44, 22, ("with %s"):format(string.upper(data.Nightmare or "their Nightmare")), C.SubText, 16)
	line(68, 24, data.Title and ("★ " .. data.Title) or "", data.TitleColor or GOLD, 18)
	line(96, 26, data.Division and ("%s  ·  %d"):format(data.Division, data.Rating or 0) or "UNRANKED", data.DivisionColor or C.Text, 22, UIKit.FontDisplay)
	line(132, 30, ("%d  –  %d  –  %d"):format(data.Wins, data.Losses, data.Draws), Color3.new(1, 1, 1), 28, UIKit.FontDisplay)
	line(162, 18, "WINS  –  LOSSES  –  DRAWS", C.SubText, 12)
	line(190, 22, ("KNOCKOUTS %d   ·   TKOs %d   ·   FIGHTS %d"):format(data.KOs, data.TKOs, data.Fights), C.Text, 16)
	line(216, 22, ("TOURNAMENTS WON %d   ·   CHAMPION'S CHALLENGE %d / 5"):format(data.TournamentWins, data.ChallengeBest), card.Trim, 15)
	if data.VsYou then
		line(246, 22, ("AGAINST YOU  %d – %d – %d"):format(data.VsYou.W, data.VsYou.L, data.VsYou.D), RGB(255, 120, 140), 16)
	end
	line(300, 20, ("— %s —"):format(card.Name), card.Trim, 13)

	-- your own card: pick its background (earned, or bought with coins)
	if mine then
		local profile = controllers.ClientState.Profile
		for order, def in UGCosmetics.Cards do
			local unlocked, have, need = UGCosmetics.Progress(def, profile)
			local isOn = def.Id == card.Id
			local tile = UIKit.New("Frame", { LayoutOrder = order, Size = UDim2.fromOffset(150, 120), BackgroundColor3 = def.Bottom, Parent = ui.CardPicker }, { UIKit.Corner(8), UIKit.Stroke(isOn and GOLD or def.Trim, isOn and 3 or 1, isOn and 0 or 0.4) })
			UIKit.Label({ Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 22), Text = def.Name, TextColor3 = def.Trim, MaxTextSize = 14, Parent = tile })
			UIKit.Label({ Position = UDim2.fromOffset(8, 28), Size = UDim2.new(1, -16, 0, 44), Text = unlocked and def.Desc or ("🔒 %s (%d/%d)"):format(def.Unlock.Text, have, need), TextColor3 = C.SubText, Font = UIKit.FontBody, MaxTextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = tile })
			local text, action = nil, nil
			if isOn then
				text = "✓ ON YOUR CARD"
			elseif unlocked then
				text, action = "USE", "UGCosmetic"
			elseif def.Price then
				text, action = ("BUY  %d"):format(def.Price), "UGBuy"
			end
			-- (a background you can buy: coins on the left, Robux on the right)
			local product = action == "UGBuy" and robuxFor("Card", def.Id) or nil
			if product then
				UIKit.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -6), Size = UDim2.new(0.5, -9, 0, 30), Text = ("R$ %d"):format(product.Price), MaxTextSize = 13, BackgroundColor3 = RGB(30, 120, 60), Parent = tile }, function()
					ui.CardMessage.Text = ""
					buyWithRobux(product)
				end)
				text = ("🪙 %d"):format(def.Price)
			end
			if text then
				UIKit.Button({ AnchorPoint = Vector2.new(product and 0 or 0.5, 1), Position = product and UDim2.new(0, 6, 1, -6) or UDim2.new(0.5, 0, 1, -6), Size = product and UDim2.new(0.5, -9, 0, 30) or UDim2.new(1, -16, 0, 30), Text = text, MaxTextSize = 13, BackgroundColor3 = action == "UGBuy" and RGB(120, 90, 20) or C.PanelLight, Parent = tile }, function()
					if not action then
						return
					end
					local reply = controllers.PvPController:Request(action, "Card", def.Id)
					if reply and reply.Ok then
						task.delay(0.4, function()
							self:OpenCard(nil)
						end)
					else
						ui.CardMessage.Text = reply and reply.Error or "Couldn't change that."
					end
				end)
			end
		end
	end
	ui.Card.Enabled = true
end

-- A fight is starting: the station panels get out of the way.
function DistrictController:CloseAll()
	for _, gui in { ui.Duel, ui.Stats, ui.Locker, ui.Watch, ui.Tourney, ui.Champion, ui.Card } do
		if gui then
			gui.Enabled = false
		end
	end
end

function DistrictController:Start()
	startScreens()
	-- A Robux purchase is granted by the server whenever Roblox confirms it: once the profile
	-- shows it, redraw whichever of the locker / your card is open.
	controllers.ClientState.Changed:Connect(function(profile)
		local owned = awaitingRobux and profile and profile.Underground and profile.Underground.Owned
		if not (owned and owned[awaitingRobux]) then
			return
		end
		awaitingRobux = nil
		if ui.Locker and ui.Locker.Enabled then
			self:OpenLocker()
		end
		if ui.Card and ui.Card.Enabled and ui.CardMine then
			self:OpenCard(nil)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "UGPrivateDuel" then
			self:OpenDuel()
		elseif prompt.Name == "UGStats" then
			self:OpenStats()
		elseif prompt.Name == "UGSpectate" then
			self:OpenWatch()
		elseif prompt.Name == "UGTourney" then
			self:OpenTourney()
		elseif prompt.Name == "UGChampion" then
			self:OpenChampion()
		end
	end)
end

return DistrictController
