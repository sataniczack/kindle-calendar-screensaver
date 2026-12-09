"""Build and verify a PW4 date pack. Only local input data; no network."""
import argparse, calendar, csv, hashlib, json, os, re, shutil, tempfile
from datetime import date, datetime, timedelta
from pathlib import Path
from importlib.metadata import version
from PIL import Image
from lunar_python import Solar
import ephem
from layout import render, expired, holiday_label

BASE=Path(__file__).resolve().parent
FIRST,LAST=date(2026,12,1),date(2036,11,30)
FONT=Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
BOLD=FONT.with_name("NotoSansCJK-Bold.ttc")
TERMS=dict(zip(("Moderate Cold","Severe Cold","Spring Commences","Spring Showers","Insects Waken","Vernal Equinox","Bright & Clear","Corn Rain","Summer Commences","Corn Forms","Corn on Ear","Summer Solstice","Moderate Heat","Great Heat","Autumn Commences","End of Heat","White Dew","Autumnal Equinox","Cold Dew","Frost","Winter Commences","Light Snow","Heavy Snow","Winter Solstice"),"小寒 大寒 立春 雨水 惊蛰 春分 清明 谷雨 立夏 小满 芒种 夏至 小暑 大暑 立秋 处暑 白露 秋分 寒露 霜降 立冬 小雪 大雪 冬至".split(),strict=True))
FIXED_FESTIVALS={(1,1):"元旦",(5,1):"劳动节",(10,1):"国庆节"}
LUNAR_FESTIVALS={(1,1):"春节",(5,5):"端午节",(8,15):"中秋节"}
def festivals(terms):
    entries=[]
    for d in dates(FIRST,date(2037,1,1)):
        l=Solar.fromYmd(d.year,d.month,d.day).getLunar()
        names=[FIXED_FESTIVALS.get((d.month,d.day)),
               LUNAR_FESTIVALS.get((l.getMonth(),l.getDay())),
               "清明节" if terms.get(d)=="清明" else None]
        names=[x for x in names if x]
        if names: entries.append(("·".join(names),d,d))
    return entries
ALIASES=str.maketrans("馬龍雞豬閏臘鼕","马龙鸡猪闰腊冬")
def dates(first,last):
    return (first+timedelta(i) for i in range((last-first).days+1))
def sha(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda:f.read(65536),b""): h.update(chunk)
    return h.hexdigest()
def lunar_and_terms():
    table, terms, hko_numbers={},{},{}
    for year in range(2026,2037):
        if year<=2028:
            with (BASE/"data"/f"hko-{year}.csv").open(encoding="utf-8-sig",newline="") as f:
                for row in list(csv.reader(f))[1:]:
                    if not row or not re.fullmatch(r"\d{1,2}-[a-zA-Z]{3}-\d{2}",row[0]): continue
                    d=datetime.strptime(row[0],"%d-%b-%y").date()
                    if d in table or len(row)!=5: raise ValueError(f"invalid HKO row: {row}")
                    table[d]=tuple(x.strip().translate(ALIASES) for x in row[1:])
            if sum(d.year==year for d in table)!=365+calendar.isleap(year): raise ValueError("incomplete HKO year")
        n=0; previous_month=None
        for line in (BASE/"data"/f"hko-terms-{year}.txt").read_text("utf-8-sig").splitlines():
            fields=re.split(r"\s{2,}",line.strip())
            if len(fields)<3 or not re.fullmatch(r"\d{4}/\d{1,2}/\d{1,2}",fields[0]): continue
            d=date(*map(int,fields[0].split("/")))
            if d in hko_numbers or d.year!=year: raise ValueError("invalid HKO date row")
            m=re.fullmatch(r"(\d{1,2})(?:st|nd|rd|th) Lunar Month",fields[1])
            if m:
                month=int(m[1])
                leap=previous_month is not None and abs(previous_month)==month
                previous_month=-month if leap else month
                lunar_day=1
            else:
                lunar_day=int(fields[1])
            hko_numbers[d]=(previous_month,lunar_day)
            if len(fields)>=4:
                terms[d]=TERMS[fields[3]]
                n+=1
        if n!=24 or sum(d.year==year for d in hko_numbers)!=365+calendar.isleap(year):
            raise ValueError(f"incomplete HKO year {year}, terms={n}")
    return table,terms,hko_numbers

