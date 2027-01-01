-- Offline meter checks. All expected durations below come from the fixture
-- clock, independently of the production span format and timer bookkeeping.
local base=arg[0]:match("^(.*[/\\])").."../FS25_DM_RealisticFarmSecurity/scripts/"
dofile(base.."Electricity.lua")
dofile(base.."ElectricityStore.lua")
dofile(base.."Coverage.lua")
local M=RFS_Electricity
local hour=3600000
local function near(a,b) assert(math.abs(a-b)<1e-10,tostring(a).." vs "..tostring(b)) end
local e={currentMonotonicDay=90,currentYear=1,currentPeriod=12,currentDayInPeriod=3,dayTime=22*hour}
local m=M.new()
m:load(nil)
local ready=true
local function clock() if ready then return e end end
local function yes() return true end
local c=RFS_Coverage.new(clock,yes,yes,m)
local api=c:facade()
local function read(id,p) return api:getElectricityUsage(id or 1,p) end
assert(read().status=="unknown")
assert(m:advance(e))
assert(read().status=="ok" and not read().complete and read().kWh==0)
assert(read(0).status=="unknown" and read(9).status=="unknown" and read(1.1).status=="unknown")
assert(read(1,0/0).status=="unknown" and read(1,23).status=="unknown" and read(1,25).kWh==nil)
local function lamp(id,farm)
    return {id=id,farmId=farm,x=0,y=2,z=0,nx=0,nz=1,mode="automatic"}
end
local a,b=lamp("a",1),lamp("b",1)
assert(c:add(b) and c:add(a))
local function step(real,scale)
    e.dayTime=e.dayTime+real*scale
    assert(m:advance(e))
    c:advance(real,true)
end
step(30000,120) -- one hour per standby lamp
assert(read().currentW==1 and read().standbyMs==2*hour)
near(read().kWh,.001)
c:sample("player",0,1,3)
c:sample("player",.2,1,3)
step(10000,60)
c:sample("player",.4,1,3)
step(10000,30)
local r=read()
assert(r.currentW==100 and r.activations==2 and r.isOn and r.period==24)
assert(r.devices[1].id=="a" and r.devices[2].id=="b")
assert(r.onMs==1800000 and r.standbyMs==7200000)
near(r.activeKWh,.025); near(r.standbyKWh,.001); near(r.kWh,.026)
r.devices[1].intervals[1].toMs=-1
r.devices[2].id="x"
assert(read().devices[1].intervals[1].toMs>0 and read().devices[2].id=="b")
for i=1,30 do assert(m:advance(e)); near(read().kWh,.026) end
assert(read(2).kWh==0 and read(2).currentW==0)
step(20000,60)
assert(not read().isOn and read().activations==2 and read().currentW==1)
c:remove("a")
local detached=read().devices[1].kWh
assert(c:add(lamp("a",2)))
step(10000,120)
assert(read().currentW==.5 and read(2).currentW==.5)
near(read().devices[1].kWh,detached); near(read(2).kWh,1/6000)
print("PASS standby, 2 x 15 lit minutes = 0.025 kWh, retrigger, expiry, farm transfer, read isolation")

-- 23:55 to 00:05 across a year and a days-per-period change.
c:sample("player",.8,1,3)
assert(e.dayTime==23*hour+55*60000)
e.currentYear,e.currentPeriod,e.currentMonotonicDay,e.currentDayInPeriod,e.dayTime=2,1,91,1,300000
assert(m:advance(e));c:advance(10000,true)
local past,now=read(2,24),read(2)
assert(past.closed and past.currentW==nil and past.activations==1 and past.onMs==300000)
assert(now.complete and now.period==25 and now.activations==0 and now.onMs==300000 and now.currentW==50)
near(now.activeKWh,50/1000/12)
assert(past.devices[1].intervals[2].toMs==now.devices[1].intervals[1].fromMs)
assert(now.trackedFromMs==90*24*hour)
ready=false;assert(read().status=="unavailable");ready=true
print("PASS year rollover, period split, carried activation, epoch above 32-bit milliseconds, stale API")

