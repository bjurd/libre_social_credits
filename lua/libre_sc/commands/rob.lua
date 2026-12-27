LibreSC:RegisterCommand("rob", function(self, Player, Arguments)
	local TargetData = Arguments[1]

	if not TargetData or string.len(TargetData) < 1 then
		Player:ChatPrint("Invalid target! You can use name, SteamID, or SteamID64.")
		return
	end

	local Found = LibreSC:FindPlayer(TargetData)

	if not Found then
		Player:ChatPrint("Invalid target! You can use name, SteamID, or SteamID64.")
		return
	end

	if Found == Player then
		Player:ChatPrint("You can't rob yourself.")
		return
	end

	if Found:HasGodMode() or Found.buildmode then
		Player:ChatPrint("You can't rob protected players!")
		return
	end

	local Distance = tonumber(LibreSC.Config.other.rob_distance) or 0

	if Distance > 0 and Found:WorldSpaceCenter():DistToSqr(Player:WorldSpaceCenter()) > (Distance * Distance) then
		Player:ChatPrint(string.format("%s is too far away! You must be within %d %s of them.", Found:Nick(), Distance, LibreSC:Pluralize("unit", Distance)))
		return
	end

	if Found:GetSocialCredits() < 100 then
		Player:ChatPrint(string.format("%s is too poor to rob!", Found:Nick()))
		return
	end

	local PlayerID = Player:UserID()
	local VictimID = Found:UserID()
	local Identifier = string.format("LibreSocialCredits:Rob:%d:%d", PlayerID, VictimID)

	local KilledHooks = hook.GetTable().entity_killed
	if KilledHooks and KilledHooks[Identifier] then
		Player:ChatPrint(string.format("You're already robbing %s!", Found:Nick()))
		return
	end

	local Amount = math.random(100, math.min(Found:GetSocialCredits(), 1000))

	Found:ChatPrint(string.format("%s is trying to rob you! Defend yourself!", Player:Nick()))
	Player:ChatPrint(string.format("Robbing %s", Found:Nick()))

	-- This is kind of ass

	local function EndSession()
		hook.Remove("entity_killed", Identifier)
		hook.Remove("player_disconnect", Identifier)
		timer.Remove(Identifier)
	end

	gameevent.Listen("entity_killed")
	hook.Add("entity_killed", Identifier, function(Data)
		local AttackerIndex = Data.entindex_attacker --[[@as number]] or 0
		local VictimIndex = Data.entindex_killed --[[@as number]] or 0

		local Attacker = Entity(AttackerIndex)
		local Victim = Entity(VictimIndex)

		if Victim ~= Player and Victim ~= Found then
			return
		end

		EndSession()

		if Victim == Found then
			if Attacker ~= Player then
				Player:ChatPrint("Your target was killed!")
				return
			end

			local Stolen = math.min(Amount, Found:GetSocialCredits())
			local DisplayName = LibreSC:GetDisplayName(Stolen)

			Found:SubtractSocialCredits(Stolen)
			Player:AddSocialCredits(Stolen)

			Player:ChatPrint(string.format("You robbed %s for %d %s", Found:Nick(), Stolen, DisplayName))
			Found:ChatPrint(string.format("You were robbed for %d %s", Stolen, DisplayName))

			return
		end

		if Attacker ~= Found then
			Found:ChatPrint("Your robber was killed!")
			return
		end

		local Reward = tonumber(LibreSC.Config.other.rob_counter) or 0

		if Reward <= 0 then
			Found:ChatPrint("You killed your robber!")
			Player:ChatPrint("The robbing failed!")

			return
		end

		local Lost = math.min(Reward, Player:GetSocialCredits())

		Player:SubtractSocialCredits(Lost)
		Found:AddSocialCredits(Reward)

		Found:ChatPrint(string.format("You killed your robber! +%d %s", Reward, LibreSC:GetDisplayName(Reward)))
		Player:ChatPrint(string.format("The robbing failed! -%d %s", Lost, LibreSC:GetDisplayName(Lost)))
	end)

	gameevent.Listen("player_disconnect")
	hook.Add("player_disconnect", Identifier, function(Data)
		if Data.userid == VictimID then
			EndSession()
			Player:ChatPrint("Your target left!")
		elseif Data.userid == PlayerID then
			EndSession()
			Found:ChatPrint("Your robber left!")
		end
	end)

	local ExpireTime = tonumber(LibreSC.Config.other.rob_expire) or 0

	if ExpireTime > 0 then
		timer.Create(Identifier, ExpireTime, 1, function()
			EndSession()

			Player:ChatPrint(string.format("You ran out of time to rob %s!", Found:Nick()))
			Found:ChatPrint(string.format("%s ran out of time to rob you!", Player:Nick()))
		end)
	end
end)
