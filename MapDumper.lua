-- AxionHub Dump (UI-fixed version, built for UiLib.lua)

-- Services.
local playersService = game:GetService("Players")

-- Constants.
local LIB_FILE = "UiLib.lua"   -- วางไฟล์ UiLib.lua ไว้ใน workspace ของ executor
local LIB_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/Lib/rusherx.lua" -- แก้เป็น raw URL ของ UiLib.lua ที่คุณอัปโหลดเอง
local ICONS_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/assets/dist/Icons.lua"
local ICONS_CACHE = "AxionHub_IconsCache.lua"
local LOGO_ID = "10709819149"
local ALL_SERVICES = "[All Services - Full Dump]"
local YIELD_EVERY = 1500   -- yield ทุก N instance กันเกมค้าง
local MAX_SPY_LOGS = 2000  -- กัน memory บวม

local localPlayer = playersService.LocalPlayer or playersService.PlayerAdded:Wait()

-- Load library: local file first, then URL.
local function loadLibrary()
	if isfile and readfile and isfile(LIB_FILE) then
		local ok, lib = pcall(function() return loadstring(readfile(LIB_FILE))() end)
		if ok and lib then return lib end
	end
	local ok, lib = pcall(function()
		local body
		if request then
			local res = request({ Url = LIB_URL, Method = "GET" })
			body = res and res.Success and res.Body
		else
			body = game:HttpGet(LIB_URL)
		end
		return loadstring(body)()
	end)
	return ok and lib or nil
end

local Library = loadLibrary()
if not Library then
	return warn("[AxionHub] Failed to load UI library.")
end

-- Icons: ดึงชุด Lucide จาก Icons.lua (ไฟล์ bundle ใช้ loadstring ตรงๆ ไม่ได้ จึงอ่านด้วย pattern)
local function parseIcons(body)
	local map = {}
	if type(body) ~= "string" then return map end
	local cut = body:find("end function a.c()", 1, true)
	local lucide = cut and body:sub(1, cut) or body
	for key, id in lucide:gmatch('([%w%-_]+)"?%]?%s*=%s*"rbxassetid://(%d+)"') do
		map[key] = id
	end
	return map
end

local function loadIcons()
	if isfile and readfile and isfile(ICONS_CACHE) then
		local okRead, cached = pcall(readfile, ICONS_CACHE)
		local map = okRead and parseIcons(cached) or {}
		if next(map) then return map end
	end
	local ok, body = pcall(function()
		if request then
			local res = request({ Url = ICONS_URL, Method = "GET" })
			return res and res.Success and res.Body
		end
		return game:HttpGet(ICONS_URL)
	end)
	local map = ok and parseIcons(body) or {}
	if next(map) and writefile then pcall(writefile, ICONS_CACHE, body) end
	return map
end

-- ไอคอนที่ใช้จริง (ค่าจาก Icons.lua) ฝังไว้ในสคริปต์ ไม่ต้องพึ่งเน็ตหรือการแกะไฟล์
local IconMap = {
	["wrench"] = "112148279212860",
	["radar"] = "138528222906635",
	["folder-tree"] = "85577554337861",
	["zap"] = "130551565616516",
	["activity"] = "94212016861936",
	["bug"] = "83626408925438",
	["settings"] = "80758916183665",
}
-- ถ้าอยากใช้ชื่ออื่นจาก Icons.lua ให้ตั้ง USE_ICON_LIBRARY = true (โหลดทับ/เพิ่มจากไฟล์)
local USE_ICON_LIBRARY = false
if USE_ICON_LIBRARY then
	for name, id in pairs(loadIcons()) do IconMap[name] = id end
end

-- คืนเลข asset id (string) หรือ nil เพื่อให้ lib ใช้ไอคอนเริ่มต้น แทนที่จะเป็นรูปแตก
local function icon(name)
	return IconMap[name]
end

