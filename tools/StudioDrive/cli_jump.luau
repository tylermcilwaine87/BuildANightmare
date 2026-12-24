-- client: plays _G.CLIP on every copy of _G.BODY at once and prints the frames round the biggest one-frame move of the body's middle:
-- frame time, height over the floor, its joint's own height, the root's. [JMP]
local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
for _, m in workspace:GetDescendants() do if m:IsA("Model") and m.Name == _G.BODY and m.PrimaryPart then task.spawn(function()
	local d = (P[m:GetAttribute("Archetype") or "Biped"] or {})[_G.CLIP] or P.Common[_G.CLIP]
	local hit = d.Duration * 0.45
	for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
	local core = m:FindFirstChild("Joint_Core", true)
	m:SetAttribute("ActionName", _G.CLIP) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
	m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
	local t0, rows, at, most, last = os.clock(), {}, 1, 0, core.Part1.Position
	while os.clock() - t0 < d.Duration + 0.2 do
		local dt = game:GetService("RunService").RenderStepped:Wait()
		local p = core.Part1.Position
		table.insert(rows, string.format("t%.2f dt%.3f y%.2f joint%.2f root%.2f moved%.2f", os.clock() - t0, dt, p.Y - 601, core.Transform.Y, m.PrimaryPart.Position.Y - 601, (p - last).Magnitude))
		if (p - last).Magnitude > most then most, at = (p - last).Magnitude, #rows end
		last = p
	end
	print("[JMP]", m.Name, m:GetAttribute("LabCopy"), string.format("%.2f", most), table.concat(rows, " | ", math.max(at - 3, 1), math.min(at + 2, #rows)))
end) end end
