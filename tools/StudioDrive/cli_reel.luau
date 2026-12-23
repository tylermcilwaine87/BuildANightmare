-- client: plays _G.REEL { { name, windup, duration }, ... } one after another on the test body, its name
-- on screen, from 1.2 s after the paste (reel.sh films it). Prints [REEL]
local P = game.Players.LocalPlayer
local m = _G.BODY and workspace:FindFirstChild(_G.BODY, true)
if not m then
	for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart; if not m or (r and r.Position.Y > 500) then m = x end end end
end
local id = _G.REEL_ID
local label = P.PlayerGui:FindFirstChild("ReelLabel") or Instance.new("ScreenGui")
label.Name = "ReelLabel"; label.IgnoreGuiInset = true; label.Parent = P.PlayerGui; label.Enabled = true
local text = label:FindFirstChild("T") or Instance.new("TextLabel")
text.Name = "T"; text.Size = UDim2.fromScale(0.6, 0.07); text.Position = UDim2.fromScale(0.2, 0.75); text.BackgroundTransparency = 1; text.TextScaled = true; text.TextColor3 = Color3.new(1, 1, 1); text.TextStrokeTransparency = 0; text.Text = ""; text.Parent = label
task.spawn(function()
	task.wait(1.2)
	for _, c in _G.REEL do
		if _G.REEL_ID ~= id then return end
		text.Text = c[1]:gsub("Ability_", "")
		m:SetAttribute("ActionName", c[1]); m:SetAttribute("ActionWindup", c[2]); m:SetAttribute("ActionDuration", c[3])
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		print("[REEL]", c[1])
		task.wait(c[3] + _G.REEL_GAP)
	end
	text.Text = ""
end)
