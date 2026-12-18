--[[
	REPORT  (ServerScriptService.Duels.Report)   a server error, said once where you can see it
	Report.Run(where, fn, ...) -> ok   runs fn; on an error it warns "[Duels] <where> failed: ..." with the
	                                   line it came from (the same message at most every 10 s) and carries on
	In Studio the newest error is also put on ReplicatedStorage.Duels (attribute ServerError), and the client
	shows it in a red bar, so a broken step can't hide behind a frozen match.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Report = {}
local last = {}

local function note(where, err, trace)
	local msg = where .. " failed: " .. tostring(err)
	local t = os.clock()
	if last[msg] and t - last[msg] < 10 then
		return
	end
	last[msg] = t
	warn("[Duels] " .. msg .. (trace and ("\n" .. trace) or ""))
	if RunService:IsStudio() then
		local folder = RS:FindFirstChild("Duels")
		if folder then
			folder:SetAttribute("ServerError", string.sub(msg, 1, 300))
		end
	end
end
Report.Note = note

function Report.Run(where, fn, ...)
	local trace
	local ok, err = xpcall(fn, function(e)
		trace = debug.traceback(nil, 2)
		return e
	end, ...)
	if not ok then
		note(where, err, trace)
	end
	return ok
end

return Report