def moon(d):
    dt=datetime(d.year,d.month,d.day,4) # noon in UTC+8
    t=ephem.Date(dt)
    m=ephem.Moon(t)
    waxing=ephem.previous_new_moon(t)>ephem.previous_full_moon(t)
    events=(("新月",ephem.previous_new_moon,ephem.next_new_moon),("上弦",ephem.previous_first_quarter_moon,ephem.next_first_quarter_moon),("满月",ephem.previous_full_moon,ephem.next_full_moon),("下弦",ephem.previous_last_quarter_moon,ephem.next_last_quarter_moon))
    fraction=float(m.phase)/100
    phase=("盈凸" if fraction>=.5 else "娥眉") if waxing else ("亏凸" if fraction>=.5 else "残月")
    for name, prev, nxt in events:
        if any((e(t).datetime()+timedelta(hours=8)).date()==d for e in (prev,nxt)):
            phase=name
            break
    return fraction,waxing,phase

def data_model():
    table,terms,hko_numbers=lunar_and_terms()
    samples=[]
    checkpoints=json.loads((BASE/"data"/"sources.json").read_bytes())["usno_checkpoints"]
    for label,usno in sorted(checkpoints.items()):
        d=date.fromisoformat(label)
        calc=round(moon(d)[0]*100)
        if abs(usno-calc)>1: raise ValueError(f"USNO differs: {d} {calc}/{usno}")
        samples.append((label,usno,calc))
    if len(samples)!=5: raise ValueError("expected five USNO samples")
    data={}
    for d in dates(date(2026,11,1),LAST):
        l=Solar.fromYmdHms(d.year,d.month,d.day,12,0,0).getLunar()
        expected_month, expected_day=hko_numbers[d]
        if l.getDay()!=expected_day or (expected_month is not None and l.getMonth()!=expected_month):
            raise ValueError(f"HKO/lunar-python difference on {d}: {hko_numbers[d]} vs {l.toString()}")
        year,animal,m,dd=l.getYearInGanZhi()+"年",l.getYearShengXiao(),l.getMonthInChinese()+"月",l.getDayInChinese()
        if d in table:
            cy,ca,cm,cd=table[d]
            def normalized_month(value):
                return value.replace("正","一").replace("腊","十二").replace("冬","十一")
            if (cy,ca,normalized_month(cm),cd)!=(year,animal,normalized_month(m),dd):
                raise ValueError(f"HKO CSV/lunar-python difference on {d}: {table[d]} vs {l.toString()}")
            m=cm
        future=min(t for t in terms if t>=d)
        sun=Solar.fromYmd(d.year,d.month,d.day)
        fraction,waxing,phase=moon(d)
        data[d]={"year":year[:-1],"animal":animal,"month":m.removesuffix("月"),"lunar_day":dd,
                 "gzmonth":l.getMonthInGanZhi(),"gzday":l.getDayInGanZhi(),"term":terms.get(d,""),
                 "term_next":("今天 · "+terms[future] if future==d else f"距 {terms[future]} {(future-d).days} 天"),
                 "xiu":l.getXiu()+"宿·"+l.getXiuLuck(),"yi":l.getDayYi()[:8],"ji":l.getDayJi()[:8],
                 "notes":["冲"+l.getDayChongDesc()+" 煞"+l.getDaySha(),l.getDayTianShen()+"（"+l.getDayTianShenType()+"）","建除 "+l.getZhiXing()+"日",sun.getXingZuo()+"座"],
                 "moon_fraction":fraction,"waxing":waxing,"phase":phase}
    return data,samples,festivals(terms)

