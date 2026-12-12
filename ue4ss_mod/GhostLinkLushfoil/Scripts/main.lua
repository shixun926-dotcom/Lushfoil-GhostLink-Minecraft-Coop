-- GhostLink Lushfoil UE4SS Mod v1.1.2 (UE 5.6)
-- Crash-safe UE5.6 implementation:
--  - Strict IsValid() checks on every UObject/UClass/UMaterial before native calls
--  - Delays actor spawning 2s after map load so level initialization finishes cleanly
--  - Minecraft Walk / Sprint / Crouch + Look-down Self Body + Remote 3D Minecraft Teammates

local UEHelpers = require("UEHelpers")

local progData = os.getenv("ProgramData") or "C:\\ProgramData"
local ipcDir = progData .. "\\GhostLinkLushfoil"
local localFile = ipcDir .. "\\local_state.txt"
local remoteFile = ipcDir .. "\\remote_state.txt"

local peers = {}
local selfBody = nil
local currentMap = ""
local mapReadyAt = 0.0
local lastTpSeq = 0
local tickTime = 0.0
local baseEyeHeight = nil
local currentEyeOffset = 0.0
local loggedFirstSpawn = false

local cubeMesh = nil
local basicMat = nil
local staticMeshActorClass = nil
local textRenderActorClass = nil

local function log(msg)
    print("[GhostLinkLushfoil] " .. tostring(msg) .. "\n")
end

local function isValidObj(obj)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    return ok and valid == true
end

local function ensureAssets()
    if not isValidObj(staticMeshActorClass) then
        staticMeshActorClass = StaticFindObject("/Script/Engine.StaticMeshActor")
    end
    if not isValidObj(textRenderActorClass) then
        textRenderActorClass = StaticFindObject("/Script/Engine.TextRenderActor")
    end
    if not isValidObj(cubeMesh) then
        cubeMesh = StaticFindObject("/Engine/BasicShapes/Cube.Cube")
    end
    if not isValidObj(basicMat) then
        basicMat = StaticFindObject("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial")
    end
end

local function deg2rad(d)
    return d * 0.017453292519943295
end

local function rotateXY(lx, ly, yawDeg)
    local r = deg2rad(yawDeg)
    local c = math.cos(r)
    local s = math.sin(r)
    return lx * c - ly * s, lx * s + ly * c
end

local function splitPipe(line)
    local t = {}
    for part in string.gmatch(line .. "|", "(.-)|") do
        table.insert(t, part)
    end
    return t
end

local function applyColor(smc, r, g, b)
    if not isValidObj(smc) then return end
    pcall(function()
        local mat = basicMat
        if not isValidObj(mat) then
            mat = smc:GetMaterial(0)
        end
        if not isValidObj(mat) then return end
        local dmi = smc:CreateDynamicMaterialInstance(0, mat, FName("None"))
        if isValidObj(dmi) then
            local col = { R = r / 255.0, G = g / 255.0, B = b / 255.0, A = 1.0 }
            pcall(function() dmi:SetVectorParameterValue(FName("Color"), col) end)
            pcall(function() dmi:SetVectorParameterValue(FName("BaseColor"), col) end)
        end
    end)
end

local function spawnCubePart(world, x, y, z, sx, sy, sz, r, g, b)
    if not isValidObj(world) or not isValidObj(staticMeshActorClass) then return nil end
    local ok, actor = pcall(function()
        return world:SpawnActor(staticMeshActorClass, { X = x, Y = y, Z = z }, { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 })
    end)
    if not ok or not isValidObj(actor) then return nil end

    pcall(function()
        actor:SetActorEnableCollision(false)
        local smc = actor.StaticMeshComponent
        if isValidObj(smc) then
            smc:SetMobility(2)
            smc:SetCollisionEnabled(0)
            if isValidObj(cubeMesh) then
                smc:SetStaticMesh(cubeMesh)
            end
            smc:SetWorldScale3D({ X = sx, Y = sy, Z = sz })
            applyColor(smc, r, g, b)
        end
    end)
    return actor
