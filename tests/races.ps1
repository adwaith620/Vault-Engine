#requires -Version 7.2
param([string]$Scratch = [IO.Path]::GetTempPath(), [ValidateRange(1,100)][int]$Rounds = 10)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'This test uses Windows junctions.' }
. "$PSScriptRoot/process.ps1"
$area = New-SyntheticFolder $Scratch 've-race'
$root = (New-Item -ItemType Directory "$area/root").FullName
$outside = (New-Item -ItemType Directory "$area/outside").FullName
[IO.File]::WriteAllText("$outside/secret.md",'OUTSIDE_CANARY')
# Give the worker time to replace a listed entry before the walker reaches it.
for ($i=0; $i -lt 80; $i++) {
    [IO.File]::WriteAllText("$root/a$i.md","")
}
$dir = "$root/swap"
$leaf = "$root/swap.md"
$null = New-Item -ItemType Directory "$area/real"
[IO.File]::WriteAllText("$area/real/inside.md",'inside')
[IO.File]::WriteAllText("$area/real.md",'inside')
$null = New-Item -ItemType Junction -Path "$area/link" -Target $outside
$null = New-Item -ItemType SymbolicLink -Path "$area/link.md" -Target "$outside/secret.md"
$stop = [Threading.CancellationTokenSource]::new()
$ready = [Threading.ManualResetEventSlim]::new()
$worker = Start-ThreadJob -ArgumentList $area,$dir,$leaf,$stop,$ready -ScriptBlock {
    param($area,$dir,$leaf,$stop,$ready)
    function Move-TestEntry($from,$to,$folder) {
        for ($attempt=0; $attempt -lt 200; $attempt++) {
            try {
                if ($folder) { [IO.Directory]::Move($from,$to) } else { [IO.File]::Move($from,$to) }
                return
            } catch [IO.IOException], [UnauthorizedAccessException] {
                [Threading.Thread]::Sleep(1)
            }
        }
        throw "Unable to move test entry"
    }
    $swaps = 0
    while (!$stop.IsCancellationRequested) {
        foreach ($kind in 'real','link') {
            Move-TestEntry "$area/$kind" $dir $true
            Move-TestEntry "$area/$kind.md" $leaf $false
            $ready.Set()
            [Threading.Thread]::Sleep(2)
            Move-TestEntry $leaf "$area/$kind.md" $false
            Move-TestEntry $dir "$area/$kind" $true
            $swaps++
        }
    }
    $swaps
}
try {
    if (!$ready.Wait(5000)) { throw 'Swap worker did not start' }
    $partial = 0
    foreach ($round in 1..$Rounds) {
        foreach ($verb in 'scan','stats','search') {
            $argsList = @($verb,$root)
            if ($verb -eq 'search') { $argsList += 'OUTSIDE_CANARY' }
            $r = Invoke-EngineProcess $argsList
            if ($r.Code -notin 0,1 -or $r.Out -match 'OUTSIDE_CANARY|secret\.md' -or $r.Err -match 'OUTSIDE_CANARY|secret\.md') {
                throw "Unexpected result during $verb"
            }
            if ($verb -eq 'stats' -and $r.Out -notmatch 'words=[0-2]\ncharacters=(0|6|12)\nbytes=(0|6|12)\n') {
                throw 'Outside content or inconsistent totals'
            }
            if ($r.Code -eq 1) { $partial++ }
        }
    }
} finally {
    $stop.Cancel()
    $swaps = Receive-Job $worker -Wait -AutoRemoveJob
    $ready.Dispose()
    $stop.Dispose()
}
if ($swaps -lt 2) { throw 'Insufficient swaps' }
Write-Output "Passed $($Rounds * 3) processes across $swaps swaps, $partial partial results."
