-- Run with DSE's stock 5.4 runtime, passing its dse/lua directory as arg[1].
local base=assert(arg[0]:match("^(.*[/\\])")).."../FS25_DM_RealisticFarmSecurity/scripts/"
local M=dofile(assert(arg[1]).."/mission.lua")
for _,file in ipairs({"Electricity","ElectricityStore","Coverage","Climb","WallMeter","DoorLocks","GateLocks","Surveillance","Security","HandTool"}) do assert(loadfile(base..file..".lua")) end
dofile(base.."Coverage.lua")
local m=M.create{days=5,seed=125,minute=1320}
local C=RFS_Coverage
local ready=true
local function clock()
    if not ready then return nil end
    local t=m.state.time
    return {currentDay=t//1440+1,currentMonotonicDay=t//1440+1,dayTime=(t%1440)*60000,
        isSunOn=(t%1440)>=360 and (t%1440)<1080}
end
local function new()
    return C.new(clock,function(d) return d.valid end,function(d) return d.clear end)
end
local function lamp(id,x,z)
    return {id=id,farmId=1,x=x,y=3,z=z,nx=0,nz=1,mode="automatic",valid=true,clear=true,installedDay=1,installedTime=0}
end
local c=new()
local api=c:facade()
local a={kind="vehicle",uniqueId="Vehicle_33",farmId=1,x=-.2,y=1,z=5}
local function status(expected)
    local r=api:getSecurityEvidence(1,a,{period=5,sequence=42})
    assert(r.status==expected,r.status.." expected "..expected)
    return r
end
assert(api:getApiVersion()==1 and not api:getCapabilities().tracking)
ready=false;status("unavailable");ready=true
status("none")
local d=lamp("unit2",-.2,-.25)
assert(c:add(d) and not c:add(d))
local r=status("verified")
assert(r.timestamp.dayTime==79200000 and r.devices[1].id=="unit2" and r.asset.uniqueId=="Vehicle_33")
assert(r.sequence==42 and r.period==5 and r.devices[1].los=="clear")
assert(api:getSecurityAtPosition(1,-.2,1,5).status=="verified")
assert(api:getSecurityAtPosition(2,-.2,1,5).status=="none")
assert(api:getSecurityAtPosition(15,0,1,5).status=="unknown")
assert(api:getSecurityForAsset(2,a).status=="unknown")
assert(api:getSecurityAtPosition(1,0,0/0,5).status=="unknown")
assert(api:getSecurityAtPosition(1,0,1,5,{dayTime=0}).status=="unknown")
assert(api:getSecurityForAsset(1,{kind="equipment",uniqueId="2"}).status=="unknown")
r.devices[1].id="tampered";r.asset.uniqueId="tampered";r.timestamp.dayTime=-1
assert(d.id=="unit2" and a.uniqueId=="Vehicle_33" and status("verified").timestamp.dayTime==79200000)
d.clear=nil;status("unknown")
d.clear=false;status("none")
d.clear=true;d.mode="off";status("none")
d.mode="automatic";d.valid=false;status("none")
d.valid=true
local other=lamp("unit1",-.2,-.25)
assert(c:add(other))
local snapshot=status("verified")
assert(snapshot.devices[1].id=="unit1" and #snapshot.devices==2 and snapshot.deterrentLighting==true)
assert(snapshot.discount==nil and snapshot.prevention==nil)
c:remove(other.id)
assert(#status("verified").devices==1 and #snapshot.devices==2)
a.z=-3;status("none");a.z=5
assert(C.inCone(d,d.x,3,d.z+15) and not C.inCone(d,d.x,3,d.z+15.01))
assert(not C.inCone(d,d.x,7,d.z+2) and not C.inCone(d,d.x+10,3,d.z+1))
assert(c:sample("p",0,1,4)==0 and c:sample("p",.02,1,4)==0)
assert(c:sample("p",.25,1,4)==1 and c.active[d.id])
c:advance(29999,true);assert(c.active[d.id]);c:advance(1,true);assert(not c.active[d.id])
assert(c:sample("p",.38,1,4)==1);c:advance(100,false);assert(not next(c.active))
m:advance(10,"hours");status("none");assert(snapshot.status=="verified" and not snapshot.isSunOn)
m:advance(12,"hours");status("verified")
print("PASS DSE time, incident snapshots, copies, farm, LOS, geometry, movement, hold, overlap and daylight")
local crowded=new()
for j=1,125 do assert(crowded:add(lamp(tostring(j),0,0))) end
for i=1,10 do assert(crowded:sample("p",i*.1,1,5)<=16) end
for j=1,125 do assert(crowded.active[tostring(j)],"starved device "..j) end
print("PASS rotation across 125 devices")
for _,n in ipairs({0,20,100,500}) do
    for _,dense in ipairs({false,true}) do
        local core=new()
        for j=1,n do
            local v=lamp(string.format("id%04d",j),dense and -.2 or (j-1)*16,0)
            v.clear=false
            assert(core:add(v))
        end
        local query=core:facade()
        local us={}
        local peak=0
        for batch=1,110 do
            local start=os.clock()
            for i=1,200 do
            local rays=core:sample("car",(i%2)*.25,1,5)
            local result=query:getSecurityForAsset(1,a)
            assert(rays<=16)
            peak=math.max(peak,rays)
            if n>16 and dense then assert(result.status=="unknown" and not result.complete)
            else assert(result.status=="none") end
            end
            if batch>10 then us[#us+1]=(os.clock()-start)*5000 end
        end
        table.sort(us)
        print(string.format("%d %s rays=%d batch mean p95=%.1f us max=%.1f us",n,dense and "dense" or "spread",peak,us[95],us[#us]))
    end
end
