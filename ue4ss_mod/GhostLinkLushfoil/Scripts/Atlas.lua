-- Local height survey. Each pass fills the gaps of the previous pass.
local A={}
local chart, blocked, large, hidden, failed
local color={R=0,G=0,B=0,A=0}
local function bind(key,action)
    if key then RegisterKeyBindAsync(key,{},function()
        ExecuteInGameThread(function() if not blocked then action() end end)
    end) end
end
blocked=true
bind(Key.N,function() large=not large;hidden=false end)
bind(Key.F9,function() hidden=not hidden;large=false end)
function A.reset()
    chart,large,failed,blocked=nil,false,false,true
end

local function bounds(loc)
    local x1,x2,y1,y2,z1,z2=loc.X,loc.X,loc.Y,loc.Y,loc.Z,loc.Z
    for _,kind in ipairs({"Landscape","LandscapeStreamingProxy","NavMeshBoundsVolume","PlayerStart"}) do
        for _,v in ipairs(FindAllOf(kind) or {}) do
            pcall(function()
                local p,e={},{}
                v:GetActorBounds(false,p,e,false)
                if e.X>500000 or e.Y>500000 or math.abs(p.X-loc.X)>600000 or math.abs(p.Y-loc.Y)>600000 then return end
                x1,x2=math.min(x1,p.X-e.X), math.max(x2,p.X+e.X)
                y1,y2=math.min(y1,p.Y-e.Y), math.max(y2,p.Y+e.Y)
                z1,z2=math.min(z1,p.Z-e.Z), math.max(z2,p.Z+e.Z)
            end)
        end
        if kind=="LandscapeStreamingProxy" and math.max(x2-x1,y2-y1)>12000 then break end
    end
    local span=math.max(x2-x1,y2-y1)
    if span<12000 then span=70000 end
    return (x1+x2)/2,(y1+y2)/2,span*1.04,z2+25000,z1-25000
end
local function surface(h)
    local c=h.HitObjectHandle.ReferenceObject:Get():GetFullName():lower()
    if c:find("water") or c:find("river") or c:find("ocean") or c:find("lake") then return 3 end
    if c:find("foliage") or c:find("tree") or c:find("bamboo") then return 2 end
    if c:find("landscape") then return 1 end
    if c:find("stair") or c:find("road") or c:find("path") or c:find("bridge") or c:find("trail") then return 4 end
    if c:find("rock") or c:find("cliff") or c:find("stone") then return 5 end
    if c:find("snow") or c:find("glacier") then return 6 end
    return 7
end
local function sample(pawn,m,i,j)
    local x=m.cx+((i+0.5)/128-0.5)*m.span
    local y=m.cy+((j+0.5)/128-0.5)*m.span
    local hit={}
    if not m.lib:LineTraceSingle(pawn,{X=x,Y=y,Z=m.top},{X=x,Y=y,Z=m.bottom},0,false,{},0,hit,true,color,color,0) then return "0" end
    local ok,kind=pcall(surface,hit)
    return tostring(math.floor(hit.ImpactPoint.Z/25)*10+(ok and kind or 1))
end
local function save(m)
    local f=io.open(m.path,"w")
    if not f then return end
    f:write(string.format("GL3|%d|%.1f|%.1f|%.1f\n",m.n,m.cx,m.cy,m.span))
    local step=128//m.n
    for i=0,m.n-1 do
        local row={}
        for j=0,m.n-1 do row[j+1]=m.grid[128*i*step+j*step] end
        f:write(table.concat(row,","),"\n")
    end
    f:write("END\n")
    f:close()
end
local function scan(dir,name,pawn,loc)
    if not chart then
        if not name:match("^[%w_%-]+$") then return end
        local path=dir.."\\terrain3_"..name..".txt"
        local prev=io.open(path,"r")
        if prev then
            local h=prev:read("*l") or ""
            local n,x,y,s=h:match("^GL3|(%d+)|([^|]+)|([^|]+)|(.+)$")
            n=tonumber(n)
            if (n==16 or n==32 or n==64 or n==128) and tonumber(x) and tonumber(y) and tonumber(s) then
                local cells,step,ok={},128//n,true
                for i=0,n-1 do
                    local row=prev:read("*l") or ""
                    local j=0
                    for code in row:gmatch("[^,]+") do
                        if not tonumber(code) then ok=false;break end
                        cells[step*(128*i+j)]=code
                        j=j+1
                    end
                    if j~=n then ok=false;break end
                end
                if ok and prev:read("*l")=="END" then
                    prev:close()
                    if n==128 then chart={done=true};return end
                    local _,_,_,top,bottom=bounds(loc)
                    chart={cx=tonumber(x),cy=tonumber(y),span=tonumber(s),top=top,bottom=bottom,path=path,
                      n=n*2,k=0,grid=cells,lib=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")}
                    return
                end
            end
            prev:close()
        end
        local x,y,s,top,bottom=bounds(loc)
        chart={cx=x,cy=y,span=s,top=top,bottom=bottom,path=path,n=16,k=0,grid={},
          lib=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")}
    end
    local m=chart
    if m.done then return end
    local begin=os.clock()
    for _=1,20 do
        local i,j=m.k//m.n,m.k%m.n
        local step=128//m.n
        local idx=step*(i*128+j)
        if not m.grid[idx] then m.grid[idx]=sample(pawn,m,i*step,j*step) end
        m.k=m.k+1
        if m.k==m.n*m.n then
            save(m)
            if m.n==128 then m.done=true;m.grid=nil;m.lib=nil else m.n=m.n*2;m.k=0 end
            return
        end
        if os.clock()-begin>=0.001 then break end
    end
end
function A.tick(dir,name,pawn,loc,ready,visible,equipped,photo,firstPerson)
    if not equipped then large,hidden=false,false end
    -- A view switch hides the reading overlay only. Keep the same held
    -- state for the local body and for observers, including across F5.
    local available=ready and equipped and visible and not photo
    blocked=not available or not firstPerson
    if ready and not failed and not photo then
        local ok,err=pcall(scan,dir,name,pawn,loc)
        if not ok then failed=true;print("[GhostLink] terrain "..tostring(err).."\n") end
    end
    local held=available and not hidden
    local mode=held and firstPerson and (large and 2 or 1) or 0
    return mode,held
end
return A
