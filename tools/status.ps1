<#
.SYNOPSIS
  Read-only "how's it going right now" for the live mixer: /state sampled twice (so counters
  show whether they are still climbing), this run's log events, and what is eating the CPU.

.DESCRIPTION
  Safe mid-service: reads /state and the log, writes nothing, touches no device.
  Only the current run is read - lines after the last "=== AudioMixer started" banner -
  because the log holds every run since it was created and a time-of-day filter matches
  earlier days too.

.EXAMPLE
  powershell -File tools\status.ps1
  powershell -File tools\status.ps1 -Since 07:00 -Interval 10
#>
param(
    [int]$Port = 7077,
    [int]$Interval = 5,                       # seconds between the two /state samples
    [string]$Since,                           # HH:mm[:ss] - count events from here (default: run start)
    [string]$Log = (Join-Path $env:TEMP 'AudioMixer.log')
)

$ErrorActionPreference = 'Stop'

function Get-MixerState {
    Invoke-RestMethod "http://127.0.0.1:$Port/state" -TimeoutSec 5
}

function Get-CpuSnapshot {
    $h = @{}
    Get-Process | ForEach-Object { if ($_.CPU -ne $null) { $h[$_.Id] = @{ Name = $_.Name; Cpu = $_.CPU; Start = $_.StartTime } } }
    $h
}

# --- process ---------------------------------------------------------------------------
$mixer = Get-Process AudioMixer -ErrorAction SilentlyContinue
if (-not $mixer) { Write-Host 'AudioMixer is not running.' -ForegroundColor Red; exit 1 }
$up = (Get-Date) - $mixer.StartTime
Write-Host ("AudioMixer pid {0}, up {1:h\:mm} (since {2:HH:mm})" -f $mixer.Id, $up, $mixer.StartTime)

# --- /state twice, CPU sampled over the same window --------------------------------------
try { $s1 = Get-MixerState } catch { Write-Host "/state unreachable on port $Port ($_)" -ForegroundColor Red; exit 1 }
$c1 = Get-CpuSnapshot
Start-Sleep -Seconds $Interval
$s2 = Get-MixerState
$c2 = Get-CpuSnapshot
if ($s2.replay) { Write-Host 'NOTE: this instance is a REPLAY.' -ForegroundColor Yellow }

