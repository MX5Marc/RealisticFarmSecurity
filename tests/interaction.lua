-- Offline fault-injection fixture. The flat test wall and fake mover cannot
-- demonstrate GIANTS collision response, lighting, audio or real input timing.
local base=arg[0]:match("^(.*[/\\])").."../FS25_DM_RealisticFarmSecurity/scripts/"
g_currentModName="FS25_DM_RealisticFarmSecurity"
g_currentModDirectory=""
CollisionFlag={STATIC_OBJECT=2,BUILDING=4096,TERRAIN=256,TREE=2048,ROAD=8192,VEHICLE=65536,DYNAMIC_OBJECT=262144,TRAFFIC_VEHICLE=524288}
RigidBodyType={STATIC=1}
local objects,activeSound,menu={},false,false
local function mesh()
    local n={}
    objects[n]=true
    return n
end
function entityExists(n) return objects[n]==true end
function getIsAddedToPhysics(n) return n.added==true end
function removeFromPhysics(n) assert(n.added); n.added=false end
function getRootNode() return 1 end
function getChild(n,key) if not n[key] then n[key]=mesh() end return n[key] end
function clone(n) assert(entityExists(n)); return mesh() end
function link() end
function setDirection() end
function setTranslation() end
function setVisibility(n,b) assert(entityExists(n)); n.visible=b end
function delete(n) assert(entityExists(n)); objects[n]=nil end
function createSample() return mesh() end
function loadSample() end
function playSample(n,loops) assert(loops==1 and not activeSound); activeSound=true end
function stopSample(_,delay,fade) assert(delay==0 and fade==0); activeSound=false end
function getRigidBodyType() return 1 end
function table.find(t,v) for i,o in ipairs(t) do if o==v then return i end end end
function addModEventListener() end
MessageType={PAUSE=1,PLAYER_PRE_TELEPORT=2}
g_messageCenter={subscribe=function() end,unsubscribeAll=function() end}
Logging={info=function() end,warning=function() end}
g_gui={getIsGuiVisible=function() return menu end}
local labels={}
for line in io.lines(base.."../modDesc.xml") do
    local key,value=line:match('<text name="([^"]+)"><en>([^<]+)</en>')
    if key then labels[key]=value end
end
g_i18n={getText=function(_,s) return labels[s] or s end}
g_savegameController={getIsSaving=function() return false end}
g_sleepManager={getIsSleeping=function(self) return self.sleeping==true end}
FSCareerMissionInfo={saveToXMLFile=function() end}
Utils={appendedFunction=function(original,after)
    return function(...) original(...); after(...) end
end}
local host={rootNode=mesh(),id="placeable-4",owner=1}
function host:getOwnerFarmId() return self.owner end
function host:getUniqueId() return self.id end
local tools={}
local m={missionDynamicInfo={isMultiplayer=false},isRunning=true,environment={isSunOn=false,currentDay=2,currentMonotonicDay=2,dayTime=7200000}}
g_currentMission=m
m.environment.currentDayInPeriod,m.environment.currentPeriod,m.environment.currentYear=1,3,1
m.getEffectiveTimeScale=function() return g_sleepManager.sleeping and 5000 or 5 end
m.handToolSystem={getHandToolByUniqueId=function(_,id) return tools[id] end}
m.placeableSystem={getPlaceableByUniqueId=function(_,id) if id==host.id then return host end end}
m.getNodeObject=function(_,n) if n==host.rootNode then return host end end
m.showBlinkingWarning=function(_,text) m.text=text end
local rows,help,blocking={},true,false
m.hud={isVisible=true,fadeFollowDelay=0,getIsFading=function() return false end,
    inputHelp={getVisible=function() return help end},ingameMessage={getVisible=function() return blocking end}}
