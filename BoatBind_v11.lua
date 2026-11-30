-- ============================================
-- 造船寻宝 · 手机版自定义按键绑定   BoatBind v11
-- PC 端的绑定工具（点方块→点座位→按键盘）手机没有
-- v11：① 改成「选中单个按钮再改」：点「选择/编辑按钮」→点屏幕上的按钮选中它
--         之后拖它=只移动这一个；大小/透明度 ± 也只改这一个按钮
--     ② 绑定槽/方块/控制器/按键名称翻译成中文，一眼看清绑的是哪个
-- v10：① 打开脚本自动把背包里所有工具整理到 Roblox 自带工具栏（Backpack 根层）
--         —— 手机上就能在底部工具栏看到全部工具，不再藏在子文件夹/角色身上
-- v9：① 撤销「自动装备扳手」（装备了反而绑定不了，不装备才能绑）
--     ② 修复移动模式拖不动：改在按钮自身 InputBegan 启动拖动
--     ③ 悬浮按钮改成可长按（按住持续按键，松开才停）
-- 本脚本召唤出功能一样的绑定面板：点按钮选键，不用键盘
-- 原理与 PC 端完全相同：调用游戏 BindTool 的 RF 完成绑定
-- v6：① 悬浮按钮改白色 + 透明度默认 75%，可在面板里自己调
--     ② 删掉按钮左上角那个「≡」移动手柄，改在面板里用「移动位置」按钮拖动
--     ③ 标题栏加「−」最小化按钮，收起后点左边「BB」圆钮可再打开
-- v5：① 快捷按钮改成屏幕悬浮圆形按钮（可拖动/隐藏/调大小）
--     ② 修复「拿上扳手就不能绑定」：深度扫描工具 + 缓存 RF + 多 RF 逐个尝试
-- 关闭面板：右上角 ×（悬浮按钮不会关掉，可用面板里的「隐藏」）
-- ============================================
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer

if type(_G.BoatBindStop) == "function" then pcall(_G.BoatBindStop) end

local KEY_LIST = { "Q","W","E","R","T","F","G","Z","X","C","V","B",
    "One","Two","Three","Four","Five","Six","Seven","Eight","Nine","Zero" }

-- ---------- v11：把游戏里的英文名称翻译成中文（绑定槽/方块/控制器/按键） ----------
-- 做关键字替换：长的词排前面，避免 VehicleSeat 被 Seat 抢先匹配
local CN_WORDS = {
    { "VehicleSeat", "驾驶座" }, { "RocketLauncher", "火箭筒" },
    { "Seat", "座位" }, { "Button", "按钮" }, { "Switch", "开关" },
    { "Lever", "拉杆" }, { "Controller", "控制器" }, { "Remote", "遥控" },
    { "Thruster", "推进器" }, { "Piston", "活塞" }, { "Servo", "伺服" },
    { "Wheel", "轮子" }, { "Engine", "引擎" }, { "Cannon", "大炮" },
    { "Hinge", "铰链" }, { "Rocket", "火箭" }, { "Fluid", "流体" },
    { "Block", "方块" }, { "Model", "模型" },
    { "Forward", "前进" }, { "Backward", "后退" }, { "Back", "后退" },
    { "Left", "左" }, { "Right", "右" }, { "Up", "上" }, { "Down", "下" },
    { "Throttle", "油门" }, { "Steer", "转向" }, { "Turn", "转向" },
    { "Brake", "刹车" }, { "Jump", "跳跃" }, { "Boost", "加速" },
    { "Bind", "绑定" }, { "Input", "输入" },
}
local KEY_CN = { One="1", Two="2", Three="3", Four="4", Five="5",
    Six="6", Seven="7", Eight="8", Nine="9", Zero="0" }

-- 按键显示：One→1 这种，字母键原样
local function keyLabel(name)
    return KEY_CN[name] or tostring(name)
end

-- 名称翻译：关键字替换成中文；翻译不出就保留原文
local function cnName(name)
    local s = tostring(name or "")
    local out = s
    for _, pair in ipairs(CN_WORDS) do
        -- 不区分大小写替换
        local pat = pair[1]:lower()
        local i, j = out:lower():find(pat, 1, true)
        while i do
            out = out:sub(1, i - 1) .. pair[2] .. out:sub(j + 1)
            local ni, nj = out:lower():find(pat, i + #pair[2], true)
            i, j = ni, nj
        end
    end
    -- 如果完全没翻译出来（仍是纯英文），保留原文；否则返回中文
    return out
end

local connections = {}
local stopped = false

local HttpService = game:GetService("HttpService")

-- ---------- 自定义悬浮按钮（持久化） ----------
local FS_OK = (type(writefile) == "function" and type(readfile) == "function")
local SAVE_FILE = "BoatBindButtons.json"
local customBtns = {}
local BTN_SIZE = 58
local BTN_TRANSPARENCY = 0.75   -- 悬浮按钮透明度：0=不透明 1=全透明；0.75=75%
local TRANS = 75                 -- 百分比显示，方便面板加减
local floatX, floatY, floatOffX, floatOffY = 0.94, 0.38, 0, 0

-- v11：给每个按钮补齐独立属性（大小/透明度/位置偏移），兼容旧格式
local function normalizeBtns()
    for _, it in ipairs(customBtns) do
        it.size = tonumber(it.size) or BTN_SIZE
        it.trans = tonumber(it.trans) or TRANS
        it.ox = tonumber(it.ox) or 0
        it.oy = tonumber(it.oy) or 0
    end
end

local function loadCustom()
    if not FS_OK then return end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(SAVE_FILE)) end)
    if not ok or type(data) ~= "table" then return end
    if data.buttons then
        customBtns = data.buttons
        BTN_SIZE = tonumber(data.size) or 58
        TRANS = tonumber(data.trans) or 75
        BTN_TRANSPARENCY = math.clamp(TRANS / 100, 0, 1)
        if data.float then
            floatX = tonumber(data.float.x) or floatX
            floatY = tonumber(data.float.y) or floatY
            floatOffX = tonumber(data.float.ox) or floatOffX
            floatOffY = tonumber(data.float.oy) or floatOffY
        end
    elseif #data > 0 then
        customBtns = data -- 兼容旧格式（纯数组）
    end
    normalizeBtns()
