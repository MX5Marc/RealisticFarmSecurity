-- Runtime state belongs to one single-player mission. RFA is never required.
RFS={directory=g_currentModDirectory,name=g_currentModName}
local S=RFS
local V,G=RFS_Surveillance,RFS_GateLocks
local recover
local placements={lamp="position",camera="positionCamera",alarm="positionAlarm",meter="positionMeter"}
local function large(kind) return kind=="meter" or kind=="alarm" end
local staticMask=CollisionFlag.STATIC_OBJECT+CollisionFlag.BUILDING+CollisionFlag.TERRAIN+CollisionFlag.TREE+CollisionFlag.ROAD
local objectMask=staticMask+CollisionFlag.VEHICLE+CollisionFlag.DYNAMIC_OBJECT+CollisionFlag.TRAFFIC_VEHICLE
local function warn(key)
    g_currentMission:showBlinkingWarning(g_i18n:getText("rfs_"..key),2000)
end
local function exists(n) return n and n~=0 and entityExists(n) end
local function dispose(n) if exists(n) then delete(n) end end
local function dist2(a,x,y,z) return (a.x-x)^2+(a.y-y)^2+(a.z-z)^2 end
local ray={}
function ray:hit(node,x,y,z,distance,nx,ny,nz)
    self.result={node=node,x=x,y=y,z=z,distance=distance,nx=nx,ny=ny,nz=nz}
    return true
end
local function cast(x,y,z,dx,dy,dz,length,mask)
    ray.result=nil
    raycastClosest(x,y,z,dx,dy,dz,length,"hit",ray,mask or objectMask)
    return ray.result
end

local function owned(a)
    if a.host=="" then return false end
    local host=g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
    return host~=nil and host:getOwnerFarmId()==a.farmId and exists(host.rootNode)
        and g_farmlandManager:getOwnerIdAtWorldPosition(a.x,a.z)==a.farmId
end
local function wall(a,du,dv)
    local x,y,z=a.x+du*a.nz,a.y+dv,a.z-du*a.nx
    local h=cast(x+.18*a.nx,y,z+.18*a.nz,-a.nx,0,-a.nz,.24,staticMask)
    return h and h.node~=0 and math.abs(h.distance-.18)<.022 and h.nx and h.nz
        and h.nx*a.nx+h.nz*a.nz>.97 and getRigidBodyType(h.node)==RigidBodyType.STATIC
        and g_currentMission:getNodeObject(h.node)==g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
end
local function stable(a,meter)
    if not owned(a) or not wall(a,0,0) then return false end
    for side=-1,1,2 do
        if meter and (not wall(a,side*.104,.145) or not wall(a,side*.104,-.145)) then return false end
        if not wall(a,side*.117,.057) or not wall(a,side*.117,-.013) then return false end
    end
    return true
end
local function fits(a,meter)
    local free=true
    S.sensors:near(a.x,a.z,function(d)
        local spacing=(meter or large(d.kind)) and .39 or .31
        if dist2(d.anchor,a.x,a.y,a.z)<spacing^2 then free=false; return false end
    end)
    for _,d in pairs(S.monitors) do
        if dist2(d.anchor,a.x,a.y,a.z)<.39^2 then return false end
    end
    S.core:near(a.x,a.z,function(d)
        if dist2(d.anchor,a.x,a.y,a.z)<(meter and .39 or .31)^2 then free=false; return false end
    end)
    return free
end
local function aim(p,length)
    local x,y,z,dx,dy,dz=p:getLookRay()
    if x then return cast(x,y,z,dx,dy,dz,length) end
end
local function target(p,ladder,meter)
    local h=aim(p,ladder and 3.6 or 1.8)
    if not h or not h.ny or math.abs(h.ny)>.08 or getRigidBodyType(h.node)~=RigidBodyType.STATIC then return end
    local host=g_currentMission:getNodeObject(h.node)
    if not host or not host.getUniqueId or not host:getUniqueId() then return end
    local norm=math.sqrt(h.nx^2+h.nz^2)
    if norm<.99 then return end
    local a={x=h.x,y=h.y,z=h.z,nx=h.nx/norm,nz=h.nz/norm,host=host:getUniqueId(),farmId=p:getFarmId()}
    if stable(a,meter) and (ladder or fits(a,meter)) then return a end
