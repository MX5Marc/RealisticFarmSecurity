-- Pure Lua. No economic weights, engine handles or references to other mods.
RFS_Coverage = {}
local C = RFS_Coverage
C.__index = C
local floor, sqrt = math.floor, math.sqrt
local horizontal = math.cos(math.rad(65))
local function finite(v)
    return type(v) == "number" and v == v and math.abs(v) < math.huge
end
local function point(x,y,z)
    return finite(x) and finite(y) and finite(z) and math.abs(x)<1000000 and math.abs(y)<1000000 and math.abs(z)<1000000
end
local function farm(id)
    return finite(id) and id > 0 and id <= 8 and id == floor(id)
end
local function key(i,j) return i.."/"..j end
function C.new(clock,valid,visibility,meter)
    return setmetatable({clock=clock, valid=valid, visibility=visibility, meter=meter, byId={}, cells={}, active={}, time=0},C)
end

function C:remove(id)
    local d=self.byId[id]
    if d then
        if self.meter then self.meter:set(id,d.farmId,nil) end
        self.active[id],self.byId[id]=nil,nil
        local list=self.cells[d.cell]
        for i,v in ipairs(list) do
            if v==d then table.remove(list,i) break end
        end
        if #list==0 then self.cells[d.cell]=nil end
    end
end