-- Attribute transport fixture only. GIANTS file I/O needs a real save round trip.
local disk={}
function fileExists(path) return disk[path]~=nil end
function createXMLFile(_,path) return {path=path} end
function setXMLString(xml,key,value) xml[key]=tostring(value) end
setXMLInt=setXMLString
function getXMLString(xml,key) return xml[key] end
function hasXMLProperty(xml,key)
    for name in pairs(xml) do if name:sub(1,#key)==key then return true end end
    return false
end
function saveXMLFile(xml) disk[xml.path]=xml; return true end
function loadXMLFile(_,path) return disk[path] end
function delete() end
Logging={warning=function() end}
local info={savegameDirectory="fixture"}
m:save(info);m:save(info)
step(1000,10)
assert(read(2).onMs==310000,"saving must leave live timer alone")
local restored=M.new()
restored:load(info)
restored:advance(e)
restored:set("a",2,false)
assert(restored:read(e,2).onMs==300000 and restored:read(e,2).currentW==.5)
assert(restored:read(e,2,24).activations==1)
assert(restored:read(e,1,24).devices[1].kWh==detached)
local saved=disk["fixture/rfsElectricity.xml"]
local attributes={}
for key,value in pairs(saved) do if key~="path" then attributes[key]=value end end
for key,value in pairs(attributes) do
    saved[key]=nil
    local broken=M.new(); broken:load(info)
    assert(broken:read(e,1).reason=="invalidHistory","accepted missing "..key)
    saved[key]=value
end
saved["rfsElectricity#version"]="1.9"
local future=M.new(); future:load(info)
assert(future:read(e,1).reason=="invalidHistory","future format must fail closed")
saved["rfsElectricity#version"]="1"
local n=saved["rfsElectricity.month(0)#count"]
saved["rfsElectricity.month(0)#count"]="0"
local missing=M.new(); missing:load(info)
assert(missing:read(e,1).reason=="invalidHistory","truncated counts must not hide a lamp")
saved["rfsElectricity.month(0)#count"]=n
saved["rfsElectricity.month(0).lamp(0).interval(0)#toMs"]="-1"
local bad=M.new(); bad:load(info); bad:save(info)
assert(bad:read(e,1).reason=="invalidHistory" and disk["fixture/rfsElectricity.xml"]==saved)
for i=1,13 do
    e.currentYear,e.currentPeriod=2+math.floor(i/12),i%12+1
    e.currentMonotonicDay=91+i
    restored:advance(e)
end
assert(restored:read(e,2,25).status=="unknown" and restored:read(e,2,26).complete)
assert(restored:read(e,2).activations==0)
print("PASS repeated save, restart without retroactive light, retired records, invalid history, retention")

local busy=M.new();busy:advance(e)
local core=RFS_Coverage.new(clock,yes,yes,busy)
for i=1,500 do assert(core:add(lamp("id"..i,1))) end
for i=0,40 do core:sample("actor",i%2*.2,1,3) end
local all=core:facade():getElectricityUsage(1)
assert(all.activations==500 and all.currentW==25000 and #all.devices==500)
print("PASS 500 logical lamps independent of eight rendered beams")

local jumps=M.new()
e.dayTime=0
jumps:advance(e)
jumps:set("a",1,false)
local original=jumps.period
e.dayTime=60010;jumps:advance(e)
e.dayTime=45000;jumps:advance(e);jumps:set("a",1,true)
assert(jumps:read(e,1).status=="unknown")
e.dayTime=60010;jumps:advance(e)
assert(jumps:read(e,1).activations==0 and jumps:read(e,1).standbyMs==60010)
e.currentPeriod=e.currentPeriod+2;e.currentMonotonicDay=e.currentMonotonicDay+2
jumps:advance(e)
assert(not jumps:read(e,1,original).complete and jumps:read(e,1,original+1).status=="unknown")
print("PASS rewind protection and incomplete skipped months")

-- Independent meter examples. One camera hour and a half-hour each on
-- standby and sounding draw 5 + 0.5 + 6 Wh across the period boundary.
do
    local mixed=M.new()
    mixed:load(nil)
    local day={currentMonotonicDay=1,currentYear=1,currentPeriod=12,currentDayInPeriod=1,dayTime=23.5*hour}
    mixed:advance(day)
    mixed:set("cctv",1,true,"camera")
    mixed:set("bell",1,false,"alarm")
    day.currentMonotonicDay,day.currentYear,day.currentPeriod,day.dayTime=2,2,1,0
    mixed:advance(day)
    mixed:set("bell",1,true,"alarm")
    day.dayTime=hour/2
    mixed:advance(day)
    near(mixed:read(day,1,24).kWh,.003)
    near(mixed:read(day,1).kWh,.0085)
    assert(mixed:read(day,1).currentW==17 and mixed:read(day,1).activations==1)
    local folder={savegameDirectory="mixed"}
    mixed:save(folder)
    local stored=disk["mixed/rfsElectricity.xml"]
    assert(stored["rfsElectricity#version"]=="2")
    local loaded=M.new()
    loaded:load(folder)
    loaded:advance(day)
    loaded:set("cctv",1,true,"camera")
    loaded:set("bell",1,false,"alarm")
    local r=loaded:read(day,1)
    assert(r.currentW==6 and r.devices[1].type=="alarm" and r.devices[2].type=="camera")
    near(r.kWh,.0085)
    loaded:save(folder)
    stored=disk["mixed/rfsElectricity.xml"]
    stored["rfsElectricity.month(0).lamp(0)#kind"]="unsupported"
    local invalid=M.new()
    invalid:load(folder)
    assert(invalid:read(day,1).status=="unknown")
    local legacy=M.new()
    legacy:load(nil);legacy:advance(day);legacy:set("old",1,false);legacy:save(folder)
    stored=disk["mixed/rfsElectricity.xml"]
    stored["rfsElectricity#version"]="1"
    stored["rfsElectricity.month(0).lamp(0)#kind"]=nil
    local oldFile=M.new()
    oldFile:load(folder);oldFile:advance(day);oldFile:set("old",1,false)
    assert(oldFile:read(day,1).currentW==.5)
    print("PASS CCTV, alarm, mixed load, rollover, restart, damaged ratings and legacy lamp upgrade")
end
