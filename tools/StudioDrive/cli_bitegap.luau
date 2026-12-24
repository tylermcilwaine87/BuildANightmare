-- client: at each blow that a bite or headbutt lands, where the head is against what it bites: how far the head's lowest
-- point is over the enemy's top, and how far short of it across the ground. [BITE] (with srv_playfight's ONE enemy)
local P = game.Players.LocalPlayer
local m for _, x in game:GetService("CollectionService"):GetTagged("Nightmare") do if x:GetAttribute("OwnerUserId") == P.UserId and x.PrimaryPart then m = x end end
local function span(p) local c, s = p.CFrame, p.Size return (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2 end
local acted = os.clock()
local c0 = m:GetAttributeChangedSignal("ActionSeq"):Connect(function() acted = os.clock() end)
local c1 = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback").OnClientEvent:Connect(function(kind, d)
	if kind ~= "Damage" or type(d) ~= "table" or not d.React or not d.Target or d.Target == m or d.Target == P.Character or not d.Target.PrimaryPart then return end
	game:GetService("RunService").PreRender:Wait()
	local face = m.PrimaryPart.CFrame
	local low, front = 99, -99
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 and p.Name:sub(1, 5) == "Head_" then
		low = math.min(low, p.Position.Y - span(p)) front = math.max(front, -face:PointToObjectSpace(p.Position).Z + math.min(p.Size.X, p.Size.Z) / 2)
	end end
	local top, near = -99, 99
	for _, p in d.Target:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "HumanoidRootPart" then
		top = math.max(top, p.Position.Y + span(p)) near = math.min(near, -face:PointToObjectSpace(p.Position).Z - math.min(p.Size.X, p.Size.Z) / 2)
	end end
	print(string.format("[BITE] %s@%.2f head %.2f over its top, %.2f short of it, chest %.2f up", tostring(m:GetAttribute("ActionName")), os.clock() - acted, low - top, near - front, m.PrimaryPart.Position.Y - 601))
end)
task.delay(_G.BITE_SECONDS or 40, function() c0:Disconnect() c1:Disconnect() end)
