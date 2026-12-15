--[[
	WORLD: DIALOG  (ModuleScript: StarterPlayerScripts.World.Dialog)
	NPC quest dialog: accept / claim quests offered by the NPC you talked to.
	Init(W) receives the shared world table built by WorldClient.
]]

local Dialog = {}

function Dialog.Init(W)
	local Config, Sprites, Store, Audio, Kit = W.Config, W.Sprites, W.Store, W.Audio, W.Kit
	local new, text, button, panel, scroll, clearChildren = W.new, W.text, W.button, W.panel, W.scroll, W.clearChildren
	local stroke, corner, lift, T, FONT = W.stroke, W.corner, W.lift, W.T, W.FONT
	local player, camera, clock, serverTime, isTouch = W.player, W.camera, W.clock, W.serverTime, W.isTouch

	do
		local Z = 10
		local f, title = panel("", UDim2.new(0, 640, 0, 400), Z)
		local list = scroll(f, UDim2.new(0, 16, 0, 50), UDim2.new(1, -32, 1, -100), Z + 1)
		local function close()
			f.Visible = false
			W.setModal("Dialog", false)
		end
		button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(0, 160, 0, 34), Text = "CLOSE", ZIndex = Z + 1, Parent = f }, close)
		local stateOrder = { claim = 1, available = 2, active = 3, done = 4, locked = 5 }
		function Dialog.Open(npcId, npcName, quests)
			if type(quests) ~= "table" or (W.anyModal() and not f.Visible) then
				return
			end
			title.Text = tostring(npcName)
			clearChildren(list)
			table.sort(quests, function(a, b)
				return (stateOrder[a.State] or 9) < (stateOrder[b.State] or 9)
			end)
			local shown = 0
			for i, e in ipairs(quests) do
				local q = Config.Quests[e.Id]
				if q and e.State ~= "locked" then
					shown += 1
					local r = new("Frame", { Size = UDim2.new(1, -10, 0, 70), LayoutOrder = i, BackgroundColor3 = T.PanelLight, ZIndex = Z + 1, Parent = list }, { corner(2) })
					text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(1, -150, 0, 22), Text = q.Name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
					local reward = "+" .. q.XP .. " XP  +" .. q.Gold .. " Gold" .. (q.RaceSpins and ("  +" .. q.RaceSpins .. " Race Spin") or "") .. (q.Ability and Config.Abilities[q.Ability] and ("  + " .. Config.Abilities[q.Ability].Name) or "")
					text({ Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(1, -150, 0, 26), Text = q.Desc, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
					text({ Position = UDim2.new(0, 8, 0, 50), Size = UDim2.new(1, -150, 0, 16), Text = reward, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
					local label, color, action = "", T.Button, nil
					if e.State == "available" then
						label, color, action = "ACCEPT", T.Info, "accept"
					elseif e.State == "claim" then
						label, color, action = "CLAIM!", T.Good, "claim"
					elseif e.State == "active" then
						label = tostring(e.Progress) .. "/" .. q.Count
					else
						label = "DONE"
					end
					button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0, 120, 0, 36), Text = label, BackgroundColor3 = color, ZIndex = Z + 2, Parent = r }, function()
						if action then
							Store.Send("Quest", action, e.Id)
							close()
						end
					end)
				end
			end
			if shown == 0 then
				text({ Size = UDim2.new(1, -10, 0, 40), Text = "Nothing for you right now - come back when you're stronger.", TextWrapped = true, ZIndex = Z + 2, Parent = list })
			end
			f.Visible = true
			W.setModal("Dialog", true)
		end
		table.insert(W.inputHooks, function(input)
			if f.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
				close()
				return true
			end
			return false
		end)
	end


end

return Dialog
