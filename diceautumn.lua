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
local APPLE_UPGRADES = {
	"Juicy Apples", "Faster Growth", "Bigger Harvest", "Lucky Apples", "Long Reach", "Double Pick", "Apple Combo",
	"Leaf Picker", "Apple Shower", "Rare Shine", "Mega Apples", "Apple Frenzy", "Orchard Mastery",
}
local REBIRTH_UPGRADES = { "Auto Picker" }
local SYNC_INTERVAL = 3
local MAX_INBOX = 200
local REACH_MARGIN = 12
local EMPTY_BATCH_WARNING = 8
local MAX_ID_LENGTH = 7
local COLLECT_MEMORY = 120
local MAX_COLLECT_ATTEMPTS = 2
local MAX_SAMPLES = 3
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

local appleService = networkFolder and networkFolder:FindFirstChild("AppleService")
local collectRemote = appleService and appleService.RF:FindFirstChild("Collect")
local syncRemote = appleService and appleService.RF:FindFirstChild("Sync")
local upgradeRemote = appleService and appleService.RF:FindFirstChild("BuyUpgrade")
local updateEvent = appleService and appleService.RE:FindFirstChild("Update")
local frenzyEvent = appleService and appleService.RE:FindFirstChild("Frenzy")
local rebirthService = networkFolder and networkFolder:FindFirstChild("AppleRebirthService")
local rebirthRemote = rebirthService and rebirthService.RF:FindFirstChild("Rebirth")
local rebirthUpgradeRemote = rebirthService and rebirthService.RF:FindFirstChild("BuyUpgrade")

local Orchard = {
	enabled = { collect = false, rebirth = false, upgrade = false },
	tokens = { collect = 0, rebirth = 0, upgrade = 0 },
	pending = {},
	inbox = {},
	entries = {},
	rejects = 0,
	reach = nil,
	reachLogs = 0,
	needsProximity = false,
	collectedAt = {},
	samples = {},
	connections = {},
	labels = {},
	stats = { collected = 0, seen = 0, lastBatch = "-", rebirths = 0, upgradeCalls = 0, startedAt = 0 },
}

local Settings = { mode = MODE_UNTIL, amount = 1, delay = 0.3, antiAfk = true, warp = true, selected = {},
	collectDelay = 0.3, batchSize = 8, alwaysNear = false, skipOutOfReach = true, warpApples = false, rebirthInterval = 5, rebirthMinApples = 0, rebirthUpgrades = table.clone(REBIRTH_UPGRADES),
	upgradeInterval = 1, buyMax = true, upgrades = table.clone(APPLE_UPGRADES),
}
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

---Small depth-limited dump used when the serializer is not loaded.
---@param value any
---@param depth number
---@return string
local function simpleDump(value, depth)
	if type(value) ~= "table" then
		return tostring(value)
	end

	if depth >= 3 then
		return "{...}"
	end

	local parts, count = {}, 0

	for key, child in pairs(value) do
		count += 1

		if count > 12 then
			table.insert(parts, "...")
			break
		end

		table.insert(parts, tostring(key) .. "=" .. simpleDump(child, depth + 1))
	end

	return "{" .. table.concat(parts, ", ") .. "}"
end

---Print a raw value a limited number of times so the real format can be verified.
---@param kind string
---@param value any
local function sampleLog(kind, value)
	Orchard.samples[kind] = (Orchard.samples[kind] or 0) + 1
	if Orchard.samples[kind] > MAX_SAMPLES then
		return
	end

	log("Sample " .. kind .. " #" .. Orchard.samples[kind] .. " (" .. typeof(value) .. "):")

	if serializer then
		serializer.print(value)
	else
		log(simpleDump(value, 0))
	end
end

---Read a dropdown selection (array or map) into a list of names.
---@param value any
---@return table
local function readSelection(value)
	local result = {}

	if type(value) ~= "table" then
		if value then
			table.insert(result, tostring(value))
		end

		return result
	end

	for key, entry in pairs(value) do
		if type(key) == "number" then
			table.insert(result, tostring(entry))
		elseif entry then
			table.insert(result, tostring(key))
		end
	end

	return result
end

