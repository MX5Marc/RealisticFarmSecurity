-- Private three-mod integration observer. Only active in the named copied fixture.
local q={age=0,total=0,phase="start",rows={}}
local sid="FS25_DM_RealisticFarmSecurity"
local probe="FS25_DM_SecurityTrial"
local function permitted(m)
    local i=m and m.missionInfo
    return i and i.savegameName=="RFA wall meter isolated 18" and i.mapId=="MapUS"
        and tonumber(i.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/utilities-trial/mods/",1,true)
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
local function verify(m,p)
    local env=assert(_G[sid])
    local s=env.RFS
    local rows=q.rows
    q.rows={}
    local farm=p:getFarmId()
    local api=assert(m.rffElectricityApi,"RFA API absent")
    if q.phase=="start" then
        assert(api:getApiVersion()==1 and s.ready,"startup")
        local r=api:getElectricityUsage(farm)
        assert(r.status=="ok" and r.connectedCount==1 and r.kWh>0,"restored consumption "..r.status)
        log("RFA native provider %s W=%.1f kWh=%.8f",r.sources[1].id,r.currentW,r.kWh)
        local _,d=next(s.core.byId)
        q.wall=assert(d).anchor
        local h=m.hud.inputHelp
        q.help,q.original=h,h.drawExtraText
        h.drawExtraText=function(self,x,y,text)
            local result=q.original(self,x,y,text)
            q.rows[#q.rows+1]=text
            return result
        end
        q.reload=StartParams.getIsSet("rfsReplay")
        if q.reload then
            q.o,q.display=next(s.monitors)
            assert(q.display and not next(s.monitors,q.o),"one restored meter")
            log("Reload meter id=%s",q.o:getUniqueId())
            position(p,q.display.anchor)
            step("check")
        else
            assert(next(s.monitors)==nil,"empty monitor fixture")
            for _,o in ipairs(p.carriedHandTools) do if o.rfs and o.rfs.kind=="drill" then q.drill=o end end
            assert(q.drill,"missing drill")
            local item=assert(g_storeManager:getItemByXMLFilename(env.RFS.directory.."items/meter.xml"))
            local b=BuyHandToolData.new()
            b:setStoreItem(item);b:setOwnerFarmId(farm);b:setHolder(p);b:updatePrice()
            assert(b:isValid() and b.price>0,"price")
            q.balance,q.price=m:getMoney(farm),b.price
            step("loading")
            b:buy(function(_,o,state) q.o=o;q.state=state;step("bought") end,q)
        end
    elseif q.phase=="bought" then
        assert(q.state==HandToolLoadingState.OK and q.o:getHolder()==p,"purchase")
        log("Meter charged %.2f expected %.2f",q.balance-m:getMoney(farm),q.price)
        assert(math.abs(q.balance-m:getMoney(farm)-q.price)<.1,"unexpected purchase cost")
        p:setCurrentHandTool(q.o,true)
        q.attempt=0;step("site")
    elseif q.phase=="site" then
        q.attempt=q.attempt+1
        local offset=assert(({.82,-.82,1.32,-1.32,1.85,-1.85})[q.attempt],"no wall")
        local a=q.wall
        q.a={x=a.x+offset*a.nz,y=a.y-1.45,z=a.z-offset*a.nx,nx=a.nx,nz=a.nz}
        position(p,q.a)
        step("aim")
    elseif q.phase=="aim" then
        aim(p,q.a)
        if q.age>850 then
            env.SecurityHandTool.activate(q.o,nil,1)
            if not s.pending then step("site");return end
            assert(s.pending.tool==q.o,"wrong purchase")
            env.SecurityHandTool.activate(q.o,nil,1)
            assert(not s.pending and q.o:getHolder()==p,"cancelled fitting")
            env.SecurityHandTool.activate(q.o,nil,1)
            assert(s.pending,"second position")
            q.a=s.pending.anchor
            p:setCurrentHandTool(q.drill,true)
            step("drill")
        end
    elseif q.phase=="drill" then
        aim(p,q.a)
        if s.pending then
            assert(q.age<8000,"drill time "..tostring(s.elapsed))
            env.SecurityHandTool.activate(q.drill,nil,1)
            return
        end
        env.SecurityHandTool.activate(q.drill,nil,0)
        q.display=assert(s.monitors[q.o],"not mounted")
        log("Fitted meter id=%s",q.o:getUniqueId())
        step("check")
    elseif q.phase=="check" then
        aim(p,q.display.anchor)
        if q.age<1300 then return end
        local r=api:getElectricityUsage(farm)
        log("Native LCD %s F1 [%s]",tostring(q.display.digits),table.concat(rows," | "))
        assert(q.o:getHolder()==nil and not q.o:getShowInHandToolsOverview(),"unexpected holder")
        assert(r.connectedCount==1 and not s.core.byId[q.o:getUniqueId()],"extra consumer")
        assert(rows[1]=="RFA metered loads" and #rows>=5,"F1")
        assert(math.abs(tonumber(q.display.digits)-r.kWh*1000)<2,"LCD")
        local face=q.display.mesh
        assert(getVisibility(getChild(face,"seg11")) and not getVisibility(getChild(face,"seg17")),"LCD leading zero")
        q.source={getElectricityUsage=function(_,id,period)
            return {status="ok",schemaVersion=1,period=period,closed=period<r.period,farmId=id,
                complete=true,billed=false,kWh=1.234,currentW=80,todayKWh=.5,connectedCount=1,activeCount=1}
        end}
        assert(api:registerProvider(probe,q.source) and api:registerProvider(probe,q.source),"API registration")
        step("combined")
    elseif q.phase=="combined" and q.age>1200 then
        local r=api:getElectricityUsage(farm)
        local light=env.RFS_SecurityAPI:getElectricityUsage(farm)
        log("Combined LCD %s F1 [%s] W=%.1f sources=%d",q.display.digits,table.concat(rows," | "),r.currentW,#r.sources)
        assert(#r.sources==2 and r.connectedCount==2 and r.currentW==80+light.currentW)
        assert(math.abs(r.kWh-light.kWh-1.234)<1e-8 and math.abs(tonumber(q.display.digits)-r.kWh*1000)<2)
        local face=q.display.mesh
        assert(not getVisibility(getChild(face,"seg41")) and getVisibility(getChild(face,"seg42"))
            and getVisibility(getChild(face,"seg43")) and not getVisibility(getChild(face,"seg44")),"LCD ones digit")
        assert(not api:registerProvider(probe,env.RFS_SecurityAPI),"reject duplicate source")
        assert(rows[1]=="RFA metered loads" and table.concat(rows," "):find("Active %d / 2"),"combined F1")
        assert(api:unregisterProvider(probe,q.source))
        assert(#api:getElectricityUsage(farm).sources==1)
        step("back")
    elseif q.phase=="back" and q.age>900 then
        assert(tonumber(q.display.digits)<1000,"stale LCD")
        if q.reload then
            log("PASS wall meter restored, physical LCD, F1 and two sources")
            step("exit")
        else
            assert(permitted(m) and m.missionInfo.supportsSaving~=false and not g_savegameController:getIsSaving()
                and not g_sleepManager:getIsSleeping(),"save guard")
            step("saved")
            m:saveSavegame(true)
        end
    elseif q.phase=="saved" and q.age>2400 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK,"save failed")
        log("PASS wall meter purchase, drill, combined usage and save")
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
    elseif self.total>38000 then log("FAIL timeout %s",self.phase);step("exit")
    elseif self.total>4100 then
        local ok,err=pcall(verify,m,g_localPlayer)
        if not ok then log("FAIL %s %s",self.phase,tostring(err));step("exit") end
    end
end
addModEventListener(q)
