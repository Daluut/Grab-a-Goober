--[[
	LOAD GATE  (StarterPlayerScripts.Duels.LoadGate)   what has to be here before the title shows
	The loading screen (ReplicatedFirst.Duels.DuelLoading) fills its lantern with what this says: the logo, the menu's
	stage, the faces and the fighters of the first bout are loaded one by one, each a real step of the bar. The rest of the
	art keeps loading behind the menus (FighterArt.Preload). It never holds anyone for more than LIMIT seconds.

	LoadGate.Run(playerGui, ids, done)    done() once they are here (at once when there is no loading screen)
	LoadGate.Close()                      a match is starting: straight into it, done() is not called
	LoadGate.Busy
]]
local ContentProvider = game:GetService("ContentProvider")

local LoadGate = { Busy = false, Limit = 12 }
local run = 0

local function finish(gui)
	LoadGate.Busy = false
	if gui.Parent then
		gui:SetAttribute("Done", true)
	end
end

function LoadGate.Run(playerGui, ids, done)
	local gui = playerGui:FindFirstChild("DuelLoading")
	if not gui then
		done()
		return
	end
	run += 1
	local mine = run
	LoadGate.Busy, LoadGate.Gui = true, gui
	local list, seen = {}, {}
	for _, id in ipairs(ids) do
		if not seen[id] and tonumber(string.match(id, "(%d+)$")) ~= 0 then
			seen[id] = true
			table.insert(list, id)
		end
	end
	local function over()
		if mine == run and LoadGate.Busy then
			finish(gui)
			done()
		end
	end
	local here = 0
	gui:SetAttribute("Progress", 0)
	task.delay(LoadGate.Limit, over)
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list, function()
				here += 1
				if mine == run and gui.Parent then
					gui:SetAttribute("Progress", math.min(1, here / math.max(1, #list)))
				end
			end)
		end)
		over()
	end)
end

function LoadGate.Close()
	run += 1
	if LoadGate.Busy then
		finish(LoadGate.Gui)
	end
end

return LoadGate
