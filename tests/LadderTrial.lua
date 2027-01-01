-- Separate observer. This file is never in the user ZIP.
local t={phase="start",age=0,total=0,index=1,items={}}
local id="FS25_DM_RealisticFarmSecurity"
local function log(fmt,...) Logging.info("[RFSQA] "..fmt,...) end
local function guarded(m)
    local info=m and m.missionInfo
    return info and info.savegameName=="RFS isolated 18" and info.mapId=="MapUS"
        and tonumber(info.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and m.missionDynamicInfo and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/trial/mods/",1,true)
end
local kinds={"lamp","drill","ladder"}
local function step(stage) t.phase=stage; t.age=0; log("stage %s",stage) end
local probe={}
function probe:hit(node,x,y,z,dist,nx,ny,nz)
    if ny and math.abs(ny)<.06 and getRigidBodyType(node)==RigidBodyType.STATIC
        and g_currentMission:getNodeObject(node)==self.host then
        self.hitPoint={x=x,y=y,z=z,nx=nx,nz=nz,host=self.host:getUniqueId(),farmId=g_localPlayer:getFarmId()}
    end
    return true
end
local function findSites(m,p,S)
    t.sites={}
    for _,host in ipairs(m.placeableSystem.placeables) do
        local uid=host:getUniqueId() or ""
        if host:getOwnerFarmId()==p:getFarmId() and
            (uid:find("garage01") or uid:find("stable01") or uid:find("farmShedSmallOld")) then
            local x,y,z=getWorldTranslation(host.rootNode)
            probe.host=host
            for i=0,3 do
                local nx,_,nz=localDirectionToWorld(host.rootNode,math.sin(i*math.pi*.5),0,math.cos(i*math.pi*.5))
                for _,j in ipairs({-3,3,5,-5,0,7,-7}) do
                    probe.hitPoint=nil
                    raycastClosest(x+nx*23+nz*j,y+1.65,z+nz*23-nx*j,-nx,0,-nz,23,"hit",probe,CollisionFlag.STATIC_OBJECT+CollisionFlag.BUILDING)
                    local h=probe.hitPoint
                    if h and g_farmlandManager:getOwnerIdAtWorldPosition(h.x,h.z)==p:getFarmId() then
                        local ground=getTerrainHeightAtWorldPos(g_terrainNode,h.x+h.nx*1.33,0,h.z+h.nz*1.33)
                        if math.abs(h.y-ground-1.65)<.55 then
                            h.ground=ground
                            local candidate={x=h.x,y=h.y,z=h.z,nx=h.nx,nz=h.nz,host=uid,farmId=h.farmId}
                            if S.ladderSite(candidate) then table.insert(t.sites,1,h)
                            else table.insert(t.sites,h) end
                        end
                    end
                end
            end
            log("building %s centre %.2f %.2f %.2f cumulative candidates=%d",uid,x,y,z,#t.sites)
        end
    end
end
local function face(p,h)
    local pitch,yaw=MathUtil.directionToPitchYaw(-h.nx,0,-h.nz)
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
end
local function evidence(env,p,d)
    local r=env.RFS_SecurityAPI:getSecurityEvidence(p:getFarmId(),
        {kind="equipment",uniqueId="fixture",x=d.x+d.nx*1.3,y=d.y,z=d.z+d.nz*1.3})
    log("EVIDENCE status=%s devices=%d night=%s",r.status,#r.devices,tostring(not r.isSunOn))
    return r
end
local function position(p,a)
    local x,y,z=p:getPosition()
    return (x-a.x)*a.nx+(z-a.z)*a.nz,(x-a.x)*a.nz-(z-a.z)*a.nx,y-a.y
end
local function approach(p,a,side,phase)
    p:teleportTo(a.x+a.nx*1.6+a.nz*side,a.y+.05,a.z+a.nz*1.6-a.nx*side,true,true)
    face(p,a)
    t.motion=nil
    step(phase)
end
local function drive(p,a,direction)
    if not t.motion then
        t.motion=t.total
        local distance,side,height=position(p,a)
        log("start %s depth=%.3f side=%.3f h=%.3f",t.phase,distance,side,height)
        assert(distance>1.35,"approach too close")
    end
    p.inputComponent:onInputMoveForward(nil,direction)
    return t.total-t.motion
end
local function verify()
    local m,p=g_currentMission,g_localPlayer
    local env=_G[id]
    local kind=kinds[t.index]
    if t.phase=="start" then
        assert(g_modIsLoaded[id] and env,"standalone mod")
        local api=rawget(env,"RFS_SecurityAPI")
        assert(api and api:getApiVersion()==1,"api")
        local result=api:getSecurityEvidence(p:getFarmId(),{kind="vehicle",uniqueId="fixture",x=0,y=80,z=0})
        log("API empty status=%s",tostring(result.status))
        assert(result.status=="none","empty reference point")
        for _,o in ipairs(p.carriedHandTools) do
            if o.rfs then
                assert(t.items[o.rfs.kind]==nil,"duplicate")
                t.items[o.rfs.kind]=o
                log("RELOAD %s %s",o.rfs.kind,o:getUniqueId())
            end
        end
        t.replay=StartParams.getIsSet("rfsReplay")
        assert(t.replay==(next(t.items)~=nil),"unexpected reload inventory")
        if t.replay then
            assert(not t.items.lamp,"commissioned lamp incorrectly returned to inventory")
            local lampId,d=next(env.RFS.core.byId)
            assert(lampId and d and not next(env.RFS.core.byId,lampId),"exactly one restored light")
            assert(not d.tool:getHolder() and not d.tool:getShowInHandToolsOverview(),"restored lamp")
            assert(t.items.drill and t.items.ladder,"retained equipment")
            log("RESTORED fitted %s host=%s",lampId,d.anchor.host)
            assert(evidence(env,p,d).status=="verified","post-load lighting evidence")
            log("PASS commissioned reload")
            t.device=d
            assert(t.items.ladder.rfs.anchor and not env.RFS_Climb.active,"restore ladder without mount")
            log("PASS free player, restored ladder")
            step("inspectBody")
            return
        end
        step("buy")
    elseif t.phase=="ladderSite" then
        t.attempt=(t.attempt or 0)+1
        local h=assert(t.sites[t.attempt],"no suitable ladder point")
        t.h=h
        p:teleportTo(h.x+h.nx*2.35,h.ground+.06,h.z+h.nz*2.35,true,true)
        face(p,h)
        step("placeLadder")
    elseif t.phase=="placeLadder" then
        face(p,t.h)
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        local a=t.items.ladder.rfs.anchor
        if not a then step("ladderSite");return end
        log("PASS placed ladder %.3f %.3f %.3f",a.x,a.y,a.z)
        step("inspectBody")
    elseif t.phase=="inspectBody" then
        local r=t.items.ladder.rfs
        assert(r.anchor and r.body and entityExists(r.body) and getIsAddedToPhysics(r.body),"body missing")
        local group,mask=getCollisionFilter(r.body)
        local px,py,pz=getWorldTranslation(r.body)
        local a=r.anchor
        log("physics body=%.3f %.3f %.3f group=%d mask=%d",px,py,pz,group,mask)
        assert(group==CollisionFlag.DEFAULT and mask==CollisionFlag.PLAYER and math.abs(px-a.x)+math.abs(py-a.y)+math.abs(pz-a.z)<.01,"filter/foot")
        t.a,t.body=a,r.body
        p:setCurrentHandTool(t.items.drill,true)
        approach(p,a,.222,"rail")
    elseif t.phase=="rail" then
        local front,side,h=position(p,t.a)
        assert(not env.RFS_Climb.active and math.abs(h)<.18,"rail pulled onto ladder")
        assert(front>.2,"passed through rail "..tostring(front))
        if t.motion and t.total-t.motion>=1500 then
            log("rail depth=%.3f side=%.3f h=%.3f",front,side,h)
            assert(front<.55 and math.abs(side-.222)<.07,"no rail contact")
            log("PASS rail blocked forward movement without climbing")
            p:setCurrentHandTool(t.items.ladder,true)
            step("manual")
            return
        end
        drive(p,t.a,-1)
    elseif t.phase=="manual" then
        face(p,t.a)
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        assert(env.RFS_Climb.active,"manual Activate mount")
        log("PASS manual mount")
        step("manualBack")
    elseif t.phase=="manualBack" then
        if env.RFS_Climb.active then
            assert(t.age<2300,"manual step off")
            p.inputComponent:onInputMoveForward(nil,1)
            return
        end
        p:setCurrentHandTool(t.items.drill,true)
        approach(p,t.a,0,"centre")
    elseif t.phase=="centre" then
        local front,side,h=position(p,t.a)
        if env.RFS_Climb.active and not t.attached then
            t.attached=true
            assert(p:getHeldHandTool()==t.items.drill,"drill missing")
            log("PASS walk-on with drill depth=%.3f side=%.3f h=%.3f",front,side,h)
        end
        if h>=1.28 then
            assert(t.attached and env.RFS_Climb.active and front<.31,"ascent unconfirmed")
            log("PASS automatic ascent %.3f m depth=%.3f",h,front)
            t.raised=h
            step("heldAbove")
            return
        end
        if t.age>5200 then
            local i=p.inputComponent
            log("input fwd=%s right=%s world=%s/%s grounded=%s",tostring(i.lastMoveForward),tostring(i.lastMoveRight),tostring(i.lastWorldDirectionX),tostring(i.lastWorldDirectionZ),tostring(p.mover.isGrounded))
            error(string.format("ascent failed %.3f %.3f %.3f",front,side,h))
        end
        drive(p,t.a,-1)
    elseif t.phase=="heldAbove" then
        assert(env.RFS_Climb.active and math.abs(select(3,position(p,t.a))-t.raised)<.1,"lost support")
        if t.replay then step("descending"); return end
        p:setCurrentHandTool(t.items.lamp,true)
        face(p,t.a)
        step("fit")
    elseif t.phase=="fit" then
        face(p,t.a)
        env.SecurityHandTool.activate(t.items.lamp,nil,1)
        assert(env.RFS.pending and env.RFS_Climb.active,"fitting on ladder")
        log("PASS provisional fitting %.3f m above feet",env.RFS.pending.anchor.y-t.a.y)
        p:setCurrentHandTool(t.items.drill,true)
        step("complete")
    elseif t.phase=="complete" then
        assert(env.RFS_Climb.active,"fell while drilling")
        if env.RFS.pending then
            assert(t.age<7000,"drill timeout")
            env.SecurityHandTool.activate(t.items.drill,nil,1)
            return
        end
        t.device=assert(env.RFS.core.byId[t.items.lamp:getUniqueId()],"registered lamp")
        log("PASS installed from ladder at %.3f m",t.device.anchor.y-t.a.y)
        m.environment:consoleCommandSetDayTime("23",true)
        step("mountedSave")
    elseif t.phase=="mountedSave" then
        assert(evidence(env,p,t.device).status=="verified","night coverage")
        assert(guarded(m) and not g_savegameController:getIsSaving() and not g_sleepManager:getIsSleeping() and m.missionInfo.supportsSaving~=false)
        step("waitSave")
        m:saveSavegame(true)
    elseif t.phase=="waitSave" and t.age>2500 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK and env.RFS_Climb.active,"mounted save")
        log("PASS mounted save")
        step("descending")
    elseif t.phase=="descending" then
        if env.RFS_Climb.active then
            assert(t.age<5200,"descent timeout")
            p.inputComponent:onInputMoveForward(nil,1)
            return
        end
        local front,side,h=position(p,t.a)
        assert(math.abs(h)<.12 and front>.26,"unsafe descent")
        log("PASS dismounted height=%.3f depth=%.3f",h,front)
        p:setCurrentHandTool(t.items.ladder,true)
        local pitch,yaw=MathUtil.directionToPitchYaw(-t.a.nx*.6,-.8,-t.a.nz*.6)
        p.camera:setRotation(pitch,yaw,0)
        step("retrieve")
    elseif t.phase=="retrieve" then
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        assert(not t.items.ladder.rfs.anchor and not env.RFS_Climb.active and not entityExists(t.body),"pickup")
        p:setCurrentHandTool(t.items.drill,true)
        log("PASS retrieved ladder")
        approach(p,t.a,.222,"clear")
    elseif t.phase=="clear" then
        local front,side,h=position(p,t.a)
        assert(not env.RFS_Climb.active and math.abs(h)<.18,"unexpected mount")
        if front<-.13 then
            log("PASS walked past former rail depth=%.3f side=%.3f",front,side)
            step("exit");return
        end
        assert(t.age<3200,"ghost collision")
        drive(p,t.a,-1)
    elseif t.phase=="buy" then
        local item=g_storeManager:getItemByXMLFilename((env.RFS.directory.."items/"..kind..".xml"):lower())
        assert(item,"missing store item "..kind)
        local b=BuyHandToolData.new()
        b:setStoreItem(item)
        b:setOwnerFarmId(p:getFarmId())
        b:setHolder(p)
        b:updatePrice()
        assert(b:isValid() and b.price>0,"invalid price")
        t.price,t.balance=b.price,m:getMoney(p:getFarmId())
        step("loading")
        b:buy(function(_,obj,state)
            t.items[kind]=obj
            t.state=state
            step("collect")
        end,t)
    elseif t.phase=="collect" then
        local o=t.items[kind]
        assert(t.state==HandToolLoadingState.OK and o and o:getHolder()==p,"pickup "..kind)
        local delta=t.balance-m:getMoney(p:getFarmId())
        log("BUY %s paid=%.2f expected=%.2f",kind,delta,t.price)
        assert(math.abs(delta-t.price)<.1,"price")
        step("equip")
    elseif t.phase=="equip" then
        local o=t.items[kind]
        assert(o and o:getCarryingPlayer()==p and p:getIsCarryingHandTool(o) and o:getOwnerFarmId()==p:getFarmId(),"holder")
        assert(m.handToolSystem:getHandToolByUniqueId(o:getUniqueId())==o,"uniqueId")
        p:setCurrentHandTool(o,true)
        step("inspect")
    elseif t.phase=="inspect" then
        local o=t.items[kind]
        assert(p:getHeldHandTool()==o and o:getIsHeld() and o.rfs.held and o.rfs.kind==kind,"held")
        assert(o.rfs.action and o.actionEvents[InputAction.ACTIVATE_HANDTOOL],"native action")
        assert(entityExists(o.graphicalNode) and getVisibility(o.rootNode),"graphics")
        log("PASS equipped %s id=%s mass=%.1f action=%s",kind,o:getUniqueId(),o.mass,tostring(o.rfs.action))
        p:setCurrentHandTool(nil,true)
        assert(not o:getIsHeld() and not o.rfs.held,"deselect")
        t.index=t.index+1
        if kinds[t.index] then step("buy")
        else
            findSites(m,p,env.RFS)
            p:setCurrentHandTool(t.items.ladder,true)
            step("ladderSite")
        end
    end
end
function t:update(dt)
    local m=g_currentMission
    if not m or not g_localPlayer or not m.isRunning or not guarded(m) or self.phase=="end" then return end
    self.age=self.age+dt; self.total=self.total+dt
    if self.phase=="exit" then
        if self.age>2100 and not g_savegameController:getIsSaving() then
            self.phase="end"; log("EXIT isolated 18"); doExit()
        end
    elseif self.total>85000 then log("FAIL timeout"); step("exit")
    elseif self.age>(self.phase=="start" and 3500 or 650) then
        local ok,err=pcall(verify)
        if not ok then log("FAIL %s",tostring(err)); step("exit") end
    end
end
addModEventListener(t)
