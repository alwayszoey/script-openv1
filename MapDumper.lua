-- Services.
local playersService = game:GetService("Players")
local userInputService = game:GetService("UserInputService")

-- Constants.
local LIBRARY_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/Lib/rusherx.lua"
local LOGO_ID = "10709819149"
local ALL_SERVICES = "[All Services - Full Dump]"

local localPlayer = playersService.LocalPlayer or playersService.PlayerAdded:Wait()

-- Load the UI library through the custom request function.
local response = request({ Url = LIBRARY_URL, Method = "GET" })
if not response or not response.Success then
	return warn("Failed to load library.")
end

local Library = loadstring(response.Body)()

local Loc = {
	EN = {
		Title = "AxionHub Dump", Sub = "Dump Toolkit",
		Tab1 = "Script Toolkit", Tab2 = "Remote Dumper", Tab3 = "Dump Explorer",
		Decompile = "Decompile ModuleScripts", Master = "Execute Master Dump (.txt)",
		DumpRemotes = "Dump All Remotes (.txt)", EnableSpy = "Enable Remote Spy",
		SaveSpy = "Save Spied Logs (.txt)", ClearSpy = "Clear Captured Logs",
		Target = "Target Service", StartDump = "Start Dump (.txt)",
	},
	TH = {
		Title = "AxionHub Dump", Sub = "ชุดเครื่องมือดัมพ์",
		Tab1 = "ชุดเครื่องมือสคริปต์", Tab2 = "ตัวดึงรีโมท", Tab3 = "สำรวจโครงสร้างข้อมูล",
		Decompile = "ถอดรหัส ModuleScripts", Master = "รันมาสเตอร์ดัมพ์ (.txt)",
		DumpRemotes = "ดัมพ์รีโมททั้งหมด (.txt)", EnableSpy = "เปิดใช้งานตัวดักจับรีโมท",
		SaveSpy = "บันทึกประวัติสปาย (.txt)", ClearSpy = "ล้างประวัติที่บันทึก",
		Target = "บริการเป้าหมาย", StartDump = "เริ่มดัมพ์โครงสร้าง (.txt)",
	},
}

local currentLang = _G.AxionHubLanguage == "TH" and "TH" or "EN"

---@param key string
---@return string
local function L(key)
	return Loc[currentLang][key] or Loc.EN[key] or key
end

---@param title string
---@param description string
local function notify(title, description)
	task.spawn(function()
		pcall(Library.Notification, Library, {
			Title = title, Description = description, Icon = LOGO_ID, Duration = 4,
		})
	end)
end

---@param instance Instance
---@return string
local function getCleanPath(instance)
	local parts = {}
	local current = instance

	while current and current ~= game do
		local name = current.Name
		if name:match("^[%a_][%w_]*$") then
			table.insert(parts, 1, "." .. name)
		else
			table.insert(parts, 1, '["' .. name:gsub('"', '\\"') .. '"]')
		end
		current = current.Parent
	end

	local serviceName = instance:GetFullName():split(".")[1]
	return 'game:GetService("' .. serviceName .. '")' .. table.concat(parts, ""):gsub("^[^%.%[]+", "")
end

---@param instance Instance
---@param depth number
---@return string
local function formatTree(instance, depth)
	local branch = depth > 0 and "|-- " or ""
	return string.format("%s%s[%s] %s", string.rep("    ", depth), branch, instance.ClassName, instance.Name)
end

