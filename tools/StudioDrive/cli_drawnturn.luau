-- client: the boss of a real fight (srv_circlefight), 24 s: how fast its root turns and how fast it is drawn turning (the
-- shift on Joint_Core, not its clips), the biggest turn in one frame of each, and slips of planted feet drawn. [DRAWN]
local RS = game:GetService("RunService")
local function boss() for _, e in game:GetService("CollectionService"):GetTagged("Boss") do if e:GetAttribute("BossId") == workspace:GetAttribute("CircleBoss") and e:IsDescendantOf(workspace) then return e end end end
task.spawn(function()
	local m, w = nil, os.clock()
	repeat task.wait(0.1); m = workspace:GetAttribute("CircleBoss") and boss() until m or os.clock() - w > 40
	if not m then print("[DRAWN] no boss") return end
	local root = m.PrimaryPart or m:WaitForChild("HumanoidRootPart")
	local core; for _, j in m:GetDescendants() do if j:IsA("Motor6D") and j.Name == "Joint_Core" then core = j end end
	local id, rest, t0 = m:GetAttribute("BossId"), core.C0, os.clock()
	local lastB
	local lastR, lastD, bigR, bigD, snaps, over = nil, nil, 0, 0, 0, 0
	local c = RS.PreSimulation:Connect(function() rest = core.C0 end)
	local function ang(a, b) return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1))) end
	RS:BindToRenderStep("DrawnTurn", Enum.RenderPriority.Last.Value + 50, function(dt)
		local r = root.CFrame.LookVector
		local d = (root.CFrame * (core.C0 * rest:Inverse())).LookVector
		if lastR and dt < 0.03 and root.CFrame.UpVector.Y > 0.98 then
			local a, b = ang(lastR, r), ang(lastD, d)
			if a > 12 then snaps += 1 end
			if b > 12 then over += 1; if over <= 8 then print(string.format("[DRAWN]   drawn %.0f, root %.0f, before %.0f, shift %.0f, anchored %s, %s", b, a, lastB or 0, ang(r, d), tostring(root.Anchored), tostring(m:GetAttribute("ActionName")))) end end
			lastB = b
			bigR, bigD = math.max(bigR, a), math.max(bigD, b)
		end
		lastR, lastD = r, d
		if os.clock() - t0 > 24 or not m.Parent then
			RS:UnbindFromRenderStep("DrawnTurn"); c:Disconnect()
			print(string.format("[DRAWN] %s: root turned over 12 deg in one frame %d times (most %.0f), drawn so %d times (most %.0f)", id, snaps, bigR, over, bigD))
		end
	end)
end)