Write-Host ''
Write-Host 'Buses'
foreach ($o in $s2.outputs) {
    $flag = if ($o.muted) { 'MUTED' } else { 'on air' }
    $rec = if ($o.recording) { 'rec' } else { 'NOT recording' }
    $lead = if ($o.winner -ge 0) { $s2.channels[$o.winner].label } elseif ($o.mode -eq 'Off') { '(all, Off)' } else { '-' }
    Write-Host ("  {0,-10} {1,-6} {2,-7} {3,-13} leader={4,-8} leveler={5:+0.0;-0.0} dB" -f `
        $o.label, $o.mode, $flag, $rec, $lead, $o.levelerGainDb)
}

Write-Host ''
Write-Host ("Mics (deltas over {0}s; speech target -24 dBFS, -120 right after a restart = sample again)" -f $Interval)
Write-Host ('  {0,-9}{1,-6}{2,8}{3,8}{4,12}{5,14}{6,10}' -f 'mic', 'state', 'speech', 'now', 'underruns', 'clipped', 'gain A/B')
for ($i = 0; $i -lt $s2.channels.Count; $i++) {
    $a = $s1.channels[$i]; $b = $s2.channels[$i]
    $st = if ($b.muted) { 'muted' } elseif ($b.isPriority) { 'PRIO' } else { '' }
    $du = 0; for ($k = 0; $k -lt $b.underruns.Count; $k++) { $du += $b.underruns[$k] - $a.underruns[$k] }
    $dc = $b.clippedSamples - $a.clippedSamples
    $sp = if ($b.speechDb -ne $null) { $b.speechDb } else { '-' }
    $line = '  {0,-9}{1,-6}{2,8}{3,8:0}{4,12}{5,14}{6,10}' -f $b.label, $st, $sp, $b.postDb,
        ("{0} +{1}" -f ($b.underruns -join ','), $du), ("{0} +{1}" -f $b.clippedSamples, $dc),
        ($b.automixGain -join '/')
    $color = if (($du -gt 0 -and -not $b.muted) -or $dc -gt 0) { 'Yellow' } else { 'Gray' }
    Write-Host $line -ForegroundColor $color
}

Write-Host ''
if ($s2.alerts.Count) {
    Write-Host 'Checks'
    foreach ($al in $s2.alerts) {
        $c = if ($al.severity -eq 'Critical') { 'Red' } else { 'Yellow' }
        Write-Host ("  {0}: {1}" -f $al.severity, $al.Message) -ForegroundColor $c
    }
} else { Write-Host 'Checks: clear' }

# --- log: this run only --------------------------------------------------------------------
Write-Host ''
if (-not (Test-Path $Log)) {
    Write-Host "No log at $Log (was the mixer started with --log?)"
} else {
    $banner = Select-String -Path $Log -Pattern '^=== AudioMixer started' | Select-Object -Last 1
    $from = if ($banner) { $banner.LineNumber } else { 0 }
    $sinceTs = if ($Since) { ([datetime]$Since).ToString('HH:mm:ss') } else { $null }

    $ev = Select-String -Path $Log -Pattern 'auto-mix:|Lapel -> |mode|stalled|InputRestart|gave up|rec\.|Recording|Output 0:|rf=\[' |
        Where-Object { $_.LineNumber -gt $from }
    if ($sinceTs) { $ev = $ev | Where-Object { $_.Line.Substring(0, 8) -ge $sinceTs } }

    $label = if ($sinceTs) { "since $sinceTs" } else { "since start ($($banner.Line.Trim('= ')))" }
    Write-Host "Log, $label"

    $hand = @($ev | Where-Object { $_.Line -match 'Output A auto-mix' })
    $mins = if ($sinceTs) { ((Get-Date) - [datetime]$Since).TotalMinutes } else { $up.TotalMinutes }
    if ($mins -lt 0) { $mins += 1440 }
    $rate = if ($mins -gt 0) { $hand.Count / $mins } else { 0 }
    Write-Host ("  bus A hand-offs: {0} ({1:0.0}/min)" -f $hand.Count, $rate)

    $stalls = @($ev | Where-Object { $_.Line -match 'stalled ([\d.]+)s' })
    if ($stalls.Count) {
        $max = ($stalls | ForEach-Object { [double]([regex]::Match($_.Line, 'stalled ([\d.]+)s').Groups[1].Value) } |
            Measure-Object -Maximum).Maximum
        Write-Host ("  UI stalls: {0}, longest {1:0.0}s" -f $stalls.Count, $max) -ForegroundColor $(if ($max -ge 5) { 'Yellow' } else { 'Gray' })
    } else { Write-Host '  UI stalls: none' }

    $notable = $ev | Where-Object {
        $_.Line -notmatch 'auto-mix:|Output 0:|rf=\[|stalled' }
    if ($notable) {
        Write-Host '  events:'
        $notable | Select-Object -Last 12 | ForEach-Object { Write-Host "    $($_.Line)" }
    }

    # Latest RF gap count per input (cumulative >= 30 ms runs of exact zero, pre-fader).
    $rf = @{}
    $ev | Where-Object { $_.Line -match 'rf=\[' } | Select-Object -Last 40 | ForEach-Object {
        if ($_.Line -match "Input (\d+) \('([^']*)'\).*gaps=(\d+)") { $rf[[int]$matches[1]] = [int]$matches[3] }
    }
    if ($rf.Count) {
        $parts = $rf.Keys | Sort-Object | ForEach-Object { "{0}={1}" -f $s2.channels[$_].label, $rf[$_] }
        Write-Host ("  RF gaps (cumulative): " + ($parts -join '  '))
    }
    $cpuLine = $ev | Where-Object { $_.Line -match 'Output 0:.*cpu=(\d+)%' } | Select-Object -Last 1
    if ($cpuLine) { $null = $cpuLine.Line -match 'cpu=(\d+)%'; $pcCpu = [int]$matches[1] }
}

# --- CPU -----------------------------------------------------------------------------------
Write-Host ''
$n = [Environment]::ProcessorCount
$top = foreach ($id in $c2.Keys) {
    if ($c1.ContainsKey($id)) {
        [pscustomobject]@{
            Name  = $c2[$id].Name; Id = $id; Start = $c2[$id].Start
            Pct   = ($c2[$id].Cpu - $c1[$id].Cpu) / $Interval / $n * 100
        }
    }
}
$hdr = if ($pcCpu) { "CPU (whole PC $pcCpu% per the mixer)" } else { 'CPU' }
Write-Host $hdr -ForegroundColor $(if ($pcCpu -ge 90) { 'Red' } elseif ($pcCpu -ge 70) { 'Yellow' } else { 'Gray' })
$top | Sort-Object Pct -Descending | Select-Object -First 6 | ForEach-Object {
    Write-Host ("  {0,-12} {1,5:0.0}%" -f $_.Name, $_.Pct)
}
# Leftovers from earlier days are the cheapest CPU to win back - but never close the app
# that is carrying the stream; the operator decides.
$old = Get-Process obs64, Zoom, Teams, ms-teams, chrome -ErrorAction SilentlyContinue |
    Where-Object { $_.StartTime -lt (Get-Date).Date } | Group-Object Name
foreach ($g in $old) {
    Write-Host ("  started before today: {0} x{1} (since {2:yyyy-MM-dd}) - still needed?" -f `
        $g.Name, $g.Count, ($g.Group | Sort-Object StartTime | Select-Object -First 1).StartTime) -ForegroundColor Yellow
}