end

local function saveCustom()
    if not FS_OK then return end
    pcall(function()
        writefile(SAVE_FILE, HttpService:JSONEncode({
            buttons = customBtns,
            size = BTN_SIZE,
            trans = TRANS,
            float = { x = floatX, y = floatY, ox = floatOffX, oy = floatOffY },
        }))
    end)
end

-- ---------- 模拟按键 ----------
local VIM = nil
do
    local ok, s = pcall(game.GetService, game, "VirtualInputManager")
    if ok and s then VIM = s end
end

-- 解析按键名 -> KeyCode
local function keyCodeOf(keyName)
    local kc
    pcall(function() kc = Enum.KeyCode[keyName] end)
    return kc
end

-- 按下并保持（不自动松开）——用于长按
local function keyDown(keyName)
    local kc = keyCodeOf(keyName)
    if not kc then return nil end
    if VIM then
        local ok = pcall(function() VIM:SendKeyEvent(true, kc, false, game) end)
        if ok then return kc end
    end
    if type(keypress) == "function" then
        local ok = pcall(keypress, kc)
        if ok then return kc end
    end
    return nil
end

-- 松开已按下的键
local function keyUp(kc)
    if not kc then return end
    if VIM then pcall(function() VIM:SendKeyEvent(false, kc, false, game) end) end
    if type(keyrelease) == "function" then pcall(keyrelease, kc) end
end

-- 单击：按下后 0.12s 松开（保留给不需要长按的场景）
local function pressKey(keyName)
    local kc = keyDown(keyName)
    if not kc then return false end
    task.delay(0.12, function() keyUp(kc) end)
    return true
end

-- ---------- 绑定工具 / RF（修复拿上扳手失效） ----------
local cachedRF, cachedTool = nil, nil

local function kidsOf(inst)
    local ok, list = pcall(function() return inst:GetChildren() end)
    if ok then return list end
    return {}
end

local function collectTools()
    local list, seen = {}, {}
    local function add(t)
        local ok, isTool = pcall(function() return t:IsA("Tool") end)
        if ok and isTool and not seen[t] then seen[t] = true; list[#list + 1] = t end
    end
    -- 背包（没拿扳手时）
    local bp = LP:FindFirstChild("Backpack") or LP.Backpack
    if bp then for _, c in ipairs(kidsOf(bp)) do add(c) end end
    -- 角色（拿在手上时）
    local char = LP.Character
    if char then for _, c in ipairs(kidsOf(char)) do add(c) end end
    -- 从游戏文件里深度找
    local function deep(root, depth)
        if depth > 6 or not root then return end
        for _, d in ipairs(kidsOf(root)) do
            add(d)
            local ok, cont = pcall(function()
                return d:IsA("Folder") or d:IsA("Configuration") or d:IsA("Model")
            end)
            if ok and cont then deep(d, depth + 1) end
        end
    end
    deep(ReplicatedStorage, 0)
    return list
end

local function findRF(tool)
    if not tool then return nil end
    local direct = tool:FindFirstChild("RF") or tool:FindFirstChild("RF2")
    if direct then return direct end
    local found
    local function scan(root, depth)
        if depth > 5 or found then return end
        for _, d in ipairs(kidsOf(root)) do
            local ok, isRF = pcall(function() return d:IsA("RemoteFunction") end)
            if ok and isRF then
                local n = d.Name:lower()
                if n:find("rf") or n:find("bind") or n:find("remote") then
                    found = d
                    return
                end
                found = found or d
            end
            scan(d, depth + 1)
            if found then return end
        end
    end
    scan(tool, 0)
    return found
end

local function collectRFs()
    local rfs, seen = {}, {}
    local tools = collectTools()
    -- 名字含 bind / wrench 的优先
    local ordered = {}
    for _, t in ipairs(tools) do
        local ok, n = pcall(function() return t.Name:lower() end)
        if ok and (n:find("bind") or n:find("wrench") or n:find("扳手")) then
            ordered[#ordered + 1] = t
        end
    end
    for _, t in ipairs(tools) do
        local dup = false
        for _, x in ipairs(ordered) do if x == t then dup = true end end
        if not dup then ordered[#ordered + 1] = t end
    end
    for _, t in ipairs(ordered) do
        local rf = findRF(t)
        if rf and not seen[rf] then seen[rf] = true; rfs[#rfs + 1] = rf end
    end
    return rfs
end

local function ensureRF()
    -- 缓存的有效就直接用（拿上扳手后实例移动也不会失效）
    if cachedRF then
        local ok, alive = pcall(function()
            return cachedRF.Parent ~= nil and cachedTool ~= nil and cachedTool.Parent ~= nil
        end)
        if ok and alive then return cachedRF end
        cachedRF, cachedTool = nil, nil
    end
    local rfs = collectRFs()
    if #rfs > 0 then
        cachedRF = rfs[1]
        return cachedRF
    end
    return nil
end

-- ---------- v8：精确找到 BindTool 本体（不靠名字模糊搜） ----------
local function getBindTool()
    local found
    pcall(function()
        local char = LP.Character
        local bp = LP:FindFirstChild("Backpack") or LP.Backpack
        -- 手上优先，其次背包
        found = (char and char:FindFirstChild("BindTool"))
            or (bp and bp:FindFirstChild("BindTool"))
    end)
    if found then return found end
    -- 兜底：在所有工具里找名字像绑定工具的
    for _, t in ipairs(collectTools()) do
        local ok, n = pcall(function() return t.Name:lower() end)
        if ok and (n == "bindtool" or n == "bind tool" or n:find("bindtool")) then
            return t
        end
    end
    return nil
end

-- 只从 BindTool 本体里取 RF / UnbindRF，绝不拿别的工具的 RemoteFunction
local function getPreciseRFs()
    local tool = getBindTool()
    if not tool then return nil, nil end
    local bindRF, unbindRF
    pcall(function()
        bindRF = tool:FindFirstChild("RF") or tool:FindFirstChild("RF2")
        unbindRF = tool:FindFirstChild("UnbindRF")
    end)
    -- 兜底：工具里深度找一个 RemoteFunction
    if not bindRF then
        local function scan(root, depth)
            if depth > 4 or bindRF then return end
            for _, d in ipairs(kidsOf(root)) do
                local ok, isRF = pcall(function() return d:IsA("RemoteFunction") end)
                if ok and isRF and d ~= unbindRF then bindRF = d; return end
                scan(d, depth + 1)
                if bindRF then return end
            end
        end
        scan(tool, 0)
    end
    return bindRF, unbindRF
end

-- ---------- 方块扫描 ----------
local function isController(model)
    if not model then return false end
    if model:FindFirstChild("VehicleSeat") then return true end
    local n = model.Name
    if n == "Lever" or n == "Switch" or n == "SwitchBig" or n == "Button"
        or n == "Delay" or n == "Gate" then return true end
    local ok, tagged = pcall(CollectionService.HasTag, CollectionService, model, "SeatInput")
    if ok and tagged then return true end
    ok, tagged = pcall(CollectionService.HasTag, CollectionService, model, "SwitchInput")
    if ok and tagged then return true end
    return false
end

local function getMyBlocks()
    local ok, result = pcall(function()
        local root = workspace:FindFirstChild("Blocks")
        local mine = root and root:FindFirstChild(LP.Name)
        return mine and mine:GetChildren() or {}
    end)
    return ok and result or {}
end

local function collectBinds()
    local list = {}
    for _, m in ipairs(getMyBlocks()) do
        if m:IsA("Model") then
            for _, ch in ipairs(m:GetChildren()) do
                if ch:IsA("IntValue") and ch.Name:sub(1, 4) == "Bind" then
                    table.insert(list, { value = ch, block = m })
                end
            end
        end
    end
    return list
end

local function collectControllers()
    local list = {}
    for _, m in ipairs(getMyBlocks()) do
        if m:IsA("Model") and isController(m) then table.insert(list, m) end
    end
    return list
end

-- ---------- UI：主面板 ----------
local sg = Instance.new("ScreenGui")
sg.Name = "BoatBindUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 2000000
do
    local ok = pcall(function() sg.Parent = game:GetService("CoreGui") end)
    if not ok then sg.Parent = LP:WaitForChild("PlayerGui") end
end

local PW, PH = 400, 820
local uiScale = Instance.new("UIScale")
uiScale.Parent = sg

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -10, 0, 10)
panel.Size = UDim2.fromOffset(PW, PH)
panel.BackgroundColor3 = Color3.fromRGB(24, 26, 29)
panel.BorderSizePixel = 0
panel.Parent = sg

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = panel

local function updateScale()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(720, 1280)
    uiScale.Scale = math.min(vp.X / (PW + 30), vp.Y / (PH + 30), 1)
end
updateScale()

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -110, 0, 44)
title.Position = UDim2.new(0, 16, 0, 6)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.fromRGB(235, 235, 235)
title.TextSize = 18
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "自定义按键绑定 · 手机版"
title.Parent = panel

-- 拖动面板（按住标题栏）
do
    local dragging = false
    local dragStart, startPos = nil, nil
    local function isPress(input)
        local t = input.UserInputType
        return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
    end
    title.InputBegan:Connect(function(input)
        if isPress(input) then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
        end
    end)
    connections[#connections + 1] = UserInputService.InputEnded:Connect(function(input)
        if isPress(input) then dragging = false end
    end)
    connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
        local scale = (uiScale.Scale and uiScale.Scale > 0) and uiScale.Scale or 1
        local dx = (input.Position.X - dragStart.X) / scale
        local dy = (input.Position.Y - dragStart.Y) / scale
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + dx,
            startPos.Y.Scale, startPos.Y.Offset + dy)
    end)
