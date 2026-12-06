-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Initialize Luraph globals if they do not exist.
loadstring("getfenv().LPH_NO_VIRTUALIZE = function(...) return ... end")()

getfenv().PP_SCRAMBLE_NUM = function(...) return ... end
getfenv().PP_SCRAMBLE_STR = function(...) return ... end
getfenv().PP_SCRAMBLE_RE_NUM = function(...) return ... end

local RuneRoller = {
	running = false,
	counts = {},
	runeToggles = {},
	stats = { rolls = 0, hits = 0, maxed = 0, startedAt = 0, lastRune = "-", apples = "?" },
}

-- Constants.
local RUNE_NAMES = { "Seedling", "Sprout", "Clover", "Maple", "Glyph", "Phoenix", "Harvest Moon", "Eternal Orchard" }
local MODE_LOOP = "Loop forever"
local MODE_UNTIL = "Stop on selected rune"
local DEFAULT_MYTHICAL_INDEX = 6
local ZONE_RADIUS = 35
local MAX_FAILS = 5
local UI_LIB_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/Lib/rusherx.lua"
local ICONS_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/assets/dist/Icons.lua"
local SERIALIZER_URL = "https://raw.githubusercontent.com/Awakenchan/GcViewerV2/refs/heads/main/Utility/Data2Code%40Amity.lua"

-- Services.
local playersService = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local virtualUser = game:GetService("VirtualUser")

-- State.
local localPlayer = playersService.LocalPlayer
local networkFolder = replicatedStorage:WaitForChild("Network", 15)
local runeService = networkFolder and networkFolder:WaitForChild("AppleRuneService", 15)
local rollRemote = runeService and runeService:WaitForChild("RF", 5) and runeService.RF:WaitForChild("Roll", 5)
local travelRemote = networkFolder and networkFolder:FindFirstChild("AutumnService") and networkFolder.AutumnService.RF:FindFirstChild("Travel")

local Settings = { mode = MODE_UNTIL, amount = 1, delay = 0.3, antiAfk = true, warp = true, selected = {} }
local uiLib = nil
local icons = nil
local serializer = nil
local altarModel = nil
local dataController = nil
local loggedResults = 0
local syncingToggle = false
local autoRollToggle = nil
local statLabels = {}

---Print a debug line to the console and the executor console.
---@param ... any
local function log(...)
	local parts = {}

	for _, value in ipairs({ ... }) do
		table.insert(parts, tostring(value))
	end

	local line = "[AutoAppleRune] " .. table.concat(parts, " ")

	print(line)
	pcall(rconsoleprint, line .. "\n")
end

---Update the status label.
---@param text string
local function setStatus(text)
	log(text)

	if statLabels.status then
		pcall(statLabels.status.SetText, statLabels.status, "Status: " .. text)
	end
end

---Fetch a url body with the custom request function.
---@param url string
---@return string?
local function fetchBody(url)
	local success, response = pcall(request, { Url = url, Method = "GET" })
	if success and response and response.Body and response.Body ~= "" then
		return response.Body
	end
end

---Load the ui library.
---@return table?
local function loadUiLib()
	local body = fetchBody(UI_LIB_URL)
	local chunk = body and loadstring(body)
	if not chunk then
		return
	end

	local success, lib = pcall(chunk)
	return success and lib or nil
end

---Load the icons table. The dist file is a bundle, so only the first module is used.
---@return table?
local function loadIcons()
	local body = fetchBody(ICONS_URL)
	if not body then
		return
	end

	local cut = body:find("}%s*end%s*function%s+a%.c%(%)")
	local chunk = loadstring(cut and body:sub(1, cut) or body)
	if not chunk then
		return
	end

	local success, result = pcall(chunk)
	return success and type(result) == "table" and result or nil
end

---Get an icon id (without the rbxassetid prefix) by name.
---@param name string
---@return string?
local function getIcon(name)
	local value = icons and icons[name]
	if type(value) ~= "string" then
		return
	end

	return (value:gsub("rbxassetid://", ""))
end

---Load the Data2Code serializer for inspecting unknown results.
local function loadSerializer()
	local body = fetchBody(SERIALIZER_URL)
	local chunk = body and loadstring(body)
	if not chunk then
		return
	end

	local success, class = pcall(chunk)
	if success then
		serializer = class
	end
end

---Send a library notification without yielding the caller.
---@param title string
---@param description string
local function notify(title, description)
	if not uiLib then
		return
	end

	task.spawn(function()
		pcall(function()
			uiLib:Notify({ Title = title, Description = description, Duration = 6, Icon = getIcon("apple") })
		end)
	end)