---@param value any
---@param depth number?
---@return string
local function serializeValue(value, depth)
	depth = depth or 0
	if depth > 3 then return "[Max Depth]" end

	local valueType = typeof(value)

	if valueType == "string" then
		return '"' .. value:gsub('"', '\\"') .. '"'
	elseif valueType == "number" or valueType == "boolean" or valueType == "nil" or valueType == "EnumItem" then
		return tostring(value)
	elseif valueType == "table" then
		local parts, count = {}, 0
		for key, entry in pairs(value) do
			count += 1
			if count > 16 then table.insert(parts, "..."); break end
			table.insert(parts, tostring(key) .. " = " .. serializeValue(entry, depth + 1))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif valueType == "Instance" then
		return getCleanPath(value)
	elseif valueType == "Vector3" then
		return string.format("Vector3(%g, %g, %g)", value.X, value.Y, value.Z)
	elseif valueType == "Vector2" then
		return string.format("Vector2(%g, %g)", value.X, value.Y)
	elseif valueType == "CFrame" then
		local position = value.Position
		return string.format("CFrame(%g, %g, %g)", position.X, position.Y, position.Z)
	elseif valueType == "Color3" then
		return string.format("Color3(%d, %d, %d)", math.floor(value.R * 255), math.floor(value.G * 255), math.floor(value.B * 255))
	elseif valueType == "UDim2" then
		return string.format("UDim2(%g, %g, %g, %g)", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
	end

	return "[" .. valueType .. "]"
end

---@param instance Instance
---@return boolean
local function isRemote(instance)
	return instance:IsA("RemoteEvent") or instance:IsA("RemoteFunction") or instance:IsA("UnreliableRemoteEvent")
end

---@param module Instance
---@return string
local function safeDecompile(module)
	local ok, code = pcall(function()
		return decompile and decompile(module) or "-- Decompile unsupported"
	end)
	return ok and code or "-- Decompile failed"
end

---@param fileName string
---@param content string
local function saveFile(fileName, content)
	if not writefile then return notify("Error", "writefile unsupported") end
	writefile(fileName, content)
	notify("Success", "Saved " .. fileName)
end

---@return table
local function getScanRoots()
	local roots = {
		game:GetService("ReplicatedStorage"), game:GetService("Workspace"), game:GetService("Lighting"),
		game:GetService("StarterGui"), game:GetService("SoundService"), game:GetService("MaterialService"),
	}

	local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerScripts then table.insert(roots, playerScripts) end
	if playerGui then table.insert(roots, playerGui) end
	if localPlayer.Character then table.insert(roots, localPlayer.Character) end

	return roots
end

-- Service list for the explorer dropdown.
local targetOptions = { ALL_SERVICES }
local serviceNames = { "PlayerScripts", "PlayerGui", "LocalPlayer Character" }

for _, service in ipairs(game:GetChildren()) do
	pcall(function() table.insert(serviceNames, service.Name) end)
end

table.sort(serviceNames, function(a, b) return a:lower() < b:lower() end)
for _, name in ipairs(serviceNames) do
	table.insert(targetOptions, name)
end

-- State.
local toolkitState = { decompile = false, running = false }
local explorerState = { target = ALL_SERVICES, decompile = false, running = false }
local spiedCalls = {}
local spyActive = false

local Window = Library:Window({ Name = L("Title"), SubName = L("Sub"), Logo = LOGO_ID })

-- Tab 1: Script Toolkit.
local toolPage = Window:Page({ Name = L("Tab1"), Columns = 1 })
local toolSection = toolPage:Section({ Name = L("Tab1"), Description = "Master dump", Side = 1 })

toolSection:Toggle({
	Name = L("Decompile"), Flag = "ToolkitDecompile", Default = false,
	Callback = function(value) toolkitState.decompile = value end,
})

toolSection:Button({
	Name = L("Master"),
	Callback = function()
		if toolkitState.running then return end
		toolkitState.running = true
		notify("Master Dump", "Starting...")

		task.spawn(function()
			local remotes, modules, prompts, output = {}, {}, {}, {}
			local roots = getScanRoots()

			for _, root in ipairs(roots) do
				pcall(function()
					for _, object in ipairs(root:GetDescendants()) do
						if isRemote(object) then
							table.insert(remotes, object)
						elseif object:IsA("ModuleScript") then
							table.insert(modules, object)
						elseif object:IsA("ProximityPrompt") then
							table.insert(prompts, object)
						end
					end
				end)
			end

			table.insert(output, "-- [AXIONHUB DUMP: READY-TO-SCRIPT WORKSPACE]")
			table.insert(output, "-- Place ID: " .. game.PlaceId .. " | Job ID: " .. game.JobId)
			table.insert(output, "-- Generated: " .. os.date("%Y-%m-%d %H:%M:%S") .. "\n")
			table.insert(output, [[
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local LP = Players.LocalPlayer
local Char = LP.Character or LP.CharacterAdded:Wait()
local HRP = Char:WaitForChild("HumanoidRootPart")

local function fireRemote(remote, ...)
	if remote:IsA("RemoteFunction") then
		return remote:InvokeServer(...)
	end
	remote:FireServer(...)
end
]])

			table.insert(output, "\n-- DISCOVERED REMOTES (" .. #remotes .. ")")
			table.insert(output, "local remotes = {}")
			for index, remote in ipairs(remotes) do
				pcall(function()
					table.insert(output, string.format("remotes[%d] = %s -- %s", index, getCleanPath(remote), remote.ClassName))
				end)
			end

			table.insert(output, "\n-- MODULES (" .. #modules .. ")")
			for _, module in ipairs(modules) do
				pcall(function() table.insert(output, "-- " .. getCleanPath(module)) end)
			end

			table.insert(output, "\n-- PROXIMITY PROMPTS (" .. #prompts .. ")")
			for _, prompt in ipairs(prompts) do
				pcall(function()
					table.insert(output, string.format("-- '%s' | '%s' | %s", prompt.ActionText, prompt.ObjectText, getCleanPath(prompt)))
				end)
			end

			table.insert(output, "\n-- COMPLETE HIERARCHY TREE")

			local function scanBranch(parent, depth)
				for _, child in ipairs(parent:GetChildren()) do
					table.insert(output, formatTree(child, depth))

					if toolkitState.decompile and child:IsA("ModuleScript") then
						local indent = string.rep("    ", depth + 1)
						for line in string.gmatch(safeDecompile(child), "[^\r\n]+") do
							table.insert(output, indent .. line)
						end
					end

					scanBranch(child, depth + 1)
				end
			end

			for _, root in ipairs(roots) do
				pcall(function()
					table.insert(output, string.format("\n[ ROOT: %s ]", root.Name))
					scanBranch(root, 0)
				end)
			end

			saveFile("AxionHubScriptDump_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
			toolkitState.running = false
		end)
	end,
})

-- Tab 2: Remote Dumper and Spy.
local remotePage = Window:Page({ Name = L("Tab2"), Columns = 1 })
local remoteSection = remotePage:Section({ Name = L("Tab2"), Description = "Scanner and runtime spy", Side = 1 })

remoteSection:Button({
	Name = L("DumpRemotes"),
	Callback = function()
		task.spawn(function()
			local output = { "ALL REMOTES DUMP REPORT\n" }
			local count = 0

			for _, root in ipairs(getScanRoots()) do
				pcall(function()
					for _, object in ipairs(root:GetDescendants()) do
						if isRemote(object) then
							count += 1
							local path = getCleanPath(object)
							local method = object:IsA("RemoteFunction") and ":InvokeServer(...)" or ":FireServer(...)"
							table.insert(output, string.format("[%d] %s\n    Path : %s\n    Usage: %s%s\n", count, object.Name, path, path, method))
						end
					end
				end)
			end

			saveFile("AxionHub_AllRemotes_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		end)
	end,
})

pcall(function()
	local oldNamecall
	oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
		if spyActive then
			local method = getnamecallmethod()
			if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" and isRemote(self) then
				table.insert(spiedCalls, {
					name = self.Name, class = self.ClassName, path = getCleanPath(self),
					method = method, args = { ... }, time = os.date("%H:%M:%S"),
				})
			end
		end

		return oldNamecall(self, ...)
	end)
end)

remoteSection:Toggle({
	Name = L("EnableSpy"), Flag = "RemoteSpy", Default = false,
	Callback = function(value) spyActive = value end,
})

remoteSection:Button({
	Name = L("SaveSpy"),
	Callback = function()
		if #spiedCalls == 0 then return notify("Remote Spy", "No captured calls") end

		local output = { "RUNTIME REMOTE SPY\n" }
		for index, call in ipairs(spiedCalls) do
			table.insert(output, string.format("[%d] [%s] %s (%s)", index, call.time, call.name, call.class))
			table.insert(output, "    Path   : " .. call.path)
			table.insert(output, "    Method : :" .. call.method .. "(...)")
			for argIndex, arg in ipairs(call.args) do
				table.insert(output, string.format("      Arg #%d: %s", argIndex, serializeValue(arg)))
			end
			table.insert(output, "")
		end

		saveFile("AxionHub_RemoteSpy_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
	end,
})

remoteSection:Button({
	Name = L("ClearSpy"),
	Callback = function()
		spiedCalls = {}
		notify("Remote Spy", "Cleared")
	end,
})

-- Tab 3: Dump Explorer.
local dumpPage = Window:Page({ Name = L("Tab3"), Columns = 1 })
local dumpSection = dumpPage:Section({ Name = L("Tab3"), Description = "Hierarchy dump", Side = 1 })

dumpSection:Dropdown({
	Name = L("Target"), Flag = "DumpTarget", Default = ALL_SERVICES, Items = targetOptions, Searchable = true,
	Callback = function(value) explorerState.target = value end,
})

dumpSection:Toggle({
	Name = L("Decompile"), Flag = "ExplorerDecompile", Default = false,
	Callback = function(value) explorerState.decompile = value end,
})

dumpSection:Button({
	Name = L("StartDump"),
	Callback = function()
		if explorerState.running then return end
		explorerState.running = true

		task.spawn(function()
			local selected = explorerState.target
			local roots = {}

			if selected == ALL_SERVICES then
				for _, service in ipairs(game:GetChildren()) do
					pcall(function() table.insert(roots, service) end)
				end
			elseif selected == "LocalPlayer Character" then
				if localPlayer.Character then table.insert(roots, localPlayer.Character) end
			else
				local found = localPlayer:FindFirstChild(selected) or game:FindFirstChild(selected)
				if found then table.insert(roots, found) end
			end

			local output = { "DATA DUMP REPORT\n" }

			local function scanHierarchy(parent, depth)
				for _, child in ipairs(parent:GetChildren()) do
					table.insert(output, formatTree(child, depth))

					if explorerState.decompile and child:IsA("ModuleScript") then
						local indent = string.rep("    ", depth + 1)
						for line in string.gmatch(safeDecompile(child), "[^\r\n]+") do
							table.insert(output, indent .. line)
						end
					end

					scanHierarchy(child, depth + 1)
				end
			end

			for _, root in ipairs(roots) do
				pcall(function()
					table.insert(output, string.format("\n[ ROOT: %s ]", root.Name))
					scanHierarchy(root, 0)
				end)
			end

			local safeName = selected:gsub("%W", "")
			saveFile(string.format("AxionHubDump_%s_%s.txt", safeName, game.PlaceId), table.concat(output, "\n"))
			explorerState.running = false
		end)
	end,
})

pcall(Window.Init)