end

local function model(o,a)
    local n=clone(o.graphicalNode,false,false,false)
    if not exists(n) then return end
    link(getRootNode(),n)
    setVisibility(n,true)
    if o.rfs.kind=="padlock" then
        local keeper=getChild(n,"keeper")
        if exists(keeper) then setVisibility(keeper,true) end
    end
    S.move(n,a)
    return n
end
function S.move(n,a)
    local angle=a.lean or 0
    local c,s=math.cos(angle),math.sin(angle)
    setTranslation(n,a.x,a.y,a.z)
    setDirection(n,a.nx*c,s,a.nz*c,-a.nx*s,c,-a.nz*s)
end
local function valid(d)
    if not exists(d.mesh) or d.tool.rfs.anchor~=d.anchor then return nil end
    return d.tool:getHolder()==nil and d.tool:getOwnerFarmId()==d.farmId and owned(d.anchor)
end
local function visible(d,x,y,z,actor,incident)
    if incident and not stable(d.anchor,large(d.kind)) then return nil end
    local dx,dy,dz=x-d.x,y-d.y,z-d.z
    local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
    if distance<.05 then return nil end
    local h=cast(d.x,d.y,d.z,dx/distance,dy/distance,dz/distance,distance-.02)
    if not h then return true end
    local object=g_currentMission:getNodeObject(h.node)
    if object and actor then
        if actor==object then return true end
        if actor.kind=="vehicle" and actor.uniqueId and g_currentMission.vehicleSystem:getVehicleByUniqueId(actor.uniqueId)==object then return true end
    end
    return false
end
local function device(o,a,n)
    return {id=o:getUniqueId(),farmId=a.farmId,anchor=a,tool=o,mesh=n,mode=a.mode,
        installedDay=a.day,installedTime=a.time,beam=getChild(n,"beam"),led=getChild(n,"ledOn"),
        x=a.x+.123*a.nx,y=a.y-.065,z=a.z+.123*a.nz,nx=a.nx,nz=a.nz}
end
local function register(o,a,n)
    if o.rfs.kind=="meter" then
        local d=RFS_WallMeter.create(o,a,n)
        if not d then return false end
        S.monitors[o]=d
        S.display=nil
    elseif o.rfs.kind~="lamp" then
        if not V.add(o,a,n,cast) then return false end
    else
        local d=device(o,a,n)
        if not exists(d.beam) or not exists(d.led) or not S.core:add(d) then return false end
    end
    o.rfs.anchor=a
    o.rfs.mesh=n
    S.registered[o]=true
    return true
end
-- Points in metres on each model. The lamp's outer bracket pivot stays
-- accessible beyond the housing. The other three use front cover screws.
local fixing={lamp={.128,.046,.089},meter={.094,-.113,.08946},
              camera={.031,-.049,.031,math.sin(math.rad(20))},alarm={.075,-.035,.092}}
local function restDrill()
    local n=S.workingDrill
    if n and exists(n) then
        setTranslation(n,0,0,0)
        setRotation(n,0,0,0)
    end
    S.workingDrill=nil
end
local function reachFixing(o,p,t)
    local n,root=o.graphicalNode,o.rootNode
    local f=fixing[t.tool.rfs.kind]
    -- Only the camera-held visual can reach independently of the hand.
    if not f or not p.camera or not p.camera.isFirstPerson or not exists(root) or not exists(n)
        or getParent(root)~=p.camera.pitchNode or getParent(n)~=root then
        restDrill()
        return
    end
    local tip=getChild(n,"tip")
    if not exists(tip) then restDrill(); return end
    if S.workingDrill and S.workingDrill~=n then restDrill() end
    S.workingDrill=n
    -- The inward bit axis reverses X and Z. Subtract the rotated tip
    -- from the contact point before transforming into the held root.
    local tx,ty,tz=getTranslation(tip)
    -- Approach the CCTV screw from below to clear the camera barrel.
    local sn=f[4] or 0
    local cs=math.sqrt(1-sn*sn)
    local x,y,z=localToLocal(t.mesh,root,f[1]+tx,f[2]-cs*ty-sn*tz,f[3]-sn*ty+cs*tz)
    local a,b,c=localDirectionToLocal(t.mesh,root,0,sn,-cs)
    local u,v,w=localDirectionToLocal(t.mesh,root,0,cs,sn)
    local k=math.min(S.elapsed/200,1)
    k=k*k*(3-2*k)
    setDirection(n,a,b,c,u,v,w)
    setTranslation(n,x*k,y*k,z*k)
