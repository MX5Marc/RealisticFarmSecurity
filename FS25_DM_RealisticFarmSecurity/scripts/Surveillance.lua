-- One controller selection per hand tool, one temporary camera per mission.
RFS_Surveillance={}
local V,G=RFS_Surveillance,RFS_GateLocks
local S
local sin,cos=math.sin(math.rad(16)),math.cos(math.rad(16))
local function alive(node) return node and node~=0 and entityExists(node) end
local function text(name) return g_i18n:getText("rfs_"..name) end

-- Only a compatible, mission-local RFA owns monitoring. A failed read or
-- disappearing provider must never turn a linked farm into a standalone one.
local enabled={standalone=true,active=true,grace=true}
local function readService(farm)
    local api=g_currentMission.rffSecurityApi
    if type(api)~="table" or type(api.getApiVersion)~="function" or type(api.getMonitoring)~="function"
        or api:getApiVersion()~=1 then
        return S.linked and "unavailable" or "standalone"
    end
    S.linked=true
    local r=api:getMonitoring(farm)
    if type(r)=="table" and r.schemaVersion==1 and r.farmId==farm then
        if (r.status=="active" or r.status=="grace") and r.enabled==true then return r.status end
        if (r.status=="inactive" or r.status=="suspended") and r.enabled==false then return r.status end
    end
    return "unavailable"
end
local function service(farm)
    local ok,status=pcall(readService,farm)
    return ok and status or "unavailable"
end
local function blocked(status)
    if not enabled[status] then return status=="unavailable" and "serviceUnavailable" or "serviceRequired" end
end
function V.cleanName(value)
    if type(value)~="string" then return end
    local name=value:gsub("%c"," "):match("^%s*(.-)%s*$")
    if name~="" and #name<=96 and utf8Strlen(name)<=24 then return name end
end
local function alert(d)
    local api=g_currentMission.rffSecurityApi
    if api and type(api.reportAlarm)=="function" then
        local label=d.tool.rfs.deviceName or string.format("%s X %d Z %d",text("alarmShort"),math.floor(d.x+.5),math.floor(d.z+.5))
        api:reportAlarm(d.farmId,d.id,label)
    end
end

-- The controller can lock the player into first person. Display the same
-- dressed character in the feed without switching the player's perspective.
local function showOperator(view,p)
    local g,c,o=p.graphicsComponent,p.camera,view.tool
    if not c or not c.isFirstPerson or not g or not g.model or not alive(g.model.rootNode) then return end
    view.player,view.graphics,view.model=p,g,g.model
    if not g:getModelVisibility() and g.model.isVisible~=true then
        g:setModelVisibility(true,true)
        view.revealed=true
    end
    local hand=o.useLeftHand and g.model.thirdPersonLeftHandNode or g.model.thirdPersonRightHandNode
    if alive(hand) and alive(o.handNode) and alive(o.rootNode) and getParent(o.rootNode)==c.pitchNode then
        o:detachTool()
        if o:attachToolToHand() then
            setVisibility(o.rootNode,true)
            view.hand=hand
        else o:attachTool() end
    end
end
local function restoreOperator(view)
    local p,g,o=view.player,view.graphics,view.tool
    if not p or p.isDeleted or p.graphicsComponent~=g or g.model~=view.model or not alive(g.model.rootNode) then return end
    -- stopHolding restores perspective and detaches before onHeldEnd.
    -- Leave any new tool, perspective or replacement attachment alone.
    if view.hand and alive(o.rootNode) and getParent(o.rootNode)==view.hand
        and o:getIsHeld() and p:getHeldHandTool()==o and o:getCarryingPlayer()==p and p.camera then
        o:detachTool()
        o:attachTool()
    end
    if view.revealed and p.camera and p.camera.isFirstPerson and not p:getIsInVehicle() then
        g:setModelVisibility(false,true)
    end
end

function V.close()
    local view=S.view
    if not view then return end
    S.view=nil
    local manager=g_cameraManager
    restoreOperator(view)
    if manager:getActiveCamera()==view.node and alive(view.previous) then manager:setActiveCamera(view.previous) end
    manager:removeCamera(view.node)
    if alive(view.node) then delete(view.node) end