end

local function spawnNameplate(world, x, y, z, text)
    if not isValidObj(world) or not isValidObj(textRenderActorClass) then return nil end
    local ok, actor = pcall(function()
        return world:SpawnActor(textRenderActorClass, { X = x, Y = y, Z = z }, { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 })
    end)
    if not ok or not isValidObj(actor) then return nil end
    pcall(function()
        actor:SetActorEnableCollision(false)
        local tr = actor.TextRender
        if isValidObj(tr) then
            tr:SetMobility(2)
            tr:SetHorizontalAlignment(1)
            tr:SetWorldSize(18.0)
            tr:K2_SetText(FText(text))
        end
    end)
    return actor
end

local function destroyBody(p)
    if not p then return end
    for _, a in pairs(p.parts) do
        if isValidObj(a) then
            pcall(function() a:K2_DestroyActor() end)
        end
    end
    if isValidObj(p.nameplate) then
        pcall(function() p.nameplate:K2_DestroyActor() end)
    end
end

local function clearAllEntities()
    for _, p in pairs(peers) do
        destroyBody(p)
    end
    peers = {}
    if selfBody then
        destroyBody(selfBody)
        selfBody = nil
    end
    baseEyeHeight = nil
    currentEyeOffset = 0.0
end

local function buildMinecraftBody(world, d, isSelf)
    ensureAssets()
    if not isValidObj(staticMeshActorClass) or not isValidObj(cubeMesh) then
        return nil
    end

    local slim = (d.model == 1 or d.model == 3)
    local armW = slim and 0.18 or 0.24
    local p = {
        id = d.id or "SELF",
        name = d.name or "Self",
        model = d.model,
        skinHash = d.skinHash,
        walkPhase = 0.0,
        parts = {}
    }

    p.parts.head = spawnCubePart(world, d.x, d.y, d.z + 152, 0.46, 0.46, 0.46, d.rHead, d.gHead, d.bHead)
    p.parts.hair = spawnCubePart(world, d.x, d.y, d.z + 174, 0.49, 0.49, 0.13, d.rHair, d.gHair, d.bHair)
    if isSelf then
        -- 自身头部对第一人称相机隐藏，但开启隐藏阴影（bCastHiddenShadow），这样地上影子有完整的头且绝不挡视线！
        for _, hp in ipairs({ p.parts.head, p.parts.hair }) do
            if isValidObj(hp) then
                pcall(function()
                    local smc = hp.StaticMeshComponent
                    if isValidObj(smc) then
                        smc.bCastHiddenShadow = true
                        smc:SetVisibility(false, true)
                    end
                end)
            end
        end
    else
        p.nameplate = spawnNameplate(world, d.x, d.y, d.z + 205, d.name)
    end

    local torsoH = isSelf and 0.50 or 0.68
    local armH   = isSelf and 0.54 or 0.66
    p.parts.torso = spawnCubePart(world, d.x, d.y, d.z + 90,  0.24, 0.48, torsoH, d.rTorso, d.gTorso, d.bTorso)
    p.parts.lArm  = spawnCubePart(world, d.x, d.y, d.z + 90,  0.22, armW, armH, d.rArm, d.gArm, d.bArm)
    p.parts.rArm  = spawnCubePart(world, d.x, d.y, d.z + 90,  0.22, armW, armH, d.rArm, d.gArm, d.bArm)
    p.parts.lLeg  = spawnCubePart(world, d.x, d.y, d.z + 44,  0.22, 0.22, 0.50, d.rLeg, d.gLeg, d.bLeg)
    p.parts.rLeg  = spawnCubePart(world, d.x, d.y, d.z + 44,  0.22, 0.22, 0.50, d.rLeg, d.gLeg, d.bLeg)
    p.parts.lShoe = spawnCubePart(world, d.x, d.y, d.z + 10,  0.24, 0.23, 0.18, d.rShoe, d.gShoe, d.bShoe)
    p.parts.rShoe = spawnCubePart(world, d.x, d.y, d.z + 10,  0.24, 0.23, 0.18, d.rShoe, d.gShoe, d.bShoe)

    p.parts.handCam = spawnCubePart(world, d.x, d.y, d.z - 5000, 0.16, 0.24, 0.16, 36, 40, 48)
    p.parts.handCamLens = spawnCubePart(world, d.x, d.y, d.z - 5000, 0.08, 0.12, 0.12, 62, 178, 240)

    if d.model == 3 then
        p.parts.prop = spawnCubePart(world, d.x, d.y, d.z + 102, 0.18, 0.36, 0.44, 118, 86, 52)
    end

    if not loggedFirstSpawn then
        loggedFirstSpawn = true
        log("Minecraft body spawned cleanly (isSelf=" .. tostring(isSelf) .. ", cubeMesh=" .. tostring(isValidObj(cubeMesh)) .. ", basicMat=" .. tostring(isValidObj(basicMat)) .. ")")
    end
    return p
