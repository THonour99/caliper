[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Target,
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [int]$EnterDelayMs = 600, # Accepted for compatibility only.
    [int]$MaxSpillChars = 300,
    [switch]$NoSpill,
    [switch]$Wait,
    [switch]$Guide
)

$ErrorActionPreference = 'Stop'
$PSModuleAutoLoadingPreference = 'None'
Import-Module ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Management')), ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Utility')) -ErrorAction Stop

function Stop-Dispatch {
    param([string]$Reason, [int]$Code = 10)
    [Console]::Error.WriteLine("[hc-send] $Reason")
    exit $Code
}

function Read-Response {
    param([string]$Text)
    try { $obj = ConvertFrom-Json -InputObject $Text } catch { Stop-Dispatch 'Invalid hc JSON' }
    if ($obj -isnot [pscustomobject] -or !$Text.TrimStart().StartsWith('{')) {
        Stop-Dispatch 'Missing hc response object'
    }
    return $obj
}

function Get-Status {
    param($Obj)
    $st = if ($Obj.status -is [string]) { $Obj.status } else { $Obj.status.state }
    if ($Obj.state -ceq 'finished' -or $Obj.reason -ceq 'exit') { Stop-Dispatch 'Pane finished' 11 }
    if ($st -ceq 'blocked') { Stop-Dispatch 'Pane blocked' 9 }
    if ($null -ne $Obj.error -or $st -ceq 'error' -or $null -ne $Obj.exit_code) {
        Stop-Dispatch 'Failed hc response'
    }
    return $st
}

if ($Guide -and $Wait) { Stop-Dispatch '-Guide and -Wait are mutually exclusive.' 2 }
$spill = !$NoSpill -and ($Message -match '[\r\n]' -or $Message.Length -gt $MaxSpillChars)
$addr = $Target
$sendArgs = @('send', '--json')
if (!$Guide -or $spill) {
    $raw = & hc get $Target --json
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $pre = Read-Response ($raw -join "`n")
    $preStatus = Get-Status $pre
    $addr = $pre.address
    if ($pre.state -cne 'live' -or $addr -isnot [string] -or [string]::IsNullOrWhiteSpace($addr)) {
        Stop-Dispatch 'Missing live pane address'
    }
    if (!$Guide -and $preStatus -ceq 'working') {
        Stop-Dispatch '[BUSY] Pane working, message not sent. Use -Guide to steer it.'
    }
    if (!$Guide -and $preStatus -cnotin @('idle', 'done')) { Stop-Dispatch 'Pane not ready, message not sent' }
}
# hc 0.1.23 rejects --if idle on done and has no --if done. Use one dispatcher per pane.
if ($Guide) { $sendArgs += @('--if', 'working') }
elseif ($preStatus -ceq 'idle') { $sendArgs += @('--if', 'idle') }
if ($Wait) { $sendArgs += '--wait' }

if ($spill) {
    if ($addr.Contains('/') -or $Target.Contains('/')) {
        Stop-Dispatch 'Remote pane cannot use a local brief. Use -NoSpill to send the message inline.'
    }
    $briefDir = Join-Path ([System.IO.Path]::GetTempPath()) 'hc-spawn-briefs'
    if ($pre.cwd -and (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        try {
            $gitDir = & git -C $pre.cwd rev-parse --absolute-git-dir 2>$null
            if ($LASTEXITCODE -eq 0 -and $gitDir) { $briefDir = Join-Path $gitDir 'caliper-briefs' }
        } catch {}
    }
    New-Item -ItemType Directory -Path $briefDir -Force | Out-Null
    Get-ChildItem -LiteralPath $briefDir -Filter '*.md' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    $safeTarget = $Target -replace '[^A-Za-z0-9._-]', '_'
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $spilledFile = Join-Path $briefDir ("msg-{0}-{1}-{2}.md" -f $safeTarget, $stamp, $PID)
    [System.IO.File]::WriteAllText($spilledFile, $Message, [System.Text.UTF8Encoding]::new($false))
    $Message = "Read and execute the follow-up brief at: $spilledFile"
}

$raw = & hc @sendArgs $addr $Message
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$text = $raw -join "`n"
$sent = Read-Response $text
$null = Get-Status $sent
if (($sent.PSObject.Properties['sent'] -and ($sent.sent -isnot [bool] -or !$sent.sent)) -or
    $sent.started -isnot [bool] -or $sent.reason) {
    Stop-Dispatch 'Invalid delivery response'
}
if ($Wait) {
    $w = $sent.wait
    if ($w -isnot [pscustomobject]) { Stop-Dispatch 'Missing wait response' }
    $w | ConvertTo-Json -Compress -Depth 100
    $final = Get-Status $w
    if (!$sent.started -or $w.reason -ceq 'not_started') {
        Stop-Dispatch "Start unconfirmed. Inspect with hc read $addr"
    }
    if ($w.reason -cne 'status' -or $w.ended -isnot [bool] -or !$w.ended -or
        $final -cnotin @('done', 'idle')) { exit 10 }
} else {
    Write-Output $text
    if (!$Guide -and !$sent.started) {
        Stop-Dispatch "Start unconfirmed. Inspect with hc read $addr"
    }
}
exit 0
