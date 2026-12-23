-- server: a Scrapling is stood in front of the test body (replay.sh with KEEP_AI=true) and the real
-- string _G.GRAB ("Combo_SavageExecution", "Gym_KneeClinch"...) is thrown at it. Prints [GR]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local root = m.PrimaryPart
for _, e in game.CollectionService:GetTagged("Enemy") do if e:GetAttribute("GrabTest") then e:Destroy() end end
task.spawn(function()
	m:PivotTo(CFrame.new(0, 606, 0) * CFrame.Angles(0, 0, 0))
	task.wait(1)
	local before = {}
	for _, e in game.CollectionService:GetTagged("Enemy") do before[e] = true end
	local at = root.Position + root.CFrame.LookVector * (_G.GRAB_GAP or 5)
	B:Invoke("TrainingService", "SpawnEnemy", { Kind = _G.GRAB_ENEMY or "Scrapling", Ground = Vector3.new(150, 601, 150), Facing = -root.CFrame.LookVector, Bounds = nil })
	local e
	for _, x in game.CollectionService:GetTagged("Enemy") do if not before[x] then e = x end end
	e:SetAttribute("GrabTest", true)
	local h = e:FindFirstChildOfClass("Humanoid"); h.MaxHealth = 1e6; h.Health = 1e6; h.WalkSpeed = 0
	task.wait(_G.GRAB_WAIT or 0.2) -- (time for the frames to start)
	-- (kept far off till now: the companion would start on it by itself)
	m:PivotTo(CFrame.new(0, root.Position.Y, 0)); root.AssemblyLinearVelocity = Vector3.zero
	at = root.Position + root.CFrame.LookVector * (_G.GRAB_GAP or 5)
	e:PivotTo(CFrame.lookAt(Vector3.new(at.X, e.PrimaryPart.Position.Y, at.Z), Vector3.new(root.Position.X, e.PrimaryPart.Position.Y, root.Position.Z)) * e.PrimaryPart.CFrame:ToObjectSpace(e:GetPivot()))
	task.wait(0.1)
	print("[GR]", _G.GRAB, "threw", B:Invoke("NightmareAIService", "DevStartString", P, _G.GRAB, e), "gap", (e.PrimaryPart.Position - root.Position).Magnitude, "size", e.PrimaryPart.Size)
	for _ = 1, 30 do task.wait(0.1); if e:GetAttribute("Gripped") then print("[GR] gripped"); break end end
	task.wait(3)
	e:Destroy()
end)
