[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter(Mandatory = $true)]
    [string]$Cwd,
    [Parameter(Mandatory = $true)]
    [string]$Template,
    [Parameter(Mandatory = $true)]
    [string]$Prompt,
    [int]$EnterDelayMs = 600,
    [int]$MaxSpillChars = 300,
    [switch]$NoSpill
)

$ErrorActionPreference = 'Stop'

function Get-LastJsonLine {
    param([string]$Text)
    return ($Text -split "`r?`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1)
}

function Get-PaneJson {
    param([string]$Address)
    $stateRaw = & hc get $Address 2>&1
    $cand = Get-LastJsonLine -Text ($stateRaw | Out-String)
    if (-not $cand) { return $null }
    return @{ Line = $cand; Obj = ($cand | ConvertFrom-Json) }
}

function Test-PaneStillIdleZero {
    param($Obj)
    if (-not $Obj) { return $false }
    $turn = if ($null -ne $Obj.turn) { [int]$Obj.turn } else { 0 }
    if ($turn -gt 0) { return $false }
    $st = if ($Obj.status -and $Obj.status.state) { [string]$Obj.status.state } else { '' }
    return ($st -eq 'idle')
}

# Spill long or multi-line prompts to a temp file so Windows ConPTY + Codex TUI
# never swallows Enter after a large / multi-line bracketed paste ([Pasted Content]).
$effectivePrompt = $Prompt
if ((-not $NoSpill) -and ($Prompt -match '[\r\n]' -or $Prompt.Length -gt $MaxSpillChars)) {
    $briefDir = Join-Path ([System.IO.Path]::GetTempPath()) 'hc-spawn-briefs'
    if (-not (Test-Path $briefDir)) {
        New-Item -ItemType Directory -Path $briefDir -Force | Out-Null
    }
    try {
        Get-ChildItem -Path $briefDir -Filter '*.md' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force -ErrorAction SilentlyContinue
    } catch {}
    $safeName = ($Name -replace '[^A-Za-z0-9._-]', '_')
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $spilledBrief = Join-Path $briefDir ("brief-{0}-{1}-{2}.md" -f $safeName, $stamp, $PID)
    [System.IO.File]::WriteAllText($spilledBrief, $Prompt, [System.Text.UTF8Encoding]::new($false))
    $effectivePrompt = "Read and strictly follow the full task brief at: $spilledBrief"
}

$raw = & hc run --bg --name $Name --cwd $Cwd $Template $effectivePrompt 2>&1
$rc = $LASTEXITCODE
$text = ($raw | Out-String).Trim()

if ($rc -ne 0) {
    [Console]::Error.WriteLine("hc run failed (exit=$rc): $text")
    exit $rc
}

# Parse JSON line returned by hc run
$jsonLine = Get-LastJsonLine -Text $text
if (-not $jsonLine) {
    Write-Output $text
    exit 0
}

$info = $jsonLine | ConvertFrom-Json
$addr = if ($info.address) { $info.address } else { $Name }

# Surface blocked startup (e.g. new-folder trust dialog) explicitly instead of returning silently
if ($info.first_message -and $info.first_message.sent -eq $false) {
    Write-Output $jsonLine
    [Console]::Error.WriteLine(("[BLOCKED] Pane '$addr' did not receive first_message (reason: {0}). Run 'hc read {1}' to resolve any trust/permission dialog, then send the task." -f $info.first_message.reason, $addr))
    exit 9
}

# Work around Windows Codex TUI swallowing trailing Enter on bracketed paste
$needsNudge = $false
if ($info.first_message -and $info.first_message.sent -eq $true -and $info.first_message.started -eq $false) {
    $needsNudge = $true
} elseif (Test-PaneStillIdleZero -Obj $info) {
    $needsNudge = $true
}

if ($needsNudge) {
    $stateLine = $jsonLine
    $delays = @([Math]::Max($EnterDelayMs, 600), 1000, 1500)
    $started = $false

    for ($attempt = 0; $attempt -lt $delays.Count; $attempt++) {
        Start-Sleep -Milliseconds $delays[$attempt]
        $before = Get-PaneJson -Address $addr
        if ($before) {
            $stateLine = $before.Line
            if (-not (Test-PaneStillIdleZero -Obj $before.Obj)) {
                $started = $true
                break
            }
        }

        & hc keys $addr enter | Out-Null
        Start-Sleep -Milliseconds 1200

        $after = Get-PaneJson -Address $addr
        if ($after) {
            $stateLine = $after.Line
            if (-not (Test-PaneStillIdleZero -Obj $after.Obj)) {
                $started = $true
                break
            }
        }
    }

    Write-Output $stateLine
    if (-not $started) {
        [Console]::Error.WriteLine(("[STUCK] Pane '$addr' remained idle (turn=0) after {0} Enter retries. Run 'hc read {1}' to inspect, or 'hc keys {1} enter' to nudge." -f $delays.Count, $addr))
        exit 10
    }
    exit 0
}

Write-Output $jsonLine