end

---Convert a rune id (index or name) into a rune index.
---@param id any
---@return number?
local function runeIndexOf(id)
	if type(id) == "number" then
		return id
	end

	local name = (tostring(id):lower():gsub("[_%-]", " "):gsub("%s*rune$", ""))

	for index, runeName in ipairs(RUNE_NAMES) do
		if runeName:lower() == name then
			return index
		end
	end
end

---Read the first rune rarity named Mythical from the game's UI.
---@return number
local function findMythicalIndex()
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return DEFAULT_MYTHICAL_INDEX
	end

	local frames = {}

	for _, descendant in ipairs(playerGui:GetDescendants()) do
		if descendant:IsA("Frame") and descendant.Name:match(" Rune$") then
			frames[descendant.Name] = descendant
		end
	end

	for index, name in ipairs(RUNE_NAMES) do
		local frame = frames[name .. " Rune"]
		local rarity = frame and frame:FindFirstChild("Rarity")

		if rarity and rarity:IsA("TextLabel") and rarity.Text:lower():find("mythic") then
			return index
		end
	end

	return DEFAULT_MYTHICAL_INDEX
end

---Get the local apple count from the game's data controller.
---@return number?
local function getApples()
	local success, value = pcall(function()
		-- Drop identity so the game module cannot see our environment.
		setthreadidentity(2)
		dataController = dataController or require(replicatedStorage.Framework.Features.Data.DataController)
		return dataController.Inventory.Apples()
	end)

	setthreadidentity(8)

	if success and type(value) == "number" then
		return value
	end
end

---Get the local player's root part.
---@return BasePart?
local function getRoot()
	local character = localPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

---Get the center of the rune altar.
---@return CFrame?
local function getCenterCFrame()
	if not altarModel or not altarModel.Parent then
		altarModel = workspace:FindFirstChild("AppleRuneAltar", true)
	end

	if altarModel then
		local base = altarModel:FindFirstChild("Base")
		return (base and base:IsA("BasePart")) and base.CFrame or altarModel:GetPivot()
	end

	-- Fallback to the zone marker when the altar is not streamed in.
	local zones = workspace:FindFirstChild("Zones")
	local zonePart = zones and zones:FindFirstChild("AppleRunes")

	return zonePart and zonePart.CFrame
end

---Warp the player to the middle of the altar.
---@return boolean
local function warpToAltar()
	if not Settings.warp then
		return true
	end

	local center = getCenterCFrame()

	if not center and travelRemote then
		-- Travel to the event first so the altar can stream in.
		pcall(function()
			return travelRemote:InvokeServer()
		end)

		local deadline = os.clock() + 8

		repeat
			task.wait(0.25)
			center = getCenterCFrame()
		until center or os.clock() > deadline
	end

	local root = getRoot()
	if not center or not root then
		return false
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = center + Vector3.new(0, 4, 0)

	return true
end

---Check if the player is still inside the altar zone.
---@return boolean
local function isInZone()
	if not Settings.warp then
		return true
	end

	local center = getCenterCFrame()
	local root = getRoot()

	if not center or not root then
		return false
	end

	return (root.Position - center.Position).Magnitude <= ZONE_RADIUS
end

---Check if any rune is selected.
---@return boolean
local function hasSelection()
	for _, state in pairs(Settings.selected) do
		if state then
			return true
		end
	end

	return false
end

---Normalize the roll result into a list of {id, stacks, maxed} entries.
---@param result any
---@return table
local function parseEntries(result)
	local entries = {}

	if type(result) ~= "table" then
		return entries
	end

	if result.id ~= nil then
		return { result }
	end

	for _, entry in ipairs(result.results or result.rolls or result) do
		if type(entry) == "table" and entry.id ~= nil then
			table.insert(entries, entry)
		end
	end

	return entries
end

---Refresh the stats labels.
local function refreshStats()
	if not statLabels.totals then
		return
	end

	local elapsed = math.max(os.clock() - RuneRoller.stats.startedAt, 1)
	local counts = {}

	for index, name in ipairs(RUNE_NAMES) do
		table.insert(counts, string.format("%s %d", name, RuneRoller.counts[index] or 0))
	end

	statLabels.totals:SetText(string.format("Rolls: %d | Hits: %d | Maxed: %d", RuneRoller.stats.rolls, RuneRoller.stats.hits, RuneRoller.stats.maxed))
	statLabels.last:SetText(string.format("Last: %s | %.1f rolls/s | Apples: %s", RuneRoller.stats.lastRune, RuneRoller.stats.rolls / elapsed, tostring(RuneRoller.stats.apples)))
	statLabels.counts:SetText(table.concat(counts, ", "))