end
local function stop()
    restDrill()
    if S.playing then stopSample(S.sample,0,0); S.playing=nil end
    S.elapsed=0
end
function S.clearPreview()
    dispose(S.preview)
    S.preview=nil
    S.aimed=nil
end
function S.cancel()
    stop()
    if S.pending then dispose(S.pending.mesh); S.pending=nil end
end
function S.unregister(o)
    V.remove(o)
    RFS_Climb.leave(o)
    if S.ladders then S.ladders[o]=nil end
    if exists(o.rfs.body) then
        removeFromPhysics(o.rfs.body)
        delete(o.rfs.body)
    end
    o.rfs.body=nil
    if S.pending and S.pending.tool==o then S.cancel() end
    if S.drill==o then stop(); S.drill=nil end
    if S.monitors and S.monitors[o] then S.monitors[o]=nil; S.display=nil end
    if o.rfs.kind=="lamp" and S.core and o:getUniqueId() then S.core:remove(o:getUniqueId()) end
    if S.registered then S.registered[o]=nil end
    if S.restore then S.restore[o]=nil end
    dispose(o.rfs.mesh)
    o.rfs.mesh=nil
    o.rfs.anchor=nil
end
function S.carried(o,p)
    return p and p==g_localPlayer and p:getFarmId()>0 and o and not o.isDeleted and o:getHolder()==p
        and p:getIsCarryingHandTool(o) and o:getCarryingPlayer()==p and o:getOwnerFarmId()==p:getFarmId()
        and g_currentMission.handToolSystem:getHandToolByUniqueId(o:getUniqueId())==o
end
local function usable(o,p)
    return S.ready and not g_gui:getIsGuiVisible() and not g_currentMission.isPlayerFrozen
        and S.carried(o,p) and p:getIsControlled() and not p:getIsInVehicle() and o:getIsHeld()
        and p:getHeldHandTool()==o and not g_savegameController:getIsSaving()
end

local function aligned(t,p)
    if not t or not S.carried(t.tool,p) or t.id~=t.tool:getUniqueId() or not exists(t.mesh) then return false end
    local a=t.anchor
    local h=aim(p,1.8)
    return h and dist2(a,h.x,h.y,h.z)<.145^2 and owned(a)
        and g_currentMission:getNodeObject(h.node)==g_currentMission.placeableSystem:getPlaceableByUniqueId(a.host)
end
local function install(t,p)
    local o,a=t.tool,t.anchor
    local kind=o.rfs.kind
    if kind=="lamp" then a.mode="automatic"
    elseif kind=="alarm" then a.mode="disarmed"
    elseif kind=="camera" then a.mode="online" end
    a.day=g_currentMission.environment.currentMonotonicDay
    a.time=g_currentMission.environment.dayTime
    -- Only detach the original purchase after its world model and hooks exist.
    if not register(o,a,t.mesh) then
        if S.pending==t then S.cancel() else dispose(t.mesh) end
        warn(kind=="padlock" and "gateHint" or "bad"); return
    end
    S.pending=nil
    stop()
    local previous=p.carriedHandTools[p.lastHandToolIndex]
    o:setHolder(nil,true)
    if o:getHolder()~=nil or p:getIsCarryingHandTool(o) then
        S.unregister(o); warn("bad"); return
    end
    -- onDropHandTool removes a tool without updating indexes of later tools.
    p.currentHandToolIndex=table.find(p.carriedHandTools,p:getHeldHandTool(true)) or 0
    p.lastHandToolIndex=previous and table.find(p.carriedHandTools,previous) or 0
    warn(a.door and "doorDone" or kind=="lamp" and "done" or kind.."Done")