end

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(34, 34)
closeBtn.Position = UDim2.new(1, -44, 0, 10)
closeBtn.Text = "×"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.TextSize = 24
closeBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 53)
closeBtn.BorderSizePixel = 0
closeBtn.Parent = panel

-- 最小化按钮（收起面板，留一个「BB」圆钮可再打开）
local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(34, 34)
minBtn.Position = UDim2.new(1, -84, 0, 10)
minBtn.Text = "−"
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.TextSize = 22
minBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 53)
minBtn.BorderSizePixel = 0
minBtn.Parent = panel

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -32, 0, 34)
status.Position = UDim2.new(0, 16, 0, 52)
status.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
status.TextColor3 = Color3.fromRGB(120, 200, 120)
status.TextSize = 13
status.Font = Enum.Font.Gotham
status.TextWrapped = true
status.Text = "正在初始化..."
status.Parent = panel

local function mkLabel(y, txt)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -32, 0, 20)
    l.Position = UDim2.new(0, 16, 0, y)
    l.BackgroundTransparency = 1
    l.TextColor3 = Color3.fromRGB(150, 155, 160)
    l.TextSize = 13
    l.Font = Enum.Font.GothamBold
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Text = txt
    l.Parent = panel
    return l
end

local function mkList(y, h)
    local f = Instance.new("ScrollingFrame")
    f.Size = UDim2.new(1, -32, 0, h)
    f.Position = UDim2.new(0, 16, 0, y)
    f.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
    f.BorderSizePixel = 0
    f.ScrollBarThickness = 4
    f.CanvasSize = UDim2.new(0, 0, 0, 0)
    f.Parent = panel
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, 4)
    l.Parent = f
    return f
end

mkLabel(92, "① 选要绑定的方块（带绑定槽的）")
local bindList = mkList(114, 110)
mkLabel(230, "② 选控制器（座位 / 开关 / 按钮）")
local ctrlList = mkList(252, 110)
mkLabel(368, "③ 选按键（点击选择）")

