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
    [switch]$NoSpill,
    [string]$Role = '',
    [string]$Tier = '',
    [string]$Whitelist = ''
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

# Spill long or multi-line prompts to a brief file so Windows ConPTY + Codex TUI
# never swallows Enter after a large / multi-line bracketed paste ([Pasted Content]).
# Prefer <git-dir>/caliper-briefs so workspace-scoped read-only sandboxes can read it cleanly.
$spilledBrief = ''
$effectivePrompt = $Prompt
if ((-not $NoSpill) -and ($Prompt -match '[\r\n]' -or $Prompt.Length -gt $MaxSpillChars)) {
    $briefDir = Resolve-BriefDir -RepoCwd $Cwd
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

function Resolve-CaliperRole {
    param([string]$ExplicitRole, [string]$Tpl)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitRole)) { return $ExplicitRole.Trim() }
    if ($Tpl -match 'search') { return 'search' }
    if ($Tpl -match 'arch') { return 'arch' }
    if ($Tpl -match 'review') { return 'review' }
    if ($Tpl -match 'impl') { return 'impl' }
    return 'worker'
}

function Resolve-CaliperTier {
    param([string]$ExplicitTier, [string]$Tpl)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitTier)) { return $ExplicitTier.Trim() }
    if ($Tpl -match 'search|grok') { return 'low' }
    if ($Tpl -match '(^|[-_])(high|arch)($|[-_])') { return 'high' }
    return 'medium'
}

function Set-CaliperLabels {
    param([string]$Address, [string]$RoleVal, [string]$TierVal, [string]$WhitelistVal, [string]$BriefVal)
    if ([string]::IsNullOrWhiteSpace($Address)) { return }
    $labelArgs = @('label', $Address, "caliper.role=$RoleVal", "caliper.tier=$TierVal")
    if (-not [string]::IsNullOrWhiteSpace($WhitelistVal)) {
        $labelArgs += ("caliper.whitelist=$WhitelistVal")
    }
    if (-not [string]::IsNullOrWhiteSpace($BriefVal)) {
        $labelArgs += ("caliper.brief=$BriefVal")
    }
    try { & hc @labelArgs 2>$null | Out-Null } catch {}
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

$resolvedRole = Resolve-CaliperRole -ExplicitRole $Role -Tpl $Template
$resolvedTier = Resolve-CaliperTier -ExplicitTier $Tier -Tpl $Template
Set-CaliperLabels -Address $addr -RoleVal $resolvedRole -TierVal $resolvedTier -WhitelistVal $Whitelist -BriefVal $spilledBrief

# Surface blocked startup (e.g. new-folder trust dialog) explicitly instead of returning silently
if ($info.first_message -and $info.first_message.sent -eq $false) {
    Write-Output $jsonLine
    [Console]::Error.WriteLine(("[BLOCKED] Pane '$addr' did not receive first_message (reason: {0}). Run 'hc read {1}' to resolve any trust/permission dialog, then send the task." -f $info.first_message.reason, $addr))
    exit 9
}

# Verify startup for all templates; restrict automatic Enter nudges to codex-* templates
# while idle so we never dismiss trust/permission dialogs on other CLIs.
$isCodexTemplate = ($Template -match '^codex')
$needsCheck = $false
if ($info.first_message -and $info.first_message.sent -eq $true -and $info.first_message.started -eq $false) {
    $needsCheck = $true
} elseif (Test-PaneStillIdleZero -Obj $info) {
    $needsCheck = $true
}

if ($needsCheck) {
    $stateLine = $jsonLine
    $delays = if ($isCodexTemplate) { @([Math]::Max($EnterDelayMs, 600), 1000, 1500) } else { @([Math]::Max($EnterDelayMs, 600)) }
    $started = $false

    for ($attempt = 0; $attempt -lt $delays.Count; $attempt++) {
        Start-Sleep -Milliseconds $delays[$attempt]
        $before = Get-PaneJson -Address $addr
        $canNudge = $false
        if ($before) {
            $stateLine = $before.Line
            if (-not (Test-PaneStillIdleZero -Obj $before.Obj)) {
                $started = $true
                break
            }
            $stBefore = if ($before.Obj.status -and $before.Obj.status.state) { [string]$before.Obj.status.state } else { '' }
            $canNudge = $isCodexTemplate -and ($stBefore -eq 'idle')
        }

        if ($canNudge) {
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
    }

    Write-Output $stateLine
    if (-not $started) {
        $hint = if ($isCodexTemplate) { "after $($delays.Count) Enter retries" } else { "without auto-Enter on non-codex template '$Template'" }
        [Console]::Error.WriteLine(("[STUCK] Pane '$addr' remained idle (turn=0) {0}. Run 'hc read {1}' to inspect, or 'hc keys {1} enter' to nudge." -f $hint, $addr))
        exit 10
    }
    exit 0
}

Write-Output $jsonLine