---Queue an apple id for collection.
---@param id any
---@param entry table?
local function queueId(id, entry)
	id = tostring(id)

	if #id > MAX_ID_LENGTH or not id:match("^%d+$") then
		return
	end

	if entry then
		Orchard.entries[id] = entry
	end

	if Orchard.collectedAt[id] or Orchard.pending[id] then
		return
	end

	Orchard.pending[id] = 0
	Orchard.stats.seen += 1
end

---Queue every apple entry ({id, position, variant}) found inside a payload.
---@param value any
---@param depth number
local function queueApples(value, depth)
	if type(value) ~= "table" or depth > 3 then
		return
	end

	local id = rawget(value, "id")

	if id ~= nil and rawget(value, "position") ~= nil then
		queueId(id, value)
		return
	end

	for _, child in pairs(value) do
		queueApples(child, depth + 1)
	end
end

---Count pending apple ids.
---@return number
local function countPending()
	local count = 0

	for _ in pairs(Orchard.pending) do
		count += 1
	end

	return count
end

---Refresh the orchard labels.
local function refreshOrchard()
	local labels = Orchard.labels

	if not labels.collect then
		return
	end

	labels.collect:SetText(string.format("Collected: %d | Pending: %d", Orchard.stats.collected, countPending()))
	labels.rebirth:SetText(string.format("Rebirths: %d | Upgrade calls: %d", Orchard.stats.rebirths, Orchard.stats.upgradeCalls))

	local waiting = Orchard.enabled.collect and Orchard.stats.collected == 0 and os.clock() - Orchard.stats.startedAt > 10

	local reach = Orchard.reach and (math.floor(Orchard.reach) .. " studs") or "?"

	labels.hint:SetText((waiting and "Nothing collected yet. " or "") .. "Seen: " .. Orchard.stats.seen .. " | last batch: " .. Orchard.stats.lastBatch .. " | reach: " .. reach .. (Settings.alwaysNear and " | near mode" or ""))
end

---Start a named loop and cancel the previous one.
---@param name string
---@param loop function
local function startLoop(name, loop)
	Orchard.tokens[name] += 1

	local token = Orchard.tokens[name]

	task.spawn(function()
		loop(function()
			return Orchard.enabled[name] and Orchard.tokens[name] == token
		end)
	end)
end

---Warp the player to a zone part.
---@param zoneName string
local function warpToZone(zoneName)
	local zones = workspace:FindFirstChild("Zones")
	local zonePart = zones and zones:FindFirstChild(zoneName)
	local root = getRoot()

	if zonePart and root then
		root.CFrame = zonePart.CFrame + Vector3.new(0, 4, 0)
	end
end

---Fetch the current apples from the server and queue them.
---@return number
local function syncApples()
	if not syncRemote then
		return 0
	end

	local success, result = pcall(function()
		return syncRemote:InvokeServer()
	end)

	if not success then
		return 0
	end

	sampleLog("Sync", result)
	queueApples(result, 0)

	return type(result) == "table" and #result or 0
end

