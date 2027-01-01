-- Two-process test in a disposable copy of the Riverbend ladder fixture only.
local qa={age=0,stage=0}
local id="FS25_DM_RealisticFarmSecurity"
local function allowed(m)
    local i=m and m.missionInfo
    return i and i.savegameName=="RFS meter isolated 18" and i.mapId=="MapUS"
        and tonumber(i.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and m.missionDynamicInfo and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/meter-trial/mods/",1,true)
end
local function log(fmt,...) Logging.info("[RFSQA] "..fmt,...) end
local function report(stage,r)
    log("%s p=%d at=%.0f on=%.0f standby=%.0f W=%.1f kWh=%.10f triggers=%d complete=%s",
        stage,r.period,r.asOfMs,r.onMs,r.standbyMs,r.currentW or 0,r.kWh,r.activations,tostring(r.complete))
    assert(math.abs(r.kWh-(r.onMs*50+r.standbyMs*.5)/3600000000)<1e-9,"energy equation")
end
local function move(p,a,side)
    local x,z=a.x+5.8*a.nx+side*a.nz,a.z+5.8*a.nz-side*a.nx
    p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
end
local function run(q,m,p)
    local env=assert(_G[id])
    local api=assert(rawget(env,"RFS_SecurityAPI"))
    local farmId=p:getFarmId()
    local r=api:getElectricityUsage(farmId)
    if r.reason=="clock" and q.stage~=0 then return end -- earlier listener during rollover
    assert(r.status=="ok","meter "..tostring(r.reason or r.status))
    local d=assert(r.devices[1],"no restored lamp")
    if q.stage==0 then
        assert(api:getApiVersion()==1 and api:getCapabilities().electricityMeter)
        assert(not m.environment.isSunOn and m:getEffectiveTimeScale()==60,"night at 60x required")
        local uid,device=next(env.RFS.core.byId)
        assert(device and d.id==uid and #r.devices==1 and not next(env.RFS.core.byId,uid),"one native fitting")
        report("initial",r)
        assert(r.standbyMs>0 and d.connected and not d.isOn and r.currentW==.5,"standby")
        assert(api:getElectricityUsage(2).kWh==0,"farm isolation")
        if StartParams.getIsSet("rfsReplay") then
            local past=api:getElectricityUsage(farmId,18)
            assert(r.period==19 and r.onMs>0 and r.activations==0,"saved continuation")
            assert(past.closed and past.onMs>0 and past.activations==1,"prior period")
            report("restored previous",past)
            log("PASS prior month, current on-time and fresh standby after restart")
            q.stage=9
            return
        end
        assert(r.period==18 and r.activations==0 and r.onMs==0,"no retrospective usage")
        q.device=device
        move(p,device.anchor,3.8)
        q.stage=1
    elseif q.stage==1 and q.age>4600 then
        move(p,q.device.anchor,3.3)
        q.stage=2
    elseif q.stage==2 and q.age>6400 then
        report("movement",r)
        assert(getVisibility(q.device.beam) and r.currentW==50 and r.isOn and r.activations==1,"energised once")
        assert(d.intervals[#d.intervals].on and r.onMs>0,"active range")
        q.first=d.intervals[#d.intervals].fromMs
        d.intervals[1].watts=-1
        assert(api:getElectricityUsage(farmId).devices[1].intervals[1].watts>=0,"detached snapshot")
        q.stage=3
    elseif q.stage==3 and r.period==19 and r.onMs>60000 then
        local previous=api:getElectricityUsage(farmId,18)
        report("previous",previous)
        report("new",r)
        assert(previous.closed and previous.activations==1 and r.activations==0 and r.isOn,"split trigger")
        assert(previous.devices[1].intervals[#previous.devices[1].intervals].toMs==6*86400000,"midnight")
        assert(previous.onMs+r.onMs==r.asOfMs-q.first,"continuous across midnight")
        assert(allowed(m) and m.missionInfo.supportsSaving~=false and not g_savegameController:getIsSaving() and not g_sleepManager:getIsSleeping())
        q.stage=4
        m:saveSavegame(true)
    elseif q.stage==4 and not g_savegameController:getIsSaving() then
        assert(g_savegameController:getSavingErrorCode()==Savegame.ERROR_OK,"save failed")
        assert(fileExists(m.missionInfo.savegameDirectory.."/rfsElectricity.xml"),"no meter file")
        log("PASS 60x, activation, retrigger, period split and save while lit")
        q.stage=5
    elseif q.stage==5 and q.age>37000 then
        report("expired",r)
        assert(not r.isOn and r.currentW==.5 and not getVisibility(q.device.beam),"switch to standby")
        log("PASS hold ended")
        q.stage=9
    end
end
function qa:update(dt)
    local m=g_currentMission
    if not m or not g_localPlayer or not m.isRunning or not allowed(m) or self.stage==10 then return end
    self.age=self.age+dt
    if self.stage==9 and not g_savegameController:getIsSaving() then
        self.stage=10
        log("EXIT isolated 18")
        doExit()
    elseif self.age>52000 then log("FAIL timeout"); self.stage=9
    elseif self.age>3300 then
        local ok,err=pcall(run,self,m,g_localPlayer)
        if not ok then log("FAIL %s",tostring(err)); self.stage=9 end
    end
end
addModEventListener(qa)
