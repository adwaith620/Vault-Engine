#requires -Version 7.2
param([string]$Scratch = [IO.Path]::GetTempPath())
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/process.ps1"
$area = New-SyntheticFolder $Scratch 've-index'
$root = "$area/vault λ"
$store = (New-Item -ItemType Directory "$area/store").FullName
Copy-Item "$PSScriptRoot/fixtures/vault" $root -Recurse
$script:checks = 0
function Assert-Index([bool]$Result, [string]$Label) {
    if (!$Result) { throw "Failed $Label" }
    $script:checks++
}
function Invoke-Refresh([int]$Read,[int]$Reuse,[bool]$Write=$true) {
    $r = Invoke-EngineProcess @('index',$root,$store)
    Assert-Index ($r.Code -eq 0 -and $r.Out.Contains("read=$Read reused=$Reuse ") -and $r.Out.Contains("written=$($Write.ToString().ToLowerInvariant())")) "refresh $Read/$Reuse"
}
function Compare-Commands {
    foreach ($cmd in 'stats','search') {
        $params = @($cmd,$root)
        if ($cmd -eq 'search') { $params += 'NEEDLE' }
        $direct = Invoke-EngineProcess $params
        $indexed = Invoke-EngineProcess ($params+@('--index',$store))
        Assert-Index ($direct.Code -eq 0 -and $indexed.Code -eq 0 -and ($direct.Out -replace 'scan_us=\d+','') -ceq ($indexed.Out -replace 'scan_us=\d+','')) "parity $cmd"
    }
}
function Get-SourceDigest {
    (Get-ChildItem $root -Recurse -File | Sort-Object FullName | ForEach-Object {
        "$($_.FullName) $($_.LastWriteTimeUtc.Ticks) $((Get-FileHash -LiteralPath $_.FullName).Hash)"
    }) -join '|'
}
$before = Get-SourceDigest
Assert-Index ((Invoke-EngineProcess @('stats',$root,'--index',$store)).Code -eq 2) 'missing index'
foreach ($bad in $root,"$root/Alpha",$area,"$store/../store","$area/missing") {
    Assert-Index ((Invoke-EngineProcess @('index',$root,$bad)).Code -eq 2) 'unsafe store'
}
Assert-Index ((Get-SourceDigest) -ceq $before) 'source unchanged after rejects'
Invoke-Refresh 4 0
Compare-Commands
Assert-Index ((Get-SourceDigest) -ceq $before) 'source unchanged after build'
$first = "$store/vault-engine.a"
$second = "$store/vault-engine.b"
$stamp = (Get-Item $first).LastWriteTimeUtc
Invoke-Refresh 0 4 $false
$hold = [IO.File]::Open("$store/vault-engine.lock","Open","ReadWrite","ReadWrite")
try {
    # Blood 0.0.30 uses a sentinel byte for whole-file locks on Windows.
    $hold.Lock(0x7FFFFFFF00000000L,1)
    Assert-Index ((Invoke-EngineProcess @('index',$root,$store)).Code -eq 2) 'second writer rejected'
    Assert-Index ((Invoke-EngineProcess @('stats',$root,'--index',$store)).Code -eq 0) 'snapshot readable during writer lock'
} finally { $hold.Dispose() }
Assert-Index ((Get-Item $first).LastWriteTimeUtc -eq $stamp -and !(Test-Path $second)) 'no rewrite'
Assert-Index ((Invoke-EngineProcess @('index',"$root/Alpha",$store)).Code -eq 2) 'wrong root'
Assert-Index ((Invoke-EngineProcess @('stats',$root,'--ignore','Beta','--index',$store)).Code -eq 2) 'wrong rule set'
$note = "$root/Beta/same.md"
$time = (Get-Item $note).LastWriteTimeUtc
[IO.File]::WriteAllText($note,[IO.File]::ReadAllText($note).Replace('Needle','Change'))
[IO.File]::SetLastWriteTimeUtc($note,$time)
Assert-Index ((Invoke-EngineProcess @('search',$root,'Change','--index',$store)).Out -eq '') 'snapshot before refresh'
Invoke-Refresh 1 3
Compare-Commands
[IO.File]::WriteAllText("$root/new.md",'needle added')
Invoke-Refresh 1 4
Compare-Commands
[IO.File]::Move("$root/new.md","$root/renamed.md")
Invoke-Refresh 1 4
Compare-Commands
[IO.File]::Delete("$root/renamed.md")
Invoke-Refresh 0 4
Compare-Commands
$previous = (Get-FileHash $first).Hash
[IO.File]::WriteAllBytes("$root/bad.md",[byte[]](255,254))
Assert-Index ((Invoke-EngineProcess @('index',$root,$store)).Code -eq 2) 'invalid UTF-8 aborts build'
Assert-Index ((Get-FileHash $first).Hash -eq $previous) 'failed refresh preserves snapshot'
[IO.File]::Delete("$root/bad.md")
$lock = [IO.File]::Open($note,'Open','ReadWrite','None')
try {
    Invoke-Refresh 0 4 $false
    Assert-Index ((Invoke-EngineProcess @('search',$root,'Change','--index',$store)).Out.Contains('Change')) 'indexed query while source locked'
    Assert-Index ((Invoke-EngineProcess @('stats',$root)).Code -eq 1) 'direct read blocked'
} finally { $lock.Dispose() }
[IO.File]::WriteAllText($first,'VE1 12')
$recovered = Invoke-EngineProcess @('stats',$root,'--index',$store)
Assert-Index ($recovered.Code -eq 0 -and $recovered.Err.Contains('Warning:') -and $recovered.Out.Contains('markdown_files=5')) 'interrupted write fallback'
Invoke-Refresh 0 4
Compare-Commands
[IO.File]::WriteAllText($second,'VE1 99')
[IO.File]::WriteAllText($first,'VE1 12')
Assert-Index ((Invoke-EngineProcess @('stats',$root,'--index',$store)).Code -eq 2) 'both damaged'
$other = (New-Item -ItemType Directory "$area/other").FullName
[IO.File]::WriteAllText("$other/foreign.txt",'unrelated')
Assert-Index ((Invoke-EngineProcess @('index',$root,$other)).Code -eq 2) 'dedicated directory required'
if ($IsWindows) {
    $null = New-Item -ItemType Junction -Path "$area/alias" -Target $root
    Assert-Index ((Invoke-EngineProcess @('index',$root,"$area/alias/Alpha")).Code -eq 2) 'junction ancestor'
    $outside = (New-Item -ItemType Directory "$area/external").FullName
    [IO.File]::WriteAllText("$outside/secret.md",'OUTSIDE_CANARY')
    $null = New-Item -ItemType Junction -Path "$root/escape" -Target $outside
    $null = New-Item -ItemType SymbolicLink -Path "$root/escape.md" -Target "$outside/secret.md"
    $store = (New-Item -ItemType Directory "$area/fresh").FullName
    Invoke-Refresh 4 0
    Assert-Index ((Invoke-EngineProcess @('search',$root,'OUTSIDE_CANARY','--index',$store)).Out -eq '') 'external links excluded'
    $null = New-Item -ItemType HardLink -Path "$store/vault-engine.b" -Target "$outside/secret.md"
    Assert-Index ((Invoke-EngineProcess @('index',$root,$store)).Code -eq 2 -and [IO.File]::ReadAllText("$outside/secret.md") -eq 'OUTSIDE_CANARY') 'hard-linked slot rejected'
}
$empty = (New-Item -ItemType Directory "$area/empty").FullName
$emptyStore = (New-Item -ItemType Directory "$area/empty-store").FullName
$root = $empty
$store = $emptyStore
Invoke-Refresh 0 0
Invoke-Refresh 0 0 $false
Compare-Commands
[IO.File]::WriteAllText("$root/first.md","needle")
Invoke-Refresh 1 0
[IO.File]::Delete("$root/first.md")
Invoke-Refresh 0 0
Compare-Commands
$null = New-Item -ItemType Directory "$root/sub"
Invoke-Refresh 0 0
Compare-Commands
$null = New-Item -ItemType Directory "$root/sub/drafts"
[IO.File]::WriteAllText("$root/sub/drafts/private.md","private")
$ignoreStore = (New-Item -ItemType Directory "$area/ignore-store").FullName
$build = Invoke-EngineProcess @('index',$root,$ignoreStore,'--ignore','drafts')
Assert-Index ($build.Code -eq 0 -and $build.Out.Contains('markdown_files=0')) 'custom exclusions'
$ignored = Invoke-EngineProcess @('search',$root,'private','--index',$ignoreStore,'--ignore','drafts')
Assert-Index ($ignored.Code -eq 0 -and !$ignored.Out) 'excluded content absent'
Write-Output "Passed $script:checks index checks."
