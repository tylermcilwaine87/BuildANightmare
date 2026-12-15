--[[
	UGQueueController  (ModuleScript)
	Location: StarterPlayer/StarterPlayerScripts/Client/Controllers/UGQueueController

	NIGHTMARE UNDERGROUND — THE QUEUE SCREEN and MATCH FOUND (UndergroundService; DuelEvent
	"UGQueue", "UGFound", "UGFoundReady", "UGFoundClosed").

	THE QUEUE SCREEN, while you search: your Nightmare turning, its name and style; your division,
	rating and how far through it you are (or your placements); wins, losses, win rate, streak;
	the mode; how long you've searched; how many are searching (real numbers only: this server's
	queue, and other servers' only when the server knows them); the ranked search window as it
	widens; the estimated wait (only when the server has real waits to go on, else nothing).
	CANCEL, CHANGE NIGHTMARE (the saved Nightmare you'll lead with), MINIMISE (keep searching:
	the pill at the top of the screen, UndergroundController, brings it back).

	MATCH FOUND: the two fighters side by side, your record against them if you've met, a
	ready-up clock, ACCEPT / DECLINE, a lamp under each fighter that lights when they accept.
	Both accept: GET READY, and DuelService takes it from there (the arena, the entrances).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UGRank = require(Shared:WaitForChild("UGRankDefinitions"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local UGQueueController = {}

local localPlayer = Players.LocalPlayer
local C = UIKit.Colors
local RGB = Color3.fromRGB
local RED, BLUE, GOLD, STEEL = RGB(255, 60, 70), RGB(80, 150, 255), RGB(255, 205, 90), RGB(18, 16, 20)
local GREEN = RGB(90, 210, 110)
local KIND = {
	Ranked = { Title = "RANKED 1V1", Color = GOLD },
	Casual = { Title = "CASUAL 1V1", Color = RED },
}
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right

local controllers
local ui = {}
local queue = nil -- the last "UGQueue" while searching (nil: not searching)
local minimised = false
local pillSecond = -1 -- (the pill's clock, last second shown)
local found = nil -- the MATCH FOUND on screen
local spinning = {} -- [portrait clone] = when it started turning

function UGQueueController:Init(registry)
	controllers = registry
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

------------------------------------------------------------------------------------------
-- Portraits: a fighter's Nightmare, turning, in a viewport
------------------------------------------------------------------------------------------
local function nightmareOf(userId: number): Model?
	for _, model in CollectionService:GetTagged("Nightmare") do
		if model:GetAttribute("OwnerUserId") == userId and model.Parent then
			return model
		end
	end
	return nil
end

-- Puts `userId`'s Nightmare in `view`; returns the body it was copied from (nil: not nearby,
-- a fighter in another server).
local function portrait(view: ViewportFrame, userId: number): Model?
	for _, child in view:GetChildren() do
		if not child:IsA("UICorner") and not child:IsA("UIStroke") then
			spinning[child] = nil
			child:Destroy()
		end
	end
	local source = nightmareOf(userId)
	local clone = nil
	if source then
		local ok, result = pcall(function()
			source.Archivable = true
			return source:Clone()
		end)
		clone = ok and result or nil
	end
	if not clone then
		UIKit.Label({ Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, TextColor3 = C.SubText, MaxTextSize = 13, Text = "(their Nightmare isn't in this server)", TextWrapped = true, Parent = view })
		return nil
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") then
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
	spinning[clone] = os.clock()
	return source
end

------------------------------------------------------------------------------------------
-- The queue screen
------------------------------------------------------------------------------------------
local function statBox(parent: Instance, x: number, caption: string)
	local box = UIKit.New("Frame", { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(108, 56), BackgroundColor3 = RGB(10, 9, 12), BackgroundTransparency = 0.25, Parent = parent }, { UIKit.Corner(6) })
	local value = UIKit.Label({ Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 30), Font = UIKit.FontPunch, TextXAlignment = CENTER, TextColor3 = C.Text, MaxTextSize = 28, Parent = box })
	UIKit.Label({ Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 14), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.SubText, MaxTextSize = 11, Text = caption, Parent = box })
	return value
end

local function buildScreen()
	local gui = UIKit.New("ScreenGui", { Name = "UGQueueGui", ResetOnSpawn = false, DisplayOrder = 24, Enabled = false, Parent = localPlayer:WaitForChild("PlayerGui") })
	ui.Gui = gui
	local frame = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromOffset(820, 470), BackgroundColor3 = STEEL, BackgroundTransparency = 0.04, Parent = gui }, { UIKit.Corner(10), UIKit.Stroke(RED, 2, 0.1) })
	UIKit.AutoScale(frame)
	ui.Screen = frame
	ui.ScreenStroke = frame:FindFirstChildOfClass("UIStroke")
	ui.Mode = UIKit.Label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 42), Font = UIKit.FontDisplay, TextColor3 = RED, MaxTextSize = 38, Text = "CASUAL 1V1", Parent = frame })
	UIKit.Label({ Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 18), Font = UIKit.FontSmall, TextColor3 = C.SubText, MaxTextSize = 12,
		Text = ("NIGHTMARE UNDERGROUND  ·  1V1  ·  BEST OF %d  ·  YOU ARE YOUR NIGHTMARE"):format(Config.Underground.BestOf), Parent = frame })

	-- LEFT: your Nightmare
	local left = UIKit.New("Frame", { Position = UDim2.fromOffset(20, 80), Size = UDim2.fromOffset(300, 370), BackgroundColor3 = RGB(8, 7, 10), BackgroundTransparency = 0.15, Parent = frame }, { UIKit.Corner(8), UIKit.Stroke(RGB(70, 60, 70), 1, 0.3) })
	ui.View = UIKit.New("ViewportFrame", { Size = UDim2.new(1, 0, 1, -66), BackgroundTransparency = 1, Ambient = RGB(170, 170, 180), LightColor = RGB(255, 245, 230), LightDirection = Vector3.new(-1, -1, -1), Parent = left })
	ui.NmName = UIKit.Label({ Position = UDim2.new(0, 10, 1, -64), Size = UDim2.new(1, -20, 0, 32), Font = UIKit.FontDisplay, TextColor3 = C.Text, TextXAlignment = CENTER, MaxTextSize = 28, Parent = left })
	ui.NmStyle = UIKit.Label({ Position = UDim2.new(0, 10, 1, -30), Size = UDim2.new(1, -20, 0, 20), Font = UIKit.FontSmall, TextColor3 = C.SubText, TextXAlignment = CENTER, MaxTextSize = 13, Parent = left })

	-- RIGHT: you, and the search
	local right = UIKit.New("Frame", { Position = UDim2.fromOffset(336, 80), Size = UDim2.fromOffset(464, 370), BackgroundTransparency = 1, Parent = frame })
	ui.Right = right
	ui.Name = UIKit.Label({ Size = UDim2.new(1, 0, 0, 30), Font = UIKit.FontDisplay, TextColor3 = C.Text, MaxTextSize = 28, Parent = right })
	ui.Title = UIKit.Label({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 18), Font = UIKit.FontSmall, TextColor3 = GOLD, MaxTextSize = 13, Parent = right })
	local division = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 74), BackgroundColor3 = RGB(10, 9, 12), BackgroundTransparency = 0.25, Parent = right }, { UIKit.Corner(6) })
	ui.Division = UIKit.Label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.6, 0, 0, 30), Font = UIKit.FontDisplay, MaxTextSize = 28, Parent = division })
	ui.Rating = UIKit.Label({ Position = UDim2.new(0.6, 0, 0, 10), Size = UDim2.new(0.4, -12, 0, 24), Font = UIKit.FontSmall, TextXAlignment = RIGHT, TextColor3 = C.Text, MaxTextSize = 18, Parent = division })
	ui.DivBar = UIKit.Bar({ Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 10), Color = GOLD, Parent = division })
	ui.DivBar.Label.Visible = false -- (the note under it says how far)
	ui.DivNote = UIKit.Label({ Position = UDim2.fromOffset(12, 55), Size = UDim2.new(1, -24, 0, 15), Font = UIKit.FontSmall, TextColor3 = C.SubText, MaxTextSize = 11, Parent = division })
	local record = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Parent = right })
	ui.Wins = statBox(record, 0, "WINS")
	ui.Losses = statBox(record, 118, "LOSSES")
	ui.WinRate = statBox(record, 236, "WIN RATE")
	ui.Streak = statBox(record, 354, "WIN STREAK")

	local status = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 200), Size = UDim2.new(1, 0, 0, 112), BackgroundColor3 = RGB(10, 9, 12), BackgroundTransparency = 0.15, Parent = right }, { UIKit.Corner(6), UIKit.Stroke(RED, 1, 0.3) })
	ui.StatusStroke = status:FindFirstChildOfClass("UIStroke")
	ui.Status = UIKit.Label({ Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.7, 0, 0, 34), Font = UIKit.FontDisplay, TextColor3 = C.Text, MaxTextSize = 30, Text = "SEARCHING", Parent = status })
	ui.Timer = UIKit.Label({ Position = UDim2.new(0.6, 0, 0, 6), Size = UDim2.new(0.4, -14, 0, 34), Font = UIKit.FontPunch, TextXAlignment = RIGHT, TextColor3 = C.Text, MaxTextSize = 32, Parent = status })
	ui.Line1 = UIKit.Label({ Position = UDim2.fromOffset(14, 44), Size = UDim2.new(1, -28, 0, 18), Font = UIKit.FontBody, TextColor3 = C.Text, MaxTextSize = 13, Parent = status })
	ui.Line2 = UIKit.Label({ Position = UDim2.fromOffset(14, 64), Size = UDim2.new(1, -28, 0, 18), Font = UIKit.FontBody, TextColor3 = C.SubText, MaxTextSize = 13, Parent = status })
	ui.Line3 = UIKit.Label({ Position = UDim2.fromOffset(14, 84), Size = UDim2.new(1, -28, 0, 18), Font = UIKit.FontBody, TextColor3 = C.SubText, MaxTextSize = 13, Parent = status })

	UIKit.Button({ Position = UDim2.fromOffset(0, 324), Size = UDim2.fromOffset(140, 44), BackgroundColor3 = RGB(120, 30, 34), Text = "CANCEL", MaxTextSize = 18, Parent = right }, function()
		controllers.PvPController:Request("UGLeaveQueue")
	end)
	ui.ChangeButton = UIKit.Button({ Position = UDim2.fromOffset(150, 324), Size = UDim2.fromOffset(190, 44), BackgroundColor3 = RGB(46, 56, 90), Text = "CHANGE NIGHTMARE", MaxTextSize = 16, Parent = right }, function()
		UGQueueController:ShowBuilds(not (ui.Builds and ui.Builds.Visible))
	end)
	UIKit.Button({ Position = UDim2.fromOffset(350, 324), Size = UDim2.fromOffset(114, 44), BackgroundColor3 = RGB(50, 46, 50), Text = "MINIMISE", MaxTextSize = 15, Parent = right }, function()
		UGQueueController:Minimise()
	end)

	-- CHANGE NIGHTMARE: your saved Nightmares over the right-hand side
	local builds = UIKit.New("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 316), BackgroundColor3 = STEEL, BackgroundTransparency = 0.02, Visible = false, ZIndex = 5, Parent = right }, { UIKit.Corner(6), UIKit.Stroke(RGB(120, 140, 220), 1, 0.2) })
	ui.Builds = builds
	UIKit.Label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 26), Font = UIKit.FontDisplay, TextColor3 = RGB(150, 180, 255), MaxTextSize = 24, Text = "LEAD WITH WHICH NIGHTMARE?", ZIndex = 5, Parent = builds })
	ui.BuildList = UIKit.New("ScrollingFrame", { Position = UDim2.fromOffset(10, 38), Size = UDim2.new(1, -20, 1, -68), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 5, Parent = builds }, { UIKit.List(5) })
	ui.BuildNote = UIKit.Label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -6), Size = UDim2.new(1, -24, 0, 20), Font = UIKit.FontBody, TextColor3 = C.SubText, MaxTextSize = 12, ZIndex = 5,
		Text = "You can still pick before every round once the fight starts.", Parent = builds })
