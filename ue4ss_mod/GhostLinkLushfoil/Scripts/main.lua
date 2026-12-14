-- GhostLink Lushfoil UE4SS Mod v2.5.3 (UE 5.6)
-- Major upgrades:
--  1) True shoulder & hip joint pivot kinematics (arms/legs swing from joints, zero detached limbs/shoes, smooth dt & amplitude)
--  2) 1:1 authentic Minecraft proportions (48cm head, 48x72x24 torso, 72cm limbs)
--  3) Real 3D layered Minecraft look: multi-face head (front/back/left/right/top) + baked 3D shading + alpha-masked 3D outer Hat & Jacket layer (Widget3DPassThrough_Masked)

local UEHelpers = require("UEHelpers")
local Atlas = require("Atlas")

local progData = os.getenv("ProgramData") or "C:\\ProgramData"
local ipcDir = progData .. "\\GhostLinkLushfoil"
local skinsDir = ipcDir .. "\\skins"
local localFile = ipcDir .. "\\local_state.txt"
local remoteFile = ipcDir .. "\\remote_state.txt"

local peers = {}
local selfBody = nil
local thirdCam = nil
local activeCamMode = 0
local chineseApplied = false
local currentMap = ""
local mapReadyAt = 0.0
local lastTpSeq = 0
local lastTickClock = os.clock()
local tickTime = lastTickClock
local loggedFirstSpawn = false

local cubeMesh = nil
local basicMat = nil
local texturedMat = nil
local maskedMat = nil
local kismetRenderLib = nil
local staticMeshActorClass = nil
local textRenderActorClass = nil
local cameraActorClass = nil
local texCache = {}

local function log(msg)
    print("[GhostLinkLushfoil] " .. tostring(msg) .. "\n")
end

local function isValidObj(obj)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    return ok and valid == true
end

