SecurityHandTool={}
local T,S=SecurityHandTool,RFS
local prefix="."..S.name..".rfsKit"
local fields={version="INT",host="STRING",x="FLOAT",y="FLOAT",z="FLOAT",nx="FLOAT",nz="FLOAT",
    door="STRING",trigger="STRING",panel="STRING",tx="FLOAT",ty="FLOAT",tz="FLOAT",
    day="INT",time="FLOAT",mode="STRING",gate="STRING",reverse="INT",sx="FLOAT",sz="FLOAT",ex="FLOAT",ez="FLOAT"}

function T.prerequisitesPresent() return true end
function T.registerOverwrittenFunctions(t)
    SpecializationUtil.registerOverwrittenFunction(t,"getShowInHandToolsOverview",T.overview)
end
function T:overview(superFunc)
    if self.rfs and self.rfs.anchor then return false end
    return superFunc(self)
end
function T.registerEventListeners(t)
    for _,name in ipairs({"onLoad","onPostLoad","onHeldStart","onHeldEnd","onRegisterActionEvents","onDelete","onDraw"}) do
        SpecializationUtil.registerEventListener(t,name,T)
    end
end
function T.registerSavegameXMLPaths(schema,key)
    schema:register(XMLValueType.STRING,key..prefix.."#deviceName","Security device name")
    for field,kind in pairs(fields) do
        schema:register(XMLValueType[kind],key..prefix.."#"..field,"Farm security "..field)
    end
end
function T:onLoad()
    self.rfs={kind=self.configFileName:lower():match("([a-z]+)%.xml$")}
end
function T:onPostLoad(save)
    if not save or self.rfs.kind=="drill" or self.rfs.kind=="remote" then return end
    local key=save.key..prefix
    if not save.xmlFile:hasProperty(key) then return end
    if self.rfs.kind=="camera" or self.rfs.kind=="alarm" then
        local name=save.xmlFile:getValue(key.."#deviceName")
        self.rfs.deviceName=RFS_Surveillance.cleanName(name)
        -- A collected tool keeps its name, even without an installed anchor.
        if name~=nil and save.xmlFile:getValue(key.."#version")==nil then return end
    end
    local a={farmId=self:getOwnerFarmId()}
    for field in pairs(fields) do a[field]=save.xmlFile:getValue(key.."#"..field) end
    if a.version~=1 or not a.x or not a.y or not a.z or not a.nx or not a.nz or not a.host
        or (self.rfs.kind=="alarm" and a.mode~="armed" and a.mode~="disarmed")
        or (self.rfs.kind=="camera" and a.mode~="online")
        or (self.rfs.kind=="padlock" and (a.mode~="locked" or (not a.gate and not a.door) or (a.gate and a.door)))
        or math.abs(a.nx^2+a.nz^2-1)>.001 or (self.rfs.kind=="lamp" and a.mode~="automatic" and a.mode~="off") then
        Logging.warning("[RFS] Invalid placement for %s, returning equipment",tostring(self:getUniqueId()))
        a={host="",farmId=self:getOwnerFarmId()}
    end
    self.rfs.anchor=a
    S.restore[self]=true
end
function T:saveToXMLFile(xml,key)
    -- Keep installed anchors. Never persist a temporary fitting or mount state.
    if S.pending and S.pending.tool==self then S.cancel() end
    if self.rfs.deviceName then xml:setValue(key.."#deviceName",self.rfs.deviceName) end
    local a=self.rfs.anchor
    if a then
        xml:setValue(key.."#version",1)
        for field in pairs(fields) do
            if field~="version" and a[field]~=nil then xml:setValue(key.."#"..field,a[field]) end
        end
    end
end
function T:onHeldStart()
    self.rfs.held=true
    if self.rfs.kind=="ladder" then setVisibility(self.graphicalNode,self.rfs.anchor==nil) end
end
function T:onHeldEnd()
    self.rfs.held=false
    self.rfs.pressed=false
    self.rfs.action=nil
    S.release(self)
end
function T:onDelete()
    if self.rfs then S.unregister(self) end
end
function T:onRegisterActionEvents()
    if not self:getIsActiveForInput(true) then return end
    local r=self.rfs
    local drill=r.kind=="drill"
    -- Native gate controls already use primary Activate.
    local action=r.kind=="padlock" and InputAction.ACTIVATE_HANDTOOL_SECONDARY or InputAction.ACTIVATE_HANDTOOL
    local ok,id
    if not self.actionEvents[action] then
        ok,id=self:addActionEvent(action,self,T.activate,false,not drill,drill,true,nil)
    end
    if ok then
        r.action=id
        r.label=({drill="fix",lamp="position",meter="positionMeter",camera="positionCamera",
            alarm="positionAlarm",ladder="place",remote="empty",padlock="lock"})[r.kind]
        g_inputBinding:setActionEventTextPriority(id,GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(id,g_i18n:getText("rfs_"..r.label))
    end
    if (r.kind=="remote" or drill) and not self.actionEvents[InputAction.ACTIVATE_HANDTOOL_SECONDARY] then
        local callback=drill and T.service or T.nextDevice
        local enabled,nextId=self:addActionEvent(InputAction.ACTIVATE_HANDTOOL_SECONDARY,self,callback,false,true,false,true,nil)
        if enabled then
            g_inputBinding:setActionEventTextPriority(nextId,GS_PRIO_VERY_HIGH)
            g_inputBinding:setActionEventText(nextId,g_i18n:getText(drill and "rfs_service" or "rfs_cycle"))
        end
    end
end
function T:service(_,value)
    if value>0 then S.service(self) end
end
function T:nextDevice(_,value)
    if value>0 then S.press(self,true) end
end
function T:activate(_,value)
    if self.rfs.kind=="drill" then self.rfs.pressed=value>0
    elseif value>0 then S.press(self) end
end
function T:onDraw()
    if S.drill==self and S.elapsed>0 then
        renderText(.465,.445,.019,string.format("%d %%",math.floor(S.elapsed/42)))
    end
end