end

function UGQueueController:IsOpen(): boolean
	return ui.Gui ~= nil and ui.Gui.Enabled
end

function UGQueueController:Open()
	if not queue then
		return
	end
	if not ui.Gui then
		buildScreen()
	end
	minimised = false
	ui.Builds.Visible = false
	ui.Gui.Enabled = true
	self:Refresh()
	controllers.UndergroundController:SetQueue(queue) -- (the pill steps aside)
end

function UGQueueController:Minimise()
	minimised = true
	pillSecond = -1
	if ui.Gui then
		ui.Gui.Enabled = false
	end
	if queue then
		controllers.UndergroundController:SetQueue(queue) -- (the pill: click it to come back)
	end
end

local function close()
	if ui.Gui then
		ui.Gui.Enabled = false
	end
	for clone in spinning do
		if clone:IsDescendantOf(ui.View or game) then
			spinning[clone] = nil
		end
	end
end

-- Fill the screen from the last "UGQueue".
function UGQueueController:Refresh()
	if not ui.Gui or not queue then
		return
	end
	local kind = KIND[queue.Kind] or KIND.Casual
	ui.Mode.Text = kind.Title
	ui.Mode.TextColor3 = kind.Color
	ui.ScreenStroke.Color = kind.Color
	ui.StatusStroke.Color = kind.Color
	local me = queue.Me or {}
	-- your Nightmare (again when it changes: CHANGE NIGHTMARE respawns it)
	local body = nightmareOf(localPlayer.UserId)
	if body ~= ui.PortraitSource or not body then
		ui.PortraitSource = portrait(ui.View, localPlayer.UserId)
	end
	ui.NmName.Text = string.upper(me.Nightmare or "?")
	ui.NmStyle.Text = string.upper(me.Archetype or "") .. (me.Power and ("  ·  POWER %d"):format(me.Power) or "")
	ui.Name.Text = string.upper(me.Name or localPlayer.DisplayName)
	ui.Title.Text = me.Title and ("★ " .. me.Title) or ""
	if me.TitleColor then
		ui.Title.TextColor3 = me.TitleColor
	end
	ui.Division.Text = string.upper(me.Division or "UNRANKED")
	ui.Division.TextColor3 = me.DivisionColor or C.Text
	ui.Rating.Text = ("RATING %d"):format(me.Rating or 0)
	if (me.Placements or 0) > 0 then
		UIKit.SetBar(ui.DivBar, 0, 1)
		ui.DivNote.Text = ("PLACEMENTS: %d ranked fight%s to go before your division shows"):format(me.Placements, me.Placements == 1 and "" or "s")
	else
		UIKit.SetBar(ui.DivBar, me.Progress or 0, 1)
		local _, nextDivision = UGRank.Progress(me.Rating or 0, nil)
		ui.DivNote.Text = nextDivision and ("%d to %s"):format(math.max(0, nextDivision.Min - (me.Rating or 0)), string.upper(nextDivision.Name)) or "THE TOP DIVISION"
	end
	ui.Wins.Text = tostring(me.Wins or 0)
	ui.Losses.Text = tostring(me.Losses or 0)
	ui.WinRate.Text = me.WinRate and (me.WinRate .. "%") or "—"
	ui.Streak.Text = tostring(me.Streak or 0)
	-- the search: real numbers only
	local here = queue.Waiting or 1
	local line = here == 1 and "Only you searching in this server" or ("%d searching in this server (you included)"):format(here)
	if queue.Elsewhere then
		line ..= ("  ·  %d in other servers"):format(queue.Elsewhere)
	end
	ui.Line1.Text = line
	if queue.Estimate then
		local wait = queue.Estimate < 10 and "under 10 seconds" or ("about " .. clock(queue.Estimate))
		ui.Line3.Text = ("ESTIMATED WAIT  %s  (from recent fights found here)"):format(wait)
	else
		ui.Line3.Text = ""
	end