end

---Stop rolling and sync the toggle.
---@param reason string?
local function stopRolling(reason)
	RuneRoller.running = false

	-- Guard so Toggle:Set does not re-enter the callback.
	if autoRollToggle and not syncingToggle then
		syncingToggle = true
		pcall(autoRollToggle.Set, autoRollToggle, false)
		syncingToggle = false
	end

	if reason then
		setStatus(reason)
		notify("Auto Apple Rune", reason)
	end
end

---Handle one roll result and return the best selected rune index hit.
---@param result any
---@return number?
local function handleResult(result)
	local entries = parseEntries(result)

	if #entries == 0 then
		RuneRoller.stats.rolls += Settings.amount
		return nil
	end

	local bestHit = nil

	for _, entry in ipairs(entries) do
		RuneRoller.stats.rolls += 1

		-- Maxed runes refund currency and do not count as obtained.
		if entry.maxed then
			RuneRoller.stats.maxed += 1
			continue
		end

		local index = runeIndexOf(entry.id)
		if not index then
			continue
		end

		RuneRoller.counts[index] = (RuneRoller.counts[index] or 0) + 1
		RuneRoller.stats.lastRune = RUNE_NAMES[index] or tostring(entry.id)

		if Settings.selected[index] and (not bestHit or index > bestHit) then
			bestHit = index
		end
	end

	return bestHit
end

---Main rolling loop.
local function rollLoop()
	local fails = 0

	while RuneRoller.running do
		if Settings.mode == MODE_UNTIL and not hasSelection() then
			stopRolling("No rune selected.")
			break
		end

		-- Stop before rolling if apples run out.
		local apples = getApples()
		RuneRoller.stats.apples = apples or "?"
		setStatus("Rolling x" .. Settings.amount .. " | apples " .. tostring(apples or "?"))

		if apples and apples <= 0 then
			stopRolling("Not enough Apples, stopped.")
			break
		end

		if not isInZone() then
			warpToAltar()
		end

		local success, result = pcall(function()
			return rollRemote:InvokeServer(Settings.amount)
		end)

		if not success or not result then
			fails += 1
			setStatus("Roll failed (" .. fails .. "/" .. MAX_FAILS .. "): " .. tostring(result))

			if type(result) == "string" and result:lower():find("enough") then
				stopRolling("Not enough Apples, stopped.")
				break
			end

			-- Warp back onto the altar after repeated failures.
			if fails >= MAX_FAILS then
				warpToAltar()
				fails = 0
			end

			task.wait(0.5)
			continue
		end

		fails = 0

		-- Dump the first few raw results so the real format can be verified.
		if loggedResults < 3 then
			loggedResults += 1
			log("Roll result #" .. loggedResults .. " (type " .. typeof(result) .. "):")

			if serializer then
				serializer.print(result)
			else
				log(tostring(result))
			end
		end

		if #parseEntries(result) == 0 then
			-- Unknown result shape: stop instead of rolling blindly.
			stopRolling("Unknown roll result format, check the console.")
			break
		end

		local hit = handleResult(result)

		if hit and Settings.mode == MODE_UNTIL then
			RuneRoller.stats.hits += 1
			refreshStats()
			stopRolling("Got " .. RUNE_NAMES[hit] .. " Rune!")
			break
		end

		refreshStats()
		task.wait(Settings.delay)
	end
end

---Start rolling.
local function startRolling()
	if RuneRoller.running then
		return
	end

	if not rollRemote then
		stopRolling("Roll remote not found.")
		return
	end

	RuneRoller.running = true
	RuneRoller.stats.startedAt = os.clock()
	setStatus("Started")

	task.spawn(function()
		-- Warp first so the altar streams in before rolling.
		warpToAltar()
		rollLoop()
	end)
end

---Read a dropdown callback value as a string.
---@param value any
---@return string
local function readChoice(value)
	if type(value) == "table" then
		value = value[1]
	end

	return tostring(value)
end

---Set a rune selection and sync its toggle.
---@param index number
---@param state boolean
local function setRune(index, state)
	Settings.selected[index] = state

	local toggle = RuneRoller.runeToggles[index]
	if toggle then
		pcall(toggle.Set, toggle, state)
	end
end

