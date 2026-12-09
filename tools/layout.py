"""Offline Kindle PW4 calendar rasterizer (requires Pillow)."""
import calendar
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

W,H=1072,1448
CN="一二三四五六七八九"
MONTHS=list(CN)+["十","十一","十二"]
DAYS="一二三四五六日"

def annual(day):
    n=day.timetuple().tm_yday
    total=365+calendar.isleap(day.year)
    return n,total,(n*1000+total//2)//total

def holiday_label(day, holidays):
    for name,start,end in holidays:
        if start == day: return name+" · 今天"
        if day < start: return f"距 {name} 还有 {(start-day).days} 天"
    raise ValueError(f"missing next festival after {day}")

@lru_cache(maxsize=80)
def get_font(path,size):
    return ImageFont.truetype(str(path), size, index=2)

def render(day, data, font, bold, holidays, out):
    im=Image.new("L",(W,H),255)
    g=ImageDraw.Draw(im)
    def ft(size,b=False):
        return get_font(bold if b else font,size)
    def txt(x,y,s,size=28,b=False,fill=0,anchor="lt",limit=None,floor=24,within=None):
        f=ft(size,b)
        if limit is not None:
            while g.textlength(s,font=f)>limit and size>floor:
                size-=1
                f=ft(size,b)
            if g.textlength(s,font=f)>limit:
                raise ValueError(f"Text too wide: {day} {s}")
        lx,ty,rx,by=g.textbbox((x,y),s,font=f,anchor=anchor)
        a,b,c,d=within or (44,40,1028,1428)
        if not (a<=lx<=rx<=c and b<=ty<=by<=d):
            raise ValueError(f"Text outside its region: {day} {s} {(lx,ty,rx,by)} vs {(a,b,c,d)}")
        g.text((x,y),s,font=f,fill=fill,anchor=anchor)
    def rule(y,color=0,w=1):
        g.line((45,y,1027,y),fill=color,width=w)
    weeks=calendar.Calendar(calendar.MONDAY).monthdatescalendar(day.year,day.month)
    if not 4<=len(weeks)<=6: raise ValueError("expected 4 to 6 calendar rows")
    real=[d for week in weeks for d in week if d.month==day.month]
    item=data[day]
    wk1,wk2=real[0].isocalendar().week,real[-1].isocalendar().week
    txt(47,50,MONTHS[day.month-1]+"月",96,True)
    txt(54,163,f"{calendar.month_name[day.month].upper()}  {day.year}",30,True)
    f,l=data[real[0]],data[real[-1]]
    yr=f["year"]+"年 · "+f["animal"]
    if f["year"]!=l["year"]: yr += " → "+l["year"]+"年 · "+l["animal"]
    rng=f["month"]+"月" if f["month"]==l["month"] else f["month"]+"月 — "+l["month"]+"月"
    txt(1024,59,yr,34,True,anchor="rt",limit=540,within=(465,54,1028,105))
    txt(1024,111,"农历 "+rng,32,anchor="rt",limit=520,within=(490,106,1028,151))
    txt(1024,157,f"第 {wk1}–{wk2} 周",30,anchor="rt",limit=520)
    rule(220,0,3)
    left,step=46,140
    for c,label in enumerate(DAYS): txt(left+c*step+70,247,"周"+label,32,True,anchor="mt")
    top=300
    h=640//len(weeks)
    rule(top,76)
    for j in range(8): g.line((left+j*step,top,left+j*step,top+h*len(weeks)),fill=180,width=1)
    for i,week in enumerate(weeks):
        for j,d in enumerate(week):
            if d.month!=day.month: continue
            cx=left+j*step+35; y=top+i*h
            active=d==day
            if active:
                g.ellipse((cx-25,y+8,cx+25,y+58),fill=0)
                g.ellipse((cx-22,y+11,cx+22,y+55),outline=255,width=1)
            v=data[d]
            txt(cx,y+18,str(d.day),33,True,255 if active else 0,anchor="mt",within=(cx-24,y+8,cx+24,y+57))
            sub=v["term"] or (v["month"]+"月" if v["lunar_day"]=="初一" else v["lunar_day"])
            txt(cx-21,y+h-39,sub,27,bool(v["term"]),18,limit=119,floor=25,within=(cx-21,y+60,cx+103,y+h-3))
        if i<len(weeks)-1: rule(top+(i+1)*h,179)
    rule(944,0,3)
    txt(54,969,"今天  "+f"{day.month:02d}/{day.day:02d}"+" · 周"+DAYS[day.weekday()],31,True,limit=370)
    txt(54,1010,str(day.day),70,True)
    txt(152,1017,"农历"+item["month"]+"月"+item["lunar_day"],32,True,limit=281,floor=28,within=(150,1011,438,1055))
    txt(152,1062,item["year"]+"年 "+item["gzmonth"]+"月 "+item["gzday"]+"日",27,limit=281,floor=26)
    txt(1023,979,item["term_next"],32,True,anchor="rt",limit=260)
    txt(1023,1041,item["xiu"],33,True,anchor="rt",limit=260)
    g.line((442,964,442,1094),fill=185,width=1)
    g.line((749,964,749,1094),fill=185,width=1)
    frac=item["moon_fraction"]
    box=(465,975,561,1071)
    g.ellipse(box,fill=23,outline=0,width=3)
    if 0<=frac<=1:
        from math import sqrt
        radius=46; cx=513; cy=1023
        for yy in range(-radius,radius+1):
            span=sqrt(radius*radius-yy*yy)
            a,b=(cx+span*(1-2*frac),cx+span) if item["waxing"] else (cx-span,cx-span*(1-2*frac))
            if b-a>=1: g.line((round(a),cy+yy,round(b),cy+yy),fill=238)
    txt(576,988,item["phase"],31,True,limit=143)
    txt(576,1032,f"照亮{frac:.0%}",27,limit=143)
    rule(1112,0,2)
    txt(53,1132,"宜",36,True)
    txt(117,1138," · ".join(item["yi"]) or "暂无",32,limit=900,floor=28)
    txt(53,1180,"忌",36,True)
    txt(117,1186," · ".join(item["ji"]) or "暂无",32,limit=900,floor=28)
    txt(54,1235," · ".join(item["notes"]),28,limit=962,floor=26)
    rule(1290,0,3)
    txt(53,1365,holiday_label(day,holidays),35,True,limit=454,within=(48,1360,511,1419))
    n,total,p=annual(day)
    txt(1019,1371,f"{n}／{total}天 · 第{day.isocalendar().week}周 · {p/10:.1f}%",31,
        anchor="rt",limit=505,floor=29,within=(519,1361,1024,1420))
    x1,x2,y=53,1019,1320
    g.rectangle((x1,y,x2,y+18),outline=0,width=2)
    end=x1+3+round((x2-x1-6)*p/1000)
    if end>x1+3: g.rectangle((x1+3,y+3,end,y+15),fill=0)
    im.save(out,format="PNG",compress_level=7)

def expired(font,out):
    im=Image.new("L",(W,H),255)
    g=ImageDraw.Draw(im)
    for y,s,size in [(575,"日历日期包已到期",62),(685,"请通过 USB 更新日期包",42)]:
        g.text((W//2,y),s,font=ImageFont.truetype(str(font),size,index=2),anchor="mt",fill=0)
    im.save(out,format="PNG")