end

-- Every frame while searching: the clock, the dots, the ranked window widening (minimised:
-- just the pill's clock, once a second).
local function tick()
	if not queue then
		return
	end
	local waited = Workspace:GetServerTimeNow() - (queue.Since or Workspace:GetServerTimeNow())
	if not ui.Gui or not ui.Gui.Enabled then
		local second = math.max(0, math.floor(waited))
		if minimised and second ~= pillSecond then
			pillSecond = second
			controllers.UndergroundController:SetQueue(queue, second)
		end
		return
	end
	ui.Timer.Text = clock(waited)
	ui.Status.Text = "SEARCHING" .. string.rep(".", 1 + math.floor(os.clock() * 2) % 3)
	if queue.Kind == "Ranked" then
		ui.Line2.Text = ("SEARCH RANGE  ±%d rating  (it widens the longer you wait)"):format(math.floor(UGRank.SearchRange(waited)))
	else
		ui.Line2.Text = "CASUAL: no rating on the line. The first fighter free is your opponent."
	end
end

-- CHANGE NIGHTMARE
function UGQueueController:ShowBuilds(show: boolean)
	if not ui.Builds then
		return
	end
	ui.Builds.Visible = show
	if not show then
		return
	end
	for _, child in ui.BuildList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local result = controllers.PvPController:Request("UGQueueBuilds")
	if not result.Ok then
		ui.BuildNote.Text = result.Error or "Couldn't load your Nightmares."
		return
	end
	for _, build in result.Builds or {} do
		local active = build.Index == result.Active
		local row = UIKit.Button({ Size = UDim2.new(1, -8, 0, 40), BackgroundColor3 = active and RGB(40, 70, 50) or (build.Legal and RGB(40, 40, 52) or RGB(36, 30, 30)), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 5,
			Text = ("%s%s  ·  %s  ·  POWER %d%s"):format(active and "✓ " or "", string.upper(build.Name or "?"), string.upper(build.Archetype or ""), build.Power or 0, build.Legal and "" or "  ·  OVER THE PVP BUDGET"),
			TextColor3 = build.Legal and C.Text or C.SubText, Parent = ui.BuildList }, function()
			if not build.Legal or active then
				return
			end
			local set = controllers.PvPController:Request("UGQueueBuild", build.Index)
			if set.Ok then
				ui.Builds.Visible = false
			else
				ui.BuildNote.Text = set.Error or "Couldn't switch."
			end
		end)
		row.AutoButtonColor = false
	end
end

-- DuelEvent "UGQueue"
function UGQueueController:SetQueue(data)
	if type(data) ~= "table" then
		return
	end
	if data.Searching then
		local fresh = queue == nil
		queue = data
		pillSecond = -1 -- (the pill was just redrawn without its clock: put it back next frame)
		if fresh and not minimised then
			self:Open() -- (you just started searching)
		elseif ui.Gui and ui.Gui.Enabled then
			self:Refresh()
		end
	else
		queue = nil
		minimised = false
		close()
	end
end

------------------------------------------------------------------------------------------
-- MATCH FOUND
------------------------------------------------------------------------------------------
local function fighterCard(parent: Instance, x: number, color: Color3, heading: string)
	local card = UIKit.New("Frame", { Position = UDim2.fromOffset(x, 116), Size = UDim2.fromOffset(380, 300), BackgroundColor3 = RGB(12, 10, 14), BackgroundTransparency = 0.08, Parent = parent }, { UIKit.Corner(10), UIKit.Stroke(color, 3, 0) })
	local c = {}
	UIKit.Label({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 20), Font = UIKit.FontSmall, TextColor3 = color, MaxTextSize = 14, Text = heading, Parent = card })
	c.View = UIKit.New("ViewportFrame", { Position = UDim2.fromOffset(12, 34), Size = UDim2.fromOffset(150, 220), BackgroundColor3 = RGB(0, 0, 0), BackgroundTransparency = 0.55, Ambient = RGB(170, 170, 180), LightColor = RGB(255, 245, 230), LightDirection = Vector3.new(-1, -1, -1), Parent = card }, { UIKit.Corner(8), UIKit.Stroke(color, 1, 0.4) })
	local x0 = 174
	c.Name = UIKit.Label({ Position = UDim2.fromOffset(x0, 34), Size = UDim2.new(1, -x0 - 12, 0, 32), Font = UIKit.FontDisplay, TextColor3 = C.Text, MaxTextSize = 28, Parent = card })
	c.Title = UIKit.Label({ Position = UDim2.fromOffset(x0, 66), Size = UDim2.new(1, -x0 - 12, 0, 16), Font = UIKit.FontSmall, TextColor3 = GOLD, MaxTextSize = 12, Parent = card })
	c.Nightmare = UIKit.Label({ Position = UDim2.fromOffset(x0, 88), Size = UDim2.new(1, -x0 - 12, 0, 22), Font = UIKit.FontSmall, TextColor3 = C.Text, MaxTextSize = 16, Parent = card })
	c.Style = UIKit.Label({ Position = UDim2.fromOffset(x0, 110), Size = UDim2.new(1, -x0 - 12, 0, 16), Font = UIKit.FontSmall, TextColor3 = C.SubText, MaxTextSize = 12, Parent = card })
	c.Division = UIKit.Label({ Position = UDim2.fromOffset(x0, 138), Size = UDim2.new(1, -x0 - 12, 0, 26), Font = UIKit.FontDisplay, MaxTextSize = 24, Parent = card })
	c.Rating = UIKit.Label({ Position = UDim2.fromOffset(x0, 164), Size = UDim2.new(1, -x0 - 12, 0, 16), Font = UIKit.FontSmall, TextColor3 = C.SubText, MaxTextSize = 12, Parent = card })
	c.Record = UIKit.Label({ Position = UDim2.fromOffset(x0, 190), Size = UDim2.new(1, -x0 - 12, 0, 26), Font = UIKit.FontPunch, TextColor3 = C.Text, MaxTextSize = 24, Parent = card })
	c.Rate = UIKit.Label({ Position = UDim2.fromOffset(x0, 218), Size = UDim2.new(1, -x0 - 12, 0, 16), Font = UIKit.FontSmall, TextColor3 = C.SubText, MaxTextSize = 12, Parent = card })
	c.Lamp = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -38), Size = UDim2.fromOffset(200, 28), BackgroundColor3 = RGB(40, 36, 40), Parent = card }, { UIKit.Corner(14) })
	c.LampText = UIKit.Label({ Size = UDim2.fromScale(1, 1), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.SubText, MaxTextSize = 14, Text = "NOT READY", Parent = c.Lamp })
	return c
