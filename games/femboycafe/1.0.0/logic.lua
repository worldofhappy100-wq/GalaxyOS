local C={}
C.menu={"Tea","Coffee","Cookie","Cake","Croissant","Donut","Bubble tea","Ice cream"}
C.furniture={"Lavender chairs","Cream counters","Rose garlands","Window garden"}
C.outfits={"Lavender apron","Cream cardigan","Rose bow","Lilac hoodie"}
function C.new()
    return {day=1,cash=20,stock=10,menu=2,orders={},prepared=0,served=0,rep=0,
        furniture=0,staff=0,wardrobe=1,outfit=1,visitors=0,event="First day open"}
end
function C.order(s,rng)
    rng=rng or math.random
    if #s.orders>=4 or s.visitors>=5+s.staff then return false end
    s.orders[#s.orders+1]={item=rng(s.menu),ready=false}
    s.visitors=s.visitors+1
    return true
end
function C.cook(s,i)
    local order=s.orders[i]
    if not order or order.ready or s.stock<=0 then return false end
    s.stock,s.prepared,order.ready=s.stock-1,s.prepared+1,true
    return true
end
function C.serve(s,i)
    local order=s.orders[i]
    if not order or not order.ready then return false end
    table.remove(s.orders,i)
    s.cash=s.cash+4+order.item+s.furniture
    s.served,s.rep=s.served+1,s.rep+1+s.furniture
    return true
end
function C.buy(s,kind)
    local prices={stock=7,menu=8+s.menu*2,furniture=12+s.furniture*5,staff=18+s.staff*8,wardrobe=9+s.wardrobe*3}
    local limit={menu=#C.menu,furniture=#C.furniture,wardrobe=#C.outfits,staff=3}
    local cost=prices[kind]
    if not cost or s.cash<cost or s[kind]>=(limit[kind] or 999) then return false end
    s.cash=s.cash-cost
    s[kind]=s[kind]+(kind=="stock" and 8 or 1)
    return true
end
function C.nextDay(s,rng)
    if #s.orders>0 then return false end
    rng=rng or math.random
    s.day,s.visitors=s.day+1,0
    local events={"Quiet morning","Supplier gift +3","Neighbor tip +5","Good reviews +2"}
    local event=rng(#events)
    s.event=events[event]
    if event==2 then s.stock=s.stock+3 elseif event==3 then s.cash=s.cash+5 elseif event==4 then s.rep=s.rep+2 end
    return true
end
return C
