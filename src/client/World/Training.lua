--[[
	WORLD: TRAINING  (ModuleScript: StarterPlayerScripts.World.Training)
	Training minigames. The server hands out a one-time token; we play the station's game and send back
	a 0-100 score. The server checks the token, the real time taken and a daily falloff.
	Init(W) receives the shared world table built by WorldClient.
]]
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Training = {}

function Training.Init(W)
	local Config, Sprites, Store, Audio, Kit = W.Config, W.Sprites, W.Store, W.Audio, W.Kit
	local new, text, button, panel, scroll, clearChildren = W.new, W.text, W.button, W.panel, W.scroll, W.clearChildren
	local stroke, corner, lift, T, FONT = W.stroke, W.corner, W.lift, W.T, W.FONT
	local player, camera, clock, serverTime, isTouch = W.player, W.camera, W.clock, W.serverTime, W.isTouch
	local TC = Config.Training

	do
		local Z = 45
		local TC = Config.Training
		local f, titleLbl = panel("TRAINING", UDim2.new(0, 560, 0, 400), Z)
		local descLbl = text({ Position = UDim2.new(0, 20, 0, 42), Size = UDim2.new(1, -40, 0, 20), Text = "", TextColor3 = T.SubText, ZIndex = Z + 1, Parent = f })
		local roundLbl = text({ Position = UDim2.new(0, 20, 0, 66), Size = UDim2.new(0.5, -20, 0, 20), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 1, Parent = f })
		local scoreLbl = text({ Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.new(0.5, -20, 0, 20), Text = "", TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = Z + 1, Parent = f })
		local area = new("Frame", { Position = UDim2.new(0, 20, 0, 92), Size = UDim2.new(1, -40, 0, 200), BackgroundColor3 = Color3.fromRGB(14, 10, 28), ClipsDescendants = true, ZIndex = Z + 1, Parent = f }, { stroke(T.PanelLight, 2) })
		local feedback = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 298), Size = UDim2.new(1, -40, 0, 30), Text = "", ZIndex = Z + 3, Parent = f })
		local controls = new("Frame", { Position = UDim2.new(0, 20, 0, 336), Size = UDim2.new(1, -40, 0, 48), BackgroundTransparency = 1, ZIndex = Z + 1, Parent = f })
		-- Escape belongs to Roblox's own menu on some devices, so there is always a button too
		button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.new(0, 70, 0, 28), Text = "QUIT", BackgroundColor3 = T.Bad, ZIndex = Z + 2, Parent = f }, function()
			Training.Cancel()
		end)

		local session = nil -- { Stat, Token, Started, Queue, Alive }
		local function push(action)
			if session and session.Alive then
				table.insert(session.Queue, { Action = action, Time = clock() })
			end
		end
		local function pop()
			if not session then
				return nil
			end
			return table.remove(session.Queue, 1)
		end
		local function clearQueue()
			if session then
				session.Queue = {}
			end
		end

		local KEYS = {
			[Enum.KeyCode.Z] = "hit", [Enum.KeyCode.X] = "hit", [Enum.KeyCode.Q] = "hit", [Enum.KeyCode.C] = "hit",
			[Enum.KeyCode.Space] = "hit", [Enum.KeyCode.Return] = "hit", [Enum.KeyCode.ButtonA] = "hit", [Enum.KeyCode.ButtonX] = "hit",
			[Enum.KeyCode.Left] = "L", [Enum.KeyCode.A] = "L", [Enum.KeyCode.DPadLeft] = "L",
			[Enum.KeyCode.Right] = "R", [Enum.KeyCode.D] = "R", [Enum.KeyCode.DPadRight] = "R",
			[Enum.KeyCode.Up] = "U", [Enum.KeyCode.W] = "U", [Enum.KeyCode.DPadUp] = "U",
			[Enum.KeyCode.Down] = "D", [Enum.KeyCode.S] = "D", [Enum.KeyCode.DPadDown] = "D",
		}
		table.insert(W.inputHooks, function(input)
			if not f.Visible then
				return false
			end
			local k = input.KeyCode
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Training.Cancel()
			elseif KEYS[k] then
				push(KEYS[k])
			end
			return true
		end)

		local function el(props)
			props.BorderSizePixel = 0
			props.ZIndex = props.ZIndex or Z + 2
			props.Parent = props.Parent or area
			return new("Frame", props)
		end
		local function say(msg, color)
			feedback.Text = msg
			feedback.TextColor3 = color or T.Text
			feedback.TextTransparency = 0
			feedback.Size = UDim2.new(1, -20, 0, 36)
			TweenService:Create(feedback, TweenInfo.new(0.15), { Size = UDim2.new(1, -40, 0, 30) }):Play()
		end
		local function judge(score)
			if score >= 90 then
				say("PERFECT!", T.Gold)
				Audio.Play("TrainHit", 1, 1.15)
			elseif score >= 60 then
				say("GREAT", Color3.fromRGB(120, 255, 160))
				Audio.Play("TrainHit")
			elseif score > 0 then
				say("OK", T.Text)
				Audio.Play("TrainHit", 0.7, 0.9)
			end
		end
		local function frame()
			RunService.RenderStepped:Wait()
			return session and session.Alive
		end
		local function pause(t)
			local t0 = clock()
			while clock() - t0 < t do
				if not frame() then
					return false
				end
			end
			clearQueue()
			return true
		end
		-- control buttons for touch / mouse players
		local function setControls(kind)
			clearChildren(controls)
			local function btn(label, action, x, w)
				button({ Position = UDim2.new(x, 2, 0, 0), Size = UDim2.new(w, -4, 1, 0), Text = label, ZIndex = Z + 2, Parent = controls }, function()
					push(action)
				end)
			end
			if kind == "arrows" then
				btn("<", "L", 0, 0.25)
				btn("^", "U", 0.25, 0.25)
				btn("v", "D", 0.5, 0.25)
				btn(">", "R", 0.75, 0.25)
			else
				btn(kind, "hit", 0.2, 0.6)
			end
		end

		local Games = {}

		-- STR: stop the sliding marker inside the gold zone
		function Games.Timing(rounds, onRound)
			setControls("HIT! (Z)")
			local track = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.9, 0, 0, 34), BackgroundColor3 = Color3.fromRGB(50, 40, 80) })
			local zone = el({ AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0.15, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(200, 160, 40), Parent = track, ZIndex = Z + 3 })
			el({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.3, 0, 1, 0), BackgroundColor3 = T.Gold, Parent = zone, ZIndex = Z + 4 }) -- perfect core
			local marker = el({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 8, 1.6, 0), BackgroundColor3 = Color3.new(1, 1, 1), Parent = track, ZIndex = Z + 5 })
			local bag = el({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.32, 0), Size = UDim2.new(0, 40, 0, 50), BackgroundColor3 = Color3.fromRGB(170, 60, 50) })
			for r = 1, rounds do
				local w = math.max(0.07, 0.17 - r * 0.012)
				local c = 0.2 + math.random() * 0.6
				zone.Size = UDim2.new(w, 0, 1, 0)
				zone.Position = UDim2.fromScale(c, 0)
				local speed = 0.6 + r * 0.1 -- sweeps per second
				local t0 = clock()
				local phase = math.random()
				local score = 0
				clearQueue()
				while true do
					if not frame() then
						return
					end
					local tt = clock() - t0
					local p = math.abs(((tt * speed + phase) % 2) - 1)
					marker.Position = UDim2.fromScale(p, 0.5)
					local a = pop()
					if a and a.Action == "hit" then
						local d = math.abs(p - c)
						if d <= w * 0.15 then
							score = 100
						elseif d <= w / 2 then
							score = math.floor(90 - (d / (w / 2)) * 25)
						elseif d <= w then
							score = 40
						end
						break
					end
					if tt > 4.5 then
						break
					end
				end
				if score == 0 then
					say("MISS", Color3.fromRGB(255, 120, 120))
					Audio.Play("TrainMiss")
				else
					judge(score)
					bag.Rotation = 12
					TweenService:Create(bag, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
				end
				onRound(r, score)
				if not pause(0.55) then
					return
				end
			end
		end

		-- SPD: press the arrow shown, as fast as you can (pressing early is a false start)
		function Games.Reaction(rounds, onRound)
			setControls("arrows")
			local big = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 160, 0, 140), Text = "", ZIndex = Z + 3, Parent = area })
			local dirs = { { "L", "<" }, { "R", ">" }, { "U", "^" }, { "D", "v" } }
			for r = 1, rounds do
				big.Text = "..."
				big.TextColor3 = T.SubText
				clearQueue()
				local waitFor = 0.6 + math.random() * 1.0
				local t0 = clock()
				local early = false
				while clock() - t0 < waitFor do
					if not frame() then
						return
					end
					if pop() then
						early = true
						break
					end
				end
				local score = 0
				if early then
					say("FALSE START", Color3.fromRGB(255, 120, 120))
					Audio.Play("TrainMiss")
				else
					local d = dirs[math.random(1, #dirs)]
					big.Text = d[2]
					big.TextColor3 = T.Gold
					local shown = clock()
					local got = nil
					while clock() - shown < 1.5 do
						if not frame() then
							return
						end
						local a = pop()
						if a then
							got = a
							break
						end
					end
					if got and got.Action == d[1] then
						local rt = got.Time - shown
						score = math.floor(math.clamp((0.9 - rt) / 0.6, 0, 1) * 100)
						score = math.max(score, 10) -- a correct press always counts for something
						judge(score)
						say(string.format("%s  %.2fs", feedback.Text, rt), feedback.TextColor3)
					elseif got then
						say("WRONG WAY", Color3.fromRGB(255, 120, 120))
						Audio.Play("TrainMiss")
					else
						say("TOO SLOW", Color3.fromRGB(255, 120, 120))
						Audio.Play("TrainMiss")
					end
				end
				big.Text = ""
				onRound(r, score)
				if not pause(0.45) then
					return
				end
			end
		end

		-- ENG: press when the shrinking ring meets the circle
		function Games.Pulse(rounds, onRound)
			setControls("FOCUS! (Q)")
			local target = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = Color3.fromRGB(60, 120, 200), BackgroundTransparency = 0.4 })
			new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = target })
			new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = target })
			local ring = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = Z + 3 })
			new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = ring })
			new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
			new("UIStroke", { Color = Color3.fromRGB(120, 220, 255), Thickness = 4, Parent = ring })
			local TARGET = 0.45
			for r = 1, rounds do
				local dur = math.max(0.8, 1.5 - r * 0.1)
				local t0 = clock()
				local score = 0
				local pressed = false
				clearQueue()
				while true do
					if not frame() then
						return
					end
					local k = (clock() - t0) / dur
					local s = 1.3 * (1 - k)
					if s <= 0.02 then
						break
					end
					ring.Size = UDim2.fromScale(s, s)
					local a = pop()
					if a and a.Action == "hit" then
						pressed = true
						local diff = math.abs(s - TARGET)
						score = math.floor(math.clamp(1 - diff / 0.22, 0, 1) * 100)
						break
					end
				end
				if score > 0 then
					judge(score)
					target.BackgroundTransparency = 0
					TweenService:Create(target, TweenInfo.new(0.4), { BackgroundTransparency = 0.4 }):Play()
				else
					say(pressed and "OFF BEAT" or "MISSED", Color3.fromRGB(255, 120, 120))
					Audio.Play("TrainMiss")
				end
				ring.Size = UDim2.fromScale(0, 0)
				onRound(r, score)
				if not pause(0.5) then
					return
				end
			end
		end

		-- DEF: guard the moment a red strike flashes; stay still for yellow feints
		function Games.Guard(rounds, onRound)
			setControls("GUARD! (C)")
			local post = el({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.9, 0), Size = UDim2.new(0, 30, 0, 120), BackgroundColor3 = Color3.fromRGB(140, 95, 55) })
			local signal = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.new(0, 220, 0, 90), BackgroundColor3 = Color3.fromRGB(230, 50, 50), Visible = false, ZIndex = Z + 3 })
			local sigTxt = text({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = Z + 4, Parent = signal })
			for r = 1, rounds do
				clearQueue()
				local waitFor = 0.5 + math.random() * 0.9
				local t0 = clock()
				local flinched = false
				while clock() - t0 < waitFor do
					if not frame() then
						return
					end
					if pop() then
						flinched = true
						break
					end
				end
				local score = 0
				if flinched then
					say("FLINCHED", Color3.fromRGB(255, 120, 120))
					Audio.Play("TrainMiss")
				else
					local feint = r > 1 and math.random() < 0.3
					signal.Visible = true
					signal.BackgroundColor3 = feint and Color3.fromRGB(230, 200, 60) or Color3.fromRGB(230, 50, 50)
					sigTxt.Text = feint and "FEINT" or "STRIKE!"
					local window = feint and 0.4 or math.max(0.38, 0.6 - r * 0.02)
					local shown = clock()
					local got = nil
					while clock() - shown < window do
						if not frame() then
							return
						end
						local a = pop()
						if a and a.Action == "hit" then
							got = a
							break
						end
					end
					signal.Visible = false
					if feint then
						if got then
							say("FEINTED!", Color3.fromRGB(255, 120, 120))
							Audio.Play("TrainMiss")
						else
							score = 100
							say("STEADY", T.Gold)
							Audio.Play("TrainHit")
						end
					elseif got then
						score = math.floor(100 - math.clamp((got.Time - shown) / window, 0, 1) * 40)
						judge(score)
						post.Rotation = -6
						TweenService:Create(post, TweenInfo.new(0.25), { Rotation = 0 }):Play()
					else
						say("TOO LATE", Color3.fromRGB(255, 120, 120))
						Audio.Play("TrainMiss")
					end
				end
				onRound(r, score)
				if not pause(0.5) then
					return
				end
			end
		end

		local function close()
			if session then
				session.Alive = false
			end
			session = nil
			f.Visible = false
			W.setModal("Training", false)
		end

		function Training.Cancel()
			if session and session.Alive then
				Store.Send("TrainCancel")
			end
			close()
		end

		local resultBox
		local pointsBefore = 0
		local function showResults(stat)
			clearChildren(area)
			clearChildren(controls)
			pointsBefore = Store.Data and Store.Data.TrainPoints and Store.Data.TrainPoints[stat] or 0
			resultBox = text({ Position = UDim2.new(0, 10, 0, 10), Size = UDim2.new(1, -20, 1, -20), Text = "Scoring...", TextWrapped = true, TextScaled = false, TextSize = 22, ZIndex = Z + 3, Parent = area })
			button({ Position = UDim2.new(0.25, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), Text = "DONE", BackgroundColor3 = T.Good, ZIndex = Z + 2, Parent = controls }, close)
		end

		function Training.Start(stat, token)
			local st = TC.Stations[stat]
			if not st or type(token) ~= "string" then
				return
			end
			if session and session.Alive then
				-- a fresh token replaced the old one on the server: keep playing under the new one
				session.Token = token
				session.Started = clock()
				return
			end
			local my = { Stat = stat, Token = token, Started = clock(), Queue = {}, Alive = true }
			session = my
			clearChildren(area)
			clearChildren(controls) -- no stale DONE button from the last session
			resultBox = nil
			titleLbl.Text = string.upper(st.Name) .. "  -  " .. Config.StatInfo[stat].Name
			descLbl.Text = st.Desc
			feedback.Text = ""
			local total, played = 0, 0
			roundLbl.Text = "ROUND 1 / " .. st.Rounds
			scoreLbl.Text = "SCORE 0"
			f.Visible = true
			W.setModal("Training", true)
			local today = Store.Data and Store.Data.TrainSessions and Store.Data.TrainSessions[stat] or 0
			if today >= TC.FullSessions then
				W.notify("Your " .. Config.StatInfo[stat].Name .. " is tired today - gains are reduced", T.SubText)
			end
			task.spawn(function()
				-- countdown
				for i = 3, 1, -1 do
					say(tostring(i), T.Accent)
					if not pause(0.6) then
						return
					end
				end
				say("GO!", T.Good)
				local play = Games[st.Game]
				local ok, err = pcall(play, st.Rounds, function(r, score)
					total += score
					played = r
					roundLbl.Text = "ROUND " .. math.min(r + 1, st.Rounds) .. " / " .. st.Rounds
					scoreLbl.Text = "SCORE " .. math.floor(total / r)
				end)
				if not ok then
					warn("[AMRPG] training game: " .. tostring(err))
				end
				if session ~= my or not my.Alive then
					return
				end
				local final = played > 0 and math.floor(total / st.Rounds + 0.5) or 0
				-- the server rejects sessions shorter than MinSeconds; wait out the rest
				while clock() - my.Started < TC.MinSeconds + 0.5 do
					if not frame() then
						return
					end
				end
				my.Alive = false
				showResults(stat) -- before sending: the reply can arrive straight away
				say("FINAL SCORE  " .. final, T.Gold)
				Store.Send("TrainEnd", my.Token, final)
				task.delay(6, function()
					if session == my and resultBox and resultBox.Text == "Scoring..." then
						resultBox.Text = "No answer from the server. Your session may not have counted."
					end
				end)
			end)
		end

		function Training.Result(stat, pts, gained, newBelt, tired)
			if not f.Visible or not resultBox then
				if (gained or 0) > 0 then
					W.notify(Config.StatInfo[stat].Name .. " +" .. gained .. "!", T.Good)
				end
				return
			end
			local lines = {}
			table.insert(lines, "+" .. tostring(pts) .. " training points")
			if (gained or 0) > 0 then
				table.insert(lines, Config.StatInfo[stat].Name .. " +" .. gained .. " (permanent)")
				W.Hud.Flash(T.Good, 0.35, 0.4)
			end
			-- the new snapshot arrives just after this message, so work the bar out here
			local now = pointsBefore + (pts or 0) - (gained or 0) * TC.PointsPerStat
			table.insert(lines, "Next +1 " .. stat .. ": " .. math.max(0, now) .. " / " .. TC.PointsPerStat)
			if newBelt then
				table.insert(lines, "PROMOTED: " .. tostring(newBelt) .. "!")
				W.Hud.Banner(string.upper(tostring(newBelt)) .. "!", T.Accent, 3)
			end
			if tired then
				table.insert(lines, tostring(tired))
			end
			resultBox.Text = table.concat(lines, "\n")
			resultBox.TextColor3 = (gained or 0) > 0 and Color3.fromRGB(120, 255, 160) or T.Text
		end

		Training.Close = close
		Training.Frame = f
	end

end

return Training