end
local function watch(o,d,p)
    local manager=g_cameraManager
    local previous=manager:getActiveCamera()
    if not alive(previous) or previous~=p:getCurrentCameraNode() or RFS_Climb.active then return false end
    local node=createCamera("derwenCCTV",math.rad(62),.05,1500)
    if not alive(node) then return false end
    local x,y,z=p:getPosition()
    S.view={node=node,previous=previous,tool=o,device=d,x=x,y=y,z=z}
    link(getRootNode(),node)
    setTranslation(node,d.x,d.y,d.z)
    setDirection(node,-d.nx*cos,sin,-d.nz*cos,d.nx*sin,cos,d.nz*sin)
    manager:addCamera(node,nil,false)
    manager:setActiveCamera(node)
    if manager:getActiveCamera()~=node then V.close(); return false end
    showOperator(S.view,p)
    return true
end

local function state(d)
    if d.kind=="padlock" then return "locked" end
    if d.kind=="camera" then return S.view and S.view.device==d and "live" or "online" end
    if d.untilTime then return "sounding" end
    if d.anchor.mode~="armed" then return "disarmed" end
    return S.core.time<d.readyAt and "arming" or "armed"
end
local function power(d)
    if d.kind~="padlock" then
        S.core.meter:set(d.id,d.farmId,d.kind=="camera" or d.untilTime~=nil,d.kind)
    end
end
local function silence(d)
    if not d.untilTime then return end
    S.ringing[d]=nil
    d.untilTime=nil
    if alive(d.led) then setVisibility(d.led,false) end
    if S.sirenOn and not next(S.ringing) then stopSample(S.siren,0,0); S.sirenOn=nil end
    power(d)
end
function V.interrupt()
    V.close()
    S.sensors.last=nil
    for d in pairs(S.ringing) do silence(d) end
end
function V.add(o,a,n,cast)
    local kind=o.rfs.kind
    local offset=kind=="camera" and .28 or .12
    local d={id=o:getUniqueId(),kind=kind,tool=o,mesh=n,farmId=a.farmId,anchor=a,
        nx=a.nx,nz=a.nz,x=a.x+a.nx*offset,y=a.y-(kind=="camera" and .03 or .035),z=a.z+a.nz*offset}
    if kind=="padlock" then
        if not G.attach(d,cast) then return false end
    else
        if kind=="alarm" then
            d.led=getChild(n,"ledOn")
            if not alive(d.led) then return false end
            d.readyAt=S.core.time+10000
        end
        if not S.sensors:add(d) then return false end
        S.sensorFarms[d.farmId]=(S.sensorFarms[d.farmId] or 0)+1
        S.services[d.farmId]=nil
        S.nextMotion=0
        power(d)
    end
    S.units[o]=d
    S.order=nil
    return true
end
function V.remove(o)
    if not S then return end
    if S.view and S.view.tool==o then V.close() end
    local d=S.units and S.units[o]
    if not d then return end
    if S.view and S.view.device==d then V.close() end
    if d.gate then G.detach(d)
    else
        silence(d)
        S.sensors:remove(d.id)
        local n=S.sensorFarms[d.farmId]-1
        S.sensorFarms[d.farmId]=n>0 and n or nil
        if n==0 then S.services[d.farmId]=nil end
        S.core.meter:set(d.id,d.farmId,nil)
    end
    S.units[o],S.order=nil,nil
end
function V.valid(d)
    if d.gate then
        return alive(d.mesh) and d.tool.rfs.anchor==d.anchor and not d.tool:getHolder()
            and d.tool:getOwnerFarmId()==d.farmId and G.valid(d)
    end
    return S.sensors.valid(d)==true
end

-- The camera API reports a conservative inscribed viewing cone. A point in
-- the outer edges of a widescreen feed can still be seen by the player.
local function covers(d,x,y,z)
    if d.kind=="alarm" then return RFS_Coverage.inCone(d,x,y,z) end
    local u,v,w=x-d.x,y-d.y,z-d.z
    local dot=(u*d.nx+w*d.nz)*cos-v*sin
    local r2=u*u+v*v+w*w
    return r2<=225 and dot>0 and dot*dot>=.75*r2
