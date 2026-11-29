-- ============================================
-- 造船寻宝 · 手机版自定义按键绑定   BoatBind v1
-- PC 端的绑定工具（点方块→点座位→按键盘）手机没有
-- 本脚本召唤出功能一样的绑定面板：点按钮选键，不用键盘
-- 原理与 PC 端完全相同：调用游戏 BindTool 的 RF 完成绑定
-- 关闭：右上角 ×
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

local connections = {}
local stopped = false

local HttpService = game:GetService("HttpService")

-- ---------- 自定义快捷按钮（持久化） ----------
local FS_OK = (type(writefile) == "function" and type(readfile) == "function")
local SAVE_FILE = "BoatBindButtons.json"
local customBtns = {}

local function loadCustom()
    if not FS_OK then return end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(SAVE_FILE))
    end)
    if ok and type(data) == "table" then customBtns = data end
end

local function saveCustom()
    if not FS_OK then return end
    pcall(function()
        writefile(SAVE_FILE, HttpService:JSONEncode(customBtns))
    end)
end

-- ---------- 模拟按键 ----------
local VIM = nil
do
    local ok, s = pcall(game.GetService, game, "VirtualInputManager")
    if ok and s then VIM = s end
end

local function pressKey(keyName)
    local kc
    pcall(function() kc = Enum.KeyCode[keyName] end)
    if not kc then return false end
    if VIM then
        local ok = pcall(function()
            VIM:SendKeyEvent(true, kc, false, game)
        end)
        if ok then
            task.delay(0.12, function()
                pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
            end)
            return true
        end
    end
    if type(keypress) == "function" and type(keyrelease) == "function" then
        pcall(keypress, kc)
        task.delay(0.12, function() pcall(keyrelease, kc) end)
        return true
    end
    return false
end

-- ---------- 绑定工具 / RF ----------
local function getTool()
    local bp = LP:FindFirstChild("Backpack")
    local char = LP.Character
    return (bp and bp:FindFirstChild("BindTool")) or (char and char:FindFirstChild("BindTool"))
end

local function deepFindTool(root)
    local stack = { root }
    while #stack > 0 do
        local cur = table.remove(stack)
        local ok, kids = pcall(function() return cur:GetChildren() end)
        if ok then
            for _, d in ipairs(kids) do
                if d:IsA("Tool") and d.Name:lower():find("bind") then return d end
                if d:IsA("Folder") or d:IsA("Configuration") then table.insert(stack, d) end
            end
        end
    end
    return nil
end

local function ensureTool()
    local t = getTool()
    if t then return t, "绑定工具已就绪（背包里找到了）" end
    local src = deepFindTool(ReplicatedStorage)
    if src then
        local ok = pcall(function()
            local bp = LP:FindFirstChild("Backpack") or LP:WaitForChild("Backpack", 5)
            local clone = src:Clone()
            clone.Parent = bp
        end)
        if ok then return getTool(), "已从游戏文件召唤绑定工具" end
    end
    return nil, "警告：没找到绑定工具，绑定可能无效（先试试扫描）"
end

local function getRF(tool)
    return tool and (tool:FindFirstChild("RF") or tool:FindFirstChild("RF2"))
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

-- ---------- UI ----------
local sg = Instance.new("ScreenGui")
sg.Name = "BoatBindUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 2000000
do
    local ok = pcall(function() sg.Parent = game:GetService("CoreGui") end)
    if not ok then sg.Parent = LP:WaitForChild("PlayerGui") end
end

local PW, PH = 400, 676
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

-- ---------- 拖动（按住标题栏拖动，手机/电脑都行） ----------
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

local bindLabel = mkLabel(92, "① 选要绑定的方块（带绑定槽的）")
local bindList = mkList(114, 110)
local ctrlLabel = mkLabel(230, "② 选控制器（座位 / 开关 / 按钮）")
local ctrlList = mkList(252, 110)
local keyLabel = mkLabel(368, "③ 选按键（点击选择）")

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

local footY = 612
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

-- 按键按钮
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

-- ---------- ④ 自定义快捷按钮 ----------
local quickLabel = mkLabel(478, "④ 自定义快捷按钮（选好按键后点「添加按钮」）")

local quickRow = Instance.new("ScrollingFrame")
quickRow.Size = UDim2.new(1, -32, 0, 56)
quickRow.Position = UDim2.new(0, 16, 0, 500)
quickRow.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
quickRow.BorderSizePixel = 0
quickRow.ScrollBarThickness = 4
quickRow.CanvasSize = UDim2.new(0, 0, 0, 0)
quickRow.Parent = panel
do
    local l = Instance.new("UIListLayout")
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 4)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = quickRow
end

local nameInput = Instance.new("TextBox")
nameInput.Size = UDim2.new(0.42, -12, 0, 36)
nameInput.Position = UDim2.new(0, 16, 0, 564)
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
addBtn.Position = UDim2.new(0.42, 0, 0, 564)
addBtn.Text = "添加按钮"
addBtn.TextColor3 = Color3.new(1, 1, 1)
addBtn.TextSize = 14
addBtn.Font = Enum.Font.GothamBold
addBtn.BackgroundColor3 = Color3.fromRGB(46, 140, 80)
addBtn.BorderSizePixel = 0
addBtn.Parent = panel