def png(p):
    if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<4*1024*1024: raise ValueError(f"invalid file {p}")
    b=p.read_bytes()
    if b[:8]!=b"\x89PNG\r\n\x1a\n" or b[12:16]!=b"IHDR" or b[16:29]!=b"\x00\x00\x04\x30\x00\x00\x05\xa8\x08\x00\x00\x00\x00":
        raise ValueError(f"not 1072x1448 PNG gray8 {p}")
    with Image.open(p) as im:
        if im.format!="PNG" or im.mode!="L" or im.size!=(1072,1448) or "transparency" in im.info or im.n_frames!=1: raise ValueError(f"unsupported PNG {p}")
        im.verify()
    with Image.open(p) as im: im.load()
    return {"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()}

def inventory(pack, provenance=None):
    if not pack.is_dir() or pack.is_symlink(): raise ValueError("invalid pack directory")
    names=[d.isoformat()+".png" for d in dates(FIRST,LAST)]+["expiry.png"]
    actual={x.name for x in pack.iterdir()}
    if actual-set(names)-{"manifest.json","files.sha256"} or set(names)-actual: raise ValueError(f"unexpected/missing files: {sorted(actual^set(names))[:12]}")
    if provenance is None:
        m=pack/"manifest.json"
        if not m.is_file() or m.is_symlink() or m.stat().st_size>1024*1024: raise ValueError("invalid manifest")
        provenance=json.loads(m.read_bytes())["provenance"]
    return {"schema":1,"first":FIRST.isoformat(),"last":LAST.isoformat(),"timezone":"Asia/Shanghai",
            "provenance":provenance,"images":{n:png(pack/n) for n in names}}
def verify(pack):
    actual=inventory(pack)
    if actual!=json.loads((pack/"manifest.json").read_bytes()): raise ValueError("manifest mismatch")
    idx=pack/"files.sha256"
    if idx.exists():
        if idx.is_symlink() or idx.read_bytes()!="".join(f"{r['sha256']}  {n}\n" for n,r in sorted(actual["images"].items())).encode("ascii"):
            raise ValueError("runtime index mismatch")
    return actual
_params=None
def render_one(d):
    data,font,bold,holidays,stage=_params
    render(d,data,font,bold,holidays,stage/(d.isoformat()+".png"))

def generate(out, font=FONT,bold=BOLD):
    if out.exists(): raise FileExistsError(out)
    out.parent.mkdir(parents=True,exist_ok=True)
    data,samples,holidays=data_model()
    stage=Path(tempfile.mkdtemp(prefix=".kindle-build-",dir=out.parent))
    try:
        from multiprocessing import get_context
        global _params
        _params=(data,font,bold,holidays,stage)
        with get_context("fork").Pool(6) as pool:
            for i,_ in enumerate(pool.imap_unordered(render_one,dates(FIRST,LAST),chunksize=12),1):
                if i%500==0: print("rendered",i,flush=True)
        expired(font,stage/"expiry.png")
        prov={"layout":"large-type-v1.1","festivals":"calendar-date-only; no statutory breaks or make-up days","pillow":version("pillow"),"ephem":ephem.__version__,"lunar-python":"1.4.9",
              "fonts":[(p.name,sha(p)) for p in (font,bold)],"sources":{p.name:sha(p) for p in sorted((BASE/"data").iterdir())},"usno_spot_checks_percent":samples}
        (stage/"manifest.json").write_text(json.dumps(inventory(stage,prov),ensure_ascii=False,sort_keys=True,indent=2)+"\n",encoding="utf-8")
        verify(stage)
        stage.rename(out)
    finally:
        if stage.exists(): shutil.rmtree(stage)
    return len(list(dates(FIRST,LAST)))

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=["build","verify","preview"])
    p.add_argument("out",type=Path)
    p.add_argument("--font",type=Path,default=FONT)
    p.add_argument("--bold",type=Path,default=BOLD)
    a=p.parse_args()
    if a.mode=="build": print(f"Built and verified {generate(a.out,a.font,a.bold)} daily images")
    elif a.mode=="verify": print(f"Verified {len(verify(a.out)['images'])-1} daily images plus expiry")
    else:
        m,s,holidays=data_model()
        a.out.mkdir(parents=True,exist_ok=True)
        for iso in ("2026-11-18","2026-12-03","2027-02-06","2028-02-29","2028-12-31"):
            render(date.fromisoformat(iso),m,a.font,a.bold,holidays,a.out/(iso+".png"))
        print("USNO spot checks:",s)