end

local function setPartTransform(actor, x, y, z, pitch, yaw, roll)
    if not isValidObj(actor) then return end
    pcall(function()
        -- K2_TeleportTo 仅接受 (FVector, FRotator)，不含 FHitResult 出参，彻底避免 UE5.6 结构体解引用崩溃
        actor:K2_TeleportTo({ X = x, Y = y, Z = z }, { Pitch = pitch, Yaw = yaw, Roll = roll })
    end)
end

local function updateMinecraftBody(p, d, isSelf, localX, localY)
    if not p then return end
    local slim = (d.model == 1 or d.model == 3)
    local armOffsetY = slim and 33.0 or 36.0
    local isCrouch = (d.crouch == 1)
    local isSprint = (d.sprint == 1)
    local holdingCam = (d.holdingCamera == 1)

    if d.speed > 15.0 then
        local freq = isSprint and 0.36 or (isCrouch and 0.14 or 0.24)
        p.walkPhase = p.walkPhase + math.min(d.speed / 200.0, 2.8) * freq
    else
        p.walkPhase = p.walkPhase * 0.82
    end

    local maxSwing = isSprint and 48.0 or (isCrouch and 16.0 or 32.0)
    local swing = math.sin(p.walkPhase) * math.min(d.speed / 220.0, 1.0) * maxSwing
    -- 自身模型取消上下起伏并下沉胸口高度，奔跑时绝不遮挡第一人称视线
    local bobZ = isSelf and 0.0 or (math.abs(math.sin(p.walkPhase)) * (isSprint and 4.5 or (d.speed > 20.0 and 2.2 or 0.0)))

    local footZ = d.z - 88.0
    local yaw = d.yaw
    local headPitch = math.max(-65.0, math.min(65.0, d.pitch))

    -- 自身低头模型向后移 24cm 并做速度微预测，疾跑/转身均绝不穿入镜头
    local bx, by = d.x, d.y
    if isSelf then
        local backX, backY = rotateXY(-24.0, 0.0, yaw)
        bx = bx + backX + (d.vx or 0.0) * 0.022
        by = by + backY + (d.vy or 0.0) * 0.022
    end

    local crouchDrop = isCrouch and -20.0 or 0.0
    local torsoPitch = isCrouch and -26.0 or 0.0
    local torsoFwd = isCrouch and 8.0 or 0.0
    local tfx, tfy = rotateXY(torsoFwd, 0.0, yaw)
    local torsoBaseZ = isSelf and 84.0 or 100.0

    setPartTransform(p.parts.head, bx + tfx, by + tfy, footZ + 156.0 + crouchDrop + bobZ, headPitch, yaw, 0.0)
    setPartTransform(p.parts.hair, bx + tfx, by + tfy, footZ + 178.0 + crouchDrop + bobZ, headPitch, yaw, 0.0)

    setPartTransform(p.parts.torso, bx + tfx * 0.6, by + tfy * 0.6, footZ + torsoBaseZ + crouchDrop + bobZ, torsoPitch, yaw, 0.0)

    -- 自身疾跑时自动垂臂收起相机，防止举相机奔跑遮挡视线；慢走/站立时持在右下方，队友端始终可见完整持相机姿态
    local raiseCam = holdingCam and (not (isSelf and isSprint))

    local lax, lay = rotateXY(torsoFwd * 0.6, -armOffsetY, yaw)
    local rax, ray = rotateXY(torsoFwd * 0.6,  armOffsetY, yaw)
    local selfSwing = isSelf and (swing * 0.55) or swing
    local lArmPitch = isCrouch and (selfSwing - 16.0) or selfSwing
    local rArmPitch = raiseCam and (isSelf and 38.0 or 68.0) or (isCrouch and (-selfSwing - 16.0) or -selfSwing)
    local rArmFwdX, rArmFwdY = rotateXY(raiseCam and (isSelf and 8.0 or 16.0) or 0.0, 0.0, yaw)

    setPartTransform(p.parts.lArm, bx + lax, by + lay, footZ + torsoBaseZ + crouchDrop + bobZ, lArmPitch, yaw, 0.0)
    setPartTransform(p.parts.rArm, bx + rax + rArmFwdX, by + ray + rArmFwdY, footZ + torsoBaseZ + crouchDrop + bobZ + (raiseCam and (isSelf and 2.0 or 8.0) or 0.0), rArmPitch, yaw, 0.0)

    if raiseCam then
        local camFwd = isSelf and 22.0 or 38.0
        local camSide = isSelf and (armOffsetY + 6.0) or (armOffsetY * 0.65)
        local camZ = isSelf and (footZ + 92.0 + crouchDrop) or (footZ + 118.0 + crouchDrop + bobZ)
        local cx, cy = rotateXY(camFwd + torsoFwd * 0.5, camSide, yaw)
        local lx, ly = rotateXY(camFwd + 8.0 + torsoFwd * 0.5, camSide, yaw)
        setPartTransform(p.parts.handCam, bx + cx, by + cy, camZ, headPitch * 0.3, yaw, 0.0)
        setPartTransform(p.parts.handCamLens, bx + lx, by + ly, camZ, headPitch * 0.3, yaw, 0.0)
    else
        setPartTransform(p.parts.handCam, bx, by, footZ - 5000.0, 0.0, yaw, 0.0)
        setPartTransform(p.parts.handCamLens, bx, by, footZ - 5000.0, 0.0, yaw, 0.0)
    end

    local legBack = isCrouch and -8.0 or 0.0
    local llx, lly = rotateXY(legBack, -12.5, yaw)
    local rlx, rly = rotateXY(legBack,  12.5, yaw)
    local lFootFwd = legBack + math.sin(deg2rad(-swing)) * 18.0
    local rFootFwd = legBack + math.sin(deg2rad( swing)) * 18.0
    local lfx, lfy = rotateXY(lFootFwd, -12.5, yaw)
    local rfx, rfy = rotateXY(rFootFwd,  12.5, yaw)

    setPartTransform(p.parts.lLeg,  bx + llx, by + lly, footZ + 44.0 + crouchDrop * 0.3, -swing, yaw, 0.0)
    setPartTransform(p.parts.rLeg,  bx + rlx, by + rly, footZ + 44.0 + crouchDrop * 0.3,  swing, yaw, 0.0)
    setPartTransform(p.parts.lShoe, bx + lfx, by + lfy, footZ + 10.0, 0.0, yaw, 0.0)
    setPartTransform(p.parts.rShoe, bx + rfx, by + rfy, footZ + 10.0, 0.0, yaw, 0.0)

    if isValidObj(p.parts.prop) then
        local px, py = rotateXY(-20.0 + torsoFwd * 0.5, 0.0, yaw)
        setPartTransform(p.parts.prop, bx + px, by + py, footZ + 104.0 + crouchDrop + bobZ, torsoPitch, yaw, 0.0)
    end

    if not isSelf and isValidObj(p.nameplate) then
        local dx = localX - d.x
        local dy = localY - d.y
        local faceYaw = math.atan(dy, dx) * 57.2957795
        setPartTransform(p.nameplate, bx, by, footZ + 206.0 + crouchDrop, 0.0, faceYaw, 0.0)
    end