---Build the interface.
local function buildInterface()
	local mythicalIndex = findMythicalIndex()

	local window = uiLib:Window({
		Name = "Auto Apple Rune",
		SubName = "Autumn Event",
		Logo = getIcon("apple") or "0",
		Folder = "AutoAppleRune",
		MenuKeybind = Enum.KeyCode.RightControl,
		FloatingButton = true,
		Blur = true,
	})

	window:Category("Autumn")

	local page = window:Page({ Name = "Rune Roller", Icon = getIcon("dices"), Columns = 2 })

	local rollSection = page:Section({ Name = "Auto Roll", Description = "Warps to the altar and rolls", Icon = getIcon("dices"), Side = 1 })

	autoRollToggle = rollSection:Toggle({
		Name = "Auto Roll Rune",
		Default = false,
		Callback = function(state)
			if syncingToggle then
				return
			end

			if state then
				startRolling()
			else
				stopRolling()
			end
		end,
	})

	rollSection:Dropdown({
		Name = "Mode",
		Flag = "RollMode",
		Items = { MODE_LOOP, MODE_UNTIL },
		Default = MODE_UNTIL,
		Callback = function(value)
			Settings.mode = readChoice(value)
		end,
	})

	rollSection:Dropdown({
		Name = "Roll amount",
		Flag = "RollAmount",
		Items = { "x1", "x100" },
		Default = "x1",
		Callback = function(value)
			Settings.amount = readChoice(value) == "x100" and 100 or 1
		end,
	})

	rollSection:Slider({
		Name = "Delay",
		Flag = "RollDelay",
		Min = 0.05,
		Max = 2,
		Default = Settings.delay,
		Decimals = 0.01,
		Suffix = "s",
		Callback = function(value)
			Settings.delay = value
		end,
	})

	rollSection:Toggle({
		Name = "Anti-AFK",
		Flag = "AntiAfk",
		Default = true,
		Callback = function(state)
			Settings.antiAfk = state
		end,
	})

	rollSection:Toggle({
		Name = "Warp to altar",
		Flag = "WarpAltar",
		Default = true,
		Callback = function(state)
			Settings.warp = state
		end,
	})

	local statsSection = page:Section({ Name = "Stats", Description = "Live roll statistics", Icon = getIcon("chart-column"), Side = 1 })

	statLabels.status = statsSection:Label("Status: idle")
	statLabels.totals = statsSection:Label("Rolls: 0 | Hits: 0 | Maxed: 0")
	statLabels.last = statsSection:Label("Last: -")
	statLabels.counts = statsSection:Label("-")

	local runeSection = page:Section({ Name = "Target Runes", Description = "Tick the runes to stop on", Icon = getIcon("gem"), Side = 2 })

	for index, name in ipairs(RUNE_NAMES) do
		RuneRoller.runeToggles[index] = runeSection:Toggle({
			Name = name .. " Rune",
			Flag = "Rune" .. index,
			Default = false,
			Callback = function(state)
				Settings.selected[index] = state
			end,
		})
	end

	runeSection:Button({
		Name = "Mythical and above",
		Icon = getIcon("sparkles"),
		Callback = function()
			for index = 1, #RUNE_NAMES do
				setRune(index, index >= mythicalIndex)
			end
		end,
	})

	runeSection:Button({
		Name = "Clear selection",
		Icon = getIcon("x"),
		Callback = function()
			for index = 1, #RUNE_NAMES do
				setRune(index, false)
			end
		end,
	})

	uiLib:CreateSettingsPage(window)
end

---Clean up everything this script created.
function RuneRoller.detach()
	RuneRoller.running = false

	if uiLib then
		pcall(uiLib.Unload, uiLib)
	end
end

---Initialize the script.
local function initializeScript()
	log("Loading ui library...")
	uiLib = loadUiLib()
	assert(uiLib, "Failed to load the ui library (check request / url).")

	-- Optional pieces must never stop the ui from showing.
	pcall(function()
		icons = loadIcons()
	end)

	pcall(loadSerializer)

	-- Keep the player from being kicked for idling.
	localPlayer.Idled:Connect(function()
		if not Settings.antiAfk then
			return
		end

		virtualUser:CaptureController()
		virtualUser:ClickButton2(Vector2.new())
	end)

	log("Building interface... icons:", icons and "ok" or "missing", "| roll remote:", rollRemote and "ok" or "missing")
	buildInterface()
	notify("Auto Apple Rune", "Loaded.")
	log("Ready.")
end

---This is called when initialization errors.
---@param error string
local function onInitializeError(error)
	warn("Failed to initialize.")
	warn(error)
	warn(debug.traceback())
	pcall(rconsoleprint, "[AutoAppleRune] ERROR: " .. tostring(error) .. "\n")
end

-- Detach the previous instance before starting a new one.
if shared.RuneRoller then
	shared.RuneRoller.detach()
end

shared.RuneRoller = RuneRoller

xpcall(initializeScript, onInitializeError)
