--[[
  死亡轨道 · 自动刷债券【纯净中文版】
  无 Key · 无外链 · 无外部 UI 库 · 网络卡也能秒开
  核心方法：直接调用游戏自身的存储接口，把地图上的债券(bond)全部存进背包
  作者整理：baby脚本
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer

-- 防重复加载
if getgenv().BabyDR_AutoBond_Running then
    pcall(function()
        game.StarterGui:SetCore("SendNotification", {
            Title = "自动刷债券", Text = "脚本已在运行中", Duration = 3
        })
    end)
    return
end
getgenv().BabyDR_AutoBond_Running = true

local running = true
local totalBonds = 0
local methodName = "准备中"

local function notify(title, text, dur)
    pcall(function()
        game.StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = dur or 3})
    end)
end

if game.GameId ~= 7018190066 then
    notify("自动刷债券", "提示：请进入 Dead Rails(死亡轨道) 后再用", 4)
end

-- ===================== 中文界面 =====================
local sg = Instance.new("ScreenGui")
sg.Name = "BabyDR_AutoBond_UI"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = LP:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 288, 0, 196)
panel.Position = UDim2.new(0, 24, 0.35, 0)
panel.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Parent = sg
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim2.new(0, 12, 0, 12)
corner.Parent = panel
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(125, 95, 255)
stroke.Thickness = 2
stroke.Parent = panel

-- 标题栏(可拖动)
local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 42)
bar.BackgroundColor3 = Color3.fromRGB(40, 34, 72)
bar.BorderSizePixel = 0
bar.Parent = panel
local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim2.new(0, 12, 0, 12)
barCorner.Parent = bar
local barFix = Instance.new("Frame")
barFix.Size = UDim2.new(1, 0, 0, 14)
barFix.Position = UDim2.new(0, 0, 1, -14)
barFix.BackgroundColor3 = Color3.fromRGB(40, 34, 72)
barFix.BorderSizePixel = 0
barFix.Parent = bar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -34, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.Text = "死亡轨道 · 自动刷债券"
title.TextColor3 = Color3.fromRGB(235, 230, 255)
title.TextSize = 16
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = bar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 28, 0, 28)
minBtn.Position = UDim2.new(1, -32, 0, 7)
minBtn.BackgroundColor3 = Color3.fromRGB(90, 70, 160)
minBtn.Text = "-"
minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minBtn.TextSize = 20
minBtn.Font = Enum.Font.GothamBold
minBtn.Parent = bar
local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim2.new(0, 8, 0, 8)
minCorner.Parent = minBtn

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -24, 0, 26)
status.Position = UDim2.new(0, 12, 0, 54)
status.BackgroundTransparency = 1
status.Text = "状态：运行中"
status.TextColor3 = Color3.fromRGB(120, 255, 160)
status.TextSize = 14
status.Font = Enum.Font.Gotham
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

local count = Instance.new("TextLabel")
count.Size = UDim2.new(1, -24, 0, 26)
count.Position = UDim2.new(0, 12, 0, 84)
count.BackgroundTransparency = 1
count.Text = "已存债券：0"
count.TextColor3 = Color3.fromRGB(255, 220, 120)
count.TextSize = 14
count.Font = Enum.Font.Gotham
count.TextXAlignment = Enum.TextXAlignment.Left
count.Parent = panel

local mLabel = Instance.new("TextLabel")
mLabel.Size = UDim2.new(1, -24, 0, 22)
mLabel.Position = UDim2.new(0, 12, 0, 110)
mLabel.BackgroundTransparency = 1
mLabel.Text = "方式：" .. methodName
mLabel.TextColor3 = Color3.fromRGB(170, 175, 200)
mLabel.TextSize = 12
mLabel.Font = Enum.Font.Gotham
mLabel.TextXAlignment = Enum.TextXAlignment.Left
mLabel.Parent = panel

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(1, -24, 0, 34)
toggleBtn.Position = UDim2.new(0, 12, 0, 140)
toggleBtn.BackgroundColor3 = Color3.fromRGB(70, 130, 90)
toggleBtn.Text = "暂停刷债券"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.TextSize = 14
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.Parent = panel
local tCorner = Instance.new("UICorner")
tCorner.CornerRadius = UDim2.new(0, 8, 0, 8)
tCorner.Parent = toggleBtn

-- 拖动逻辑(标题栏)
local dragging, dragInput, dragStart, startPos
bar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
bar.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UIS.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- 最小化/还原
local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        panel.Size = UDim2.new(0, 288, 0, 42)
        minBtn.Text = "+"
    else
        panel.Size = UDim2.new(0, 288, 0, 196)
        minBtn.Text = "-"
    end
end)

toggleBtn.MouseButton1Click:Connect(function()
    running = not running
    if running then
        toggleBtn.Text = "暂停刷债券"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(70, 130, 90)
        status.Text = "状态：运行中"
        status.TextColor3 = Color3.fromRGB(120, 255, 160)
    else
        toggleBtn.Text = "继续刷债券"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(150, 90, 70)
        status.Text = "状态：已暂停"
        status.TextColor3 = Color3.fromRGB(255, 170, 120)
    end
end)

-- ===================== 核心：刷债券 =====================
-- 方法A：游戏 ECS 存储接口(最高效，一次存全图)
local function ecsMethod()
    local ok, err = pcall(function()
        local world = require(RS.Shared.Universe.ECS.world)
        local comps = require(RS.Shared.Universe.ECS.components)
        local replicator = require(RS.Client.Universe.Replication.clientReplicator)
        local Remotes = require(RS.Shared.Universe.Remotes)
        local Event = RS.Shared.Universe.Network.RemoteEvent.Actionable
        local char = world:get_resource(comps.ClientStateResource).localCharacter
        if not char then return false end
        if not world:has(char, comps.Sack) then
            world:add(char, comps.Sack)
            world:set(char, comps.Sack, {contents = {}, maxContents = 10})
        end
        local found = 0
        for id = 1, 100000 do
            if world:has(id, comps.Storable) and world:get(id, comps.ObjectId) == "bond" then
                local sr = replicator:get_server_entity(id)
                if sr and sr ~= id then
                    Remotes.Store:FireServer(sr)
                    Remotes.Store:FireServer()
                    Event:FireServer(sr)
                    found = found + 1
                end
            end
        end
        return found
    end)
    if ok and type(err) == "number" and err > 0 then
        methodName = "存储接口(高效)"
        return err
    end
    return nil
end

-- 方法B：兜底，触发债券的 ProximityPrompt
local function promptMethod()
    local n = 0
    pcall(function()
        local char = LP.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Parent and string.lower(obj.Parent.Name):find("bond") then
                local dist = (hrp.Position - obj.Parent.Position).Magnitude
                if dist < 60 then
                    fireproximityprompt(obj)
                    n = n + 1
                end
            end
        end
    end)
    if n > 0 then methodName = "拾取提示(兜底)" end
    return n
end

task.spawn(function()
    task.wait(0.5)
    notify("自动刷债券", "已启动，正在自动存入债券", 3)
    while true do
        if running then
            local got = ecsMethod()
            if not got then
                local n = promptMethod()
                if n > 0 then totalBonds = totalBonds + n end
            else
                totalBonds = totalBonds + got
            end
            pcall(function()
                count.Text = "已存债券：" .. totalBonds
                mLabel.Text = "方式：" .. methodName
            end)
        end
        task.wait(1)
    end
end)
