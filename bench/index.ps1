#requires -Version 7.2
param([string]$Scratch = [IO.Path]::GetTempPath(), [ValidateRange(1,20)][int]$Runs = 5)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../tests/process.ps1"
$area = New-SyntheticFolder $Scratch 've-index-bench'
$rows = [Collections.Generic.List[object]]::new()
function Measure-IndexRun([string]$Label, [string[]]$Arguments, [int]$Run) {
    $r = Invoke-EngineProcess $Arguments -SampleMemory
    if ($r.Code -ne 0) { throw "Failed $Label" }
    $summary = if ($Arguments[0] -eq 'search') { $r.Err } else { $r.Out }
    if ($summary -notmatch '(?:index|scan|search)_us=(\d+)') { throw 'Missing timer' }
    $time = [long]$Matches[1]
    if ($Arguments[0] -eq 'index') {
        $reads = if ($Label -eq 'build') { $n } elseif ($Label -eq 'edit') { 1 } else { 0 }
        if ($summary -notmatch "read=$reads reused=$($n-$reads) " -or $summary -notmatch "markdown_files=$n\b") { throw 'Unexpected reuse' }
        if ($Label -eq 'refresh' -and $summary -notmatch 'written=false') { throw 'Unchanged index rewritten' }
    } elseif ($Arguments[0] -eq 'stats') {
        if ($r.Out -notmatch "markdown_files=$n\b" -or $r.Out -notmatch "bytes=$($n*281)\b") { throw 'Wrong stats' }
    } elseif ($summary -notmatch "matching_lines=$($n/100)\b") { throw 'Wrong search count' }
    $size = (Get-ChildItem $store -File | Measure-Object Length -Sum).Sum
    $rows.Add([pscustomobject]@{Notes=$n;Operation=$Label;Run=$Run;InternalUs=$time;WallMs=[math]::Round($r.WallMs,3);PeakBytes=$r.SampledPeakBytes;StoreBytes=[long]$size})
    $r.Out -replace 'scan_us=\d+',''
}
foreach ($n in 100,1000,10000) {
    $root = (New-Item -ItemType Directory "$area/$n-vault").FullName
    $store = (New-Item -ItemType Directory "$area/$n-store").FullName
    for ($i=0; $i -lt $n; $i++) {
        if ($i%100 -eq 0) { $dir = New-Item -ItemType Directory "$root/group-$i" }
        $key = if ($i%100 -eq 0) { 'needle' } else { 'filler' }
        $note = "---`ncategory: demo`n---`n# Note $($i.ToString('D5'))`n[[Index]] $key`n" + ("plain words for a synthetic document.`n" * 6)
        [IO.File]::WriteAllText("$dir/$($i.ToString('D5')).md",$note)
    }
    Write-Host "Benchmarking $n notes in $area"
    $null = Measure-IndexRun 'build' @('index',$root,$store) 0
    foreach ($i in 1..$Runs) {
        $null = Measure-IndexRun 'refresh' @('index',$root,$store) $i
        foreach ($cmd in 'stats','search') {
            $params = @($cmd,$root)
            if ($cmd -eq 'search') { $params += 'NEEDLE' }
            $direct = Measure-IndexRun "direct-$cmd" $params $i
            $indexed = Measure-IndexRun "indexed-$cmd" ($params + @('--index',$store)) $i
            if ($indexed -cne $direct) { throw "Parity failure for $cmd" }
        }
        $text = [IO.File]::ReadAllText("$root/group-0/00000.md")
        [IO.File]::WriteAllText("$root/group-0/00000.md",$(if ($i%2) { $text.Replace('demo','test') } else { $text.Replace('test','demo') }))
        $null = Measure-IndexRun 'edit' @('index',$root,$store) $i
    }
    $rows | Export-Csv "$area/measurements.csv"
}
$rows | Format-Table -AutoSize