end
local function scan(actor,x,y,z)
    local index=S.sensors
    local last=index.last
    if not last or last.actor~=actor then index.last={actor=actor,x=x,y=y,z=z}; return end
    local delta=(x-last.x)^2+(y-last.y)^2+(z-last.z)^2
    if delta<.08^2 then return end
    last.x,last.y,last.z=x,y,z
    if delta>50^2 then return end
    local visits,rays=0,0
    index:near(x,z,function(d)
        visits=visits+1
        if visits>96 or rays>=16 then return false end
        local status=S.services[d.farmId]
        if d.kind=="alarm" and enabled[status] and state(d)=="armed" and covers(d,x,y,z) and V.valid(d) then
            rays=rays+1
            if index.visibility(d,x,y,z,actor) then
                d.untilTime=S.core.time+10000
                d.readyAt=d.untilTime+5000
                S.ringing[d]=true
                power(d)
                if status~="standalone" then pcall(alert,d) end
            end
        end
    end,true)
end
local function refreshService(farm)
    local status=service(farm)
    if not enabled[status] then
        if S.view and S.view.device.farmId==farm then V.close() end
        for d in pairs(S.ringing) do if d.farmId==farm then silence(d) end end
        if status~="unavailable" and S.services[farm]~=status then
            for _,d in pairs(S.sensors.byId) do
                if d.kind=="alarm" and d.farmId==farm then d.anchor.mode="disarmed" end
            end
        end
    end
    if enabled[status]~=enabled[S.services[farm]] then S.sensors.last=nil end
    S.services[farm]=status
    return status
end
function V.update(p,sleeping,held)
    local t=S.core.time
    if S.ready and next(S.sensorFarms) and (t>=S.nextMotion or S.view or next(S.ringing)) then
        for farm in pairs(S.sensorFarms) do refreshService(farm) end
        if sleeping then S.nextMotion=t+250 end
    end
    if sleeping then return end
    local x,y,z=p:getPosition()
    local v=S.view
    if v and (v.tool~=held or g_cameraManager:getActiveCamera()~=v.node or not V.valid(v.device)
        or (v.x-x)^2+(v.y-y)^2+(v.z-z)^2>.12^2) then V.close() end
    local vehicle=p:getCurrentVehicle()
    if vehicle and alive(vehicle.rootNode) then x,y,z=getWorldTranslation(vehicle.rootNode) end
    if t>=S.nextMotion and next(S.sensors.byId) then
        S.nextMotion=t+250
        scan(vehicle or p,x,y+1,z)
    end
    if not next(S.ringing) then return end
    local volume=0
    for d in pairs(S.ringing) do
        if t>=d.untilTime or not V.valid(d) then silence(d)
        else
            setVisibility(d.led,t%1000<500)
            local distance=math.sqrt((d.x-x)^2+(d.y-y)^2+(d.z-z)^2)
            volume=math.max(volume,.65*(1-distance/65))
        end
    end
    if volume>0 then
        if not S.sirenOn then playSample(S.siren,0,volume,0,0,0); S.sirenOn=true end
        setSampleVolume(S.siren,volume)
    elseif S.sirenOn then stopSample(S.siren,0,0); S.sirenOn=nil end
end

