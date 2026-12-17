[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Target,
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [int]$EnterDelayMs = 600,
    [int]$MaxSpillChars = 300,
    [switch]$NoSpill,
    [switch]$Wait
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

function Test-TurnStarted {
    param($Obj, [int]$PrevTurn)
    if (-not $Obj) { return $false }
    $turn = if ($null -ne $Obj.turn) { [int]$Obj.turn } else { 0 }
    if ($turn -gt $PrevTurn) { return $true }
    $st = if ($Obj.status -and $Obj.status.state) { [string]$Obj.status.state } elseif ($Obj.status -is [string]) { [string]$Obj.status } else { '' }
    return ($st -eq 'working')
}

$pre = Get-PaneJson -Address $Target
$preTurn = if ($pre -and $null -ne $pre.Obj.turn) { [int]$pre.Obj.turn } else { 0 }
$addr = if ($pre -and $pre.Obj.address) { [string]$pre.Obj.address } else { $Target }
$paneCwd = if ($pre -and $pre.Obj.cwd) { [string]$pre.Obj.cwd } else { '' }
$paneTpl = if ($pre -and $pre.Obj.template) { [string]$pre.Obj.template } else { '' }
$paneApp = if ($pre -and $pre.Obj.status -and $pre.Obj.status.app) { [string]$pre.Obj.status.app } else { '' }
$isCodexPane = ($paneTpl -match '^codex') -or ($paneApp -eq 'codex')

function Resolve-BriefDir {
    param([string]$RepoCwd)
    if (-not [string]::IsNullOrWhiteSpace($RepoCwd) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        try {
            $gitDir = (& git -C $RepoCwd rev-parse --git-dir 2>$null | Out-String).Trim()
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($gitDir)) {
                if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
                    $gitDir = [System.IO.Path]::GetFullPath((Join-Path $RepoCwd $gitDir))
                }
                return (Join-Path $gitDir 'caliper-briefs')
            }
        } catch {}
    }
    return (Join-Path ([System.IO.Path]::GetTempPath()) 'hc-spawn-briefs')
}

# Spill long or multi-line follow-up messages to a brief file to avoid ConPTY paste Enter swallow
$effectiveMsg = $Message
if ((-not $NoSpill) -and ($Message -match '[\r\n]' -or $Message.Length -gt $MaxSpillChars)) {
    $briefDir = Resolve-BriefDir -RepoCwd $paneCwd
    if (-not (Test-Path $briefDir)) {
        New-Item -ItemType Directory -Path $briefDir -Force | Out-Null
    }
    try {
        Get-ChildItem -Path $briefDir -Filter '*.md' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force -ErrorAction SilentlyContinue
    } catch {}
    $safeTarget = ($Target -replace '[^A-Za-z0-9._-]', '_')
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $spilledFile = Join-Path $briefDir ("msg-{0}-{1}-{2}.md" -f $safeTarget, $stamp, $PID)
    [System.IO.File]::WriteAllText($spilledFile, $Message, [System.Text.UTF8Encoding]::new($false))
    $effectiveMsg = "Read and execute the follow-up brief at: $spilledFile"
}

$raw = & hc send $addr $effectiveMsg 2>&1
$rc = $LASTEXITCODE
$text = ($raw | Out-String).Trim()

if ($rc -ne 0) {
    [Console]::Error.WriteLine("hc send failed (exit=$rc): $text")
    exit $rc
}

$jsonLine = Get-LastJsonLine -Text $text
$sendObj = if ($jsonLine) { $jsonLine | ConvertFrom-Json } else { $null }

$started = $false
if ($sendObj -and $sendObj.started -eq $true) {
    $started = $true
} elseif ($sendObj -and (Test-TurnStarted -Obj $sendObj -PrevTurn $preTurn)) {
    $started = $true
}

$stateLine = if ($jsonLine) { $jsonLine } else { $text }
if (-not $started) {
    $delays = if ($isCodexPane) { @([Math]::Max($EnterDelayMs, 600), 1000, 1500) } else { @([Math]::Max($EnterDelayMs, 600)) }
    for ($attempt = 0; $attempt -lt $delays.Count; $attempt++) {
        Start-Sleep -Milliseconds $delays[$attempt]
        $before = Get-PaneJson -Address $addr
        $canNudge = $false
        if ($before) {
            $stateLine = $before.Line
            if (Test-TurnStarted -Obj $before.Obj -PrevTurn $preTurn) {
                $started = $true
                break
            }
            $stBefore = if ($before.Obj.status -and $before.Obj.status.state) { [string]$before.Obj.status.state } elseif ($before.Obj.status -is [string]) { [string]$before.Obj.status } else { '' }
            $canNudge = $isCodexPane -and ($stBefore -eq 'idle')
        }

        if ($canNudge) {
            & hc keys $addr enter | Out-Null
            Start-Sleep -Milliseconds 1200

            $after = Get-PaneJson -Address $addr
            if ($after) {
                $stateLine = $after.Line
                if (Test-TurnStarted -Obj $after.Obj -PrevTurn $preTurn) {
                    $started = $true
                    break
                }
            }
        }
    }

    if (-not $started) {
        Write-Output $stateLine
        $hint = if ($isCodexPane) { "after $($delays.Count) Enter retries" } else { "without auto-Enter on non-codex pane" }
        [Console]::Error.WriteLine(("[STUCK] Pane '$addr' did not start {0} (turn remained {1}). Run 'hc read {2}' to inspect, or 'hc keys {2} enter' to nudge." -f $hint, $preTurn, $addr))
        exit 10
    }
}

if ($Wait) {
    $waitRaw = & hc wait $addr 2>&1
    $waitRc = $LASTEXITCODE
    $waitText = ($waitRaw | Out-String).Trim()
    $waitJson = Get-LastJsonLine -Text $waitText
    Write-Output $(if ($waitJson) { $waitJson } else { $waitText })
    exit $waitRc
}

Write-Output $stateLine
