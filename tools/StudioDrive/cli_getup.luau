-- client: through the next knockdown of _G.BODY (else the player's own body): the biggest one-frame jump of
-- each main piece as the ragdoll hands over to the get-up clip, and what goes deepest under the
-- gait floor (601), and when. (_G.GU_TIMES knockdowns in a row; _G.GU_LEAST, the least worth telling.) Prints [GU]
local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end
local Outline = require(P.PlayerScripts.Client.Controllers.Outline) -- (each piece by its real outline)
local tips = {}
local watch, all = {}, {}
for _, p in m:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 then table.insert(all, p) tips[p] = Outline.Of(m, p) end
	if p:IsA("BasePart") and (p.Name == "Torso" or p.Name == "Head" or p.Name:find("Core") or p.Name == "Pelvis") then table.insert(watch, p) end
end
task.spawn(function() for _ = 1, _G.GU_TIMES or 1 do
	repeat task.wait() until m:GetAttribute("Ragdolled")
	repeat task.wait() until not m:GetAttribute("Ragdolled")
	local t0, last, worst, deep = os.clock(), {}, {}, {}
	for _, p in watch do last[p] = p.CFrame end
	while os.clock() - t0 < 3 do
		game:GetService("RunService").PreAnimation:Wait() -- (just after the frame is drawn: what was on the screen)
		local t = os.clock() - t0
		for _, p in watch do
			local d = (p.Position - last[p].Position).Magnitude
			if d > (worst[p.Name] and worst[p.Name][1] or 0) then worst[p.Name] = { d, t } end
			last[p] = p.CFrame
		end
		for _, p in all do
			local c, y = p.CFrame, math.huge
			for _, v in tips[p] do y = math.min(y, (c * v).Y - 601) end
			if y < (deep[p.Name] and deep[p.Name][1] or -(_G.GU_LEAST or 0.3)) then deep[p.Name] = { y, t } end
		end
	end
	local o = {}
	for n, w in worst do table.insert(o, string.format("%s %.2f@%.2f", n, w[1], w[2])) end
	print("[GU] from", m:GetAttribute("GetUpFrom"), "jumps", table.concat(o, ", "))
	o = {}
	for n, w in deep do table.insert(o, string.format("%s %.2f@%.2f", n, w[1], w[2])) end
	print("[GU] under the floor:", table.concat(o, ", "))
end end)
