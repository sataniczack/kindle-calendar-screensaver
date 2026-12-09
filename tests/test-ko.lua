local path=arg[1] or "main.lua"
local index="578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423"
local midnight=1796313600
local now=midnight-240
local pack="/mnt/us/extensions/calendar-native-control/date-pack-ten/"
local marker, bad, native, stock_count, rendered, refreshed, actual, alarms = nil,false,false,0,nil,0,"screenSaver",0
local frontlight,battery,rotation=0,85,0
local auto,dual,legacy,raw=false,false,false,0
local panel,owner_marker,owner_temp,setup_works=0,nil,nil,true
local readlines={index.."  2026-12-03.png",index.."  2026-12-04.png",index.."  2026-12-05.png"}
local open,remove,rename=io.open,os.remove,os.rename
os.time=function() return now end
io.open=function(p,m)
 if p=="/proc/self/stat" then
  return {read=function()return "42 (luajit) S "..string.rep("0 ",18).."987 0" end,close=function()end}
 elseif p=="/tmp/z-calendar-ko-owner-v171" and owner_marker then
  return {read=function()return owner_marker:gsub("\n$","") end,close=function()end}
 elseif p=="/tmp/z-calendar-ko-owner-v171.42" then
  return {write=function(_,s)owner_temp=s;return true end,close=function()return true end}
 elseif p=="/sys/class/backlight/bl/actual_brightness" and panel~=nil then
  return {read=function()return tostring(panel) end,close=function()end}
 elseif p=="/sys/class/rtc/rtc0/wakealarm" then
  if raw==nil then return nil end
  return {read=function() return tostring(raw) end,close=function() end}
 elseif p==pack.."files.sha256" then
  return {lines=function() local i=0; return function() i=i+1; return readlines[i] end end,close=function()end}
 elseif p:match("result.txt$") then return {write=function()return true end,close=function()return true end}
 elseif p:match("remember%-daily%.tmp$") then return {write=function(_,s) marker=s;return true end,close=function()return true end}
 elseif p:match("remember%-daily$") and marker then return {read=function()return marker end,close=function()return true end} end
 return nil
end
io.popen=function(cmd)
 return {read=function()return ((bad and cmd:match("2026%-12%-03")) and string.rep("a",64) or index).."  -";end,close=function()return true end}
