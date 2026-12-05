--[[
  死亡轨道 · 全功能面板【纯净中文版】
  无 Key · 无外链 · 无外部 UI 库 · 网络卡也能秒开
  功能：自动刷债券 / 飞行 / 穿墙 / 全图亮 / 无限跳 / 债券ESP / 传送特斯拉 / 自动扳手
  作者整理：baby脚本
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunS = game:GetService("RunService")
local LP = Players.LocalPlayer

if getgenv().BabyDR_Full_Running then
    pcall(function() game.StarterGui:SetCore("SendNotification", {Title="死亡轨道全功能",Text="面板已在运行中",Duration=3}) end)
    return
end
getgenv().BabyDR_Full_Running = true

local cfg = {
    autoBond = false, fly = false, noclip = false,
    fullBright = false, infJump = false, esp = false
}
local flySpeed = 1.5
local totalBonds = 0

local function notify(t, x, d)
    pcall(function() game.StarterGui:SetCore("SendNotification", {Title=t, Text=x, Duration=d or 3}) end)
end

-- ===================== 界面 =====================
local sg = Instance.new("ScreenGui")
sg.Name = "BabyDR_Full_UI"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = LP:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 300, 0, 430)
panel.Position = UDim2.new(0, 24, 0.2, 0)
panel.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
panel.BackgroundTransparency = 0.1
panel.BorderSizePixel = 0
panel.Parent = sg
local c1 = Instance.new("UICorner"); c1.CornerRadius = UDim2.new(0,12,0,12); c1.Parent = panel
local s1 = Instance.new("UIStroke"); s1.Color = Color3.fromRGB(80, 200, 255); s1.Thickness = 2; s1.Parent = panel

local bar = Instance.new("Frame"); bar.Size=UDim2.new(1,0,0,42); bar.BackgroundColor3=Color3.fromRGB(24,58,80); bar.BorderSizePixel=0; bar.Parent=panel
local bc=Instance.new("UICorner"); bc.CornerRadius=UDim2.new(0,12,0,12); bc.Parent=bar
local bf=Instance.new("Frame"); bf.Size=UDim2.new(1,0,0,14); bf.Position=UDim2.new(0,0,1,-14); bf.BackgroundColor3=Color3.fromRGB(24,58,80); bf.BorderSizePixel=0; bf.Parent=bar
local title=Instance.new("TextLabel"); title.Size=UDim2.new(1,-70,1,0); title.Position=UDim2.new(0,12,0,0); title.BackgroundTransparency=1
title.Text="死亡轨道 · 全功能"; title.TextColor3=Color3.fromRGB(230,248,255); title.TextSize=16; title.Font=Enum.Font.GothamBold; title.TextXAlignment=Enum.TextXAlignment.Left; title.Parent=bar
local minBtn=Instance.new("TextButton"); minBtn.Size=UDim2.new(0,28,0,28); minBtn.Position=UDim2.new(1,-32,0,7); minBtn.BackgroundColor3=Color3.fromRGB(40,110,150); minBtn.Text="-"; minBtn.TextColor3=Color3.fromRGB(255,255,255); minBtn.TextSize=20; minBtn.Font=Enum.Font.GothamBold; minBtn.Parent=bar
local mc=Instance.new("UICorner"); mc.CornerRadius=UDim2.new(0,8,0,8); mc.Parent=minBtn

local hint=Instance.new("TextLabel"); hint.Size=UDim2.new(1,-24,0,22); hint.Position=UDim2.new(0,12,0,50); hint.BackgroundTransparency=1
hint.Text="飞行: 空格升 / Ctrl降 · 点按钮开关"; hint.TextColor3=Color3.fromRGB(160,170,190); hint.TextSize=11; hint.Font=Enum.Font.Gotham; hint.TextXAlignment=Enum.TextXAlignment.Left; hint.Parent=panel

local function makeToggle(label, y, key)
    local b=Instance.new("TextButton"); b.Size=UDim2.new(1,-24,0,34); b.Position=UDim2.new(0,12,0,y)
    b.BackgroundColor3=Color3.fromRGB(60,64,78); b.Text=label.."：关"; b.TextColor3=Color3.fromRGB(255,255,255); b.TextSize=14; b.Font=Enum.Font.GothamBold; b.Parent=panel
    local cc=Instance.new("UICorner"); cc.CornerRadius=UDim2.new(0,8,0,8); cc.Parent=b
    b.MouseButton1Click:Connect(function()
        cfg[key]=not cfg[key]
        b.Text=label.."："..(cfg[key] and "开" or "关")
        b.BackgroundColor3=cfg[key] and Color3.fromRGB(50,150,90) or Color3.fromRGB(60,64,78)
        if key=="fly" and LP.Character then
            local h=LP.Character:FindFirstChild("Humanoid")
            if h then h.PlatformStand=cfg.fly end
        end
    end)
    return b
end

local bondBtn = makeToggle("自动刷债券", 82, "autoBond")
local flyBtn = makeToggle("飞行", 122, "fly")
makeToggle("穿墙 (Noclip)", 162, "noclip")
makeToggle("全图亮", 202, "fullBright")
makeToggle("无限跳", 242, "infJump")
makeToggle("债券 ESP", 282, "esp")

local countLbl=Instance.new("TextLabel"); countLbl.Size=UDim2.new(1,-24,0,24); countLbl.Position=UDim2.new(0,12,0,322); countLbl.BackgroundTransparency=1
countLbl.Text="已存债券：0"; countLbl.TextColor3=Color3.fromRGB(255,220,120); countLbl.TextSize=13; countLbl.Font=Enum.Font.Gotham; countLbl.TextXAlignment=Enum.TextXAlignment.Left; countLbl.Parent=panel

local tpBtn=Instance.new("TextButton"); tpBtn.Size=UDim2.new(1,-24,0,34); tpBtn.Position=UDim2.new(0,12,0,352); tpBtn.BackgroundColor3=Color3.fromRGB(120,80,170); tpBtn.Text="传送到特斯拉"; tpBtn.TextColor3=Color3.fromRGB(255,255,255); tpBtn.TextSize=14; tpBtn.Font=Enum.Font.GothamBold; tpBtn.Parent=panel
local tc=Instance.new("UICorner"); tc.CornerRadius=UDim2.new(0,8,0,8); tc.Parent=tpBtn

local closeBtn=Instance.new("TextButton"); closeBtn.Size=UDim2.new(1,-24,0,30); closeBtn.Position=UDim2.new(0,12,0,392); closeBtn.BackgroundColor3=Color3.fromRGB(150,60,60); closeBtn.Text="停止并关闭"; closeBtn.TextColor3=Color3.fromRGB(255,255,255); closeBtn.TextSize=13; closeBtn.Font=Enum.Font.GothamBold; closeBtn.Parent=panel
local xc=Instance.new("UICorner"); xc.CornerRadius=UDim2.new(0,8,0,8); xc.Parent=closeBtn

-- 拖动
local dragging, dragInput, dragStart, startPos
bar.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        dragging=true; dragStart=input.Position; startPos=panel.Position
        input.Changed:Connect(function() if input.UserInputState==Enum.UserInputState.End then dragging=false end end)
    end
end)
bar.InputChanged:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then dragInput=input end
end)
UIS.InputChanged:Connect(function(input)
    if input==dragInput and dragging then
        local d=input.Position-dragStart
        panel.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
    end
end)

