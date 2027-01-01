# PowerShell 7 test driver. Only synthetic fixtures are passed to the child.
$binary = (Resolve-Path "$PSScriptRoot/../bin/vault-engine.exe").Path

function Invoke-EngineProcess([string[]]$Arguments, [switch]$SampleMemory) {
    $info = [Diagnostics.ProcessStartInfo]::new($binary)
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    foreach ($arg in $Arguments) { $info.ArgumentList.Add($arg) }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $child = [Diagnostics.Process]::Start($info)
    try {
        $stdout = $child.StandardOutput.ReadToEndAsync()
        $stderr = $child.StandardError.ReadToEndAsync()
        $peak = 0L
        if ($SampleMemory) {
            while (!$child.HasExited) {
                try {
                    $child.Refresh()
                    $peak = [Math]::Max($peak, $child.PeakWorkingSet64)
                } catch [InvalidOperationException] { break }
                if ($timer.Elapsed.TotalSeconds -gt 240) { break }
                [Threading.Thread]::Sleep(1)
            }
        }
        if (!$child.WaitForExit(240000)) { $child.Kill(); throw 'Child timed out' }
        $out = $stdout.GetAwaiter().GetResult()
        $err = $stderr.GetAwaiter().GetResult()
        $timer.Stop()
        [pscustomobject]@{
            Code = $child.ExitCode
            Out = $out
            Err = $err
            WallMs = $timer.Elapsed.TotalMilliseconds
            SampledPeakBytes = $peak
        }
    } finally { $child.Dispose() }
}

function New-SyntheticFolder([string]$Scratch, [string]$Label) {
    $path = Join-Path (Resolve-Path $Scratch).Path "$Label-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $path -ErrorAction Stop | Select-Object -ExpandProperty FullName
}
