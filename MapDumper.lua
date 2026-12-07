-- RusherX Dump Toolkit (UI: UiLib.lua)

-- Services.
local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local httpService = game:GetService("HttpService")
local collectionService = game:GetService("CollectionService")
local tweenService = game:GetService("TweenService")

-- Constants.
local SCRIPT_NAME = "RusherX"
local LIB_FILE = "UiLib.lua"   -- วางไฟล์ UiLib.lua ไว้ใน workspace ของ executor
local LIB_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/Lib/rusherx_christmas.lua"
local ICONS_URL = "https://raw.githubusercontent.com/alwayszoey/script-openv1/refs/heads/main/assets/dist/Icons.lua"
local ICONS_CACHE = "RusherX_IconsCache.lua"
local API_DUMP_URL = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/API-Dump.json"
local API_DUMP_CACHE = "RusherX_ApiDump.json"
local DATA2CODE_URL = "https://raw.githubusercontent.com/Awakenchan/GcViewerV2/refs/heads/main/Utility/Data2Code%40Amity.lua"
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
if env.RusherXExplorer and env.RusherXExplorer.destroy then
	pcall(env.RusherXExplorer.destroy)
end
if env.RusherXDock and env.RusherXDock.destroy then
	pcall(env.RusherXDock.destroy)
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
	["scan-search"] = "80009010551347",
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
		Tab1 = "Script Toolkit", Tab2 = "Remote Dumper", Tab3 = "Dump Explorer", Tab4 = "Object Explorer",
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
		ExSection = "Explorer", ExShow = "Show Explorer Window", ExPick = "Pick Object (click in game)",
		ExRefresh = "Refresh Tree", ExLive = "Live Tree", ExHow = "How to Use",
		ExHowText = "Turn on Pick, then click any object in the game. Press ` to toggle the window.",
		ExSearch = "Search name or class", ExNodes = "nodes", ExNoSelection = "Select an object to inspect",
		ExNoAttributes = "No attributes", ExNotScript = "Not a script", ExDecompiling = "Decompiling...",
		ExCopySource = "Copy source", ExNoLog = "No log entries yet", ExEnableSpy = "Enable Remote Spy to capture calls",
		ExNoTarget = "No valid target", ExPickOn = "Pick mode on - click an object", ExPickOff = "Pick mode off",
		ExProps = "Properties", ExAttrs = "Attributes", ExSource = "Source", ExLog = "Log",
		ExTeleport = "Teleport", ExView = "View", ExHighlight = "Highlight", ExCopyPath = "Copy Path", ExMore = "More",
		ExCopied = "Copied", ExViewOn = "Viewing object", ExViewOff = "View reset", ExHlOn = "Highlight on", ExHlOff = "Highlight off",
		ExMenuCopyName = "Copy Name", ExMenuCopyClass = "Copy ClassName", ExMenuParent = "Select Parent", ExMenuClone = "Clone",
		ExMenuDestroy = "Destroy", ExMenuFire = "Fire Remote (no args)", ExMenuTrigger = "Click / Touch / Prompt",
		ExMenuCopySource = "Copy Source", ExHint = "↑↓ move   ←→ fold   Ctrl+C path",
	},
	TH = {
		Sub = "ชุดเครื่องมือดัมพ์",
		Tab1 = "ชุดเครื่องมือสคริปต์", Tab2 = "ตัวดึงรีโมท", Tab3 = "สำรวจโครงสร้างข้อมูล", Tab4 = "สำรวจวัตถุ",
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
		ExSection = "เอ็กซ์พลอเรอร์", ExShow = "แสดงหน้าต่างสำรวจ", ExPick = "เลือกวัตถุ (คลิกในเกม)",
		ExRefresh = "รีเฟรชต้นไม้", ExLive = "อัปเดตสด", ExHow = "วิธีใช้",
		ExHowText = "เปิด Pick แล้วคลิกวัตถุในเกม กดปุ่ม ` เพื่อเปิด/ปิดหน้าต่าง",
		ExSearch = "ค้นหาชื่อหรือคลาส", ExNodes = "รายการ", ExNoSelection = "เลือกวัตถุเพื่อดูรายละเอียด",
		ExNoAttributes = "ไม่มี Attributes", ExNotScript = "ไม่ใช่สคริปต์", ExDecompiling = "กำลังถอดรหัส...",
		ExCopySource = "คัดลอกซอร์ส", ExNoLog = "ยังไม่มีบันทึก", ExEnableSpy = "เปิดตัวดักจับรีโมทเพื่อดูคำเรียก",
		ExNoTarget = "ไม่มีเป้าหมายที่ใช้ได้", ExPickOn = "เปิดโหมดเลือก - คลิกวัตถุ", ExPickOff = "ปิดโหมดเลือก",
		ExProps = "Properties", ExAttrs = "Attributes", ExSource = "Source", ExLog = "Log",
		ExTeleport = "วาร์ป", ExView = "ดู", ExHighlight = "ไฮไลท์", ExCopyPath = "คัดลอกพาธ", ExMore = "เพิ่มเติม",
		ExCopied = "คัดลอกแล้ว", ExViewOn = "กำลังดูวัตถุ", ExViewOff = "รีเซ็ตมุมมองแล้ว", ExHlOn = "เปิดไฮไลท์", ExHlOff = "ปิดไฮไลท์",
		ExMenuCopyName = "คัดลอกชื่อ", ExMenuCopyClass = "คัดลอก ClassName", ExMenuParent = "เลือก Parent", ExMenuClone = "โคลน",
		ExMenuDestroy = "ลบ", ExMenuFire = "ยิงรีโมท (ไม่มี args)", ExMenuTrigger = "คลิก / สัมผัส / พรอมต์",
		ExMenuCopySource = "คัดลอกซอร์ส", ExHint = "↑↓ เลื่อน   ←→ พับ   Ctrl+C พาธ",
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
-- Object Explorer (Dex-style): tree, search, filters, properties, source, log, pick
----------------------------------------------------------------------
-- Palette is read from the library theme so the Explorer always matches the main window.
local EX = {}
local EX_COLOR_PROPS = {
	BackgroundColor3 = true, TextColor3 = true, ImageColor3 = true, Color = true, FillColor = true,
	OutlineColor = true, PlaceholderColor3 = true, ScrollBarImageColor3 = true,
}
local themed = setmetatable({}, { __mode = "k" })    -- object -> { property = paletteKey }
local gradients = setmetatable({}, { __mode = "k" }) -- gradients that follow Accent / AccentGradient
local fonts = setmetatable({}, { __mode = "k" })     -- text object -> "regular" | "bold"
local themeHooks = {}                                 -- extra repaint callbacks

local function themeColor(name, fallback)
	local value = Library.Theme and Library.Theme[name]
	return typeof(value) == "Color3" and value or fallback
end

local function rebuildPalette()
	local background = themeColor("Background", Color3.fromRGB(12, 12, 14))
	local textColor = themeColor("Text", Color3.fromRGB(235, 235, 235))
	local accent = themeColor("Accent", Color3.fromRGB(255, 0, 0))
	EX.bg = background
	EX.panel = themeColor("Section Background 2", Color3.fromRGB(14, 14, 16))
	EX.field = themeColor("Section Top", Color3.fromRGB(28, 26, 32))
	EX.element = themeColor("Element", Color3.fromRGB(16, 16, 18))
	EX.selected = accent:Lerp(background, 0.82)
	EX.stroke = themeColor("Outline", Color3.fromRGB(25, 25, 28))
	EX.text = textColor
	EX.dim = textColor:Lerp(background, 0.5)
	EX.accent = accent
	EX.good = Color3.fromRGB(110, 220, 140)
	EX.link = accent:Lerp(textColor, 0.35)
	EX.iconTint = textColor:Lerp(background, 0.3)
end
rebuildPalette()

local function accentSequence()
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, themeColor("Accent", Color3.fromRGB(255, 0, 0))),
		ColorSequenceKeypoint.new(1, themeColor("AccentGradient", Color3.fromRGB(183, 115, 115))),
	})
end

local FALLBACK_FONT = "rbxasset://fonts/families/GothamSSJ.json"

local function regularFont()
	return Library.Font or Font.new(FALLBACK_FONT)
end

local function boldFont()
	local base = Library.Font
	if base then return Font.new(base.Family, Enum.FontWeight.Bold, base.Style) end
	return Font.new(FALLBACK_FONT, Enum.FontWeight.Bold)
end

-- Remember which palette entry a color came from so theme changes can repaint it.
local function trackColor(object, property, value)
	if typeof(value) ~= "Color3" then return end
	for key, color in pairs(EX) do
		if color == value then
			themed[object] = themed[object] or {}
			themed[object][property] = key
			return
		end
	end
end

local function repaintTheme()
	rebuildPalette()
	for object, props in pairs(themed) do
		for property, key in pairs(props) do
			pcall(function() object[property] = EX[key] end)
		end
	end
	for gradient in pairs(gradients) do
		pcall(function() gradient.Color = accentSequence() end)
	end
	for _, hook in ipairs(themeHooks) do pcall(hook) end