end
os.remove=function() if not marker then return nil,"absent",2 end marker=nil;return true end
os.rename=function(a,b)if b=="/tmp/z-calendar-ko-owner-v171" then owner_marker=owner_temp end;return true end
local rtc={getWakeupAlarmEpoch=function(self)return self.epoch end,unsetWakeupAlarm=function(self)self.epoch=nil end}
local mgr={_task_queue={},rtc=rtc}
function mgr:addTask(s,cb)
 alarms=alarms+1
 self._task_queue[#self._task_queue+1]={callback=cb,epoch=now+s}
 self.rtc.epoch=self._task_queue[#self._task_queue].epoch
end
function mgr:removeTasks(_,cb)
 for i=#self._task_queue,1,-1 do if self._task_queue[i].callback==cb then table.remove(self._task_queue,i) end end
end
local power={getPowerdState=function()return actual end,getCapacityHW=function()return battery end,frontlightIntensityHW=function()return frontlight end}
local screen={bb={}, DEVICE_ROTATED_UPRIGHT=0,getWidth=function()return 1072 end,getHeight=function()return 1448 end,getRotationMode=function()return rotation end,refreshFull=function()refreshed=refreshed+1 end}
local saver={setup=function(self,event) stock_count=stock_count+1;self.ui=setup_works and {} or nil;self.image_file="stock";self.image=nil end}
local device={screen=screen,wakeup_mgr=mgr,screen_saver_mode=false,supportsScreensaver=function()return true end,getPowerDevice=function()return power end}
function device:intoScreenSaver(source)
 if not self.screen_saver_mode then saver:setup(); rendered=saver.image_file; self.screen_saver_mode=true end
 if self.plugin then self.plugin:onSuspend() end
end
function device:readyToSuspend()end
local into,ready,setup=device.intoScreenSaver,device.readyToSuspend,saver.setup
package.loaded.device=device
package.loaded["ui/screensaver"]=saver
package.loaded["device/kindle/mockrtc"]=rtc
package.loaded["ui/uimanager"]={show=function()end}
package.loaded["ui/widget/infomessage"]={new=function(_,o)return o end}
package.loaded["ui/widget/container/widgetcontainer"]={extend=function(_,o)return o end}
package.loaded["libs/libkoreader-lfs"]={attributes=function(p)
 if p:match("dual%-ready%-v17$") then return dual and "directory" or nil end
 if p:match("native%-at%-boot$") or p:match("native%-use%-direct$") then return auto and "directory" or nil end
 if p:match("%-v1/on$") then return legacy and "directory" or nil end
 return native and "directory" or nil
end}
package.loaded["ui/widget/imagewidget"]={new=function(_,o)
 return {getSize=function()end,getOriginalWidth=function()return 1072 end,getOriginalHeight=function()return 1448 end,
 paintTo=function()rendered=o.file end,free=function()end}
end}
local P=assert(loadfile(path))()
local function launch()
 local p=setmetatable({}, {__index=P});device.plugin=p;p:init();return p
end
local function wake(p) device.screen_saver_mode=false;p:onResume() end
local p=launch()
local menu={};p:addToMainMenu(menu)
assert(menu.calendar_date_control.text=="日历屏保" and #menu.calendar_date_control.sub_item_table==4)
device:intoScreenSaver(2); assert(rendered=="stock" and alarms==0)
wake(p)
p:enableRemembered();assert(marker and alarms==0)
device:intoScreenSaver(2);assert(rendered==pack.."2026-12-03.png" and refreshed==0 and saver.setup==setup and alarms==0)
device:readyToSuspend(10); assert(refreshed==0 and mgr._task_queue[1].epoch==midnight)
now=midnight+5; local task=mgr._task_queue[1];task.callback();table.remove(mgr._task_queue,1)
assert(rendered==pack.."2026-12-04.png" and refreshed==1 and mgr._task_queue[1].epoch==midnight+86400)
wake(p);assert(#mgr._task_queue==0)
p:onCloseWidget();p=launch();assert(p.enabled and #mgr._task_queue==0)
now=midnight-5; device:intoScreenSaver(2);device:readyToSuspend(10)
assert(mgr._task_queue[1].epoch==midnight+15)
wake(p)
bad=true; device:intoScreenSaver(2);assert(rendered=="stock");wake(p);bad=false
rotation=1;device:intoScreenSaver(2);assert(rendered=="stock");wake(p);rotation=0
native=true;device:intoScreenSaver(2);assert(rendered=="stock");device:readyToSuspend(10);assert(#mgr._task_queue==0);wake(p);native=false
local foreign={epoch=midnight,callback=function()end};mgr._task_queue={foreign}
device:intoScreenSaver(2);device:readyToSuspend(10);assert(#mgr._task_queue==1 and mgr._task_queue[1]==foreign);wake(p);mgr._task_queue={}
p:disable(true);assert(not marker and device.intoScreenSaver==into and device.readyToSuspend==ready)
device:intoScreenSaver(2);assert(rendered=="stock");wake(p);p:onCloseWidget()
assert(not launch().enabled)
print("PASS KOReader: Chinese menu, stock first render, no late duplicate, midnight, near-midnight, corrupt/rotated, native/foreign guard, restart and rollback")

device.plugin:onCloseWidget()
auto=true; native=true; dual=false; now=midnight-240
p=launch()
device:intoScreenSaver(2);device:readyToSuspend(10)
assert(rendered=="stock" and #mgr._task_queue==0)
wake(p)
dual=true
device:intoScreenSaver(2);assert(rendered==pack.."2026-12-03.png" and marker==nil and owner_marker=="42 987\n")
frontlight=15
panel=15; device:readyToSuspend(10); assert(#mgr._task_queue==0)
panel=nil; device:readyToSuspend(10); assert(#mgr._task_queue==0)
panel=0
raw=midnight-30; device:readyToSuspend(10); assert(#mgr._task_queue==0 and raw==midnight-30)
raw=nil; device:readyToSuspend(10); assert(#mgr._task_queue==0)
raw=0; device:readyToSuspend(10); assert(#mgr._task_queue==1 and mgr._task_queue[1].epoch==midnight)
raw=midnight-30; device:readyToSuspend(10); assert(#mgr._task_queue==0 and raw==midnight-30)
raw=0; device:readyToSuspend(10); assert(#mgr._task_queue==1)
now=midnight+5; task=mgr._task_queue[1]; task.callback(); table.remove(mgr._task_queue,1)
assert(rendered==pack.."2026-12-04.png" and #mgr._task_queue==1 and mgr._task_queue[1].epoch==midnight+86400)
wake(p); assert(#mgr._task_queue==0)
p:onCloseWidget();p=launch(); assert(p.enabled)
legacy=true;device:intoScreenSaver(2);assert(rendered=="stock");wake(p);legacy=false
device:intoScreenSaver(2);assert(rendered==pack.."2026-12-04.png")
auto=false;native=false;dual=false
device:readyToSuspend(10); assert(#mgr._task_queue==0)
wake(p);device:intoScreenSaver(2);assert(rendered=="stock");wake(p)
p:onCloseWidget();p=launch();assert(not p.enabled and marker==nil)
print("PASS auto: startup handshake, no per-app opt-in, native/KO mode transitions, midnight and repeated Ready, preserve hardware alarm, original KO screensaver after global disable")

auto=true;native=true;dual=true;now=midnight-240;setup_works=false
p:onCloseWidget();p=launch(); device:intoScreenSaver(2); assert(rendered=="stock")
panel=15;device:readyToSuspend(10);assert(rendered=="stock")
panel=0;device:readyToSuspend(10);assert(rendered==pack.."2026-12-03.png")
wake(p)
print("PASS real-device regression: configured intensity 15 with physical 0, unknown/lit fail closed, verified repaint after an early ready")
