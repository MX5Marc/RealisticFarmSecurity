-- A padlock belongs to one closed native FenceGate. Maps can merge multiple
-- fences of the same style into a shared placeable. Check the land per span.
RFS_GateLocks={}
local G=RFS_GateLocks

local function matches(g,a)
    if not g.animatedObjects or not g.metadata or not g.metadata.gate or not g.getIsReversed
        or not g.root or not entityExists(g.root) or g.rootHidden or g.needsSaving==false then return false end
    local x,y,z=g:getStartPos()
    local u,v,w=g:getEndPos()
    if not x or not u or not a.sx or not a.sz or not a.ex or not a.ez then return false end
    return g:getId()==a.gate and (g:getIsReversed() and 1 or 0)==a.reverse
        and math.abs(x-a.sx)<.01 and math.abs(z-a.sz)<.01 and math.abs(u-a.ex)<.01 and math.abs(w-a.ez)<.01
        and math.abs((y+v)/2+1-a.y)<.1
end
local function owned(g,a)
    local x,_,z=g:getStartPos()
    local u,_,w=g:getEndPos()
    local farm=a.farmId
    return g_farmlandManager:getOwnerIdAtWorldPosition(x,z)==farm
        and g_farmlandManager:getOwnerIdAtWorldPosition(u,w)==farm
        and g_farmlandManager:getIsOwnedByFarmAlongLine(farm,x,z,u,w)
end
local function closed(g)
    if #g.animatedObjects==0 then return false end
    for _,part in ipairs(g.animatedObjects) do
        local anim=part.animation
        if not anim or anim.time~=0 or anim.direction~=0 or not part.setDirection or not part.getCanBeTriggered
            or (part.aiBlockingRegion and part.aiBlockingRegion.openedStateAnimTime~=1) then return false end
    end
    return true
end
local function fenceOf(host)
    if host and host.spec_newFence and host.getFence then return host:getFence() end
end
local function locate(a)
    local host=g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
    local fence=fenceOf(host)
    if not fence then return end
    local found
    for _,g in ipairs(fence:getSegments()) do
        if matches(g,a) then
            if found then return end
            found=g
        end
    end
    if found and owned(found,a) and closed(found) then return found end
end
local function site(g,host,p)
    if not g.animatedObjects or not g.metadata or not g.metadata.gate or not g.getIsReversed then return end
    local x,y,z=g:getStartPos()
    local u,v,w=g:getEndPos()
    if not x or not u then return end
    local px,py,pz=p:getPosition()
    local cx,cy,cz=(x+u)/2,(y+v)/2+1,(z+w)/2
    local len=math.sqrt((u-x)^2+(w-z)^2)
    if len<.5 or (cx-px)^2+(cz-pz)^2>2.5^2 or math.abs(cy-py-1)>1 then return end
    local nx,nz=(w-z)/len,(x-u)/len
    if nx*(px-cx)+nz*(pz-cz)<0 then nx,nz=-nx,-nz end
    return {host=host:getUniqueId(),gate=g:getId(),reverse=g:getIsReversed() and 1 or 0,
        sx=x,sz=z,ex=u,ez=w,nx=nx,nz=nz,x=cx+.07*nx,y=cy,z=cz+.07*nz,farmId=p:getFarmId(),mode="locked"}
end
function G.reachable(d,p,cast,aim)
    local a=d.anchor
    local x,y,z,dx,dy,dz=p:getLookRay()
    if not x then return false end
    local u,v,w=a.x-x,a.y-y,a.z-z
    local distance=math.sqrt(u*u+v*v+w*w)
    if distance>2.65 or distance<.05 or (aim and (u*dx+v*dy+w*dz)<distance*.81) then return false end
    local h=cast(x,y,z,u/distance,v/distance,w/distance,distance-.025)
    if not h then return true end
    if d.doorIndex then return RFS_DoorLocks.hitPanel(d,h.node) end
    local node=h.node
    while node and node~=0 do
        if node==d.gate.root then return true end
        node=getParent(node)
    end
    return false
end
function G.target(p,cast)
    -- Only on the fitting action, never on each frame.
    local door=RFS_DoorLocks.target(p,cast)
    if door then return door end
    local found
    for _,host in ipairs(g_currentMission.placeableSystem.placeables) do
        local fence=fenceOf(host)
        if fence and host:getUniqueId() then
            for _,g in ipairs(fence:getSegments()) do
                local a=site(g,host,p)
                if a and matches(g,a) and owned(g,a) and closed(g) and not RFS.secured[g]
                    and G.reachable({anchor=a,gate=g},p,cast,true) then
                    if found then return end
                    found=a
                end
            end
        end
    end
    return found
end

-- Interpose on this gate's leaves only. If a later mod wraps our function,
-- the retained closure becomes a pass-through when the padlock comes off.
local function guard(part,key)
    local old=part[key]
    local hook={part=part,key=key,original=old,active=true}
    hook.block=function(self,...)
        if hook.active then return false end
        return old(self,...)
    end
    part[key]=hook.block
    return hook
end
function G.attach(d,cast)
    local a=d.anchor
    if a.door then return RFS_DoorLocks.attach(d,cast,guard) end
    local g=locate(a)
    if not g or RFS.secured[g] then return false end
    local x,_,z=g:getStartPos()
    local u,_,w=g:getEndPos()
    local len=math.sqrt((u-x)^2+(w-z)^2)
    if len<.5 or math.abs(a.nx*(u-x)+a.nz*(w-z))>.01
        or math.abs(a.x-(x+u)/2-.07*a.nx)>.02 or math.abs(a.z-(z+w)/2-.07*a.nz)>.02 then return false end
    d.gate,d.hooks=g,{}
    for _,part in ipairs(g.animatedObjects) do
        d.hooks[#d.hooks+1]=guard(part,"getCanBeTriggered")
        d.hooks[#d.hooks+1]=guard(part,"setDirection")
    end
    RFS.secured[g]=d
    return true
end
function G.valid(d)
    if d.doorIndex then return RFS_DoorLocks.valid(d) end
    local g,a=d.gate,d.anchor
    if not g or not matches(g,a) or not closed(g) or not owned(g,a)
        or #g.animatedObjects*2~=#d.hooks or RFS.secured[g]~=d then return false end
    local host=g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
    if not fenceOf(host) or fenceOf(host)~=g.fence then return false end
    for i,hook in ipairs(d.hooks) do
        if g.animatedObjects[math.ceil(i/2)]~=hook.part or hook.part[hook.key]~=hook.block then return false end
    end
    return true
end
local function release(hook)
    hook.active=false
    if hook.part[hook.key]==hook.block then hook.part[hook.key]=hook.original end
end
function G.detach(d)
    if d.doorIndex then RFS_DoorLocks.detach(d,release); return end
    RFS.secured[d.gate]=nil
    for _,hook in ipairs(d.hooks) do release(hook) end
end
