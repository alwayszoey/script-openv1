-- RusherX Dump Toolkit (UI: UiLib.lua)

-- Services.
local playersService = game:GetService("Players")

-- Constants.
local SCRIPT_NAME = "RusherX"
local LIB_FILE = "UiLib.lua"   -- วางไฟล์ UiLib.lua ไว้ใน workspace ของ executor
local LIB_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/Lib/rusherx.lua"
local ICONS_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/assets/dist/Icons.lua"
local ICONS_CACHE = "RusherX_IconsCache.lua"
local WINDOW_ICON = "0"        -- "0" = ไม่มีโลโก้ (ใส่เลข asset id เองได้)
local NOTIFY_ICON = "0"        -- ไม่มีโลโก้ในแจ้งเตือน
local ALL_SERVICES = "[All Services - Full Dump]"
local YIELD_EVERY = 1200       -- yield ทุก N instance กันเกมค้าง
local MAX_SPY_LOGS = 2000
local CANCELLED = "__rusherx_cancelled__"

local env = getgenv and getgenv() or _G
local localPlayer = playersService.LocalPlayer or playersService.PlayerAdded:Wait()

-- ปิดหน้าต่างเก่าถ้ารันสคริปต์ซ้ำ
if env.UiLib and env.UiLib.Unload then
	pcall(function() env.UiLib:Unload() end)
end
env.RusherXGen = (env.RusherXGen or 0) + 1
local myGen = env.RusherXGen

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
	return warn("[RusherX] Failed to load UI library.")
end

-- Icons (ฝัง id ไว้ ไม่ต้องพึ่งเน็ต).
local IconMap = {
	["wrench"] = "112148279212860",
	["radar"] = "138528222906635",
	["folder-tree"] = "85577554337861",
	["zap"] = "130551565616516",
	["activity"] = "94212016861936",
	["bug"] = "83626408925438",
}

local USE_ICON_LIBRARY = false -- true = โหลดชุดไอคอนเพิ่มจาก Icons.lua
if USE_ICON_LIBRARY then
	pcall(function()
		local body
		if isfile and readfile and isfile(ICONS_CACHE) then
			body = readfile(ICONS_CACHE)
		else
			local res = request({ Url = ICONS_URL, Method = "GET" })
			body = res and res.Success and res.Body
			if body and writefile then pcall(writefile, ICONS_CACHE, body) end
		end
		local cut = body:find("end function a.c()", 1, true)
		local lucide = cut and body:sub(1, cut) or body
		for key, id in lucide:gmatch('([%w%-_]+)"?%]?%s*=%s*"rbxassetid://(%d+)"') do
			IconMap[key] = id
		end
	end)
end

local function icon(name) return IconMap[name] end

