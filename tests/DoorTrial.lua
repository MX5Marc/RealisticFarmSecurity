-- Private automation on an identified disposable MapUS copy only.
local q={phase="start",age=0,total=0,index=0,sites={}}
local function permitted(m)
    local info=m and m.missionInfo
    return info and info.savegameName=="RFS doors isolated 18" and info.mapId=="MapUS"
        and tonumber(info.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/door-trial/mods/",1,true)
end
local function log(fmt,...) Logging.info("[RFSQA] "..fmt,...) end
local function step(name) q.phase=name;q.age=0 end
local function aim(p,a)
    local x,y,z=p:getLookRay()
    local u,v,w=a.x-x,a.y-y,a.z-z
    local length=math.sqrt(u*u+v*v+w*w)
    local pitch,yaw=MathUtil.directionToPitchYaw(u/length,v/length,w/length)
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
end
local function site(m,id,index,name,nx,nz,offset)
    local host=assert(m.placeableSystem:getPlaceableByUniqueId("placeable4100000000000000000000000000000"..id),"missing host "..id)
    local objs=host.spec_animatedObjects.animatedObjects
    local o=assert(objs[index])
    local x,ty,z=getWorldTranslation(o.triggerNode)
    local _,baseY=getWorldTranslation(host.rootNode)
    log("%s %s %s trigger %.2f %.2f %.2f ground %.2f base %.2f owner %s land %s",name,o.saveId,getName(o.triggerNode),
        x,ty,z,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z),baseY,tostring(host:getOwnerFarmId()),tostring(g_farmlandManager:getOwnerIdAtWorldPosition(x,z)))
    q.sites[#q.sites+1]={name=name,host=host,obj=o,list=objs,x=x+nz*offset,y=baseY+1,z=z-nx*offset,nx=nx,nz=nz}
end
local function position(p,a)
    local x,z=a.x+1.48*a.nx,a.z+1.48*a.nz
    p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
    aim(p,a)
end
local function buy(s,p,kind)
    local item=assert(g_storeManager:getItemByXMLFilename(s.directory.."items/"..kind..".xml"))
    local b=BuyHandToolData.new()
    b:setStoreItem(item);b:setOwnerFarmId(p:getFarmId());b:setHolder(p);b:updatePrice()
    assert(b:isValid() and b.price>0,"price")
    step("loading")
    b:buy(function(_,o,state) q.bought=o;q.buyStatus=state;step("bought") end,q)
end
local function verify(m,p)
    local env=assert(_G.FS25_DM_RealisticFarmSecurity)
    local s,t,api=env.RFS,env.SecurityHandTool,env.RFS_SecurityAPI
    local farm=p:getFarmId()
    local a=q.sites[q.index]
    if q.phase=="start" then
        assert(s.ready and api:getCapabilities().doorLocks,"startup")
        q.reload=StartParams.getIsSet("rfsReplay")
        site(m,1,1,"hinged pair",0,1,-.24)
        site(m,2,2,"roller 2",0,1,.4)
        site(m,2,3,"roller 3",0,1,.4)
        site(m,3,1,"sliding",0,1,-.4)
        site(m,4,1,"west barn",1,0,.32)
        site(m,4,12,"pen A",0,1,.27)
        for _,v in ipairs(q.sites) do
            local r=api:getBuildingSecurity(farm,v.host:getUniqueId())
            log("Building %s coverage=%s count=%s locked=%s",v.name,tostring(r.coverage),tostring(r.total),tostring(r.locked))
        end
        if q.reload then
            for _,o in ipairs(p.carriedHandTools) do if o.rfs and o.rfs.kind=="remote" then q.remote=o end end
            assert(q.remote,"no controller")
            step("verify")
        else buy(s,p,"remote") end
    elseif q.phase=="bought" then
        assert(q.buyStatus==HandToolLoadingState.OK and q.bought:getHolder()==p,"purchase")
        if not q.remote then q.remote=q.bought;step("next")
        else
            p:setCurrentHandTool(q.bought,true)
            position(p,a)
            step("fit")
        end
    elseif q.phase=="next" then
        q.index=q.index+1
        if q.sites[q.index] then buy(s,p,"padlock")
        else step("verify") end
    elseif q.phase=="fit" then
        aim(p,a)
        if q.age<700 then return end
        assert(q.bought.actionEvents[InputAction.ACTIVATE_HANDTOOL_SECONDARY],"secondary event")
        t.activate(q.bought,nil,1)
        local d=s.units[q.bought]
        if not d or d.gate~=a.obj then
            local x,y,z,dx,dy,dz=p:getLookRay()
            log("Miss %s position %.3f %.3f %.3f dir %.2f %.2f %.2f mode %s",a.name,x,y,z,dx,dy,dz,tostring(a.obj.controls.posActionText))
            local h={}
            function h:hit(node,_,_,_,distance,nx,ny,nz)
                log("Hit %s parent %s body %s distance %.2f normal %.2f %.2f %.2f",getName(node),getName(getParent(node)),tostring(getRigidBodyType(node)),distance,nx,ny,nz)
                return true
            end
            raycastClosest(x,y,z,dx,dy,dz,4,"hit",h,CollisionFlag.BUILDING+CollisionFlag.DYNAMIC_OBJECT+CollisionFlag.STATIC_OBJECT+CollisionFlag.TERRAIN)
            q.failed=true
        else log("Fitted %s %s at %s",a.name,d.id,d.anchor.panel) end
        step("next")
    elseif q.phase=="verify" then
        local locks=api:getDoorLocks(farm)
        assert(not q.failed and locks.complete and #locks.devices==#q.sites,"lock count "..#locks.devices)
        assert(#api:getGateLocks(farm).devices==0 and #api:getDoorLocks(2).devices==0,"scope")
        for _,v in ipairs(q.sites) do
            local d=assert(s.secured[v.obj],"incorrect target "..v.name)
            assert(not v.obj:getCanBeTriggered(),"still usable")
            v.obj:setDirection(1)
            assert(v.obj.animation.direction==0,"still opens")
            log("Secured %s %s",v.name,d.id)
        end
        local function check(i,n,locked)
            local r=api:getBuildingSecurity(farm,q.sites[i].host:getUniqueId())
            assert(r.complete and r.total==n and r.locked==locked and r.coverage==(locked==n and "all" or "partial"),"building report "..i)
        end
        check(1,1,1);check(2,3,2);check(4,5,1);check(5,23,2)
        local slider=q.sites[4].list
        slider[2]:setDirection(1)
        assert(slider[2].animation.direction==0 and q.sites[2].list[1]:getCanBeTriggered()
            and q.sites[5].list[2]:getCanBeTriggered(),"linked and unrelated openings")
        if q.reload then
            assert(slider[3].animation.time==1,"open neighbouring bay lost")
            slider[3]:setDirection(-1)
            p:setCurrentHandTool(q.remote,true)
            q.index=1
            step("approach")
        else
            assert(slider[3]:getCanBeTriggered(),"independent slider blocked")
            slider[3]:setDirection(1)
            step("save")
        end
    elseif q.phase=="save" and q.age>4200 then
        assert(q.sites[4].list[3].animation.time==1,"separate bay did not open")
        assert(permitted(m) and m.missionInfo.supportsSaving~=false and not g_savegameController:getIsSaving()
            and not g_sleepManager:getIsSleeping(),"save guard")
        step("saved")
        m:saveSavegame(true)
    elseif q.phase=="saved" and q.age>2100 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK,"save failed")
        log("PASS doors six locks, grouped leaves, adjacent bay open and save")
        step("exit")
    elseif q.phase=="approach" then
        if not a then
            assert(#api:getDoorLocks(farm).devices==0)
            log("PASS doors reload with neighbour open, six collected and six opened")
            step("exit");return
        end
        position(p,a)
        step("unlock")
    elseif q.phase=="unlock" and q.age>700 then
        local d=assert(s.secured[a.obj])
        for _=1,#q.sites+1 do
            if q.remote.rfs.selected==d then break end
            t.nextDevice(q.remote,nil,1)
        end
        assert(q.remote.rfs.selected==d and q.remote.actionEvents[InputAction.ACTIVATE_HANDTOOL],"controller")
        t.activate(q.remote,nil,1)
        assert(d.tool:getHolder()==p and a.obj:getCanBeTriggered(),"collect "..a.name)
        a.obj:setDirection(1)
        step("opened")
    elseif q.phase=="opened" and q.age>550 then
        assert(a.obj.animation.time>0,"did not open")
        log("Collected and opened %s %.2f",a.name,a.obj.animation.time)
        q.index=q.index+1
        step("approach")
    end
end
function q:update(dt)
    local m=g_currentMission
    if not permitted(m) or not g_localPlayer or not m.isRunning or self.phase=="done" then return end
    self.total,self.age=self.total+dt,self.age+dt
    if self.phase=="exit" and not g_savegameController:getIsSaving() then
        step("done");log("EXIT isolated 18");doExit()
    elseif self.total>45000 then log("FAIL timeout %s",self.phase);step("exit")
    elseif self.total>4100 then
        local ok,err=pcall(verify,m,g_localPlayer)
        if not ok then log("FAIL %s %s",self.phase,tostring(err));step("exit") end
    end
end
addModEventListener(q)
