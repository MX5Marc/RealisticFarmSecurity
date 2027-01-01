-- Passive wall displays. The provider ledger is independent of these tools.
RFS_WallMeter={}
local W=RFS_WallMeter
local masks={"123456","23","12457","12347","2367","13467","134567","123","1234567","123467"}
local function format(key,...)
    local text=g_i18n:getText("rfs_"..key)
    if select("#",...)==0 then return text end
    return string.format(text,...)
end
local function energy(n)
    if n<1 then return string.format("%.3f Wh",n*1000) end
    return string.format("%.3f kWh",n)
end
local function finite(n)
    return type(n)=="number" and n>=0 and n<math.huge
end

function W.create(o,a,n)
    local d={tool=o,mesh=n,anchor=a,farmId=a.farmId,isMeter=true,segments={},pulse=getChild(n,"pulse")}
    if not d.pulse or d.pulse==0 then return end
    for i=1,7 do
        d.segments[i]={}
        for j=1,7 do
            local shape=getChild(n,"seg"..i..j)
            if not shape or shape==0 then return end
            d.segments[i][j]=shape
        end
    end
    return d
end

-- Changing only the affected segments keeps steady readings cheap.
local function paint(d,digits,lit)
    if d.lit~=lit then
        setVisibility(d.pulse,lit)
        d.lit=lit
    end
    if d.digits==digits then return end
    for i=1,7 do
        local char=digits:sub(i,i)
        if not d.digits or char~=d.digits:sub(i,i) then
            local mask=char=="-" and "7" or char==" " and "" or masks[tonumber(char)+1]
            for j,node in ipairs(d.segments[i]) do
                setVisibility(node,mask:find(tostring(j),1,true)~=nil)
            end
        end
    end
    d.digits=digits
end

local function fetch(api,farm,period,current)
    local read=api.getElectricitySummary or api.getElectricityUsage
    local r=read(api,farm,period)
    if type(r)~="table" or r.schemaVersion~=1 or r.farmId~=farm or r.period~=period
        or (r.status~="ok" and r.status~="partial") or not finite(r.kWh)
        or (current and not finite(r.currentW)) or r.closed~=not current then return end
    return r
end

local function report(m,farm)
    local e=m.environment
    local api=m.rffElectricityApi
    local combined=type(api)=="table" and type(api.getApiVersion)=="function"
        and api:getApiVersion()==1 and type(api.getElectricityUsage)=="function"
    if not combined then api=RFS_SecurityAPI end
    local lines={format(combined and "meterFarm" or "meterLocal")}
    if not api or not e.currentYear or not e.currentPeriod then
        lines[2]=format("noMeter")
        return lines,"-------",false
    end
    local period=e.currentYear*12+e.currentPeriod
    local r=fetch(api,farm,period,true)
    if not r then
        lines[2]=format("noMeter")
        return lines,"-------",false
    end
    if not r.complete then lines[#lines+1]=format("meterPartial") end
    local power=r.currentW<1000 and string.format("%.5g W",r.currentW) or string.format("%.3f kW",r.currentW/1000)
    lines[#lines+1]=format("meterNow",power)
    if finite(r.activeCount) and finite(r.connectedCount) then
        lines[#lines+1]=format("meterActive",r.activeCount,r.connectedCount)
    end
    if finite(r.todayKWh) then lines[#lines+1]=format("meterToday",energy(r.todayKWh)) end
    lines[#lines+1]=format("meterMonth",energy(r.kWh))
    local past=fetch(api,farm,period-1,false)
    if combined and (r.estimated==true or (past and past.estimated==true)) then lines[1]=format("meterEstimate") end
    if past then
        lines[#lines+1]=format(past.complete and "meterLast" or "meterPastPart",energy(past.kWh))
    else
        lines[#lines+1]=format("meterMissing")
    end
    local wh=math.floor(r.kWh*1000+.5)
    return lines,wh<=9999999 and string.format("%07d",wh) or "-------",r.complete==true
end

-- One farm read per refresh regardless of the number of monitors on the wall.
-- Physical digits continue to work with the input help hidden.
function W.update(s,m,p,sleeping,valid)
    if not next(s.monitors) then s.display=nil; return end
    local farm=p:getFarmId()
    local e=m.environment
    local last=s.display
    if last and last.farm==farm and last.due>s.core.time and last.period==e.currentPeriod
        and last.year==e.currentYear and last.sleeping==sleeping and last.ready==s.ready
        and last.api==m.rffElectricityApi then return end
    local x,y,z=p:getPosition()
    local state={farm=farm,due=s.core.time+400,period=e.currentPeriod,year=e.currentYear,
        sleeping=sleeping,ready=s.ready,api=m.rffElectricityApi}
    s.display=state
    for _,d in pairs(s.monitors) do
        local a=d.anchor
        if entityExists(d.mesh) then
            if not sleeping and s.ready and farm==d.farmId and valid(d)
                and (a.x-x)^2+(a.y-y)^2+(a.z-z)^2<=16^2 then
                if not state.lines then
                    -- An optional mod may fail even at the version check. Log
                    -- once per outage and keep the rest of the HUD running.
                    local ok,lines,digits,lit=pcall(report,m,farm)
                    if ok then
                        state.lines,state.digits,state.lit=lines,digits,lit
                    else
                        if not last or not last.failed then
                            Logging.warning("[RFS] Electricity display error: %s",type(lines)=="string" and lines or "provider error")
                        end
                        state.failed=true
                        state.lines,state.digits,state.lit={format("noMeter")},"-------",false
                    end
                end
                paint(d,state.digits,state.lit)
            elseif d.digits then
                paint(d,"       ",false)
            end
        end
    end
end
