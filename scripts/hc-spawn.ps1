[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Cwd,
    [Parameter(Mandatory = $true)][string]$Template,
    [Parameter(Mandatory = $true)][string]$Prompt,
    [int]$EnterDelayMs = 600,
    [int]$MaxSpillChars = 300,
    [switch]$NoSpill,
    [string]$Role = '',
    [string]$Tier = '',
    [string]$Whitelist = '',
    [switch]$Isolate
)
$ErrorActionPreference = 'Stop'
if ($Isolate -and [string]::IsNullOrWhiteSpace($Whitelist)) {
    [Console]::Error.WriteLine('-Isolate requires -Whitelist with relative file paths.')
    exit 2
}
if (!$Role) {
    $Role = switch -Regex ($Template) {
        'search' { 'search'; break }
        'arch'   { 'arch'; break }
        'review' { 'review'; break }
        'impl'   { 'impl'; break }
        default  { 'worker' }
    }
}
if (!$Tier) {
    $Tier = if ($Template -match 'search|grok') { 'low' }
            elseif ($Template -match '(^|[-_])(high|arch)($|[-_])') { 'high' }
            else { 'medium' }
}
$labels = @('--label', "caliper.role=$Role", '--label', "caliper.tier=$Tier")
if (!$NoSpill -and ($Prompt -match '[\r\n]' -or $Prompt.Length -gt $MaxSpillChars)) {
    $briefDir = Join-Path ([IO.Path]::GetTempPath()) 'hc-spawn-briefs'
    if (Get-Command git -ErrorAction SilentlyContinue) {
        try {
            $gitDir = (& git -C $Cwd rev-parse --absolute-git-dir 2>$null | Out-String).Trim()
            if ($LASTEXITCODE -eq 0 -and $gitDir) { $briefDir = Join-Path $gitDir 'caliper-briefs' }
        } catch { } # Non-Git directory: keep the temporary location.
    }
    [IO.Directory]::CreateDirectory($briefDir) | Out-Null
    Get-ChildItem -LiteralPath $briefDir -Filter 'brief-*.md' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force -ErrorAction SilentlyContinue
    $safeName = $Name -replace '[^A-Za-z0-9._-]', '_'
    $brief = Join-Path $briefDir ("brief-{0}-{1}-{2}.md" -f $safeName, (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
    [IO.File]::WriteAllText($brief, $Prompt, [Text.UTF8Encoding]::new($false))
    $Prompt = "Read the full task brief at: $brief"
    $labels += @('--label', "caliper.brief=$brief")
}
if ($Isolate) {
    $scope = & python (Join-Path $PSScriptRoot 'hc-scope.py') prepare --cwd $Cwd "--whitelist=$Whitelist"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    if ($scope -isnot [string] -or !(Test-Path -LiteralPath $scope -PathType Container)) { exit 2 }
    $Cwd = $scope
    [Console]::Error.WriteLine("CALIPER_SCOPE=$Cwd")
}
if ($Whitelist) {
    $labels += @('--label', "caliper.whitelist=$Whitelist")
    $Prompt = "File scope: $Whitelist. Task: $Prompt"
}

# Keep the native receipt. A launch is not a completed task.
$raw = & hc run --bg --json --name $Name --cwd $Cwd @labels $Template $Prompt
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$text = $raw -join "`n"
try { $info = ConvertFrom-Json -InputObject $text } catch { $info = $null }
if ($info -isnot [pscustomobject] -or $info.address -isnot [string] -or [string]::IsNullOrWhiteSpace($info.address)) {
    Write-Output $text
    [Console]::Error.WriteLine('Invalid hc launch receipt. Inspect hc ls before retrying.')
    exit 10
}
$first = $info.first_message
$state = if ($info.status -is [string]) { $info.status } else { $info.status.state }
if ($info.state -eq 'finished') { Write-Output $text; exit 11 }
if ($state -eq 'blocked' -or ($first.sent -is [bool] -and !$first.sent)) {
    Write-Output $text
    [Console]::Error.WriteLine("Blocked or undelivered. Inspect with hc read $($info.address)")
    exit 9
}
if ($info.state -ne 'live' -or $state -eq 'error' -or $null -ne $info.error -or
    $null -ne $info.exit_code -or $first.sent -isnot [bool] -or !$first.sent) {
    Write-Output $text
    [Console]::Error.WriteLine("Start unconfirmed. Do not resend blindly. Inspect with hc read $($info.address)")
    exit 10
}
$started = $true
if ($first.PSObject.Properties['started']) {
    if ($first.started -isnot [bool]) {
        Write-Output $text
        [Console]::Error.WriteLine("Start unconfirmed. Do not resend blindly. Inspect with hc read $($info.address)")
        exit 10
    }
    $started = $first.started
}
if (!$started) {
    # Windows ConPTY + Codex TUI can swallow trailing Enter on template bracketed paste.
    # Only nudge Enter for codex-* templates while explicitly confirmed idle (never on blocked/other CLIs).
    if ($Template -match '^codex' -and ([string]::IsNullOrWhiteSpace($state) -or $state -eq 'idle')) {
        $addr = $info.address
        $baseTurn = if ($null -ne $first.turn) { [int]$first.turn } elseif ($null -ne $info.turn) { [int]$info.turn } else { 0 }
        $delays = @([Math]::Max($EnterDelayMs, 0), 1000, 1500)
        $latest = $text
        foreach ($d in $delays) {
            if ($d -gt 0) { Start-Sleep -Milliseconds $d }
            $gRaw = & hc get $addr --json 2>$null
            if ($LASTEXITCODE -ne 0) { continue }
            $gText = ($gRaw -join "`n").Trim()
            try { $gObj = ConvertFrom-Json -InputObject $gText } catch { continue }
            $latest = $gText
            if ($gObj.state -eq 'finished') { Write-Output $latest; exit 11 }
            $gSt = if ($gObj.status -is [string]) { $gObj.status } else { $gObj.status.state }
            if ($gSt -eq 'blocked') { Write-Output $latest; exit 9 }
            if ($gSt -eq 'error') { Write-Output $latest; exit 10 }
            $gTurn = if ($null -ne $gObj.turn) { [int]$gObj.turn } else { 0 }
            if ($gSt -eq 'working' -or $gTurn -gt $baseTurn -or $gSt -eq 'done') {
                Write-Output $latest
                exit 0
            }
            if ($gSt -eq 'idle') {
                & hc keys $addr enter 2>$null | Out-Null
                if ($EnterDelayMs -gt 0) { Start-Sleep -Milliseconds 1200 }
                $aRaw = & hc get $addr --json 2>$null
                if ($LASTEXITCODE -eq 0) {
                    $aText = ($aRaw -join "`n").Trim()
                    try { $aObj = ConvertFrom-Json -InputObject $aText } catch { continue }
                    $latest = $aText
                    if ($aObj.state -eq 'finished') { Write-Output $latest; exit 11 }
                    $aSt = if ($aObj.status -is [string]) { $aObj.status } else { $aObj.status.state }
                    if ($aSt -eq 'blocked') { Write-Output $latest; exit 9 }
                    if ($aSt -eq 'error') { Write-Output $latest; exit 10 }
                    $aTurn = if ($null -ne $aObj.turn) { [int]$aObj.turn } else { 0 }
                    if ($aSt -eq 'working' -or $aTurn -gt $baseTurn -or $aSt -eq 'done') {
                        Write-Output $latest
                        exit 0
                    }
                }
            }
        }
        Write-Output $latest
        [Console]::Error.WriteLine("Start unconfirmed after Enter retries. Inspect with hc read $addr")
        exit 10
    }
    Write-Output $text
    [Console]::Error.WriteLine("Start unconfirmed. Do not resend blindly. Inspect with hc read $($info.address)")
    exit 10
}
Write-Output $text
exit 0
