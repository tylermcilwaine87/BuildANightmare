-- client: every clip of every LabBoss_ body (srv_labs), all at once, each boss's shared between its copies. For
-- each clip: the pieces more than 0.3 under the test floor (601), worst first: how deep, when, for how long. A
-- piece is measured by its real shape (block, ball, cylinder). Left out: get-ups (they start lying down: getupdeep.sh, falls.sh),
-- and the Maw's trunk, which lives in the ground. _G.BD_ONLY: a pattern the clip's name must match. [BD]
local RS = game:GetService("RunService")
local lib = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.BossPoses)
local TRUNK = { Segment = true, SegmentRidge = true, Muscle = true }
local function low(p)
	local c, s = p.CFrame, p.Size
	local x, y, z = math.abs(c.RightVector.Y) * s.X / 2, math.abs(c.UpVector.Y) * s.Y / 2, math.abs(c.LookVector.Y) * s.Z / 2
	local half = x + y + z
	if p:IsA("Part") and p.Shape == Enum.PartType.Ball then half = s.X / 2
	elseif p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then half = x + math.sqrt(y * y + z * z)
	elseif p:IsA("MeshPart") or p:FindFirstChildOfClass("SpecialMesh") then half = (half + math.sqrt(x * x + y * y + z * z)) / 2 end
	return c.Position.Y - half - 601
end
local left = 0
for _, m in workspace:GetChildren() do
	local id, copy = m.Name:match("^LabBoss_(%a+)_(%d)")
	if not id then continue end
	left += 1
	-- (further than that from the camera the game does not animate it, and every figure is of a frozen body)
	if (workspace.CurrentCamera.CFrame.Position - m:GetPivot().Position).Magnitude > 155 then print("[BD]", id, "TOO FAR FROM THE CAMERA: not animated") end
	task.spawn(function()
		local list = {}
		for name, d in lib[id] do if type(d) == "table" and d.Duration and d.Keys and not name:find("GetUp") and name:find(_G.BD_ONLY or ".") then table.insert(list, name) end end
		-- (the ones that end lying down last: the next clip would start from there)
		table.sort(list, function(a, b) local p, q = a:find("Death") and 2 or a == "Broken" and 1 or 0, b:find("Death") and 2 or b == "Broken" and 1 or 0 if p ~= q then return p < q end local x, y = lib[id][a].Duration, lib[id][b].Duration return x == y and a < b or x > y end)
		local all = {}
		for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 and not (id == "AbyssalMaw" and TRUNK[p.Name]) then table.insert(all, p) end end
		for i = tonumber(copy), #list, 2 do
			local name = list[i]
			local d = lib[id][name]
			local hit = d.Duration * 0.45
			for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
			m:SetAttribute("ActionName", name) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
			m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
			local t0, deep = os.clock(), {}
			while os.clock() - t0 < d.Duration + 0.25 do
				local dt = RS.RenderStepped:Wait()
				for _, p in all do
					local y = low(p)
					if y < -0.3 then
						local r = deep[p] or { 0, 0, 0 }
						if y < r[1] then r[1], r[2] = y, os.clock() - t0 end
						r[3] += dt
						deep[p] = r
					end
				end
			end
			local out = {}
			for p, r in deep do table.insert(out, { p.Name, r }) end
			table.sort(out, function(a, b) return a[2][1] < b[2][1] end)
			local s, seen, n = {}, {}, 0
			for _, o in out do if not seen[o[1]] and n < 7 then seen[o[1]] = true n += 1 table.insert(s, string.format("%s %.2f@%.2f(%.2fs)", o[1], o[2][1], o[2][2], o[2][3])) end end
			print(string.format("[BD] %s %s %s", id, name, n > 0 and table.concat(s, " ") or "clean"))
			task.wait(0.35)
		end
		left -= 1
		if left == 0 then print("[BD] done") end
	end)
end