end

-- Follow live theme and font changes made from the library settings page.
local originalChangeTheme = Library.ChangeTheme
if type(originalChangeTheme) == "function" then
	Library.ChangeTheme = function(self, ...)
		originalChangeTheme(self, ...)
		repaintTheme()
	end
end

local originalUpdateText = Library.UpdateText
if type(originalUpdateText) == "function" then
	Library.UpdateText = function(self, ...)
		originalUpdateText(self, ...)
		for object, weight in pairs(fonts) do
			pcall(function() object.FontFace = weight == "bold" and boldFont() or regularFont() end)
		end
	end
end

local EX_ICONS = {
	["chevron-right"] = "rbxassetid://92473583511724", ["chevron-down"] = "rbxassetid://134243273101015",
	["search"] = "rbxassetid://121018724060431", ["x"] = "rbxassetid://110786993356448",
	["copy"] = "rbxassetid://78979572434545", ["folder"] = "rbxassetid://80846616596607",
	["file-code"] = "rbxassetid://130978036895504", ["puzzle"] = "rbxassetid://136837798892463",
	["boxes"] = "rbxassetid://136372617578355", ["box"] = "rbxassetid://101768155599700",
	["zap"] = "rbxassetid://130551565616516", ["phone-call"] = "rbxassetid://70555587592860",
	["link"] = "rbxassetid://131607023382430", ["person-standing"] = "rbxassetid://125020872044147",
	["camera"] = "rbxassetid://79950339943067", ["volume-2"] = "rbxassetid://89344380902620",
	["lightbulb"] = "rbxassetid://103871245626488", ["hash"] = "rbxassetid://82890331678520",
	["layout-template"] = "rbxassetid://115564446417985", ["app-window"] = "rbxassetid://93142176757189",
	["user"] = "rbxassetid://81589895647169", ["wrench"] = "rbxassetid://112148279212860",
	["play"] = "rbxassetid://135609604299893", ["mouse-pointer-click"] = "rbxassetid://107150227368485",
	["crosshair"] = "rbxassetid://134242818164054", ["image"] = "rbxassetid://112751259236831",
	["server"] = "rbxassetid://92188766517878", ["circle"] = "rbxassetid://130359823580534",
	["ellipsis"] = "rbxassetid://140019550645825", ["eye"] = "rbxassetid://100033680381365",
	["map-pin"] = "rbxassetid://84279202219901", ["scan-search"] = "rbxassetid://80009010551347",
}

-- ClassName -> icon, checked in order with IsA.
local EX_ICON_RULES = {
	{ "RemoteEvent", "zap" }, { "UnreliableRemoteEvent", "zap" }, { "RemoteFunction", "phone-call" },
	{ "BindableEvent", "link" }, { "BindableFunction", "link" },
	{ "ModuleScript", "puzzle" }, { "LuaSourceContainer", "file-code" },
	{ "Model", "boxes" }, { "Folder", "folder" }, { "BasePart", "box" },
	{ "Humanoid", "person-standing" }, { "Camera", "camera" }, { "Sound", "volume-2" },
	{ "Light", "lightbulb" }, { "ValueBase", "hash" }, { "GuiObject", "layout-template" },
	{ "LayerCollector", "app-window" }, { "Player", "user" }, { "Tool", "wrench" },
	{ "Animation", "play" }, { "ClickDetector", "mouse-pointer-click" },
	{ "ProximityPrompt", "mouse-pointer-click" }, { "Attachment", "crosshair" },
	{ "Decal", "image" }, { "Texture", "image" },
}

local EX_FILTERS = {
	Parts = function(inst) return inst:IsA("BasePart") end,
	Models = function(inst) return inst:IsA("Model") end,
	Scripts = function(inst) return inst:IsA("LuaSourceContainer") end,
	Remotes = function(inst) return isRemote(inst) end,
	GUI = function(inst) return inst:IsA("GuiObject") or inst:IsA("LayerCollector") end,
}

local EX_PRIORITY = { Name = 1, ClassName = 2, Parent = 3, Archivable = 4 }
local EX_EDITABLE = {
	boolean = true, number = true, string = true, Vector3 = true, Vector2 = true, Color3 = true,
	UDim2 = true, UDim = true, CFrame = true, EnumItem = true, BrickColor = true,
}

-- Used only when the Roblox API dump could not be loaded.
local EX_FALLBACK_PROPS = {
	{ "Instance", { "Name", "ClassName", "Parent", "Archivable" } },
	{ "BasePart", { "Position", "Size", "CFrame", "Orientation", "Color", "Material", "Transparency", "Reflectance", "Anchored", "CanCollide", "CanTouch", "CanQuery", "Massless", "CastShadow" } },
	{ "MeshPart", { "MeshId", "TextureID" } },
	{ "Model", { "PrimaryPart", "WorldPivot" } },
	{ "Humanoid", { "Health", "MaxHealth", "WalkSpeed", "JumpPower", "JumpHeight", "HipHeight", "DisplayName" } },
	{ "GuiObject", { "Visible", "Position", "Size", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "ZIndex", "LayoutOrder" } },
	{ "TextLabel", { "Text", "TextColor3", "TextSize", "Font" } },
	{ "TextButton", { "Text", "TextColor3", "TextSize", "Font" } },
	{ "TextBox", { "Text", "PlaceholderText", "TextColor3", "TextSize", "Font" } },
	{ "ValueBase", { "Value" } },
	{ "Sound", { "SoundId", "Volume", "Playing", "Looped", "TimePosition" } },
	{ "Light", { "Brightness", "Color", "Range", "Enabled" } },
	{ "ProximityPrompt", { "ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance", "Enabled", "RequiresLineOfSight" } },
	{ "ClickDetector", { "MaxActivationDistance" } },
	{ "BaseScript", { "Disabled", "RunContext" } },
}

local apiClasses = nil
local propertyCache = {}
local data2code = nil

local function make(className, props, parent)
	local object = Instance.new(className)
	if object:IsA("GuiObject") then object.BorderSizePixel = 0 end
	if object:IsA("GuiButton") then object.AutoButtonColor = false end
	local isText = object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")
	if isText then
		object.FontFace = regularFont()
		fonts[object] = "regular"
		object.TextSize = 12
		object.TextColor3 = EX.text
	end
	if className == "TextLabel" or className == "ImageLabel" then object.BackgroundTransparency = 1 end
	for key, value in pairs(props) do
		if key == "Font" and value == Enum.Font.GothamBold then
			object.FontFace = boldFont()
			fonts[object] = "bold"
		elseif key == "Font" then
			object.Font = value
			fonts[object] = nil
		else
			object[key] = value
		end
	end
	-- Track palette-backed colors for live theme repaint.
	if isText then trackColor(object, "TextColor3", object.TextColor3) end
	for key, value in pairs(props) do
		if EX_COLOR_PROPS[key] then trackColor(object, key, value) end
	end
	object.Parent = parent
	return object
end

local function round(object, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, object)
end

local function outline(object)
	return make("UIStroke", { Color = EX.stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, object)
end

local function getGuiParent()
	local holder = Library.Holder and Library.Holder.Instance
	if holder and holder.Parent then return holder.Parent end
	local ok, hui = pcall(function() return gethui() end)
	return ok and hui or game:GetService("CoreGui")
end

-- Header buttons share the library look: Element fill with an accent sweep on hover.
local SWEEP_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local function drawCloseIcon(button, zIndex)
	make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(11, 11),
		Image = "rbxassetid://130510492706892", ImageColor3 = EX.text, ImageTransparency = 0.3, ZIndex = zIndex,
	}, button)
end

local function drawMinimizeIcon(button, zIndex)
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 2),
		BackgroundColor3 = EX.text, BackgroundTransparency = 0.3, ZIndex = zIndex,
	}, button)
	round(bar, 1)
end

---Create a 32x32 header button at the top-right of a window.
---@param parent Instance
---@param offsetX number
---@param drawIcon function
---@param zIndex number?
---@return TextButton
local function createHeaderButton(parent, offsetX, drawIcon, zIndex)
	local layer = zIndex or 2
	local button = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, offsetX, 0, 11), Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = EX.element, BackgroundTransparency = 0.2, Text = "", ZIndex = layer,
	}, parent)
	round(button, 7)

	local sweep = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = layer,
	}, button)
	round(sweep, 7)
	gradients[make("UIGradient", { Rotation = -115, Color = accentSequence() }, sweep)] = true

	drawIcon(button, layer + 1)

	button.MouseEnter:Connect(function()
		tweenService:Create(sweep, SWEEP_TWEEN, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0 }):Play()
	end)
	button.MouseLeave:Connect(function()
		tweenService:Create(sweep, SWEEP_TWEEN, { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }):Play()
	end)
	return button
end

-- Shared dock: minimized windows show up here as small pills under the floating button.
local Dock = {}
local dockGui, dockHolder

local function ensureDock()
	if dockGui and dockGui.Parent then return end
	dockGui = make("ScreenGui", {
		Name = "RusherXDock", ResetOnSpawn = false, DisplayOrder = 1000, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	dockHolder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
	}, dockGui)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
	}, dockHolder)