---Print the current collect state to the console.
local function dumpAppleInfo()
	local folder = workspace:FindFirstChild("AutumnApples")

	log("--- Apple info ---")
	log("Models:", folder and #folder:GetChildren() or "missing", "| pending:", countPending(), "| seen:", Orchard.stats.seen, "| collected:", Orchard.stats.collected)
	log("Reach:", Orchard.reach, "| move near:", Settings.alwaysNear)
	log("Server apples from Sync:", syncApples())
end

---Count the ids the server accepted in a collect result.
---@param result any
---@return table
local function acceptedIds(result)
	local accepted = {}

	if type(result) ~= "table" then
		return accepted
	end

	for key in pairs(result) do
		table.insert(accepted, tostring(key))
	end

	return accepted
end

---Pick the closest pending apples first and remember how far each one is.
---@return table, table
local function pickBatch()
	local root = getRoot()
	local candidates = {}

	for id in pairs(Orchard.pending) do
		local entry = Orchard.entries[id]
		local distance = math.huge

		if root and entry and typeof(entry.position) == "Vector3" then
			distance = (root.Position - entry.position).Magnitude
		end

		table.insert(candidates, { id = id, distance = distance })
	end

	table.sort(candidates, function(left, right)
		return left.distance < right.distance
	end)

	-- Once the server's reach is known, do not waste calls on apples beyond it.
	local limit = (Orchard.reach and Settings.skipOutOfReach) and (Orchard.reach + REACH_MARGIN) or math.huge
	local batch, distances = {}, {}

	-- Every few batches probe just past the known reach in case it is larger.
	Orchard.pickCount = (Orchard.pickCount or 0) + 1
	local probing = limit ~= math.huge and Orchard.pickCount % 10 == 0

	for _, candidate in ipairs(candidates) do
		local skip = probing and candidate.distance <= limit

		if not probing and candidate.distance > limit then
			break
		end

		if not skip then
			table.insert(batch, candidate.id)
			distances[candidate.id] = candidate.distance

			if #batch >= Settings.batchSize then
				break
			end
		end
	end

	return batch, distances
end

---Format distances for the console.
---@param list table
---@return string
local function formatDistances(list)
	local parts = {}

	for _, value in ipairs(list) do
		table.insert(parts, value == math.huge and "?" or tostring(math.floor(value)))
	end

	return table.concat(parts, ",")
end

---Collect queued apples in batches.
---@param isActive function
local function collectLoop(isActive)
	local lastSync = 0

	while isActive() do
		-- Events can be missed, so ask the server for the full list now and then.
		if os.clock() - lastSync > SYNC_INTERVAL then
			lastSync = os.clock()
			task.spawn(syncApples)
		end

		local inbox = Orchard.inbox
		Orchard.inbox = {}

		for _, arguments in ipairs(inbox) do
			for index = 1, arguments.n do
				queueApples(arguments[index], 0)
			end
		end

		local batch, distances = pickBatch()

		if #batch > 0 then
			-- Optional: move next to the apple before collecting.
			if Settings.alwaysNear then
				local entry = Orchard.entries[batch[1]]
				local root = getRoot()

				if entry and typeof(entry.position) == "Vector3" and root then
					root.CFrame = CFrame.new(entry.position + Vector3.new(0, 3, 0))
				end
			end

			local success, result = pcall(function()
				return collectRemote:InvokeServer(batch)
			end)

			sampleLog("Collect result", result)

			local accepted = acceptedIds(result)
			local acceptedSet = {}
			local acceptedDistances, rejectedDistances = {}, {}

			for _, id in ipairs(accepted) do
				acceptedSet[id] = true
			end

			for _, id in ipairs(batch) do
				if acceptedSet[id] then
					table.insert(acceptedDistances, distances[id])

					-- The farthest accepted apple tells how far the server lets us reach.
					if distances[id] ~= math.huge then
						Orchard.reach = math.max(Orchard.reach or 0, distances[id])
					end
				else
					table.insert(rejectedDistances, distances[id])
				end
			end

			-- Log the first batches so the real reach can be read from the console.
			if Orchard.reachLogs < 6 then
				Orchard.reachLogs += 1
				log("Batch distances | accepted:", formatDistances(acceptedDistances), "| rejected:", formatDistances(rejectedDistances))
			end

			Orchard.stats.lastBatch = string.format("%d/%d accepted", #accepted, #batch)

			if success then
				Orchard.stats.collected += #accepted
				Orchard.rejects = #accepted == 0 and Orchard.rejects + 1 or 0

				if Orchard.rejects == EMPTY_BATCH_WARNING then
					setStatus("Nothing accepted, stand closer to apples or upgrade Long Reach.")
				end
			end

			for _, id in ipairs(batch) do
				local attempts = (Orchard.pending[id] or 0) + 1
				Orchard.pending[id] = nil

				-- Retry ids the server did not accept, up to the attempt limit.
				if acceptedSet[id] or attempts > MAX_COLLECT_ATTEMPTS then
					Orchard.collectedAt[id] = os.clock()
					Orchard.entries[id] = nil
				elseif success then
					Orchard.pending[id] = attempts
				end
			end

			refreshOrchard()
		end

		-- Forget old ids so the memory does not grow forever.
		for id, timestamp in pairs(Orchard.collectedAt) do
			if os.clock() - timestamp > COLLECT_MEMORY then
				Orchard.collectedAt[id] = nil
			end
		end

		task.wait(math.max(Settings.collectDelay, 0.1))
	end
end

---Start auto collecting apples from anywhere.
local function startCollect()
	if not collectRemote then
		notify("Auto Apple Rune", "Collect remote not found.")
		return
	end

	Orchard.stats.startedAt = os.clock()
	Orchard.rejects = 0
	Orchard.reachLogs = 0

	if Settings.warpApples then
		warpToZone("AppleArea")
	end

	startLoop("collect", collectLoop)
end

---Rebirth and buy rebirth upgrades on an interval.
---@param isActive function
local function rebirthLoop(isActive)
	while isActive() do
		local apples = getApples()
		local ready = Settings.rebirthMinApples <= 0 or not apples or apples >= Settings.rebirthMinApples

		if ready and rebirthRemote then
			local success, result = pcall(function()
				return rebirthRemote:InvokeServer()
			end)

			sampleLog("Rebirth", result)

			if success and result ~= false and result ~= nil then
				Orchard.stats.rebirths += 1
			end
		end

		if rebirthUpgradeRemote then
			for _, name in ipairs(Settings.rebirthUpgrades) do
				pcall(function()
					return rebirthUpgradeRemote:InvokeServer(name, false)
				end)

				task.wait(0.1)
			end
		end

		refreshOrchard()

		local deadline = os.clock() + Settings.rebirthInterval

		while isActive() and os.clock() < deadline do
			task.wait(0.25)
		end
	end
end

---Buy the selected apple upgrades on an interval.
---@param isActive function
local function upgradeLoop(isActive)
	while isActive() do
		for _, name in ipairs(Settings.upgrades) do
			if not isActive() then
				break
			end

			local success, result = pcall(function()
				return upgradeRemote:InvokeServer(name, Settings.buyMax)
			end)

			sampleLog("Upgrade", result)

			if success then
				Orchard.stats.upgradeCalls += 1
			end

			task.wait(0.1)
		end

		refreshOrchard()
		task.wait(Settings.upgradeInterval)
	end
end

---Connect the apple events once.
local function connectAppleEvents()
	local function onAppleEvent(kind)
		return function(...)
			if not Orchard.enabled.collect then
				return
			end

			-- Keep the handler cheap, the collect loop scans the payload later.
			local arguments = table.pack(...)
			sampleLog(kind, arguments)

			table.insert(Orchard.inbox, arguments)

			if #Orchard.inbox > MAX_INBOX then
				table.remove(Orchard.inbox, 1)
			end
		end
	end

	if updateEvent then
		table.insert(Orchard.connections, updateEvent.OnClientEvent:Connect(onAppleEvent("Update event")))
	end

	if frenzyEvent then
		table.insert(Orchard.connections, frenzyEvent.OnClientEvent:Connect(onAppleEvent("Frenzy event")))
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

	local orchardPage = window:Page({ Name = "Orchard", Icon = getIcon("apple"), Columns = 2 })

	local collectSection = orchardPage:Section({ Name = "Auto Collect", Description = "Apples go to you from anywhere", Icon = getIcon("apple"), Side = 1 })

	collectSection:Toggle({
		Name = "Auto Collect Apples",
		Default = false,
		Callback = function(state)
			Orchard.enabled.collect = state

			if state then
				startCollect()
			end
		end,
	})

	collectSection:Slider({
		Name = "Collect delay",
		Flag = "CollectDelay",
		Min = 0.1,
		Max = 2,
		Default = Settings.collectDelay,
		Decimals = 0.01,
		Suffix = "s",
		Callback = function(value)
			Settings.collectDelay = value
		end,
	})

	collectSection:Slider({
		Name = "Apples per batch",
		Flag = "BatchSize",
		Min = 1,
		Max = 20,
		Default = Settings.batchSize,
		Decimals = 1,
		Callback = function(value)
			Settings.batchSize = math.floor(value)
		end,
	})

	collectSection:Toggle({
		Name = "Warp to apple field on start",
		Flag = "WarpApples",
		Default = false,
		Callback = function(state)
			Settings.warpApples = state
		end,
	})

	collectSection:Toggle({
		Name = "Skip apples out of reach",
		Flag = "SkipOutOfReach",
		Default = true,
		Callback = function(state)
			Settings.skipOutOfReach = state
		end,
	})

	collectSection:Toggle({
		Name = "Move near apples (warps)",
		Flag = "AlwaysNear",
		Default = false,
		Callback = function(state)
			Settings.alwaysNear = state
		end,
	})

	collectSection:Button({
		Name = "Dump apple info (console)",
		Icon = getIcon("search"),
		Callback = function()
			task.spawn(dumpAppleInfo)
		end,
	})

	local statsOrchard = orchardPage:Section({ Name = "Orchard Status", Description = "Live status", Icon = getIcon("chart-column"), Side = 1 })

	Orchard.labels.collect = statsOrchard:Label("Collected: 0 | Pending: 0")
	Orchard.labels.rebirth = statsOrchard:Label("Rebirths: 0 | Upgrade calls: 0")
	Orchard.labels.hint = statsOrchard:Label("OK")

	local rebirthSection = orchardPage:Section({ Name = "Auto Rebirth", Description = "Rebirth and buy rebirth upgrades", Icon = getIcon("refresh-cw"), Side = 2 })

	rebirthSection:Toggle({
		Name = "Auto Rebirth",
		Default = false,
		Callback = function(state)
			Orchard.enabled.rebirth = state

			if state then
				startLoop("rebirth", rebirthLoop)
			end
		end,
	})

	rebirthSection:Slider({
		Name = "Rebirth interval",
		Flag = "RebirthInterval",
		Min = 1,
		Max = 60,
		Default = Settings.rebirthInterval,
		Decimals = 1,
		Suffix = "s",
		Callback = function(value)
			Settings.rebirthInterval = value
		end,
	})

	rebirthSection:Textbox({
		Name = "Min apples to rebirth (0 = always try)",
		Flag = "RebirthMinApples",
		Default = "0",
		Placeholder = "0",
		Numeric = true,
		Finished = true,
		Callback = function(text)
			Settings.rebirthMinApples = tonumber(text) or 0
		end,
	})

	rebirthSection:Dropdown({
		Name = "Rebirth upgrades",
		Flag = "RebirthUpgrades",
		Items = REBIRTH_UPGRADES,
		Default = REBIRTH_UPGRADES,
		Multi = true,
		Callback = function(value)
			Settings.rebirthUpgrades = readSelection(value)
		end,
	})

	local upgradeSection = orchardPage:Section({ Name = "Auto Upgrade", Description = "Buys apple upgrades", Icon = getIcon("sparkles"), Side = 2 })

	upgradeSection:Toggle({
		Name = "Auto Upgrade",
		Default = false,
		Callback = function(state)
			Orchard.enabled.upgrade = state

			if state then
				if upgradeRemote then
					startLoop("upgrade", upgradeLoop)
				else
					notify("Auto Apple Rune", "Upgrade remote not found.")
				end
			end
		end,
	})

	upgradeSection:Dropdown({
		Name = "Upgrades",
		Flag = "AppleUpgrades",
		Items = APPLE_UPGRADES,
		Default = APPLE_UPGRADES,
		Multi = true,
		Callback = function(value)
			Settings.upgrades = readSelection(value)
		end,
	})

	upgradeSection:Slider({
		Name = "Upgrade interval",
		Flag = "UpgradeInterval",
		Min = 0.2,
		Max = 10,
		Default = Settings.upgradeInterval,
		Decimals = 0.1,
		Suffix = "s",
		Callback = function(value)
			Settings.upgradeInterval = value
		end,
	})

	upgradeSection:Toggle({
		Name = "Buy max",
		Flag = "BuyMax",
		Default = true,
		Callback = function(state)
			Settings.buyMax = state
		end,
	})

	uiLib:CreateSettingsPage(window)

	local improved, improveError = pcall(improveWindowUi, window)
	if not improved then
		log("Window ui tweaks failed:", improveError)
	end
end

---Clean up everything this script created.
function RuneRoller.detach()
	RuneRoller.running = false

	for name in pairs(Orchard.enabled) do
		Orchard.enabled[name] = false
	end

	for _, connection in ipairs(Orchard.connections) do
		pcall(connection.Disconnect, connection)
	end

	table.clear(Orchard.connections)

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
	log("Serializer:", serializer and "loaded" or "missing (using simple dump)")

	-- Keep the player from being kicked for idling.
	localPlayer.Idled:Connect(function()
		if not Settings.antiAfk then
			return
		end

		virtualUser:CaptureController()
		virtualUser:ClickButton2(Vector2.new())
	end)

	log("Building interface... icons:", icons and "ok" or "missing", "| roll remote:", rollRemote and "ok" or "missing")
	connectAppleEvents()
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
