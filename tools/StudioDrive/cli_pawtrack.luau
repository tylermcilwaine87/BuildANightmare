-- client: plays _G.CLIP on _G.BODY and prints, every 0.1 s, each leg's hip / knee / ankle height over the floor (601) and the
-- body's pitch. [PAW]     and at the end the highest each ankle was held
local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
local m = workspace:FindFirstChild(_G.BODY, true)
local d = (P[m:GetAttribute("Archetype") or "Biped"] or {})[_G.CLIP] or P.Common[_G.CLIP]
local mot = {}
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
local function y(n) local j = mot[n] return j and (j.Part0.CFrame * j.C0).Position.Y - 601 or -9 end
task.spawn(function()
	local hit = d.Duration * 0.45
	for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
	m:SetAttribute("ActionName", _G.CLIP) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
	m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
	local t0, nextAt = os.clock(), 0
	while os.clock() - t0 < d.Duration + 0.3 do
		game:GetService("RunService").RenderStepped:Wait()
		local t = os.clock() - t0
		if t >= nextAt then
			nextAt = t + 0.1
			local o = {}
			for _, q in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Knee_" .. q] then table.insert(o, string.format("%s %.2f/%.2f/%.2f", q, y("Sub_Legs_" .. q), y("Knee_" .. q), y("Ankle_" .. q))) end end
			print(string.format("[PAW] %.2f %s pitch %.0f", t, table.concat(o, "  "), math.deg(math.asin(mot.Joint_Core.Part1.CFrame.LookVector.Y))))
		end
	end
	print("[PAW] done")
end)
