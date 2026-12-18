[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Cwd,
    [Parameter(Mandatory = $true)][string]$Template,
    [Parameter(Mandatory = $true)][string]$Prompt,
    [int]$EnterDelayMs = 600, # Accepted for compatibility only.
    [int]$MaxSpillChars = 300,
    [switch]$NoSpill,
    [string]$Role = '',
    [string]$Tier = '',
    [string]$Whitelist = '',
    [switch]$Isolate
)
$ErrorActionPreference = 'Stop'
$PSModuleAutoLoadingPreference = 'None'
Import-Module ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Management')), ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Utility')) -ErrorAction Stop
if ($Isolate -and [string]::IsNullOrWhiteSpace($Whitelist)) {
    [Console]::Error.WriteLine('-Isolate requires -Whitelist with relative file paths.')
    exit 2
}
if (!$Role) {
    $Role = switch -Regex ($Template) {
        'search' { 'search'; break }
        'arch'   { 'arch'; break }
        'review' { 'review'; break }
        '^codex-verify$' { 'verify'; break }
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
    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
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
Write-Output $text
try { $info = ConvertFrom-Json -InputObject $text } catch { $info = $null }
if (!$text.TrimStart().StartsWith('{') -or $info -isnot [pscustomobject] -or
    $info.address -isnot [string] -or [string]::IsNullOrWhiteSpace($info.address)) {
    [Console]::Error.WriteLine('Invalid hc launch receipt. Inspect hc ls before retrying.')
    exit 10
}
$first = $info.first_message
$state = if ($info.status -is [string]) { $info.status } else { $info.status.state }
if ($info.state -eq 'finished') { exit 11 }
if ($state -eq 'blocked' -or ($first.sent -is [bool] -and !$first.sent)) {
    [Console]::Error.WriteLine("Blocked or undelivered. Inspect with hc read $($info.address)")
    exit 9
}
if ($info.state -ne 'live' -or $state -eq 'error' -or $null -ne $info.error -or
    $null -ne $info.exit_code -or $first -isnot [pscustomobject] -or
    $first.sent -isnot [bool] -or !$first.sent -or
    ($first.PSObject.Properties['started'] -and ($first.started -isnot [bool] -or !$first.started))) {
    [Console]::Error.WriteLine("Start unconfirmed. Inspect with hc read $($info.address)")
    exit 10
}
exit 0
