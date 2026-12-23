local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local LEGS = _G.TEST_LEGS or "ScrapLegs"
local parts = { Core = "WoodenBody", Head = "CrackedSkull", RightArm = _G.TEST_ARM or "RustyClaw", LeftArm = "RustyClaw", Legs = LEGS, Tail = "BentMetalTail" }
for slot, id in _G.TEST_PARTS or {} do parts[slot] = id or nil end -- (false: nothing in that slot)
local m = B:Invoke("NightmareSpawnService", "DevSpawn", P, { Name = "GaitTest", Parts = parts })
task.wait(1)
m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
if not _G.KEEP_AI then B:Invoke("NightmareAIService", "Unregister", m) end
local h = m:FindFirstChildOfClass("Humanoid")
local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
-- (the AI leaves its facing lock on: driven by hand it would walk sideways and backwards)
if not _G.KEEP_AI then for _, a in root:GetChildren() do if a:IsA("AlignOrientation") then a.Enabled = false end end h.AutoRotate = true end
-- an open, flat spot: straight up the sky from the hub, onto a test floor
local floor = workspace:FindFirstChild("GaitFloor") or Instance.new("Part")
floor.Name = "GaitFloor"; floor.Anchored = true; floor.Size = Vector3.new(400, 2, 400); floor.CFrame = CFrame.new(0, 600, 0); floor.Material = Enum.Material.SmoothPlastic; floor.Color = Color3.fromRGB(120, 120, 130); floor.Parent = workspace
P.Character:PivotTo(CFrame.new(-30, 606, 0))
m:PivotTo(CFrame.new(0, 606, 0))
print("[GAITD] spawned", m.Name, m:GetAttribute("BodyParts"), "Foot", m:GetAttribute("FootOffset"), "L", m:GetAttribute("LegLength"))
if not _G.NO_DRIVE then task.spawn(function()
	local o = Vector3.new(0, 601, 0)
	local function go(p, ws, t, label)
		print("[GAITD] phase", label, os.clock())
		h.WalkSpeed = ws
		h:MoveTo(o + p)
		task.wait(t)
	end
	task.wait(6)
	go(Vector3.new(0, 0, -40), 6, 5, "walk6")
	go(Vector3.new(0, 0, 60), 15, 5, "run15")
	go(Vector3.new(80, 0, -60), 22, 5, "sprint22")
	go(Vector3.new(80, 0, -60), 0, 2.5, "stop")
	for i = 1, 10 do -- circle
		local a = i * 0.6
		h.WalkSpeed = 8
		h:MoveTo(o + Vector3.new(60 + 15 * math.cos(a), 0, -60 + 15 * math.sin(a)))
		if i == 1 then print("[GAITD] phase circle8", os.clock()) end
		task.wait(0.6)
	end
	go(Vector3.new(60, 0, -60), 0, 2, "stand")
	h.Jump = true
	print("[GAITD] phase jump", os.clock())
	task.wait(2.5)
	print("[GAITD] done", os.clock())
end) end
