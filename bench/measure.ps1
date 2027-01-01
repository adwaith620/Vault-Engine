#requires -Version 7.2
param([switch]$Separate,[string]$Scratch = [IO.Path]::GetTempPath(), [ValidateRange(1,25)][int]$Runs = 5)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../tests/process.ps1"
$area = New-SyntheticFolder $Scratch 've-bench'
Write-Host "Synthetic data and raw metrics in $area"
Write-Host "Executable bytes $((Get-Item $binary).Length)"
$records = [Collections.Generic.List[object]]::new()
function Measure-CommandRun([string]$Verb,[string]$Root,[int]$Count,[int]$Iteration,[bool]$Memory) {
    $arguments = @($Verb)
    if ($Root) { $arguments += $Root }
    if ($Verb -eq 'search') { $arguments += 'NEEDLE' }
    $r = Invoke-EngineProcess $arguments -SampleMemory:$Memory
    if ($r.Code -ne 0) { throw "Unexpected status $($r.Code) for $Verb" }
    $internal = $null
    if ($Root) {
        $summary = if ($Verb -eq 'stats') { $r.Out } else { $r.Err }
        if ($summary -notmatch '(?:scan|search)_us=(\d+)') { throw 'Missing timing' }
        $internal = [int64]$Matches[1]
        if ($Verb -eq 'search') {
            $expected = $Count / 100
            if (!$summary.Contains("matching_lines=$expected ") -or [regex]::Matches($r.Out,"\n").Count -ne $expected) { throw 'Bad result count' }
        } elseif ($summary -notmatch "markdown_files=$Count\b") { throw 'Bad file count' }
        if ($Verb -eq 'scan' -and [regex]::Matches($r.Out,"\n").Count -ne $Count) { throw 'Bad path count' }
    } elseif ($r.Out.Trim() -ne 'vault-engine 0.1.0') { throw 'Wrong executable' }
    $records.Add([pscustomobject]@{
        Notes=$Count; Command=$Verb; Run=$Iteration; MemoryRun=$Memory
        WallMs=[Math]::Round($r.WallMs,4); InternalUs=$internal; SampledPeakBytes=$r.SampledPeakBytes
    })
}
# The first process of this harness is shown separately. No OS cache flush.
Measure-CommandRun '--version' '' 0 0 $false
foreach ($i in 1..$Runs) { Measure-CommandRun '--version' '' 0 $i $false }
foreach ($n in 100,1000,10000) {
    $commands = if ($Separate) { "scan","search","stats" } else { "scan","stats","search" }
    foreach ($verb in $commands) {
        if ($Separate -or $verb -eq "scan") {
            $root = New-Item -ItemType Directory "$area/$n-$verb"
            for ($i = 0; $i -lt $n; $i++) {
                $d = [int][Math]::Floor($i/100)
                if ($i % 100 -eq 0) { $dir = New-Item -ItemType Directory "$root/group-$d" }
                $key = if ($i % 100 -eq 0) { 'needle' } else { 'filler' }
                $note = "---`ncategory: demo`n---`n# Note $($i.ToString('D5'))`n[[Index]] $key`n" + ("plain words for a synthetic document.`n" * 6)
                [IO.File]::WriteAllText("$dir/$($i.ToString('D5')).md",$note)
            }
            Write-Host "$n notes of $([Text.Encoding]::UTF8.GetByteCount($note)) bytes each"
        }
        Write-Host "$verb $n"
        foreach ($i in 0..$Runs) { Measure-CommandRun $verb $root.FullName $n $i $false }
        Measure-CommandRun $verb $root.FullName $n 0 $true
        $records | Export-Csv "$area/measurements.csv"
    }
}
$records | Format-Table -AutoSize