end

local function buildFound()
	local gui = UIKit.New("ScreenGui", { Name = "UGFoundGui", ResetOnSpawn = false, DisplayOrder = 40, IgnoreGuiInset = true, Enabled = false, Parent = localPlayer:WaitForChild("PlayerGui") })
	ui.Found = gui
	ui.FoundShade = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = gui })
	local frame = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 560), BackgroundTransparency = 1, Parent = gui })
	UIKit.AutoScale(frame)
	ui.FoundTitle = UIKit.Label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, 0, 0, 78), Font = UIKit.FontDisplay, TextXAlignment = CENTER, TextColor3 = GOLD, TextStrokeTransparency = 0.1, MaxTextSize = 76, Text = "MATCH FOUND", Parent = frame })
	ui.FoundScale = UIKit.New("UIScale", { Parent = ui.FoundTitle })
	ui.FoundKind = UIKit.Label({ Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 24), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.Text, MaxTextSize = 17, Parent = frame })
	ui.FoundYou = fighterCard(frame, 40, RED, "YOU  ·  RED CORNER")
	ui.FoundThem = fighterCard(frame, 480, BLUE, "YOUR OPPONENT  ·  BLUE CORNER")
	ui.FoundVs = UIKit.Label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 220), Size = UDim2.fromOffset(80, 60), Font = UIKit.FontPunch, TextXAlignment = CENTER, TextColor3 = GOLD, TextStrokeTransparency = 0.1, MaxTextSize = 56, Text = "VS", Parent = frame })
	ui.FoundRival = UIKit.Label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 422), Size = UDim2.new(1, 0, 0, 20), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = RGB(255, 150, 120), MaxTextSize = 15, Parent = frame })
	ui.FoundBar = UIKit.Bar({ Position = UDim2.new(0.5, -300, 0, 448), Size = UDim2.fromOffset(600, 10), Color = GOLD, Parent = frame })
	ui.FoundBar.Label.Visible = false
	ui.FoundClock = UIKit.Label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 458), Size = UDim2.fromOffset(200, 18), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.SubText, MaxTextSize = 13, Parent = frame })
	ui.Accept = UIKit.Button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -10, 0, 482), Size = UDim2.fromOffset(240, 54), BackgroundColor3 = RGB(40, 130, 60), Text = "ACCEPT", MaxTextSize = 26, Parent = frame }, function()
		UGQueueController:Answer(true)
	end)
	ui.Decline = UIKit.Button({ Position = UDim2.new(0.5, 10, 0, 482), Size = UDim2.fromOffset(180, 54), BackgroundColor3 = RGB(70, 40, 40), Text = "DECLINE", MaxTextSize = 20, Parent = frame }, function()
		UGQueueController:Answer(false)
	end)
	ui.FoundNote = UIKit.Label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 540), Size = UDim2.new(0.8, 0, 0, 34), Font = UIKit.FontBody, TextXAlignment = CENTER, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextColor3 = C.SubText, MaxTextSize = 13, Parent = frame })
	ui.Flash = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = gui })
