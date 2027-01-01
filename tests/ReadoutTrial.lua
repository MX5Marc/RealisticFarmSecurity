-- Separate observer for one disposable Riverbend copy. No save, setting or key changes.
local qa={age=0,stage=0,rows={}}
local id="FS25_DM_RealisticFarmSecurity"
local function allowed(m)
    local i=m and m.missionInfo
    return i and i.savegameName=="RFS readout isolated 18" and i.mapId=="MapUS"
        and tonumber(i.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and m.missionDynamicInfo and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/readout-trial/mods/",1,true)
end
local function log(fmt,...) Logging.info("[RFSQA] "..fmt,...) end
local function look(p,a,away)
    local x,y,z=p:getLookRay()
    local u,v,w=a.x+.07*a.nx-x,a.y-y,a.z+.07*a.nz-z
    local length=math.sqrt(u*u+v*v+w*w)
    local pitch,yaw=MathUtil.directionToPitchYaw(u/length,v/length,w/length)
    if away then yaw=yaw+math.pi end
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
    return length
end
local function observe(q,h)
    q.h=h
    q.original=h.drawExtraText
    q.wasVisible=h:getVisible()
    h.drawExtraText=function(display,x,y,text)
        local result=q.original(display,x,y,text)
        local ok,err=pcall(function()
            local s=utf8ToUpper(text)
            local width=display.lineBg.width-2*display.textOffsetX
            if Utils.limitTextToWidth(s,display.textSize,width,false,"...")~=s then q.clipped=text end
            q.rows[#q.rows+1]=text
        end)
        if not ok then q.observerError=tostring(err) end
        return result
    end
end
local function check(q,rows,label,lit,r)
    log("%s F1 [%s] API %.1f W %.6f Wh",label,table.concat(rows," | "),r.currentW,r.kWh*1000)
    assert(not q.observerError,q.observerError)
    assert(not q.clipped,"clipped "..tostring(q.clipped))
    assert(#rows==3,"F1 row count "..#rows)
    -- FS25 normalises whitespace in translated strings.
    assert(rows[1]:gsub("%s+"," ")==(lit and "Lamp on 50 W" or "Standby 0.5 W"),"power")
    assert(r.currentW==(lit and 50 or .5) and getVisibility(q.device.beam)==lit,"beam state")
    local energy=tonumber(rows[2]:match("^This month +([%d.]+) Wh$"))
    local h,m,s=rows[3]:match("^Lit +(%d+) h (%d+) m (%d+) s$")
    assert(energy and math.abs(energy-r.kWh*1000)<.45,"month Wh vs API at 60x")
    assert(h and math.abs((h*3600+m*60+s)-r.onMs/1000)<32,"on time vs API at 60x")
    return energy
end
local function run(q,m,p)
    local env=assert(_G[id])
    local api=assert(rawget(env,"RFS_SecurityAPI"))
    local r=api:getElectricityUsage(p:getFarmId())
    local rows=q.rows
    q.rows={}
    if q.stage==0 then
        assert(r.status=="ok" and #r.devices==1 and r.period==19 and r.onMs>0 and r.currentW==.5,"old history")
        assert(not m.environment.isSunOn and m:getEffectiveTimeScale()==60,"night at 60x required")
        q.device=assert(env.RFS.core.byId[r.devices[1].id])
        observe(q,m.hud.inputHelp)
        m.hud:setInputHelpVisible(true)
        local a=q.device.anchor
        local distance=look(p,a,false)
        log("Restored, spawn %.2f m away",distance)
        assert(distance>8,"expected a distant spawn")
        local x,z=a.x+5.8*a.nx+3.3*a.nz,a.z+5.8*a.nz-3.3*a.nx
        p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
        q.stage=1
        return
    end
    local a=q.device.anchor
    local distance=look(p,a,q.stage==2)
    if q.stage==1 and q.age>5100 then
        log("Inspection at %.2f m, visible=%s, controlled=%s, selected=%s",distance,tostring(q.h:getVisible()),
            tostring(p:getIsControlled()),tostring(env.RFS.reading~=nil))
        assert(distance<8,"out of inspection range")
        check(q,rows,"restored lamp",r.isOn,r)
        q.stage=2
    elseif q.stage==2 and q.age>6400 then
        assert(#rows==0,"still showing after turning away")
        log("PASS looking away")
        q.stage=3
    elseif q.stage==3 and q.age>7900 then
        check(q,rows,"facing lamp",r.isOn,r)
        m.hud:setInputHelpVisible(false)
        q.stage=4
    elseif q.stage==4 and q.age>9100 then
        assert(not q.h:getVisible() and #rows==0,"F1 hidden")
        log("PASS F1 hidden")
        m.hud:setInputHelpVisible(true)
        q.stage=5
    elseif q.stage==5 and q.age>10500 then
        check(q,rows,"F1 restored",r.isOn,r)
        local x,z=a.x+4*a.nx+1.2*a.nz,a.z+4*a.nz-1.2*a.nx
        p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
        q.stage=6
    elseif q.stage==6 and q.age>12700 then
        q.first=check(q,rows,"after movement",true,r)
        q.stage=7
    elseif q.stage==7 and q.age>16500 then
        assert(check(q,rows,"rising",true,r)>q.first,"stale Wh")
        q.stage=8
    elseif q.stage==8 and q.age>43700 then
        check(q,rows,"expired",false,r)
        log("PASS native F1 text, width, restored history, motion, energy and expiry")
        q.stage=9
    end
end
function qa:update(dt)
    local m=g_currentMission
    if not m or not g_localPlayer or not m.isRunning or not allowed(m) or self.stage==10 then return end
    self.age=self.age+dt
    if self.stage==9 and not g_savegameController:getIsSaving() then
        if self.h then
            self.h.drawExtraText=self.original
            m.hud:setInputHelpVisible(self.wasVisible)
        end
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