end

---Add a pill that restores a minimized window.
---@param label string
---@param onRestore function
function Dock.add(label, onRestore)
	ensureDock()
	local pill = make("TextButton", {
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 32), BackgroundColor3 = EX.element,
		BackgroundTransparency = 0.2, Text = label, TextSize = 14, Visible = false,
	}, dockHolder)
	round(pill, 7)
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, pill)
	round(make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = EX.accent,
	}, pill), 1)
	pill.Activated:Connect(onRestore)
	return {
		show = function() pill.Visible = true end,
		hide = function() pill.Visible = false end,
		destroy = function() pill:Destroy() end,
	}
end

function Dock.destroy()
	if dockGui then
		dockGui:Destroy()
		dockGui = nil
	end
end
env.RusherXDock = Dock

-- Closing the library also tears down the Explorer and the dock.
local originalUnload = Library.Unload
if type(originalUnload) == "function" then
	Library.Unload = function(self, ...)
		pcall(function()
			if env.RusherXExplorer then env.RusherXExplorer.destroy() end
		end)
		pcall(Dock.destroy)
		return originalUnload(self, ...)
	end
end

-- Data2Code gives readable, paste-runnable output for complex values.
local function loadData2Code()
	if data2code or not request then return end
	pcall(function()
		local response = request({ Url = DATA2CODE_URL, Method = "GET" })
		local class = loadstring(response.Body)()
		if type(class) == "table" and class.Convert then data2code = class end
	end)
end

local function serialize(value, pretty)
	if data2code then
		local ok, result = pcall(data2code.Convert, value, pretty and true or false)
		if ok and type(result) == "string" then return result end
	end
	return serializeValue(value)
end

local function fmtNum(n)
	if n ~= n then return "nan" end
	if n == math.huge then return "inf" end
	if n == -math.huge then return "-inf" end
	if n % 1 == 0 and math.abs(n) < 1e15 then return string.format("%d", n) end
	local s = string.format("%.3f", n)
	s = s:gsub("0+$", "")
	s = s:gsub("%.$", "")
	return s
end

local function formatValue(value)
	local valueType = typeof(value)
	if valueType == "number" then return fmtNum(value) end
	if valueType == "string" then return (value:gsub("[\r\n]+", " ")) end
	if valueType == "boolean" then return tostring(value) end
	if valueType == "nil" then return "nil" end
	if valueType == "EnumItem" or valueType == "BrickColor" then return value.Name end
	if valueType == "Instance" then return value.Name end
	if valueType == "Vector3" then return fmtNum(value.X) .. ", " .. fmtNum(value.Y) .. ", " .. fmtNum(value.Z) end
	if valueType == "Vector2" then return fmtNum(value.X) .. ", " .. fmtNum(value.Y) end
	if valueType == "UDim" then return fmtNum(value.Scale) .. ", " .. fmtNum(value.Offset) end
	if valueType == "UDim2" then
		return fmtNum(value.X.Scale) .. ", " .. fmtNum(value.X.Offset) .. ", " .. fmtNum(value.Y.Scale) .. ", " .. fmtNum(value.Y.Offset)
	end
	if valueType == "Color3" then
		return math.floor(value.R * 255 + 0.5) .. ", " .. math.floor(value.G * 255 + 0.5) .. ", " .. math.floor(value.B * 255 + 0.5)
	end
	if valueType == "CFrame" then
		local p = value.Position
		return fmtNum(p.X) .. ", " .. fmtNum(p.Y) .. ", " .. fmtNum(p.Z)
	end
	return (serialize(value, false):gsub("%s+", " "))
end

local function valueColor(valueType)
	if valueType == "string" then return EX.good end
	if valueType == "Instance" or valueType == "EnumItem" then return EX.link end
	if valueType == "nil" then return EX.dim end
	return EX.text
end