local function fileExists(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end

local function ensureAssets()
    if not isValidObj(staticMeshActorClass) then
        staticMeshActorClass = StaticFindObject("/Script/Engine.StaticMeshActor")
    end
    if not isValidObj(textRenderActorClass) then
        textRenderActorClass = StaticFindObject("/Script/Engine.TextRenderActor")
    end
    if not isValidObj(cameraActorClass) then
        cameraActorClass = StaticFindObject("/Script/Engine.CameraActor")
    end
    if not isValidObj(cubeMesh) then
        cubeMesh = StaticFindObject("/Engine/BasicShapes/Cube.Cube")
    end
    if not isValidObj(basicMat) then
        basicMat = StaticFindObject("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial")
    end
    if not isValidObj(texturedMat) then
        pcall(function() texturedMat = StaticFindObject("/Engine/EngineMaterials/Widget3DPassThrough_Opaque.Widget3DPassThrough_Opaque") end)
        if not isValidObj(texturedMat) then
            pcall(function() texturedMat = LoadAsset("/Engine/EngineMaterials/Widget3DPassThrough_Opaque.Widget3DPassThrough_Opaque") end)
        end
    end
    if not isValidObj(maskedMat) then
        pcall(function() maskedMat = StaticFindObject("/Engine/EngineMaterials/Widget3DPassThrough_Masked.Widget3DPassThrough_Masked") end)
        if not isValidObj(maskedMat) then
            pcall(function() maskedMat = LoadAsset("/Engine/EngineMaterials/Widget3DPassThrough_Masked.Widget3DPassThrough_Masked") end)
        end
    end
    if not isValidObj(kismetRenderLib) then
        pcall(function() kismetRenderLib = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary") end)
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

local function lerpAngle(a, b, t)
    local diff = ((b - a + 540.0) % 360.0) - 180.0
    return a + diff * t
end

local function splitPipe(line)
    local t = {}
    for part in string.gmatch(line .. "|", "(.-)|") do
        table.insert(t, part)
    end
    return t
end

local function loadSkinTexture(world, path)
    if not fileExists(path) then return nil end
    local cached = texCache[path]
    if isValidObj(cached) then return cached end
    if not isValidObj(kismetRenderLib) or not isValidObj(world) then return nil end
    local ok, tex = pcall(function()
        return kismetRenderLib:ImportFileAsTexture2D(world, path)
    end)
    if ok and isValidObj(tex) then
        pcall(function() tex.Filter = 0 end) -- Nearest pixel-art crispness
        texCache[path] = tex
        return tex
    end
    return nil
end

local function applyColor(smc, r, g, b)
    if not isValidObj(smc) then return end
    pcall(function()
        local mat = basicMat
        if not isValidObj(mat) then mat = smc:GetMaterial(0) end
        if not isValidObj(mat) then return end
        local dmi = smc:CreateDynamicMaterialInstance(0, mat, FName("None"))
        if isValidObj(dmi) then
            local col = { R = r / 255.0, G = g / 255.0, B = b / 255.0, A = 1.0 }
            pcall(function() dmi:SetVectorParameterValue(FName("Color"), col) end)
            pcall(function() dmi:SetVectorParameterValue(FName("BaseColor"), col) end)
        end
    end)
end

local function applyTextureToActor(world, actor, pngPath, useMasked)
    if not isValidObj(actor) then return false end
    local mat = useMasked and maskedMat or texturedMat
    if not isValidObj(mat) then return false end
    local tex = loadSkinTexture(world, pngPath)
    if not isValidObj(tex) then return false end
    local applied = false
    pcall(function()
        local smc = actor.StaticMeshComponent
        if not isValidObj(smc) then return end
        local dmi = smc:CreateDynamicMaterialInstance(0, mat, FName("None"))
        if isValidObj(dmi) then
            dmi:SetTextureParameterValue(FName("SlateUI"), tex)
            pcall(function() dmi:SetVectorParameterValue(FName("TintColorAndOpacity"), { R = 1.0, G = 1.0, B = 1.0, A = 1.0 }) end)
            applied = true
        end
    end)
    return applied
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
            if isValidObj(cubeMesh) then smc:SetStaticMesh(cubeMesh) end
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

local function setPartTransform(actor, x, y, z, pitch, yaw, roll)
    if not isValidObj(actor) then return end
    pcall(function()
        actor:K2_TeleportTo({ X = x, Y = y, Z = z }, { Pitch = pitch, Yaw = yaw, Roll = roll })
    end)
end

-- 将局部三维偏移 (lx前, ly右, lz上) 先绕局部 Y 轴旋转 pitch，再绕世界 Z 轴旋转 yaw
local function transformLocalOffset(lx, ly, lz, pitchDeg, yawDeg)
    local pr = deg2rad(pitchDeg)
    local cp, sp = math.cos(pr), math.sin(pr)
    -- UE 左手系 +Pitch 使 +X 抬头(+Z)、+Z 后仰(-X)、-Z 前摆(+X)
    local px = lx * cp - lz * sp
    local pz = lx * sp + lz * cp
    local wx, wy = rotateXY(px, ly, yawDeg)
    return wx, wy, pz
end

-- 从关节枢轴点 (pivotX, pivotY, pivotZ) 向下悬挂长度 L 的肢体并按 pitchDeg 摆动（关节 100% 严丝合缝）
local function placeLimbFromPivot(actor, pivotX, pivotY, pivotZ, lengthCm, pitchDeg, yawDeg)
    local dx, dy, dz = transformLocalOffset(0.0, 0.0, -lengthCm * 0.5, pitchDeg, yawDeg)
    setPartTransform(actor, pivotX + dx, pivotY + dy, pivotZ + dz, pitchDeg, yawDeg, 0.0)
end

local nextLanguageCheck = 0
local function applyChinese()
    if chineseApplied or tickTime < nextLanguageCheck then return end
    nextLanguageCheck = tickTime + 3
    local ok, result = pcall(function()
        local lib = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
        if not isValidObj(lib) then return false end
        if not lib:SetCurrentCulture("zh-Hans", true) then return false end
        local culture = lib:GetCurrentCulture()
        if type(culture) ~= "string" then culture = culture:ToString() end
        return culture == "zh-Hans"
    end)
    chineseApplied = ok and result == true
    if chineseApplied then
        log("简体中文已启用")
    else
        log("简体中文设置未确认，将重试 " .. tostring(result))
        nextLanguageCheck = tickTime + 15
    end
end

-- 旧版控制台只有 26 列。首次按键后以本机选择为准。
local requestedMode
local function bindView(key, mode)
    RegisterKeyBindAsync(key, {}, function()
        ExecuteInGameThread(function()
            requestedMode = mode or ((requestedMode or activeCamMode) + 1) % 3
        end)
    end)
end
bindView(Key.F5)
bindView(Key.F6, 0)
bindView(Key.F7, 1)
bindView(Key.F8, 2)

-- Sweep from the eyes toward the camera so that terrain and walls shorten
-- both orbits. The pawn is ignored, and avatar parts have no collision.
local cameraTrace
local clearColor = {R=0,G=0,B=0,A=0}
local cameraReach = 400
local function traceCamera(pawn, pivot, target)
    if not isValidObj(cameraTrace) then
        cameraTrace = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    end
    local hit = {}
    if cameraTrace:SphereTraceSingle(pawn,pivot,target,12,0,false,{},0,hit,true,clearColor,clearColor,0) then
        return math.max(0, math.min(cameraReach, hit.Distance - 2))
    end
    return cameraReach
end

local function updateCameraView(pc, pawn, world, loc, rot, camMode, isCrouch)
    if not isValidObj(pc) or not isValidObj(pawn) or not isValidObj(world) then return end

    if camMode == 0 then
        if activeCamMode ~= 0 then
            pc:SetViewTargetWithBlend(pawn, 0.0, 0, 0.0, false)
            activeCamMode = 0
        end
        return
    end

    ensureAssets()
    if not isValidObj(thirdCam) and isValidObj(cameraActorClass) then
        local ok, cam = pcall(function()
            return world:SpawnActor(cameraActorClass, { X = loc.X, Y = loc.Y, Z = loc.Z + 80.0 }, { Pitch = 0.0, Yaw = rot.Yaw, Roll = 0.0 })
        end)
        if ok and isValidObj(cam) then
            activeCamMode = 0
            thirdCam = cam
            pcall(function() cam:SetActorEnableCollision(false) end)
        end
    end
    if not isValidObj(thirdCam) then return end

    -- Orbit the same eye point in both views. Only reverse the camera,
    -- never the controller, the avatar heading or the movement axes.
    local pitch = math.max(-89.9, math.min(89.9, (rot.Pitch + 180) % 360 - 180))
    local yaw = rot.Yaw
    if camMode == 2 then
        pitch, yaw = -pitch, (yaw + 180) % 360
    end
    local pivot = {X=loc.X,Y=loc.Y,Z=loc.Z + (isCrouch and 46 or 74)}
    local dx,dy,dz = transformLocalOffset(-1,0,0,pitch,yaw)
    local target = {X=pivot.X+dx*cameraReach,Y=pivot.Y+dy*cameraReach,Z=pivot.Z+dz*cameraReach}
    local ok, distance = pcall(traceCamera,pawn,pivot,target)
    if not ok then distance = cameraReach end
    setPartTransform(thirdCam,pivot.X+dx*distance,pivot.Y+dy*distance,pivot.Z+dz*distance,pitch,yaw,0)
    if activeCamMode ~= camMode then
        pc:SetViewTargetWithBlend(thirdCam, 0.0, 0, 0.0, false)
        activeCamMode = camMode
    end
    -- Avoid rendering the inside of the local head in very tight spaces.
    return distance > 52
end

local function applyArmPair(world,p,prefix)
    local variant=prefix.."_m"..tostring(p.model)
    if not fileExists(variant.."_left.png") or not fileExists(variant.."_right.png") then return false end
    local left=applyTextureToActor(world,p.parts.lArm,variant.."_left.png",false)
    local right=applyTextureToActor(world,p.parts.rArm,variant.."_right.png",false)
    p.armPair=left and right
    return p.armPair
end

local function tryApplyFullSkinTextures(world, p, skinHash, isSelf)
    if not p or not skinHash or skinHash == 0 then return false end
    local prefix = skinsDir .. "\\skin_" .. tostring(skinHash)
    if not fileExists(prefix .. "_face.png") then return false end

    ensureAssets()
    if not isValidObj(texturedMat) or not isValidObj(kismetRenderLib) then return false end

    local okAny = false
    if applyTextureToActor(world, p.parts.facePlate, prefix .. "_face.png", false) then okAny = true end
    applyTextureToActor(world, p.parts.head, prefix .. "_headback.png", false)
    applyTextureToActor(world, p.parts.headLeft, prefix .. "_headleft.png", false)
    applyTextureToActor(world, p.parts.headRight, prefix .. "_headright.png", false)
    applyTextureToActor(world, p.parts.headTop, prefix .. "_headtop.png", false)
    if isValidObj(p.parts.hatPlate) then
        if not applyTextureToActor(world, p.parts.hatPlate, prefix .. "_hat_front.png", true) then
            pcall(function() p.parts.hatPlate.StaticMeshComponent:SetVisibility(false, true) end)
        end
    end

    if applyTextureToActor(world, p.parts.torso, prefix .. "_torso.png", false) then okAny = true end
    applyTextureToActor(world, p.parts.torsoBack, prefix .. "_torsoback.png", false)
    if isValidObj(p.parts.jacketPlate) then
        if not applyTextureToActor(world, p.parts.jacketPlate, prefix .. "_jacket_front.png", true) then
            pcall(function() p.parts.jacketPlate.StaticMeshComponent:SetVisibility(false, true) end)
        end
    end

    if not (isSelf and applyArmPair(world,p,prefix)) then
        applyTextureToActor(world, p.parts.lArm, prefix .. "_arm.png", false)
        applyTextureToActor(world, p.parts.rArm, prefix .. "_arm.png", false)
    end
    applyTextureToActor(world, p.parts.lLeg, prefix .. "_leg.png", false)
    applyTextureToActor(world, p.parts.rLeg, prefix .. "_leg.png", false)

    if okAny then
        p.skinLoaded = true
        log("Applied 3D layered Minecraft skin! hash=" .. tostring(skinHash) .. " isSelf=" .. tostring(isSelf))
    end
    return okAny
end

local function destroyBody(p)
    if not p then return end
    for _, a in pairs(p.parts) do
        if isValidObj(a) then pcall(function() a:K2_DestroyActor() end) end
    end
    if isValidObj(p.nameplate) then pcall(function() p.nameplate:K2_DestroyActor() end) end
end

local hand, swingAt, wheelSteps = nil, -1, 0
local function hideHand()
    if isValidObj(hand) then pcall(function() hand:K2_DestroyActor() end) end
    hand = nil
end

local function swingArc(start)
    local t = (tickTime - start) / 0.38
    if t < 0 or t >= 1 then return 0 end
    -- Short backswing, quick downstroke, then return.
    local phase = t < 0.36 and t / 0.36 or (1 - t) / 0.64
    return phase * phase * (3 - 2 * phase)
end

local function updateHand(pc,world,f,amount)
    if amount <= 0 then hideHand() return end
    local cam = pc.PlayerCameraManager
    if not isValidObj(cam) then return end
    local eye, view = cam:GetCameraLocation(), cam:GetCameraRotation()
    if not isValidObj(hand) then
        ensureAssets()
        hand = spawnCubePart(world,eye.X,eye.Y,eye.Z-5000,0.105,0.105,0.39,
            tonumber(f[17]) or 46, tonumber(f[18]) or 180, tonumber(f[19]) or 186)
        if tonumber(f[26]) then
            applyTextureToActor(world,hand,skinsDir.."\\skin_"..f[26].."_arm.png",false)
        end
    end
    local dx,dy,dz=transformLocalOffset(31+11*amount,25-10*amount,-39+23*amount,view.Pitch,view.Yaw)
    setPartTransform(hand,eye.X+dx,eye.Y+dy,eye.Z+dz,view.Pitch+47+27*amount,view.Yaw-18,0)
end

-- Grounded sprint trails share a fixed pool across the local player and peers.
local dust, dustIndex, ownStride = {}, 0, {}
local function clearDust()
    for _,q in ipairs(dust) do
        if isValidObj(q.actor) then pcall(function() q.actor:K2_DestroyActor() end) end
    end
    dust, dustIndex, ownStride = {}, 0, {}
end

local function kickDust(world, x, y, z, ux, uy, side)
    if not isValidObj(cubeMesh) then ensureAssets() end
    for i=1,3 do
        dustIndex = dustIndex % 36 + 1
        local q = dust[dustIndex] or {}
        dust[dustIndex] = q
        if not isValidObj(q.actor) then
            local tone = (dustIndex * 17) % 51
            local size = 0.025 + (dustIndex % 5) * 0.009
            q.actor = spawnCubePart(world,x,y,z-5000,size,size,size,108+tone,87+tone,63+tone)
            pcall(function() q.actor.StaticMeshComponent:SetCastShadow(false) end)
        end
        local back, spread = math.random(52,118), math.random(-48,48)
        q.x, q.y, q.z = x-ux*23-uy*side*12, y-uy*23+ux*side*12, z+4
        q.vx, q.vy = -ux*back-uy*spread, -uy*back+ux*spread
        q.vz, q.start, q.spin = math.random(80,152), tickTime, math.random(-480,480)
    end
end

local function tickDust(visible)
    for _,q in ipairs(dust) do
        if q.start then
            local t = tickTime - q.start
            local dz = q.vz*t - 420*t*t
            if not visible or dz < 0 then
                setPartTransform(q.actor,q.x,q.y,q.z-5000,0,0,0)
                q.start = nil
            else
                local travel = t * (1 - 0.8*t)
                setPartTransform(q.actor,q.x+q.vx*travel,q.y+q.vy*travel,q.z+dz,
                    t*q.spin, q.spin+220*t, -t*q.spin*0.6)
            end
        end
    end
end

local function trackSteps(world, p, x,y,z,running)
    local dx,dy=x-(p.footX or x),y-(p.footY or y)
    local dist=math.sqrt(dx*dx+dy*dy)
    p.footX,p.footY=x,y
    if not running or dist>145 then p.stride=nil return end
    if dist<0.1 then return end
    p.stride=(p.stride or 90)+dist
    if p.stride>=125 then
        p.stride=p.stride%125
        p.side=-(p.side or 1)
        kickDust(world,x,y,z-88,dx/dist,dy/dist,p.side)
    end
end


local function clearAllEntities()
    clearDust()
    hideHand()
    for _, p in pairs(peers) do destroyBody(p) end
    peers = {}
    if selfBody then destroyBody(selfBody); selfBody = nil end
    if isValidObj(thirdCam) then pcall(function() thirdCam:K2_DestroyActor() end) end
    thirdCam = nil
    activeCamMode = 0
    texCache = {}
end

local function buildMinecraftBody(world, d, isSelf)
    ensureAssets()
    if not isValidObj(staticMeshActorClass) or not isValidObj(cubeMesh) then return nil end

    local slim = (d.model == 1 or d.model == 3)
    local armW = slim and 0.18 or 0.24
    local p = {
        id = d.id or "SELF",
        name = d.name or "Self",
        model = d.model,
        skinHash = d.skinHash,
        skinLoaded = false,
        nextSkinTry = 0.0,
        walkPhase = 0.0,
        swingAmp = 0.0,
        bodyYaw = d.yaw or 0.0,
        parts = {}
    }

    -- 1:1 真实我的世界比例（自身与队友都构建完整 6 面头+3D外层帽，便于 F5 切换第三/第二人称完整展示！）
    p.parts.head      = spawnCubePart(world, d.x, d.y, d.z + 168, 0.48, 0.48, 0.48, d.rHead, d.gHead, d.bHead)
    p.parts.facePlate = spawnCubePart(world, d.x, d.y, d.z + 168, 0.015, 0.478, 0.478, d.rHead, d.gHead, d.bHead)
    p.parts.headLeft  = spawnCubePart(world, d.x, d.y, d.z + 168, 0.478, 0.015, 0.478, d.rHair, d.gHair, d.bHair)
    p.parts.headRight = spawnCubePart(world, d.x, d.y, d.z + 168, 0.478, 0.015, 0.478, d.rHair, d.gHair, d.bHair)
    p.parts.headTop   = spawnCubePart(world, d.x, d.y, d.z + 192, 0.478, 0.478, 0.015, d.rHair, d.gHair, d.bHair)
    p.parts.hatPlate  = spawnCubePart(world, d.x, d.y, d.z + 168, 0.015, 0.52,  0.52,  d.rHair, d.gHair, d.bHair)
    if not isSelf then
        p.nameplate = spawnNameplate(world, d.x, d.y, d.z + 214, d.name)
    end

    p.parts.torso       = spawnCubePart(world, d.x, d.y, d.z + 108, 0.24,  0.48, 0.72, d.rTorso, d.gTorso, d.bTorso)
    p.parts.torsoBack   = spawnCubePart(world, d.x, d.y, d.z + 108, 0.015, 0.478, 0.72, d.rTorso, d.gTorso, d.bTorso)
    p.parts.jacketPlate = spawnCubePart(world, d.x, d.y, d.z + 108, 0.015, 0.51, 0.74, d.rTorso, d.gTorso, d.bTorso)

    p.parts.lArm = spawnCubePart(world, d.x, d.y, d.z + 108, 0.24, armW, 0.72, d.rArm, d.gArm, d.bArm)
    p.parts.rArm = spawnCubePart(world, d.x, d.y, d.z + 108, 0.24, armW, 0.72, d.rArm, d.gArm, d.bArm)
    p.parts.lLeg = spawnCubePart(world, d.x, d.y, d.z + 36,  0.24, 0.238, 0.72, d.rLeg, d.gLeg, d.bLeg)
    p.parts.rLeg = spawnCubePart(world, d.x, d.y, d.z + 36,  0.24, 0.238, 0.72, d.rLeg, d.gLeg, d.bLeg)

    -- 手持像素相机
    p.parts.handCam     = spawnCubePart(world, d.x, d.y, d.z - 5000, 0.16, 0.24, 0.16, 36, 40, 48)
    p.parts.handCamLens = spawnCubePart(world, d.x, d.y, d.z - 5000, 0.08, 0.12, 0.12, 62, 178, 240)

    if d.model == 3 then
        p.parts.prop = spawnCubePart(world, d.x, d.y, d.z + 108, 0.18, 0.36, 0.44, 118, 86, 52)
    end

    if not loggedFirstSpawn then
        loggedFirstSpawn = true
        log("3D Layered MC body spawned (isSelf=" .. tostring(isSelf) .. ", maskedMat=" .. tostring(isValidObj(maskedMat)) .. ")")
    end
    tryApplyFullSkinTextures(world, p, d.skinHash, isSelf)
    return p
end

-- Local X runs up the tilted paper. All pieces share the wrist transform.
-- The outer edges extend beyond both sleeves in the centred rear view.
-- The inlays run through the sheet, so both sides show the same design.
local sheets = {
    {"paper",0,0,0,76,120,1.4,226,199,141},
    {"leftRoll",0,-57,0,78,6,5,188,151,95},
    {"rightRoll",0,57,0,78,6,5,188,151,95},
    {"land",0,0,0,66,104,1.9,120,161,91},
    {"lake",13,-30,0,39,34,2.4,73,143,187},
    {"bay",6,-7,0,13,16,2.7,73,143,187},
    {"hill",-15,29,0,25,33,2.4,62,108,70},
    {"ridge",-5,41,0,19,14,2.8,62,108,70},
    {"marker",7,12,0,20,4,3.1,88,60,40},
    {"flag",14,19,0,9,14,3.5,210,60,39}
}
local function drawPaper(world,p,x,y,z,yaw,tilt)
    for _,r in ipairs(sheets) do
        local key="map_"..r[1]
        if not isValidObj(p.parts[key]) then
            p.parts[key]=spawnCubePart(world,x,y,z-5000,r[5]/100,r[6]/100,r[7]/100,r[8],r[9],r[10])
        end
        local dx,dy,dz=transformLocalOffset(r[2],r[3],r[4],tilt,yaw)
        setPartTransform(p.parts[key],x+dx,y+dy,z+dz,tilt,yaw,0)
    end
    p.paperOut=true
end

local function updateMinecraftBody(p, d, isSelf, localX, localY, dt, world)
    if not p then return end
    local slim = (d.model == 1 or d.model == 3)
    local armOffsetY = slim and 33.0 or 36.0 -- 躯干半宽 24 + 手臂半宽 (9 或 12)，与肩膀严丝合缝
    local isCrouch = (d.crouch == 1)
    local isSprint = (d.sprint == 1)
    local holdingCam = (d.holdingCamera == 1)

    -- 平滑躯干朝向（头部立即转，身体自然跟随，还原 MC 灵动感）
    local targetBodyYaw = d.yaw
    if isSelf then
        p.bodyYaw = targetBodyYaw
    else
        p.bodyYaw = lerpAngle(p.bodyYaw, targetBodyYaw, math.min(1.0, dt * (d.speed > 20.0 and 14.0 or 6.0)))
    end
    local yaw = p.bodyYaw
    local headYaw = d.yaw
    local headPitch = math.max(-65.0, math.min(65.0, (d.pitch + 180) % 360 - 180))

    -- 基于真实 dt 的平滑步频与摆幅，起停丝滑协调
    local moving = d.speed > 12.0
    -- Both local and relayed speeds are horizontal only. A vertical jump
    -- carries the standing pose with the root, without the running leap.
    local verticalJump = d.air and not moving
    if verticalJump then
        p.swingAmp, p.run, p.air = 0, 0, 0
    end
    local targetAmp = moving and math.min(d.speed / 240.0, 1.0) or 0.0
    p.swingAmp = p.swingAmp + (targetAmp - p.swingAmp) * math.min(1.0, dt * 12.0)

    local strideBlend=math.min(1,dt*12)
    p.run=(p.run or 0)+((isSprint and moving and not d.air and 1 or 0)-(p.run or 0))*strideBlend
    if moving then
        local radPerSec = (isCrouch and 5.5 or 9.2) + 4.3*p.run
        p.walkPhase = p.walkPhase + dt * radPerSec
    end

    local maxAngle = (isCrouch and 15.0 or 32.0) + 14*p.run
    local swing = math.sin(p.walkPhase) * p.swingAmp * maxAngle
    local bobZ = math.sin(p.walkPhase)^2 * p.swingAmp * (1.5 + 2.5*p.run)

    local footZ = d.z - 88.0
    local bx, by = d.x, d.y
    local blend = math.min(1, dt * 16)
    p.duck = (p.duck or 0) + ((isCrouch and 1 or 0) - (p.duck or 0)) * blend
    p.air = (p.air or 0) + ((d.air and moving and 1 or 0) - (p.air or 0)) * blend
    local torsoPitch = -24 * p.duck - 12*p.run - 7 * p.air
    -- Keep feet below the hips. Compress the block legs as the pelvis drops.
    local legBend = 11 * p.duck
    local legLen = 72 - 20 * p.duck
    if math.abs((p.lastLen or 72) - legLen) > 0.1 then
        for _,leg in ipairs({p.parts.lLeg,p.parts.rLeg}) do
            pcall(function() leg.StaticMeshComponent:SetWorldScale3D({X=0.24,Y=0.238,Z=legLen/100}) end)
        end
        p.lastLen = legLen
    end
    local hipPivotZ = footZ + legLen * math.cos(deg2rad(legBend)) + bobZ
    local sx, sy = rotateXY(-legLen * math.sin(deg2rad(legBend)), 0, yaw)
    bx, by = bx + sx, by + sy
    swing = swing * (1 - p.air) + 34 * p.air
    local torsoLen = 72.0
    local armLen = 72.0

    local tdx, tdy, tdz = transformLocalOffset(0.0, 0.0, torsoLen * 0.5, torsoPitch, yaw)
    local torsoX, torsoY, torsoZ = bx + tdx, by + tdy, hipPivotZ + tdz
    setPartTransform(p.parts.torso, torsoX, torsoY, torsoZ, torsoPitch, yaw, 0.0)

    local bkx, bky, bkz = transformLocalOffset(-12.4, 0.0, torsoLen * 0.5, torsoPitch, yaw)
    setPartTransform(p.parts.torsoBack, bx + bkx, by + bky, hipPivotZ + bkz, torsoPitch, yaw, 0.0)

    local jkx, jky, jkz = transformLocalOffset(13.8, 0.0, torsoLen * 0.5, torsoPitch, yaw)
    setPartTransform(p.parts.jacketPlate, bx + jkx, by + jky, hipPivotZ + jkz, torsoPitch, yaw, 0.0)

    local ndx, ndy, ndz = transformLocalOffset(0.0, 0.0, torsoLen, torsoPitch, yaw)
    local neckX, neckY, neckZ = bx + ndx, by + ndy, hipPivotZ + ndz

    local hcx, hcy, hcz = transformLocalOffset(0.0, 0.0, 24.0, headPitch, headYaw)
    local headX, headY, headZ = neckX + hcx, neckY + hcy, neckZ + hcz
    setPartTransform(p.parts.head, headX, headY, headZ, headPitch, headYaw, 0.0)

    do
        local fx, fy, fz = transformLocalOffset(24.3, 0.0, 24.0, headPitch, headYaw)
        setPartTransform(p.parts.facePlate, neckX + fx, neckY + fy, neckZ + fz, headPitch, headYaw, 0.0)

        local lx, ly, lz = transformLocalOffset(0.0, -24.3, 24.0, headPitch, headYaw)
        setPartTransform(p.parts.headLeft, neckX + lx, neckY + ly, neckZ + lz, headPitch, headYaw, 0.0)

        local rx, ry, rz = transformLocalOffset(0.0, 24.3, 24.0, headPitch, headYaw)
        setPartTransform(p.parts.headRight, neckX + rx, neckY + ry, neckZ + rz, headPitch, headYaw, 0.0)

        local ux, uy, uz = transformLocalOffset(0.0, 0.0, 48.3, headPitch, headYaw)
        setPartTransform(p.parts.headTop, neckX + ux, neckY + uy, neckZ + uz, headPitch, headYaw, 0.0)

        local hatX, hatY, hatZ = transformLocalOffset(26.6, 0.0, 24.0, headPitch, headYaw)
        setPartTransform(p.parts.hatPlate, neckX + hatX, neckY + hatY, neckZ + hatZ, headPitch, headYaw, 0.0)
    end

    local raiseCam = holdingCam
    local lShX, lShY = rotateXY(0.0, -armOffsetY, yaw)
    local rShX, rShY = rotateXY(0.0,  armOffsetY, yaw)
    local shZ = neckZ - 4.0

    local armSwing = swing * (0.8 + 0.35*p.run) + 22 * p.air
    local lArmPitch = armSwing + 8 * p.duck
    local rArmPitch = raiseCam and (isSelf and 42.0 or 74.0) or (-armSwing + 8 * p.duck)
    if d.holdingMap then
        raiseCam=false
        if not verticalJump then p.readStep=swing*0.045+math.sin(tickTime*2.3)*0.65 end
        local step=p.readStep or 0
        -- Match the first-person reading pose (25 degrees up to 45 down).
        local read=math.max(0,math.min(1,(25-headPitch)/70))
        read=0.5-0.5*math.cos(read*math.pi)
        local angle=44+21*read+step-6*p.run+3*p.duck
        local tilt=32+13*read+step*0.6-4*p.run
        lArmPitch,rArmPitch=angle,angle
        -- Support the lower quarter of the sheet at the ends of both arms.
        local dx,dy,dz=transformLocalOffset(0,0,-armLen+2,angle,yaw)
        local upX,upY,upZ=transformLocalOffset(20,0,0,tilt,yaw)
        drawPaper(world,p,neckX+dx+upX,neckY+dy+upY,shZ+dz+upZ,yaw,tilt)
    elseif p.paperOut then
        for _,r in ipairs(sheets) do
            setPartTransform(p.parts["map_"..r[1]],bx,by,footZ-5000,0,0,0)
        end
        p.paperOut=false
    end
    if d.digging and not raiseCam and not d.holdingMap then
        if not p.strike or tickTime - p.strike >= 0.38 then p.strike = tickTime end
        local arc = swingArc(p.strike)
        rArmPitch = rArmPitch + (101 + headPitch * 0.55 - rArmPitch) * arc
    else
        p.strike = nil
    end

    placeLimbFromPivot(p.parts.lArm, neckX + lShX, neckY + lShY, shZ, armLen, lArmPitch, yaw)
    placeLimbFromPivot(p.parts.rArm, neckX + rShX, neckY + rShY, shZ, armLen, rArmPitch, yaw)

    -- 4) 手持像素相机（直接挂在右手末端！）
    if raiseCam then
        local handDx, handDy, handDz = transformLocalOffset(10.0, 0.0, -armLen + 6.0, rArmPitch, yaw)
        local camX, camY, camZ = neckX + rShX + handDx, neckY + rShY + handDy, shZ + handDz
        local lensDx, lensDy = rotateXY(9.0, 0.0, yaw)
        setPartTransform(p.parts.handCam, camX, camY, camZ, headPitch * 0.3, yaw, 0.0)
        setPartTransform(p.parts.handCamLens, camX + lensDx, camY + lensDy, camZ, headPitch * 0.3, yaw, 0.0)
    else
        setPartTransform(p.parts.handCam, bx, by, footZ - 5000.0, 0.0, yaw, 0.0)
        setPartTransform(p.parts.handCamLens, bx, by, footZ - 5000.0, 0.0, yaw, 0.0)
    end

    -- 5) 双腿：严格绕左/右髋关节枢轴摆动（与双臂反相，经典 MC 步态！）
    local lHipX, lHipY = rotateXY(0.0, -12.2, yaw)
    local rHipX, rHipY = rotateXY(0.0,  12.2, yaw)
    placeLimbFromPivot(p.parts.lLeg, bx + lHipX, by + lHipY, hipPivotZ, legLen, legBend - swing, yaw)
    placeLimbFromPivot(p.parts.rLeg, bx + rHipX, by + rHipY, hipPivotZ, legLen, legBend + swing, yaw)

    -- 探险家背包
    if isValidObj(p.parts.prop) then
        local px, py, pz = transformLocalOffset(-21.0, 0.0, torsoLen * 0.52, torsoPitch, yaw)
        setPartTransform(p.parts.prop, bx + px, by + py, hipPivotZ + pz, torsoPitch, yaw, 0.0)
    end

    -- 头顶 3D 名牌
    if not isSelf and isValidObj(p.nameplate) then
        local dx = localX - headX
        local dy = localY - headY
        local faceYaw = math.atan(dy, dx) * 57.2957795
        setPartTransform(p.nameplate, headX, headY, headZ + 44.0, 0.0, faceYaw, 0.0)
    end