-- Localization.
local Loc = {
	EN = {
		Sub = "Dump Toolkit",
		Tab1 = "Script Toolkit", Tab2 = "Remote Dumper", Tab3 = "Dump Explorer",
		Decompile = "Decompile ModuleScripts", Master = "Execute Master Dump (.txt)",
		DumpRemotes = "Dump All Remotes (.txt)", EnableSpy = "Enable Remote Spy",
		SaveSpy = "Save Spied Logs (.txt)", ClearSpy = "Clear Captured Logs",
		Target = "Target Service", StartDump = "Start Dump (.txt)", Cancel = "Cancel Running Dump",
		Actions = "Actions", Status = "Status",
		Idle = "Idle", Counting = "Counting instances", Scanning = "Scanning", Saving = "Saving file",
		Done = "Completed", Cancelled = "Cancelled", Failed = "Failed",
		Busy = "A dump is already running", NothingRunning = "Nothing is running",
		Started = "Dump started", Saved = "Saved ", NoWrite = "writefile unsupported",
		NoLogs = "No captured calls", Cleared = "Cleared",
		LCurrent = "Current", LFile = "File", LDumped = "Dumped", LNone = "none yet",
		LRemotes = "Remotes", LModules = "Modules", LPrompts = "Prompts", LDecompiled = "Decompiled",
		LInstances = "Instances", LCalls = "Captured calls",
	},
	TH = {
		Sub = "ชุดเครื่องมือดัมพ์",
		Tab1 = "ชุดเครื่องมือสคริปต์", Tab2 = "ตัวดึงรีโมท", Tab3 = "สำรวจโครงสร้างข้อมูล",
		Decompile = "ถอดรหัส ModuleScripts", Master = "รันมาสเตอร์ดัมพ์ (.txt)",
		DumpRemotes = "ดัมพ์รีโมททั้งหมด (.txt)", EnableSpy = "เปิดใช้งานตัวดักจับรีโมท",
		SaveSpy = "บันทึกประวัติสปาย (.txt)", ClearSpy = "ล้างประวัติที่บันทึก",
		Target = "บริการเป้าหมาย", StartDump = "เริ่มดัมพ์โครงสร้าง (.txt)", Cancel = "ยกเลิกการดัมพ์",
		Actions = "การทำงาน", Status = "สถานะ",
		Idle = "ว่าง", Counting = "กำลังนับจำนวน", Scanning = "กำลังสแกน", Saving = "กำลังบันทึกไฟล์",
		Done = "เสร็จสมบูรณ์", Cancelled = "ยกเลิกแล้ว", Failed = "ล้มเหลว",
		Busy = "มีการดัมพ์กำลังทำงานอยู่", NothingRunning = "ไม่มีงานที่กำลังทำ",
		Started = "เริ่มดัมพ์แล้ว", Saved = "บันทึกแล้ว ", NoWrite = "ไม่รองรับ writefile",
		NoLogs = "ยังไม่มีข้อมูลที่ดักได้", Cleared = "ล้างแล้ว",
		LCurrent = "ตอนนี้", LFile = "ไฟล์", LDumped = "ดัมพ์แล้ว", LNone = "ยังไม่มี",
		LRemotes = "รีโมท", LModules = "โมดูล", LPrompts = "พรอมต์", LDecompiled = "ถอดรหัสแล้ว",
		LInstances = "อินสแตนซ์", LCalls = "คำเรียกที่บันทึก",
	},
}
local currentLang = (env.RusherXLanguage or _G.RusherXLanguage) == "TH" and "TH" or "EN"

local function L(key)
	return Loc[currentLang][key] or Loc.EN[key] or key
end

local function notify(title, description)
	pcall(function()
		Library:Notify({ Title = title, Description = description, Icon = NOTIFY_ICON, Duration = 4 })
	end)
end

-- Helpers.
local function escapeString(text)
	return (tostring(text):gsub("\\", "\\\\"):gsub('"', '\\"'))
end