-- Localization.
local Loc = {
	EN = {
		Title = "AxionHub Dump", Sub = "Dump Toolkit",
		Tab1 = "Script Toolkit", Tab2 = "Remote Dumper", Tab3 = "Dump Explorer",
		Decompile = "Decompile ModuleScripts", Master = "Execute Master Dump (.txt)",
		DumpRemotes = "Dump All Remotes (.txt)", EnableSpy = "Enable Remote Spy",
		SaveSpy = "Save Spied Logs (.txt)", ClearSpy = "Clear Captured Logs",
		Target = "Target Service", StartDump = "Start Dump (.txt)",
		Actions = "Actions", Status = "Status", Idle = "Idle", Running = "Running...",
		Done = "Done", Busy = "Already running", Logs = "Captured calls: ",
		Saved = "Saved ", NoWrite = "writefile unsupported", NoLogs = "No captured calls",
		Cleared = "Cleared", Failed = "Failed: ",
	},
	TH = {
		Title = "AxionHub Dump", Sub = "ชุดเครื่องมือดัมพ์",
		Tab1 = "ชุดเครื่องมือสคริปต์", Tab2 = "ตัวดึงรีโมท", Tab3 = "สำรวจโครงสร้างข้อมูล",
		Decompile = "ถอดรหัส ModuleScripts", Master = "รันมาสเตอร์ดัมพ์ (.txt)",
		DumpRemotes = "ดัมพ์รีโมททั้งหมด (.txt)", EnableSpy = "เปิดใช้งานตัวดักจับรีโมท",
		SaveSpy = "บันทึกประวัติสปาย (.txt)", ClearSpy = "ล้างประวัติที่บันทึก",
		Target = "บริการเป้าหมาย", StartDump = "เริ่มดัมพ์โครงสร้าง (.txt)",
		Actions = "การทำงาน", Status = "สถานะ", Idle = "ว่าง", Running = "กำลังทำงาน...",
		Done = "เสร็จสิ้น", Busy = "กำลังทำงานอยู่", Logs = "คำเรียกที่บันทึก: ",
		Saved = "บันทึกแล้ว ", NoWrite = "ไม่รองรับ writefile", NoLogs = "ยังไม่มีข้อมูลที่ดักได้",
		Cleared = "ล้างแล้ว", Failed = "ล้มเหลว: ",
	},
}
local currentLang = (getgenv and getgenv().AxionHubLanguage or _G.AxionHubLanguage) == "TH" and "TH" or "EN"

local function L(key)
	return Loc[currentLang][key] or Loc.EN[key] or key
end

local function notify(title, description)
	pcall(function()
		Library:Notify({ Title = title, Description = description, Icon = LOGO_ID, Duration = 4 })
	end)
end

-- Helpers.
local function escapeString(text)
	return (tostring(text):gsub("\\", "\\\\"):gsub('"', '\\"'))
end

-- FIX: เดิม path ซ้ำชื่อ service (game:GetService("Workspace").Workspace.Part)
local function getCleanPath(instance)
	local chain, current = {}, instance
	while current and current ~= game do
		table.insert(chain, 1, current)
		current = current.Parent
	end
	if current ~= game then
		return "nil --[[ " .. escapeString(instance.Name) .. " (not in game) ]]"
	end
	if #chain == 0 then return "game" end

	local path = 'game:GetService("' .. escapeString(chain[1].ClassName) .. '")'
	for i = 2, #chain do
		local name = chain[i].Name
		if name:match("^[%a_][%w_]*$") then
			path ..= "." .. name
		else
			path ..= '["' .. escapeString(name) .. '"]'
		end
	end
	return path
end

local function formatTree(instance, depth)
	local branch = depth > 0 and "|-- " or ""
	return string.format("%s%s[%s] %s", string.rep("    ", depth), branch, instance.ClassName, instance.Name)
end