local minimized=false
minBtn.MouseButton1Click:Connect(function()
    minimized=not minimized
    panel.Size=minimized and UDim2.new(0,300,0,42) or UDim2.new(0,300,0,430)
    minBtn.Text=minimized and "+" or "-"
end)

-- 传送特斯拉
tpBtn.MouseButton1Click:Connect(function()
    local done=false
    pcall(function()
        for _,o in ipairs(workspace:GetDescendants()) do
            if o:IsA("Model") and string.lower(o.Name):find("tesla") then
                LP.Character:PivotTo(o:GetModelCFrame()+Vector3.new(0,3,0)); done=true; break
            end
        end
    end)
    notify("传送", done and "已传送到特斯拉" or "附近没找到特斯拉", 2)
end)

closeBtn.MouseButton1Click:Connect(function()
    getgenv().BabyDR_Full_Running=nil
    sg:Destroy()
    notify("死亡轨道全功能", "已停止", 2)
end)

-- ===================== 功能逻辑 =====================
local char, hrp, hum
local function refresh()
    char=LP.Character
    if char then hrp=char:FindFirstChild("HumanoidRootPart"); hum=char:FindFirstChild("Humanoid") end
end

-- 飞行移动
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if cfg.fly and hrp then
        if input.KeyCode==Enum.KeyCode.Space then hrp.CFrame=hrp.CFrame+Vector3.new(0,flySpeed,0)
        elseif input.KeyCode==Enum.KeyCode.LeftControl then hrp.CFrame=hrp.CFrame+Vector3.new(0,-flySpeed,0) end
    end
    if cfg.infJump and input.KeyCode==Enum.KeyCode.Space and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

