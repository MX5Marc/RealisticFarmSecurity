-- Isolated observer, never included in the player package.
local q={age=0,total=0,phase="start",tools={},rows={},index=0}
local function permitted(m)
    local i=m and m.missionInfo
    return i and i.savegameName=="RFS surveillance isolated 18" and i.mapId=="MapUS"
        and tonumber(i.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/surveillance-trial/mods/",1,true)
end
local function log(f,...) Logging.info("[RFSQA] "..f,...) end
local function step(name) q.phase=name;q.age=0 end
local function aim(p,a)
    local x,y,z=p:getLookRay()
    local u,v,w=a.x-x,a.y-y,a.z-z
    local length=math.sqrt(u*u+v*v+w*w)
    local pitch,yaw=MathUtil.directionToPitchYaw(u/length,v/length,w/length)
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
end
local function position(p,a)
    local x,z=a.x+1.36*a.nx,a.z+1.36*a.nz
    p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
    aim(p,a)
end
local function selectDevice(t,kind)
    local r=q.tools.remote
    for _=1,4 do
        local d=r.rfs.selected
        if d and d.kind==kind then return d end
        t.nextDevice(r,nil,1)
    end
    error("cannot select "..kind)
end
local function verify(m,p)
    local env=assert(_G.FS25_DM_RealisticFarmSecurity)
    local s,t,api=env.RFS,env.SecurityHandTool,env.RFS_SecurityAPI
    local farm=p:getFarmId()
    local rows=q.rows
    q.rows={}
    local function press(kind) t.activate(assert(q.tools[kind]),nil,1) end
    if q.phase=="start" then
        assert(api:getCapabilities().liveCCTV and s.ready,"startup")
        local _,d=next(s.core.byId)
        q.wall=assert(d).anchor
        for _,o in ipairs(p.carriedHandTools) do if o.rfs then q.tools[o.rfs.kind]=o end end
        q.reload=StartParams.getIsSet("rfsReplay")
        for _,h in ipairs(m.placeableSystem.placeables) do
            if h.spec_newFence and h:getFence() then
                for _,g in ipairs(h:getFence():getSegments()) do
                    local x,y,z=g:getStartPos()
                    if g.animatedObjects and math.abs(x+724)<.2 then
                        log("Gate %s host=%s start %.2f %.2f %.2f land=%s",g:getId(),h:getUniqueId(),x,y,z,tostring(g:getOwnerFarmId()))
                        if math.abs(z-113)<.2 then
                            q.gate=g
                            q.site={x=x,y=y+1,z=z+1.11,nx=1,nz=0}
                        else q.other=g end
                    end
                end
            end
        end
        assert(q.gate and q.other,"missing native gates")
        local h=m.hud.inputHelp
        q.help,q.original=h,h.drawExtraText
        h.drawExtraText=function(self,x,y,text)
            local result=q.original(self,x,y,text)
            q.rows[#q.rows+1]=text
            return result
        end
        if q.reload then
            assert(#api:getGateLocks(farm).devices==1,"lost padlock")
            for o,d in pairs(s.units) do
                q.tools[d.kind]=o
                log("Restored %s %s %s",d.kind,d.id,d.anchor.mode)
            end
            assert(q.tools.camera and q.tools.alarm.rfs.anchor.mode=="armed" and not next(s.ringing),"armed restore")
            p:setCurrentHandTool(q.tools.remote,true)
            position(p,q.site)
            step("locked")
        else step("buy") end
    elseif q.phase=="buy" then
        q.index=q.index+1
        q.kind=({"camera","alarm","remote","padlock"})[q.index]
        if not q.kind then q.kind="camera"; q.attempt=0; step("site");return end
        local item=assert(g_storeManager:getItemByXMLFilename(s.directory.."items/"..q.kind..".xml"))
        local b=BuyHandToolData.new()
        b:setStoreItem(item);b:setOwnerFarmId(farm);b:setHolder(p);b:updatePrice()
        assert(b:isValid() and b.price>0,"price")
        q.balance,q.price=m:getMoney(farm),b.price
        step("loading")
        b:buy(function(_,o,state) q.tools[q.kind]=o;q.state=state;step("bought") end,q)
    elseif q.phase=="bought" then
        assert(q.state==HandToolLoadingState.OK and q.tools[q.kind]:getHolder()==p,"purchase")
        log("Bought %s cost %.2f",q.kind,q.balance-m:getMoney(farm))
        assert(math.abs(q.balance-m:getMoney(farm)-q.price)<.1,"charge")
        step("buy")
    elseif q.phase=="site" then
        p:setCurrentHandTool(q.tools[q.kind],true)
        q.attempt=q.attempt+1
        local offset=assert(({.82,-.82,1.32,-1.32,1.85,-1.85})[q.attempt],"no wall")
        local a=q.wall
        q.a={x=a.x+offset*a.nz,y=a.y-1.45,z=a.z-offset*a.nx,nx=a.nx,nz=a.nz}
        position(p,q.a)
        step("aim")
    elseif q.phase=="aim" then
        aim(p,q.a)
        if q.age>700 then
            press(q.kind)
            if not s.pending then step("site");return end
            q.a=s.pending.anchor
            p:setCurrentHandTool(q.tools.drill,true)
            step("drill")
        end
    elseif q.phase=="drill" then
        aim(p,q.a)
        if s.pending then
            assert(q.age<8000,"drill time")
            press("drill");return
        end
        t.activate(q.tools.drill,nil,0)
        local d=assert(s.units[q.tools[q.kind]],"missing fitting")
        log("Drilled %s %s mode=%s",d.kind,d.id,d.anchor.mode)
        if q.kind=="camera" then q.kind="alarm";step("site")
        else
            p:setCurrentHandTool(q.tools.padlock,true)
            position(p,q.site);step("lock")
        end
    elseif q.phase=="lock" then
        aim(p,q.site)
        if q.age<1000 then return end
        assert(q.tools.padlock.rfs.action,"padlock input")
        press("padlock")
        assert(#api:getGateLocks(farm).devices==1,"lock")
        p:setCurrentHandTool(q.tools.remote,true)
        step("locked")
    elseif q.phase=="locked" and q.age>800 then
        local events=q.tools.remote.actionEvents
        assert(events[InputAction.ACTIVATE_HANDTOOL] and events[InputAction.ACTIVATE_HANDTOOL_SECONDARY],"controller actions")
        local a=q.gate.animatedObjects[1]
        assert(not a:getCanBeTriggered() and q.other.animatedObjects[1]:getCanBeTriggered(),"gate scope")
        a:setDirection(1)
        assert(a.animation.direction==0,"gate moved")
        local r=api:getElectricitySummary(farm)
        log("Locked one gate only. Native open blocked. Loads=%d W=%.1f",r.connectedCount,r.currentW)
        assert(r.connectedCount==3 and (r.currentW==6.5 or r.currentW==56))
        if q.reload and saveScreenshot then
            log("Gate screenshot %s",tostring(saveScreenshot(m.missionInfo.savegameDirectory.."/RFS_gate.png")))
        end
        step("switch")
    elseif q.phase=="switch" and q.age>250 then
        selectDevice(t,"camera")
        q.previous=g_cameraManager:getActiveCamera()
        press("remote")
        assert(s.view,"no CCTV")
        step("view")
    elseif q.phase=="open" and q.age>800 then
        local a=q.gate.animatedObjects[1].animation
        assert(a.time>0 and #api:getGateLocks(farm).devices==0,"gate did not open")
        log("PASS surveillance restored three devices, controller retrieved lock, gate opened %.2f",a.time)
        step("exit")
    elseif q.phase=="view" and q.age>900 then
        assert(s.view and g_cameraManager:getActiveCamera()==s.view.node,"camera lost")
        local x,y,z=localDirectionToWorld(s.view.node,0,0,-1)
        local d=s.view.device
        log("Live camera %.3f %.3f %.3f F1 [%s]",x,y,z,table.concat(rows," | "))
        assert(y<-.2 and x*d.nx+z*d.nz>.9 and rows[1] and rows[1]:find("Live"),"live direction or F1")
        if q.reload and saveScreenshot then
            log("Live screenshot %s",tostring(saveScreenshot(m.missionInfo.savegameDirectory.."/RFS_live.png")))
        end
        step("return")
    elseif q.phase=="return" and q.age>350 then
        press("remote")
        assert(not s.view and g_cameraManager:getActiveCamera()==q.previous,"view restore")
        if q.reload then
            local a=q.gate.animatedObjects[1]
            selectDevice(t,"padlock")
            press("remote")
            assert(q.tools.padlock:getHolder()==p and a:getCanBeTriggered(),"collect")
            a:setDirection(1)
            step("open")
            return
        end
        local alarm=selectDevice(t,"alarm")
        position(p,alarm.anchor)
        q.alarm=alarm
        press("remote")
        assert(alarm.anchor.mode=="armed")
        step("armed")
    elseif q.phase=="armed" then
        assert(not next(s.ringing),"early alarm")
        if q.age<10400 then return end
        local x,y,z=p:getPosition()
        p.mover:setPosition(x-.55,y,z,true)
        step("motion")
    elseif q.phase=="motion" then
        if not s.sirenOn or not getVisibility(q.alarm.led) then assert(q.age<2400,"no siren or strobe");return end
        local d=q.alarm
        local x,y,z=p:getPosition()
        local evidence=api:getSurveillanceAtPosition(farm,x,y+1,z)
        log("Alarm flash and siren sample playing=%s proof=%s",tostring(isSamplePlaying(s.siren)),evidence.status)
        assert(isSamplePlaying(s.siren) and evidence.status=="verified","sound or coverage")
        press("remote")
        assert(not s.sirenOn and not getVisibility(d.led) and d.anchor.mode=="disarmed")
        press("remote")
        assert(d.anchor.mode=="armed")
        assert(permitted(m) and m.missionInfo.supportsSaving~=false and not g_savegameController:getIsSaving()
            and not g_sleepManager:getIsSleeping(),"save guard")
        step("saved")
        m:saveSavegame(true)
    elseif q.phase=="saved" and q.age>2400 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK,"save failed")
        log("PASS surveillance purchase drill live CCTV alarm silence lock and save")
        step("exit")
    end
end
function q:update(dt)
    local m=g_currentMission
    if not permitted(m) or not g_localPlayer or not m.isRunning or self.phase=="done" then return end
    self.total=self.total+dt
    self.age=self.age+dt
    if self.phase=="exit" and not g_savegameController:getIsSaving() then
        if self.help then self.help.drawExtraText=self.original end
        step("done");log("EXIT isolated 18");doExit()
    elseif self.total>56000 then log("FAIL timeout %s",self.phase);step("exit")
    elseif self.total>4100 then
        local ok,err=pcall(verify,m,g_localPlayer)
        if not ok then log("FAIL %s %s",self.phase,tostring(err));step("exit") end
    end
end
addModEventListener(q)
