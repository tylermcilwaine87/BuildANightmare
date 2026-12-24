-- server: a status (_G.TICK_ID, Poison) on the player's Nightmare from the nearest Training enemy, and nothing else: poison and
-- fire hurt it but must not rock it as a blow does. cli_tick.luau measures. [TICK]
local P = game.Players:GetPlayers()[1]
local B = game.ServerStorage.DevBridge
local m = B:Invoke("NightmareSpawnService", "GetNightmare", P)
local e for _, x in game:GetService("CollectionService"):GetTagged("Enemy") do if x.PrimaryPart and x:FindFirstChildOfClass("Humanoid") then e = x break end end
local h = m:FindFirstChildOfClass("Humanoid") h.Health = h.MaxHealth
B:Invoke("StatusService", "Clear", m)
-- (in its stance, so no idle habit moves it; late enough that the watcher is up)
m:SetAttribute("FightStance", true)
task.delay(6, function() for _ = 1, 3 do B:Invoke("StatusService", "Apply", m, _G.TICK_ID or "Poison", e) task.wait(_G.TICK_ID == "Shock" and 0.8 or 0) end end)
_G.TICK_RUN = (_G.TICK_RUN or 0) + 1
local run = _G.TICK_RUN
task.delay(10.5, function() if _G.TICK_RUN == run then B:Invoke("StatusService", "Clear", m) h.Health = h.MaxHealth m:SetAttribute("FightStance", nil) end end)
