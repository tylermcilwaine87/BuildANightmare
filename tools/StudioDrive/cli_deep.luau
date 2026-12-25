-- client: plays _G.CLIPS { { name, windup, duration }, ... } on _G.BODY one after another and prints, for each,
-- what went furthest under the gait floor (601), how far the body's middle moved in its worst frame, and
-- the lowest the hands' ends came at each Hit / Strike. Prints [DEEP]
local P = game.Players.LocalPlayer
local m = _G.BODY and workspace:FindFirstChild(_G.BODY, true)
if not m then -- (no name given: the player's own test body)
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
end
m = m or workspace:FindFirstChild("LabBoss", true)
local joint = m:FindFirstChild("Joint_Core", true)
local all, core = {}, m:FindFirstChild("Core_Root", true) or joint and joint.Part1
for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then table.insert(all, p) end end
local Outline = require(P.PlayerScripts.Client.Controllers.Outline) -- (each piece by its real outline)
local tips = {}
for _, p in all do tips[p] = Outline.Of(m, p) end
local function low(p)
	local c, y = p.CFrame, math.huge
	local a, b, d = c.RightVector.Y, c.UpVector.Y, -c.LookVector.Y
	for _, v in tips[p] do y = math.min(y, a * v.X + b * v.Y + d * v.Z) end
	return c.Position.Y + y - 601
end
task.spawn(function()
	for _, c in _G.CLIPS do
		m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, deep, jump, last = os.clock(), {}, 0, core.CFrame
		while os.clock() - t0 < c[3] + 0.2 do
			game:GetService("RunService").RenderStepped:Wait()
			jump = math.max(jump, (core.Position - last.Position).Magnitude); last = core.CFrame
			for _, p in all do local y = low(p) if y < math.min(-0.15, deep[p.Name] and deep[p.Name][1] or 0) then deep[p.Name] = { y, os.clock() - t0 } end end
		end
		local o = {}
		for n, d in deep do table.insert(o, string.format("%s %.2f@%.2f", n, d[1], d[2])) end
		print(string.format("[DEEP] %-15s jump %.2f under: %s", c[1], jump, #o > 0 and table.concat(o, ", ") or "nothing"))
	end
	print("[DEEP] done")
end)