local checkHere={kind="assessment"}
local function selection(o,p,cycle)
    if not S.order or S.order.farm~=p:getFarmId() then
        local list={farm=p:getFarmId()}
        for _,d in pairs(S.units) do
            if d.farmId==list.farm then list[#list+1]=d end
        end
        table.sort(list,function(a,b)
            if a.kind==b.kind then return a.id<b.id end
            return a.kind<b.kind
        end)
        list[#list+1]=checkHere
        if o.rfs.selected==checkHere then o.rfs.selected=nil end
        S.order=list
    end
    local list=S.order
    local i=table.find(list,o.rfs.selected) or 1
    if cycle and #list>0 then i=i%#list+1 end
    o.rfs.selected=list[i]
    return list[i],i,#list
end
function V.action(o,p,cycle,recover,cast,warn)
    if S.view then
        V.close()
        if not cycle then return end
    end
    local previous=o.rfs.selected
    local d=selection(o,p,cycle)
    if cycle or d==checkHere then o.rfs.assessment=nil; return end
    if not d or not V.valid(d) then warn("empty"); return end
    if previous and previous~=d then warn("changed"); return end
    if not d.gate then
        local reason=blocked(refreshService(d.farmId))
        if reason then warn(reason); return end
    end
    if d.kind=="camera" then
        if not watch(o,d,p) then warn("noView") end
    elseif d.kind=="alarm" then
        if d.anchor.mode=="armed" then
            silence(d)
            d.anchor.mode="disarmed"
            warn("disarmed")
        else
            d.anchor.mode="armed"
            d.readyAt=S.core.time+10000
            warn("exitDelay")
        end
    elseif G.reachable(d,p,cast,false) then
        recover(d.tool,p)
        warn(d.tool:getHolder()==p and "unlocked" or "returned")
    else warn("closer") end
end
function V.label(o,p)
    local d=selection(o,p,false)
    if d==checkHere then return "refresh" end
    if d.kind=="padlock" then return "unlock" end
    local reason=blocked(S.services[d.farmId] or service(d.farmId))
    if reason then return reason end
    if d.kind=="alarm" then return d.untilTime and "silence" or d.anchor.mode=="armed" and "disarm" or "arm" end
    return S.view and "close" or "watch"
end
local function assessment(m,p,o,prefix,status)
    local x,y,z=p:getPosition()
    y=y+1
    local farm=p:getFarmId()
    local last=o.rfs.assessment
    if not last or last.farm~=farm or last.status~=status or S.core.time>=last.due
        or (x-last.x)^2+(y-last.y)^2+(z-last.z)^2>.25^2 or last.sun~=m.environment.isSunOn then
        local light=RFS_SecurityAPI:getSecurityAtPosition(farm,x,y,z)
        local surveillance=RFS_SecurityAPI:getSurveillanceAtPosition(farm,x,y,z)
        local lit=light.isSunOn and "daylight" or light.status=="verified" and "covered"
            or light.complete and "none" or "unknown"
        local missing=not enabled[status] and "offline" or surveillance.complete and "none" or "unknown"
        local result={alarm=missing,camera=missing}
        for _,device in ipairs(surveillance.devices) do result[device.type]="covered" end
        last={farm=farm,status=status,x=x,y=y,z=z,sun=m.environment.isSunOn,due=S.core.time+500,
            light=text("lighting").."  "..text(lit),alarm=text("alarmShort").."  "..text(result.alarm),
            camera=text("cameraShort").."  "..text(result.camera)}
        o.rfs.assessment=last
    end
    m:addExtraPrintText(prefix..text("here"))
    m:addExtraPrintText(last.light)
    m:addExtraPrintText(last.camera.."    "..last.alarm)
end
function V.show(m,p,o,d)
    local prefix=""
    if o then
        local i,n
        d,i,n=selection(o,p,false)
        if not d then return end
        prefix=string.format("%d/%d  ",i,n)
    end
    local status=S.services[p:getFarmId()] or service(p:getFarmId())
    m:addExtraPrintText(text("service_"..status))
    if d==checkHere then assessment(m,p,o,prefix,status); return end
    if not d or not V.valid(d) then return end
    local key=not d.gate and not enabled[status] and "offline" or state(d)
    local desc=text(key)
    if key=="arming" then desc=desc.." "..math.ceil((d.readyAt-S.core.time)/1000).." s" end
    local name=d.doorIndex and (text("doorShort").." "..d.doorIndex) or text(d.kind.."Short")
    local label=d.tool.rfs.deviceName and ("  "..d.tool.rfs.deviceName) or ""
    m:addExtraPrintText(prefix..name.."  "..desc..label)
    if o then
        local x,_,z=p:getPosition()
        m:addExtraPrintText(string.format("%d m    X %d   Z %d",math.floor(math.sqrt((x-d.x)^2+(z-d.z)^2)+.5),
            math.floor(d.x+.5),math.floor(d.z+.5)))
    end
    if not d.gate then
        if d.readState~=key or S.core.time>=(d.readAt or 0) then
            local r=S.core.meter:readLamp(m.environment,d)
            d.powerText=r and r.connected and string.format("%g W    %.3f kWh",r.currentW,r.kWh) or nil
            d.readState,d.readAt=key,S.core.time+250
        end
        if d.powerText then m:addExtraPrintText(d.powerText) end
    end
end

local function report(clock,farm)
    local r={schemaVersion=1,status="unavailable",complete=false,devices={}}
    local e=clock()
    if not e then return r end
    r.status="unknown"
    if type(farm)~="number" or farm%1~=0 or farm<1 or farm>8 then return r end
    r.timestamp={currentMonotonicDay=e.currentMonotonicDay,dayTime=e.dayTime}
    r.farmId,r.complete,r.status=farm,true,"none"
    return r
end
local function point(v) return type(v)=="number" and math.abs(v)<1000000 end
local function finish(r)
    if #r.devices>0 then r.status="verified"
    elseif not r.complete then r.status="unknown" end
    table.sort(r.devices,function(a,b) return a.id<b.id end)
    return r
end
function V.load(clock,valid,visible,api)
    S=RFS
    S.sensors=RFS_Coverage.new(clock,valid,visible)
    S.units,S.secured,S.ringing,S.order,S.nextMotion={},{},{},nil,0
    S.doorHooks,S.sensorFarms,S.services,S.linked={},{},{},false
    RFS_DoorLocks.publish(api,function(farm) return report(clock,farm) end,finish,V.valid)
    S.siren=createSample("RFS_alarm")
    loadSample(S.siren,S.directory.."sounds/siren.ogg",false)
    local capabilities=api.getCapabilities
    function api:getCapabilities()
        local r=capabilities(self)
        r.liveCCTV,r.motionAlarm,r.gateLocks=true,true,true
        r.doorLocks,r.buildingSecurity,r.monitoring=true,true,true
        return r
    end
    function api:getGateLocks(farm)
        local r=report(clock,farm)
        if not r.complete then return r end
        for _,d in pairs(S.secured) do
            if not d.doorIndex and d.farmId==farm then
                if V.valid(d) then
                    local a=d.anchor
                    r.devices[#r.devices+1]={id=d.id,host=a.host,gate=a.gate,sx=a.sx,sz=a.sz,ex=a.ex,ez=a.ez,locked=true}
                else r.complete=false end
            end
        end
        return finish(r)
    end
    local function query(farm,x,y,z,asset)
        local r=report(clock,farm)
        if not r.complete then return r end
        if not point(x) or not point(y) or not point(z) then r.complete=false; return finish(r) end
        r.x,r.y,r.z=x,y,z
        if asset then
            if type(asset.kind)~="string" or asset.kind=="" or type(asset.uniqueId)~="string" or asset.uniqueId==""
                or (asset.farmId~=nil and asset.farmId~=farm) then
                r.complete=false; r.reason="invalidAsset"; return finish(r)
            end
            r.asset={kind=asset.kind,uniqueId=asset.uniqueId}
            r.assetIdentityVerified=false
        end
        r.monitoring=service(farm)
        if not enabled[r.monitoring] then
            r.reason="monitoring"
            r.complete=r.monitoring~="unavailable"
            return finish(r)
        end
        local count,rays=0,0
        local complete=S.sensors:near(x,z,function(d)
            count=count+1
            if count>96 then return false end
            if d.farmId==farm and covers(d,x,y,z) then
                local mode=state(d)
                if d.kind=="camera" or mode=="armed" or mode=="sounding" then
                    rays=rays+1
                    if rays>16 then return false end
                    if not V.valid(d) then r.complete=false; return end
                    local los=visible(d,x,y,z,r.asset,true)
                    if los==nil then r.complete=false
                    elseif los then
                        r.devices[#r.devices+1]={id=d.id,name=d.tool.rfs.deviceName,type=d.kind,mode=mode,los="clear",recording=false,
                            installedDay=d.anchor.day,installedTime=d.anchor.time}
                    end
                end
            end
        end)
        if not complete then r.complete=false; r.reason="budget" end
        return finish(r)
    end
    function api:getSurveillanceAtPosition(farm,x,y,z) return query(farm,x,y,z) end
    function api:getSurveillanceForAsset(farm,a)
        if type(a)~="table" then return query(farm) end
        return query(farm,a.x,a.y,a.z,a)
    end
end
