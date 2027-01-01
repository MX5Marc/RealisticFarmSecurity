-- Private observer only. Run on the archived ladder test using the guarded harness.
local qa={age=0,stage=0,dir=g_currentModDirectory}
local id="FS25_DM_RealisticFarmSecurity"
local function guarded(m)
    local info=m and m.missionInfo
    return info and info.savegameName=="RFS isolated 18" and info.mapId=="MapUS"
        and tonumber(info.savegameIndex)==18 and m:getIsServer() and m:getIsClient()
        and m.missionDynamicInfo and not m.missionDynamicInfo.isMultiplayer and not m.isExitingGame
        and StartParams.getIsSet("autoStart") and tonumber(StartParams.getValue("autoStartSavegameId"))==18
        and (g_modsDirectory or ""):gsub("\\","/"):find("/TestResults/FarmSecurity/shadow/trial/mods/",1,true)
end
local function log(message,...) Logging.info("[RFSQA] "..message,...) end
local function face(p,a)
    local x,y,z=p:getPosition()
    local dx,dy,dz=a.x+a.nx*3.3-x,a.y-2.68-y-1.72,a.z+a.nz*3.3-z
    local pitch,yaw=MathUtil.directionToPitchYaw(dx,dy/math.sqrt(dx*dx+dy*dy+dz*dz),dz)
    p.mover:setMovementYaw(yaw)
    p.camera:setRotation(pitch,yaw,0)
end
local function show(q,p,step)
    local light=q.d.beam
    local shadows,res=getLightCastingShadowMap(light)
    local x,y,z=p:getPosition()
    log("FRAME %s cast=%s resolution=%s beam=%s LED=%s position=%.3f %.3f %.3f",
        step,tostring(shadows),tostring(res),tostring(getVisibility(light)),tostring(getVisibility(q.d.led)),x,y,z)
    assert(getVisibility(light) and getVisibility(q.d.led),"PIR not lit")
    if step=="control" then assert(not shadows,"control still casting")
    else assert(shadows and res==512,"shadow map lost") end
end
local function run(q,m,p)
    if q.stage==0 then
        local env=assert(_G[id])
        assert(env.RFS.ready and not m.environment.isSunOn,"night fixture")
        local key,d=next(env.RFS.core.byId)
        assert(d and not next(env.RFS.core.byId,key),"expected one restored light")
        q.d=d
        local a=d.anchor
        local on,res=getLightCastingShadowMap(d.beam)
        log("RESTORED id=%s shadow=%s resolution=%s",key,tostring(on),tostring(res))
        assert(on and res==512,"no authored shadows on restored lamp")
        local floor=getTerrainHeightAtWorldPos(g_terrainNode,a.x+2.4*a.nx,0,a.z+2.4*a.nz)
        local n=loadI3DFile(q.dir.."target.i3d",false,false,false)
        assert(n and n~=0,"target")
        q.n=n
        link(getRootNode(),n)
        setTranslation(n,a.x+2.4*a.nx,floor+.18,a.z+2.4*a.nz)
        setDirection(n,a.nx,0,a.nz,0,1,0)
        p:setCurrentHandTool(nil,true)
        local x,z=a.x+5.8*a.nx+3.8*a.nz,a.z+5.8*a.nz-3.8*a.nx
        p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
        face(p,a)
        q.stage=1
    elseif q.stage==1 and q.age>1800 then
        local a=q.d.anchor
        local x,z=a.x+5.8*a.nx+3.3*a.nz,a.z+5.8*a.nz-3.3*a.nx
        p:teleportTo(x,getTerrainHeightAtWorldPos(g_terrainNode,x,0,z)+.04,z,true,true)
        face(p,a)
        q.stage=2
    elseif q.stage==2 and q.age>3400 then
        face(p,q.d.anchor)
        show(q,p,"authored")
        q.stage=3
    elseif q.stage==3 and q.age>13700 then
        setLightShadowMap(q.d.beam,false,512)
        q.stage=4
    elseif q.stage==4 and q.age>14700 then
        show(q,p,"control")
        q.stage=5
    elseif q.stage==5 and q.age>24600 then
        setLightShadowMap(q.d.beam,true,512)
        q.stage=6
    elseif q.stage==6 and q.age>25400 then
        show(q,p,"restored")
        q.stage=7
    elseif q.stage==7 and q.age>35100 then
        assert(not getVisibility(q.d.beam),"beam timeout")
        log("PASS motion hold ended normally")
        q.stage=8
    else return end
    if q.stage==1 then q.age=0 end
end
function qa:update(dt)
    local m=g_currentMission
    if not m or not g_localPlayer or not m.isRunning or not guarded(m) or self.stage==9 then return end
    self.age=self.age+dt
    if self.stage==0 and self.age<4000 then return end
    if self.stage==8 or self.age>43000 then
        if self.n and entityExists(self.n) then delete(self.n) end
        self.stage=9
        log("EXIT isolated 18")
        doExit()
        return
    end
    local ok,err=pcall(run,self,m,g_localPlayer)
    if not ok then log("FAIL %s",tostring(err));self.stage=8 end
end
addModEventListener(qa)
