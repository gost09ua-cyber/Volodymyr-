--!nonstrict
-- ЄДИНИЙ серверний скрипт. Публічний сервер = лобі; зарезервований сервер = один матч.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Lobby = require(script.Lobby)
local Match = require(script.Match)
local Admin = require(script.Admin)
local Stats = require(script.Stats)

local IS_MATCH_SERVER = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

Lobby.build()
Stats.start()
Match.onWin = Stats.win

local localMatch
-- again — ті, хто у фіналі вибрав «ще раз»: граємо тут-таки, тією ж складністю
local function toLobby(players, again, diff, admin)
	for _, player in players do
		if player.Parent then
			task.spawn(function()
				player:LoadCharacter()
				if admin then
					Admin.grant(player)
				end
			end)
		end
	end
	if #again > 0 then
		task.delay(1, function()
			if not localMatch(again, diff, true) then
				toLobby(again, {}, diff) -- хтось уже зайняв лікарню
			end
		end)
	end
end

function localMatch(players, diff, quick)
	if Match.current then
		return false, "Зараз уже хтось грає на цьому сервері. Зачекай трохи"
	end
	local match = Match.new(toLobby, diff, #players, quick)
	for _, player in players do
		if player.Parent then
			Admin.revoke(player)
			match:add(player)
		end
	end
	if not next(match.records) then
		match:checkEnd()
	end
	return true
end

local function launch(players, diff)
	if RunService:IsStudio() then
		return localMatch(players, diff) -- у Studio телепорт не працює
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ party = #players, diff = diff })
	for attempt = 1, 3 do
		local present = {}
		for _, p in players do
			if p.Parent then
				table.insert(present, p)
			end
		end
		if #present == 0 then
			return true
		end
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, present, options)
		end)
		if ok then
			return true
		end
		warn("[Лобі] телепорт не вдався:", err)
		task.wait(attempt)
	end
	return localMatch(players, diff) -- запасний варіант: граємо просто тут
end

-- запити клієнтів
Net.onServer("ToggleLight", 5, 6, function(player)
	if Match.current then
		Match.current:toggleLight(player)
	end
end)
Net.onServer("Hand", 5, 8, function(player, item)
	if Match.current then
		Match.current:setHand(player, item)
	end
end)
Net.onServer("SetMode", 10, 12, function(player, mode)
	if Match.current then
		Match.current:setMode(player, mode)
	end
end)
Net.onServer("TryCode", 0.5, 2, function(player, code)
	if Match.current then
		Match.current:tryCode(player, code)
	end
end)

Net.onServer("EndChoice", 1, 3, function(player, choice)
	if Match.current then
		Match.current:endChoice(player, choice)
	end
end)

-- єдина необов'язкова покупка: колір ліхтарика
local function checkPass(player)
	if Config.GoldLightPassId == 0 then
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Config.GoldLightPassId)
	end)
	if ok and owns then
		player:SetAttribute("GoldLight", true)
	end
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
	if bought and passId == Config.GoldLightPassId then
		player:SetAttribute("GoldLight", true)
	end
end)

local function onPlayer(player)
	task.spawn(checkPass, player)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end
Players.PlayerRemoving:Connect(function(player)
	if Match.current then
		Match.current:remove(player)
	end
end)

if IS_MATCH_SERVER then
	-- чекаємо всю команду (але не вічно) і починаємо
	workspace:SetAttribute("MatchServer", true)
	local first = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local data = first:GetJoinData().TeleportData
	local expected = if type(data) == "table" and type(data.party) == "number" then data.party else 1
	local deadline = os.clock() + 25
	while #Players:GetPlayers() < expected and os.clock() < deadline do
		task.wait(0.5)
	end
	for _, p in Players:GetPlayers() do
		if not p.Character then
			p.CharacterAdded:Wait()
		end
	end
	local start
	local function done(players, again, diff, admin)
		if #again > 0 then
			task.delay(1, start, again, diff, true)
		end
		-- нагорода їде разом із гравцем: лобі бачить, що його прислав наш сервер
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ admin = admin == true })
		task.spawn(function()
			for attempt = 1, 5 do
				local left = {}
				for _, p in players do
					if p.Parent then
						table.insert(left, p)
					end
				end
				if #left == 0 then
					return
				end
				local ok, err = pcall(function()
					TeleportService:TeleportAsync(game.PlaceId, left, options)
				end)
				if not ok then
					warn("[Матч] повернення в лобі:", err)
				end
				task.wait(8 * attempt)
			end
		end)
	end
	function start(players, diff, quick)
		local here = {}
		for _, p in players do
			if p.Parent then
				table.insert(here, p)
			end
		end
		if #here > 0 then
			local match = Match.new(done, diff, #here, quick)
			for _, p in here do
				match:add(p)
			end
		end
	end
	start(Players:GetPlayers(), if type(data) == "table" then data.diff else nil)
	-- хто завантажувався довше — теж заходить
	Players.PlayerAdded:Connect(function(p)
		if not p.Character then
			p.CharacterAdded:Wait()
		end
		local match = Match.current
		if match and match.running and (match.calm or match.clock < 90) then
			match:add(p)
		else
			done({ p }, {})
		end
	end)
else
	Lobby.start(launch)
	Lobby.showTop(Stats.top)
	Admin.start()
	local function welcome(player)
		local join = player:GetJoinData()
		local data = join.TeleportData
		if join.SourcePlaceId == game.PlaceId and type(data) == "table" and data.admin == true then
			Admin.grant(player)
		end
	end
	Players.PlayerAdded:Connect(welcome)
	for _, p in Players:GetPlayers() do
		task.spawn(welcome, p)
	end
end