function C:add(d)
    if type(d.id)~="string" or d.id=="" or self.byId[d.id] or not farm(d.farmId)
        or not point(d.x,d.y,d.z) or not finite(d.nx) or not finite(d.nz)
        or math.abs(d.nx*d.nx+d.nz*d.nz-1)>.001 then return false end
    d.cell=key(floor(d.x/16),floor(d.z/16))
    local list=self.cells[d.cell] or {}
    self.cells[d.cell]=list
    self.byId[d.id]=d
    if self.meter and d.mode=="automatic" then self.meter:set(d.id,d.farmId,false) end
    list[#list+1]=d
    table.sort(list,function(a,b) return a.id<b.id end)
    return true
end

function C.inCone(d,x,y,z)
    local dx,dy,dz=x-d.x,y-d.y,z-d.z
    local r2=dx*dx+dz*dz
    local forward=dx*d.nx+dz*d.nz
    if r2<.001 or r2+dy*dy>225 or forward<=0 or forward*forward<r2*horizontal*horizontal then return false end
    local range=sqrt(r2)
    return dy>=-range*2.748 and dy<=range*.268 -- down 70 degrees, up 15
end

-- A query is exhaustive within the budget. Never turn truncation into proof of absence.
function C:near(x,z,visit,rotate)
    local ix,iz=floor(x/16),floor(z/16)
    -- Logical queries always start in the same cell. Live sampling resumes
    -- at the first untested candidate so blocked lamps cannot starve others.
    local first=rotate and self.nextCell or 0
    local start=rotate and self.nextIndex or 1
    for offset=0,(start>1 and 9 or 8) do
        local cell=(first+offset)%9
        local bucket=self.cells[key(ix+floor(cell/3)-1,iz+cell%3-1)]
        if bucket then
            local last=offset==9 and math.min(#bucket,start-1) or #bucket
            for index=(offset==0 and start or 1),last do
                if visit(bucket[index])==false then
                    if rotate then self.nextCell,self.nextIndex=cell,index end
                    return false
                end
            end
        end
    end
    if rotate then self.nextCell,self.nextIndex=0,1 end
    return true
end

local function snapshot()
    return {schemaVersion=1,status="unavailable",devices={},complete=false}
end
local function unknown(r,why)
    r.status,r.reason="unknown",why
    return r
end
local function query(self,id,x,y,z,context,asset)
    local r=snapshot()
    local now=self.clock()
    if not now then return r end
    if not farm(id) or not point(x,y,z) then return unknown(r,"invalidFarmOrPosition") end
    r.farmId,r.x,r.y,r.z=id,x,y,z
    r.timestamp={currentDay=now.currentDay,currentMonotonicDay=now.currentMonotonicDay,dayTime=now.dayTime}
    if type(now.isSunOn)~="boolean" or not finite(now.dayTime) or not finite(now.currentMonotonicDay) then
        return unknown(r,"environment")
    end
    if context~=nil then
        if type(context)~="table" then return unknown(r,"invalidContext") end
        for k,v in pairs(context) do
            if k~="period" and k~="sequence" then return unknown(r,"currentOnly") end
            if not finite(v) then return unknown(r,"invalidContext") end
            r[k]=v
        end
    end
    if asset then
        if type(asset.kind)~="string" or asset.kind=="" or type(asset.uniqueId)~="string" or asset.uniqueId==""
            or (asset.farmId~=nil and asset.farmId~=id) then return unknown(r,"invalidAsset") end
        r.asset={kind=asset.kind,uniqueId=asset.uniqueId}
        r.assetIdentityVerified=false
    end
    r.isSunOn=now.isSunOn
    r.complete=true
    local count,checks,covered=0,0,false
    local complete=self:near(x,z,function(d)
        count=count+1
        if count>96 then return false end
        if d.farmId==id and C.inCone(d,x,y,z) then
            local ok=self.valid(d)
            local operational=ok==true and d.mode=="automatic"
            local los="notTested"
            local qualifies=false
            if not now.isSunOn and d.mode=="automatic" then
                if ok==nil then r.complete=false end
                if operational then
                    checks=checks+1
                    if checks>16 then return false end
                    local visible=self.visibility(d,x,y,z,r.asset,true)
                    if visible==nil then r.complete=false; los="unknown"
                    elseif visible then qualifies=true; covered=true; los="clear"
                    else los="blocked" end
                end
            end
            r.devices[#r.devices+1]={id=d.id,type="pirFloodlight",mode=d.mode,geometric=true,
                operational=operational,nightCapable=true,dayCapable=false,los=los,qualifies=qualifies,
                installedDay=d.installedDay,installedTime=d.installedTime}
        end
    end)
    if not complete then r.complete=false; r.reason="budget" end
    table.sort(r.devices,function(a,b) return a.id<b.id end)
    if covered then r.status="verified"
    elseif r.complete then r.status="none"
    else return unknown(r,r.reason or "unresolved") end
    r.deterrentLighting=covered
    return r
end

-- Only these closures are exported. Old references become unavailable at teardown.
function C:facade()
    local core=self
    local api={}
    function api:getApiVersion() return 1 end
    function api:getCapabilities()
        return {pirLighting=true,deterrentLighting=true,pointQueries=true,currentOnly=true,
            electricityMeter=core.meter~=nil,
            tracking=false,identification=false,immobilisation=false,recording=false}
    end
    function api:getElectricityUsage(farmId,period)
        local now=core.clock()
        if not now or not core.meter then
            return {schemaVersion=1,status="unavailable",complete=false,devices={}}
        end
        return core.meter:read(now,farmId,period)
    end
    function api:getElectricitySummary(farmId,period)
        local now=core.clock()
        if not now or not core.meter then
            return {schemaVersion=1,status="unavailable",complete=false}
        end
        return core.meter:read(now,farmId,period,true)
    end
    local function safe(...)
        return query(core,...)
    end
    function api:getSecurityAtPosition(id,x,y,z,context) return safe(id,x,y,z,context) end
    function api:getSecurityForAsset(id,a,context)
        if type(a)~="table" then return safe(id) end
        return safe(id,a.x,a.y,a.z,context,a)
    end
    api.getSecurityEvidence=api.getSecurityForAsset
    return api
end

-- Moving actor samples are separate from incident queries and the render budget.
function C:sample(actor,x,y,z)
    local last=self.last
    if not point(x,y,z) then self.last=nil; return 0 end
    if not last or last.actor~=actor then self.last={actor=actor,x=x,y=y,z=z}; return 0 end
    local delta=(x-last.x)^2+(y-last.y)^2+(z-last.z)^2
    if delta<.08^2 then return 0 end
    last.x,last.y,last.z=x,y,z
    if delta>50^2 then return 0 end
    local rays,visited=0,0
    self:near(x,z,function(d)
        visited=visited+1
        if visited>96 or rays>=16 then return false end
        if d.mode=="automatic" and C.inCone(d,x,y,z) and self.valid(d) then
            rays=rays+1
            if self.visibility(d,x,y,z,actor) then
                if self.meter and not self.active[d.id] then self.meter:set(d.id,d.farmId,true) end
                d.expires=self.time+30000
                self.active[d.id]=d
            end
        end
    end,true)
    return rays
end
function C:advance(dt,dark)
    self.time=self.time+dt
    if not dark then self.last=nil end
    for id,d in pairs(self.active) do
        local powered=d.mode=="automatic" and self.valid(d)
        if not dark or d.expires<=self.time or not powered then
            self.active[id]=nil
            if self.meter then
                if powered then self.meter:set(id,d.farmId,false)
                else self.meter:set(id,d.farmId,nil) end
            end
        end
    end
end