local function parseNumbers(text, count)
	local numbers = {}
	for token in text:gmatch("[^,%s]+") do
		local number = tonumber(token)
		if not number then return nil end
		numbers[#numbers + 1] = number
	end
	if #numbers ~= count then return nil end
	return numbers
end

-- Returns nil when the text cannot be parsed for the given type.
local function parseValue(valueType, text, old)
	if valueType == "string" then return text end
	if valueType == "number" then return tonumber(text) end
	if valueType == "Vector3" then
		local n = parseNumbers(text, 3)
		return n and Vector3.new(n[1], n[2], n[3])
	elseif valueType == "Vector2" then
		local n = parseNumbers(text, 2)
		return n and Vector2.new(n[1], n[2])
	elseif valueType == "UDim" then
		local n = parseNumbers(text, 2)
		return n and UDim.new(n[1], n[2])
	elseif valueType == "UDim2" then
		local n = parseNumbers(text, 4)
		return n and UDim2.new(n[1], n[2], n[3], n[4])
	elseif valueType == "Color3" then
		local n = parseNumbers(text, 3)
		return n and Color3.fromRGB(n[1], n[2], n[3])
	elseif valueType == "CFrame" then
		local n = parseNumbers(text, 3)
		return n and (CFrame.new(n[1], n[2], n[3]) * old.Rotation)
	elseif valueType == "EnumItem" then
		local ok, item = pcall(function() return old.EnumType[text] end)
		return ok and item or nil
	elseif valueType == "BrickColor" then
		local ok, color = pcall(BrickColor.new, text)
		return ok and color or nil
	end
	return nil
end

-- Roblox API dump (cached on disk) gives the full property list per class.
local function loadApiDump()
	if apiClasses then return end
	local body
	if isfile and readfile and isfile(API_DUMP_CACHE) then
		local ok, data = pcall(readfile, API_DUMP_CACHE)
		body = ok and data or nil
	end
	if not body and request then
		local ok, response = pcall(request, { Url = API_DUMP_URL, Method = "GET" })
		body = ok and response and response.Success and response.Body or nil
		if body and writefile then pcall(writefile, API_DUMP_CACHE, body) end
	end
	if not body then return end

	local ok, decoded = pcall(httpService.JSONDecode, httpService, body)
	if not ok or type(decoded) ~= "table" or type(decoded.Classes) ~= "table" then return end

	local classes = {}
	for _, class in ipairs(decoded.Classes) do
		local props = {}
		for _, member in ipairs(class.Members or {}) do
			if member.MemberType == "Property" then
				local tags = member.Tags or {}
				local security = member.Security
				local readSecurity = type(security) == "table" and security.Read or security
				local writeSecurity = type(security) == "table" and security.Write or security
				local hidden = table.find(tags, "NotScriptable") or table.find(tags, "Deprecated") or table.find(tags, "Hidden")
				if readSecurity == "None" and not hidden then
					props[#props + 1] = {
						name = member.Name,
						category = member.Category or "Data",
						writable = writeSecurity == "None" and not table.find(tags, "ReadOnly"),
					}
				end
			end
		end
		classes[class.Name] = { super = class.Superclass, props = props }
	end
	apiClasses = classes
end

local function getPropertyDefs(inst)
	local className = inst.ClassName
	if propertyCache[className] then return propertyCache[className] end

	local defs, seen = {}, {}
	if apiClasses then
		local current = className
		local chain = {}
		while current and apiClasses[current] do
			table.insert(chain, 1, apiClasses[current].props)
			current = apiClasses[current].super
		end
		for _, props in ipairs(chain) do
			for _, def in ipairs(props) do
				if not seen[def.name] then
					seen[def.name] = true
					defs[#defs + 1] = def
				end
			end
		end
	else
		for _, entry in ipairs(EX_FALLBACK_PROPS) do
			if inst:IsA(entry[1]) then
				for _, name in ipairs(entry[2]) do
					if not seen[name] then
						seen[name] = true
						defs[#defs + 1] = { name = name, category = "Data", writable = name ~= "ClassName" }
					end
				end
			end
		end
	end

	table.sort(defs, function(a, b)
		local categoryA = a.category == "Data" and "" or a.category
		local categoryB = b.category == "Data" and "" or b.category
		if categoryA ~= categoryB then return categoryA < categoryB end
		local priorityA, priorityB = EX_PRIORITY[a.name] or 99, EX_PRIORITY[b.name] or 99
		if priorityA ~= priorityB then return priorityA < priorityB end
		return a.name < b.name
	end)

	propertyCache[className] = defs
	return defs
end

local classIconCache = {}
local function classIcon(inst)
	if inst.Parent == game then return EX_ICONS["server"] end
	local className = inst.ClassName
	local cached = classIconCache[className]
	if cached then return cached end
	local result = EX_ICONS["circle"]
	for _, rule in ipairs(EX_ICON_RULES) do
		local ok, matched = pcall(inst.IsA, inst, rule[1])
		if ok and matched then
			result = EX_ICONS[rule[2]]
			break
		end
	end
	classIconCache[className] = result
	return result
end

local function createExplorer()
	local ex = { onVisibility = nil }
	local alive = true
	local conns = {}

	local function bind(signal, callback)
		local connection = signal:Connect(callback)
		conns[#conns + 1] = connection
		return connection
	end

	-- State.
	local ROW_H = 22
	local TREE_H = 410 -- local height of the tree scroll area
	local scrollY = 0 -- custom scroll offset in local units
	local selected = nil
	local activeTab = "Properties"
	local filterName = "All"
	local suppressSearch, lastType = false, 0
	local searchToken, renderToken = 0, 0
	local picking, live = false, false
	local shown, visible, results = {}, {}, {}
	local liveRows, logLines, logDirty = {}, {}, false
	local highlights, dirty, liveConns = {}, {}, {}
	local selectedConn, viewing = nil, nil
	local lastClick = { inst = nil, time = 0 }
	local pool = {}
	local nodeOf = {}
	local rootNode = { inst = game, depth = -1, expanded = true }
	nodeOf[game] = rootNode

	-- Forward declarations.
	local selectInstance, relayout, renderRows, revealInstance, renderDetails
	local toggleNode, clearSearch, runSearch, styleChips, buildChildren, scrollToInstance

	----------------------------------------------------------------
	-- GUI skeleton
	----------------------------------------------------------------
	local gui = make("ScreenGui", {
		Name = "RusherXExplorer", ResetOnSpawn = false, DisplayOrder = 999, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getGuiParent())
	if type(Library.Extra) == "table" then table.insert(Library.Extra, { Instance = gui }) end

	-- Same chrome as the main window: glass background, small corners, UIScale, header with title.
	local WINDOW_W, WINDOW_H, HEADER_H = 800, 565, 55
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local fitScale = math.max(0.4, math.min(
		userInputService.TouchEnabled and 0.7 or 0.875, viewport.X / (WINDOW_W + 40), viewport.Y / (WINDOW_H + 40)
	))

	local window = make("Frame", {
		Name = "Window", Size = UDim2.fromOffset(WINDOW_W, WINDOW_H), BackgroundColor3 = EX.bg, BackgroundTransparency = 0.12,
		Position = UDim2.fromOffset((viewport.X - WINDOW_W * fitScale) / 2, (viewport.Y - WINDOW_H * fitScale) / 2),
		Visible = false, Active = true,
	}, gui)
	round(window, 4)
	local windowScale = make("UIScale", { Scale = fitScale }, window)
	make("Frame", {
		Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(1, 0, 1, -HEADER_H),
		BackgroundColor3 = EX.bg, BackgroundTransparency = 0.75,
	}, window)

	-- Body keeps the original 800x540 layout coordinates; every panel below is parented to it.
	local main = make("Frame", {
		Name = "Body", Position = UDim2.fromOffset(0, HEADER_H - 30), Size = UDim2.fromOffset(800, 540),
		BackgroundTransparency = 1,
	}, window)

	local strip = make("Frame", { Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1 }, window)
	local logo = make("ImageLabel", {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(35, 35), Image = "rbxassetid://" .. WINDOW_ICON,
		ScaleType = Enum.ScaleType.Fit, ImageColor3 = Color3.new(1, 1, 1),
	}, window)
	gradients[make("UIGradient", { Rotation = -115, Color = accentSequence() }, logo)] = true
	make("TextLabel", {
		Position = UDim2.fromOffset(52, 13), Size = UDim2.fromOffset(360, 15), Text = SCRIPT_NAME, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	make("TextLabel", {
		Position = UDim2.fromOffset(52, 30), Size = UDim2.fromOffset(360, 15), Text = L("Tab4"), TextSize = 14,
		TextTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	local closeButton = createHeaderButton(window, -14, drawCloseIcon)
	local minimizeButton = createHeaderButton(window, -56, drawMinimizeIcon)

	local resizeButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -6), Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = EX.element, BackgroundTransparency = 1, Text = "",
	}, window)
	round(resizeButton, 6)
	make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12),
		Image = "rbxassetid://117298577948096", ImageColor3 = EX.text, ImageTransparency = 0.3,
	}, resizeButton)

	-- Left column: search, filter chips, tree.
	local searchHolder = make("Frame", {
		Position = UDim2.fromOffset(8, 38), Size = UDim2.fromOffset(280, 28), BackgroundColor3 = EX.field,
	}, main)
	round(searchHolder, 6)
	make("ImageLabel", {
		Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(14, 14), Image = EX_ICONS["search"], ImageColor3 = EX.dim,
	}, searchHolder)
	local searchBox = make("TextBox", {
		Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -36, 1, 0), BackgroundTransparency = 1, Text = "",
		PlaceholderText = L("ExSearch"), PlaceholderColor3 = EX.dim, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, searchHolder)

	local chipBar = make("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 72), Size = UDim2.fromOffset(280, 24), BackgroundTransparency = 1,
		ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
	}, main)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
	}, chipBar)

	local chipButtons = {}
	for index, name in ipairs({ "All", "Parts", "Models", "Scripts", "Remotes", "GUI" }) do
		local chip = make("TextButton", {
			LayoutOrder = index, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = EX.field, Text = name, TextSize = 11,
		}, chipBar)
		round(chip, 5)
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, chip)
		chipButtons[name] = chip
		bind(chip.MouseButton1Click, function()
			filterName = name
			styleChips()
			runSearch()
		end)
	end

	function styleChips()
		for name, chip in pairs(chipButtons) do
			local active = name == filterName
			chip.BackgroundColor3 = active and EX.accent or EX.field
			chip.TextColor3 = active and Color3.new(1, 1, 1) or EX.dim
		end
	end
	styleChips()

	-- Plain clipping frame: scrolling is custom so UIScale can never skew row positions.
	local treeScroll = make("Frame", {
		Position = UDim2.fromOffset(8, 102), Size = UDim2.fromOffset(280, TREE_H), BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, main)
	local scrollThumb = make("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -1, 0, 0), Size = UDim2.fromOffset(4, 30),
		BackgroundColor3 = EX.dim, BackgroundTransparency = 0.5, Visible = false, ZIndex = 5,
	}, treeScroll)
	round(scrollThumb, 2)

	local statusLeft = make("TextLabel", {
		Position = UDim2.fromOffset(10, 516), Size = UDim2.fromOffset(200, 18), TextColor3 = EX.dim, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	}, main)
	make("TextLabel", {
		Position = UDim2.fromOffset(296, 516), Size = UDim2.fromOffset(468, 18), TextColor3 = EX.dim, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right, Text = L("ExHint"),
	}, main)

	-- Right column: header, tabs, content, actions.
	local rightX, rightW = 296, 496
	local breadcrumb = make("TextLabel", {
		Position = UDim2.fromOffset(rightX, 38), Size = UDim2.fromOffset(rightW, 16), TextColor3 = EX.dim, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Explorer",
	}, main)
	local headerIcon = make("ImageLabel", {
		Position = UDim2.fromOffset(rightX, 60), Size = UDim2.fromOffset(22, 22), ImageColor3 = EX.accent,
	}, main)
	local nameLabel = make("TextLabel", {
		Position = UDim2.fromOffset(rightX + 30, 58), Size = UDim2.fromOffset(rightW - 80, 26), Font = Enum.Font.GothamBold,
		TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "-",
	}, main)
	local classLabel = make("TextLabel", {
		Position = UDim2.fromOffset(rightX, 86), Size = UDim2.fromOffset(rightW - 50, 14), TextColor3 = EX.dim, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	}, main)
	local pathLabel = make("TextLabel", {
		Position = UDim2.fromOffset(rightX, 102), Size = UDim2.fromOffset(rightW - 50, 14), TextColor3 = EX.dim, TextSize = 10,
		Font = Enum.Font.Code, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "",
	}, main)
	local copyButton = make("TextButton", {
		Position = UDim2.fromOffset(rightX + rightW - 36, 60), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = EX.field, Text = "",
	}, main)
	round(copyButton, 6)
	make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16),
		Image = EX_ICONS["copy"], ImageColor3 = EX.dim,
	}, copyButton)

	local tabBar = make("Frame", {
		Position = UDim2.fromOffset(rightX, 124), Size = UDim2.fromOffset(rightW, 26), BackgroundTransparency = 1,
	}, main)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabBar)

	local tabButtons = {}
	local function styleTabs()
		for name, button in pairs(tabButtons) do
			local active = name == activeTab
			button.BackgroundColor3 = active and EX.accent or EX.field
			button.TextColor3 = active and Color3.new(1, 1, 1) or EX.dim
		end
	end
	for index, tab in ipairs({ { "Properties", "ExProps" }, { "Attributes", "ExAttrs" }, { "Source", "ExSource" }, { "Log", "ExLog" } }) do
		local button = make("TextButton", {
			LayoutOrder = index, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = EX.field, Text = L(tab[2]),
		}, tabBar)
		round(button, 6)
		make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, button)
		tabButtons[tab[1]] = button
		bind(button.MouseButton1Click, function()
			activeTab = tab[1]
			styleTabs()
			renderDetails()
		end)
	end
	styleTabs()

	local contentScroll = make("ScrollingFrame", {
		Position = UDim2.fromOffset(rightX, 156), Size = UDim2.fromOffset(rightW, 312), BackgroundTransparency = 1,
		ScrollBarThickness = 3, ScrollBarImageColor3 = EX.stroke, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, main)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, contentScroll)

	local pickHighlight = make("Highlight", {
		FillColor = EX.accent, FillTransparency = 0.6, OutlineColor = Color3.new(1, 1, 1),
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
	}, gui)

	----------------------------------------------------------------
	-- Tree model
	----------------------------------------------------------------
	function buildChildren(node)
		local old = {}
		for _, child in ipairs(node.children or {}) do old[child.inst] = child end

		local ok, children = pcall(node.inst.GetChildren, node.inst)
		children = ok and children or {}
		if #children <= 3000 then
			table.sort(children, function(a, b) return a.Name:lower() < b.Name:lower() end)
		end

		local list = {}
		for _, child in ipairs(children) do
			if child ~= gui then
				local childNode = old[child]
				if not childNode then
					childNode = { inst = child, expanded = false }
					nodeOf[child] = childNode
				end
				childNode.depth = node.depth + 1
				list[#list + 1] = childNode
			end
		end
		node.children = list
		node.hasKids = #list > 0
	end

	local function nodeHasChildren(node)
		if node.hasKids == nil then
			local ok, child = pcall(node.inst.FindFirstChildWhichIsA, node.inst, "Instance")
			node.hasKids = ok and child ~= nil
		end
		return node.hasKids
	end

	local function flatten()
		table.clear(visible)
		local function walk(nodes)
			for _, node in ipairs(nodes) do
				visible[#visible + 1] = node
				if node.expanded and node.children then walk(node.children) end
			end
		end
		walk(rootNode.children or {})
	end

	-- Screen pixels per local unit (window scale), used only to convert input deltas.
	local function absScale()
		local height = treeScroll.AbsoluteSize.Y
		return height > 0 and height / TREE_H or 1
	end

	local function maxScroll()
		return math.max(0, #shown * ROW_H - TREE_H)
	end

	local function updateThumb()
		local content = #shown * ROW_H
		if content <= TREE_H then
			scrollThumb.Visible = false
			return
		end
		local thumbHeight = math.max(24, TREE_H * TREE_H / content)
		scrollThumb.Size = UDim2.fromOffset(4, thumbHeight)
		scrollThumb.Position = UDim2.new(1, -1, 0, (TREE_H - thumbHeight) * (scrollY / maxScroll()))
		scrollThumb.Visible = true
	end

	local function setScroll(value)
		scrollY = math.clamp(value, 0, maxScroll())
		renderRows()
	end

	local function searchActive()
		return searchBox.Text ~= "" or filterName ~= "All"
	end

	function relayout()
		if searchActive() then
			shown = results
		else
			flatten()
			shown = visible
		end
		scrollY = math.clamp(scrollY, 0, maxScroll())
		statusLeft.Text = #shown .. " " .. L("ExNodes")
		renderRows()
	end

	function renderRows()
		local first = math.max(1, math.floor(scrollY / ROW_H) + 1)
		updateThumb()
		for index, row in ipairs(pool) do
			local node = shown[first + index - 1]
			row.node = node
			if node then
				local inst = node.inst
				local indent = node.flat and 6 or 6 + node.depth * 14
				local isSelected = selected == inst
				row.frame.Visible = true
				row.frame.Position = UDim2.fromOffset(0, (first + index - 2) * ROW_H - scrollY)
				row.frame.BackgroundTransparency = isSelected and 0 or 1
				row.bar.Visible = isSelected
				row.arrow.Visible = not node.flat and nodeHasChildren(node)
				row.arrow.Position = UDim2.fromOffset(indent, 4)
				row.arrow.Image = node.expanded and EX_ICONS["chevron-down"] or EX_ICONS["chevron-right"]
				row.icon.Position = UDim2.fromOffset(indent + 16, 3)
				row.icon.Image = classIcon(inst)
				row.label.Position = UDim2.fromOffset(indent + 36, 0)
				row.label.Size = UDim2.new(1, -(indent + 40), 1, 0)

				local okName, name = pcall(function() return inst.Name end)
				local suffix = inst.ClassName
				if node.flat then
					local parent = inst.Parent
					suffix ..= parent and ("  ·  " .. parent.Name) or ""
				end
				row.label.Text = richEscape(okName and name or "?") .. string.format('  <font color="#%s" size="11">', EX.dim:ToHex()) .. richEscape(suffix) .. "</font>"
			else
				row.frame.Visible = false
			end
		end
	end

	function toggleNode(node)
		if node.flat then return end
		if node.expanded then
			node.expanded = false
		else
			node.expanded = true
			if not node.children then buildChildren(node) end
		end
		relayout()
	end

	function scrollToInstance(inst, center)
		for index, node in ipairs(shown) do
			if node.inst == inst then
				local top = (index - 1) * ROW_H
				if center then
					scrollY = math.clamp(top - TREE_H / 2, 0, maxScroll())
				elseif top < scrollY then
					scrollY = math.clamp(top, 0, maxScroll())
				elseif top + ROW_H > scrollY + TREE_H then
					scrollY = math.clamp(top + ROW_H - TREE_H, 0, maxScroll())
				end
				break
			end
		end
		renderRows()
	end

	function clearSearch()
		searchToken += 1
		suppressSearch = true
		searchBox.Text = ""
		suppressSearch = false
		filterName = "All"
		styleChips()
		table.clear(results)
	end

	function revealInstance(inst)
		if not inst:IsDescendantOf(game) then
			renderRows()
			return
		end
		if searchActive() then clearSearch() end

		local chain, current = {}, inst
		while current and current ~= game do
			table.insert(chain, 1, current)
			current = current.Parent
		end

		local nodes = rootNode.children or {}
		for index, ancestor in ipairs(chain) do
			local found
			for _, node in ipairs(nodes) do
				if node.inst == ancestor then
					found = node
					break
				end
			end
			if not found then break end
			if index < #chain then
				found.expanded = true
				if not found.children then buildChildren(found) end
				nodes = found.children
			end
		end

		relayout()
		scrollToInstance(inst, true)
	end

	function runSearch()
		searchToken += 1
		local token = searchToken
		table.clear(results)
		if not searchActive() then
			relayout()
			return
		end

		local query = searchBox.Text:lower()
		local predicate = EX_FILTERS[filterName]
		local function matches(inst)
			if predicate and not predicate(inst) then return false end
			if query ~= "" and not (inst.Name:lower():find(query, 1, true) or inst.ClassName:lower():find(query, 1, true)) then
				return false
			end
			return true
		end

		statusLeft.Text = "..."
		task.spawn(function()
			local descendants = game:GetDescendants()
			for index, inst in ipairs(descendants) do
				if token ~= searchToken or not alive then return end
				local ok, matched = pcall(matches, inst)
				if ok and matched and inst ~= gui and not inst:IsDescendantOf(gui) then
					results[#results + 1] = { inst = inst, depth = 0, flat = true }
					if #results >= 1000 then break end
				end
				if index % 3000 == 0 then
					relayout()
					task.wait()
				end
			end
			if token == searchToken then relayout() end
		end)
	end

	local function currentNode()
		for _, node in ipairs(shown) do
			if node.inst == selected then return node end
		end
		return nil
	end

	local function moveSelection(delta)
		local index = 0
		for i, node in ipairs(shown) do
			if node.inst == selected then
				index = i
				break
			end
		end
		local target = shown[math.clamp(index + delta, 1, math.max(#shown, 1))]
		if target then
			selectInstance(target.inst, false)
			scrollToInstance(target.inst, false)
		end
	end

	-- Row pool: only the visible rows exist, so huge games stay fast.
	local function onRowClick(row)
		local node = row.node
		if not node then return end
		local now = os.clock()
		local isDouble = lastClick.inst == node.inst and now - lastClick.time < 0.35
		lastClick.inst, lastClick.time = node.inst, now
		selectInstance(node.inst, false)
		if isDouble then
			if node.flat then
				revealInstance(node.inst)
			else
				toggleNode(node)
			end
		end
	end

	for index = 1, 24 do
		local frame = make("TextButton", {
			Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = EX.selected, BackgroundTransparency = 1, Text = "", Visible = false,
		}, treeScroll)
		local bar = make("Frame", { Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = EX.accent, Visible = false }, frame)
		local arrow = make("ImageButton", {
			Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, ImageColor3 = EX.dim,
		}, frame)
		local iconImage = make("ImageLabel", { Size = UDim2.fromOffset(16, 16), ImageColor3 = EX.iconTint }, frame)
		local label = make("TextLabel", {
			RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "",
		}, frame)
		pool[index] = { frame = frame, bar = bar, arrow = arrow, icon = iconImage, label = label, node = nil }
		bind(frame.MouseButton1Click, function() onRowClick(pool[index]) end)
		bind(arrow.MouseButton1Click, function()
			local node = pool[index].node
			if node then toggleNode(node) end
		end)
	end
	-- Input: mouse wheel, touch drag on the list, and dragging the scrollbar thumb.
	local function mouseOverTree()
		local position = userInputService:GetMouseLocation()
		local origin, size = treeScroll.AbsolutePosition, treeScroll.AbsoluteSize
		return position.X >= origin.X and position.X <= origin.X + size.X and position.Y >= origin.Y and position.Y <= origin.Y + size.Y
	end

	local touchInput, touchLastY, thumbInput, thumbStartY, thumbStartScroll = nil, 0, nil, 0, 0

	local function beginTouch(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			touchInput, touchLastY = input, input.Position.Y
		end
	end
	bind(treeScroll.InputBegan, beginTouch)
	for _, row in ipairs(pool) do bind(row.frame.InputBegan, beginTouch) end

	bind(scrollThumb.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			thumbInput, thumbStartY, thumbStartScroll = input, input.Position.Y, scrollY
		end
	end)

	bind(userInputService.InputChanged, function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if window.Visible and mouseOverTree() then setScroll(scrollY - input.Position.Z * ROW_H * 3) end
		elseif input == touchInput then
			local y = input.Position.Y
			setScroll(scrollY - (y - touchLastY) / absScale())
			touchLastY = y
		elseif thumbInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local travel = TREE_H - scrollThumb.Size.Y.Offset
			if travel > 0 then
				local delta = (input.Position.Y - thumbStartY) / absScale()
				setScroll(thumbStartScroll + delta * maxScroll() / travel)
			end
		end
	end)

	bind(userInputService.InputEnded, function(input)
		if input == touchInput then touchInput = nil end
		if input == thumbInput or (thumbInput and input.UserInputType == Enum.UserInputType.MouseButton1) then thumbInput = nil end
	end)
	bind(treeScroll:GetPropertyChangedSignal("AbsoluteSize"), function() renderRows() end)

	bind(searchBox:GetPropertyChangedSignal("Text"), function()
		if suppressSearch then return end
		local stamp = os.clock()
		lastType = stamp
		task.delay(0.3, function()
			if alive and lastType == stamp then runSearch() end
		end)
	end)

	----------------------------------------------------------------
	-- Details panel
	----------------------------------------------------------------
	local function clearContent()
		for _, child in ipairs(contentScroll:GetChildren()) do
			if not child:IsA("UIListLayout") then child:Destroy() end
		end
		table.clear(liveRows)
		contentScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		contentScroll.CanvasPosition = Vector2.new(0, 0)
	end

	local function addMessage(text)
		return make("TextLabel", {
			Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, TextWrapped = true,
			TextColor3 = EX.dim, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, contentScroll)
	end

	local function addHeader(text)
		return make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 22), Text = string.upper(text), Font = Enum.Font.GothamBold, TextSize = 10,
			TextColor3 = EX.dim, TextXAlignment = Enum.TextXAlignment.Left,
		}, contentScroll)
	end

	-- One name/value row. options = { readOnly, read(), write(value) }.
	local function addValueRow(nameText, value, options)
		local valueType = typeof(value)
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, contentScroll)
		make("TextLabel", {
			Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0.42, -6, 1, 0), Text = nameText,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)

		local editable = not options.readOnly and EX_EDITABLE[valueType]
		local update

		if valueType == "boolean" then
			local track = make("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(34, 18), Text = "",
			}, row)
			round(track, 9)
			local knob = make("Frame", { Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1) }, track)
			round(knob, 7)
			local function paint(state)
				track.BackgroundColor3 = state and EX.accent or EX.stroke
				knob.Position = state and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
			end
			paint(value)
			update = function(newValue)
				if typeof(newValue) == "boolean" then paint(newValue) end
			end
			if editable then
				bind(track.MouseButton1Click, function()
					local okRead, current = pcall(options.read)
					if not okRead then return end
					pcall(options.write, not current)
					local okAgain, after = pcall(options.read)
					if okAgain then paint(after) end
				end)
			end
		else
			local swatch
			local swatchSpace = 0
			if valueType == "Color3" then
				swatchSpace = 22
				swatch = make("Frame", {
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(14, 14),
					BackgroundColor3 = value,
				}, row)
				round(swatch, 3)
			end
			local valueBox = make("TextBox", {
				Position = UDim2.new(0.42, 0, 0, 0), Size = UDim2.new(0.58, -(8 + swatchSpace), 1, 0), BackgroundTransparency = 1,
				Font = Enum.Font.Code, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = false,
				TextTruncate = Enum.TextTruncate.AtEnd, Text = formatValue(value), TextColor3 = valueColor(valueType),
				TextEditable = editable and true or false,
			}, row)

			update = function(newValue)
				if valueBox:IsFocused() then return end
				local text = formatValue(newValue)
				if valueBox.Text ~= text then valueBox.Text = text end
				if swatch and typeof(newValue) == "Color3" then swatch.BackgroundColor3 = newValue end
			end

			if valueType == "Instance" then
				bind(valueBox.InputBegan, function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						local okRead, current = pcall(options.read)
						if okRead and typeof(current) == "Instance" then selectInstance(current, true) end
					end
				end)
			elseif editable then
				bind(valueBox.FocusLost, function(enterPressed)
					local okRead, current = pcall(options.read)
					if enterPressed and okRead then
						local parsed = parseValue(typeof(current), valueBox.Text, current)
						if parsed ~= nil then pcall(options.write, parsed) end
					end
					local okAgain, after = pcall(options.read)
					if okAgain then
						valueBox.Text = ""
						update(after)
					end
				end)
			end
		end

		liveRows[#liveRows + 1] = { read = options.read, update = update }
	end

	local function buildProperties(inst)
		local lastCategory
		for _, def in ipairs(getPropertyDefs(inst)) do
			local ok, value = pcall(function() return inst[def.name] end)
			if ok then
				if def.category ~= lastCategory then
					addHeader(def.category)
					lastCategory = def.category
				end
				addValueRow(def.name, value, {
					readOnly = not def.writable,
					read = function() return inst[def.name] end,
					write = function(newValue) inst[def.name] = newValue end,
				})
			end
		end
	end

	local function buildAttributes(inst)
		local attributes = inst:GetAttributes()
		local names = {}
		for name in pairs(attributes) do names[#names + 1] = name end
		table.sort(names)
		if #names == 0 then addMessage(L("ExNoAttributes")) end
		for _, name in ipairs(names) do
			addValueRow(name, attributes[name], {
				readOnly = false,
				read = function() return inst:GetAttribute(name) end,
				write = function(newValue) inst:SetAttribute(name, newValue) end,
			})
		end
		local tags = collectionService:GetTags(inst)
		if #tags > 0 then
			addHeader("Tags")
			addMessage(table.concat(tags, ", "))
		end
	end

	local function copyText(text)
		if setclipboard then
			setclipboard(text)
			notify(SCRIPT_NAME, L("ExCopied"))
		end
	end

	local function buildSource(inst, token)
		if not inst:IsA("LuaSourceContainer") then
			addMessage(L("ExNotScript"))
			return
		end
		addMessage(L("ExDecompiling"))
		task.spawn(function()
			local code = safeDecompile(inst)
			if token ~= renderToken or not alive then return end
			clearContent()
			contentScroll.ScrollingDirection = Enum.ScrollingDirection.XY
			contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.XY

			local copy = make("TextButton", {
				Size = UDim2.fromOffset(120, 24), BackgroundColor3 = EX.field, Text = L("ExCopySource"),
			}, contentScroll)
			round(copy, 5)
			bind(copy.MouseButton1Click, function() copyText(code) end)

			if #code > 60000 then code = code:sub(1, 60000) .. "\n-- [truncated]" end
			local chunk = {}
			local function flush()
				if #chunk == 0 then return end
				make("TextLabel", {
					AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(0, 0, 0, 0), Text = table.concat(chunk, "\n"),
					Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = EX.text,
				}, contentScroll)
				chunk = {}
			end
			for line in (code .. "\n"):gmatch("([^\n]*)\n") do
				chunk[#chunk + 1] = line:gsub("\r", ""):gsub("\t", "    ")
				if #chunk >= 120 then flush() end
			end
			flush()
		end)
	end

	local function buildLog(inst)
		local lines = {}
		if isRemote(inst) then
			for _, call in ipairs(env.RusherXSpyLog or {}) do
				if call.remote == inst then
					local args = {}
					for index = 1, call.args.n do args[#args + 1] = serialize(call.args[index], false) end
					lines[#lines + 1] = string.format("[%s] :%s(%s)", call.time, call.method, table.concat(args, ", "))
				end
			end
			if #lines == 0 and not env.RusherXSpyActive then addMessage(L("ExEnableSpy")) end
		end
		for _, line in ipairs(logLines) do lines[#lines + 1] = line end
		if #lines == 0 then
			addMessage(L("ExNoLog"))
			return
		end
		for index = math.max(1, #lines - 199), #lines do
			make("TextLabel", {
				Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = lines[index], TextWrapped = true,
				Font = Enum.Font.Code, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
			}, contentScroll)
		end
	end

	function renderDetails()
		renderToken += 1
		local token = renderToken
		clearContent()
		logDirty = false
		local inst = selected
		if not inst then
			addMessage(L("ExNoSelection"))
			return
		end
		if activeTab == "Properties" then
			buildProperties(inst)
		elseif activeTab == "Attributes" then
			buildAttributes(inst)
		elseif activeTab == "Source" then
			buildSource(inst, token)
		else
			buildLog(inst)
		end
	end

	local function updateHeader()
		local inst = selected
		if not inst then
			nameLabel.Text, classLabel.Text, pathLabel.Text, breadcrumb.Text = "-", "", "", "Explorer"
			headerIcon.Image = ""
			return
		end
		local okName, name = pcall(function() return inst.Name end)
		nameLabel.Text = okName and name or "?"
		classLabel.Text = inst.ClassName
		headerIcon.Image = classIcon(inst)
		local okPath, path = pcall(getCleanPath, inst)
		pathLabel.Text = okPath and path or ""

		local chain, current = {}, inst
		while current and current ~= game do
			table.insert(chain, 1, current.Name)
			current = current.Parent
		end
		if #chain > 5 then chain = { "…", table.unpack(chain, #chain - 3) } end
		breadcrumb.Text = "Explorer › " .. table.concat(chain, " › ")
	end

	function selectInstance(inst, reveal)
		selected = inst
		if selectedConn then
			selectedConn:Disconnect()
			selectedConn = nil
		end
		table.clear(logLines)
		if inst then
			local ok, connection = pcall(function()
				return inst.Changed:Connect(function(property)
					local okValue, value = pcall(function() return inst[property] end)
					logLines[#logLines + 1] = string.format("[%s] %s = %s", os.date("%H:%M:%S"), tostring(property), okValue and formatValue(value) or "?")
					if #logLines > 200 then table.remove(logLines, 1) end
					logDirty = true
				end)
			end)
			if ok then selectedConn = connection end
		end
		if reveal and inst then
			revealInstance(inst)
		else
			renderRows()
		end
		updateHeader()
		renderDetails()
	end

	----------------------------------------------------------------
	-- Actions
	----------------------------------------------------------------
	local function actionTeleport()
		local inst = selected
		if not inst then return end
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local position
		pcall(function()
			if inst:IsA("BasePart") then
				position = inst.Position + Vector3.new(0, inst.Size.Y / 2 + 4, 0)
			elseif inst:IsA("Model") then
				position = inst:GetPivot().Position + Vector3.new(0, inst:GetExtentsSize().Y / 2 + 4, 0)
			else
				local part = inst:FindFirstChildWhichIsA("BasePart", true)
				if part then position = part.Position + Vector3.new(0, part.Size.Y / 2 + 4, 0) end
			end
		end)
		if not root or not position then return notify(SCRIPT_NAME, L("ExNoTarget")) end
		root.CFrame = CFrame.new(position) * root.CFrame.Rotation
	end

	local function actionView()
		local inst = selected
		local currentCamera = workspace.CurrentCamera
		if not inst or not currentCamera then return end
		local character = localPlayer.Character
		if viewing == inst then
			currentCamera.CameraSubject = character and character:FindFirstChildOfClass("Humanoid")
			viewing = nil
			return notify(SCRIPT_NAME, L("ExViewOff"))
		end
		local subject
		if inst:IsA("Humanoid") or inst:IsA("BasePart") then
			subject = inst
		elseif inst:IsA("Model") then
			subject = inst:FindFirstChildWhichIsA("Humanoid") or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		else
			subject = inst:FindFirstChildWhichIsA("BasePart", true)
		end
		if not subject then return notify(SCRIPT_NAME, L("ExNoTarget")) end
		currentCamera.CameraSubject = subject
		viewing = inst
		notify(SCRIPT_NAME, L("ExViewOn"))
	end

	local function actionHighlight()
		local inst = selected
		if not inst then return end
		if highlights[inst] then
			highlights[inst]:Destroy()
			highlights[inst] = nil
			return notify(SCRIPT_NAME, L("ExHlOff"))
		end
		if not (inst:IsA("BasePart") or inst:IsA("Model")) then return notify(SCRIPT_NAME, L("ExNoTarget")) end
		highlights[inst] = make("Highlight", {
			Adornee = inst, FillColor = EX.accent, FillTransparency = 0.55, OutlineColor = Color3.new(1, 1, 1),
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		}, gui)
		notify(SCRIPT_NAME, L("ExHlOn"))
	end

	local function refreshNodeOf(inst)
		local node = nodeOf[inst]
		if node and node.children then
			buildChildren(node)
			relayout()
		end
	end

	local menuItems = {
		{ L("ExMenuCopyName"), function(inst) copyText(inst.Name) end },
		{ L("ExMenuCopyClass"), function(inst) copyText(inst.ClassName) end },
		{ L("ExMenuCopySource"), function(inst)
			if inst:IsA("LuaSourceContainer") then
				copyText(safeDecompile(inst))
			else
				notify(SCRIPT_NAME, L("ExNotScript"))
			end
		end },
		{ L("ExMenuParent"), function(inst)
			if inst.Parent and inst.Parent ~= game then selectInstance(inst.Parent, true) end
		end },
		{ L("ExMenuClone"), function(inst)
			local clone = inst:Clone()
			if clone then
				clone.Parent = inst.Parent
				refreshNodeOf(inst.Parent)
			end
		end },
		{ L("ExMenuDestroy"), function(inst)
			local parent = inst.Parent
			inst:Destroy()
			if parent and parent ~= game then
				refreshNodeOf(parent)
				selectInstance(parent, true)
			else
				selectInstance(nil, false)
			end
		end },
		{ L("ExMenuFire"), function(inst)
			if inst:IsA("RemoteFunction") then
				task.spawn(function() inst:InvokeServer() end)
			elseif inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
				inst:FireServer()
			else
				notify(SCRIPT_NAME, L("ExNoTarget"))
			end
		end },
		{ L("ExMenuTrigger"), function(inst)
			if inst:IsA("ClickDetector") and fireclickdetector then
				fireclickdetector(inst)
			elseif inst:IsA("ProximityPrompt") and fireproximityprompt then
				fireproximityprompt(inst)
			elseif inst:IsA("BasePart") and firetouchinterest then
				local character = localPlayer.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root then
					firetouchinterest(root, inst, 0)
					task.wait()
					firetouchinterest(root, inst, 1)
				end
			else
				notify(SCRIPT_NAME, L("ExNoTarget"))
			end
		end },
	}

	local menuHeight = #menuItems * 26 + 8
	local menu = make("Frame", {
		Visible = false, ZIndex = 30, Size = UDim2.fromOffset(190, menuHeight), BackgroundColor3 = EX.panel,
		Position = UDim2.fromOffset(rightX + 4 * 96 + 92 - 190, 474 - menuHeight - 4),
	}, main)
	round(menu, 6)
	outline(menu)
	for index, item in ipairs(menuItems) do
		local entry = make("TextButton", {
			Position = UDim2.fromOffset(4, 4 + (index - 1) * 26), Size = UDim2.new(1, -8, 0, 24), BackgroundTransparency = 1,
			Text = item[1], TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31,
		}, menu)
		make("UIPadding", { PaddingLeft = UDim.new(0, 8) }, entry)
		bind(entry.MouseEnter, function() entry.BackgroundTransparency = 0.7; entry.BackgroundColor3 = EX.accent end)
		bind(entry.MouseLeave, function() entry.BackgroundTransparency = 1 end)
		bind(entry.MouseButton1Click, function()
			menu.Visible = false
			if selected then pcall(item[2], selected) end
		end)
	end

	local actionDefs = {
		{ "ExTeleport", "map-pin", actionTeleport },
		{ "ExView", "eye", actionView },
		{ "ExHighlight", "scan-search", actionHighlight },
		{ "ExCopyPath", "copy", function()
			if selected then copyText(getCleanPath(selected)) end
		end },
		{ "ExMore", "ellipsis", function() menu.Visible = not menu.Visible end },
	}
	for index, def in ipairs(actionDefs) do
		local button = make("TextButton", {
			Position = UDim2.fromOffset(rightX + (index - 1) * 96, 474), Size = UDim2.fromOffset(92, 30),
			BackgroundColor3 = EX.field, Text = L(def[1]),
		}, main)
		round(button, 6)
		outline(button)
		make("ImageLabel", {
			Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(14, 14), Image = EX_ICONS[def[2]], ImageColor3 = EX.dim,
		}, button)
		bind(button.MouseButton1Click, function() pcall(def[3]) end)
	end
	bind(copyButton.MouseButton1Click, function()
		if selected then copyText(getCleanPath(selected)) end
	end)

	----------------------------------------------------------------
	-- Window, input, pick mode
	----------------------------------------------------------------
	local dockEntry = Dock.add(L("Tab4"), function() ex.restore() end)

	local function setVisible(state)
		ex.minimized = false
		dockEntry.hide()
		if window.Visible == state then return end
		window.Visible = state
		if not state then menu.Visible = false end
		if ex.onVisibility then pcall(ex.onVisibility, state) end
	end

	function ex.show() setVisible(true) end
	function ex.hide() setVisible(false) end
	function ex.toggle() setVisible(not window.Visible) end

	-- Minimize keeps the toggle state: the window only moves to the dock.
	function ex.minimize()
		if not window.Visible then return end
		ex.minimized = true
		menu.Visible = false
		window.Visible = false
		dockEntry.show()
	end

	function ex.restore()
		ex.minimized = false
		dockEntry.hide()
		window.Visible = true
	end

	bind(closeButton.Activated, function() setVisible(false) end)
	bind(minimizeButton.Activated, function() ex.minimize() end)

	-- Corner handle scales the whole window, like the main window.
	local resizing, resizeOrigin, resizeScale, resizeSize = false, nil, 1, nil
	bind(resizeButton.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		resizing = true
		resizeOrigin = userInputService:GetMouseLocation()
		resizeScale = windowScale.Scale
		resizeSize = Vector2.new(window.AbsoluteSize.X / resizeScale, window.AbsoluteSize.Y / resizeScale)
	end)
	bind(userInputService.InputChanged, function(input)
		if not resizing then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local location = userInputService:GetMouseLocation()
		local delta = ((location.X - resizeOrigin.X) / resizeSize.X + (location.Y - resizeOrigin.Y) / resizeSize.Y) / 2
		windowScale.Scale = math.clamp(resizeScale + delta, 0.4, 2.5)
	end)
	bind(userInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = false
		end
	end)

	local dragging, dragStart, startPosition = false, nil, nil
	bind(strip.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPosition = window.Position
		end
	end)
	bind(userInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			window.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
		end
	end)
	bind(userInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	local function mouseOverWindow()
		local position = userInputService:GetMouseLocation()
		local origin, size = window.AbsolutePosition, window.AbsoluteSize
		return position.X >= origin.X and position.X <= origin.X + size.X and position.Y >= origin.Y and position.Y <= origin.Y + size.Y
	end

	local function raycastFromMouse()
		local currentCamera = workspace.CurrentCamera
		if not currentCamera then return nil end
		local position = userInputService:GetMouseLocation()
		local ray = currentCamera:ViewportPointToRay(position.X, position.Y)
		local result = workspace:Raycast(ray.Origin, ray.Direction * 10000, RaycastParams.new())
		local hit = result and result.Instance
		if hit and hit:IsA("Terrain") then return nil end
		return hit
	end

	local function setPicking(state)
		picking = state
		pickHighlight.Adornee = nil
		notify(SCRIPT_NAME, state and L("ExPickOn") or L("ExPickOff"))
	end

	function ex.pick()
		setVisible(true)
		setPicking(not picking)
	end

	bind(runService.RenderStepped, function()
		if not picking then return end
		if window.Visible and mouseOverWindow() then
			pickHighlight.Adornee = nil
			return
		end
		pickHighlight.Adornee = raycastFromMouse()
	end)

	bind(userInputService.InputBegan, function(input, processed)
		local inputType = input.UserInputType
		if inputType == Enum.UserInputType.Keyboard then
			if input.KeyCode == Enum.KeyCode.Backquote and not processed then
				ex.toggle()
				return
			end
			if not window.Visible or userInputService:GetFocusedTextBox() or not mouseOverWindow() then return end
			local key = input.KeyCode
			if key == Enum.KeyCode.Down then
				moveSelection(1)
			elseif key == Enum.KeyCode.Up then
				moveSelection(-1)
			elseif key == Enum.KeyCode.Right then
				local node = currentNode()
				if node and not node.expanded and nodeHasChildren(node) then toggleNode(node) end
			elseif key == Enum.KeyCode.Left then
				local node = currentNode()
				if node and node.expanded then
					toggleNode(node)
				elseif selected and selected.Parent and selected.Parent ~= game then
					selectInstance(selected.Parent, true)
				end
			elseif key == Enum.KeyCode.C and (userInputService:IsKeyDown(Enum.KeyCode.LeftControl) or userInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
				if selected then copyText(getCleanPath(selected)) end
			end
		elseif picking and not processed and (inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch) then
			local hit = raycastFromMouse()
			if hit then
				setPicking(false)
				selectInstance(hit, true)
			end
		end
	end)

	----------------------------------------------------------------
	-- Public API and loops
	----------------------------------------------------------------
	function ex.refresh()
		local function refresh(node)
			if not node.children then return end
			buildChildren(node)
			for _, child in ipairs(node.children) do
				if child.expanded then refresh(child) end
			end
		end
		refresh(rootNode)
		relayout()
		if selected then renderDetails() end
	end

	function ex.setLive(state)
		live = state
		for _, connection in ipairs(liveConns) do connection:Disconnect() end
		table.clear(liveConns)
		if not state then return end
		local function mark(descendant)
			local node = nodeOf[descendant.Parent]
			if node and node.children then dirty[node] = true end
		end
		liveConns[1] = game.DescendantAdded:Connect(mark)
		liveConns[2] = game.DescendantRemoving:Connect(mark)
	end

	local function onThemeChanged()
		styleChips()
		styleTabs()
		renderRows()
	end
	themeHooks[#themeHooks + 1] = onThemeChanged

	function ex.destroy()
		alive = false
		pcall(dockEntry.destroy)
		for index, hook in ipairs(themeHooks) do
			if hook == onThemeChanged then
				table.remove(themeHooks, index)
				break
			end
		end
		for _, connection in ipairs(conns) do pcall(function() connection:Disconnect() end) end
		for _, connection in ipairs(liveConns) do pcall(function() connection:Disconnect() end) end
		if selectedConn then pcall(function() selectedConn:Disconnect() end) end
		if viewing then pcall(actionView) end
		pcall(function() gui:Destroy() end)
	end

	task.spawn(function()
		while alive and env.RusherXGen == myGen do
			task.wait(0.5)
			if window.Visible then
				if activeTab == "Properties" or activeTab == "Attributes" then
					for _, liveRow in ipairs(liveRows) do
						local ok, value = pcall(liveRow.read)
						if ok then pcall(liveRow.update, value) end
					end
				elseif activeTab == "Log" and logDirty then
					renderDetails()
				end
			end
			if live and next(dirty) then
				for node in pairs(dirty) do buildChildren(node) end
				table.clear(dirty)
				if window.Visible then relayout() end
			end
		end
	end)

	-- Heavy loads run in the background; the UI works with fallbacks meanwhile.
	task.spawn(function()
		loadApiDump()
		if alive and apiClasses then
			table.clear(propertyCache)
			if selected and activeTab == "Properties" then renderDetails() end
		end
	end)
	task.spawn(loadData2Code)

	buildChildren(rootNode)
	relayout()
	renderDetails()

	return ex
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

-- Tab 4: Object Explorer (Dex-style).
local okExplorer, explorer = xpcall(createExplorer, function(err)
	warn("[RusherX] Explorer failed: " .. tostring(err))
	warn(debug.traceback())
	return err
end)
if not okExplorer then
	-- Stub keeps the menu working when the Explorer window could not be built.
	explorer = { show = function() end, hide = function() end, pick = function() end,
		refresh = function() end, setLive = function() end, destroy = function() end }
end
env.RusherXExplorer = explorer

local objectPage = Window:Page({ Name = L("Tab4"), Icon = icon("scan-search"), Columns = 2 })
local objectSection = objectPage:Section({ Name = L("ExSection"), Description = "Dex tools", Icon = icon("folder-tree"), Side = 1 })

local showToggle = objectSection:Toggle({
	Name = L("ExShow"), Flag = "ObjectExplorerWindow", Default = false,
	Callback = function(value)
		if value then explorer.show() else explorer.hide() end
	end,
})
explorer.onVisibility = function(state)
	pcall(function() showToggle:Set(state) end)
end

objectSection:Button({ Name = L("ExPick"), Callback = function() explorer.pick() end })
objectSection:Button({ Name = L("ExRefresh"), Callback = function() explorer.refresh() end })
objectSection:Toggle({
	Name = L("ExLive"), Flag = "ObjectExplorerLive", Default = false,
	Callback = function(value) explorer.setLive(value) end,
})
objectSection:Button({ Name = L("ExHow"), Callback = function() notify(SCRIPT_NAME, L("ExHowText")) end })

-- Settings page (theme / config / keybind).
pcall(function() Library:CreateSettingsPage(Window) end)

pcall(function() Window:Init() end)

-- Main window: minimize button beside the library header buttons, plus a dock pill to restore it.
local okMinimize, minimizeError = pcall(function()
	local mainFrame = Window.Items and Window.Items.MainFrame and Window.Items.MainFrame.Instance
	local mainDock = Dock.add(SCRIPT_NAME, function() Window:SetOpen(true) end)

	-- Keep the pill in sync with every way the window can open or close (button, keybind, floating button).
	local originalSetOpen = Window.SetOpen
	Window.SetOpen = function(self, isOpen)
		originalSetOpen(self, isOpen)
		if self.IsOpen then mainDock.hide() else mainDock.show() end
	end

	if mainFrame then
		local mainMinimize = createHeaderButton(mainFrame, -140, drawMinimizeIcon, 2)
		mainMinimize.Activated:Connect(function() Window:SetOpen(false) end)
	end
end)
if not okMinimize then warn("[RusherX] Minimize setup failed: " .. tostring(minimizeError)) end