end

local function fillCard(c, card, userId: number)
	card = card or {}
	portrait(c.View, userId)
	c.Name.Text = string.upper(card.Name or "?")
	c.Title.Text = card.Title and ("★ " .. card.Title) or ""
	if card.TitleColor then
		c.Title.TextColor3 = card.TitleColor
	end
	c.Nightmare.Text = "with " .. string.upper(card.Nightmare or "?")
	c.Style.Text = string.upper(card.Archetype or "") .. (card.Power and ("  ·  POWER %d"):format(card.Power) or "")
	c.Division.Text = string.upper(card.Division or "")
	c.Division.TextColor3 = card.DivisionColor or C.Text
	c.Rating.Text = ("RATING %d"):format(card.Rating or 0)
	c.Record.Text = ("%d - %d - %d"):format(card.Wins or 0, card.Losses or 0, card.Draws or 0)
	c.Rate.Text = (card.WinRate and (card.WinRate .. "% WINS") or "FIRST FIGHTS") .. ((card.Streak or 0) >= 2 and ("  ·  %d IN A ROW"):format(card.Streak) or "")
	c.Lamp.BackgroundColor3 = RGB(40, 36, 40)
	c.LampText.Text = "NOT READY"
	c.LampText.TextColor3 = C.SubText
end

