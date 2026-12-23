-- client: the test body plays _G.CLIP { name, windup, duration } here only, _G.CLIP_WAIT seconds from now (no
-- change of Studio tab, so a burst of frames catches it). Prints [CL]
local P = game.Players.LocalPlayer
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
if _G.BODY then m = workspace:FindFirstChild(_G.BODY, true) end -- (some other body: a boss)
local c = _G.CLIP
task.delay(_G.CLIP_WAIT or 2, function()
	m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
	m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
	print("[CL] playing", c[1])
end)
