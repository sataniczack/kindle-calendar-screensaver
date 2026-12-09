param([Parameter(Mandatory=$true)][string]$UsbRoot, [switch]$Apply)
$ErrorActionPreference='Stop'
function Hash($p){(Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLowerInvariant()}
function Plain($p){
    if ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Unexpected link: $p"}
}
$root=(Resolve-Path -LiteralPath $UsbRoot).Path
if ($root -notmatch '^[A-Z]:\\$' -or $root -ieq "$env:SystemDrive\"){throw 'Expected the Kindle USB drive root.'}
$v=Join-Path $root 'system\version.txt'
Plain $v
if ((Get-Content -LiteralPath $v -TotalCount 1).Trim() -ne 'Kindle 5.16.2.1.1 (409754 002)'){throw 'Wrong Kindle firmware.'}
$n=Join-Path $root 'extensions\calendar-native-control'
$k=Join-Path $root 'koreader\plugins\calendardatecontrol.koplugin'
$boot=Join-Path $root 'linkss\bin\linkss'
$pack=Join-Path $n 'date-pack-ten'
$idx=Join-Path $pack 'files.sha256'
foreach ($p in @($PSScriptRoot,(Join-Path $root 'extensions'),$n,$pack,$idx,(Join-Path $root 'linkss'),(Join-Path $root 'linkss\bin'),$boot,(Join-Path $root 'koreader'),(Join-Path $root 'koreader\plugins'),$k)){Plain $p}
foreach ($marker in @('native-at-boot','native-use-direct')){
    if (Test-Path -LiteralPath (Join-Path $n $marker)){throw 'Disable the current calendar in KUAL and exit KOReader before installing.'}
}
if ((Hash (Join-Path $n 'menu.json')) -ne '3b2a1463c875a4779a33f7a06c82361596068a2aa472317e1d8bdfc71f26a108'){throw 'The v1.7 KUAL menu is required.'}
if ((Hash $boot) -ne 'adb39b0f0f0b21ad6e4af470c284b4726aca44f15ce2c759cc3fa5156d3dde27'){throw 'Current LinkSS hook does not match the approved baseline.'}
if ((Hash $idx) -ne '578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423' -or
    !(Test-Path -LiteralPath (Join-Path $pack '2036-11-30.png'))){throw 'The verified ten-year date pack is required.'}
$files=@(
 @{name='native-daily-v4.sh'; dir=$n; old='34238d5b73ac640b7f3486baaff8d161c74752d2e6a130b3855d5fbc4801dbab'; new='ac1cce68ac20f5ab2f1fa2732ddbc5433284650d9477c60c61406334a97e6d04'},
 @{name='main.lua'; dir=$k; old='96871fa3b0ad14c422b6e6a347a2eb425e1ff579e7d3153dd6350ff417e3233b'; new='90e14fb4a2cf2ad1b7529777c0b7f11f3ba7a5f85c30d86072d2b300428a0df4'},
 @{name='config.xml'; dir=$n; old='681133d5a76a6968f5083dd8e2ee44f4456b41fcc9b2a6479235e545a9b0b073'; new='3c184f808aae9f2e6c2e544a25869ce89660fc119329b215f05487003c8e22eb'}
)
foreach ($e in $files) {
    $e.src=Join-Path $PSScriptRoot $e.name
    $e.dst=Join-Path $e.dir $e.name
    Plain $e.src; Plain $e.dst
    if ((Hash $e.src) -ne $e.new -or (Hash $e.dst) -ne $e.old){throw "Verified v1.7 baseline and v1.7.1 source required: $($e.name)"}
}
if (!$Apply){'Verified v1.7 baseline and v1.7.1 package; nothing changed.';return}
$bk=Join-Path $PSScriptRoot ('backup-v1.7-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'-'+([guid]::NewGuid().ToString('N').Substring(0,8)))
[void][IO.Directory]::CreateDirectory($bk)
foreach ($e in $files) {
    $e.back=Join-Path $bk $e.name
    [IO.File]::Copy($e.dst,$e.back,$false)
    if ((Hash $e.back) -ne $e.old){throw "Backup mismatch: $($e.name)"}
}
$written=@()
try {
    foreach ($e in $files) {
        $written+=,$e
        [IO.File]::Copy($e.src,$e.dst,$true)
        if ((Hash $e.dst) -ne $e.new){throw "USB readback mismatch: $($e.name)"}
    }
} catch {
    $problem=$_
    $restoreErrors=@()
    foreach ($e in $written) {
        try {
            [IO.File]::Copy($e.back,$e.dst,$true)
            if ((Hash $e.dst) -ne $e.old){throw 'Rollback checksum mismatch'}
        } catch {$restoreErrors+= $_}
    }
    if ($restoreErrors.Count){throw "Upgrade failed and requires restoring backup: $bk ($problem)"}
    throw $problem
}
"Installed and verified v1.7.1. Existing date pack and LinkSS hook unchanged. v1.7 backup: $bk"