end

local controls = require("Controls")
local keyCache = {}
local function down(pc, name)
    if not keyCache[name] then keyCache[name] = {KeyName = FName(name)} end
    return pc:IsInputKeyDown(keyCache[name])
end

-- 修改内存中的原生动作映射，保留鼠标快门、手柄和无人机轴。
local remaps = {
    ["spawn item 2"] = { Two = "I" },
    camera = { SpaceBar = controls.Camera },
    sprint = { LeftShift = controls.Sprint },
    portraitswitch = { LeftControl = controls.Portrait },
}
local bound = false
local function bindMovement()
    local settings = StaticFindObject("/Script/Engine.Default__InputSettings")
    if not isValidObj(settings) then return end
    local found = {}
    settings.ActionMappings:ForEach(function(_, elem)
        local mapping = elem:get()
        local action = mapping.ActionName:ToString():lower()
        local keys = remaps[action]
        if not keys then return end
        local key = mapping.Key.KeyName:ToString()
        if keys[key] then
            mapping.Key.KeyName = FName(keys[key])
        end
        for _, target in pairs(keys) do
            if mapping.Key.KeyName:ToString() == target then found[action] = true end
        end
    end)
    settings:ForceRebuildKeymaps()
    bound = found.camera and found.sprint and found.portraitswitch
    log(bound and "动作按键已应用" or "原生按键与预期配置不同，请检查游戏键位")