local function lamp(c, ready: boolean)
	c.Lamp.BackgroundColor3 = ready and GREEN or RGB(40, 36, 40)
	c.LampText.Text = ready and "READY" or "NOT READY"
	c.LampText.TextColor3 = ready and RGB(10, 30, 12) or C.SubText
end

-- DuelEvent "UGFound"
function UGQueueController:Found(data)
	if type(data) ~= "table" then
		return
	end
	if not ui.Found then
		buildFound()
	end
	found = { Id = data.Id, EndsAt = data.EndsAt or (Workspace:GetServerTimeNow() + (data.Time or 10)), Time = data.Time or 10, Answered = nil, Closed = false }
	queue = nil
	close()
	controllers.UndergroundController:SetQueue({ Searching = false })
	local kind = KIND[data.Kind] or KIND.Casual
	ui.FoundKind.Text = ("%s  ·  BEST OF %d"):format(kind.Title, Config.Underground.BestOf)
	ui.FoundKind.TextColor3 = kind.Color
	ui.FoundTitle.Text = "MATCH FOUND"
	ui.FoundTitle.TextColor3 = GOLD
	fillCard(ui.FoundYou, data.You, localPlayer.UserId)
	fillCard(ui.FoundThem, data.Them, data.Them and data.Them.UserId or 0)
	local rival = data.Rival
	ui.FoundRival.Text = rival and ("YOU'VE MET BEFORE  ·  YOUR RECORD AGAINST THEM  %d - %d - %d"):format(rival.W or 0, rival.L or 0, rival.D or 0) or ""
	ui.FoundNote.Text = ("Accept to fight. Turning it down takes you out of the queue for %ds."):format(Config.Underground.Ready.DeclineLockout)
	if data.Elsewhere then
		ui.FoundNote.Text ..= "  They're in another server: you'll both go to an arena server, then come back."
	end
	ui.FoundNote.TextColor3 = C.SubText
	ui.Accept.Visible, ui.Decline.Visible = true, true
	ui.Accept.Text = "ACCEPT"
	ui.Found.Enabled = true
	-- the reveal: a white flash, the title punching in, the shade coming down
	ui.Flash.BackgroundTransparency = 0.2
	TweenService:Create(ui.Flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	ui.FoundScale.Scale = 1.6
	TweenService:Create(ui.FoundScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	ui.FoundShade.BackgroundTransparency = 1
	TweenService:Create(ui.FoundShade, TweenInfo.new(0.3), { BackgroundTransparency = 0.3 }):Play()
	controllers.AudioController:Play("RevealEpic")
end

function UGQueueController:Answer(accept: boolean)
	if not found or found.Answered ~= nil or found.Closed then
		return
	end
	found.Answered = accept
	ui.Accept.Text = accept and "ACCEPTED ✓" or "ACCEPT"
	ui.Decline.Visible = not accept
	if accept then
		lamp(ui.FoundYou, true)
		ui.FoundNote.Text = "Waiting for your opponent..."
	end
	local result = controllers.PvPController:Request("UGReady", found.Id, accept)
	if not result.Ok and found and not found.Closed then
		ui.FoundNote.Text = result.Error or "That match has gone."
		ui.FoundNote.TextColor3 = C.Warn
	end
end

-- DuelEvent "UGFoundReady": how many have accepted
function UGQueueController:FoundReady(data)
	if not found or type(data) ~= "table" or data.Id ~= found.Id then
		return
	end
	local mine = data.You == true
	lamp(ui.FoundYou, mine)
	lamp(ui.FoundThem, (data.Ready or 0) - (mine and 1 or 0) >= 1)
	if not mine and (data.Ready or 0) >= 1 then
		ui.FoundNote.Text = "Your opponent is ready."
	end
end

-- DuelEvent "UGFoundClosed"
function UGQueueController:FoundClosed(data)
	if not found or type(data) ~= "table" or data.Id ~= found.Id then
		return
	end
	found.Closed = true
	ui.Accept.Visible, ui.Decline.Visible = false, false
	local id = found.Id
	if data.Go then
		lamp(ui.FoundYou, true)
		lamp(ui.FoundThem, true)
		ui.FoundTitle.Text = "GET READY"
		ui.FoundScale.Scale = 1.4
		TweenService:Create(ui.FoundScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		ui.FoundNote.Text = data.Elsewhere and "Travelling to the arena server..." or "Into the arena..."
		controllers.AudioController:Play("DuelBell")
	else
		ui.FoundTitle.Text = "NO FIGHT"
		ui.FoundTitle.TextColor3 = C.SubText
		ui.FoundNote.Text = data.Text or "The match didn't happen."
		ui.FoundNote.TextColor3 = C.Warn
	end
	task.delay(data.Go and (data.Elsewhere and 6 or 1.6) or 2.8, function()
		if found and found.Id == id then
			found = nil
			ui.Found.Enabled = false
		end
	end)
end

------------------------------------------------------------------------------------------
-- An arena server (UGMatchmakingService): you're here, waiting for the other fighter
------------------------------------------------------------------------------------------
local arrival = nil -- { Deadline (server time), Opponent }

-- DuelEvent "UGArrive": { Waiting, Opponent, Kind, Deadline } or { Done = true }
function UGQueueController:Arrive(data)
	if type(data) ~= "table" then
		return
	end
	if data.Done then
		arrival = nil
		if ui.Arrive then
			ui.Arrive.Enabled = false
		end
		return
	end
	if not ui.Arrive then
		local gui = UIKit.New("ScreenGui", { Name = "UGArriveGui", ResetOnSpawn = false, DisplayOrder = 39, IgnoreGuiInset = true, Parent = localPlayer:WaitForChild("PlayerGui") })
		UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = gui })
		local frame = UIKit.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(700, 200), BackgroundTransparency = 1, Parent = gui })
		UIKit.AutoScale(frame)
		UIKit.Label({ Size = UDim2.new(1, 0, 0, 70), Font = UIKit.FontDisplay, TextXAlignment = CENTER, TextColor3 = GOLD, TextStrokeTransparency = 0.1, MaxTextSize = 64, Text = "THE ARENA", Parent = frame })
		ui.ArriveKind = UIKit.Label({ Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 24), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.Text, MaxTextSize = 17, Parent = frame })
		ui.ArriveText = UIKit.Label({ Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 26), Font = UIKit.FontBody, TextXAlignment = CENTER, TextColor3 = C.Text, MaxTextSize = 19, Parent = frame })
		ui.ArriveClock = UIKit.Label({ Position = UDim2.fromOffset(0, 142), Size = UDim2.new(1, 0, 0, 20), Font = UIKit.FontSmall, TextXAlignment = CENTER, TextColor3 = C.SubText, MaxTextSize = 14, Parent = frame })
		ui.Arrive = gui
	end
	arrival = { Deadline = data.Deadline or (Workspace:GetServerTimeNow() + 60), Opponent = tostring(data.Opponent or "your opponent") }
	local kind = KIND[data.Kind] or { Title = "PRIVATE DUEL", Color = RGB(200, 120, 255) }
	ui.ArriveKind.Text = ("%s  ·  BEST OF %d  ·  AN ARENA SERVER OF YOUR OWN"):format(kind.Title, Config.Underground.BestOf)
	ui.ArriveKind.TextColor3 = kind.Color
	ui.ArriveText.Text = ("Waiting for %s to arrive..."):format(arrival.Opponent)
	ui.Arrive.Enabled = true