local delModeBtn = Instance.new("TextButton")
delModeBtn.Size = UDim2.new(0.29, -12, 0, 36)
delModeBtn.Position = UDim2.new(0.71, 0, 0, 564)
delModeBtn.Text = "删除按钮"
delModeBtn.TextColor3 = Color3.fromRGB(235, 160, 120)
delModeBtn.TextSize = 14
delModeBtn.Font = Enum.Font.GothamBold
delModeBtn.BackgroundColor3 = Color3.fromRGB(16, 18, 20)
delModeBtn.BorderSizePixel = 0
delModeBtn.Parent = panel

local deleteMode = false
loadCustom()

local function renderQuick()
    for _, c in ipairs(quickRow:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    for i, item in ipairs(customBtns) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(84, 48)
        b.Text = tostring(item.name) .. "\n[" .. tostring(item.key) .. "]"
        b.TextColor3 = Color3.fromRGB(235, 235, 235)
        b.TextSize = 13
        b.Font = Enum.Font.GothamBold
        b.BackgroundColor3 = deleteMode and Color3.fromRGB(150, 60, 60) or Color3.fromRGB(34, 38, 43)
        b.BorderSizePixel = 0
        b.LayoutOrder = i
        b.Parent = quickRow
        local idx = i
        b.MouseButton1Click:Connect(function()
            if deleteMode then
                table.remove(customBtns, idx)
                saveCustom()
                renderQuick()
                setStatus("已删除按钮：" .. tostring(item.name), true)
            else
                local okk = pressKey(item.key)
                if okk then
                    setStatus("已按键 [" .. tostring(item.key) .. "]（按钮：" .. tostring(item.name) .. "）", true)
                else
                    setStatus("模拟按键失败：执行器不支持 VirtualInputManager", false)
                end
            end
        end)
    end
    quickRow.CanvasSize = UDim2.new(0, math.max(#customBtns * 88, 0), 0, 0)
end

addBtn.MouseButton1Click:Connect(function()
    if not selKey then
        setStatus("先在 ③ 里选一个按键，再点「添加按钮」", false)
        return
    end
    local name = nameInput.Text ~= "" and nameInput.Text or selKey
    table.insert(customBtns, { name = name, key = selKey })
    saveCustom()
    renderQuick()
    setStatus("已添加按钮「" .. name .. "」[" .. selKey .. "]，点它就等于按这个键", true)
    nameInput.Text = ""
end)

delModeBtn.MouseButton1Click:Connect(function()
    deleteMode = not deleteMode
    delModeBtn.Text = deleteMode and "完成删除" or "删除按钮"
    delModeBtn.BackgroundColor3 = deleteMode and Color3.fromRGB(150, 60, 60) or Color3.fromRGB(16, 18, 20)
    delModeBtn.TextColor3 = deleteMode and Color3.new(1, 1, 1) or Color3.fromRGB(235, 160, 120)
    renderQuick()
    if deleteMode then
        setStatus("删除模式：点红色的按钮就删掉它，删完点「完成删除」", false)
    end
end)

local function scan()
    local binds = collectBinds()
    local ctrls = collectControllers()
    bindRows, ctrlRows = {}, {}
    fillList(bindList, binds, function(item)
        return item.block.Name .. "  [" .. item.value.Name .. "]"
    end, function(i) selBind = binds[i] end, bindRows)
    fillList(ctrlList, ctrls, function(m)
        return m.Name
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
        -- Roblox 枚举项的数字值是 .Value（老执行器兼容 .Number）
        if kc.Value ~= nil then return kc.Value end
        return kc.Number
    end)
    if ok and num then return num end
    -- 兜底：内置键码表（与 PC 端 KeyCode 一致）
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
    local tool = ensureTool()
    local rf = getRF(tool)
    if not rf then
        setStatus("绑定工具的 RF 不存在，无法绑定（服务器可能没发工具）", false)
        return
    end
    local num = unbind and -1 or keyNumber(selKey)
    if not unbind and not num then
        setStatus("按键 " .. tostring(selKey) .. " 取不到键码", false)
        return
    end
    local ok = pcall(function()
        rf:InvokeServer({ selBind.value }, selCtrl, num, unbind)
    end)
    if ok then
        selBind.value.Value = num
        if unbind then
            setStatus("已解绑：" .. selBind.block.Name .. " [" .. selBind.value.Name .. "]", true)
        else
            setStatus("已绑定：" .. selBind.block.Name .. " [" .. selBind.value.Name .. "] → " .. selKey .. " 键（控制器：" .. selCtrl.Name .. "）", true)
        end
    else
        setStatus("绑定请求发送失败，请重试", false)
    end
end

bindBtn.MouseButton1Click:Connect(function() doBind(false) end)
unbindBtn.MouseButton1Click:Connect(function() doBind(true) end)
scanBtn.MouseButton1Click:Connect(scan)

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

-- 启动：召唤工具 + 首次扫描
task.spawn(function()
    local tool, msg = ensureTool()
    if tool and not getRF(tool) then
        msg = msg .. "（工具里没有 RF）"
    end
    setStatus(tostring(msg), tool ~= nil)
    task.wait(0.3)
    scan()
    renderQuick()
end)
