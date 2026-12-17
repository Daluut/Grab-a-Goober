--[[
	SAFE STORE  (ServerScriptService.Duels.SafeStore)   - DataStore reads and writes that never lose a save
	Used by Profile and Settings. Every read and write goes through UpdateAsync (so two servers never
	overwrite each other blindly), retried with backoff on errors, and guarded by a SESSION LOCK: while a
	server holds a player's record (field _Lock = { Job, At }), no other server writes it. A lock older than
	StaleSeconds is treated as abandoned (that server crashed), so a player is never shut out for long.

	local st = SafeStore.new(name, { Migrate = fn(t) -> t, Version = n })
	st:Load(userId)              -> ok, record (nil = new player). ok = false: could not load (do NOT save later)
	st:Save(userId, record, release) -> ok   writes only while we still hold the lock; release frees it
	Records gain SchemaVersion (Migrate brings old ones up to Version) and _Lock; callers ignore both.
	SafeStore.Config: Retries, Backoff (seconds, doubled each try), LockRetries, LockWait, StaleSeconds
]]
local DataStoreService = game:GetService("DataStoreService")

local SafeStore = {}
SafeStore.__index = SafeStore
SafeStore.Config = { Retries = 4, Backoff = 1, LockRetries = 5, LockWait = 4, StaleSeconds = 300 }

local function jobId()
	local j = game.JobId
	return (type(j) == "string" and j ~= "") and j or "studio"
end

function SafeStore.new(name, opts)
	local self = setmetatable({ Name = name, Opts = opts or {} }, SafeStore)
	return self
end

function SafeStore:store()
	if self.Store == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore(self.Name)
		end)
		self.Store = ok and s or false -- no DataStore access (Studio without API access): nothing saves
	end
	return self.Store or nil
end

-- run fn with retries; returns ok, results...
local function retry(fn)
	local C = SafeStore.Config
	local wait = C.Backoff
	local last
	for attempt = 1, C.Retries do
		local res = table.pack(pcall(fn))
		if res[1] then
			return true, table.unpack(res, 2, res.n)
		end
		last = res[2]
		if attempt < C.Retries then
			task.wait(wait)
			wait *= 2
		end
	end
	warn("[Duels] DataStore failed after retries: " .. tostring(last))
	return false
end

local function key(userId)
	return "u" .. tostring(userId)
end

function SafeStore:Load(userId)
	local s = self:store()
	if not s then
		return true, nil, "nostore" -- this session only (Studio): treated as a new player, and nothing is written
	end
	local C = SafeStore.Config
	local me = jobId()
	for _ = 1, C.LockRetries do
		local lockedBy
		local ok, value = retry(function()
			lockedBy = nil
			return s:UpdateAsync(key(userId), function(old)
				if type(old) == "table" and type(old._Lock) == "table" then
					local L = old._Lock
					if L.Job ~= me and type(L.At) == "number" and os.time() - L.At < C.StaleSeconds then
						lockedBy = L.Job
						return nil -- another live server has this player: change nothing
					end
				end
				local t = type(old) == "table" and old or {}
				t._Lock = { Job = me, At = os.time() }
				return t
			end)
		end)
		if not ok then
			return false
		end
		if not lockedBy then
			if type(value) ~= "table" then
				return true, nil
			end
			local rec = value
			if next(rec) == nil or (next(rec) == "_Lock" and next(rec, "_Lock") == nil) then
				return true, nil -- only our lock: a new player
			end
			if self.Opts.Migrate then
				rec = self.Opts.Migrate(rec)
			end
			return true, rec
		end
		task.wait(C.LockWait) -- the other server is still saving them out: wait and try again
	end
	return false
end

function SafeStore:Save(userId, record, release)
	local s = self:store()
	if not s then
		return true
	end
	local me = jobId()
	local lost = false
	local ok = retry(function()
		lost = false
		return s:UpdateAsync(key(userId), function(old)
			if type(old) == "table" and type(old._Lock) == "table" and old._Lock.Job ~= me then
				lost = true -- another server took over (we were presumed dead): never overwrite its data
				return nil
			end
			local t = table.clone(record)
			t.SchemaVersion = self.Opts.Version or 1
			t._Lock = (not release) and { Job = me, At = os.time() } or nil
			return t
		end)
	end)
	if lost then
		warn("[Duels] save skipped for " .. key(userId) .. ": another server holds the record")
		return false
	end
	return ok
end

return SafeStore
