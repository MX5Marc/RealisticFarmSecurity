-- Native building openings. Leave doors with custom controls, timed opening
-- hours or no identifiable physical panel to the building's own scripts.
RFS_DoorLocks={}
local D=RFS_DoorLocks
local function alive(n) return n and n~=0 and entityExists(n) end
local function objects(host)
    if host and not host.isDeleted and alive(host.rootNode) and host.spec_animatedObjects then
        return host.spec_animatedObjects.animatedObjects
    end
end
local function label(o,value,key)
    return value==key or value==g_i18n:getText(key,o.customEnvironment)
end
local function opening(o)
    local c=o.controls
    if not c or c.posAction~="ACTIVATE_HANDTOOL" or c.negAction then return false end
    return (label(o,c.posActionText,"action_openDoor") and label(o,c.negActionText,"action_closeDoor"))
        or (label(o,c.posActionText,"action_openGate") and label(o,c.negActionText,"action_closeGate"))
end
local function otherDoor(o)
    local c=o.controls
    if not c then return false end
    for _,key in ipairs({"action_openDoor","action_closeDoor","action_openGate","action_closeGate"}) do
        if label(o,c.posActionText,key) or label(o,c.negActionText,key) then return true end
    end
    return false
end
local function usable(o)
    return o.animation and not o.openingHours and o.isEnabled~=false and alive(o.triggerNode)
        and type(o.saveId)=="string" and o.saveId~="" and o.getCanBeTriggered and o.setDirection
end
local function atRest(o)
    return o.animation and o.animation.time==0 and o.animation.direction==0
end
local function panels(o)
    local result={}
    local a=o.animation
    if not a then return result end
    for _,part in ipairs(a.parts or {}) do
        if alive(part.node) then result[part.node]=true end
    end
    if alive(a.clipRootNode) then result[a.clipRootNode]=true end
    for _,roller in ipairs(o.rollingGateAnimations or {}) do
        for _,group in ipairs(roller.segmentsByLength or {}) do
            for _,segment in pairs(group.segments or {}) do
                if alive(segment.node) then result[segment.node]=true end
            end
        end
    end
    return result
end
local function belongs(node,roots)
    while node and node~=0 do
        if roots[node] then return true end
        node=getParent(node)
    end
    return false
end
local function overlap(left,right)
    for node in pairs(left) do if belongs(node,right) then return true end end
    for node in pairs(right) do if belongs(node,left) then return true end end
    return false
end
local function validHit(h)
    return h and alive(h.node) and h.ny and math.abs(h.ny)<.25 and h.nx and h.nz
        and getRigidBodyType(h.node)==RigidBodyType.KINEMATIC
end
local function owned(host,farm,x,z)
    return host:getOwnerFarmId()==farm and g_farmlandManager:getOwnerIdAtWorldPosition(x,z)==farm
end
local function proximity(o,h)
    local x,y,z=getWorldTranslation(o.triggerNode)
    return (x-h.x)^2+(z-h.z)^2,x,y,z
end
local function allow(o)
    local h=RFS.doorHooks[o]
    if h then return h.trigger.original(o) end
    return o:getCanBeTriggered()
end

-- Find the exact moving collider under the cursor. When more than one
-- sliding-door animation moves that leaf, pick the nearest distinct trigger.
local function hitTarget(h,farm)
    if not validHit(h) then return end
    local best,host,score,tie
    for _,b in ipairs(g_currentMission.placeableSystem.placeables) do
        local list=objects(b)
        if list and b:getUniqueId() and owned(b,farm,h.x,h.z) then
            for _,o in ipairs(list) do
                if opening(o) and usable(o) and belongs(h.node,panels(o)) then
                    local distance=proximity(o,h)
                    if not score or distance<score-.01 then
                        best,host,score,tie=o,b,distance,false
                    elseif math.abs(score-distance)<=.01 then tie=true end
                end
            end
        end
    end
    -- Native dependencies may inhibit activation while another bay is open.
    -- Respect them on installation, without discarding a saved lock on load.
    if not best or tie or not atRest(best) or RFS.secured[best] or not allow(best) then return end
    local _,tx,ty,tz=proximity(best,h)
    local length=math.sqrt(h.nx^2+h.nz^2)
    if length<.95 then return end
    local nx,nz=h.nx/length,h.nz/length
    return {host=host:getUniqueId(),farmId=farm,mode="locked",door=best.saveId,trigger=getName(best.triggerNode),
        tx=tx,ty=ty,tz=tz,panel=getName(h.node),x=h.x+.028*nx,y=h.y,z=h.z+.028*nz,nx=nx,nz=nz},best
end
function D.target(p,cast)
    local x,y,z,dx,dy,dz=p:getLookRay()
    if not x then return end
    local function hit(offset)
        return cast(x+dz*offset,y,z-dx*offset,dx,dy,dz,2.5)
    end
    local h=hit(0)
    if h then return hitTarget(h,p:getFarmId()) end
    -- The two closed leaves may have a narrow seam. Only accept two hits
    -- on the same controlled opening if the centre ray passes through.
    local a,left=hitTarget(hit(-.07),p:getFarmId())
    if a then
        local b,right=hitTarget(hit(.07),p:getFarmId())
        if b and left==right and math.abs(a.y-b.y)<.05 then return a end
    end
end
local function identity(o,a)
    if o.saveId~=a.door or not alive(o.triggerNode) or getName(o.triggerNode)~=a.trigger then return false end
    local x,y,z=getWorldTranslation(o.triggerNode)
    return (x-a.tx)^2+(y-a.ty)^2+(z-a.tz)^2<.05^2
