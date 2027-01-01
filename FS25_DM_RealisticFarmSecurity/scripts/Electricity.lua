-- Single-player energy ledger. One open interval per powered fitting.
-- All times are game milliseconds since midnight on monotonic day 1.
RFS_Electricity = {}
local M = RFS_Electricity
M.__index = M
local DAY = 86400000
-- Schema 1 ratings. Future hardware changes must retain these values for v1 history.
M.ratings={pirFloodlight={50,.5},camera={5,0},alarm={12,1}}
local function integer(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi and n==math.floor(n)
end
local function clock(e)
    if e and integer(e.currentYear,1,100000) and integer(e.currentPeriod,1,12)
        and integer(e.currentMonotonicDay,1,90000000) and integer(e.currentDayInPeriod,1,366)
        and type(e.dayTime)=="number"
        and e.dayTime>=0 and e.dayTime<=DAY then
        return e.currentYear*12+e.currentPeriod,(e.currentMonotonicDay-1)*DAY+math.floor(e.dayTime+.5)
    end
end
function M.new()
    return setmetatable({months={},live={}},M)
end
function M:isJump(e,expectedMs)
    local _,now=clock(e)
    return now and self.now and now-self.now>expectedMs+1000
end

local function begin(self,id,farmId,on,activation,kind)
    local month=self.months[self.period]
    local farm=month.farms[farmId] or {}
    month.farms[farmId]=farm
    local row=farm[id] or {id=id,farmId=farmId,kind=kind or "pirFloodlight",activations=0,intervals={}}
    farm[id]=row
    local list=row.intervals
    local last=list[#list]
    if last and last.toMs==self.now and last.on==on then
        last.toMs=nil
    else
        if activation then row.activations=row.activations+1 end
        list[#list+1]={fromMs=self.now,on=on}
    end
    self.live[id]=row
end

-- nil disconnects the supply. false is standby. Repeated movement costs no
-- extra activation, regardless of how often the beam is selected for drawing.
function M:set(id,farmId,on,kind)
    if not self.now or self.failure then return end
    local row=self.live[id]
    if row then
        local span=row.intervals[#row.intervals]
        if row.farmId==farmId and span.on==on then return end
        span.toMs=self.now
        self.live[id]=nil
    end
    if on~=nil then begin(self,id,farmId,on,on and not self.rewound,kind) end
end

-- One clock check per frame. Only month changes walk all powered fittings.
function M:advance(e)
    local period,now=clock(e)
    if not now or self.failure then return false end
    if self.now and (now<self.now or period<self.period) then
        -- Never count the same time twice after a backwards clock correction.
        self.rewound=true
        return false
    end
    self.rewound=nil
    if period~=self.period then
        local previous=self.now
        local boundary=(e.currentMonotonicDay-e.currentDayInPeriod)*DAY
        local adjacent=self.period and period==self.period+1 and boundary>=self.now
        if self.period and not adjacent then self.months[self.period].partial=true end
        local old=self.live
        self.live={}
        self.period=period
        self.now=adjacent and boundary or now
        self.months[period]={startMs=self.now,partial=self.now~=boundary,farms={}}
        for id,row in pairs(old) do
            local span=row.intervals[#row.intervals]
            span.toMs=adjacent and boundary or previous
            begin(self,id,row.farmId,span.on,false,row.kind)
        end
        for p in pairs(self.months) do
            if p<period-12 then self.months[p]=nil end
        end
    end
    self.now=now
    return true
end

local function totals()
    return {onMs=0,standbyMs=0,activations=0,activeKWh=0,standbyKWh=0,kWh=0}
end
local function snapshot(self,row,current,brief,dayStart)
    local d=totals()
    d.id,d.type,d.activations=row.id,row.kind,row.activations
    d.ratedW,d.standbyW=M.ratings[row.kind][1],M.ratings[row.kind][2]
    if not brief then d.intervals={} end
    for i,span in ipairs(row.intervals) do
        local finish=span.toMs or self.now
        local duration=finish-span.fromMs
        if dayStart and finish>dayStart then
            local ms=finish-math.max(dayStart,span.fromMs)
            d.todayKWh=(d.todayKWh or 0)+ms*(span.on and d.ratedW or d.standbyW)/3600000000
        end
        if span.on then d.onMs=d.onMs+duration else d.standbyMs=d.standbyMs+duration end
        if not brief then
            d.intervals[i]={fromMs=span.fromMs,toMs=finish,on=span.on,watts=span.on and d.ratedW or d.standbyW}
        end
    end
    d.activeKWh=d.onMs*d.ratedW/3600000000
    d.standbyKWh=d.standbyMs*d.standbyW/3600000000
    d.kWh=d.activeKWh+d.standbyKWh
    if current then
        d.connected=self.live[row.id]==row
        d.isOn=d.connected and row.intervals[#row.intervals].on
        d.currentW=d.connected and (d.isOn and d.ratedW or d.standbyW) or 0
    end
    return d
end

-- Internal F1 read. Only sum the selected fitting, without copying its history.
function M:readLamp(e,device)
    local period=clock(e)
    if not period or self.failure or self.rewound or period~=self.period then return end
    local farm=self.months[period].farms[device.farmId]
    local row=farm and farm[device.id]
    if device.mode=="automatic" and (not row or self.live[device.id]~=row) then return end
    if row then return snapshot(self,row,true,true) end
    return {connected=false,currentW=0,kWh=0,onMs=0}
end

function M:read(e,farmId,period,brief)
    local current=clock(e)
    local r={schemaVersion=1,status="unknown",complete=false,devices={}}
    if not current or self.failure or self.rewound or current~=self.period then
        r.reason=self.failure or "clock"
        return r
    end
    if period==nil then period=current end
    if not integer(farmId,1,8) or not integer(period,13,1200012) then
        r.reason="invalidFarmOrPeriod"
        return r
    end
    local month=self.months[period]
    if not month then r.reason="periodUnavailable"; return r end
    r.status,r.complete,r.closed="ok",not month.partial,period<current
    r.farmId,r.period,r.trackedFromMs,r.asOfMs=farmId,period,month.startMs,self.now
    r.billed=false
    local sum=totals()
    local dayStart
    if not r.closed then
        r.currentW,r.isOn=0,false
        if brief then
            dayStart=(e.currentMonotonicDay-1)*DAY
            r.todayKWh,r.connectedCount,r.activeCount=0,0,0
        end
    end
    for _,row in pairs(month.farms[farmId] or {}) do
        local d=snapshot(self,row,not r.closed,brief,dayStart)
        if not brief then r.devices[#r.devices+1]=d end
        for k,v in pairs(sum) do sum[k]=v+d[k] end
        if not r.closed then
            r.currentW=r.currentW+d.currentW
            r.isOn=r.isOn or d.isOn
            if brief then
                r.todayKWh=r.todayKWh+(d.todayKWh or 0)
                if d.connected then r.connectedCount=r.connectedCount+1 end
                if d.isOn then r.activeCount=r.activeCount+1 end
            end
        end
    end
    for k,v in pairs(sum) do r[k]=v end
    table.sort(r.devices,function(a,b) return a.id<b.id end)
    return r
end