local function serializeValue(value, depth)
	depth = depth or 0
	if depth > 3 then return "[Max Depth]" end
	local valueType = typeof(value)

	if valueType == "string" then
		return '"' .. escapeString(value) .. '"'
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
		local p = value.Position
		return string.format("CFrame(%g, %g, %g)", p.X, p.Y, p.Z)
	elseif valueType == "Color3" then
		return string.format("Color3(%d, %d, %d)", math.floor(value.R * 255), math.floor(value.G * 255), math.floor(value.B * 255))
	elseif valueType == "UDim2" then
		return string.format("UDim2(%g, %g, %g, %g)", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
	end
	return "[" .. valueType .. "]"
end

local function isRemote(instance)
	return instance:IsA("RemoteEvent") or instance:IsA("RemoteFunction") or instance:IsA("UnreliableRemoteEvent")
end

local function safeDecompile(module)
	if not decompile then return "-- Decompile unsupported" end
	local ok, code = pcall(decompile, module)
	return (ok and type(code) == "string") and code or "-- Decompile failed"
end

local function saveFile(fileName, content)
	if not writefile then
		notify("Error", L("NoWrite"))
		return false
	end
	local ok, err = pcall(writefile, fileName, content)
	if ok then
		notify("Success", L("Saved") .. fileName)
	else
		notify("Error", L("Failed") .. tostring(err))
	end
	return ok
end

-- FIX: yield ระหว่างสแกน ไม่ให้เกมค้างและ UI ไม่ freeze
local tick_ = 0
local function maybeYield()
	tick_ += 1
	if tick_ % YIELD_EVERY == 0 then task.wait() end
end

local function getScanRoots()
	local roots = {}
	for _, name in ipairs({ "ReplicatedStorage", "Workspace", "Lighting", "StarterGui", "SoundService", "MaterialService" }) do
		local ok, service = pcall(game.GetService, game, name)
		if ok and service then table.insert(roots, service) end
	end
	local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerScripts then table.insert(roots, playerScripts) end
	if playerGui then table.insert(roots, playerGui) end
	if localPlayer.Character then table.insert(roots, localPlayer.Character) end
	return roots
end

-- Dropdown items.
local serviceNames = { "PlayerScripts", "PlayerGui", "LocalPlayer Character" }
for _, service in ipairs(game:GetChildren()) do
	pcall(function() table.insert(serviceNames, service.Name) end)
end
table.sort(serviceNames, function(a, b) return a:lower() < b:lower() end)
local targetOptions = { ALL_SERVICES }
for _, name in ipairs(serviceNames) do table.insert(targetOptions, name) end

-- State.
local toolkitState = { decompile = false, running = false }
local explorerState = { target = ALL_SERVICES, decompile = false, running = false }
local spiedCalls, spyActive = {}, false

-- Window.
local Window = Library:Window({
	Name = L("Title"), SubName = L("Sub"), Logo = LOGO_ID,
	Folder = "AxionHub",
	MenuKeybind = Enum.KeyCode.RightControl,
	FloatingButton = true,   -- ปุ่มเปิด/ปิดสำหรับมือถือ
	Blur = false,            -- blur ทำให้ UI ดูเบลอ/กระตุกบนบางเครื่อง
})

-- Status label helper (กัน error ถ้า Label API ต่างกัน).
local function makeStatus(section)
	local label = section:Label(L("Idle"))
	return function(text)
		pcall(function() label:SetText(text) end)
	end
end

-- Wrap long task: กัน running ค้างถ้า error กลางทาง.
local function runGuarded(state, setStatus, work)
	if state.running then return notify(L("Title"), L("Busy")) end
	state.running = true
	setStatus(L("Running"))
	task.spawn(function()
		local ok, err = pcall(work)
		state.running = false
		if ok then
			setStatus(L("Done"))
		else
			setStatus(L("Failed") .. tostring(err))
			notify("Error", tostring(err))
		end
	end)
end

local function appendDecompiled(output, module, depth)
	local indent = string.rep("    ", depth + 1)
	for line in string.gmatch(safeDecompile(module), "[^\r\n]+") do
		table.insert(output, indent .. line)
	end
end

local function scanTree(parent, depth, output, decompileEnabled)
	for _, child in ipairs(parent:GetChildren()) do
		table.insert(output, formatTree(child, depth))
		if decompileEnabled and child:IsA("ModuleScript") then
			appendDecompiled(output, child, depth)
		end
		maybeYield()
		scanTree(child, depth + 1, output, decompileEnabled)
	end
end

-- Tab 1: Script Toolkit.
local toolPage = Window:Page({ Name = L("Tab1"), Icon = icon("wrench"), Columns = 2 })
local toolSection = toolPage:Section({ Name = L("Actions"), Description = "Master dump", Icon = icon("zap"), Side = 1 })
local toolStatusSection = toolPage:Section({ Name = L("Status"), Description = "", Icon = icon("activity"), Side = 2 })
local setToolStatus = makeStatus(toolStatusSection)

toolSection:Toggle({
	Name = L("Decompile"), Flag = "ToolkitDecompile", Default = false,
	Callback = function(value) toolkitState.decompile = value end,
})

toolSection:Button({
	Name = L("Master"),
	Callback = function()
		runGuarded(toolkitState, setToolStatus, function()
			notify("Master Dump", L("Running"))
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
						maybeYield()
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
			for _, root in ipairs(roots) do
				pcall(function()
					table.insert(output, string.format("\n[ ROOT: %s ]", root.Name))
					scanTree(root, 0, output, toolkitState.decompile)
				end)
			end

			saveFile("AxionHubScriptDump_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		end)
	end,
})

-- Tab 2: Remote Dumper and Spy.
local remotePage = Window:Page({ Name = L("Tab2"), Icon = icon("radar"), Columns = 2 })
local remoteSection = remotePage:Section({ Name = L("Actions"), Description = "Scanner and runtime spy", Icon = icon("bug"), Side = 1 })
local remoteStatusSection = remotePage:Section({ Name = L("Status"), Description = "", Icon = icon("activity"), Side = 2 })
local setRemoteStatus = makeStatus(remoteStatusSection)
local remoteState = { running = false }

local function refreshSpyCount()
	setRemoteStatus(L("Logs") .. #spiedCalls)
end

remoteSection:Button({
	Name = L("DumpRemotes"),
	Callback = function()
		runGuarded(remoteState, setRemoteStatus, function()
			local output, count = { "ALL REMOTES DUMP REPORT\n" }, 0
			for _, root in ipairs(getScanRoots()) do
				pcall(function()
					for _, object in ipairs(root:GetDescendants()) do
						if isRemote(object) then
							count += 1
							local path = getCleanPath(object)
							local method = object:IsA("RemoteFunction") and ":InvokeServer(...)" or ":FireServer(...)"
							table.insert(output, string.format("[%d] %s\n    Path : %s\n    Usage: %s%s\n", count, object.Name, path, path, method))
						end
						maybeYield()
					end
				end)
			end
			saveFile("AxionHub_AllRemotes_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		end)
	end,
})

-- FIX: ไม่เรียก getCleanPath/os.date ใน hook (หนักและเสี่ยงวนซ้ำ) เก็บ instance ไว้แล้วค่อยแปลงตอนบันทึก
-- FIX: กัน hook ซ้อนเมื่อรันสคริปต์ซ้ำ
local env = getgenv and getgenv() or _G
if not env.AxionHubSpyHooked then
	local hooked = pcall(function()
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", newcclosure and newcclosure(function(self, ...)
			if env.AxionHubSpyActive then
				local method = getnamecallmethod()
				if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" and isRemote(self) then
					local log = env.AxionHubSpyLog
					if log and #log < MAX_SPY_LOGS then
						log[#log + 1] = { remote = self, method = method, args = table.pack(...), time = os.date("%H:%M:%S") }
					end
				end
			end
			return oldNamecall(self, ...)
		end) or function(self, ...)
			return oldNamecall(self, ...)
		end)
	end)
	env.AxionHubSpyHooked = hooked
end
env.AxionHubSpyLog = env.AxionHubSpyLog or {}
spiedCalls = env.AxionHubSpyLog

remoteSection:Toggle({
	Name = L("EnableSpy"), Flag = "RemoteSpy", Default = false,
	Callback = function(value)
		spyActive = value
		env.AxionHubSpyActive = value
		refreshSpyCount()
	end,
})

remoteSection:Button({
	Name = L("SaveSpy"),
	Callback = function()
		if #spiedCalls == 0 then return notify("Remote Spy", L("NoLogs")) end
		local output = { "RUNTIME REMOTE SPY\n" }
		for index, call in ipairs(spiedCalls) do
			table.insert(output, string.format("[%d] [%s] %s (%s)", index, call.time, call.remote.Name, call.remote.ClassName))
			table.insert(output, "    Path   : " .. getCleanPath(call.remote))
			table.insert(output, "    Method : :" .. call.method .. "(...)")
			for argIndex = 1, call.args.n do
				table.insert(output, string.format("      Arg #%d: %s", argIndex, serializeValue(call.args[argIndex])))
			end
			table.insert(output, "")
		end
		saveFile("AxionHub_RemoteSpy_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		refreshSpyCount()
	end,
})

remoteSection:Button({
	Name = L("ClearSpy"),
	Callback = function()
		table.clear(spiedCalls)   -- FIX: ล้าง table เดิม ไม่สร้างใหม่ (hook ยังอ้างตัวเดิม)
		refreshSpyCount()
		notify("Remote Spy", L("Cleared"))
	end,
})

refreshSpyCount()

-- Tab 3: Dump Explorer.
local dumpPage = Window:Page({ Name = L("Tab3"), Icon = icon("folder-tree"), Columns = 2 })
local dumpSection = dumpPage:Section({ Name = L("Actions"), Description = "Hierarchy dump", Icon = icon("folder-tree"), Side = 1 })
local dumpStatusSection = dumpPage:Section({ Name = L("Status"), Description = "", Icon = icon("activity"), Side = 2 })
local setDumpStatus = makeStatus(dumpStatusSection)

dumpSection:Dropdown({
	Name = L("Target"), Flag = "DumpTarget", Default = ALL_SERVICES, Items = targetOptions, Searchable = true,
	Callback = function(value)
		if type(value) == "table" then value = value[1] end
		explorerState.target = value or ALL_SERVICES
	end,
})

dumpSection:Toggle({
	Name = L("Decompile"), Flag = "ExplorerDecompile", Default = false,
	Callback = function(value) explorerState.decompile = value end,
})

dumpSection:Button({
	Name = L("StartDump"),
	Callback = function()
		runGuarded(explorerState, setDumpStatus, function()
			local selected = explorerState.target
			local roots = {}

			if selected == ALL_SERVICES then
				for _, service in ipairs(game:GetChildren()) do table.insert(roots, service) end
			elseif selected == "LocalPlayer Character" then
				if localPlayer.Character then table.insert(roots, localPlayer.Character) end
			else
				local found = localPlayer:FindFirstChild(selected) or game:FindFirstChild(selected)
				if not found then
					local ok, service = pcall(game.GetService, game, selected)
					found = ok and service or nil
				end
				if found then table.insert(roots, found) end
			end

			local output = { "DATA DUMP REPORT\n" }
			for _, root in ipairs(roots) do
				pcall(function()
					table.insert(output, string.format("\n[ ROOT: %s ]", root.Name))
					scanTree(root, 0, output, explorerState.decompile)
				end)
			end

			local safeName = (selected:gsub("%W", ""))
			saveFile(string.format("AxionHubDump_%s_%s.txt", safeName, game.PlaceId), table.concat(output, "\n"))
		end)
	end,
})

-- Settings page (theme / config / keybind).
pcall(function() Library:CreateSettingsPage(Window) end)

pcall(function() Window:Init() end)