end

-- A lock on a shared slider has to prevent every control that could
-- physically move one of its leaves. Hooks are shared across adjacent locks.
local function controllers(list,o,roots)
    local result={o}
    for _,part in ipairs(list) do
        if part~=o and overlap(roots,panels(part)) then
            if not opening(part) or not usable(part) or not atRest(part) then return end
            result[#result+1]=part
        end
    end
    return result
end
local function intact(h)
    return h and h.object.getCanBeTriggered==h.trigger.block and h.object.setDirection==h.move.block
end
function D.attach(d,cast,guard)
    local a=d.anchor
    local b=g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
    local list=objects(b)
    if not list or not a.tx or not a.ty or not a.tz or not a.panel or not owned(b,a.farmId,a.x,a.z) then return false end
    local o,index
    for i,part in ipairs(list) do
        if identity(part,a) then
            if o then return false end
            o,index=part,i
        end
    end
    if not o or not opening(o) or not usable(o) or not atRest(o) or RFS.secured[o] then return false end
    local roots=panels(o)
    -- Loose stock can press against an installed padlock during a reload.
    -- The original fitting and collection rays still test all obstructions.
    local h=cast(a.x+.08*a.nx,a.y,a.z+.08*a.nz,-a.nx,0,-a.nz,.17,CollisionFlag.BUILDING)
        or cast(a.x+.08*a.nx,a.y,a.z+.08*a.nz,-a.nx,0,-a.nz,.17)
    if not validHit(h) or getName(h.node)~=a.panel or not belongs(h.node,roots)
        or math.abs(h.distance-.108)>.035 or h.nx*a.nx+h.nz*a.nz<.94 then return false end
    local parts=controllers(list,o,roots)
    if not parts then return false end
    for _,part in ipairs(parts) do
        local holder=RFS.doorHooks[part]
        if holder and not intact(holder) then return false end
    end
    d.gate,d.doorIndex,d.panel,d.host,d.hooks=o,index,h.node,b,{}
    for _,part in ipairs(parts) do
        local holder=RFS.doorHooks[part]
        if not holder then
            holder={object=part,count=0,trigger=guard(part,"getCanBeTriggered"),move=guard(part,"setDirection")}
            RFS.doorHooks[part]=holder
        end
        holder.count=holder.count+1
        d.hooks[#d.hooks+1]=holder
    end
    RFS.secured[o]=d
    return true
end
function D.detach(d,release)
    RFS.secured[d.gate]=nil
    for _,h in ipairs(d.hooks) do
        h.count=h.count-1
        if h.count==0 then
            release(h.trigger)
            release(h.move)
            RFS.doorHooks[h.object]=nil
        end
    end
end
function D.valid(d)
    local o,a=d.gate,d.anchor
    local b=g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
    local list=objects(b)
    if not list or b~=d.host or list[d.doorIndex]~=o or not owned(b,d.farmId,a.x,a.z)
        or RFS.secured[o]~=d or not identity(o,a) or not alive(d.panel) then return false end
    for _,h in ipairs(d.hooks) do
        if not intact(h) or not atRest(h.object) or not usable(h.object) then return false end
    end
    return true
end
function D.hitPanel(d,node)
    return belongs(node,panels(d.gate))
end

-- Direct lock evidence is separate from native "door closed" state. An
-- adjacent control inhibited by shared leaves does not acquire its own lock.
local function snapshot(d)
    local a=d.anchor
    return {id=d.id,host=a.host,door=a.door,trigger=a.trigger,x=a.x,y=a.y,z=a.z,locked=true}
end
function D.publish(api,report,finish,valid)
    function api:getDoorLocks(farm)
        local r=report(farm)
        if not r.complete then return r end
        for _,d in pairs(RFS.secured) do
            if d.doorIndex and d.farmId==farm then
                if valid(d) then r.devices[#r.devices+1]=snapshot(d)
                else r.complete=false end
            end
        end
        return finish(r)
    end
    function api:getBuildingSecurity(farm,hostId)
        local r=report(farm)
        if not r.complete then return r end
        local b=type(hostId)=="string" and g_currentMission.placeableSystem:getPlaceableByUniqueId(hostId)
        local list=objects(b)
        if not list or b:getOwnerFarmId()~=farm then
            r.complete=false; r.status="unknown"; return r
        end
        r.host,r.openings,r.total,r.locked=hostId,{},0,0
        for _,o in ipairs(list) do
            if opening(o) then
                if not usable(o) or not next(panels(o)) then r.complete=false
                else
                    local x,y,z=getWorldTranslation(o.triggerNode)
                    local d=RFS.secured[o]
                    local row={door=o.saveId,trigger=getName(o.triggerNode),x=x,y=y,z=z,closed=atRest(o),locked=false}
                    if d then
                        if d.farmId==farm and valid(d) then
                            row.locked,row.lockId=true,d.id
                            r.locked=r.locked+1
                            r.devices[#r.devices+1]=snapshot(d)
                        else r.complete=false end
                    end
                    r.total=r.total+1
                    r.openings[r.total]=row
                end
            elseif otherDoor(o) then
                r.complete=false
            end
        end
        if r.total==0 then r.complete=false end
        if not r.complete then r.coverage="unknown"
        elseif r.locked==0 then r.coverage="none"
        elseif r.locked==r.total then r.coverage="all"
        else r.coverage="partial" end
        return finish(r)
    end
end
