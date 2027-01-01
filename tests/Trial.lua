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
local function capture(name)
    local m=g_currentMission
    if guarded(m) and saveScreenshot then
        log("snapshot %s %s",name,tostring(saveScreenshot(m.missionInfo.savegameDirectory.."/RFS_"..name..".png")))
    end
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
        if t.replay and not t.items.lamp then
            local lampId,d=next(env.RFS.core.byId)
            assert(lampId and d and not next(env.RFS.core.byId,lampId),"exactly one restored light")
            assert(not d.tool:getHolder() and not d.tool:getShowInHandToolsOverview(),"restored lamp")
            assert(t.items.drill and t.items.ladder,"retained equipment")
            log("RESTORED fitted %s host=%s",lampId,d.anchor.host)
            assert(evidence(env,p,d).status=="verified","post-load lighting evidence")
            log("PASS commissioned reload")
            t.device=d
            local h=d.anchor
            local g=getTerrainHeightAtWorldPos(g_terrainNode,h.x+3*h.nx,0,h.z+3*h.nz)
            p:teleportTo(h.x+3*h.nx,g+.05,h.z+3*h.nz,true,true)
            face(p,h)
            step("approach")
            return
        end
        step(t.replay and "equip" or "buy")
    elseif t.phase=="approach" then
        local h=t.device.anchor
        local g=getTerrainHeightAtWorldPos(g_terrainNode,h.x+2*h.nx,0,h.z+2*h.nz)
        p:teleportTo(h.x+2*h.nx,g+.05,h.z+2*h.nz,true,true)
        face(p,h)
        step("view")
    elseif t.phase=="view" and t.age>18000 then
        local ladder=t.items.ladder
        if ladder.rfs.anchor then
            assert(ladder.rfs.mesh and not env.RFS_Climb.active,"restored ladder without controller")
            log("PASS ladder restored at foot, player free")
            local a=ladder.rfs.anchor
            t.h=a
            p:teleportTo(a.x+a.nx*3.2,a.y+.06,a.z+a.nz*3.2,true,true)
            p:setCurrentHandTool(t.items.drill,true)
            face(p,a)
            step("viewLadder")
        else
            findSites(m,p,env.RFS)
            p:setCurrentHandTool(ladder,true)
            step("ladderSite")
        end
    elseif t.phase=="viewLadder" and t.age>14000 then
        local a=t.h
        p:teleportTo(a.x+a.nx*.44,a.y+.06,a.z+a.nz*.44,true,true)
        p:setCurrentHandTool(t.items.ladder,true)
        face(p,a)
        step("downward")
    elseif t.phase=="downward" then
        local a=t.items.ladder.rfs.anchor
        local pitch,yaw=MathUtil.directionToPitchYaw(-a.nx*.6,-.8,-a.nz*.6)
        p.camera:setRotation(pitch,yaw,0)
        step("retrieve")
    elseif t.phase=="retrieve" then
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        assert(not t.items.ladder.rfs.anchor and not env.RFS_Climb.active,"pickup")
        log("PASS retrieved restored ladder")
        step("exit")
    elseif t.phase=="ladderSite" then
        t.attempt=(t.attempt or 0)+1
        local h=assert(t.sites[t.attempt],"no suitable ladder point")
        if (h.x-t.device.x)^2+(h.z-t.device.z)^2<.7 then return end
        t.h=h
        p:teleportTo(h.x+h.nx*1.33,h.ground+.06,h.z+h.nz*1.33,true,true)
        face(p,h)
        step("placeLadder")
    elseif t.phase=="placeLadder" then
        face(p,t.h)
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        local a=t.items.ladder.rfs.anchor
        if not a then step("ladderSite");return end
        log("PASS placed ladder %.3f %.3f %.3f",a.x,a.y,a.z)
        step("mount")
    elseif t.phase=="mount" then
        capture("ladder")
        env.SecurityHandTool.activate(t.items.ladder,nil,1)
        assert(env.RFS_Climb.active,"mount")
        t.bottom=select(2,p:getPosition())
        step("climbing")
    elseif t.phase=="climbing" then
        local height=select(2,p:getPosition())-t.bottom
        if height<1.3 then
            assert(t.age<5500,"did not rise, delta "..tostring(height))
            p.inputComponent:onInputMoveForward(nil,-1)
            return
        end
        log("PASS climb y delta=%.3f",height)
        t.raised=height
        p:setCurrentHandTool(t.items.drill,true)
        step("heldAbove")
    elseif t.phase=="heldAbove" then
        capture("drill")
        assert(p:getHeldHandTool()==t.items.drill and env.RFS_Climb.active and math.abs(select(2,p:getPosition())-t.bottom-t.raised)<.12,"supported")
        log("PASS held drill while supported")
        step("mountedSave")
    elseif t.phase=="mountedSave" then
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
        local h=select(2,p:getPosition())-t.bottom
        assert(math.abs(h)<.12,"descent y delta "..tostring(h))
        log("PASS dismounted y delta=%.3f",h)
        step("exit")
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
        if kinds[t.index] then step(t.replay and "equip" or "buy")
        elseif t.replay then step("reloaded")
        else step("save") end
    elseif t.phase=="save" and not g_savegameController:getIsSaving() then
        assert(guarded(m) and m.missionInfo.supportsSaving~=false)
        step("saved")
        m:saveSavegame(true)
    elseif t.phase=="saved" and t.age>3000 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK,"save")
        log("PASS saved")
        step("exit")
    elseif t.phase=="reloaded" then
        log("PASS reloaded")
        findSites(m,p,env.RFS)
        p:setCurrentHandTool(t.items.lamp,true)
        step("site")
    elseif t.phase=="site" then
        t.attempt=(t.attempt or 0)+1
        t.h=t.sites[t.attempt]
        local h=assert(t.h,"no suitable wall")
        p:teleportTo(h.x+h.nx*1.33,h.ground+.06,h.z+h.nz*1.33,true,true)
        face(p,h)
        step("aim")
    elseif t.phase=="aim" then
        face(p,t.h)
        local x,y,z,dx,dy,dz=p:getLookRay()
        log("aim %.3f %.3f %.3f dir %.2f %.2f %.2f",x,y,z,dx,dy,dz)
        env.SecurityHandTool.activate(t.items.lamp,nil,1)
        if not env.RFS.pending then step("site"); return end
        log("PASS provisional fitting at %s",t.h.host)
        env.SecurityHandTool.activate(t.items.lamp,nil,1)
        assert(not env.RFS.pending and t.items.lamp:getHolder()==p,"cancel")
        env.SecurityHandTool.activate(t.items.lamp,nil,1)
        assert(env.RFS.pending,"second fitting")
        p:setCurrentHandTool(t.items.drill,true)
        step("drilling")
    elseif t.phase=="drilling" then
        if t.age>2000 then
            assert(env.RFS.elapsed>0 and env.RFS.playing,"drilling started")
            env.SecurityHandTool.activate(t.items.drill,nil,0)
            step("cancel")
        else env.SecurityHandTool.activate(t.items.drill,nil,1) end
    elseif t.phase=="cancel" then
        assert(env.RFS.elapsed==0 and not env.RFS.playing and env.RFS.pending,"stop")
        log("PASS drill cancelled")
        step("complete")
    elseif t.phase=="complete" then
        if env.RFS.pending then
            assert(t.age<7200,"drill timeout")
            env.SecurityHandTool.activate(t.items.drill,nil,1)
            return
        end
        local lamp=t.items.lamp
        t.device=assert(env.RFS.core.byId[lamp:getUniqueId()],"registered")
        assert(not lamp:getHolder() and not p:getIsCarryingHandTool(lamp) and not lamp:getShowInHandToolsOverview(),"consumed")
        assert(p.carriedHandTools[p.currentHandToolIndex]==t.items.drill,"selection index")
        log("PASS fitted once %s",lamp:getUniqueId())
        m.environment:consoleCommandSetDayTime("23",true)
        step("night")
    elseif t.phase=="night" then
        local d=t.device
        assert(evidence(env,p,d).status=="verified","night evidence")
        p:teleportTo(d.x+d.nx*2.2,t.h.ground+.05,d.z+d.nz*2.2,true,true)
        step("beam")
    elseif t.phase=="beam" and t.age>1350 then
        local d=t.device
        log("PIR beam=%s LED=%s",tostring(getVisibility(d.beam)),tostring(getVisibility(d.led)))
        assert(getVisibility(d.beam) and getVisibility(d.led),"night motion")
        log("PASS motion")
        step("save")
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
