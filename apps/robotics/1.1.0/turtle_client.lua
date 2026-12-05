local controller=tonumber((...))
assert(turtle and controller and controller>=0 and controller%1==0,"Usage: turtle_client <controller ID>")
local base=fs.getDir(shell.getRunningProgram())
local function module(name) return assert(loadfile(fs.combine(base,name..".lua"))) end
local P=module("protocol")(module("sha256")())
local Advanced=module("advanced")()
write("Pairing phrase (8-64 characters): ")
local secret=read("*")
assert(#secret>=8 and #secret<=64,"Invalid phrase")
local key=P.key(secret)
secret=nil
for _,side in ipairs(peripheral.getNames()) do
    if peripheral.getType(side)=="modem" then rednet.open(side) end
end
assert(rednet.isOpen(),"Attach a modem")

local id=os.getComputerID()
local run=P.token()
local session,last,lease,hello
local x,y,z,dir=0,0,0,1
local offsets={{0,-1},{1,0},{0,1},{-1,0}}
local scan,scanAt
local nextScan=0

local function inspect(method,px,py,pz,output)
    local ok,found,block=pcall(method)
    if ok and found and type(block)=="table" and type(block.name)=="string" then
        output[#output+1]={px,py,pz,block.name:sub(1,90)}
    elseif ok and not found and block=="No block to inspect" then
        output[#output+1]={px,py,pz,"air"}
    end
end
local function state()
    local delta=offsets[dir]
    local cells={{x,y,z,"air"}}
    inspect(turtle.inspect,x+delta[1],y,z+delta[2],cells)
    inspect(turtle.inspectUp,x,y+1,z,cells)
    inspect(turtle.inspectDown,x,y-1,z,cells)
    return {pose={x,y,z,dir},fuel=turtle.getFuelLevel(),slot=turtle.getSelectedSlot(),cells=cells,run=run}
end
local commands={
    forward=turtle.forward,back=turtle.back,up=turtle.up,down=turtle.down,
    left=turtle.turnLeft,right=turtle.turnRight,dig=turtle.dig,
    place=function()
        if turtle.getItemCount()==0 then return false,"Selected slot is empty" end
        return turtle.place()
    end,
    refuel=function()
        if not turtle.refuel(0) then return false,"Selected item is not fuel" end
        return turtle.refuel(1)
    end,
    slot=function(n)
        if type(n)~="number" or n%1~=0 or n<1 or n>16 then return false,"Invalid slot" end
        return turtle.select(n)
    end,
    state=function() return true end,
    stop=function() return true end,
    inventory=function()
        local result={}
        for i=1,16 do
            local item=turtle.getItemDetail(i)
            result[i]=item and {item.name:sub(1,64),item.count} or {}
        end
        return true,result
    end,
    scan=function(axis)
        local f=offsets[axis]
        if not f then return false,"Calibrate initial heading before scanning" end
        if os.clock()<nextScan then return false,"Scanner cooling down" end
        nextScan=os.clock()+4
        local device=Advanced.find(true,peripheral,"scan")
        local cells,err=Advanced.scan(device,3)
        if not cells then return false,err end
        for _,cell in ipairs(cells) do
            local ax,az=cell[1],cell[3]
            cell[1],cell[2],cell[3]=x-ax*f[2]+az*f[1],cell[2]+y,z-ax*f[1]-az*f[2]
        end
        scan,scanAt=cells,os.epoch("utc")
        return true,{total=#scan,time=scanAt}
    end,
    scanpage=function(index)
        if not scan or type(index)~="number" or index%1~=0 or index<1 or index>#scan then return false,"No scan page" end
        local cells={}
        for i=index,math.min(index+15,#scan) do cells[#cells+1]=scan[i] end
        return true,{cells=cells,last=index+#cells>#scan,time=scanAt}
    end,
}
local function position(action)
    local vector=offsets[dir]
    if action=="forward" then x,z=x+vector[1],z+vector[2]
    elseif action=="back" then x,z=x-vector[1],z-vector[2]
    elseif action=="up" then y=y+1
    elseif action=="down" then y=y-1
    elseif action=="left" then dir=(dir+2)%4+1
    elseif action=="right" then dir=dir%4+1 end
end

print("Listening for paired controller #"..controller)
while true do
    local sender,packet=rednet.receive(P.name,1)
    local now=os.clock()
    if lease and now>lease then session,last,lease=nil,nil,nil end
    if sender==controller then
        local data=P.unpack(key,sender,id,packet)
        local stamp=type(data)=="table" and data.issued
        if type(stamp)=="number" and math.abs(os.epoch("utc")-stamp)<=4500 then
            if packet.kind=="hello" and packet.seq==0 and packet.to==-1 and packet.session~=hello then
                hello,session,last,lease=packet.session,P.token(),0,now+18
                rednet.send(sender,P.pack(key,id,sender,session,0,"found",
                    {discovery=hello,name=(os.getComputerLabel() or ("Turtle "..id)):sub(1,32),run=run}),P.name)
            elseif packet.kind=="command" and packet.to==id and session==packet.session and packet.seq>last then
                last,lease=packet.seq,now+7
                local op=commands[data.action]
                local called,ok,extra=false,false,"Unsupported command"
                if op then called,ok,extra=pcall(op,data.argument) end
                if called and ok then position(data.action) end
                if not called then extra=op and ok or extra; ok=false end
                local reply=state()
                if data.action=="scanpage" and ok then reply.cells=nil end
                reply.ok=not not ok
                if type(extra)=="table" then reply.extra=extra
                else reply.text=tostring(extra or (ok and "OK" or "Blocked")):sub(1,100) end
                rednet.send(sender,P.pack(key,id,sender,session,last,"result",reply),P.name)
                if data.action=="stop" then session,last,lease=nil,nil,nil end
            end
        end
    end
end
