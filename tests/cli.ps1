#requires -Version 7.2
param([string]$Scratch = [IO.Path]::GetTempPath())
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/process.ps1"
$script:checks = 0
function Assert-Case([bool]$Passed, [string]$Label) {
    if (!$Passed) { throw "Failed $Label" }
    $script:checks++
}
function Get-Snapshot($Path) {
    (Get-ChildItem $Path -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
        "$($_.FullName) $($_.LastWriteTimeUtc.Ticks) $((Get-FileHash -LiteralPath $_.FullName).Hash)"
    }) -join '|'
}
$area = New-SyntheticFolder $Scratch 've-tests'
$root = Join-Path $area 'test λ vault'
Copy-Item -LiteralPath "$PSScriptRoot/fixtures/vault" -Destination $root -Recurse
$before = Get-Snapshot $root
$help = Invoke-EngineProcess @('--help')
Assert-Case ($help.Code -eq 0 -and $help.Out.Contains('search ROOT')) 'help'
Assert-Case ((Invoke-EngineProcess @('--version')).Out.Trim() -eq 'vault-engine 0.1.0') 'version'
foreach ($bad in @(@('unknown','.'),@('scan',"$root/missing"),@('stats',"$root/../"),@('scan',$root,'--ignore'),@('search',$root,''),@('scan','//invalid/share'))) {
    Assert-Case ((Invoke-EngineProcess $bad).Code -eq 2) 'reject arguments or root'
}
$scan = Invoke-EngineProcess @('scan',$root)
$expected = "Alpha/same.md`nAlpha/深い/λ🙂.MD`nBeta/same.md`nempty.md`n"
Assert-Case ($scan.Code -eq 0 -and $scan.Out -ceq $expected) 'exact discovery'
$stats = Invoke-EngineProcess @('stats',$root)
$files = Get-ChildItem $root -Recurse -File -Filter '*.md'
$bytes = $chars = $words = 0
foreach ($file in $files) {
    $s = [IO.File]::ReadAllText($file.FullName)
    $chars += ($s.EnumerateRunes() | Measure-Object).Count
    $bytes += $file.Length
    $words += [regex]::Matches($s,'\S+').Count
}
$counts = "markdown_files=4`ndirectories=3`nwords=$words`ncharacters=$chars`nbytes=$bytes`nfailed_files=0 failed_directories=0`nscan_us="
Assert-Case ($stats.Code -eq 0 -and $stats.Out.StartsWith($counts)) 'independent counts'
$hits = Invoke-EngineProcess @('search',$root,'NEedle')
$lines = "Alpha/same.md:5:See [[same]] and NeEdLe.`nAlpha/深い/λ🙂.MD:2:Café needle`nBeta/same.md:1:Needle first`nBeta/same.md:3:end NEEDLE`n"
Assert-Case ($hits.Code -eq 0 -and $hits.Out -ceq $lines -and $hits.Err -match 'matching_lines=4 .*search_us=\d+') 'line numbers and snippets'
Assert-Case ((Invoke-EngineProcess @('search',$root,'needle')).Out -ceq $lines) 'stable ordering'
Assert-Case ((Invoke-EngineProcess @('search',$root,'CAFÉ')).Err -match 'matching_lines=2 ') 'Unicode fold'
Assert-Case ((Invoke-EngineProcess @('search',$root,'absent')).Out -eq '') 'no matches'
Assert-Case ((Get-Snapshot $root) -ceq $before) 'unchanged bytes, paths and write times'
foreach ($name in '.git','.trash','.Obsidian','drafts','cache') {
    $dir = New-Item -ItemType Directory -Path "$root/Alpha/$name"
    [IO.File]::WriteAllText("$dir/hidden.md",'excluded')
}
$rules = @('--ignore','DRAFTS','--ignore','cache')
Assert-Case ((Invoke-EngineProcess (@('scan',$root)+$rules)).Out -ceq $expected) 'additive excludes'
$outside = New-Item -ItemType Directory "$area/outside"
[IO.File]::WriteAllText("$outside/out.md",'OUTSIDE_CANARY')
if ($IsWindows) {
    $null = New-Item -ItemType Junction -Path "$root/loop" -Target $root
    $null = New-Item -ItemType Junction -Path "$root/escape" -Target $outside
    Assert-Case ((Invoke-EngineProcess @('scan',"$root/escape/")).Code -eq 2) 'junction root'
    $null = New-Item -ItemType Directory "$outside/sub"
    Assert-Case ((Invoke-EngineProcess @('scan',"$root/escape/sub")).Code -eq 2) 'junction ancestor'
}
try {
    $null = New-Item -ItemType SymbolicLink -Path "$root/link.md" -Target "$outside/out.md"
    $null = New-Item -ItemType SymbolicLink -Path "$root/symlink" -Target $outside
    Write-Output 'File and directory symlinks created'
} catch { Write-Output "Symlink creation unavailable. $($_.Exception.GetType().Name)" }
$guard = Invoke-EngineProcess @('search',$root,'OUTSIDE_CANARY')
Assert-Case ($guard.Code -eq 0 -and $guard.Out.Length -eq 0) 'no loops or link traversal'
$null = New-Item -ItemType HardLink -Path "$root/hard.md" -Target "$outside/out.md"
$discovery = Invoke-EngineProcess @('scan',$root)
Assert-Case ($discovery.Code -eq 1 -and $discovery.Err.Contains('hard.md') -and !$discovery.Out.Contains('hard.md') -and !$discovery.Out.Contains('link.md')) 'metadata rejects links'
$hard = Invoke-EngineProcess @('search',$root,'OUTSIDE_CANARY')
Assert-Case ($hard.Code -eq 1 -and $hard.Err.Contains('hard.md') -and !$hard.Out) 'hard link rejected'
$edge = New-Item -ItemType Directory "$area/edge"
[IO.File]::WriteAllText("$edge/large.md",('x' * 1048576) + " lateMATCH`e[31m")
[IO.File]::WriteAllBytes("$edge/bad.md",[byte[]](255,254))
[IO.File]::WriteAllText("$edge/busy.md",'LOCKED_CANARY')
[IO.File]::WriteAllText("$edge/a.md","lateMATCH")
$lock = [IO.File]::Open("$edge/busy.md",'Open','ReadWrite','None')
try {
    $lockedScan = Invoke-EngineProcess @('scan',$edge)
    Assert-Case ($lockedScan.Code -eq 0 -and $lockedScan.Out.Contains('busy.md')) 'Windows metadata accessible during data lock'
    $mixed = Invoke-EngineProcess @('search',$edge,'latematch')
    Assert-Case ($mixed.Code -eq 1 -and $mixed.Err.Contains('bad.md') -and $mixed.Err.Contains('busy.md') -and $mixed.Err.Contains('failed_files=2')) 'bad UTF-8 and locked file'
    Assert-Case ($mixed.Out.Contains('lateMATCH') -and !$mixed.Out.Contains("`e") -and $mixed.Out.Length -lt 250) 'long line and terminal controls'
    Assert-Case ($mixed.Out.StartsWith("a.md:1:lateMATCH") -and $mixed.Out.Contains("large.md:1:") -and $mixed.Err.Contains("matching_lines=2 ")) 'ordered batch with failures'
    Assert-Case (!$mixed.Err.Contains('lateMATCH')) 'no snippets in diagnostics'
} finally { $lock.Dispose() }
$huge = [IO.File]::Create("$edge/oversized.md")
try { $huge.SetLength(33554433) } finally { $huge.Dispose() }
$limited = Invoke-EngineProcess @('stats',$edge)
Assert-Case ($limited.Code -eq 1 -and $limited.Err.Contains('oversized.md') -and $limited.Out.Contains('failed_files=2')) 'size cap'
Write-Output "Passed $script:checks CLI checks. Synthetic inputs retained in $area"
