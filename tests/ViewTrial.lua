-- Instrumented disposable single-player save. No saving or game setting edits.
local q={phase="start",age=0,total=0}
local function guarded(m)
    local i=m and m.missionInfo
    return i and i.savegameName=="RFS views isolated 18" and i.mapId=="MapUS"
        and tonumber(i.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/view-trial/mods/",1,true)
end
local function log(f,...) Logging.info("[RFSQA] "..f,...) end
local function step(stage) q.phase,q.age,q.stats=stage,0,nil end
local function face(p,a)
    local pitch,yaw=MathUtil.directionToPitchYaw(-a.nx,0,-a.nz)
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
end
local function sample(p)
    local x,y,z=p:getPosition()
    local u,v,w=getWorldTranslation(g_cameraManager:getActiveCamera())
    local a,b,c=p.camera:getRotation()
    local m=p.mover
    local dx,dy,dz=m.positionDeltaX,m.positionDeltaY,m.positionDeltaZ
    local values={x,y,z,u,v,w,a,b,c}
    if not q.stats then q.stats={lo={},hi={},count=0,moves=0,step=0} end
    local s=q.stats
    for i,t in ipairs(values) do
        s.lo[i]=math.min(s.lo[i] or t,t)
        s.hi[i]=math.max(s.hi[i] or t,t)
    end
    s.count=s.count+1
    local delta=math.sqrt(dx*dx+dy*dy+dz*dz)
    if delta>.000001 then s.moves=s.moves+1 end
    s.step=math.max(s.step,delta)
    if q.age<3000 then return false end
    local function span(i)
        return math.max(s.hi[i]-s.lo[i],s.hi[i+1]-s.lo[i+1],s.hi[i+2]-s.lo[i+2])
    end
    log("%s samples=%d playerSpan=%.6f cameraSpan=%.6f rotationSpan=%.7f moves=%d maxStep=%.7f height=%.4f",
        q.phase,s.count,span(1),span(4),span(7),s.moves,s.step,y-q.a.y)
    assert(s.count>20,"insufficient samples")
    if q.patch then
        assert(span(1)<.001 and span(4)<.001 and span(7)<.0005 and s.step<.000001,"unstable "..q.phase)
    end
    return true
end
local function verify(m,p)
    local env=assert(_G.FS25_DM_RealisticFarmSecurity)
    local s,t,climb=env.RFS,env.SecurityHandTool,env.RFS_Climb
    local r=q.remote
    local function press() t.activate(r,nil,1) end
    local function checkClosed()
        assert(not s.view and g_cameraManager:getActiveCamera()==q.previous,"camera restoration")
        assert(p.graphicsComponent:getModelVisibility()==q.visible and p.camera.isFirstPerson==q.first,"player restoration")
        assert(getParent(r.rootNode)==q.parent and getVisibility(r.rootNode),"controller restoration")
    end
    local function checkLive()
        assert(s.view and g_cameraManager:getActiveCamera()==s.view.node,"no live camera")
        local g=p.graphicsComponent
        local seen=g:getModelVisibility()
        local hand=getParent(r.rootNode)==g.model.thirdPersonRightHandNode
        local x,y,z=getWorldTranslation(g.model.thirdPersonRightHandNode)
        local u,v,w=getWorldTranslation(r.handNode)
        local gap=math.sqrt((u-x)^2+(v-y)^2+(w-z)^2)
        log("CCTV first=%s visibleBefore=%s visibleNow=%s hand=%s gripGap=%.5f",tostring(q.first),tostring(q.visible),tostring(seen),tostring(hand),gap)
        if q.patch then
            assert(seen and hand and getVisibility(r.rootNode) and gap<.01,"body or grip")
            assert(q.first==p.camera.isFirstPerson,"perspective changed")
            local hx,hy,hz=project(getWorldTranslation(g.model.thirdPersonHeadNode))
            local cx,cy,cz=project(u,v,w)
            log("Feed projection head=(%.3f,%.3f) controller=(%.3f,%.3f)",hx,hy,cx,cy)
            assert(hx>0 and hx<1 and hy>0 and hy<1 and hz<=1,"head outside image")
            assert(cx>0 and cx<1 and cy>0 and cy<1 and cz<=1,"grip outside image")
        end
    end
    if q.phase=="start" then
        assert(s.ready,"security not ready")
        q.patch=StartParams.getIsSet("rfsReplay")
        for _,o in ipairs(p.carriedHandTools) do if o.rfs then q[o.rfs.kind]=o end end
        for _,d in pairs(s.units) do if d.kind=="camera" then q.device=d end end
        assert(q.remote and q.drill and q.ladder and q.device,"fixture")
        q.a=assert(q.ladder.rfs.anchor)
        local a=q.a
        p:setCurrentHandTool(q.drill,true)
        p:teleportTo(a.x+1.6*a.nx,a.y+.05,a.z+1.6*a.nz,true,true)
        face(p,a)
        step("approach")
    elseif q.phase=="approach" then
        if q.age<500 then return end
        assert(q.age<5500,"walk-on")
        if select(2,p:getPosition())-q.a.y>=1.28 then
            assert(climb.active and p:getHeldHandTool()==q.drill,"walk-on failed")
            step("middle")
        else p.inputComponent:onInputMoveForward(nil,-1) end
    elseif q.phase=="middle" or q.phase=="topHeld" or q.phase=="topIdle" then
        assert(climb.active,"lost support")
        if q.phase=="topHeld" then p.inputComponent:onInputMoveForward(nil,-1) end
        if q.age>550 and sample(p) then
            if q.phase=="middle" then
                p:setCurrentHandTool(q.ladder,true)
                step("ascend")
            elseif q.phase=="topHeld" then step("topIdle")
            else step("descend") end
        end
    elseif q.phase=="ascend" then
        assert(q.age<3600,"ascent")
        if select(2,p:getPosition())-q.a.y>=2.225 then step("topHeld")
        else p.inputComponent:onInputMoveForward(nil,-1) end
    elseif q.phase=="descend" then
        assert(q.age<5500,"descent")
        if climb.active then p.inputComponent:onInputMoveForward(nil,1);return end
        assert(math.abs(select(2,p:getPosition())-q.a.y)<.15,"unsafe descent")
        p:setCurrentHandTool(r,true)
        local a=q.device
        local x,z=a.x+3.8*a.nx,a.z+3.8*a.nz
        p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.03,z,true,true)
        face(p,a)
        step("open")
    elseif q.phase=="open" and q.age>750 then
        q.first,q.visible=p.camera.isFirstPerson,p.graphicsComponent:getModelVisibility()
        q.previous,q.parent=g_cameraManager:getActiveCamera(),getParent(r.rootNode)
        for _=1,5 do
            if r.rfs.selected==q.device then break end
            t.nextDevice(r,nil,1)
        end
        assert(r.rfs.selected==q.device and r.actionEvents[InputAction.ACTIVATE_HANDTOOL],"selection")
        press()
        step("live")
    elseif q.phase=="live" and q.age>1200 then
        checkLive()
        press()
        step("closed")
    elseif q.phase=="closed" and q.age>500 then
        checkClosed()
        press()
        assert(s.view and g_cameraManager:getActiveCamera()==s.view.node,"second open failed")
        step("walk")
    elseif q.phase=="walk" and q.age>400 then
        if s.view then
            assert(q.age<2200,"motion exit")
            if not q.walkX then
                checkLive()
                local x,_,z=p:getPosition()
                q.walkX,q.walkZ=x,z
            end
            p.inputComponent:onInputMoveForward(nil,1)
        else
            local x,_,z=p:getPosition()
            assert(q.walkX,"feed closed before movement")
            local moved=math.sqrt((x-q.walkX)^2+(z-q.walkZ)^2)
            assert(moved>.1,"feed closed without walking")
            checkClosed()
            log("Walked %.3f m and restored normal view",moved)
            step("reopen")
        end
    elseif q.phase=="reopen" and q.age>650 then
        press()
        step("switch")
    elseif q.phase=="switch" and q.age>500 then
        checkLive()
        p:setCurrentHandTool(q.drill,true)
        step("finish")
    elseif q.phase=="finish" and q.age>500 then
        assert(not s.view and p:getHeldHandTool()==q.drill and not getVisibility(r.rootNode),"switch")
        assert(g_cameraManager:getActiveCamera()==p:getCurrentCameraNode(),"active view")
        assert(p.graphicsComponent:getModelVisibility()==(not p.camera.isFirstPerson),"visible after switch")
        log("PASS views movement, ladder holds, CCTV close, walk and tool switch")
        step("exit")
    end
end
function q:update(dt)
    local m=g_currentMission
    if not guarded(m) or not g_localPlayer or not m.isRunning or self.phase=="done" then return end
    self.total,self.age=self.total+dt,self.age+dt
    if self.phase=="exit" and not g_savegameController:getIsSaving() then
        step("done");log("EXIT isolated 18");doExit()
    elseif self.total>48000 then log("FAIL timeout %s",self.phase);step("exit")
    elseif self.total>4100 then
        local ok,err=pcall(verify,m,g_localPlayer)
        if not ok then log("FAIL %s %s",self.phase,tostring(err));step("exit") end
    end
end
addModEventListener(q)