m.addExtraPrintText=function(_,line) rows[#rows+1]=line end
g_farmlandManager={getOwnerIdAtWorldPosition=function() return 1 end}
local wall=true
function raycastClosest(x,y,z,dx,dy,dz,length,cb,receiver)
    if wall and dz<0 and z>0 and -z/dz<=length then
        local dist=-z/dz
        receiver[cb](receiver,host.rootNode,x+dist*dx,y+dist*dy,0,dist,0,0,1)
    end
end
local p={carriedHandTools={},inputComponent={moveForward=0},mover={},x=0,y=0,z=1}
g_localPlayer=p
p.getFarmId=function() return 1 end
p.getIsInVehicle=function() return false end
p.getCurrentVehicle=function() end
p.getHeldHandTool=function() return p.currentHandTool end
p.getIsCarryingHandTool=function(_,o) return table.find(p.carriedHandTools,o)~=nil end
p.getIsControlled=function() return true end
p.getPosition=function() return p.x,p.y,p.z end
p.getLookRay=function() return p.x,p.y+1.6,p.z,0,0,-1 end
p.getCanPickupHandTool=function() return false end
p.mover.getIsPhysicsEnabled=function() return true end
p.mover.getPosition=p.getPosition
local original=function() return 7,8,9 end
p.mover.updateDeltas=original
for _,file in ipairs({"Electricity","ElectricityStore","Coverage","Climb","WallMeter","DoorLocks","GateLocks","Surveillance","Security","HandTool"}) do dofile(base..file..".lua") end
local S,T=RFS,SecurityHandTool
local function make(kind,id)
    local o={configFileName="items/"..kind..".xml",id=id,graphicalNode=mesh(),holder=p}
    function o:getHolder() return self.holder end
    function o:getCarryingPlayer() return self.holder end
    function o:getUniqueId() return self.id end
    function o:getOwnerFarmId() return 1 end
    function o:getIsHeld() return p.currentHandTool==self end
    function o:setHolder(to)
        assert(to==nil and self.holder==p)
        table.remove(p.carriedHandTools,assert(table.find(p.carriedHandTools,self)))
        self.holder=nil
    end
    tools[id]=o
    table.insert(p.carriedHandTools,o)
    T.onLoad(o)
    return o
end
local function equip(o)
    if p.currentHandTool then T.onHeldEnd(p.currentHandTool) end
    p.currentHandTool=o
    T.onHeldStart(o)
end
local function tick(n)
    for _=1,n do
        rows={}
        m.environment.dayTime=m.environment.dayTime+50*m:getEffectiveTimeScale()
        S:update(50)
    end
end
local function usage() return RFS_SecurityAPI:getElectricityUsage(1) end
local function observe(status)
    local result=RFS_SecurityAPI:getSecurityAtPosition(1,0,1,4)
    assert(result.status==status,result.status.." expected "..status)
end
S:loadMap();tick(1)
local lamp,drill,ladder=make("lamp","a"),make("drill","b"),make("ladder","c")
equip(lamp)
host.owner=2;S.press(lamp);assert(not S.pending);host.owner=1
S.press(lamp);assert(S.pending);observe("none")
assert(usage().kWh==0 and #usage().devices==0)
S.press(lamp);assert(not S.pending and lamp.holder==p)
S.press(lamp);equip(drill)
T.activate(drill,nil,1);tick(10);assert(activeSound)
S:onPause(true);assert(not activeSound and S.elapsed==0 and not drill.rfs.pressed)
T.activate(drill,nil,1);tick(10);assert(activeSound)
T.activate(drill,nil,0);tick(1);assert(S.elapsed==0 and not activeSound)
T.activate(drill,nil,1);tick(10);p.x=.3;tick(1);assert(not activeSound and S.elapsed==0)
p.x=0;tick(5);equip(ladder);assert(not activeSound and S.elapsed==0)
equip(drill);T.activate(drill,nil,1);tick(20)
T.saveToXMLFile(lamp,{},"x")
assert(not activeSound and not S.pending and lamp.holder==p)
observe("none")
equip(lamp);S.press(lamp);equip(drill);T.activate(drill,nil,1);tick(83)
assert(S.pending and activeSound and lamp.holder==p)
assert(#rows==0)
tick(1);assert(not S.pending and not activeSound and not lamp.holder)
assert(usage().currentW==.5 and usage().onMs==0)
assert(#rows==3 and rows[1]=="Standby   0.5 W" and rows[2]=="This month   0.000 Wh")
tick(10);assert(#p.carriedHandTools==2 and p.carriedHandTools[p.currentHandToolIndex]==drill)
assert(not T.overview(lamp,function() return true end))
observe("verified")
wall=false;observe("unknown");wall=true
assert(not S.core.active.a)
p.z=3;tick(7);assert(S.core.active.a and lamp.rfs.mesh.beam.visible)
assert(usage().currentW==50 and usage().activations==1)
assert(#rows==3 and rows[1]=="Lamp on   50 W")
local on,standby=usage().onMs,usage().standbyMs
g_sleepManager.sleeping=true
tick(1)
assert(not S.core.active.a and usage().currentW==.5 and usage().onMs==on and #rows==0)
assert(usage().standbyMs==standby+250000)
g_sleepManager.sleeping=false
tick(7); p.z=2; tick(7)
assert(usage().isOn and usage().activations==2)
on=usage().onMs
m.environment.dayTime=m.environment.dayTime+10000000
tick(1)
assert(not usage().isOn and usage().onMs==on)
tick(7);p.z=3;tick(7);assert(usage().isOn)
m.environment.isSunOn=true;tick(1);assert(not lamp.rfs.mesh.beam.visible);observe("none")
assert(usage().currentW==.5)
do
    local originalLook,originalCast,originalFarm,originalSeat=p.getLookRay,raycastClosest,p.getFarmId,p.getIsInVehicle
    local function absent() tick(1);assert(#rows==0,"unexpected inspection") end
    help=false;absent();help=true
    menu=true;absent();menu=false
    blocking=true;absent();blocking=false
    m.hud.fadeFollowDelay=1;absent();m.hud.fadeFollowDelay=0
    m.hud.isVisible=false;absent();m.hud.isVisible=true
    p.getFarmId=function() return 2 end;absent();p.getFarmId=originalFarm
    p.getIsInVehicle=function() return true end;absent();p.getIsInVehicle=originalSeat
    p.getLookRay=function() end;absent()
    p.getLookRay=function() return 0,1.6,3,0,0,1 end;absent()
    p.getLookRay=function() return 0,1.6,-2,0,0,1 end;absent()
    p.getLookRay=function() return 0,1.6,8.1,0,0,-1 end;absent()
    p.getLookRay=function() return .25,1.6,4,0,0,-1 end;absent()
    p.getLookRay=originalLook
    raycastClosest=function(x,y,z,dx,dy,dz,len,cb,receiver)
        if z>1 and dz<0 then receiver[cb](receiver,host.rootNode,0,1.6,1,1,0,0,1) end
    end
    absent();raycastClosest=originalCast
    S.core.meter.failure="invalidHistory";tick(1);assert(#rows==1 and rows[1]=="Meter unavailable")
    S.core.meter.failure=nil
    tick(3)
    local u=usage()
    assert(#rows==3 and rows[1]=="Standby   0.5 W")
    assert(rows[2]==string.format("This month   %.3f Wh",(u.onMs*50+u.standbyMs*.5)/3600000))
    assert(rows[3]==string.format("Lit   0 h 00 m %02d s",math.floor(u.onMs/1000)))
    print("PASS F1 commission, motion, standby, energy, time, visibility, aim, obstruction, vehicles, ownership and invalid history")
    local second=make("lamp","d")
    p.x,p.z=.32,1
    equip(second);S.press(second);equip(drill);T.activate(drill,nil,1);tick(84)
    assert(not second.holder and usage().currentW==1)
    assert(rows[1]=="Standby   0.5 W" and rows[2]=="This month   0.000 Wh")
    -- Both housings are within tolerance. Read only the more closely aimed one.
    p.x=.15;tick(1);assert(rows[2]~="This month   0.000 Wh")
    p.x=.17;tick(1);assert(rows[2]=="This month   0.000 Wh")
    S.unregister(second);tick(1);assert(rows[2]~="This month   0.000 Wh" and #rows==3)
    p.x=.32;absent()
    p.x,p.z=0,3
    print("PASS F1 isolates two adjacent lamps and clears on removal")
end
m.environment.isSunOn=false
local saved={}
local xml={setValue=function(_,k,v) saved[k]=v end,getValue=function(_,k) return saved[k] end,hasProperty=function(_,k) return saved[k.."#version"]~=nil end}
T.saveToXMLFile(lamp,xml,"row."..g_currentModName..".rfsKit")
local display=make("meter","monitor")
do
    p.x,p.z=.2,1
    equip(display);S.press(display);assert(not S.pending,"lamp overlap")
    p.x=.65
    S.press(display);assert(S.pending);S.press(display);assert(not S.pending)
    local function fit(o)
        equip(o);S.press(o);assert(S.pending)
        equip(drill);T.activate(drill,nil,1);tick(84)
        assert(not S.pending and not o.holder and S.monitors[o] and not S.core.byId[o.id])
        T.activate(drill,nil,0);tick(1)
    end
    fit(display)
    assert(rows[1]=="Security devices only" and rows[2]=="Partial readings" and rows[3]:match("Now "))
    assert(S.monitors[display].digits==string.format("%07d",math.floor(usage().kWh*1000+.5)))
    local summary=RFS_SecurityAPI:getElectricitySummary(1)
    assert(summary.connectedCount==1 and summary.todayKWh>0 and math.abs(summary.kWh-usage().kWh)<1e-10)
    local other=make("meter","other")
    p.x=1.25;fit(other)
    local calls,estimated=0,nil
    m.rffElectricityApi={getApiVersion=function() return 1 end,getElectricityUsage=function(_,farm,period)
        calls=calls+1
        local past=period<15
        return {schemaVersion=1,farmId=farm,period=period,status="ok",closed=past,complete=true,
            kWh=past and 3 or 1.234,currentW=50.5,connectedCount=2,activeCount=1,todayKWh=.4,estimated=estimated==period}
    end}
    tick(1)
    assert(calls==2 and rows[1]=="RFA metered loads" and rows[2]=="Now 50.5 W" and rows[3]=="Active 1 / 2")
    assert(rows[4]=="Today 400.000 Wh" and rows[5]=="Month 1.234 kWh" and rows[6]=="Last month 3.000 kWh")
    assert(S.monitors[display].digits=="0001234" and S.monitors[other].digits=="0001234")
    assert(display.rfs.mesh.seg11.visible and not display.rfs.mesh.seg17.visible)
    estimated=15;tick(8);assert(rows[1]=="RFA metered loads (est.)")
    estimated=14;tick(8);assert(rows[1]=="RFA metered loads (est.)")
    m.rffElectricityApi.getElectricityUsage=function() error("failed") end
    tick(8);assert(rows[1]=="Meter unavailable" and S.monitors[other].digits=="-------")
    m.rffElectricityApi.getApiVersion=function() error("failed version") end
    tick(8);assert(rows[1]=="Meter unavailable" and not display.rfs.mesh.pulse.visible)
    m.rffElectricityApi=nil
    S.unregister(other);p.x=.65;tick(1);assert(rows[1]=="Security devices only")
    T.saveToXMLFile(display,xml,"meter."..g_currentModName..".rfsKit")
    print("PASS meter placement, standalone and combined readings, two displays, LCD segments, failure and removal")
end
local old=RFS_SecurityAPI
S:deleteMap();S:loadMap()
T.onPostLoad(lamp,{xmlFile=xml,key="row"})
T.onPostLoad(display,{xmlFile=xml,key="meter"})
tick(1);observe("verified")
assert(S.monitors[display] and not display.holder and #usage().devices==1 and rows[1]=="Security devices only")
assert(old:getSecurityAtPosition(1,0,1,4).status=="unavailable")
assert(old:getElectricityUsage(1).status=="unavailable" and usage().currentW==.5)
host.owner=2;observe("none");tick(24);assert(not lamp.rfs.anchor and T.overview(lamp,function() return true end))
assert(not S.monitors[display] and not display.rfs.anchor and T.overview(display,function() return true end))
print("PASS saved meter anchor, restored identity, no PIR registration, invalid owner recovery")
local past=usage()
tick(24);assert(past.currentW==0 and past.standbyMs>0 and usage().kWh==past.kWh)
observe("none")
print("PASS synthetic purchase-ID lifecycle, cancel, hold, commit, light, save callbacks, stale API, invalid host, full inventory")
host.owner=1
p.x,p.z=0,1.32
local C=RFS_Climb
ladder.rfs.anchor={x=0,y=0,z=.9,nx=0,nz=1,lean=math.rad(14),farmId=1}
local a=ladder.rfs.anchor
p.capsuleController={getRadius=function() return .35 end,getSkinWidth=function() return .07 end,getTotalHeight=function() return 1.8 end}
assert(C.clearOf(a,p)); p.z=.98; assert(not C.clearOf(a,p))
p.z=a.z-20; assert(C.clearOf(a,p),"distant player behind wall")
p.z=a.z-.6; assert(not C.clearOf(a,p),"upper capsule overlaps")
p.z=1.32
assert(not C.start(ladder,p))
local body=mesh()
ladder.rfs.body=body
assert(not C.start(ladder,p))
body.added=true
p.mover.isGrounded=true
local i=p.inputComponent
local ladders={[ladder]=true}
local function walk(forward,side,wx,wz,n)
    i.lastMoveForward,i.lastMoveRight,i.lastWorldDirectionX,i.lastWorldDirectionZ=forward,side,wx,wz
    for j=1,n do C.approachLadder(p,ladders,50) end
end
walk(1,0,0,1,8);assert(not C.active)
walk(-1,0,0,-1,8);assert(not C.active)
walk(1,1,0,-1,8);assert(not C.active)
walk(1,0,1,0,8);assert(not C.active)
p.x=.22;walk(1,0,0,-1,8);assert(not C.active);p.x=0
menu=true;walk(1,0,0,-1,8);assert(not C.active);menu=false
p.mover.isGrounded=false;walk(1,0,0,-1,8);assert(not C.active);p.mover.isGrounded=true
walk(1,0,0,-1,2);assert(not C.active)
walk(0,0,0,0,1);walk(1,0,0,-1,2);assert(not C.active)
walk(1,0,0,-1,1);assert(C.active and C.active.tool==ladder)
local function move(axis)
    p.inputComponent.moveForward=axis
    local x,y,z=p.mover:updateDeltas(50)
    assert(math.abs(y)<.041)
    p.x,p.y,p.z=p.x+x,p.y+y,p.z+z
end
for j=1,30 do move(1) end
local middleZ,middleY=p.z,p.y
  -- An unconsumed previous frame or a collision leaves residual alignment
  -- error. Neither axis may move at rest, even if the error persists.
  p.z=middleZ+.019
  for j=1,80 do move(0) end
  assert(p.z==middleZ+.019 and p.y==middleY,"idle rail correction")
  p.z=middleZ
for j=1,50 do move(1) end
assert(p.y>2.2 and p.y<=2.24 and C.clearOf(a,p))
assert(math.abs(middleZ-p.z-(p.y-middleY)*math.tan(math.rad(14)))<.005,"follow inclined rails")
equip(drill);local y=p.y;move(0);assert(p.y==y)
menu=true;move(1);assert(p.y==y);menu=false
  for j=1,70 do move(1) end
  local atTop=p.z
  for j=1,40 do move(1);move(0) end
  assert(p.y>=2.238 and p.y==y and p.z==atTop,"moving at top stop")
for i=1,70 do if C.active then move(-1) end end
assert(not C.active and p.mover.updateDeltas==original and p.y<.08)
assert(C.start(ladder,p));C.leave(ladder)
assert(p.mover.updateDeltas==original and not p.requestToEnterVehicle)
local function enter() return "enter" end
p.requestToEnterVehicle=enter
assert(C.start(ladder,p))
local during=p.requestToEnterVehicle
p.requestToEnterVehicle=function(...) return during(...) end
assert(not p:requestToEnterVehicle())
for i=1,8 do move(1) end
p.inputComponent.moveForward=-1
for i=1,24 do if C.active then p.mover:updateDeltas(50) end end
assert(not C.active and p:requestToEnterVehicle()=="enter")
S.ladders[ladder]=true
S.registered[ladder]=true
S:deleteMap()
assert(not body.added and not entityExists(body) and not ladder.rfs.body and not next(S.ladders))
print("PASS synthetic approach, signed climb, tool switch, menu hold, descent, cleanup")

-- Exercise mission boundaries and invalid targets independently of the
-- optional in-game observer. No network, player input or rendering here.
p.x,p.y,p.z=0,0,1.3
local baseView=mesh()
local activeView=baseView
p.getCurrentCameraNode=function() return baseView end
function createCamera() return mesh() end
g_cameraManager={
    addCamera=function(_,n) n.registered=true end,
    getActiveCamera=function() return activeView end,
    setActiveCamera=function(_,n) assert(n==baseView or n.registered);activeView=n end,
    removeCamera=function(_,n) assert(n.registered and activeView~=n);n.registered=nil end
}
function playSample(_,loops) assert(loops==0 or loops==1); activeSound=true end
function setSampleVolume(_,v) assert(v>=0 and v<=1) end
S:loadMap(); tick(2)
local camera,alarm,key,remote=make("camera","camera"),make("alarm","alarm"),make("padlock","lock"),make("remote","remote")
local function fit(o,x)
    p.x=x; equip(o); S.press(o);assert(S.pending)
    equip(drill);T.activate(drill,nil,1);tick(86);T.activate(drill,nil,0)
    assert(S.units[o] and not o.holder and not S.core.byId[o.id])
end
fit(camera,0);fit(alarm,1)
local api=RFS_SecurityAPI
assert(usage().currentW==6 and #usage().devices==2)
assert(api:getSurveillanceAtPosition(1,0,1,5).devices[1].type=="camera")
assert(api:getSurveillanceAtPosition(2,0,1,5).status=="none")
assert(api:getSurveillanceAtPosition(1,0,1,-1).status=="none")
assert(api:getSurveillanceAtPosition(1,0/0,1,4).status=="unknown")
assert(api:getSurveillanceForAsset(1,{kind="vehicle",uniqueId="van",x=0,y=1,z=4,farmId=2}).status=="unknown")
assert(api:getSurveillanceForAsset(1,{kind="vehicle",uniqueId="van",x=0,y=1,z=4}).z==4)
observe("none")
equip(remote);tick(1);S.press(remote)
assert(alarm.rfs.anchor.mode=="armed")
p.z=2;tick(190)
assert(not activeSound and not S.sirenOn and #api:getSurveillanceAtPosition(1,0,1,5).devices==1)
tick(20)
assert(#api:getSurveillanceAtPosition(1,0,1,5).devices==2)
local actualRay=raycastClosest
function raycastClosest(x,y,z,dx,dy,dz,length,cb,receiver)
    if dz>0 then receiver[cb](receiver,host.rootNode,x,y,z+.5,.5,0,0,-1)
    else actualRay(x,y,z,dx,dy,dz,length,cb,receiver) end
end
p.z=2.7; tick(8);assert(not activeSound and api:getSurveillanceAtPosition(1,0,1,5).status=="none")
m.vehicleSystem={getVehicleByUniqueId=function(_,id) if id=="van" then return host end end}
assert(api:getSurveillanceForAsset(1,{kind="vehicle",uniqueId="van",x=0,y=1,z=5}).status=="verified")
assert(api:getSurveillanceForAsset(1,{kind="vehicle",uniqueId="tractor",x=0,y=1,z=5}).status=="none")
raycastClosest=actualRay
p.z=3.2;tick(8);assert(activeSound and S.sirenOn and usage().currentW==17)
S:onPause(true);assert(not activeSound);S:onPause(false);tick(1);assert(activeSound)
tick(210);assert(not activeSound and usage().currentW==6)
p.z=3.8;tick(10);assert(not activeSound)
tick(105);p.z=4.3;tick(8);assert(activeSound)
S.press(remote);assert(not activeSound and alarm.rfs.anchor.mode=="disarmed")
do
local hand,pitch=mesh(),mesh()
p.camera={isFirstPerson=true,pitchNode=pitch}
local graphics={model={rootNode=mesh(),thirdPersonRightHandNode=hand,isVisible=false}}
function graphics:getModelVisibility() return self.model.isVisible end
function graphics:setModelVisibility(v,bend) assert(bend);self.model.isVisible=v end
p.graphicsComponent=graphics
remote.rootNode,remote.handNode=mesh(),mesh()
remote.rootNode.parent=pitch
function getParent(n) return n.parent end
function remote:detachTool() self.rootNode.parent=nil;setVisibility(self.rootNode,false) end
function remote:attachToolToHand() assert(not self.rootNode.parent);self.rootNode.parent=hand;return true end
function remote:attachTool()
    assert(not self.rootNode.parent and self:getIsHeld())
    self.rootNode.parent=p.camera.isFirstPerson and pitch or hand
    setVisibility(self.rootNode,true)
end
local function restored()
    assert(not graphics:getModelVisibility() and remote.rootNode.parent==pitch and remote.rootNode.visible)
end
S.press(remote); T.nextDevice(remote,nil,1); S.press(remote)
assert(S.view and activeView==S.view.node)
assert(graphics:getModelVisibility() and remote.rootNode.parent==hand and remote.rootNode.visible)
local node=activeView
menu=true; tick(1);menu=false;assert(activeView==baseView and not entityExists(node))
restored()
S.press(remote);p.x=1.5;tick(1);assert(activeView==baseView)
restored()
S.press(remote);activeView=mesh();tick(1);assert(not S.view and activeView~=baseView)
restored()
activeView=baseView
S.press(remote);S:onPause(true);restored();S:onPause(false)
S.press(remote);S:onTeleport(p);restored()
S.press(remote);S.press(remote);restored()
graphics.model.isVisible=true
S.press(remote);S.press(remote)
assert(graphics:getModelVisibility() and remote.rootNode.parent==pitch)
remote.rootNode.parent=hand
p.camera.isFirstPerson=false
S.press(remote);S.press(remote)
assert(graphics:getModelVisibility() and remote.rootNode.parent==hand)
graphics.model.isVisible=false
p.camera.isFirstPerson=true
remote.rootNode.parent=pitch
S.press(remote)
-- The game has already detached the old tool by onHeldEnd.
remote:detachTool()
equip(drill)
assert(activeView==baseView and not graphics:getModelVisibility() and not remote.rootNode.parent)
p.camera,p.graphicsComponent=nil,nil
print("PASS CCTV first/third person, controller grip, prior visibility, movement, pause, teleport and tool change")
end
print("PASS controller, live view ownership, motion, grace, occlusion, cooldown, re-arm and silence")

local function leaf()
    return {animation={time=0,direction=0},getCanBeTriggered=function() return true end,
        setDirection=function(self,value) self.animation.direction=value end}
end
local gate={animatedObjects={leaf(),leaf()},root=mesh(),metadata={gate={}},getId=function() return "GATE" end,
    getIsReversed=function() return false end,getStartPos=function() return 0,0,7 end,getEndPos=function() return 2,0,7 end}
local fence={getSegments=function() return {gate} end}
host.spec_newFence,gate.fence={},fence
host.getFence=function() return fence end
m.placeableSystem.placeables={host}
local land=true
g_farmlandManager.getIsOwnedByFarmAlongLine=function() return land end
local first,second=gate.animatedObjects[1],gate.animatedObjects[2]
local oldDir=first.setDirection
p.x,p.z=1,8.5
equip(key)
second.animation.time=1; S.press(key);assert(key.holder)
second.animation.time=0; second.animation.direction=1; S.press(key);assert(key.holder)
second.animation.direction=0; land=false; S.press(key);assert(key.holder)
land=true; S.press(key);assert(not key.holder and api:getGateLocks(1).status=="verified")
first:setDirection(1); second:setDirection(1)
assert(first.animation.direction==0 and second.animation.direction==0 and not first:getCanBeTriggered())
local locks=api:getGateLocks(1)
locks.devices[1].ex=22
assert(api:getGateLocks(1).devices[1].ex==2 and api:getGateLocks(2).status=="none")
for _,o in ipairs({camera,alarm,key}) do T.saveToXMLFile(o,xml,o.id.."."..g_currentModName..".rfsKit") end
S:deleteMap()
assert(first.setDirection==oldDir and first:getCanBeTriggered() and api:getGateLocks(1).status=="unavailable")
S:loadMap()
for _,o in ipairs({camera,alarm,key}) do T.onPostLoad(o,{xmlFile=xml,key=o.id}) end
equip(remote);tick(3)
assert(not first:getCanBeTriggered() and alarm.rfs.anchor.mode=="armed" and not S.sirenOn)
assert(api:getSurveillanceAtPosition(1,0,1,5).status=="unavailable")
local savedHook=first.setDirection
first.setDirection=function(self,dir) return savedHook(self,dir) end
local wrapper=first.setDirection
tick(22)
assert(first.setDirection==wrapper and not key.rfs.anchor and first:getCanBeTriggered())
first:setDirection(1);assert(first.animation.direction==1)
first.animation.direction=0
T.onPostLoad(key,{xmlFile=xml,key=key.id});tick(22)
assert(not first:getCanBeTriggered())
land=false; tick(22)
assert(first:getCanBeTriggered() and not key.rfs.anchor)
land=true;gate.getEndPos=function() return 2.2,0,7 end
T.onPostLoad(key,{xmlFile=xml,key=key.id});tick(22)
assert(first:getCanBeTriggered() and not key.rfs.anchor)
S:deleteMap()
print("PASS lock ownership, multi-leaf blocking, open/moving rejection, changed gate, later wrappers and reload")

-- A small lamp and camera 35 cm apart must fit in either restore order.
for i=1,2 do
    S:loadMap();tick(1)
    local small=make("lamp","light"..i)
    local lens=make("camera","lens"..i)
    local function mount(o,x)
        p.x,p.z=x,1.3;equip(o);S.press(o);assert(S.pending)
        equip(drill);T.activate(drill,nil,1);tick(86);T.activate(drill,nil,0)
        assert(o.rfs.anchor)
    end
    if i==1 then mount(lens,0);mount(small,.35) else mount(small,.35);mount(lens,0) end
    S:deleteMap()
end
print("PASS small fitting spacing in both registration orders")

-- A closed plane at Z=0. Adjacent shutters share a native saveId but
-- have different triggers. Movable panels sit below their animation nodes.
do
    local originalCast,originalBody=raycastClosest,getRigidBodyType
    local triggerOwner=g_farmlandManager.getOwnerIdAtWorldPosition
    RigidBodyType.KINEMATIC=2
    function getParent(n) return n.parent or 0 end
    function getName(n) return n.name end
    function getWorldTranslation(n) return n.tx,n.ty,n.tz end
    local function makeDoor(x,kind)
        local trigger=mesh()
        trigger.tx,trigger.ty,trigger.tz,trigger.name=x,1,0,"doorZone"..x
        local root,part=mesh(),mesh()
        root.parent,part.parent,part.name=host.rootNode,root,"doorCol"
        local o=leaf()
        o.saveId="AnimatedObject_garage"
        o.triggerNode=trigger
        o.controls={posAction="ACTIVATE_HANDTOOL",posActionText="action_openDoor",negActionText="action_closeDoor"}
        if kind=="clip" then o.animation.clipRootNode=root
        elseif kind=="spline" then o.rollingGateAnimations={{segmentsByLength={{segments={{node=root}}}}}}
        else o.animation.parts={{node=root}} end
        return o,part
    end
    local pair,firstPanel=makeDoor(0)
    local double,secondPanel=makeDoor(.2)
    pair.animation.parts[2]=double.animation.parts[1]
    local shutter,rollingPanel=makeDoor(4,"clip")
    local spline,splinePanel=makeDoor(8,"spline")
    local slider,leftPanel=makeDoor(12)
    local nextSlide,rightPanel=makeDoor(16)
    slider.animation.parts[2]=nextSlide.animation.parts[1]
    slider.getCanBeTriggered=function() return pair.animation.time==0 end
    local other,otherPanel=makeDoor(20)
    other.controls.posActionText,other.controls.negActionText="Lights on","Lights off"
    local structure={pair,shutter,spline,slider,nextSlide,other}
    host.spec_animatedObjects={animatedObjects=structure}
    host.spec_newFence=nil
    local surfaces={[0]=firstPanel,[.2]=secondPanel,[4]=rollingPanel,[8]=splinePanel,[12]=leftPanel,[16]=rightPanel,[20]=otherPanel}
    local obstruction=mesh()
    local blocked=false
    function getRigidBodyType(node) return node==obstruction and 1 or 2 end
    function raycastClosest(x,y,z,dx,dy,dz,length,cb,receiver,mask)
        local panel=surfaces[x]
        if blocked and mask~=CollisionFlag.BUILDING then panel=obstruction; z=z*.5 end
        if panel and dz<0 and z>0 and z<=length then receiver[cb](receiver,panel,x,y,0,z,0,0,1) end
    end
    S:loadMap();tick(1)
    local pub=RFS_SecurityAPI
    local function report() return pub:getBuildingSecurity(1,host.id) end
    assert(report().coverage=="none" and report().total==5)
    assert(pub:getBuildingSecurity(2,host.id).status=="unknown")
    assert(pub:getBuildingSecurity(1,"missing").coverage==nil)
    local a1,a2,a3,a4,a5=make("padlock","01"),make("padlock","02"),make("padlock","03"),make("padlock","04"),make("padlock","05")
    local function fitLock(o,x,ok)
        p.x,p.y,p.z=x,0,1.4
        equip(o); S.press(o)
        assert((o.holder==nil)==ok,"unexpected door result "..x)
    end
    blocked=true;fitLock(a1,0,false);blocked=false
    host.owner=2;fitLock(a1,0,false);host.owner=1
    g_farmlandManager.getOwnerIdAtWorldPosition=function() return 2 end
    fitLock(a1,0,false);g_farmlandManager.getOwnerIdAtWorldPosition=triggerOwner
    pair.animation.time=.5;fitLock(a1,0,false);pair.animation.time=0
    pair.animation.direction=1;fitLock(a1,0,false);pair.animation.direction=0
    pair.openingHours={};fitLock(a1,0,false);pair.openingHours=nil
    fitLock(a1,20,false)
    fitLock(a1,0,true);fitLock(a2,.2,false)
    pair:setDirection(1)
    assert(pair.animation.direction==0 and shutter:getCanBeTriggered() and report().coverage=="partial")
    fitLock(a2,4,true);fitLock(a3,8,true);fitLock(a4,12,true)
    nextSlide:setDirection(1)
    assert(nextSlide.animation.direction==0 and not nextSlide:getCanBeTriggered())
    fitLock(a5,16,true)
    local r=report()
    assert(r.coverage=="all" and r.locked==5 and #pub:getGateLocks(1).devices==0)
    assert(#pub:getDoorLocks(1).devices==5 and #pub:getDoorLocks(2).devices==0)
    r.devices[1].door="wrong";assert(report().devices[1].door~="wrong")
    other.controls.posActionText,other.controls.negActionText="action_closeGate","action_openGate"
    assert(report().coverage=="unknown" and not report().complete)
    T.saveToXMLFile(a4,xml,"slider."..g_currentModName..".rfsKit")
    T.saveToXMLFile(a2,xml,"roll."..g_currentModName..".rfsKit")
    S.unregister(a4);assert(not nextSlide:getCanBeTriggered() and not slider:getCanBeTriggered())
    S.unregister(a5);assert(slider:getCanBeTriggered() and nextSlide:getCanBeTriggered())
    m.rffSecurityApi={getApiVersion=function() return 1 end,getMonitoring=function(_,farm)
        return {schemaVersion=1,farmId=farm,status="inactive",enabled=false}
    end}
    equip(remote);tick(1)
    assert(rows[1]=="RFA monitoring   No contract" and report().locked>0)
    p.x,p.z=0,6;S.press(remote);assert(a1.rfs.anchor)
    p.z=1;blocked=true;S.press(remote);assert(a1.rfs.anchor)
    blocked=false;S.press(remote);assert(not a1.rfs.anchor and pair:getCanBeTriggered())
    m.rffSecurityApi=nil
    S:deleteMap()
    assert(pub:getDoorLocks(1).status=="unavailable" and pub:getBuildingSecurity(1,host.id).status=="unavailable")
    pair.animation.time=1
    S:loadMap()
    structure[1],structure[2]=structure[2],structure[1]
    T.onPostLoad(a4,{xmlFile=xml,key="slider"});T.onPostLoad(a2,{xmlFile=xml,key="roll"})
    blocked=true;tick(2);blocked=false
    assert(S.secured[slider] and S.secured[shutter] and not S.secured[pair])
    shutter.triggerNode.tx=5;tick(22);assert(not a2.rfs.anchor and shutter:getCanBeTriggered())
    host.owner=2;tick(22);assert(not a4.rfs.anchor and nextSlide:getCanBeTriggered())
    host.owner=1;S:deleteMap()
    host.spec_animatedObjects=nil
    raycastClosest,getRigidBodyType=originalCast,originalBody
    print("PASS double doors, rollers, splines, linked sliding leaves, inventory, blocked rays, owners, detached API, reordering and reload")
end

-- InputBinding rejects a duplicate trigger while a native door owns primary.
-- HandTool stores successful events and warns on binding the same action twice.
S:loadMap();tick(1)
InputAction={ACTIVATE_HANDTOOL="main",ACTIVATE_HANDTOOL_SECONDARY="cycle"}
g_inputBinding={setActionEventTextPriority=function() end,setActionEventText=function() end}
local control=make("remote","retry")
local blocked,attempts=true,0
control.actionEvents={}
function control:getIsActiveForInput() return true end
function control:registerActionEvents() T.onRegisterActionEvents(self) end
function control:addActionEvent(name,target,fn,up,down,continuous)
    assert(target==self and not self.actionEvents[name] and down and not up and not continuous)
    if name=="main" then
        attempts=attempts+1
        if blocked then return false end
    end
    self.actionEvents[name]={actionEventId=name}
    return true,name
end
equip(control);control:registerActionEvents();tick(20)
assert(control.actionEvents.cycle and not control.actionEvents.main and attempts<7)
blocked=false;tick(10)
assert(control.actionEvents.main and control.rfs.action=="main")
S:deleteMap()
print("PASS retry after door input conflict without duplicate secondary events")

-- Reproduce the dialog callback shapes from the GIANTS dialog classes.
-- A callback runs after closing the dialog. Back is option 0 or confirmed=false.
do
    local choose,confirm,input
    function utf8Strlen(value) return #value:gsub("[\128-\191]","") end
    OptionDialog={show=function(cb,body,title,options,initial)
        assert(not menu and #options==2 and options[1]=="Rename" and options[2]=="Remove and collect")
        menu=true
        choose=function(i) assert(menu);menu=false;cb(i) end
    end}
    TextInputDialog={show=function(cb,target,initial,prompt,ime,limit,button,args,body,filter)
        assert(not menu and not target and type(initial)=="string" and limit==24 and filter)
        menu=true
        input=function(value,ok) assert(menu);menu=false;cb(value,ok,args) end
    end}
    YesNoDialog={show=function(cb,target,body,title)
        assert(not menu and not target and body and title)
        menu=true
        confirm=function(ok) assert(menu);menu=false;cb(ok) end
    end}
    S:loadMap();p.x,p.y,p.z=0,0,1.3
    equip(control);tick(1)
    assert(rows[1]=="Monitoring   Standalone" and rows[2]:find("Check here") and rows[4]:find("None"))
    local lens,bell,light,monitor=make("camera","lens"),make("alarm","bell"),make("lamp","light"),make("meter","display")
    local function mount(o,x)
        p.x,p.z=x,1.3;equip(o);S.press(o);assert(S.pending)
        equip(drill);T.activate(drill,nil,1);tick(86);T.activate(drill,nil,0)
        assert(o.rfs.anchor and not o.holder)
    end
    mount(light,-1);mount(monitor,2);mount(lens,0);mount(bell,1)
    local manage
    drill.actionEvents={}
    drill.getIsActiveForInput=control.getIsActiveForInput
    drill.registerActionEvents=control.registerActionEvents
    function drill:addActionEvent(action,target,cb,up,down,continuous)
        assert(target==self and not self.actionEvents[action] and not up)
        if action=="cycle" then assert(down and not continuous);manage=function() cb(self,action,1) end
        else assert(not down and continuous) end
        self.actionEvents[action]={actionEventId=action}
        return true,action
    end
    drill:registerActionEvents()
    manage();choose(0);assert(not menu and bell.rfs.anchor)
    manage();choose(1);input(" North gate ",true);assert(bell.rfs.deviceName=="North gate")
    p.x=0
    manage();choose(1);input("West",false);assert(not lens.rfs.deviceName)
    manage();choose(1);input("  Cwrt\nGŵyn  ",true);assert(lens.rfs.deviceName=="Cwrt Gŵyn")
    local ns="lens."..g_currentModName..".rfsKit"
    T.saveToXMLFile(lens,xml,ns)
    local copy={configFileName=lens.configFileName,getOwnerFarmId=lens.getOwnerFarmId}
    T.onLoad(copy);T.onPostLoad(copy,{key="lens",xmlFile=xml})
    assert(copy.rfs.deviceName=="Cwrt Gŵyn" and copy.rfs.anchor and S.restore[copy])
    S.restore[copy]=nil
    local pub=RFS_SecurityAPI
    local function surveillance() return pub:getSurveillanceAtPosition(1,0,1,5) end
    assert(pub:getCapabilities().monitoring and surveillance().devices[1].name=="Cwrt Gŵyn")
    assert(surveillance().monitoring=="standalone")
    m.rffSecurityApi={getApiVersion=function() return 1 end}
    assert(surveillance().status=="verified" and surveillance().monitoring=="standalone")
    m.rffSecurityApi={getApiVersion=function() return 2 end,getMonitoring=function() error("unsupported") end}
    assert(surveillance().status=="verified" and surveillance().monitoring=="standalone")
    local status,nonce,alerts="inactive",0,{}
    local provider={getApiVersion=function() return 1 end}
    function provider:getMonitoring(farm)
        if status=="fail" then error("offline") end
        return {schemaVersion=1,farmId=farm+nonce,status=status,enabled=status=="active" or status=="grace"}
    end
    function provider:reportAlarm(farm,id,name)
        alerts[#alerts+1]={farm,id,name}
        error("phone unavailable")
    end
    m.rffSecurityApi=provider
    p.x,p.z=0,5
    equip(control);tick(8)
    assert(rows[1]=="RFA monitoring   No contract" and rows[2]:find("North gate"))
    assert(surveillance().status=="none" and surveillance().complete and #surveillance().devices==0)
    assert(pub:getSurveillanceForAsset(1,{kind="vehicle",uniqueId="van",x=0,y=1,z=5}).status=="none")
    S.press(control);assert(bell.rfs.anchor.mode=="disarmed")
    S.press(control,true);tick(1);S.press(control);assert(activeView==baseView and rows[2]:find("Cwrt Gŵyn"))
    S.press(control,true);tick(1)
    assert(rows[2]:find("Check here") and rows[3]:find("Covered") and rows[4]:find("Offline"))
    observe("verified")
    status="active";tick(8);S.press(control);tick(1)
    assert(rows[4]:find("CCTV  Covered") and rows[4]:find("Alarm  None"))
    p.x=30;tick(1);assert(rows[3]:find("None") and rows[4]:find("CCTV  None"))
    p.x=0;m.environment.isSunOn=true;tick(1);assert(rows[3]:find("Daylight"))
    m.environment.isSunOn=false
    S.press(control,true);S.press(control);tick(211)
    assert(#surveillance().devices==2)
    S.press(control,true);S.press(control);assert(activeView~=baseView)
    nonce=1;tick(1)
    assert(activeView==baseView and surveillance().status=="unknown" and not surveillance().complete)
    assert(bell.rfs.anchor.mode=="armed" and rows[1]=="RFA monitoring   Unavailable")
    nonce=0;status="fail";p.z=5.8;tick(8)
    assert(#alerts==0 and surveillance().status=="unknown" and bell.rfs.anchor.mode=="armed")
    m.rffSecurityApi=nil;tick(8)
    assert(surveillance().status=="unknown" and bell.rfs.anchor.mode=="armed")
    m.rffSecurityApi=provider;status="grace";tick(8)
    assert(rows[1]=="RFA monitoring   Grace period" and #surveillance().devices==2)
    p.z=6.2;tick(8)
    assert(S.sirenOn and #alerts==1 and alerts[1][1]==1 and alerts[1][2]=="bell" and alerts[1][3]=="North gate")
    S.press(control);tick(3);assert(activeView~=baseView and #alerts==1)
    status="suspended";tick(1)
    assert(activeView==baseView and not S.sirenOn and bell.rfs.anchor.mode=="disarmed")
    assert(surveillance().status=="none" and rows[1]=="RFA monitoring   Suspended")
    observe("verified")
    status="active";tick(8);assert(#surveillance().devices==1 and bell.rfs.anchor.mode=="disarmed")
    print("PASS standalone, optional RFA, F1 coverage here, grace alert once, transient failure, lost provider and suspension")

    equip(drill);p.x,p.z=0,2.1;manage();assert(not menu)
    p.z=1.3
    manage();choose(2);confirm(false);assert(lens.rfs.anchor)
    manage();choose(2);p.x=1;confirm(true);assert(lens.rfs.anchor and bell.rfs.anchor)
    p.x=0;manage();choose(2);host.owner=2;confirm(true);host.owner=1;assert(lens.rfs.anchor)
    manage();choose(2);equip(control);confirm(true);assert(lens.rfs.anchor)
    equip(drill);manage();choose(2);S:onTeleport(p);confirm(true);assert(lens.rfs.anchor)
    local free=false
    p.getCanPickupHandTool=function() return free end
    for _,o in ipairs({light,bell,lens,monitor}) do
        local drop=o.setHolder
        function o:setHolder(holder,noEventSend)
            if not holder then return drop(self,holder) end
            assert(holder==p and free and noEventSend and not self.holder)
            table.insert(p.carriedHandTools,self)
            self.holder=holder
        end
    end
    manage();choose(2);confirm(true)
    assert(not lens.rfs.anchor and not lens.holder and not S.units[lens] and surveillance().status=="none")
    assert(T.overview(lens,function() return true end))
    local detached={}
    local file={setValue=function(_,k,v) detached[k]=v end,getValue=function(_,k) return detached[k] end,
        hasProperty=function(_,k) return detached[k.."#deviceName"]~=nil end}
    T.saveToXMLFile(lens,file,ns)
    T.onLoad(lens);T.onPostLoad(lens,{key="lens",xmlFile=file})
    assert(not S.restore[lens] and not lens.rfs.anchor and lens.rfs.deviceName=="Cwrt Gŵyn")
    free=true;lens:setHolder(p,true);mount(lens,3)
    assert(pub:getSurveillanceAtPosition(1,3,1,5).devices[1].name=="Cwrt Gŵyn")
    manage();choose(1);input("",true);assert(not lens.rfs.deviceName)
    p.x=1;manage();choose(2);confirm(true);assert(bell.holder==p and not S.units[bell])
    p.x=2;manage();confirm(true);assert(monitor.holder==p and not S.monitors[monitor])
    p.x=-1;local energy=usage().kWh
    manage();confirm(true);assert(light.holder==p and not S.core.byId[light.id] and usage().currentW==5)
    observe("none")
    mount(light,-4)
    assert(usage().kWh>=energy and pub:getElectricitySummary(1).connectedCount==2)
    p.x=3;manage();choose(2);S:deleteMap();confirm(true)
    assert(not lens.holder and pub:getSurveillanceAtPosition(1,3,1,5).status=="unavailable")
    m.rffSecurityApi=nil;S:loadMap();tick(1)
    assert(RFS_SecurityAPI:getSurveillanceAtPosition(1,3,1,5).monitoring=="standalone")
    S:deleteMap()
    print("PASS native dialog callback shapes, stable labels, stale edits, disconnect, full inventory and original tool refit")
end

-- Optional integration with an actual RFA source checkout (second argument).
-- Simulated farm, time, permissions and free invoice capacity. No game files.
if arg[2] then
    local path=arg[2].."/scripts/"
    RFF_NewSaveSetup={}
    RFF_Localization={text=function(_,fallback) return fallback end}
    for _,name in ipairs({"AdministrationCalendar","InvoiceService","SecurityMonitoring","Electricity"}) do
        dofile(path..name..".lua")
    end
    m.getIsServer=function() return true end
    m.getFarmId=function() return p:getFarmId() end
    local env=m.environment
    env.daysPerPeriod=1
    local repo={loaded=true,getCurrentPeriodIndex=function() return env.currentYear*12+env.currentPeriod end}
    local manager={repository=repo,administrationCalendar={canEdit=function(_,farm) return farm==1 end}}
    manager.invoices=RFF_InvoiceService.new(manager)
    function manager.invoices:hasInvoiceSpace() return true end
    g_modIsLoaded={[g_currentModName]=true}
    _G[g_currentModName]={}
    local monitor=RFF_SecurityMonitoring.new(manager,m)
    m.rffElectricityApi=RFF_Electricity.new(m)
    monitor:process()
    assert(m.rffSecurityApi:getMonitoring(1).status=="unavailable")
    S:loadMap();_G[g_currentModName].RFS_SecurityAPI=RFS_SecurityAPI
    p.x,p.y,p.z=0,0,1.3
    equip(drill);tick(1);monitor:process()
    local bell=make("alarm","monitor-alarm")
    local lens=make("camera","monitor-camera")
    bell.rfs.deviceName="Back gate"
    fit(lens,0);fit(bell,1)
    local function result() return RFS_SecurityAPI:getSurveillanceAtPosition(1,0,1,5) end
    assert(result().monitoring=="inactive" and result().status=="none")
    assert(m.rffElectricityApi:getElectricityUsage(1).currentW==6)
    assert(monitor:change(1,repo:getCurrentPeriodIndex(),true))
    assert(result().status=="verified" and result().monitoring=="active")
    equip(control);tick(6);S.press(control);tick(210)
    p.z=3;tick(6)
    assert(S.sirenOn and repo.securityFarms[1].events[1].summary=="Back gate")
    assert(m.rffElectricityApi:getElectricityUsage(1).currentW==17)
    local function month()
        env.currentPeriod=env.currentPeriod+1
        env.currentDay=env.currentDay+1
        env.currentMonotonicDay=env.currentMonotonicDay+1
        assert(result().status=="unknown")
        monitor:update(1100);tick(8)
    end
    month();assert(result().monitoring=="grace" and bell.rfs.anchor.mode=="armed")
    S.press(control,true);S.press(control);assert(S.view)
    month();assert(result().monitoring=="suspended" and result().status=="none")
    assert(not S.view and bell.rfs.anchor.mode=="disarmed" and #repo.invoices[1].rows==2)
    monitor:shutdown();assert(result().status=="unknown")
    S:deleteMap()
    print("PASS RFS with RFA monitoring, calendar, supplier invoice, incident log and electricity services")
end
