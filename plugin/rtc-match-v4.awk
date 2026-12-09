function leap(y){return y%4==0 && (y%100!=0 || y%400==0)}
function stamp(s, y,m,d,h,n,t,i,p,a) {
    if (s !~ /^[0-9][0-9][0-9][0-9][0-9][0-9]:[0-9][0-9][0-9][0-9][0-9][0-9]$/) return -1
    y=2000+substr(s,1,2); m=substr(s,3,2)+0; d=substr(s,5,2)+0
    h=substr(s,8,2)+0; n=substr(s,10,2)+0; t=substr(s,12,2)+0
    split("31 28 31 30 31 30 31 31 30 31 30 31",a," "); a[2]+=leap(y)
    if(m<1 || m>12 || d<1 || d>a[m] || h>23 || n>59 || t>59) return -1
    p=y-1
    d+=365*p+int(p/4)-int(p/100)+int(p/400)
    for(i=1;i<m;i++) d+=a[i]
    return ((d*24+h)*60+n)*60+t
}
function near(a,b){return a-b>=-4 && a-b<=4}
BEGIN{anchor=stamp(wake_utc)}
{
    if (anchor<0 || $0 !~ /powerd\[[0-9]+\].*:wakeup:from=SUSPENDED,reason[[:space:]]*=/) next
    t=stamp($1)
    if(t<0 || (!near(t,anchor) && !near(t,anchor+28800))) next
    reason=$0
    sub(/^.*:wakeup:from=SUSPENDED,reason[[:space:]]*=[[:space:]]*/, "", reason)
    sub(/[[:space:]]+$/, "", reason)
    if(reason=="unknown.POWERD_WAKEUP_REASON_RTC") { if(found && t!=seen) conflict=1; found=1; seen=t }
    else conflict=1
}
END{exit !(found && !conflict)}
