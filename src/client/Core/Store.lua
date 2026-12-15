--[[
	STORE  (ModuleScript: StarterPlayerScripts.Core.Store)
	The client's single link to the server: holds the latest profile snapshot and lets any module
	listen to server messages. Modules never talk to the remotes directly.

	Store.Data                     latest snapshot (nil until loaded)
	Store.On(msg, fn)              subscribe to a server message (many listeners allowed)
	Store.OnData(fn)               called after every snapshot update
	Store.Send(msg, ...)           ask the server for something (it validates everything)
	Store.Ask(what, arg)           RemoteFunction request; returns the answer or nil
]]
local RS = game:GetService("ReplicatedStorage")
local Remotes = RS:WaitForChild("Remotes")
local Net = Remotes:WaitForChild("Net")
local Fn = Remotes:WaitForChild("Fn")

local Store = { Data = nil }
local listeners = {} -- [msg] = { fn }
local dataListeners = {}

function Store.On(msg, fn)
	listeners[msg] = listeners[msg] or {}
	table.insert(listeners[msg], fn)
end

function Store.OnData(fn)
	table.insert(dataListeners, fn)
end

local function emit(msg, ...)
	for _, fn in ipairs(listeners[msg] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[AMRPG] " .. tostring(msg) .. " listener: " .. tostring(err))
		end
	end
end

function Store.SetData(d)
	if type(d) ~= "table" then
		return
	end
	local old = Store.Data
	Store.Data = d
	for _, fn in ipairs(dataListeners) do
		local ok, err = pcall(fn, d, old)
		if not ok then
			warn("[AMRPG] data listener: " .. tostring(err))
		end
	end
end

-- small partial updates the server sends outside a full snapshot
function Store.Patch(fields)
	if not Store.Data then
		return
	end
	local d = table.clone(Store.Data)
	for k, v in pairs(fields) do
		d[k] = v
	end
	Store.SetData(d)
end

function Store.Send(msg, ...)
	Net:FireServer(msg, ...)
end

function Store.Ask(what, arg)
	local ok, res = pcall(function()
		return Fn:InvokeServer(what, arg)
	end)
	return ok and res or nil
end

Net.OnClientEvent:Connect(function(msg, ...)
	if msg == "Data" then
		Store.SetData((...))
	elseif msg == "Party" then
		Store.Patch({ Party = (...) or false })
	end
	emit(msg, ...)
end)

-- first snapshot (the server may have sent it before we were listening)
task.spawn(function()
	local d = Store.Ask("Data")
	if d and not Store.Data then
		Store.SetData(d)
	end
end)

return Store