end

local standingHeight
local jumpHeld, duckHeld, nextBind = false, false, 0
local function movement(pc, pawn, vel)
    if not bound and tickTime >= nextBind then
        nextBind = tickTime + 10
        local ok, err = pcall(bindMovement)
        if not ok then log(err) end
    end
    local cm = pawn.CharacterMovement
    if not isValidObj(cm) then return 0, 0, false, 0 end
    local enabled = not pc.bShowMouseCursor
    if enabled then pcall(function() enabled = not pc:IsMoveInputIgnored() end) end
    local jump = enabled and down(pc, controls.Jump)
    local duck = enabled and down(pc, controls.Crouch)
    local run = enabled and not duck and down(pc, controls.Sprint)
    local grounded = cm.MovementMode == 1 or cm.MovementMode == 2
    if not pawn.bIsCrouched and not duckHeld then
        pcall(function() standingHeight = pawn.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    end
    if duck ~= duckHeld then
        if duck then
            pcall(function() cm.NavAgentProps.bCanCrouch = true end)
            pcall(function()
                local capsule = pawn.CapsuleComponent
                cm.CrouchedHalfHeight = math.max(capsule:GetUnscaledCapsuleRadius(), capsule:GetUnscaledCapsuleHalfHeight() - 32)
            end)
            pawn:Crouch(false)
        else
            pawn:UnCrouch(false)
        end
        duckHeld = duck
    end
    local crouched = duck or pawn.bIsCrouched
    if jump and not jumpHeld and grounded and not crouched then
        pawn:LaunchCharacter({X=0, Y=0, Z=440}, false, true)
    end
    jumpHeld = jump
    if enabled then
        cm.MaxWalkSpeedCrouched = 165
        cm.MaxWalkSpeed = crouched and 165 or (run and 580 or 360)
    end
    local lift = 0
    if pawn.bIsCrouched then
        pcall(function() lift = (standingHeight or 96) - pawn.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    end
    return crouched and 1 or 0, (run and not crouched) and 1 or 0,
           cm.MovementMode == 3 or (not grounded and math.abs(vel.Z) > 60), lift
end

-- Column 15 carries GhostLink flags independently of the camera rotation.
local function motionFlags(crouch,sprint,air,digging)
    return (air and 8 or 1) + (digging and 16 or 0)
        + (crouch == 1 and 64 or (sprint == 1 and 32 or 0))
end

local function peerMotion(d,p,dt)
    if d.flags then
        d.crouch = (d.flags >> 6) & 1
        d.sprint = (d.flags >> 5) & 1
        d.air = (d.flags & 8) ~= 0
        d.digging = (d.flags & 16) ~= 0
        d.holdingMap = (d.flags & 2) ~= 0
    else
        if d.speed > 430 then d.sprint=1 end
        if p.lastZ and d.z-p.lastZ>4 and d.z-p.lastZ<55 then p.airUntil=tickTime+0.32 end
        d.air=tickTime<(p.airUntil or 0)
    end
    if d.crouch==1 then d.sprint=0 end
    -- Interpolate the root once per frame, before calculating the rigid body parts.
    if p.px then
        local distance=(d.x-p.px)^2+(d.y-p.py)^2+(d.z-p.pz)^2
        if distance<180^2 then
            local a=1-math.exp(-dt*28)
            d.x=p.px+(d.x-p.px)*a
            d.y=p.py+(d.y-p.py)*a
            d.z=p.pz+(d.z-p.pz)*a
        end
    end
    p.px,p.py,p.pz=d.x,d.y,d.z
    p.lastZ = d.z
end

-- 只在右键取景期间让 Esc 退出相机，保留暂停菜单和手柄的原始映射。
local aim, rightHeld, escHeld, pauseMapping = nil, false, false, nil
local function captureEscape(capture)
    if capture == (pauseMapping ~= nil) then return end
    local settings = StaticFindObject("/Script/Engine.Default__InputSettings")
    if not isValidObj(settings) then return end
    settings.ActionMappings:ForEach(function(index, elem)
        local m = elem:get()
        if m.ActionName:ToString():lower() ~= "pause" then return end
        if capture and m.Key.KeyName:ToString() == "Escape" then
            m.Key.KeyName = FName("None")
            pauseMapping = index
        elseif not capture and index == pauseMapping then
            m.Key.KeyName = FName("Escape")
            pauseMapping = nil
        end
    end)
    settings:ForceRebuildKeymaps()
end

local function toggleCamera(pawn)
    pawn["InpActEvt_camera_K2Node_InputActionEvent_4"](pawn, {KeyName=FName(controls.Camera)})
end

local function resetAim()
    aim = nil
    captureEscape(false)
end

local function updateAim(pc, pawn, slot)
    local right = down(pc, "RightMouseButton")
    local esc = down(pc, "Escape")
    local start = right and not rightHeld
    local cancel = esc and not escHeld
    rightHeld, escHeld = right, esc
    if not aim and (not start or slot ~= 0 or pc.bShowMouseCursor or esc) then return false end

    local raised = pawn["camera raised"]
    local busy = pawn["camera being raised"]
    if not aim then
        if busy or not pawn["camera obtained"] or pawn["radial menu open"] or pawn["startup menu open"] then return false end
        aim = {since=tickTime, ready=raised, frames=0}
        captureEscape(true)
        if not raised then toggleCamera(pawn) end
        return true
    end
    if cancel or slot ~= 0 then aim.cancel = true end
    if aim.closing then
        if (not busy and not raised) or tickTime - aim.closing > 2 then resetAim() end
    elseif raised and not busy then
        aim.ready = true
        if aim.cancel then
            aim.closing = tickTime
            toggleCamera(pawn)
        elseif aim.frames < 12 then
            -- 使用游戏自己的变焦轴，取景、快门和照片使用同一焦距。
            if pawn["camera fov target"] > 32 then
                pawn["InpAxisEvt_camera zoom_K2Node_InputAxisEvent_1"](pawn, 1.0)
                aim.frames = aim.frames + 1
            else
                aim.frames = 12
            end
        end
    elseif not busy and (aim.ready or tickTime - aim.since > 2) then
        resetAim()
    end
    return aim ~= nil
end


local wheelOpen, axisHook, hookRetry = false, false, 0
local function scroll(delta)
    if not wheelOpen or not delta or delta == 0 then return end
    local steps = math.max(1, math.floor(math.abs(delta)+0.5))
    wheelSteps = wheelSteps + (delta > 0 and -steps or steps)
end

local function updateTools(pc,pawn,ready,slot)
    local free = ready and not pc.bShowMouseCursor and not aim and not pawn["camera raised"]
        and not pawn["camera being raised"] and not pawn["radial menu open"]
    wheelOpen = free
    if free and not axisHook and tickTime >= hookRetry and RegisterHook then
        hookRetry = tickTime + 10
        local ok,err = pcall(RegisterHook,
            "/Game/FirstPersonBP/Blueprints/FirstPersonCharacter.FirstPersonCharacter_C:InpAxisEvt_camera zoom_K2Node_InputAxisEvent_1",
            function(_,value) scroll(value:get()) end)
        axisHook = ok
        if not ok then log(err) end
    end
    if free and not axisHook then
        pcall(function() scroll(pc:GetInputAnalogKeyState({KeyName=FName("MouseWheelAxis")})) end)
    end
    if not free or slot == 0 or slot == 1 then
        swingAt = -1
    elseif tickTime - swingAt >= 0.38 and down(pc,"LeftMouseButton") then
        swingAt = tickTime
    end
end

local lastSelf, lastSelfTime, nextInputLog = nil, 0, 0

-- Loading movies can continue after the destination pawn already exists.
local inPlay, lastYaw, lastPitch, nextWidgetCheck, startupVisible = false,nil,nil,0,false
local function hotbarAllowed(pc,pawn,rot,speed,ready)
    local turned = lastYaw and (math.abs((rot.Yaw-lastYaw+180)%360-180) > 0.03
        or math.abs(rot.Pitch-lastPitch) > 0.03)
    lastYaw,lastPitch=rot.Yaw,rot.Pitch
    if not ready then inPlay=false return false end
    if tickTime >= nextWidgetCheck then
        nextWidgetCheck=tickTime+0.25
        startupVisible=false
        pcall(function()
            local w=pawn["Startup Widget"]
            if isValidObj(w) and w:IsInViewport() and w:IsVisible() then startupVisible=true end
            if not inPlay and FindAllOf then
                for _,v in ipairs(FindAllOf("startup_C") or {}) do
                    if isValidObj(v) and v:IsInViewport() and v:IsVisible() then startupVisible=true break end
                end
            end
        end)
    end
    if startupVisible then inPlay=false return false end
    if pc.bShowMouseCursor or pawn.menuopen or pawn["controls open"] or pawn["radial menu open"] then return false end
    if not inPlay then
        local blocked=false
        pcall(function() blocked=pc:IsMoveInputIgnored() or pc:IsLookInputIgnored() end)
        if blocked then return false end
        local moving=speed>10 and (down(pc,"W") or down(pc,"A") or down(pc,"S") or down(pc,"D"))
        local looking=false
        if turned then
            pcall(function()
                for _,key in ipairs({"MouseX","MouseY","Gamepad_RightX","Gamepad_RightY"}) do
                    if math.abs(pc:GetInputAnalogKeyState({KeyName=FName(key)}))>0.001 then looking=true break end
                end
            end)
        end
        local walking=false
        if speed>10 then pcall(function() local v=pawn:GetLastMovementInputVector(); walking=v.X*v.X+v.Y*v.Y>0.001 end) end
        inPlay=moving or looking or walking or false
    end
    return inPlay
end


-- The controller can still have a ready frame cached while the next level loads.
local sentHidden = false
local function hideDuringLoad()
    inPlay=false
    if sentHidden then return end
    local f=io.open(localFile,"w")
    if f then
        f:write("HIDDEN\n")
        f:close()
        sentHidden=true
    end
end

-- Consume one launcher snapshot for selection, camera and animation on the same frame.
local function readRemote()
    local rf = io.open(remoteFile, "r")
    local pending = {}
    local lines = rf and rf:lines() or function() return nil end
    for line in lines do
        local f = splitPipe(line)
        if f[1] == "SELF" and #f >= 26 and tonumber(f[26]) and tonumber(f[7]) then
            -- 写入中可能只有半行，或短暂报告默认皮肤。
            if tonumber(f[26]) ~= 0 or not lastSelf or tickTime - lastSelfTime > 1 then
                lastSelf, lastSelfTime = f, tickTime
            else
                f[7], f[26] = lastSelf[7], lastSelf[26]
                lastSelf = f
            end
        else
            pending[#pending+1] = f
        end
    end
    if rf then rf:close() end
    return pending
end

local function tickGameThread()
    local now = os.clock()
    local dt = math.max(0.005, math.min(0.05, now - lastTickClock))
    lastTickClock = now
    tickTime = now

    wheelOpen = false
    applyChinese()
    local pc = nil
    pcall(function() pc = UEHelpers.GetPlayerController() end)
    if not isValidObj(pc) then pc = FindFirstOf("PlayerController") end
    if not isValidObj(pc) then hideDuringLoad() return end

    local pawn = pc.Pawn
    if not isValidObj(pawn) then hideDuringLoad() return end

    local world = pc:GetWorld()
    if not isValidObj(world) then hideDuringLoad() return end

    local mapName = "World"
    pcall(function() mapName = world:GetFName():ToString() end)
    if mapName ~= currentMap then
        hideDuringLoad()
        Atlas.reset()
        inPlay,lastYaw,lastPitch,nextWidgetCheck,startupVisible=false,nil,nil,0,false
        swingAt = -1
        resetAim()
        rightHeld, escHeld = false, false
        clearAllEntities()
        chineseApplied, nextLanguageCheck = false, 0
        standingHeight = nil
        jumpHeld, duckHeld, lastSelf = false, false, nil
        currentMap = mapName
        mapReadyAt = tickTime + 2.0
        log("Map changed -> " .. mapName)
        return
    end

    local loc = pawn:K2_GetActorLocation()
    local rot = pc:GetControlRotation()
    local vel = pawn:GetVelocity()
    local localSpeed = math.sqrt(vel.X * vel.X + vel.Y * vel.Y)

    local crouch, sprint, air, lift = 0, 0, false, 0
    local ready = tickTime >= mapReadyAt and mapName ~= "StartupLevel" and mapName ~= "World"
        and not pawn["startup menu open"]
    local showBar=hotbarAllowed(pc,pawn,rot,localSpeed,ready)
    local pending = ready and readRemote()
    local self = lastSelf or {}
    local equipped = tonumber(self[2]) or 2
    updateTools(pc,pawn,ready,equipped)
    local digging = tickTime - swingAt < 0.38
    if ready then
        local ok, c, r, a, z = pcall(movement, pc, pawn, vel)
        if ok then
            crouch, sprint, air, lift = c, r, a, z
        elseif tickTime >= nextInputLog then
            nextInputLog = tickTime + 5
            log("动作读取失败 " .. tostring(c))
        end
    end
    local selectedView = requestedMode or tonumber(self[27]) or 0
    if selectedView ~= 1 and selectedView ~= 2 then selectedView = 0 end
    local showAvatar = false
    if ready then
        local ok, err = pcall(updateAim, pc, pawn, equipped)
        if not ok then
            log(err)
            resetAim()
        end
        local view = aim and 0 or selectedView
        showAvatar = updateCameraView(pc, pawn, world, {X=loc.X,Y=loc.Y,Z=loc.Z+lift},rot,view,crouch==1)
    end

    local firstPerson = selectedView == 0 and activeCamMode == 0
    local takingPhoto = aim or pawn["camera raised"] or pawn["camera being raised"]
    local mapMode,holdingMap=Atlas.tick(ipcDir,mapName,pawn,loc,ready,showBar,equipped==1,takingPhoto,firstPerson)
    local wf = io.open(localFile, "w")
    if wf then
        wf:write(string.format("%.0f|%s|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%d|%d|%d|%d|%d|%d\n",
            tickTime * 1000.0, mapName,
            loc.X, loc.Y, loc.Z + lift,
            rot.Pitch, rot.Yaw % 360, rot.Roll,
            vel.X, vel.Y, vel.Z,
            lastTpSeq, showBar and 1 or 0, wheelSteps, motionFlags(crouch,sprint,air,digging) + (holdingMap and 2 or 0),mapMode,selectedView))
        wf:close()
        sentHidden=false
    end

    local trails=showBar and not takingPhoto
    tickDust(trails)
    if not ready then hideHand() return end
    trackSteps(world,ownStride,loc.X,loc.Y,loc.Z+lift,
        trails and sprint==1 and crouch==0 and not air and localSpeed>220)

    local function updateSelf(f)
        local slot = tonumber(f[2]) or 2
        local showSelf = (tonumber(f[6]) or 1) == 1
        digging = digging and slot > 1 and not aim
        updateHand(pc,world,f,(activeCamMode == 0 and digging) and swingArc(swingAt) or 0)
        if showAvatar and (showSelf or requestedMode ~= nil) then
            local sd = {
                x = loc.X, y = loc.Y, z = loc.Z + lift, air = air, digging = digging,
                vx = vel.X, vy = vel.Y,
                pitch = rot.Pitch, yaw = rot.Yaw, speed = localSpeed,
                crouch = crouch, sprint = sprint,
                holdingMap = holdingMap,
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
                if not selfBody.skinLoaded and tickTime >= selfBody.nextSkinTry then
                    selfBody.nextSkinTry = tickTime + 0.5
                    tryApplyFullSkinTextures(world, selfBody, sd.skinHash, true)
                end
                if selfBody.skinLoaded and not selfBody.armPair and tickTime >= (selfBody.nextArmTry or 0) then
                    selfBody.nextArmTry=tickTime+1
                    applyArmPair(world,selfBody,skinsDir.."\\skin_"..tostring(sd.skinHash))
                end
                updateMinecraftBody(selfBody, sd, true, loc.X, loc.Y, dt, world)
            end
        elseif selfBody then
            destroyBody(selfBody)
            selfBody = nil
        end
    end

    local seen = {}
    for _,f in ipairs(pending) do
        if f[1] == "TP" and #f >= 6 then
            local seq = tonumber(f[2]) or 0
            if seq > lastTpSeq then
                lastTpSeq = seq
                local tx, ty, tz = tonumber(f[3]) or loc.X, tonumber(f[4]) or loc.Y, tonumber(f[5]) or loc.Z
                pcall(function()
                    pawn:K2_TeleportTo({ X = tx, Y = ty, Z = tz }, { Pitch = 0.0, Yaw = rot.Yaw, Roll = 0.0 })
                end)
                log("Teleported to teammate at " .. tx .. "," .. ty .. "," .. tz)
            end
        elseif f[1] == "PEER" and #f >= 29 and tonumber(f[29]) then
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
                holdingCamera = tonumber(f[32]) or 0, flags = tonumber(f[33])
            }

            local p = peers[id]
            if p and d.skinHash == 0 and p.skinHash ~= 0 and tickTime - (p.lastSkin or 0) < 1 then
                d.model, d.skinHash = p.model, p.skinHash
            end
            if not p or p.model ~= d.model or p.skinHash ~= d.skinHash or not isValidObj(p.parts.torso) then
                if p then destroyBody(p) end
                p = buildMinecraftBody(world, d, false)
                peers[id] = p
            end
            if p then
                p.lastSeen = tickTime
                if tonumber(f[29]) ~= 0 then p.lastSkin = tickTime end
                peerMotion(d, p, dt)
                local near=(d.x-loc.X)^2+(d.y-loc.Y)^2<2500^2
                trackSteps(world,p,d.x,d.y,d.z,
                    trails and near and d.sprint==1 and d.crouch==0 and not d.air and d.speed>220)
                if not p.skinLoaded and tickTime >= p.nextSkinTry then
                    p.nextSkinTry = tickTime + 0.5
                    tryApplyFullSkinTextures(world, p, d.skinHash, false)
                end
                updateMinecraftBody(p, d, false, loc.X, loc.Y, dt, world)
            end
        end
    end
    updateSelf(self)

    for id, p in pairs(peers) do
        if not seen[id] and tickTime - (p.lastSeen or 0) > 1.0 then
            destroyBody(p)
            peers[id] = nil
        end
    end
end

log("GhostLinkLushfoil UE5.6 Mod v2.5.3 loaded! IPC=" .. ipcDir)
local nextErrorLog = 0
local tickPending = false
LoopAsync(16, function()
    if tickPending then return false end
    tickPending = true
    ExecuteInGameThread(function()
        local ok, err = pcall(tickGameThread)
        tickPending = false
        if not ok and tickTime >= nextErrorLog then
            nextErrorLog = tickTime + 5
            log(err)
        end
    end)
    return false
end)

