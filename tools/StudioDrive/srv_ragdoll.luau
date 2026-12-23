-- server: knock the test body down (RagdollService), pushed _G.RD_WAY ("back" / "front" / "left" /
-- "right") for _G.RD_TIME seconds, after _G.RD_DELAY. Prints [RD] how it came down when it gets up
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
if _G.RD_BODY then m = workspace:FindFirstChild(_G.RD_BODY, true) end
local r = m.PrimaryPart
task.delay(_G.RD_DELAY or 0, function()
	local cf = r.CFrame
	local way = ({ back = -cf.LookVector, front = cf.LookVector, left = -cf.RightVector, right = cf.RightVector })[_G.RD_WAY or "back"]
	local ok = game.ServerStorage.DevBridge:Invoke("RagdollService", "Ragdoll", m, way * 6, way, _G.RD_TIME or 1.6, { IgnoreCooldown = true, AllowImmune = true, SpinScale = _G.RD_SPIN })
	print("[RD] down", _G.RD_WAY, ok)
	m:GetAttributeChangedSignal("Ragdolled"):Wait()
	print("[RD] up from", m:GetAttribute("GetUpFrom"))
end)