end
local function commit(t,p)
    local wide=large(t.tool.rfs.kind)
    if not aligned(t,p) or not usable(S.drill,p) or not stable(t.anchor,wide) or not fits(t.anchor,wide) then
        S.cancel(); warn("bad"); return
    end
    install(t,p)
end

function S.press(o,cycle)
    local p=g_localPlayer
    if not usable(o,p) then return end
    if o.rfs.kind=="remote" then V.action(o,p,cycle,recover,cast,warn); return end
    if o.rfs.kind=="ladder" then S.ladderPress(o,p); return end
    if S.pending then S.cancel(); return end
    if o.rfs.kind=="padlock" then
        local a=G.target(p,cast)
        local n=a and model(o,a)
        if n then install({tool=o,anchor=a,mesh=n},p) else warn("gateHint") end
        return
    end
    local a=target(p,false,large(o.rfs.kind))
    if not a then warn("bad"); return end
    S.clearPreview()
    local n=model(o,a)
    if n then
        S.pending={tool=o,id=o:getUniqueId(),anchor=a,mesh=n}
        warn("next")
    end
end
function S.release(o)
    if S.edit and S.edit.drill==o then S.edit=nil end
    if S.view and S.view.tool==o then V.close() end
    if S.drill==o then stop(); S.drill=nil end
    S.clearPreview()
end
local function held(o,p,dt)
    local r=o.rfs
    -- Nearby door triggers can own an input on the frame a tool is equipped.
    if (r.kind=="drill" or r.kind=="remote") and o.actionEvents and (not o.actionEvents[InputAction.ACTIVATE_HANDTOOL]
        or not o.actionEvents[InputAction.ACTIVATE_HANDTOOL_SECONDARY]) and S.core.time>=(r.retryAt or 0) then
        r.retryAt=S.core.time+350
        o:registerActionEvents()
    end
    if r.kind=="drill" then
        S.drill=o
        local t=S.pending
        if not r.pressed or not aligned(t,p) then
            if r.pressed and not S.rejected then warn("aim") end
            S.rejected=r.pressed
            stop()
            return
        end
        S.rejected=false
        if S.elapsed==0 and S.sample then playSample(S.sample,1,.55,0,0,0); S.playing=true end
        S.elapsed=S.elapsed+math.min(dt,100)
        reachFixing(o,p,t)
        if S.elapsed>=4200 then
            commit(t,p)
            S.rejected=true
        end
    elseif r.kind=="remote" then
        local key=V.label(o,p)
        if r.action and r.label~=key then
            g_inputBinding:setActionEventText(r.action,g_i18n:getText("rfs_"..key))
            r.label=key
        end
    elseif placements[r.kind] or r.kind=="ladder" then
        if S.previewDue>S.core.time then return end
        S.previewDue=S.core.time+90
        local ladder=r.kind=="ladder"
        local key=ladder and "place" or placements[r.kind]
        local a
        if ladder and r.anchor then key=RFS_Climb.action(p)
        elseif not ladder and S.pending then key="cancel"
        else
            a=target(p,ladder,large(r.kind))
            if ladder and a then a=S.ladderSite(a,p) end
            if not a then key="bad" end
        end
        if a then
            if not S.preview then S.preview=model(o,a) else S.move(S.preview,a) end
        else S.clearPreview() end
        if r.action and r.label~=key then
            g_inputBinding:setActionEventText(r.action,g_i18n:getText("rfs_"..key))
            r.label=key
        end
    end
end