end

------------------------------------------------------------------------------------------
function UGQueueController:Start()
	RunService.RenderStepped:Connect(function()
		tick()
		-- the portraits turning
		for clone, started in spinning do
			if not clone.Parent then
				spinning[clone] = nil
			else
				local t = os.clock() - started
				clone:PivotTo(CFrame.Angles(0, t * 0.6, 0) * CFrame.new(0, math.sin(t * 2) * 0.15, 0))
			end
		end
		-- the arena server's arrival clock
		if arrival and ui.Arrive and ui.Arrive.Enabled then
			local left = math.max(0, arrival.Deadline - Workspace:GetServerTimeNow())
			ui.ArriveClock.Text = ("If they haven't arrived in %ds, no result: you go back to the hub."):format(math.ceil(left))
		end
		-- MATCH FOUND's clock
		if found and not found.Closed and ui.Found and ui.Found.Enabled then
			local left = math.max(0, found.EndsAt - Workspace:GetServerTimeNow())
			UIKit.SetBar(ui.FoundBar, left, found.Time)
			ui.FoundClock.Text = ("%d"):format(math.ceil(left))
		end
	end)
	-- (your Nightmare respawning on the queue screen: CHANGE NIGHTMARE)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if queue and ui.Gui and ui.Gui.Enabled and nightmareOf(localPlayer.UserId) ~= ui.PortraitSource then
				self:Refresh()
			end
		end
	end)
end

return UGQueueController