local keyFrame = Instance.new("ScrollingFrame")
keyFrame.Size = UDim2.new(1, -32, 0, 84)
keyFrame.Position = UDim2.new(0, 16, 0, 390)
keyFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
keyFrame.BorderSizePixel = 0
keyFrame.ScrollBarThickness = 4
keyFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
keyFrame.Parent = panel
do
    local g = Instance.new("UIGridLayout")
    g.CellSize = UDim2.fromOffset(52, 34)
    g.CellPadding = UDim2.fromOffset(4, 4)
    g.SortOrder = Enum.SortOrder.LayoutOrder
    g.Parent = keyFrame
end

local footY = 752
local bindBtn = Instance.new("TextButton")
bindBtn.Size = UDim2.new(0.3, -12, 0, 44)
bindBtn.Position = UDim2.new(0, 16, 0, footY)
bindBtn.Text = "绑定"
bindBtn.TextColor3 = Color3.new(1, 1, 1)
bindBtn.TextSize = 16
bindBtn.Font = Enum.Font.GothamBold
bindBtn.BackgroundColor3 = Color3.fromRGB(46, 140, 80)
bindBtn.BorderSizePixel = 0
bindBtn.Parent = panel

local unbindBtn = Instance.new("TextButton")
unbindBtn.Size = UDim2.new(0.3, -12, 0, 44)
unbindBtn.Position = UDim2.new(0.35, -4, 0, footY)
unbindBtn.Text = "解绑"
unbindBtn.TextColor3 = Color3.new(1, 1, 1)
unbindBtn.TextSize = 16
unbindBtn.Font = Enum.Font.GothamBold
unbindBtn.BackgroundColor3 = Color3.fromRGB(150, 60, 60)
unbindBtn.BorderSizePixel = 0
unbindBtn.Parent = panel

local scanBtn = Instance.new("TextButton")
scanBtn.Size = UDim2.new(0.3, -12, 0, 44)
scanBtn.Position = UDim2.new(0.7, 4, 0, footY)
scanBtn.Text = "重新扫描"
scanBtn.TextColor3 = Color3.new(1, 1, 1)
scanBtn.TextSize = 14
scanBtn.Font = Enum.Font.GothamBold
scanBtn.BackgroundColor3 = Color3.fromRGB(50, 54, 60)
scanBtn.BorderSizePixel = 0
scanBtn.Parent = panel

-- ---------- 交互状态 ----------
local selBind, selCtrl, selKey = nil, nil, nil
local bindRows, ctrlRows = {}, {}

local function clearList(f)
    for _, c in ipairs(f:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
end

local function fillList(f, items, render, onClick, store)
    clearList(f)
    for i, item in ipairs(items) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -8, 0, 30)
        b.Text = render(item)
        b.TextColor3 = Color3.fromRGB(220, 220, 220)
        b.TextSize = 13
        b.Font = Enum.Font.Gotham
        b.BackgroundColor3 = Color3.fromRGB(34, 38, 43)
        b.BorderSizePixel = 0
        b.Parent = f
        b.MouseButton1Click:Connect(function()
            for _, r in ipairs(store) do
                if r.BackgroundColor3 ~= Color3.fromRGB(34, 38, 43) then
                    r.BackgroundColor3 = Color3.fromRGB(34, 38, 43)
                end
            end
            b.BackgroundColor3 = Color3.fromRGB(46, 140, 80)
            onClick(i)
        end)
        store[i] = b
        f.CanvasSize = UDim2.new(0, 0, 0, i * 34)
    end
end

local function setStatus(txt, good)
    status.Text = txt
    status.TextColor3 = good and Color3.fromRGB(120, 200, 120) or Color3.fromRGB(220, 140, 90)
end

local function refreshKeyColors()
    for _, b in ipairs(keyFrame:GetChildren()) do
        if b:IsA("TextButton") then
            if b.Text == selKey then
                b.BackgroundColor3 = Color3.fromRGB(46, 140, 80)
            else
                b.BackgroundColor3 = Color3.fromRGB(34, 38, 43)
            end
        end
    end
end