-- Lean with the actual standoff face on the wall. Do not move a player as a
-- side effect of deployment. The purchase remains the handle for retrieval.
local lean=math.rad(14)
local offset=3.35*math.sin(lean)+.088*math.cos(lean)
function S.ladderSite(hit,p)
    local x,z=hit.x+hit.nx*offset,hit.z+hit.nz*offset
    local function ground(sign)
        local h=cast(x+sign*.219*hit.nz,hit.y+1,z-sign*.219*hit.nx,0,-1,0,5)
        if h and h.ny and h.ny>.97 and (h.node==g_currentMission.terrainRootNode or
            getRigidBodyType(h.node)==RigidBodyType.STATIC) then return h.y end
    end
    local l,r=ground(-1),ground(1)
    if not l or not r or math.abs(l-r)>.035 or g_farmlandManager:getOwnerIdAtWorldPosition(x,z)~=hit.farmId then return end
    local y=math.max(l,r)
    if p then
        local _,footY=p:getPosition()
        if math.abs(footY-y)>.2 then return end
    end
    local a={x=x,y=y,z=z,host=hit.host,farmId=hit.farmId,nx=hit.nx,nz=hit.nz,lean=lean}
    if p and not RFS_Climb.clearOf(a,p) then return end
    hit.y=y+3.35*math.cos(lean)-.088*math.sin(lean)
    for side=-1,1,2 do
        if not wall(hit,side*.219,0) then return end
        local sx,sz=x+side*.22*hit.nz,z-side*.22*hit.nx
        if cast(sx,y+.07,sz,-hit.nx*math.sin(lean),math.cos(lean),-hit.nz*math.sin(lean),3.32) then return end
    end
    for side=-1,1 do
        local sx,sz=x+RFS_Climb.standoff*hit.nx+side*.26*hit.nz,z+RFS_Climb.standoff*hit.nz-side*.26*hit.nx
        if cast(sx,y+.12,sz,-hit.nx*math.sin(lean),math.cos(lean),-hit.nz*math.sin(lean),2.25)
            or cast(sx,y+.12,sz,0,1,0,1.8) then return end
    end
    for o in pairs(S.registered) do
        if o.rfs.kind=="ladder" and dist2(o.rfs.anchor,x,y,z)<2.25 then return end
    end
    return a
end
-- Mounted only in the world. Inventory and previews share the original
-- graphics and never load this body. Its group is outside the wall/PIR rays.
local function deployLadder(o,a)
    local file=loadI3DFile(S.directory.."models/ladderBody.i3d",false,false,false)
    if not exists(file) then return false end
    local body=getChild(file,"ladderBody")
    if not exists(body) or getRigidBodyType(body)~=RigidBodyType.STATIC
        or getCollisionFilterGroup(body)~=CollisionFlag.DEFAULT or getCollisionFilterMask(body)~=CollisionFlag.PLAYER then
        delete(file)
        return false
    end
    local mesh=model(o,a)
    if not mesh then delete(file); return false end
    link(mesh,body)
    delete(file)
    addToPhysics(body)
    local r=o.rfs
    r.anchor,r.mesh,r.body=a,mesh,body
    S.registered[o],S.ladders[o]=true,true
    setVisibility(o.graphicalNode,false)
    return true
end
function S.ladderPress(o,p)
    local r=o.rfs
    if RFS_Climb.active then
        if RFS_Climb.action(p)=="leave" then RFS_Climb.leave()
        else warn("descend") end
        return
    end
    if r.anchor then
        local x,y,z=p:getPosition()
        if dist2(r.anchor,x,y,z)>3.24 or math.abs(y-r.anchor.y)>.35 or p.mover.isOnLadder then warn("near"); return end
        if RFS_Climb.action(p)=="climb" then
            if RFS_Climb.start(o,p) then warn("descend") else warn("near") end
            return
        end
        S.unregister(o)
        setVisibility(o.graphicalNode,true)
    else
        local h=target(p,true)
        local a=h and S.ladderSite(h,p)
        if not a then warn("bad"); return end
        S.clearPreview()
        if not deployLadder(o,a) then warn("body"); return end
        warn("placed")
    end
end

recover=function(o,p)
    S.unregister(o)
    setVisibility(o.graphicalNode,true)
    if not o:getHolder() then
        if p and p:getFarmId()==o:getOwnerFarmId() and p:getCanPickupHandTool(o) then o:setHolder(p,true)
        else Logging.info("[RFS] Fitting returned to the Hand Tools menu. Free inventory space to collect it.") end
    end
    return true
