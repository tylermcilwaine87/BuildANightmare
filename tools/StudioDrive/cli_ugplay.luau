-- client: the player's own remote (CombatAction), pressed like a player: slip in, light, light, heavy
-- (PREDATOR'S REVENGE). _G.UP_KEYS = { { seconds, action, arg }, ... } for another string. [UP]
local remote
for _, x in game.ReplicatedStorage:GetDescendants() do if x:IsA("RemoteEvent") and x.Name == "CombatAction" then remote = x end end
task.spawn(function()
	task.wait(_G.UP_WAIT or 3)
	local t0 = os.clock()
	for _, k in _G.UP_KEYS or { { 0, "NM_Dodge", "In" }, { 0.3, "NM_Light" }, { 0.75, "NM_Light" }, { 1.35, "NM_Heavy" } } do
		while os.clock() - t0 < k[1] do task.wait() end
		remote:FireServer(k[2], k[3])
	end
	print("[UP] pressed")
end)
