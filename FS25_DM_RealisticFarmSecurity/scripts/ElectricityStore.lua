-- Save alongside the native hand tools so removing a fitting does not erase
-- its consumption. Never serialise live references or restore a PIR timer.
local M=RFS_Electricity
local root="rfsElectricity"
local file="/rfsElectricity.xml"
local function putTime(xml,path,value)
    setXMLString(xml,path,string.format("%.0f",value))
end

local function write(xml,self)
    setXMLInt(xml,root.."#version",2)
    setXMLInt(xml,root.."#period",self.period)
    putTime(xml,root.."#throughMs",self.now)
    local index=0
    for p=self.period-12,self.period do
        local month=self.months[p]
        if month then
            local key=string.format("%s.month(%d)",root,index)
            index=index+1
            setXMLInt(xml,key.."#period",p)
            putTime(xml,key.."#startMs",month.startMs)
            setXMLInt(xml,key.."#partial",month.partial and 1 or 0)
            local n=0
            for farmId,rows in pairs(month.farms) do
                for id,row in pairs(rows) do
                    local path=string.format("%s.lamp(%d)",key,n)
                    n=n+1
                    setXMLInt(xml,path.."#farm",farmId)
                    setXMLString(xml,path.."#id",id)
                    setXMLString(xml,path.."#kind",row.kind)
                    setXMLInt(xml,path.."#activations",row.activations)
                    for i,span in ipairs(row.intervals) do
                        local k=string.format("%s.interval(%d)",path,i-1)
                        putTime(xml,k.."#fromMs",span.fromMs)
                        putTime(xml,k.."#toMs",span.toMs or self.now)
                        setXMLInt(xml,k.."#on",span.on and 1 or 0)
                    end
                    setXMLInt(xml,path.."#count",#row.intervals)
                end
            end
            setXMLInt(xml,key.."#count",n)
        end
    end
    setXMLInt(xml,root.."#count",index)
    return saveXMLFile(xml)
end

local function read(xml)
    local function number(path,min,max)
        local raw=getXMLString(xml,path)
        local value=raw and tonumber(raw)
        if value and value>=min and value<=max and value==math.floor(value) then return value end
    end
    local function entries(path,element,min,max)
        local count=number(path.."#count",min,max)
        if count and not hasXMLProperty(xml,string.format("%s.%s(%d)",path,element,count)) then return count end
    end
    local version=getXMLString(xml,root.."#version")
    if version~="1" and version~="2" then return end
    local period=number(root.."#period",13,1200012)
    local through=number(root.."#throughMs",0,7776000000000000)
    local monthCount=entries(root,"month",1,13)
    if not period or not through or not monthCount then return end
    local months={}
    local last=period-13
    local lastEnd=0
    for i=0,monthCount-1 do
        local key=string.format("%s.month(%d)",root,i)
        local p=number(key.."#period",math.max(13,last+1),period)
        local start=number(key.."#startMs",lastEnd,through)
        local partial=number(key.."#partial",0,1)
        local lampCount=entries(key,"lamp",0,1000000)
        if not p or not start or not partial or not lampCount then return end
        last=p
        local month={startMs=start,partial=partial==1,farms={}}
        months[p]=month
        lastEnd=start
        for j=0,lampCount-1 do
            local path=string.format("%s.lamp(%d)",key,j)
            local id=getXMLString(xml,path.."#id")
            local farmId=number(path.."#farm",1,8)
            local count=entries(path,"interval",1,1000000)
            if not farmId or not count or not id or id=="" then return end
            local rows=month.farms[farmId] or {}
            month.farms[farmId]=rows
            local triggers=number(path.."#activations",0,count)
            if not triggers or rows[id] then return end
            local kind=version=="1" and "pirFloodlight" or getXMLString(xml,path.."#kind")
            if not M.ratings[kind] then return end
            local row={id=id,farmId=farmId,kind=kind,activations=triggers,intervals={}}
            rows[id]=row
            local finish=start
            for k=0,count-1 do
                local name=string.format("%s.interval(%d)",path,k)
                local from=number(name.."#fromMs",finish,through)
                local on=number(name.."#on",0,1)
                if not from or not on then return end
                finish=number(name.."#toMs",from,through)
                if not finish then return end
                row.intervals[k+1]={fromMs=from,toMs=finish,on=on==1}
            end
            lastEnd=math.max(lastEnd,finish)
        end
    end
    if not months[period] then return end
    return months,period,through
end

function M:load(info)
    self.loaded=true
    local directory=info and info.savegameDirectory
    if not directory or not fileExists(directory..file) then return end
    local xml=loadXMLFile(root,directory..file)
    if xml and xml~=0 then
        local months,period,through=read(xml)
        delete(xml)
        if months then
            self.months,self.period,self.now=months,period,through
            return
        end
    end
    self.failure="invalidHistory"
    self.original=directory..file
    Logging.warning("[RFS] Unrecognised or damaged electricity history. Meter unavailable, retaining original file.")
end

function M:save(info)
    if not self.loaded or not info.savegameDirectory then return end
    local path=info.savegameDirectory..file
    if self.failure then
        if self.original and path~=self.original and not fileExists(path) then
            copyFile(self.original,path,false)
        end
        return
    end
    if not self.now then return end
    local xml=createXMLFile(root,path,root)
    if xml and xml~=0 then
        local saved=write(xml,self)
        delete(xml)
        if saved then return end
    end
    Logging.warning("[RFS] Electricity readings could not be saved.")
end