end
local function restore(o,p)
    local r=o.rfs
    local a=r.anchor
    if not a then return true end
    if r.kind=="padlock" then
        local n=a.host~="" and not o:getHolder() and model(o,a)
        if n and register(o,a,n) then return true end
        dispose(n)
        return recover(o,p)
    end
    if not owned(a) then return recover(o,p) end
    if placements[r.kind] then
        local meter=large(r.kind)
        if o:getHolder() or not stable(a,meter) or not fits(a,meter) then return recover(o,p) end
        local n=model(o,a)
        if n and register(o,a,n) then return true end
        dispose(n)
        return recover(o,p)
    elseif r.kind=="ladder" then
        local h={x=a.x-offset*a.nx,y=a.y+1.5,z=a.z-offset*a.nz,nx=a.nx,nz=a.nz,host=a.host,farmId=a.farmId}
        local site=S.ladderSite(h)
        if not site or math.abs(site.y-a.y)>.04 then return recover(o,p) end
        if o:getHolder()~=p or not RFS_Climb.clearOf(site,p) or not deployLadder(o,site) then return recover(o,p) end
        return true
    end
    return recover(o,p)
end

local function lights(self,p,dark)
    local core=self.core
    local x,y,z=p:getPosition()
    local vehicle=p:getCurrentVehicle()
    if vehicle and exists(vehicle.rootNode) then x,y,z=getWorldTranslation(vehicle.rootNode) end
    if dark then core:sample(vehicle or p,x,y+1,z) end
    local selected,nearby={},{}
    for _,d in pairs(core.active) do
        local v=dist2(d,x,y,z)
        if v<90^2 then
            selected[d]=false
            nearby[#nearby+1]={d=d,v=v}
        end
    end
    table.sort(nearby,function(a,b) return a.v<b.v end)
    for i=1,math.min(8,#nearby) do selected[nearby[i].d]=true end
    for d in pairs(self.shown) do
        if selected[d]==nil and exists(d.mesh) then setVisibility(d.led,false); setVisibility(d.beam,false) end
    end
    for d,beam in pairs(selected) do
        if self.shown[d]~=beam then setVisibility(d.led,true); setVisibility(d.beam,beam) end
    end
    self.shown=selected
end

-- A wall fitting is a visual clone. Test aim against its housing, then cast
-- to the housing itself so a wall or vehicle in front blocks inspection.
local function inspectedFitting(core,p,range)
    local x,y,z,dx,dy,dz=p:getLookRay()
    if not x then return end
    local farm=p:getFarmId()
    local best,miss,depth,bx,by,bz
    local function inspect(d)
        if d.farmId~=farm then return end
        local a=d.anchor
        local u,v,w=a.x+.07*a.nx-x,a.y-y,a.z+.07*a.nz-z
        local along=u*dx+v*dy+w*dz
        local range2=u*u+v*v+w*w
        if along<=0 or range2>(range or 8)^2 or u*a.nx+w*a.nz>=0 then return end
        local offset=range2-along*along
        if offset<=.18^2 and (not best or offset<miss or (offset==miss and along<depth)) and valid(d) then
            best,miss,depth,bx,by,bz=d,offset,along,u,v,w
        end
    end
    if next(core.byId) then core:near(x,z,inspect) end
    if next(S.sensors.byId) then S.sensors:near(x,z,inspect) end
    for _,d in pairs(S.monitors) do inspect(d) end
    if best then
        local length=math.sqrt(bx*bx+by*by+bz*bz)
        if length>.02 and not cast(x,y,z,bx/length,by/length,bz/length,length-.01) then return best end
    end
end

-- Dialogs close before calling us. Recheck the original drill, fitting,
-- player, sightline and mounting surface before accepting either operation.
function S.service(o)
    local p=g_localPlayer
    if not usable(o,p) or o.rfs.kind~="drill" or o.rfs.pressed then return end
    if S.pending then warn("aim"); return end
    local d=inspectedFitting(S.core,p,1.8)
    if not d then warn("serviceAim"); return end
    local tool=d.tool
    local r=tool.rfs
    local edit={drill=o}
    S.edit=edit
    local function accept(confirmed)
        if S.edit~=edit then return false end
        S.edit=nil
        if not confirmed or S.mission~=g_currentMission or not usable(o,p) then return false end
        if S.pending or not S.registered[tool] or tool.isDeleted
            or S.mission.handToolSystem:getHandToolByUniqueId(tool:getUniqueId())~=tool
            or inspectedFitting(S.core,p,1.8)~=d or not stable(d.anchor,large(r.kind)) then
            warn("changed")
            return false
        end
        return true
    end
    local function text(key) return g_i18n:getText("rfs_"..key) end
    local title=r.deviceName or text(r.kind)
    local function collect()
        YesNoDialog.show(function(confirmed)
            if accept(confirmed) then
                recover(tool,p)
                warn(tool:getHolder()==p and "collected" or "menu")
            end
        end,nil,text("confirmRemove"),title)
    end
    if r.kind=="camera" or r.kind=="alarm" then
        OptionDialog.show(function(choice)
            if S.edit~=edit then return end
            if choice==1 then
                TextInputDialog.show(function(value,confirmed)
                    if accept(confirmed) then r.deviceName=V.cleanName(value) end
                end,nil,r.deviceName or "",text("namePrompt"),text("rename"),24,g_i18n:getText("button_change"),nil,nil,true)
            elseif choice==2 then collect()
            else S.edit=nil end
        end,text("service"),title,{text("rename"),text("remove")},1)
    else collect() end
end

local function readingLines(r)
    if not r then return {g_i18n:getText("rfs_noMeter")} end
    local key=not r.connected and "rfs_powerOff" or r.isOn and "rfs_powerOn" or "rfs_powerIdle"
    local seconds=math.floor(r.onMs/1000)
    local small=r.kWh<1
    return {
        string.format(g_i18n:getText(key),r.currentW),
        string.format(g_i18n:getText("rfs_energy"),small and r.kWh*1000 or r.kWh,small and "Wh" or "kWh"),
        string.format(g_i18n:getText("rfs_litTime"),math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
    }
end

local function showReading(self,m,p,sleeping)
    local h,core=m.hud,self.core
    local d
    if self.ready and not sleeping and not m.paused and not m.isPlayerFrozen
        and p:getIsControlled() and not p:getIsInVehicle() and not g_gui:getIsGuiVisible()
        and h and h.isVisible and h.inputHelp:getVisible() and not h:getIsFading()
        and not h.ingameMessage:getVisible() and h.fadeFollowDelay<=0 then
        local o=p:getHeldHandTool()
        if o and o.rfs and o.rfs.kind=="remote" and usable(o,p) then V.show(m,p,o); return end
        if next(core.byId) or next(self.monitors) or next(self.sensors.byId) then d=inspectedFitting(core,p) end
    end
    if not d then self.reading=nil; return end
    if d.kind=="camera" or d.kind=="alarm" then V.show(m,p,nil,d); return end
    if d.isMeter then
        self.reading=nil
        if self.display and self.display.farm==d.farmId and self.display.lines then
            for _,line in ipairs(self.display.lines) do m:addExtraPrintText(line) end
        end
        return
    end
    local cache=self.reading
    local on=core.active[d.id]~=nil
    if not cache or cache.device~=d or cache.on~=on or cache.period~=core.meter.period or core.time>=cache.due then
        self.reading={device=d,on=on,period=core.meter.period,due=core.time+150,
            lines=readingLines(core.meter:readLamp(m.environment,d))}
    end
    for _,line in ipairs(self.reading.lines) do m:addExtraPrintText(line) end
end

function S:onPause(paused)
    if paused then
        V.close()
        if self.sirenOn then stopSample(self.siren,0,0); self.sirenOn=nil end
        RFS_Climb.resetApproach()
        stop()
        if self.drill then self.drill.rfs.pressed=false end
    end
end
function S:onTeleport(p)
    if p==g_localPlayer then self.edit=nil; V.close(); self.sensors.last=nil; RFS_Climb.leave(); S.cancel(); S.clearPreview() end
end
function S:loadMap()
    local mission=g_currentMission
    self.mission=mission
    self.ready=false
    self.restore={}
    self.registered={}
    self.monitors,self.display={},nil
    self.ladders={}
    self.shown={}
    self.elapsed,self.nextScan,self.previewDue,self.nextCheck=0,0,0,0
    local core
    local function clock()
        if S.ready and S.core==core and mission==g_currentMission and mission.isRunning then return mission.environment end
    end
    core=RFS_Coverage.new(clock,valid,visible,RFS_Electricity.new())
    self.core=core
    RFS_SecurityAPI=core:facade()
    V.load(clock,valid,visible,RFS_SecurityAPI)
    self.sample=createSample("RFS_fitting")
    loadSample(self.sample,self.directory.."sounds/drill_install.ogg",false)
    g_messageCenter:subscribe(MessageType.PAUSE,self.onPause,self)
    g_messageCenter:subscribe(MessageType.PLAYER_PRE_TELEPORT,self.onTeleport,self)
    Logging.info("[RFS] Farm Security 1.0.0.5 loaded, API v1 with optional RFA monitoring")
end
function S:update(dt)
    RFS_Climb.check()
    local p=g_localPlayer
    local m=g_currentMission
    if not p or self.mission~=m or not m.isRunning or m.missionDynamicInfo.isMultiplayer then return end
    local core=self.core
    local meter=core.meter
    if not meter.loaded then meter:load(m.missionInfo) end
    local sleeping=g_sleepManager:getIsSleeping()
    -- Stop a hold before the first accelerated sleep frame or a clock jump.
    if sleeping or meter:isJump(m.environment,dt*m:getEffectiveTimeScale()) then
        V.interrupt()
        core:advance(0,false)
    end
    meter:advance(m.environment)
    if core.time>=self.nextCheck then
        self.nextCheck=core.time+1000
        for o in pairs(self.restore) do if restore(o,p) then self.restore[o]=nil end end
        for o in pairs(self.registered) do
            local a=o.rfs.anchor
            if o.rfs.kind=="padlock" then
                if not V.valid(self.units[o]) then recover(o,p) end
            elseif not exists(o.rfs.mesh) or not owned(a) or o:getOwnerFarmId()~=a.farmId
                or (o.rfs.kind~="ladder" and o:getHolder()~=nil)
                or (o.rfs.kind=="ladder" and (o:getHolder()~=p or not exists(o.rfs.body))) then
                recover(o,p)
            elseif o.rfs.kind=="lamp" then
                local id=o:getUniqueId()
                local d=core.byId[id]
                if d and d.mode=="automatic" then meter:set(id,d.farmId,core.active[id]~=nil)
                else meter:set(id,a.farmId,nil) end
            end
        end
        self.ready=next(self.restore)==nil
    end
    if self.ready and RFS_Climb.approachLadder(p,self.ladders,dt) then warn("descend") end
    if self.pending and (not S.carried(self.pending.tool,p) or not owned(self.pending.anchor) or p:getIsInVehicle()) then S.cancel() end
    local o=p:getHeldHandTool()
    if o and o.rfs and usable(o,p) and not sleeping then held(o,p,dt)
    else o=nil; stop(); S.clearPreview() end
    local dark=not sleeping and m.environment.isSunOn==false
    core:advance(dt,dark)
    V.update(p,sleeping,o)
    if core.time>=self.nextScan or (not dark and next(self.shown)) then
        self.nextScan=core.time+300
        if dark or next(self.shown) then lights(self,p,dark) end
    end
    RFS_WallMeter.update(self,m,p,sleeping,valid)
    showReading(self,m,p,sleeping)
end
function S:deleteMap()
    self.edit=nil
    V.interrupt()
    if self.siren then delete(self.siren); self.siren=nil end
    self.reading=nil
    g_messageCenter:unsubscribeAll(self)
    RFS_Climb.leave()
    self.ready=false
    S.clearPreview()
    S.cancel()
    if self.sample then delete(self.sample); self.sample=nil end
    for o in pairs(self.registered) do S.unregister(o) end
    self.drill,self.core,self.mission=nil,nil,nil
    self.monitors,self.display={},nil
    self.shown,self.restore={},{}
    RFS_SecurityAPI=nil
end
local function saveElectricity(info)
    local m=S.mission
    if m and m==g_currentMission and m.missionInfo==info and S.core and not m.missionDynamicInfo.isMultiplayer then
        S.core.meter:save(info)
    end
end
FSCareerMissionInfo.saveToXMLFile=Utils.appendedFunction(FSCareerMissionInfo.saveToXMLFile,saveElectricity)
addModEventListener(S)
