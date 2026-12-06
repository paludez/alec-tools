# Active time of the windows that built a tool with phases (planning/planning_readme.md).
# A window is a Claude Code transcript that starts with "Continue planning/PLAN_<tool>.md". Its active time is the sum of the gaps
# between consecutive transcript events; a gap longer than -IdleMinutes is idle (nobody working, nobody answering) and not counted.
# Usage: powershell -File tools/plan_time.ps1 polyline [-IdleMinutes 15]
param(
    [Parameter(Mandatory = $true)][string]$Tool,
    [int]$IdleMinutes = 15
)

$projectDir = Join-Path $env:USERPROFILE ".claude\projects\D--P-R-O-I-E-C-T-E-AI-3DS-MAX"
$marker = "Continue planning/PLAN_$Tool.md"
$idle = [TimeSpan]::FromMinutes($IdleMinutes)

function Get-ActiveTime($file) {
    $times = Select-String -Path $file -Pattern '"timestamp":"([^"]+)"' -AllMatches |
        ForEach-Object { $_.Matches } | ForEach-Object { [DateTime]::Parse($_.Groups[1].Value).ToLocalTime() } | Sort-Object
    $active = [TimeSpan]::Zero
    for ($i = 1; $i -lt $times.Count; $i++) {
        $gap = $times[$i] - $times[$i - 1]
        if ($gap -le $idle) { $active += $gap }
    }
    [PSCustomObject]@{ Start = $times[0]; End = $times[-1]; Active = $active }
}

# a phase window: its first message is the line itself (a window that only talks about the line does not count)
function Test-PhaseWindow($file) {
    $first = Select-String -Path $file -Pattern '"type":"user","message":\{"role":"user","content":"([^"]*)"' | Select-Object -First 1
    $first -and $first.Matches[0].Groups[1].Value.Trim() -eq $marker
}

$windows = Get-ChildItem $projectDir -Filter *.jsonl | Where-Object { Test-PhaseWindow $_.FullName } |
    ForEach-Object { $t = Get-ActiveTime $_.FullName; $t | Add-Member Session $_.BaseName; $t } | Sort-Object Start

$total = [TimeSpan]::Zero
foreach ($w in $windows) {
    $total += $w.Active
    "{0:yyyy-MM-dd HH:mm} - {1:HH:mm}  active {2:%h} h {2:%m} min  ({3})" -f $w.Start, $w.End, $w.Active, $w.Session
}
"Total: {0} h {1} min over {2} window(s), gaps over {3} min not counted" -f [int][Math]::Floor($total.TotalHours), $total.Minutes, @($windows).Count, $IdleMinutes