local function richEscape(text)
	return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function fmtNumber(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (s:gsub("^,", ""))
end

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
		notify(SCRIPT_NAME, L("Saved") .. fileName)
	else
		notify("Error", L("Failed") .. ": " .. tostring(err))
	end
	return ok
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
	local char = localPlayer.Character
	if char and not char:IsDescendantOf(workspace) then table.insert(roots, char) end -- กันซ้ำกับ Workspace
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
local toolkitState = { decompile = false }
local explorerState = { target = ALL_SERVICES, decompile = false }
local job = { running = false, cancel = false }  -- มีงานดัมพ์ได้ทีละงาน
local spiedCalls = {}

----------------------------------------------------------------------
-- Status panel (progress bar + รายการที่ดัมพ์แล้ว)
----------------------------------------------------------------------
local ACCENT = "rgb(255,84,84)"
local DIM = "rgb(110,110,120)"
local OK_COLOR = "rgb(110,220,140)"
local WARN_COLOR = "rgb(255,190,80)"

local function progressBar(pct, width)
	width = width or 24
	local filled = math.clamp(math.floor(pct / 100 * width + 0.5), 0, width)
	return string.format('<font color="%s">%s</font><font color="%s">%s</font>',
		ACCENT, string.rep("█", filled), "rgb(55,55,62)", string.rep("█", width - filled))
end

local function createPanel(section)
	local labels = {}
	for _, key in ipairs({ "state", "bar", "current", "counts", "dumped", "file" }) do
		labels[key] = section:Label("")
	end

	local panel = { p = {} }
	local lastRender = 0

	local function set(key, text)
		pcall(function() labels[key]:SetText(text) end)
	end

	function panel.render()
		local p = panel.p
		local pct = p.pct or 0
		local color = p.stateColor or ACCENT

		set("state", string.format('<font color="%s">●</font>  <b>%s</b>', color, richEscape(p.stateText or L("Idle"))))
		set("bar", string.format("%s  <b>%d%%</b>\n<font color=\"%s\">%s / %s</font>",
			progressBar(pct), pct, DIM, fmtNumber(p.processed or 0), fmtNumber(p.total or 0)))

		local current = p.current and p.current ~= "" and richEscape(p.current) or "-"
		if #current > 60 then current = current:sub(1, 57) .. "..." end
		set("current", string.format('<font color="%s">%s</font>  %s', DIM, L("LCurrent"), current))
		set("counts", p.countsText or "")

		local lines = { string.format('<font color="%s">%s</font>', DIM, L("LDumped")) }
		if p.doneRoots and #p.doneRoots > 0 then
			for _, line in ipairs(p.doneRoots) do table.insert(lines, line) end
		else
			table.insert(lines, string.format('<font color="%s">%s</font>', DIM, L("LNone")))
		end
		set("dumped", table.concat(lines, "\n"))

		set("file", string.format('<font color="%s">%s</font>  %s', DIM, L("LFile"),
			p.file and richEscape(p.file) or "-"))
	end

	function panel.touch(force)
		local now = os.clock()
		if force or now - lastRender > 0.1 then
			lastRender = now
			panel.render()
		end
	end

	function panel.reset(stateText, color)
		panel.p = {
			pct = 0, processed = 0, total = 0, current = "", countsText = "", doneRoots = {},
			stateText = stateText or L("Idle"), stateColor = color or DIM,
		}
		panel.render()
	end

	panel.reset()
	return panel
end

-- ตัวเดินสแกนกลาง: นับทั้งหมดก่อน แล้วเดินทีละ instance พร้อมอัปเดต % และรายการ root ที่เสร็จ
local function traverse(roots, panel, visit, onRoot)
	local p = panel.p
	p.stateText, p.stateColor = L("Counting"), WARN_COLOR
	panel.touch(true)

	local total = 0
	for _, root in ipairs(roots) do
		pcall(function() total += #root:GetDescendants() end)
		if job.cancel then error(CANCELLED, 0) end
		task.wait()
	end
	p.total, p.processed = total, 0

	local counter = 0
	local function walk(parent, depth, rootStats)
		for _, child in ipairs(parent:GetChildren()) do
			if job.cancel then error(CANCELLED, 0) end

			p.processed += 1
			rootStats.n += 1
			p.pct = total > 0 and math.min(99, math.floor(p.processed / total * 100)) or 0
			p.current = parent.Name .. "." .. child.Name

			pcall(visit, child, depth)

			counter += 1
			if counter % 200 == 0 then panel.touch() end
			if counter % YIELD_EVERY == 0 then task.wait() end

			walk(child, depth + 1, rootStats)
		end
	end

	for _, root in ipairs(roots) do
		p.stateText, p.stateColor = L("Scanning") .. " " .. root.Name, ACCENT
		panel.touch(true)
		if onRoot then pcall(onRoot, root) end

		local rootStats = { n = 0 }
		local ok, err = pcall(walk, root, 0, rootStats)
		if not ok and err == CANCELLED then error(CANCELLED, 0) end

		table.insert(p.doneRoots, string.format('<font color="%s">✔</font>  %s  <font color="%s">(%s)</font>',
			OK_COLOR, richEscape(root.Name), DIM, fmtNumber(rootStats.n)))
		while #p.doneRoots > 7 do table.remove(p.doneRoots, 1) end -- แสดงล่าสุด 7 รายการ
		panel.touch(true)
	end
end

-- ห่อการทำงานทุกครั้ง: กันปุ่มค้าง, แสดงสถานะ Completed/Cancelled/Failed
local function runJob(panel, work)
	if job.running then return notify(SCRIPT_NAME, L("Busy")) end
	job.running, job.cancel = true, false
	panel.reset(L("Counting"), WARN_COLOR)
	notify(SCRIPT_NAME, L("Started"))

	task.spawn(function()
		local ok, err = pcall(work, panel)
		job.running = false
		local p = panel.p

		if ok then
			p.pct, p.stateText, p.stateColor = 100, L("Done"), OK_COLOR
			p.processed = p.total
			p.current = "-"
		elseif err == CANCELLED then
			p.stateText, p.stateColor = L("Cancelled"), WARN_COLOR
		else
			p.stateText, p.stateColor = L("Failed") .. ": " .. tostring(err), ACCENT
			notify("Error", tostring(err))
		end
		panel.touch(true)
	end)
end

local function cancelJob()
	if job.running then
		job.cancel = true
	else
		notify(SCRIPT_NAME, L("NothingRunning"))
	end
end

local function appendDecompiled(tree, module, depth)
	local indent = string.rep("    ", depth + 1)
	for line in string.gmatch(safeDecompile(module), "[^\r\n]+") do
		table.insert(tree, indent .. line)
	end
end

local function finishSave(panel, fileName, content)
	local p = panel.p
	p.stateText, p.stateColor, p.pct = L("Saving"), WARN_COLOR, 99
	p.current = fileName
	panel.touch(true)
	if saveFile(fileName, content) then
		p.file = fileName
	else
		error(L("NoWrite"), 0)
	end
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
local Window = Library:Window({
	Name = SCRIPT_NAME, SubName = L("Sub"), Logo = WINDOW_ICON,
	Folder = "RusherX",
	MenuKeybind = Enum.KeyCode.RightControl,
	FloatingButton = true,
	Blur = false,
})

-- Tab 1: Script Toolkit.
local toolPage = Window:Page({ Name = L("Tab1"), Icon = icon("wrench"), Columns = 2 })
local toolSection = toolPage:Section({ Name = L("Actions"), Description = "Master dump", Icon = icon("zap"), Side = 1 })
local toolStatusSection = toolPage:Section({ Name = L("Status"), Description = "Live progress", Icon = icon("activity"), Side = 2 })
local toolPanel = createPanel(toolStatusSection)

toolSection:Toggle({
	Name = L("Decompile"), Flag = "ToolkitDecompile", Default = false,
	Callback = function(value) toolkitState.decompile = value end,
})

toolSection:Button({
	Name = L("Master"),
	Callback = function()
		runJob(toolPanel, function(panel)
			local p = panel.p
			local remotes, modules, prompts, tree = {}, {}, {}, {}
			local decompiled = 0
			local decompileEnabled = toolkitState.decompile

			local function updateCounts()
				local text = string.format('<font color="%s">%s</font> %d   <font color="%s">%s</font> %d   <font color="%s">%s</font> %d',
					DIM, L("LRemotes"), #remotes, DIM, L("LModules"), #modules, DIM, L("LPrompts"), #prompts)
				if decompileEnabled then
					text ..= string.format('   <font color="%s">%s</font> %d', DIM, L("LDecompiled"), decompiled)
				end
				p.countsText = text
			end

			traverse(getScanRoots(), panel, function(child, depth)
				table.insert(tree, formatTree(child, depth))

				if isRemote(child) then
					table.insert(remotes, child)
				elseif child:IsA("ModuleScript") then
					table.insert(modules, child)
					if decompileEnabled then
						p.current = "Decompiling " .. child.Name
						panel.touch(true)
						appendDecompiled(tree, child, depth)
						decompiled += 1
					end
				elseif child:IsA("ProximityPrompt") then
					table.insert(prompts, child)
				end
				updateCounts()
			end, function(root)
				table.insert(tree, string.format("\n[ ROOT: %s ]", root.Name))
			end)

			local output = {}
			table.insert(output, "-- [RUSHERX DUMP: READY-TO-SCRIPT WORKSPACE]")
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
			table.insert(output, table.concat(tree, "\n"))

			finishSave(panel, "RusherXScriptDump_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		end)
	end,
})

toolSection:Button({ Name = L("Cancel"), Callback = cancelJob })

-- Tab 2: Remote Dumper and Spy.
local remotePage = Window:Page({ Name = L("Tab2"), Icon = icon("radar"), Columns = 2 })
local remoteSection = remotePage:Section({ Name = L("Actions"), Description = "Scanner and runtime spy", Icon = icon("bug"), Side = 1 })
local remoteStatusSection = remotePage:Section({ Name = L("Status"), Description = "Live progress", Icon = icon("activity"), Side = 2 })
local remotePanel = createPanel(remoteStatusSection)

remoteSection:Button({
	Name = L("DumpRemotes"),
	Callback = function()
		runJob(remotePanel, function(panel)
			local p = panel.p
			local output, count = { "ALL REMOTES DUMP REPORT\n" }, 0

			traverse(getScanRoots(), panel, function(child)
				if isRemote(child) then
					count += 1
					local path = getCleanPath(child)
					local method = child:IsA("RemoteFunction") and ":InvokeServer(...)" or ":FireServer(...)"
					table.insert(output, string.format("[%d] %s\n    Path : %s\n    Usage: %s%s\n", count, child.Name, path, path, method))
					p.countsText = string.format('<font color="%s">%s</font> %d', DIM, L("LRemotes"), count)
					p.current = "Remote " .. child.Name
				end
			end)

			finishSave(panel, "RusherX_AllRemotes_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		end)
	end,
})

remoteSection:Button({ Name = L("Cancel"), Callback = cancelJob })

-- Remote Spy (hook เดียว ไม่ซ้อนเมื่อรันซ้ำ; เก็บ instance แล้วค่อยแปลง path ตอนบันทึก).
if not env.RusherXSpyHooked then
	env.RusherXSpyHooked = pcall(function()
		local oldNamecall
		local function handler(self, ...)
			if env.RusherXSpyActive then
				local method = getnamecallmethod()
				if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" and isRemote(self) then
					local log = env.RusherXSpyLog
					if log and #log < MAX_SPY_LOGS then
						log[#log + 1] = { remote = self, method = method, args = table.pack(...), time = os.date("%H:%M:%S") }
					end
				end
			end
			return oldNamecall(self, ...)
		end
		oldNamecall = hookmetamethod(game, "__namecall", newcclosure and newcclosure(handler) or handler)
	end)
end
env.RusherXSpyLog = env.RusherXSpyLog or {}
spiedCalls = env.RusherXSpyLog

local spyLabel = remoteStatusSection:Label("")
local function refreshSpyCount()
	pcall(function()
		spyLabel:SetText(string.format('<font color="%s">%s</font>  <b>%d</b>%s', DIM, L("LCalls"), #spiedCalls,
			env.RusherXSpyActive and string.format('   <font color="%s">● live</font>', OK_COLOR) or ""))
	end)
end

remoteSection:Toggle({
	Name = L("EnableSpy"), Flag = "RemoteSpy", Default = false,
	Callback = function(value)
		env.RusherXSpyActive = value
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
		saveFile("RusherX_RemoteSpy_" .. game.PlaceId .. ".txt", table.concat(output, "\n"))
		refreshSpyCount()
	end,
})

remoteSection:Button({
	Name = L("ClearSpy"),
	Callback = function()
		table.clear(spiedCalls)
		refreshSpyCount()
		notify("Remote Spy", L("Cleared"))
	end,
})

refreshSpyCount()
task.spawn(function() -- อัปเดตจำนวน log แบบสด (หยุดเองเมื่อรันสคริปต์ใหม่)
	while env.RusherXGen == myGen do
		task.wait(1)
		if env.RusherXSpyActive then refreshSpyCount() end
	end
end)

-- Tab 3: Dump Explorer.
local dumpPage = Window:Page({ Name = L("Tab3"), Icon = icon("folder-tree"), Columns = 2 })
local dumpSection = dumpPage:Section({ Name = L("Actions"), Description = "Hierarchy dump", Icon = icon("folder-tree"), Side = 1 })
local dumpStatusSection = dumpPage:Section({ Name = L("Status"), Description = "Live progress", Icon = icon("activity"), Side = 2 })
local dumpPanel = createPanel(dumpStatusSection)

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
		runJob(dumpPanel, function(panel)
			local p = panel.p
			local selected = explorerState.target
			local decompileEnabled = explorerState.decompile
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

			local output, decompiled = { "DATA DUMP REPORT\n" }, 0

			traverse(roots, panel, function(child, depth)
				table.insert(output, formatTree(child, depth))
				if decompileEnabled and child:IsA("ModuleScript") then
					p.current = "Decompiling " .. child.Name
					panel.touch(true)
					appendDecompiled(output, child, depth)
					decompiled += 1
				end
				p.countsText = string.format('<font color="%s">%s</font> %s%s', DIM, L("LInstances"), fmtNumber(p.processed),
					decompileEnabled and string.format('   <font color="%s">%s</font> %d', DIM, L("LDecompiled"), decompiled) or "")
			end, function(root)
				table.insert(output, string.format("\n[ ROOT: %s ]", root.Name))
			end)

			local safeName = (selected:gsub("%W", ""))
			finishSave(panel, string.format("RusherXDump_%s_%s.txt", safeName, game.PlaceId), table.concat(output, "\n"))
		end)
	end,
})

dumpSection:Button({ Name = L("Cancel"), Callback = cancelJob })

-- Settings page (theme / config / keybind).
pcall(function() Library:CreateSettingsPage(Window) end)

pcall(function() Window:Init() end)
