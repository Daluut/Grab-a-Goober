--[[
	SYSTEM: INVENTORY  (ModuleScript in ServerScriptService.Systems)
	Equip / unequip gear and use consumables. Items are defined in ReplicatedStorage.Content.Items.
	Client messages: EquipItem(key), UnequipItem(slot), UseItem(key)  (potions, tonics, ability scrolls)
]]
local Inventory = {}

function Inventory.Init(ctx)
	local Content, Profiles, Handlers = ctx.Content, ctx.Profiles, ctx.Handlers
	local validSlot = {}
	for _, s in ipairs(Content.Slots) do
		validSlot[s] = true
	end

	local function spend(prof, key, entry)
		entry.N -= 1
		if entry.N <= 0 then
			prof.Inventory[key] = nil
		end
	end

	local function afterGearChange(player)
		local prof = Profiles[player]
		ctx.syncStats(prof)
		local F = ctx.PF[player]
		if F then
			ctx.refreshPlayerStats(F)
		end
		ctx.sendData(player)
	end

	function Handlers.EquipItem(player, F, key)
		local prof = Profiles[player]
		if type(key) ~= "string" or not prof.Created then
			return
		end
		local entry = prof.Inventory[key]
		local item = entry and Content.Items[entry.Id]
		if not item or not item.Slot or not validSlot[item.Slot] then
			return
		end
		prof.Gear[item.Slot] = key
		afterGearChange(player)
		ctx.Net:FireClient(player, "ItemResult", "Equipped", item.Name)
	end

	function Handlers.UnequipItem(player, F, slot)
		local prof = Profiles[player]
		if type(slot) ~= "string" or not validSlot[slot] or not prof.Gear[slot] then
			return
		end
		prof.Gear[slot] = nil
		afterGearChange(player)
		ctx.Net:FireClient(player, "ItemResult", "Unequipped", slot)
	end

	-- Consumables only work in a world with a living fighter (no healing from the menu between fights)
	function Handlers.UseItem(player, F, key)
		local prof = Profiles[player]
		if type(key) ~= "string" then
			return
		end
		local entry = prof.Inventory[key]
		local item = entry and Content.Items[entry.Id]
		if not item or not item.Use then
			return
		end
		local u = item.Use
		-- ability scrolls work anywhere (menus included): learn the ability, the scroll is used up
		if u.Ability then
			if not prof.Created then
				return
			end
			if prof.Abilities[u.Ability] then
				ctx.notify(player, "You already know " .. ctx.Config.Abilities[u.Ability].Name .. ".", Color3.fromRGB(255, 200, 120))
				return
			end
			ctx.grantAbility(player, u.Ability, "Learned from a scroll")
			spend(prof, key, entry)
			ctx.sendData(player)
			ctx.Net:FireClient(player, "ItemResult", "Learned", item.Name)
			return
		end
		if not F or F.dead or not prof.Created then
			ctx.notify(player, "You can only use that in a world.", Color3.fromRGB(255, 120, 120))
			return
		end
		if u.HealPct then
			if F.hp >= F.maxHp then
				ctx.notify(player, "HP is already full.", Color3.fromRGB(255, 200, 120))
				return
			end
			F.hp = math.min(F.maxHp, F.hp + F.maxHp * u.HealPct)
			F.model:SetAttribute("HP", F.hp)
		end
		if u.EnergyPct then
			F.energy = math.min(F.maxEnergy, F.energy + F.maxEnergy * u.EnergyPct)
		end
		spend(prof, key, entry)
		ctx.sendData(player)
		ctx.Net:FireClient(player, "ItemResult", "Used", item.Name)
	end
end

return Inventory