-- 每帧：穿墙
RunS.Stepped:Connect(function()
    refresh()
    if cfg.noclip and char then
        for _,p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide=false end end
    end
end)

-- 刷债券
local function ecsBond()
    local ok,res=pcall(function()
        local world=require(RS.Shared.Universe.ECS.world)
        local comps=require(RS.Shared.Universe.ECS.components)
        local rep=require(RS.Client.Universe.Replication.clientReplicator)
        local Remotes=require(RS.Shared.Universe.Remotes)
        local Event=RS.Shared.Universe.Network.RemoteEvent.Actionable
        local c=world:get_resource(comps.ClientStateResource).localCharacter
        if not c then return 0 end
        if not world:has(c,comps.Sack) then world:add(c,comps.Sack); world:set(c,comps.Sack,{contents={},maxContents=10}) end
        local n=0
        for id=1,100000 do
            if world:has(id,comps.Storable) and world:get(id,comps.ObjectId)=="bond" then
                local sr=rep:get_server_entity(id)
                if sr and sr~=id then Remotes.Store:FireServer(sr); Remotes.Store:FireServer(); Event:FireServer(sr); n=n+1 end
            end
        end
        return n
    end)
    return (ok and type(res)=="number") and res or nil
end

-- 全图亮
local oldAmbient
RunS.RenderStepped:Connect(function()
    if cfg.fullBright then
        pcall(function()
            local lg=game:GetService("Lighting")
            if oldAmbient==nil then oldAmbient=lg.Ambient end
            lg.Ambient=Color3.new(1,1,1); lg.Brightness=2
        end)
    elseif oldAmbient~=nil then
        pcall(function() local lg=game:GetService("Lighting"); lg.Ambient=oldAmbient; lg.Brightness=1 end)
        oldAmbient=nil
    end
end)

-- ESP + 刷债券循环
task.spawn(function()
    while true do
        task.wait(1)
        refresh()
        if cfg.autoBond then
            local n=ecsBond()
            if n and n>0 then totalBonds=totalBonds+n; pcall(function() countLbl.Text="已存债券："..totalBonds end) end
        end
        if cfg.esp then
            pcall(function()
                for _,o in ipairs(workspace:GetDescendants()) do
                    if o:IsA("BasePart") and string.lower(o.Name):find("bond") and not o:FindFirstChild("BondHL") then
                        local h=Instance.new("Highlight"); h.Name="BondHL"; h.FillColor=Color3.fromRGB(255,200,60); h.OutlineColor=Color3.fromRGB(255,255,0); h.Adornee=o; h.Parent=o
                    end
                end
            end)
        else
            pcall(function()
                for _,h in ipairs(workspace:GetDescendants()) do if h:IsA("Highlight") and h.Name=="BondHL" then h:Destroy() end end
            end)
        end
    end
end)

notify("死亡轨道全功能", "中文面板已加载，点按钮开关功能", 4)