end

local function applyMinecraftMovement(pawn, isCrouch, isSprint)
    pcall(function()
        local cmc = pawn.CharacterMovement
        if isValidObj(cmc) then
            local targetSpeed = isCrouch and 180.0 or (isSprint and 580.0 or 360.0)
            cmc.MaxWalkSpeed = targetSpeed
        end
    end)

    pcall(function()
        if baseEyeHeight == nil then
            local eh = pawn.BaseEyeHeight
            if type(eh) == "number" and eh > 10.0 then
                baseEyeHeight = eh
            else
                baseEyeHeight = 64.0
            end
        end
        local targetOffset = isCrouch and -32.0 or 0.0
        currentEyeOffset = currentEyeOffset + (targetOffset - currentEyeOffset) * 0.35
        pawn.BaseEyeHeight = baseEyeHeight + currentEyeOffset
    end)
end

local function tickGameThread()
    tickTime = os.clock()
    local pc = nil
    pcall(function() pc = UEHelpers.GetPlayerController() end)
    if not isValidObj(pc) then
        pc = FindFirstOf("PlayerController")
    end
    if not isValidObj(pc) then return end

    local pawn = pc.Pawn
    if not isValidObj(pawn) then return end

    local world = pc:GetWorld()
    if not isValidObj(world) then return end

    local mapName = "World"
    pcall(function() mapName = world:GetFName():ToString() end)
    if mapName ~= currentMap then
        clearAllEntities()
        currentMap = mapName
        mapReadyAt = tickTime + 2.0
        log("Map changed -> " .. mapName)
        return
    end

    local loc = pawn:K2_GetActorLocation()
    local rot = pc:GetControlRotation()
    local vel = pawn:GetVelocity()
    local localSpeed = math.sqrt(vel.X * vel.X + vel.Y * vel.Y)

    -- 1) 写入本地状态
    local wf = io.open(localFile, "w")
    if wf then
        wf:write(string.format("%.0f|%s|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%d\n",
            tickTime * 1000.0, mapName,
            loc.X, loc.Y, loc.Z,
            rot.Pitch, rot.Yaw, rot.Roll,
            vel.X, vel.Y, vel.Z,
            lastTpSeq))
        wf:close()
    end

    -- 地图刚切换 2 秒内等待场景稳定后再生成 3D 角色
    if tickTime < mapReadyAt then return end

    -- 2) 读取远端队友与本地状态
    local rf = io.open(remoteFile, "r")
    if not rf then return end
    local seen = {}
    for line in rf:lines() do
        local f = splitPipe(line)
        if f[1] == "SELF" and #f >= 26 then
            local slot = tonumber(f[2]) or 0
            local crouch = tonumber(f[3]) or 0
            local sprint = tonumber(f[4]) or 0
            local showSelf = (tonumber(f[6]) or 1) == 1

            applyMinecraftMovement(pawn, crouch == 1, sprint == 1)

            if showSelf then
                local sd = {
                    x = loc.X, y = loc.Y, z = loc.Z,
                    vx = vel.X, vy = vel.Y,
                    pitch = rot.Pitch, yaw = rot.Yaw, speed = localSpeed,
                    crouch = crouch, sprint = sprint,
                    holdingCamera = (slot == 0) and 1 or 0,
                    model = tonumber(f[7]) or 0,
                    rHead = tonumber(f[8]) or 226,  gHead = tonumber(f[9]) or 176,  bHead = tonumber(f[10]) or 140,
                    rHair = tonumber(f[11]) or 72,  gHair = tonumber(f[12]) or 48,  bHair = tonumber(f[13]) or 30,
                    rTorso = tonumber(f[14]) or 34, gTorso = tonumber(f[15]) or 172, bTorso = tonumber(f[16]) or 178,
                    rArm = tonumber(f[17]) or 46,   gArm = tonumber(f[18]) or 180,  bArm = tonumber(f[19]) or 186,
                    rLeg = tonumber(f[20]) or 54,   gLeg = tonumber(f[21]) or 64,   bLeg = tonumber(f[22]) or 148,
                    rShoe = tonumber(f[23]) or 88,  gShoe = tonumber(f[24]) or 88,  bShoe = tonumber(f[25]) or 94,
                    skinHash = tonumber(f[26]) or 0
                }
                if not selfBody or selfBody.model ~= sd.model or selfBody.skinHash ~= sd.skinHash or not isValidObj(selfBody.parts.torso) then
                    if selfBody then destroyBody(selfBody) end
                    selfBody = buildMinecraftBody(world, sd, true)
                end
                if selfBody then
                    updateMinecraftBody(selfBody, sd, true, loc.X, loc.Y)
                end
            elseif selfBody then
                destroyBody(selfBody)
                selfBody = nil
            end
        elseif f[1] == "TP" and #f >= 6 then
            local seq = tonumber(f[2]) or 0
            if seq > lastTpSeq then
                lastTpSeq = seq
                local tx, ty, tz = tonumber(f[3]) or loc.X, tonumber(f[4]) or loc.Y, tonumber(f[5]) or loc.Z
                pcall(function()
                    pawn:K2_TeleportTo({ X = tx, Y = ty, Z = tz }, { Pitch = 0.0, Yaw = rot.Yaw, Roll = 0.0 })
                end)
                log("Teleported to teammate at " .. tx .. "," .. ty .. "," .. tz)
            end
        elseif f[1] == "PEER" and #f >= 29 then
            local id = f[2]
            seen[id] = true
            local d = {
                id = id,
                name = f[3],
                x = tonumber(f[4]) or 0,
                y = tonumber(f[5]) or 0,
                z = tonumber(f[6]) or 0,
                pitch = tonumber(f[7]) or 0,
                yaw = tonumber(f[8]) or 0,
                speed = tonumber(f[9]) or 0,
                model = tonumber(f[10]) or 0,
                rHead = tonumber(f[11]) or 226, gHead = tonumber(f[12]) or 176, bHead = tonumber(f[13]) or 140,
                rHair = tonumber(f[14]) or 72,  gHair = tonumber(f[15]) or 48,  bHair = tonumber(f[16]) or 30,
                rTorso = tonumber(f[17]) or 34, gTorso = tonumber(f[18]) or 172, bTorso = tonumber(f[19]) or 178,
                rArm = tonumber(f[20]) or 46,   gArm = tonumber(f[21]) or 180,  bArm = tonumber(f[22]) or 186,
                rLeg = tonumber(f[23]) or 54,   gLeg = tonumber(f[24]) or 64,   bLeg = tonumber(f[25]) or 148,
                rShoe = tonumber(f[26]) or 88,  gShoe = tonumber(f[27]) or 88,  bShoe = tonumber(f[28]) or 94,
                skinHash = tonumber(f[29]) or 0,
                crouch = tonumber(f[30]) or 0,
                sprint = tonumber(f[31]) or 0,
                holdingCamera = tonumber(f[32]) or 0
            }

            local p = peers[id]
            if not p or p.model ~= d.model or p.skinHash ~= d.skinHash or not isValidObj(p.parts.torso) then
                if p then destroyBody(p) end
                p = buildMinecraftBody(world, d, false)
                peers[id] = p
            end
            if p then
                updateMinecraftBody(p, d, false, loc.X, loc.Y)
            end
        end
    end
    rf:close()

    for id, p in pairs(peers) do
        if not seen[id] then
            destroyBody(p)
            peers[id] = nil
        end
    end
end

log("GhostLinkLushfoil UE5.6 Mod v1.1.5 loaded! IPC=" .. ipcDir)
local tickPending = false
LoopAsync(16, function()
    if tickPending then return false end
    tickPending = true
    ExecuteInGameThread(function()
        pcall(tickGameThread)
        tickPending = false
    end)
    return false
end)