do
    for i, keyName in ipairs(KEY_LIST) do
        local b = Instance.new("TextButton")
        b.Text = keyName
        b.TextColor3 = Color3.fromRGB(220, 220, 220)
        b.TextSize = 14
        b.Font = Enum.Font.GothamBold
        b.BackgroundColor3 = Color3.fromRGB(34, 38, 43)
        b.BorderSizePixel = 0
        b.LayoutOrder = i
        b.Parent = keyFrame
        b.MouseButton1Click:Connect(function()
            selKey = keyName
            refreshKeyColors()
        end)
        keyFrame.CanvasSize = UDim2.new(0, 0, 0, math.ceil(#KEY_LIST / 6) * 40)
    end
end

-- ---------- ④ 屏幕悬浮圆形按钮 ----------
local deleteMode = false
loadCustom()

local floatHolder = Instance.new("Frame")
floatHolder.Name = "FloatButtons"
floatHolder.Size = UDim2.fromOffset(0, 0)
floatHolder.Position = UDim2.new(floatX, floatOffX, floatY, floatOffY)
floatHolder.BackgroundTransparency = 1
floatHolder.Visible = true
floatHolder.Parent = sg

-- ---------- v11 编辑模式：选中单个按钮后再改（位置/大小/透明度） ----------
local floatBtns = {}          -- 屏幕悬浮按钮实例（前置声明，供下方闭包引用）
local buttonPos               -- 计算第 i 个按钮的位置（前置声明）
local renderFloats            -- 渲染悬浮按钮（前置声明）
local refreshSelLabels        -- 刷新「选中按钮」的大小/透明度标签（前置声明）

local editMode = false
local selectedIdx = nil       -- 当前选中的按钮序号
local dragState = { dragging = false, idx = nil, start = nil, startOx = 0, startOy = 0 }
local function isPressInput(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

-- 第 i 个按钮的位置：按序号竖排的基准 + 该按钮自己的偏移（ox/oy）
buttonPos = function(i)
    local y = 0
    for j = 1, i - 1 do
        local s = (customBtns[j] and customBtns[j].size) or BTN_SIZE
        y = y + s + 8
    end
    local item = customBtns[i]
    return UDim2.new(0, item.ox or 0, 0, y + (item.oy or 0))
end

-- 编辑模式下按下某按钮：选中它并开始「只拖动这一个」
local function beginFloatDrag(input, idx)
    if not editMode or not isPressInput(input) then return end
    local item = customBtns[idx]
    if not item then return end
    selectedIdx = idx
    dragState.dragging = true
    dragState.idx = idx
    dragState.start = input.Position
    dragState.startOx = item.ox or 0
    dragState.startOy = item.oy or 0
    if renderFloats then renderFloats() end
    if refreshSelLabels then refreshSelLabels() end
    setStatus("已选中按钮「" .. tostring(item.name) .. "」· 拖它单独移动 / 用 ⑤⑥ 改大小和透明度", true)
end
do
    connections[#connections + 1] = UserInputService.InputEnded:Connect(function(input)
        if isPressInput(input) and dragState.dragging then
            dragState.dragging = false
            dragState.idx = nil
            saveCustom()
        end
    end)
    connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if not dragState.dragging or not editMode or not dragState.idx then return end
        local t = input.UserInputType
        if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
        local item = customBtns[dragState.idx]
        if not item then return end
        local scale = (uiScale.Scale and uiScale.Scale > 0) and uiScale.Scale or 1
        local dx = (input.Position.X - dragState.start.X) / scale
        local dy = (input.Position.Y - dragState.start.Y) / scale
        item.ox = dragState.startOx + dx
        item.oy = dragState.startOy + dy
        local b = floatBtns[dragState.idx]
        if b then b.Position = buttonPos(dragState.idx) end
    end)
end

renderFloats = function()
    -- 多余的按钮销毁
    for i = #floatBtns, #customBtns + 1, -1 do
        if floatBtns[i] then floatBtns[i]:Destroy() end
        floatBtns[i] = nil
    end
    for i, item in ipairs(customBtns) do
        local b = floatBtns[i]
        if not b then
            b = Instance.new("TextButton")
            b.Font = Enum.Font.GothamBold
            b.TextColor3 = Color3.fromRGB(20, 20, 20)
            b.BorderSizePixel = 0
            b.Parent = floatHolder
            do
                local cor = Instance.new("UICorner")
                cor.CornerRadius = UDim.new(1, 0)
                cor.Parent = b
                local st = Instance.new("UIStroke")
                st.Color = Color3.fromRGB(255, 255, 255)
                st.Transparency = 0.35
                st.Thickness = 2
                st.Parent = b
            end
            floatBtns[i] = b
            local idx = i
            local heldKC = nil  -- 当前按下的键（长按保持）
            -- 按下：编辑模式→选中并拖动这一个；删除模式→删除；否则→按住键（可长按）
            b.InputBegan:Connect(function(input)
                if not isPressInput(input) then return end
                if editMode then
                    beginFloatDrag(input, idx)
                    return
                end
                if deleteMode then
                    local real = nil
                    for j, it in ipairs(customBtns) do if it == item then real = j end end
                    if real then
                        table.remove(customBtns, real)
                        if selectedIdx == real then selectedIdx = nil end
                        saveCustom()
                        renderFloats()
                        setStatus("已删除悬浮按钮：" .. tostring(item.name), true)
                    end
                    return
                end
                heldKC = keyDown(item.key)
                if heldKC then
                    setStatus("按住 [" .. tostring(item.key) .. "]（" .. tostring(item.name) .. "）· 松开停止", true)
                else
                    setStatus("模拟按键失败：执行器不支持 VirtualInputManager", false)
                end
            end)
            -- 松开：停止按键（长按结束）
            local function onRelease(input)
                if not isPressInput(input) then return end
                if heldKC then
                    keyUp(heldKC)
                    heldKC = nil
                end
            end
            b.InputEnded:Connect(onRelease)
        end
        local sz = item.size or BTN_SIZE
        local tr = (item.trans or TRANS) / 100
        local isSel = (selectedIdx == i)
        b.Size = UDim2.fromOffset(sz, sz)
        b.Position = buttonPos(i)
        b.TextSize = math.max(9, math.floor(sz * 0.26))
        b.Text = tostring(item.name)
        b.BackgroundColor3 = deleteMode and Color3.fromRGB(150, 60, 60) or Color3.fromRGB(255, 255, 255)
        b.BackgroundTransparency = deleteMode and 0.25 or tr
        local stroke = b:FindFirstChild("UIStroke")
        if stroke then
            -- 选中：绿色粗边框高亮
            if isSel then
                stroke.Color = Color3.fromRGB(46, 200, 90)
                stroke.Transparency = 0
                stroke.Thickness = 4
            elseif deleteMode then
                stroke.Color = Color3.fromRGB(255, 200, 200)
                stroke.Transparency = 0.25
                stroke.Thickness = 2
            else
                stroke.Color = Color3.fromRGB(255, 255, 255)
                stroke.Transparency = math.clamp(tr, 0, 0.9)
                stroke.Thickness = 2
            end
        end
    end
end

-- 面板里的 ④ 管理区
mkLabel(478, "④ 屏幕悬浮按钮（添加后在游戏界面上点）")

local nameInput = Instance.new("TextBox")
nameInput.Size = UDim2.new(0.42, -12, 0, 36)
nameInput.Position = UDim2.new(0, 16, 0, 500)
nameInput.PlaceholderText = "按钮名字（可空）"
nameInput.Text = ""
nameInput.TextColor3 = Color3.new(1, 1, 1)
nameInput.TextSize = 14
nameInput.Font = Enum.Font.Gotham
nameInput.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
nameInput.BorderSizePixel = 0
nameInput.ClearTextOnFocus = false
nameInput.Parent = panel

local addBtn = Instance.new("TextButton")
addBtn.Size = UDim2.new(0.29, -12, 0, 36)
addBtn.Position = UDim2.new(0.42, 0, 0, 500)
addBtn.Text = "添加按钮"
addBtn.TextColor3 = Color3.new(1, 1, 1)
addBtn.TextSize = 14
addBtn.Font = Enum.Font.GothamBold
addBtn.BackgroundColor3 = Color3.fromRGB(46, 140, 80)
addBtn.BorderSizePixel = 0
addBtn.Parent = panel

local delModeBtn = Instance.new("TextButton")
delModeBtn.Size = UDim2.new(0.29, -12, 0, 36)
delModeBtn.Position = UDim2.new(0.71, 0, 0, 500)
delModeBtn.Text = "删除按钮"
delModeBtn.TextColor3 = Color3.fromRGB(235, 160, 120)
delModeBtn.TextSize = 14
delModeBtn.Font = Enum.Font.GothamBold
delModeBtn.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
delModeBtn.BorderSizePixel = 0
delModeBtn.Parent = panel

mkLabel(546, "⑤ 选中按钮的大小（先点 ⑦ 选中）")

local function sizeBtn(x, w, txt, bg, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, w, 0, 36)
    b.Position = UDim2.new(0, x, 0, y or 568)
    b.Text = txt
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 14
    b.Font = Enum.Font.GothamBold
    b.BackgroundColor3 = bg
    b.BorderSizePixel = 0
    b.Parent = panel
    return b
end

local sizeLabel = Instance.new("TextLabel")
sizeLabel.Size = UDim2.fromOffset(64, 36)
sizeLabel.Position = UDim2.new(0, 82, 0, 568)
sizeLabel.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
sizeLabel.TextColor3 = Color3.fromRGB(120, 200, 120)
sizeLabel.TextSize = 15
sizeLabel.Font = Enum.Font.GothamBold
sizeLabel.Text = tostring(BTN_SIZE)
sizeLabel.Parent = panel

local minusBtn = sizeBtn(16, 64, "-", Color3.fromRGB(50, 54, 60))
local plusBtn = sizeBtn(150, 64, "+", Color3.fromRGB(50, 54, 60))
local resetBtn = sizeBtn(220, 74, "归位", Color3.fromRGB(50, 54, 60))
local hideBtn = sizeBtn(300, 84, "隐藏", Color3.fromRGB(50, 54, 60))

-- 当前选中的按钮对象（没选中返回 nil）
local function selectedItem()
    if selectedIdx and customBtns[selectedIdx] then return customBtns[selectedIdx] end
    return nil
end

-- 刷新标签函数定义在 ⑥ 区 transLabel 之后（此处仅前置声明，见顶部）

local function applySize()
    renderFloats()
    saveCustom()
end

minusBtn.MouseButton1Click:Connect(function()
    local it = selectedItem()
    if not it then setStatus("先在 ⑦ 点「选择/编辑按钮」，再点屏幕按钮选中它", false) return end
    it.size = math.max(34, (it.size or BTN_SIZE) - 8)
    refreshSelLabels()
    applySize()
end)
plusBtn.MouseButton1Click:Connect(function()
    local it = selectedItem()
    if not it then setStatus("先在 ⑦ 点「选择/编辑按钮」，再点屏幕按钮选中它", false) return end
    it.size = math.min(110, (it.size or BTN_SIZE) + 8)
    refreshSelLabels()
    applySize()
end)
resetBtn.MouseButton1Click:Connect(function()
    floatX, floatY, floatOffX, floatOffY = 0.94, 0.38, 0, 0
    floatHolder.Position = UDim2.new(floatX, floatOffX, floatY, floatOffY)
    saveCustom()
    setStatus("悬浮按钮组已归位（屏幕右侧）", true)
end)
hideBtn.MouseButton1Click:Connect(function()
    floatHolder.Visible = not floatHolder.Visible
    hideBtn.Text = floatHolder.Visible and "隐藏" or "显示"
    setStatus(floatHolder.Visible and "悬浮按钮已显示" or "悬浮按钮已隐藏", true)
end)

-- ---------- ⑥ 选中按钮的透明度（默认 75%） ----------
mkLabel(614, "⑥ 选中按钮的透明度（默认 75%）")

local transLabel = Instance.new("TextLabel")
transLabel.Size = UDim2.fromOffset(64, 36)
transLabel.Position = UDim2.new(0, 82, 0, 636)
transLabel.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
transLabel.TextColor3 = Color3.fromRGB(120, 200, 120)
transLabel.TextSize = 15
transLabel.Font = Enum.Font.GothamBold
transLabel.Text = TRANS .. "%"
transLabel.Parent = panel

local transMinus = sizeBtn(16, 64, "-", Color3.fromRGB(50, 54, 60), 636)
local transPlus = sizeBtn(150, 64, "+", Color3.fromRGB(50, 54, 60), 636)
local transReset = sizeBtn(220, 74, "重置", Color3.fromRGB(50, 54, 60), 636)

-- 刷新标签：显示选中按钮的大小/透明度；没选中则显示全局默认
-- 必须在 transLabel / sizeLabel 都定义之后定义，闭包才能捕获到它们
refreshSelLabels = function()
    local it = selectedItem()
    sizeLabel.Text = tostring(it and (it.size or BTN_SIZE) or BTN_SIZE)
    transLabel.Text = (it and (it.trans or TRANS) or TRANS) .. "%"
end
refreshSelLabels()

local function applyTrans()
    renderFloats()
    saveCustom()
end
transMinus.MouseButton1Click:Connect(function()
    local it = selectedItem()
    if not it then setStatus("先在 ⑦ 点「选择/编辑按钮」，再点屏幕按钮选中它", false) return end
    it.trans = math.max(0, (it.trans or TRANS) - 5)
    refreshSelLabels()
    applyTrans()
end)
transPlus.MouseButton1Click:Connect(function()
    local it = selectedItem()
    if not it then setStatus("先在 ⑦ 点「选择/编辑按钮」，再点屏幕按钮选中它", false) return end
    it.trans = math.min(100, (it.trans or TRANS) + 5)
    refreshSelLabels()
    applyTrans()
end)
transReset.MouseButton1Click:Connect(function()
    local it = selectedItem()
    if not it then setStatus("先在 ⑦ 点「选择/编辑按钮」，再点屏幕按钮选中它", false) return end
    it.trans = 75
    refreshSelLabels()
    applyTrans()
    setStatus("按钮透明度已重置为 75%", true)
end)

-- ---------- ⑦ 选择/编辑按钮 ----------
mkLabel(690, "⑦ 选择/编辑按钮（选中后可单独改位置/大小/透明度）")

local movePosBtn = Instance.new("TextButton")
movePosBtn.Size = UDim2.new(0, 240, 0, 40)
movePosBtn.Position = UDim2.new(0, 16, 0, 712)
movePosBtn.Text = "选择/编辑按钮（点屏幕按钮选中）"
movePosBtn.TextColor3 = Color3.new(1, 1, 1)
movePosBtn.TextSize = 13
movePosBtn.Font = Enum.Font.GothamBold
movePosBtn.BackgroundColor3 = Color3.fromRGB(50, 54, 60)
movePosBtn.BorderSizePixel = 0
movePosBtn.Parent = panel

movePosBtn.MouseButton1Click:Connect(function()
    editMode = not editMode
    movePosBtn.Text = editMode and "完成编辑" or "选择/编辑按钮（点屏幕按钮选中）"
    movePosBtn.BackgroundColor3 = editMode and Color3.fromRGB(46, 140, 80) or Color3.fromRGB(50, 54, 60)
    if editMode then
        if deleteMode then
            deleteMode = false
            delModeBtn.Text = "删除按钮"
            delModeBtn.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
            delModeBtn.TextColor3 = Color3.fromRGB(235, 160, 120)
        end
        setStatus("编辑模式：点屏幕上的按钮选中它（绿框），再拖它改位置 / 用 ⑤⑥ 改大小透明度", true)
    else
        setStatus("已退出编辑模式", true)
    end
    renderFloats()
end)

addBtn.MouseButton1Click:Connect(function()
    if not selKey then
        setStatus("先在 ③ 里选一个按键，再点「添加按钮」", false)
        return
    end
    local name = nameInput.Text ~= "" and nameInput.Text or selKey
    table.insert(customBtns, { name = name, key = selKey, size = BTN_SIZE, trans = TRANS, ox = 0, oy = 0 })
    saveCustom()
    renderFloats()
    setStatus("已添加悬浮按钮「" .. name .. "」[" .. selKey .. "]", true)
    nameInput.Text = ""
end)

delModeBtn.MouseButton1Click:Connect(function()
    deleteMode = not deleteMode
    if deleteMode and editMode then
        editMode = false
        selectedIdx = nil
        movePosBtn.Text = "选择/编辑按钮（点屏幕按钮选中）"
        movePosBtn.BackgroundColor3 = Color3.fromRGB(50, 54, 60)
    end
    delModeBtn.Text = deleteMode and "完成删除" or "删除按钮"
    delModeBtn.BackgroundColor3 = deleteMode and Color3.fromRGB(150, 60, 60) or Color3.fromRGB(16, 18, 20)
    delModeBtn.TextColor3 = deleteMode and Color3.new(1, 1, 1) or Color3.fromRGB(235, 160, 120)
    renderFloats()
    if deleteMode then
        setStatus("删除模式：点屏幕上红色的悬浮按钮就删掉它", false)
    end
end)

local function scan()
    local binds = collectBinds()
    local ctrls = collectControllers()
    bindRows, ctrlRows = {}, {}
    fillList(bindList, binds, function(item)
        -- v11：中文名 + 中文绑定槽，一眼看出绑的是哪个
        return cnName(item.block.Name) .. " [" .. cnName(item.value.Name) .. "]"
    end, function(i) selBind = binds[i] end, bindRows)
    fillList(ctrlList, ctrls, function(m)
        return cnName(m.Name)
    end, function(i) selCtrl = ctrls[i] end, ctrlRows)
    selBind, selCtrl = nil, nil
    if #binds == 0 then
        setStatus("没找到带绑定槽的方块——先放置方块（轮子/活塞/伺服等）再点重新扫描", false)
    elseif #ctrls == 0 then
        setStatus("找到 " .. #binds .. " 个绑定槽，但没找到控制器（座位/开关/按钮），先放座位", false)
    else
        setStatus("找到 " .. #binds .. " 个绑定槽、" .. #ctrls .. " 个控制器，选好后点绑定", true)
    end
end

local function keyNumber(name)
    local ok, num = pcall(function()
        local kc = Enum.KeyCode[name]
        if not kc then return nil end
        if kc.Value ~= nil then return kc.Value end
        return kc.Number
    end)
    if ok and num then return num end
    local FALLBACK = { Q = 81, W = 87, E = 69, R = 82, T = 84, F = 70, G = 71,
        Z = 90, X = 88, C = 67, V = 86, B = 66,
        One = 49, Two = 50, Three = 51, Four = 52, Five = 53,
        Six = 54, Seven = 55, Eight = 56, Nine = 57, Zero = 48 }
    return FALLBACK[name]
end

local function doBind(unbind)
    if not selBind then setStatus("请先在 ① 里选一个方块", false) return end
    if not selCtrl then setStatus("请先在 ② 里选一个控制器（座位等）", false) return end
    if not unbind and not selKey then setStatus("请先在 ③ 里选一个按键", false) return end

    local num = unbind and -1 or keyNumber(selKey)
    if not unbind and not num then
        setStatus("按键 " .. tostring(selKey) .. " 取不到键码", false)
        return
    end

    -- ① 不装备扳手（实测装备了反而绑不了）——只从背包/角色里的 BindTool 精确取 RF
    local tool = getBindTool()
    cachedTool = tool

    -- ② 只认这把扳手里的 RF / UnbindRF（精确匹配，不再拿别的工具的 RF）
    local bindRF, unbindRF = getPreciseRFs()
    local rf = unbind and unbindRF or bindRF
    if not rf then
        -- 精确 RF 没拿到，才退回缓存/扫描的（并提示）
        rf = ensureRF()
        if rf then
            setStatus("用的是扫描到的 RF，可能不是扳手的——若绑定无效请点重新扫描", false)
        else
            setStatus("扳手里没找到 RF（UnbindRF/RF），先点一次重新扫描", false)
            return
        end
    end
    cachedRF = rf

    -- ③ 调 RF：游戏原生签名 ({bindVal}, 控制器, 键码, 是否解绑)，解绑键码传 -1
    local okDone, callErr = pcall(function()
        rf:InvokeServer({ selBind.value }, selCtrl, num, unbind)
    end)
    if not okDone and unbind and unbindRF then
        -- 兜底：换解绑专用 RF 再试
        okDone, callErr = pcall(function()
            unbindRF:InvokeServer({ selBind.value }, selCtrl, -1, true)
        end)
    end
    if not okDone then
        setStatus("RF 调用报错：" .. tostring(callErr), false)
        return
    end

    if okDone then
        selBind.value.Value = num
        if unbind then
            setStatus("已解绑：" .. cnName(selBind.block.Name) .. " [" .. cnName(selBind.value.Name) .. "]", true)
        else
            setStatus("已绑定：" .. cnName(selBind.block.Name) .. " [" .. cnName(selBind.value.Name) .. "] → "
                .. keyLabel(selKey) .. " 键（控制器：" .. cnName(selCtrl.Name) .. "）", true)
        end
    else
        setStatus("绑定请求发送失败", false)
    end
end

bindBtn.MouseButton1Click:Connect(function() doBind(false) end)
unbindBtn.MouseButton1Click:Connect(function() doBind(true) end)
scanBtn.MouseButton1Click:Connect(function() cachedRF, cachedTool = nil, nil; scan() end)

-- ---------- 最小化 / 恢复 ----------
-- 收起时显示一个常驻小圆钮「BB」，点它重新打开面板
local restoreBtn = Instance.new("TextButton")
restoreBtn.Name = "BoatBindRestore"
restoreBtn.Size = UDim2.fromOffset(50, 50)
restoreBtn.Position = UDim2.new(0, 12, 0, 12)
restoreBtn.Text = "BB"
restoreBtn.TextColor3 = Color3.fromRGB(20, 20, 20)
restoreBtn.TextSize = 17
restoreBtn.Font = Enum.Font.GothamBold
restoreBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
restoreBtn.BackgroundTransparency = 0.1
restoreBtn.BorderSizePixel = 0
restoreBtn.Visible = false
restoreBtn.ZIndex = 10
restoreBtn.Parent = sg
do
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(1, 0)
    rc.Parent = restoreBtn
    local rs = Instance.new("UIStroke")
    rs.Color = Color3.fromRGB(46, 140, 80)
    rs.Thickness = 2
    rs.Parent = restoreBtn
end

local function setMinimized(min)
    panel.Visible = not min
    restoreBtn.Visible = min
    if min and editMode then
        editMode = false
        selectedIdx = nil
        movePosBtn.Text = "选择/编辑按钮（点屏幕按钮选中）"
        movePosBtn.BackgroundColor3 = Color3.fromRGB(50, 54, 60)
    end
end
minBtn.MouseButton1Click:Connect(function() setMinimized(true) end)
restoreBtn.MouseButton1Click:Connect(function() setMinimized(false) end)

-- ---------- v10：把所有工具整理到 Roblox 自带工具栏（Backpack 根层） ----------
-- 原理：只有直接放在 Backpack 根层的工具才会出现在自带工具栏/背包第一页；
--       被收进子文件夹、或装在角色身上的工具，手机上就看不到。
-- 做法：把背包各层 + 角色身上的所有 Tool 统一搬到 Backpack 根层。
local function organizeTools()
    local bp = LP:FindFirstChild("Backpack") or LP.Backpack
    if not bp then
        setStatus("没找到 Backpack，无法整理工具栏", false)
        return 0
    end
    local tools, seen = {}, {}
    local function addTool(t)
        local ok, isTool = pcall(function() return t:IsA("Tool") end)
        if ok and isTool and not seen[t] then
            seen[t] = true
            tools[#tools + 1] = t
        end
    end
    -- 背包里所有层（含子文件夹）
    local function deep(root, depth)
        if not root or depth > 5 then return end
        for _, c in ipairs(kidsOf(root)) do
            addTool(c)
            local ok, cont = pcall(function()
                return c:IsA("Folder") or c:IsA("Configuration") or c:IsA("Model")
            end)
            if ok and cont then deep(c, depth + 1) end
        end
    end
    deep(bp, 0)
    -- 角色身上装备着的（也一起放回背包根层，让它们显示在工具栏）
    local char = LP.Character
    if char then for _, c in ipairs(kidsOf(char)) do addTool(c) end end

    -- 统一搬到 Backpack 根层
    local moved = 0
    for _, t in ipairs(tools) do
        pcall(function()
            if t.Parent ~= bp then
                t.Parent = bp
                moved = moved + 1
            end
        end)
    end
    return #tools
end

local function stop()
    if stopped then return end
    stopped = true
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    pcall(function() sg:Destroy() end)
    if _G.BoatBindStop == stop then _G.BoatBindStop = nil end
end
_G.BoatBindStop = stop
closeBtn.MouseButton1Click:Connect(stop)
connections[#connections + 1] = RunService.RenderStepped:Connect(function()
    pcall(updateScale)
end)

-- 启动
task.spawn(function()
    -- v10：打开脚本自动把背包里所有工具整理到 Roblox 自带工具栏
    local toolCount = organizeTools()
    if toolCount > 0 then
        setStatus("已整理 " .. toolCount .. " 个工具到自带工具栏", true)
    end
    task.wait(0.15)
    local tool = getBindTool()
    local bindRF = getPreciseRFs()
    if tool and bindRF then
        setStatus("已找到扳手 + 绑定 RF，选好方块/座位/按键后点绑定", true)
    elseif tool then
        setStatus("找到扳手但没找到 RF，先点一次重新扫描", false)
    else
        setStatus("没找到 BindTool 扳手（放背包里就行，不用拿手上）——点一次重新扫描", false)
    end
    task.wait(0.3)
    scan()
    renderFloats()
end)
