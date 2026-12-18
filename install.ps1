[CmdletBinding()]
param(
    [ValidateSet('auto', 'grok', 'claude', 'gemini-gpt', 'gpt-only')]
    [string]$Profile = $(if ($env:CALIPER_PROFILE) { $env:CALIPER_PROFILE } elseif ($env:HERDR_KIT_PROFILE) { $env:HERDR_KIT_PROFILE } else { 'auto' }),
    [string]$CodexMainModel = $(if ($env:CALIPER_MAIN_MODEL) { $env:CALIPER_MAIN_MODEL } elseif ($env:HERDR_KIT_MAIN_MODEL) { $env:HERDR_KIT_MAIN_MODEL } else { 'gpt-6.3-astra' }),
    [string]$CodexSearchModel = $(if ($env:CALIPER_SEARCH_MODEL) { $env:CALIPER_SEARCH_MODEL } elseif ($env:HERDR_KIT_SEARCH_MODEL) { $env:HERDR_KIT_SEARCH_MODEL } else { 'gpt-6.3-astra' }),
    [string]$Ref = $(if ($env:CALIPER_REF) { $env:CALIPER_REF } elseif ($env:HERDR_KIT_REF) { $env:HERDR_KIT_REF } else { 'main' }),
    [switch]$DisableFast,
    [switch]$FixPath,
    [switch]$SetupAgyTitle,
    [switch]$SetupAgyAllowHc,
    [switch]$SetupCodexAllowHc,
    [switch]$SetupCodexAgents,
    [switch]$InstallHydrogenReview,
    [switch]$InstallHerdrUI,
    [switch]$NoHerdrUI,
    [switch]$Reconfigure,
    [switch]$Uninstall,
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
$PSModuleAutoLoadingPreference = 'None'
$inboxModules = @()
foreach ($modName in @('Microsoft.PowerShell.Management', 'Microsoft.PowerShell.Utility', 'Microsoft.PowerShell.Security', 'Microsoft.PowerShell.Archive')) {
    $modPath = [IO.Path]::Combine($PSHOME, 'Modules', $modName)
    if ([IO.Directory]::Exists($modPath)) { $inboxModules += $modPath }
}
Import-Module $inboxModules -ErrorAction Stop

$repoSlug = 'kovarit/caliper'
$tempDir = $null
$skillDst = Join-Path $env:USERPROFILE '.agents\skills\caliper'
$legacySkillDst = Join-Path $env:USERPROFILE '.agents\skills\hc-multi-model-dev'
$tplDst   = Join-Path $env:APPDATA 'herdr-core\templates'
$herdrAppHome = if ($env:HERDR_APP_HOME) { $env:HERDR_APP_HOME } else { Join-Path $env:USERPROFILE '.config\herdr-app' }
$configFile = Join-Path $skillDst '.kit-config'
$herdrAppHome = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($herdrAppHome)
$uiReceipt = Join-Path $herdrAppHome '.caliper-ui.sha256'
$uiHeader = '# Caliper UI SHA256 v1'
$previousUI = (Test-Path -LiteralPath $configFile -PathType Leaf) -and
    (Select-String -LiteralPath $configFile -Pattern '^INSTALL_HERDR_UI=1\s*$' -Quiet)

# Only these relative names can be written or removed. The first UI installer
# (0252c47) saved the choice but no hashes. Recognize its unmodified files too.
$legacyUI = [ordered]@{
    'layouts/caliper.json' = '856da9986d8a7666143048140bb5734609e0b243518752d773e6b33818ba8d06'
    'mods/caliper-deck/main.js' = 'e4cd3abc1817db2a2153ca73a4eeb50903d4cb5ead932c688fca50e72667a287'
    'mods/caliper-deck/mod.json' = '7ebf72e278646408b5ce529ba660dfdc359e437fcab09142f4e2bc8e2b15ccdb'
    'mods/caliper-deck/summary.js' = $null
    'mods/caliper-deck/report.js' = $null
    'mods/caliper-status/summary.js' = $null
    'mods/caliper-status/report.js' = $null
    'mods/caliper-status/main.js' = 'ac1424261b8dd7aeecaf647f83216f43b2e10c508b2ceb8cb89687b8b8d0a032'
    'mods/caliper-status/mod.json' = '58d21b1522f57e9ad0b40d6b368ef6d4e86929371272b97cec3be9f681e523bb'
    'mods/caliper-links/paths.js' = $null
    'mods/caliper-links/main.js' = '343d4b7d0c15ce74dc96a6bee26442359427e5f3fe2ceea521c158d2fb90edd5'
    'mods/caliper-links/mod.json' = 'b7cc1003091939ae120c5c367f34189222d24260b58b474c9ec6e9437963d17e'
    'mods/caliper-links/link.js' = '9b1b29baa6d53657a71c658056aa91b30d36b10ade42550caa2b86747c3bee19'
}

function Test-CaliperLink($Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    return $item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
}

function Sync-CaliperUI([bool]$Enabled) {
    $hasReceipt = Test-Path -LiteralPath $uiReceipt -PathType Leaf
    if (-not ($Enabled -or $previousUI -or $hasReceipt)) { return }
    if (-not $Uninstall) { Assert-InstallPath $herdrAppHome -Directory }
    foreach ($path in @($uiReceipt, $herdrAppHome, (Join-Path $herdrAppHome 'mods'), (Join-Path $herdrAppHome 'layouts'))) {
        if (Test-CaliperLink $path) {
            Write-Warning "Skipping linked Herdr UI path: $path"
            return
        }
    }
    if ($Enabled) {
        $source = Join-Path $kitRoot 'herdr-ui'
        if (-not (Test-Path -LiteralPath (Join-Path $source 'layouts/caliper.json') -PathType Leaf)) {
            Write-Warning 'Herdr UI package missing. Keeping existing files.'
            return
        }
    }
    # Each app home owns its receipt. Never infer legacy ownership in another
    # home after the installer has switched to per-home receipts.
    $previous = @()
    if ($hasReceipt) { $previous = [IO.File]::ReadAllLines($uiReceipt) }
    if (($hasReceipt -and $previous[0] -cne $uiHeader) -or [IO.Directory]::Exists($uiReceipt)) {
        Write-Warning "Preserved unmanaged receipt path: $uiReceipt"
        return
    }
    # A saved preference never proves ownership at the current app home.
    if (-not ($Enabled -or $hasReceipt)) { return }
    $legacy = $Enabled -and $previousUI -and -not $hasReceipt -and
        ($InstallHerdrUI -or $env:CALIPER_HERDR_UI -in @('1', 'true'))
    if ($previousUI -and -not $hasReceipt -and -not $legacy -and
        (Test-Path -LiteralPath (Join-Path $herdrAppHome 'layouts/caliper.json'))) {
        Write-Warning 'No UI receipt here. Use -InstallHerdrUI in the original app home to migrate unmodified files.'
        return
    }
    $receipt = New-Object System.Collections.Generic.List[string]
    $receipt.Add($uiHeader)
    foreach ($rel in $legacyUI.Keys) {
        $dst = Join-Path $herdrAppHome $rel
        $parent = [IO.Path]::GetDirectoryName($dst)
        if ((Test-CaliperLink $parent) -or (Test-CaliperLink $dst) -or [IO.Directory]::Exists($dst)) {
            Write-Warning "Preserved non-regular UI path: $dst"
            continue
        }
        $src = if ($Enabled) { Join-Path $source $rel }
        $install = $Enabled -and [IO.File]::Exists($src)
        $hash = $null
        if ([IO.File]::Exists($dst)) {
            $hash = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash.ToLowerInvariant()
            $owned = $previous -ccontains "$hash  $rel"
            if ($legacy) {
                $sha = [Security.Cryptography.SHA256]::Create()
                try {
                    $text = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($dst)).Replace("`r`n", "`n")
                    $digest = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))
                    $owned = [BitConverter]::ToString($digest).Replace('-', '') -eq $legacyUI[$rel]
                } finally { $sha.Dispose() }
            }
            if (-not $owned) {
                Write-Warning "Preserved modified or unmanaged UI file: $dst"
                continue
            }
            if (-not $install) {
                if ($Uninstall) { [IO.File]::Delete($dst) } else { Save-InstallItem $dst -Remove }
                Write-Host "  [REMOVED] Herdr UI -> $dst"
                continue
            }
        }
        if ($install) {
            $newHash = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($newHash -ne $hash) {
                New-InstallDirectory $parent
                Save-InstallItem $dst
                $tmp = Join-Path $parent ([IO.Path]::GetRandomFileName())
                try {
                    [IO.File]::Copy($src, $tmp)
                    if ($hash) { [IO.File]::Replace($tmp, $dst, [NullString]::Value) }
                    else { [IO.File]::Move($tmp, $dst) }
                } finally { [IO.File]::Delete($tmp) }
            }
            $receipt.Add("$newHash  $rel")
        }
    }
    if ($Enabled) {
        Save-InstallItem $uiReceipt
        $tmp = Join-Path $herdrAppHome ([IO.Path]::GetRandomFileName())
        try {
            [IO.File]::WriteAllText($tmp, (($receipt -join "`n") + "`n"), [Text.UTF8Encoding]::new($false))
            if ($hasReceipt) { [IO.File]::Replace($tmp, $uiReceipt, [NullString]::Value) }
            else { [IO.File]::Move($tmp, $uiReceipt) }
        } finally { [IO.File]::Delete($tmp) }
        Write-Host "  [UI] Synced read-only Herdr UI -> $herdrAppHome"
        Write-Host '       Switch layout anytime: herdr-app do layout.switch --name caliper'
    } elseif ($hasReceipt) {
        if ($Uninstall) { [IO.File]::Delete($uiReceipt) } else { Save-InstallItem $uiReceipt -Remove }
    }
}
$managedTemplates = @(
    'codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-review-high.md',
    'codex-arch.md', 'codex-search.md', 'grok-review.md', 'claude-review.md',
    'agy-hydrogen-review.md', 'codex-verify.md'
)
$tplReceipt = Join-Path $tplDst '.caliper-templates.sha256'
$tplHeader = '# Caliper templates SHA256 v1'
$previousTemplates = @()
if (Test-Path -LiteralPath $tplReceipt) {
    if ([IO.File]::Exists($tplReceipt) -and -not (Test-CaliperLink $tplReceipt)) {
        $previousTemplates = [IO.File]::ReadAllLines($tplReceipt)
    }
    if ($previousTemplates[0] -cne $tplHeader) { throw "Preserved unmanaged template receipt: $tplReceipt" }
}
$savedCfg = @{}
if ([IO.File]::Exists($configFile)) {
    foreach ($line in [IO.File]::ReadAllLines($configFile)) {
        if ($line -match '^\s*([A-Z0-9_]+)=(.*)$') { $savedCfg[$matches[1]] = $matches[2].Trim() }
    }
}
$oldProfile = $savedCfg['PROFILE']
$oldInstall = [IO.File]::Exists((Join-Path $skillDst '.kit-version')) -and
    $oldProfile -in @('grok', 'claude', 'gemini-gpt', 'gpt-only')

function Test-OwnedTemplate($File) {
    $path = Join-Path $tplDst $File
    if (-not [IO.File]::Exists($path) -or (Test-CaliperLink $path)) { return $false }
    if ($previousTemplates.Count) {
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        return $previousTemplates -ccontains "$hash  $File"
    }
    # Migrate only stock templates for the saved profile, reversing its model/tier substitutions.
    if (-not ($oldInstall -and $kitRoot) -or $File -eq 'codex-verify.md') { return $false }
    if ($File -in @('grok-review.md', 'claude-review.md') -and $File -ne "$oldProfile-review.md") { return $false }
    if ($File -eq 'codex-review-high.md' -and $oldProfile -notin @('gpt-only', 'gemini-gpt')) { return $false }
    if ($File -eq 'agy-hydrogen-review.md' -and $oldProfile -eq 'gpt-only') { return $false }
    $manifest = Join-Path $kitRoot 'roles/legacy.sha256'
    if (-not [IO.File]::Exists($manifest)) { return $false }
    $text = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($path)).Replace("`r`n", "`n")
    if ($File.StartsWith('codex-')) {
        $model = if ($File -eq 'codex-search.md') { $savedCfg['CODEX_SEARCH_MODEL'] } else { $savedCfg['CODEX_MAIN_MODEL'] }
        $lines = $text.Split("`n")
        if (-not $model -or $savedCfg['ENABLE_FAST'] -notin @('0','1') -or $lines.Length -lt 4 -or
            -not $lines[2].Contains("($model,") -or -not $lines[3].Contains(" -m $model ")) { return $false }
        $lines[2] = $lines[2].Replace("($model,", '(gpt-6.3-astra,')
        $lines[3] = $lines[3].Replace(" -m $model ", ' -m gpt-6.3-astra ')
        if ($savedCfg['ENABLE_FAST'] -eq '0') {
            if (-not $lines[2].Contains(', Standard,')) { return $false }
            $lines[2] = $lines[2].Replace(', Standard,', ', Fast,')
            $lines[3] += ' -c service_tier=priority'
        }
        $text = $lines -join "`n"
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $digest = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))
        $hash = [BitConverter]::ToString($digest).Replace('-', '').ToLowerInvariant()
        return [IO.File]::ReadAllLines($manifest) -ccontains "$hash  $File"
    } finally { $sha.Dispose() }
}

$scriptPath = $MyInvocation.MyCommand.Path
$kitRoot = if ($scriptPath) { Split-Path -Parent $scriptPath }
if ($Uninstall) {
    Write-Host "==========================================================" -ForegroundColor Yellow
    Write-Host "  Caliper - Uninstall (Windows)" -ForegroundColor Yellow
    Write-Host "==========================================================`n" -ForegroundColor Yellow
    Sync-CaliperUI $false
    if (Test-Path $skillDst) {
        Remove-Item -Recurse -Force $skillDst
        Write-Host "  [REMOVED] Skill -> $skillDst" -ForegroundColor Green
    } else {
        Write-Host "  [SKIP]    Skill not installed ($skillDst)" -ForegroundColor DarkGray
    }
    if (Test-Path $legacySkillDst) {
        Remove-Item -Recurse -Force $legacySkillDst
        Write-Host "  [REMOVED] Legacy skill -> $legacySkillDst" -ForegroundColor Green
    }
    $removed = @()
    foreach ($file in $managedTemplates) {
        if (Test-OwnedTemplate $file) {
            Remove-Item -Force -LiteralPath (Join-Path $tplDst $file)
            $removed += $file
        }
    }
    if ($previousTemplates.Count) { [IO.File]::Delete($tplReceipt) }
    if ($removed.Count -gt 0) {
        Write-Host ("  [REMOVED] Templates -> {0}" -f ($removed -join ', ')) -ForegroundColor Green
    } else {
        Write-Host "  [SKIP]    No Caliper-managed templates found in $tplDst" -ForegroundColor DarkGray
    }
    foreach ($ruleName in @('caliper.rules', 'herdr-multi-model-kit.rules')) {
        $codexRuleFile = Join-Path $env:USERPROFILE (".codex\rules\$ruleName")
        if (Test-Path $codexRuleFile) {
            Remove-Item -Force $codexRuleFile
            Write-Host "  [REMOVED] Codex rule -> $codexRuleFile" -ForegroundColor Green
        }
    }
    $codexAgentsFile = Join-Path $env:USERPROFILE '.codex\AGENTS.md'
    if (Test-Path $codexAgentsFile) {
        $lines = @(Get-Content -Path $codexAgentsFile -Encoding UTF8)
        $inBlock = $false
        $foundBlock = $false
        $malformed = $false
        $kept = New-Object System.Collections.Generic.List[string]
        foreach ($ln in $lines) {
            if ($ln -match '^\s*<!-- caliper:start -->\s*$') {
                if ($inBlock) { $malformed = $true; break }
                $inBlock = $true
                $foundBlock = $true
                continue
            }
            if ($ln -match '^\s*<!-- caliper:end -->\s*$') {
                if (-not $inBlock) { $malformed = $true; break }
                $inBlock = $false
                continue
            }
            if (-not $inBlock) { $kept.Add($ln) }
        }
        if ($inBlock) { $malformed = $true }
        if ($malformed) {
            Write-Host "  [WARN] Unpaired caliper markers in $codexAgentsFile; left untouched to preserve user content." -ForegroundColor DarkYellow
        } elseif ($foundBlock) {
            while ($kept.Count -gt 0 -and [string]::IsNullOrWhiteSpace($kept[$kept.Count - 1])) {
                $kept.RemoveAt($kept.Count - 1)
            }
            if ($kept.Count -eq 0) {
                Remove-Item -Force $codexAgentsFile
                Write-Host "  [REMOVED] Codex trigger file -> $codexAgentsFile" -ForegroundColor Green
            } else {
                [System.IO.File]::WriteAllText($codexAgentsFile, (($kept -join "`n") + "`n"), [System.Text.UTF8Encoding]::new($false))
                Write-Host "  [REMOVED] Caliper block from -> $codexAgentsFile (user content preserved)" -ForegroundColor Green
            }
        }
    }
    Write-Host "`nUninstall complete (your personal config.toml, PATH, and custom templates were untouched)." -ForegroundColor Green
    return
}

# Keep the originals beside the destinations. Renames preserve security
# descriptors, metadata and legacy trees even if the temp drive is full.
$undo = New-Object System.Collections.Stack
$committed = $false
$pendingPath = $null

function Assert-InstallPath([string]$Path, [switch]$Directory) {
    $part = $Path
    while ($part) {
        if (Test-CaliperLink $part) { throw "Refusing linked path: $part" }
        $part = [IO.Path]::GetDirectoryName($part)
    }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($item -and ($item.PSIsContainer -ne $Directory.IsPresent -or $item.LinkType)) {
        throw "Refusing unexpected type or hard link: $Path"
    }
}

# PS 5.1 recursive deletion must never descend through a junction.
function Assert-InstallTree([string]$Path) {
    foreach ($child in (Get-ChildItem -LiteralPath $Path -Force)) {
        if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked path: $($child.FullName)" }
        if ($child.PSIsContainer) { Assert-InstallTree $child.FullName }
    }
}

function New-InstallDirectory([string]$Path) {
    Assert-InstallPath $Path -Directory
    if ([IO.Directory]::Exists($Path)) { return }
    New-InstallDirectory ([IO.Path]::GetDirectoryName($Path))
    [IO.Directory]::CreateDirectory($Path) | Out-Null
    $undo.Push(@{ Path = $Path; Kind = 'Directory' })
}

function Save-InstallItem([string]$Path, [switch]$Tree, [switch]$Remove) {
    Assert-InstallPath $Path -Directory:$Tree
    if (-not $Tree -and [IO.File]::Exists($Path) -and
        ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReadOnly)) {
        throw "Refusing read-only file: $Path"
    }
    $entry = @{ Path = $Path; Kind = 'File' }
    if ($Tree) {
        $entry.Kind = 'Tree'
        if ([IO.Directory]::Exists($Path)) { Assert-InstallTree $Path }
    }
    if ([IO.File]::Exists($Path) -or [IO.Directory]::Exists($Path)) {
        $entry.Backup = Join-Path ([IO.Path]::GetDirectoryName($Path)) ('.caliper-rollback-' + [guid]::NewGuid().ToString('N'))
        if ($Tree) {
            [IO.Directory]::Move($Path, $entry.Backup)
        } else {
            [IO.File]::Move($Path, $entry.Backup)
        }
    }
    $undo.Push($entry)
    if ($entry.Backup -and -not ($Tree -or $Remove)) {
        [IO.File]::Copy($entry.Backup, $Path)
        Set-Acl -LiteralPath $Path -AclObject (Get-Acl -LiteralPath $entry.Backup)
    }
}

function Complete-Install {
    if (-not $committed -and $undo.Count) { Write-Warning '[ROLLBACK] Restoring installer changes...' }
    foreach ($entry in $undo) {
        $path = $entry.Path
        $backup = $entry.Backup
        try {
            if ($backup) { Assert-InstallPath $backup -Directory:($entry.Kind -eq 'Tree') }
            if ($committed) {
                if ($backup -and $entry.Kind -eq 'Tree') { Assert-InstallTree $backup }
                if ($backup) { Remove-Item -LiteralPath $backup -Recurse -Force }
                continue
            }
            Assert-InstallPath $path -Directory:($entry.Kind -ne 'File')
            if ($entry.Kind -eq 'Directory') {
                [IO.Directory]::Delete($path)
            } elseif ($entry.Kind -eq 'Tree') {
                if ($backup) { [IO.Directory]::Move($backup, $path) }
            } elseif (-not $backup) {
                [IO.File]::Delete($path)
            } else {
                if (-not [IO.File]::Exists($backup)) { throw 'Missing backup' }
                [IO.File]::Delete($path)
                [IO.File]::Move($backup, $path)
            }
        } catch {
            Write-Warning "Install cleanup incomplete: $path (backup: $backup) $_"
        }
    }
}

try {
    Assert-InstallPath $configFile
    # Support both local clone (`.\install.ps1`) and remote one-liner (`irm ... | iex`)
    if ([string]::IsNullOrWhiteSpace($kitRoot) -or -not (Test-Path (Join-Path $kitRoot 'skills\caliper\SKILL.md'))) {
        $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("caliper-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
        $zipPath = Join-Path $tempDir 'caliper.zip'
        if ($Ref -match '^refs/') {
            $zipUrl = "https://github.com/$repoSlug/archive/$Ref.zip"
        } elseif ($Ref -match '^v\d+\.\d+\.\d+') {
            $zipUrl = "https://github.com/$repoSlug/archive/refs/tags/$Ref.zip"
        } else {
            $zipUrl = "https://github.com/$repoSlug/archive/$Ref.zip"
        }
        Write-Host "[Bootstrap] Downloading $repoSlug ($Ref)..." -ForegroundColor Cyan
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $tempDir -Force
        $extracted = Get-ChildItem -Path $tempDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'skills\caliper\SKILL.md') } | Select-Object -First 1
        if (-not $extracted) {
            throw "Downloaded archive did not contain skills/caliper/SKILL.md."
        }
        $kitRoot = $extracted.FullName
    }

    $skillSrc = Join-Path $kitRoot 'skills\caliper'
    $tplSrc   = Join-Path $kitRoot 'herdr-templates'

    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "  Caliper - Guided Installer (Windows)" -ForegroundColor Cyan
    Write-Host "==========================================================`n" -ForegroundColor Cyan

    # 1. Detect installed CLIs
    $hasHc     = [bool](Get-Command hc -CommandType Application -ErrorAction SilentlyContinue)
    $hasCodex  = [bool](Get-Command codex -CommandType Application -ErrorAction SilentlyContinue)
    $hasGrok   = [bool](Get-Command grok -CommandType Application -ErrorAction SilentlyContinue)
    $hasClaude = [bool](Get-Command claude -CommandType Application -ErrorAction SilentlyContinue)
    $hasAgy    = [bool]((Get-Command agy -CommandType Application -ErrorAction SilentlyContinue) -or (Get-Command antigravity -CommandType Application -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.gemini\antigravity-cli')))

    Write-Host "[Step 1/4] Local CLI Environment Check" -ForegroundColor Yellow
    foreach ($item in @(
        @{ Name = 'Herdr (hc)';       Ok = $hasHc;     Req = 'Required for multi-pane orchestration' },
        @{ Name = 'Codex CLI (GPT)';  Ok = $hasCodex;  Req = 'Required for codex-* panes' },
        @{ Name = 'Antigravity';      Ok = $hasAgy;    Req = 'Recommended coordinator (Gemini)' },
        @{ Name = 'Grok CLI';         Ok = $hasGrok;   Req = 'Optional high-risk reviewer' },
        @{ Name = 'Claude Code CLI';  Ok = $hasClaude; Req = 'Optional high-risk reviewer' }
    )) {
        if ($item.Ok) {
            Write-Host ("  [FOUND]   {0,-18} ({1})" -f $item.Name, $item.Req) -ForegroundColor Green
        } else {
            Write-Host ("  [MISSING] {0,-18} ({1})" -f $item.Name, $item.Req) -ForegroundColor DarkYellow
        }
    }

    if (-not $hasHc) {
        Write-Host "  [HINT] Install Herdr APP / herdr-core so 'hc' is available on PATH." -ForegroundColor DarkYellow
    }
    if (-not $hasCodex) {
        Write-Host "  [HINT] Install Codex CLI (e.g. 'npm install -g @openai/codex') for codex-* templates." -ForegroundColor DarkYellow
    }

    # Recommend best profile for this machine (prefer fast Gemini+GPT / Claude; Grok kept as explicit opt-in)
    if ($hasAgy -and $hasCodex -and $hasClaude) {
        $recommended = 'claude'
    } elseif ($hasAgy -and $hasCodex) {
        $recommended = 'gemini-gpt'
    } elseif ($hasCodex) {
        $recommended = 'gpt-only'
    } else {
        $recommended = 'gemini-gpt'
    }

    # Load saved .kit-config for zero-prompt returning-user upgrades (unless -Reconfigure is passed)
    $fastUpgrade = -not $Reconfigure -and $oldProfile -in @('grok', 'claude', 'gemini-gpt', 'gpt-only')

    $explicitProfile = $PSBoundParameters.ContainsKey('Profile') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_PROFILE)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_PROFILE))
    $explicitMain    = $PSBoundParameters.ContainsKey('CodexMainModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_MAIN_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_MAIN_MODEL))
    $explicitSearch  = $PSBoundParameters.ContainsKey('CodexSearchModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_SEARCH_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_SEARCH_MODEL))
    $fastEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_FAST)) { $env:CALIPER_FAST } else { $env:HERDR_KIT_FAST }
    $explicitFast = $DisableFast.IsPresent -or (-not [string]::IsNullOrWhiteSpace($fastEnv))

    if ($fastUpgrade) {
        if (-not $explicitProfile) { $Profile = $savedCfg['PROFILE'] }
        if ((-not $explicitMain) -and $savedCfg.ContainsKey('CODEX_MAIN_MODEL') -and $savedCfg['CODEX_MAIN_MODEL']) {
            $CodexMainModel = $savedCfg['CODEX_MAIN_MODEL']
        }
        if ((-not $explicitSearch) -and $savedCfg.ContainsKey('CODEX_SEARCH_MODEL') -and $savedCfg['CODEX_SEARCH_MODEL']) {
            $CodexSearchModel = $savedCfg['CODEX_SEARCH_MODEL']
        }
        if ((-not $explicitFast) -and $savedCfg.ContainsKey('ENABLE_FAST')) {
            $fastEnv = $savedCfg['ENABLE_FAST']
        }
        Write-Host ("`n[Fast Upgrade] Reusing saved config (profile={0}, main={1}, fast={2}). Pass -Reconfigure to change options." -f $Profile, $CodexMainModel, $(if ($fastEnv -eq '0' -or $fastEnv -eq 'false') { 'OFF' } else { 'ON' })) -ForegroundColor Cyan
    }

    $skipPrompts = $NonInteractive.IsPresent -or $fastUpgrade

    # 2. Choose Profile & Fast Mode (Interactive or Non-Interactive)
    $enableFast = -not ($DisableFast.IsPresent -or $fastEnv -eq '0' -or $fastEnv -eq 'false')
    $selectedProfile = $Profile
    if ($selectedProfile -eq 'auto') {
        if ($skipPrompts) {
            $selectedProfile = $recommended
        } else {
            Write-Host "`n[Step 2/4] Select Collaboration Profile (press Enter for recommended)" -ForegroundColor Yellow
            $options = @(
                @{ Key = '1'; Id = 'gemini-gpt'; Label = 'Antigravity (Gemini) + Codex (GPT)              [Gemini lead + GPT workers/review]' },
                @{ Key = '2'; Id = 'claude';     Label = 'Antigravity (Gemini) + Codex (GPT) + Claude     [3-vendor fast cross-review]' },
                @{ Key = '3'; Id = 'gpt-only';   Label = 'Codex (GPT) only                                [Clean-room single-vendor]' },
                @{ Key = '4'; Id = 'grok';       Label = 'Antigravity (Gemini) + Codex (GPT) + Grok       [Optional compat; grok low ~2-3m]' }
            )
            $defaultKey = ($options | Where-Object { $_.Id -eq $recommended }).Key
            foreach ($opt in $options) {
                $tag = if ($opt.Id -eq $recommended) { ' (Recommended)' } else { '' }
                Write-Host ("  [{0}] {1}{2}" -f $opt.Key, $opt.Label, $tag)
            }
            $choice = Read-Host "Choose [1-4] (default $defaultKey)"
            if ([string]::IsNullOrWhiteSpace($choice)) { $choice = $defaultKey }
            $picked = $options | Where-Object { $_.Key -eq $choice.Trim() }
            if ($picked) {
                $selectedProfile = $picked.Id
            } else {
                Write-Host "  Invalid choice '$choice', using recommended: $recommended" -ForegroundColor DarkYellow
                $selectedProfile = $recommended
            }

            $fastAns = Read-Host "Enable Codex Fast mode (-c service_tier=priority, ~2x quota)? [Y/n]"
            if (-not [string]::IsNullOrWhiteSpace($fastAns) -and ($fastAns.Trim() -match '^[Nn]')) {
                $enableFast = $false
            }

            $explicitSearch = $PSBoundParameters.ContainsKey('CodexSearchModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_SEARCH_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_SEARCH_MODEL))
            $customMain = Read-Host "Codex main model (default: $CodexMainModel)"
            if (-not [string]::IsNullOrWhiteSpace($customMain)) {
                $CodexMainModel = $customMain.Trim()
                if (-not $explicitSearch) { $CodexSearchModel = $CodexMainModel }
            }
            $customSearch = Read-Host "Codex fast-search model (default: $CodexSearchModel)"
            if (-not [string]::IsNullOrWhiteSpace($customSearch)) { $CodexSearchModel = $customSearch.Trim() }
        }
    }

    Write-Host "`n  -> Selected profile : $selectedProfile" -ForegroundColor Cyan
    Write-Host ("  -> Codex models     : main={0}, search={1}, fast={2}" -f $CodexMainModel, $CodexSearchModel, $(if ($enableFast) { 'ON' } else { 'OFF (Standard)' })) -ForegroundColor Cyan

    # 3. Install Skill + Machine Profile Binding + Matching Herdr Templates
    Write-Host "`n[Step 3/4] Installing Global Skill & Herdr Templates..." -ForegroundColor Yellow

    $kitVersionFile = Join-Path $kitRoot 'VERSION'
    $kitVersion = if (Test-Path $kitVersionFile) { (Get-Content -Path $kitVersionFile -Raw -Encoding UTF8).Trim() } else { 'unknown' }
    $hasLegacySkill = Test-Path $legacySkillDst
    $isUpgrade = (Test-Path (Join-Path $skillDst 'SKILL.md')) -or $hasLegacySkill
    $prevVersionFile = Join-Path $skillDst '.kit-version'
    $legacyVersionFile = Join-Path $legacySkillDst '.kit-version'
    $prevVersion = if (Test-Path $prevVersionFile) { (Get-Content -Path $prevVersionFile -Raw -Encoding UTF8).Trim() } elseif (Test-Path $legacyVersionFile) { (Get-Content -Path $legacyVersionFile -Raw -Encoding UTF8).Trim() } elseif ($isUpgrade) { 'pre-1.0.2' } else { '' }
    if ($hasLegacySkill) {
        Save-InstallItem $legacySkillDst -Tree
        Write-Host "  [MIGRATE] Removed legacy skill 'hc-multi-model-dev' ($prevVersion) -> installing 'caliper' ($kitVersion)." -ForegroundColor Cyan
    } elseif ($isUpgrade) {
        Write-Host "  [UPGRADE] Updating caliper ($prevVersion -> $kitVersion) with clean references/scripts sync." -ForegroundColor Cyan
    }

    # Clean kit-managed subdirectories so deleted/renamed files from older versions never linger
    foreach ($sub in @('references', 'scripts')) {
        $subPath = Join-Path $skillDst $sub
        Save-InstallItem $subPath -Tree
        New-InstallDirectory $subPath
    }
    New-InstallDirectory $tplDst

    $refs = Join-Path $skillSrc 'references'
    Assert-InstallTree $refs
    foreach ($refFile in (Get-ChildItem -LiteralPath $refs -Filter '*.md' -File -Recurse)) {
        $target = Join-Path $skillDst $refFile.FullName.Substring($skillSrc.Length + 1)
        New-InstallDirectory ([IO.Path]::GetDirectoryName($target))
        Save-InstallItem $target
        [IO.File]::Copy($refFile.FullName, $target)
    }
    foreach ($helperName in @('hc-spawn.ps1', 'hc-spawn.sh', 'hc-send.ps1', 'hc-send.sh', 'hc-handoff.ps1', 'hc-handoff.sh', 'hc-report.py', 'hc-scope.py')) {
        $srcHelper = Join-Path $kitRoot ("scripts\$helperName")
        if (Test-Path $srcHelper) {
            $target = Join-Path $skillDst ("scripts\$helperName")
            Save-InstallItem $target
            [IO.File]::Copy($srcHelper, $target)
        }
    }

    $skillText = Get-Content -Path (Join-Path $skillSrc 'SKILL.md') -Raw -Encoding UTF8
    $baseTemplates = @('codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-arch.md', 'codex-search.md', 'codex-verify.md')
    $extraTemplates = switch ($selectedProfile) {
        'grok'       { @('grok-review.md') }
        'claude'     { @('claude-review.md') }
        'gemini-gpt' { @('codex-review-high.md') }
        'gpt-only'   { @('codex-review-high.md') }
    }

    $selectedTemplates = @($baseTemplates + $extraTemplates)
    if ($selectedProfile -ne 'gpt-only' -and ($InstallHydrogenReview -or (Test-Path -LiteralPath (Join-Path $tplDst 'agy-hydrogen-review.md')))) {
        $selectedTemplates += 'agy-hydrogen-review.md'
    }
    foreach ($model in @($CodexMainModel, $CodexSearchModel)) {
        if ($model -cnotmatch '\A[A-Za-z0-9_][A-Za-z0-9_./:+@-]*\z') { throw 'Invalid Codex model ID' }
    }
    $cleaned = @()
    $installedTpls = @()
    $receipt = @($tplHeader)
    foreach ($file in $managedTemplates) {
        $dstPath = Join-Path $tplDst $file
        if (Test-Path -LiteralPath $dstPath) {
            if (-not (Test-OwnedTemplate $file)) {
                Write-Warning "Preserved modified or unmanaged template: $dstPath"
                continue
            }
            if ($file -notin $selectedTemplates) {
                Save-InstallItem $dstPath -Remove
                $cleaned += $file
            }
        }
        if ($file -notin $selectedTemplates) { continue }
        $content = [IO.File]::ReadAllText((Join-Path $tplSrc $file)).Replace("`r`n", "`n")
        $role = switch -Wildcard ($file) {
            'codex-search.md' { 'researcher' }
            'codex-arch.md'   { 'architect' }
            'codex-impl*'     { 'engineer' }
            'codex-verify.md' { 'verifier' }
            default           { 'reviewer' }
        }
        $marker = "<!-- caliper-role: $role -->"
        $body = [IO.File]::ReadAllText((Join-Path $kitRoot "roles/$role.md")).Replace("`r`n", "`n")
        if ([string]::IsNullOrWhiteSpace($body) -or $body.Contains('caliper-role:') -or
            -not $content.EndsWith("`n$marker`n") -or $content.IndexOf('caliper-role:') -ne $content.LastIndexOf('caliper-role:')) {
            throw "Invalid role or template: $file"
        }
        if ($file.StartsWith('codex-')) {
            $model = if ($file -eq 'codex-search.md') { $CodexSearchModel } else { $CodexMainModel }
            $content = $content.Replace('gpt-6.3-astra', $model)
            if ($model -eq 'gpt-6.2-sol') {
                $content = $content -creplace '(model_reasoning_effort=|, )(medium|high)\b', '${1}low'
            }
            if (-not $enableFast) {
                $content = $content.Replace(' -c service_tier=priority', '').Replace(', Fast,', ', Standard,')
            }
        }
        $content = $content.Replace("$marker`n", $body)
        Save-InstallItem $dstPath
        [IO.File]::WriteAllText($dstPath, $content, [Text.UTF8Encoding]::new($false))
        $hash = (Get-FileHash -LiteralPath $dstPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $receipt += "$hash  $file"
        $installedTpls += $file
    }
    Save-InstallItem $tplReceipt
    [IO.File]::WriteAllText($tplReceipt, (($receipt -join "`n") + "`n"), [Text.UTF8Encoding]::new($false))

    $names = ($installedTpls -replace '\.md$', '') -join ', '
    $binding = @(
        '## Local Machine Profile Binding (Auto-Generated)'
        ''
        "Local profile ($selectedProfile). Choose by goal and permissions from the managed templates ($names)."
        'Use verification only for authorized checks. Review stays read-only. For high-risk work, a fresh same-vendor review remains same-vendor. Only an actual review by a different provider counts as heterogeneous. Report any required check that is unavailable.'
    ) -join "`n"
    Save-InstallItem (Join-Path $skillDst 'SKILL.md')
    Save-InstallItem $prevVersionFile
    [IO.File]::WriteAllText((Join-Path $skillDst 'SKILL.md'), ($skillText.TrimEnd() + "`n`n$binding`n"), [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText($prevVersionFile, ($kitVersion + "`n"), [Text.UTF8Encoding]::new($false))

    Write-Host "  [OK] Skill     -> $skillDst" -ForegroundColor Green
    Write-Host ("  [OK] Templates -> {0} ({1})" -f $tplDst, ($installedTpls -join ', ')) -ForegroundColor Green
    if ($cleaned.Count -gt 0) {
        Write-Host ("  [CLEAN] Removed stale profile template(s): {0}" -f ($cleaned -join ', ')) -ForegroundColor DarkYellow
    }

    # 4. Windows sh.exe PATH check + Codex Fast hint + Verify
    Write-Host "`n[Step 4/4] Environment Checks & Verification" -ForegroundColor Yellow

    $shCmd = Get-Command sh -CommandType Application -ErrorAction SilentlyContinue
    $gitUsrBin = $null
    if (-not $shCmd -and $env:OS -eq 'Windows_NT') {
        $gitCmd = Get-Command git -CommandType Application -ErrorAction SilentlyContinue
        if ($gitCmd -and $gitCmd.Source) {
            $gitDir = Split-Path -Parent $gitCmd.Source
            foreach ($rel in @('..\usr\bin', '..\..\usr\bin')) {
                $cand = [System.IO.Path]::GetFullPath((Join-Path $gitDir $rel))
                if (Test-Path (Join-Path $cand 'sh.exe')) {
                    $gitUsrBin = $cand
                    break
                }
            }
        }
        if (-not $gitUsrBin) {
            foreach ($fallback in @('C:\Program Files\Git\usr\bin', 'C:\Program Files (x86)\Git\usr\bin')) {
                if (Test-Path (Join-Path $fallback 'sh.exe')) {
                    $gitUsrBin = $fallback
                    break
                }
            }
        }
    }
    $userPathParts = @(([Environment]::GetEnvironmentVariable('Path', 'User') -split ';') | Where-Object { $_ -ne '' } | ForEach-Object { $_.TrimEnd('\') })
    if ($shCmd) {
        Write-Host "  [OK] Found sh -> $($shCmd.Source)" -ForegroundColor Green
    } elseif ($gitUsrBin -and ($userPathParts -contains $gitUsrBin.TrimEnd('\'))) {
        Write-Host "  [OK] $gitUsrBin is already in User PATH (restart Herdr/terminal if 'hc run <template>' still reports sh not found)." -ForegroundColor Green
    } elseif ($gitUsrBin) {
        $doFix = $FixPath.IsPresent
        if (-not $doFix -and -not $skipPrompts) {
            $ans = Read-Host "  Windows hc templates need sh.exe. Add '$gitUsrBin' to your User PATH now? [Y/n]"
            $doFix = [string]::IsNullOrWhiteSpace($ans) -or ($ans.Trim() -match '^[Yy]')
        }
        if ($doFix) {
            $newPath = ($userPathParts + $gitUsrBin) -join ';'
            $pendingPath = $newPath
        } else {
            Write-Host "  [WARN] Skipped PATH update. Re-run with -FixPath if 'hc run <template>' reports sh not found." -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "  [WARN] sh.exe not found. Install Git for Windows and add Git\usr\bin to PATH for hc templates." -ForegroundColor DarkYellow
    }

    if ($enableFast) {
        Write-Host '  [OK] Codex Fast mode (-c service_tier=priority) enabled in codex-* templates (re-run with -DisableFast to switch to Standard).' -ForegroundColor Green
    } else {
        Write-Host '  [OK] Codex Standard mode enabled in codex-* templates (Fast disabled by user).' -ForegroundColor Cyan
        $codexCfg = Join-Path $env:USERPROFILE '.codex\config.toml'
        if ((Test-Path $codexCfg) -and ((Get-Content -Path $codexCfg -Raw -ErrorAction SilentlyContinue) -match 'service_tier\s*=\s*"priority"')) {
            Write-Host '  [TIP] Your ~/.codex/config.toml still sets `service_tier = "priority"`; comment it out if you want Standard tier globally.' -ForegroundColor DarkYellow
        }
    }

    # Optional Antigravity CLI integrations (only when Antigravity is detected and profile != gpt-only)
    $wantTitle = $false
    $wantAllow = $false
    # Keep an existing opt-in without touching Gemini in the inactive profile.
    if ($selectedProfile -eq 'gpt-only' -and $fastUpgrade -and $savedCfg['SETUP_AGY_ALLOW_HC'] -eq '1') {
        Write-Warning 'Antigravity settings unchanged. Legacy Git permissions may remain until the next Antigravity upgrade.'
        $choice = if ($env:CALIPER_AGY_ALLOW_HC) { $env:CALIPER_AGY_ALLOW_HC } else { $env:HERDR_KIT_AGY_ALLOW_HC }
        $wantAllow = $SetupAgyAllowHc.IsPresent -or !$choice -or $choice -in @('1', 'true')
    }
    if ($hasAgy -and $selectedProfile -ne 'gpt-only') {
        $agyDir = Join-Path $env:USERPROFILE '.gemini\antigravity-cli'
        $agyCfgPath = Join-Path $agyDir 'settings.json'
        $nodeCmd = Get-Command node -CommandType Application -ErrorAction SilentlyContinue
        $pyCmd   = Get-Command python -CommandType Application -ErrorAction SilentlyContinue

        $titleEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_AGY_TITLE)) { $env:CALIPER_AGY_TITLE } else { $env:HERDR_KIT_AGY_TITLE }
        $allowEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_AGY_ALLOW_HC)) { $env:CALIPER_AGY_ALLOW_HC } else { $env:HERDR_KIT_AGY_ALLOW_HC }
        if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($titleEnv) -and $savedCfg.ContainsKey('SETUP_AGY_TITLE')) { $titleEnv = $savedCfg['SETUP_AGY_TITLE'] }
        if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($allowEnv) -and $savedCfg.ContainsKey('SETUP_AGY_ALLOW_HC')) { $allowEnv = $savedCfg['SETUP_AGY_ALLOW_HC'] }
        $wantTitle = $SetupAgyTitle.IsPresent -or ($titleEnv -eq '1') -or ($titleEnv -eq 'true')
        $wantAllow = $SetupAgyAllowHc.IsPresent -or ($allowEnv -eq '1') -or ($allowEnv -eq 'true')

        if (-not $skipPrompts) {
            if (-not $wantTitle) {
                $ansTitle = Read-Host "  Configure Antigravity -> Herdr dynamic session titles (replaces '1/2/3' tabs)? [Y/n]"
                $wantTitle = [string]::IsNullOrWhiteSpace($ansTitle) -or ($ansTitle.Trim() -match '^[Yy]')
            }
            if (-not $wantAllow) {
                Write-Host "  Antigravity allowlist option adds minimal cross-project rules for:" -ForegroundColor DarkGray
                Write-Host "    - hc collaboration subcommands (excludes 'hc server' and 'hc exec')" -ForegroundColor DarkGray
                Write-Host "    - hc-spawn/hc-send/hc-handoff scripts and read-only git queries (excludes add/commit/push)" -ForegroundColor DarkGray
                $ansAllow = Read-Host "  Add minimal hc + read-only git allowlist to Antigravity settings.json? [Y/n]"
                $wantAllow = [string]::IsNullOrWhiteSpace($ansAllow) -or ($ansAllow.Trim() -match '^[Yy]')
            }
        }

        if ($wantTitle -or $wantAllow) {
            if ($nodeCmd) {
                New-InstallDirectory $agyDir
                Save-InstallItem $agyCfgPath
                if ([IO.File]::Exists($agyCfgPath)) { Save-InstallItem "$agyCfgPath.bak" }
                $titleScript = Join-Path $agyDir 'agy-title.js'
                if ($wantTitle) {
                    $titleBody = @(
                        'let raw = "";',
                        'process.stdin.setEncoding("utf8");',
                        'process.stdin.on("data", (c) => { raw += c; });',
                        'process.stdin.on("end", () => {',
                        '  try {',
                        '    const t = (JSON.parse(raw).conversation_title || "").trim();',
                        '    process.stdout.write(t || "Antigravity");',
                        '  } catch {',
                        '    process.stdout.write("Antigravity");',
                        '  }',
                        '});',
                        ''
                    ) -join "`n"
                    Save-InstallItem $titleScript
                    [System.IO.File]::WriteAllText($titleScript, $titleBody, [System.Text.UTF8Encoding]::new($false))
                }
                $mergeJs = @'
const fs = require("fs");
const cfgPath = process.argv[2];
const titleScript = process.argv[3];
const wantTitle = process.argv[4] === "1";
const wantAllow = process.argv[5] === "1";

let cfg = {};
if (fs.existsSync(cfgPath)) {
  fs.copyFileSync(cfgPath, cfgPath + ".bak");
  cfg = JSON.parse(fs.readFileSync(cfgPath, "utf8"));
}

const changed = [];
if (wantTitle) {
  if (!cfg.title) {
    cfg.title = {
      type: "command",
      command: "node " + titleScript.replace(/\\/g, "/"),
      enabled: true
    };
    changed.push("title-hook");
  } else {
    changed.push("title-kept-existing");
  }
}

if (wantAllow) {
  const legacyRules = new Set([
    "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "command(regex:.*hc-spawn\\.ps1)",
    "unsandboxed(regex:.*hc-spawn\\.ps1)",
    "command(regex:.*(hc-spawn|hc-send|hc-handoff)\\.ps1)",
    "unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\\.ps1)",
    "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "command(git worktree list)",
    "unsandboxed(git worktree list)"
  ]);
  const patterns = [
    "^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\\s+.*)?$",
    "^((&\\s*)?|pwsh(\\s+-NoProfile)?\\s+-File\\s+)[\"']?([^\"'\\s]*[\\\\/])?(hc-spawn|hc-send|hc-handoff)\\.ps1[\"']?(\\s+[^;&|]+)?$",
  ];
  // Migrate both exact variants emitted by the Node and Python installers.
  const oldGit = "^git(\\s+-C\\s+(\\S+|\"[^\"]+\"|'[^']+'))?\\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\\s+list)(\\s+[^;&|]+)?$";
  for (const p of [oldGit, oldGit.replace(/"/g, "\\\"")]) {
    legacyRules.add(`command(regex:${p})`);
    legacyRules.add(`unsandboxed(regex:${p})`);
  }
  legacyRules.add("command(regex:^git (status( --short)?|diff( --stat| --name-only)?|log -1|rev-parse (HEAD|--short HEAD)|branch --show-current|tag --list|worktree list)$)");
  const gitQuery = "^git( -C [A-Za-z0-9_./:~@][A-Za-z0-9_./:~@-]*)? (status( (--short|-s|-sb|--porcelain|--branch))*|diff( (--stat|--name-only|--name-status|--cached|--staged|--no-color|-U[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|log( (--oneline|--decorate|--stat|--graph|--no-merges|-n [0-9]+|-[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|show( (--stat|--name-only|--name-status|--oneline|--no-patch|-s|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|blame( (-L [0-9,+-]+|--line-porcelain|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|rev-parse( (--short|--abbrev-ref|--show-toplevel|--git-dir|--absolute-git-dir|--is-inside-work-tree|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|branch( (--show-current|--list|-a|--all|-v|-vv))*|tag( (--list|-l))*|ls-files( (-s|--stage|-m|-o|--exclude-standard|--|[A-Za-z0-9_./*?][A-Za-z0-9_./*?@-]*))*|worktree list( --porcelain)?)$";
  cfg.permissions = cfg.permissions || {};
  cfg.permissions.allow = Array.isArray(cfg.permissions.allow) ? cfg.permissions.allow : [];
  const beforeLen = cfg.permissions.allow.length;
  cfg.permissions.allow = cfg.permissions.allow.filter((r) => !legacyRules.has(r));
  const pruned = beforeLen - cfg.permissions.allow.length;
  let added = 0;
  for (const p of [...patterns, gitQuery]) {
    const rules = [`command(regex:${p})`];
    if (p !== gitQuery) rules.push(`unsandboxed(regex:${p})`);
    for (const r of rules) {
      if (!cfg.permissions.allow.includes(r)) {
        cfg.permissions.allow.push(r);
        added++;
      }
    }
  }
  changed.push("allowlist(+" + added + (pruned > 0 ? ",-" + pruned + " legacy" : "") + ")");
}

fs.writeFileSync(cfgPath, JSON.stringify(cfg, null, 2) + "\n", "utf8");
console.log(changed.join(", "));
'@
                $tmpMerge = Join-Path ([System.IO.Path]::GetTempPath()) ("herdr-kit-merge-" + [guid]::NewGuid().ToString('N') + ".js")
                try {
                    [System.IO.File]::WriteAllText($tmpMerge, $mergeJs, [System.Text.UTF8Encoding]::new($false))
                    $res = & $nodeCmd.Source $tmpMerge $agyCfgPath $titleScript $(if ($wantTitle) { '1' } else { '0' }) $(if ($wantAllow) { '1' } else { '0' })
                    if ($LASTEXITCODE -ne 0) { throw "Antigravity settings merge failed (exit $LASTEXITCODE)" }
                } finally {
                    Remove-Item -Force -ErrorAction SilentlyContinue $tmpMerge
                }
                Write-Host "  [OK] Antigravity settings updated ($res) -> $agyCfgPath (backup: settings.json.bak)" -ForegroundColor Green
                Write-Host "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect." -ForegroundColor Cyan
            } elseif ($pyCmd) {
                New-InstallDirectory $agyDir
                Save-InstallItem $agyCfgPath
                if ([IO.File]::Exists($agyCfgPath)) { Save-InstallItem "$agyCfgPath.bak" }
                $titleScript = Join-Path $agyDir 'agy-title.py'
                if ($wantTitle) {
                    $titleBody = @(
                        'import json, sys',
                        'try:',
                        '    d = json.loads(sys.stdin.read() or "{}")',
                        '    t = (d.get("conversation_title") or "").strip()',
                        '    sys.stdout.write(t or "Antigravity")',
                        'except Exception:',
                        '    sys.stdout.write("Antigravity")',
                        ''
                    ) -join "`n"
                    Save-InstallItem $titleScript
                    [System.IO.File]::WriteAllText($titleScript, $titleBody, [System.Text.UTF8Encoding]::new($false))
                }
                $mergePy = @'
import json, os, shutil, sys
cfg_path, title_script, want_title, want_allow = sys.argv[1], sys.argv[2], sys.argv[3] == "1", sys.argv[4] == "1"
cfg = {}
if os.path.exists(cfg_path):
    shutil.copy2(cfg_path, cfg_path + ".bak")
    with open(cfg_path, "r", encoding="utf-8") as f:
        cfg = json.load(f)
changed = []
if want_title:
    if "title" not in cfg:
        cfg["title"] = {"type": "command", "command": "python -X utf8 " + title_script.replace("\\", "/"), "enabled": True}
        changed.append("title-hook")
    else:
        changed.append("title-kept-existing")
if want_allow:
    legacy_rules = {
        "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        r"command(regex:.*hc-spawn\.ps1)",
        r"unsandboxed(regex:.*hc-spawn\.ps1)",
        r"command(regex:.*(hc-spawn|hc-send|hc-handoff)\.ps1)",
        r"unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\.ps1)",
        "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "command(git worktree list)",
        "unsandboxed(git worktree list)",
    }
    patterns = [
        r"^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\s+.*)?$",
        r"^((&\s*)?|pwsh(\s+-NoProfile)?\s+-File\s+)[\"']?([^\"'\s]*[\\/])?(hc-spawn|hc-send|hc-handoff)\.ps1[\"']?(\s+[^;&|]+)?$",
    ]
    old_git = r"^git(\s+-C\s+(\S+|\"[^\"]+\"|'[^']+'))?\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\s+list)(\s+[^;&|]+)?$"
    for p in (old_git, old_git.replace(r"\"", "\"")):
        legacy_rules.update((f"command(regex:{p})", f"unsandboxed(regex:{p})"))
    legacy_rules.add("command(regex:^git (status( --short)?|diff( --stat| --name-only)?|log -1|rev-parse (HEAD|--short HEAD)|branch --show-current|tag --list|worktree list)$)")
    git_query = "^git( -C [A-Za-z0-9_./:~@][A-Za-z0-9_./:~@-]*)? (status( (--short|-s|-sb|--porcelain|--branch))*|diff( (--stat|--name-only|--name-status|--cached|--staged|--no-color|-U[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|log( (--oneline|--decorate|--stat|--graph|--no-merges|-n [0-9]+|-[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|show( (--stat|--name-only|--name-status|--oneline|--no-patch|-s|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|blame( (-L [0-9,+-]+|--line-porcelain|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|rev-parse( (--short|--abbrev-ref|--show-toplevel|--git-dir|--absolute-git-dir|--is-inside-work-tree|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|branch( (--show-current|--list|-a|--all|-v|-vv))*|tag( (--list|-l))*|ls-files( (-s|--stage|-m|-o|--exclude-standard|--|[A-Za-z0-9_./*?][A-Za-z0-9_./*?@-]*))*|worktree list( --porcelain)?)$"
    perms = cfg.setdefault("permissions", {})
    allow = perms.setdefault("allow", [])
    if not isinstance(allow, list):
        allow = []
    before_len = len(allow)
    allow = [r for r in allow if r not in legacy_rules]
    perms["allow"] = allow
    pruned = before_len - len(allow)
    added = 0
    for p in patterns + [git_query]:
        rules = [f"command(regex:{p})"]
        if p != git_query:
            rules.append(f"unsandboxed(regex:{p})")
        for r in rules:
            if r not in allow:
                allow.append(r)
                added += 1
    suffix = f",-{pruned} legacy" if pruned > 0 else ""
    changed.append(f"allowlist(+{added}{suffix})")
with open(cfg_path, "w", encoding="utf-8", newline="\n") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(", ".join(changed))
'@
                $tmpMerge = Join-Path ([System.IO.Path]::GetTempPath()) ("herdr-kit-merge-" + [guid]::NewGuid().ToString('N') + ".py")
                try {
                    [System.IO.File]::WriteAllText($tmpMerge, $mergePy, [System.Text.UTF8Encoding]::new($false))
                    $res = & $pyCmd.Source -X utf8 $tmpMerge $agyCfgPath $titleScript $(if ($wantTitle) { '1' } else { '0' }) $(if ($wantAllow) { '1' } else { '0' })
                    if ($LASTEXITCODE -ne 0) { throw "Antigravity settings merge failed (exit $LASTEXITCODE)" }
                } finally {
                    Remove-Item -Force -ErrorAction SilentlyContinue $tmpMerge
                }
                Write-Host "  [OK] Antigravity settings updated ($res) -> $agyCfgPath (backup: settings.json.bak)" -ForegroundColor Green
                Write-Host "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect." -ForegroundColor Cyan
            } else {
                Write-Host "  [SKIP] Neither 'node' nor 'python' found; skipped Antigravity settings.json update." -ForegroundColor DarkYellow
            }
        }
    }

    # Optional Codex execpolicy rule for gpt-only / Codex coordinators (excludes hc server/exec/file)
    $codexAllowEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_CODEX_ALLOW_HC)) { $env:CALIPER_CODEX_ALLOW_HC } else { $env:HERDR_KIT_CODEX_ALLOW_HC }
    if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($codexAllowEnv) -and $savedCfg.ContainsKey('SETUP_CODEX_ALLOW_HC')) { $codexAllowEnv = $savedCfg['SETUP_CODEX_ALLOW_HC'] }
    $wantCodexAllow = $SetupCodexAllowHc.IsPresent -or ($codexAllowEnv -eq '1') -or ($codexAllowEnv -eq 'true')
    $codexRulesDir = Join-Path $env:USERPROFILE '.codex\rules'
    $legacyCodexRule = Join-Path $codexRulesDir 'herdr-multi-model-kit.rules'
    if ($hasCodex -and ($selectedProfile -eq 'gpt-only' -or $wantCodexAllow)) {
        if (-not $skipPrompts -and -not $wantCodexAllow) {
            $ansCodex = Read-Host "  Add minimal hc collaboration rule to ~/.codex/rules/caliper.rules (for Codex coordinator)? [Y/n]"
            $wantCodexAllow = [string]::IsNullOrWhiteSpace($ansCodex) -or ($ansCodex.Trim() -match '^[Yy]')
        }
        if ($wantCodexAllow) {
            New-InstallDirectory $codexRulesDir
            Save-InstallItem (Join-Path $codexRulesDir 'caliper.rules')
            if (Test-Path -LiteralPath $legacyCodexRule) {
                Save-InstallItem $legacyCodexRule -Remove
                Write-Host "  [MIGRATE] Removed legacy Codex rule -> $legacyCodexRule" -ForegroundColor Cyan
            }
            $codexRulePath = Join-Path $codexRulesDir 'caliper.rules'
            $hcCandidates = @('"hc"', '"hc.exe"')
            $hcCmdObj = Get-Command hc -CommandType Application -ErrorAction SilentlyContinue
            if ($hcCmdObj -and $hcCmdObj.Source) {
                $escapedHc = $hcCmdObj.Source.Replace('\', '\\')
                $hcCandidates += ('"' + $escapedHc + '"')
            }
            $hcList = ($hcCandidates | Select-Object -Unique) -join ', '
            $ruleBody = @(
                '# Managed by caliper (safe to remove via install.ps1 -Uninstall).',
                '# Allows Herdr multi-pane collaboration subcommands outside sandbox, excluding',
                '# destructive/host-wide subcommands like hc server, hc exec, and hc file.',
                'prefix_rule(',
                '    pattern = [',
                "        [$hcList],",
                '        ["ls", "get", "read", "wait", "send", "keys", "interrupt", "run", "kill", "rm", "label", "templates", "events"],',
                '    ],',
                '    decision = "allow",',
                '    justification = "Allow Herdr multi-pane collaboration subcommands outside sandbox (excludes server/exec/file).",',
                ')',
                ''
            ) -join "`n"
            [System.IO.File]::WriteAllText($codexRulePath, $ruleBody, [System.Text.UTF8Encoding]::new($false))
            Write-Host "  [OK] Codex rule -> $codexRulePath" -ForegroundColor Green
        }
    }

    # Optional Codex >= 0.176.0 auto-trigger block in ~/.codex/AGENTS.md (since Codex omits skill descriptions at startup)
    $codexAgentsEnv = $env:CALIPER_CODEX_AGENTS
    if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($codexAgentsEnv) -and $savedCfg.ContainsKey('SETUP_CODEX_AGENTS')) { $codexAgentsEnv = $savedCfg['SETUP_CODEX_AGENTS'] }
    $wantCodexAgents = $SetupCodexAgents.IsPresent -or ($codexAgentsEnv -eq '1') -or ($codexAgentsEnv -eq 'true')
    if ($hasCodex -and ($selectedProfile -eq 'gpt-only' -or $wantCodexAgents)) {
        if (-not $skipPrompts -and -not $wantCodexAgents) {
            $ansAgents = Read-Host "  Add 3-line caliper auto-trigger block to ~/.codex/AGENTS.md (needed for Codex >= 0.176.0)? [Y/n]"
            $wantCodexAgents = [string]::IsNullOrWhiteSpace($ansAgents) -or ($ansAgents.Trim() -match '^[Yy]')
        }
        if ($wantCodexAgents) {
            $codexDir = Join-Path $env:USERPROFILE '.codex'
            New-InstallDirectory $codexDir
            $codexAgentsPath = Join-Path $codexDir 'AGENTS.md'
            Assert-InstallPath $codexAgentsPath
            $triggerBlock = @(
                '<!-- caliper:start -->',
                'In Herdr (`$HC_TERMINAL_ID` set), consult `~/.agents/skills/caliper/SKILL.md` for engineering changes, diagnosis, design, review or coordination. Choose assistance by goal, risk and project rules. Handle routine builds and simple questions directly.',
                '<!-- caliper:end -->'
            ) -join "`n"
            $existingLines = if (Test-Path -LiteralPath $codexAgentsPath) { @(Get-Content -LiteralPath $codexAgentsPath -Encoding UTF8) } else { @() }
            $inBlock = $false
            $malformed = $false
            $kept = New-Object System.Collections.Generic.List[string]
            foreach ($ln in $existingLines) {
                if ($ln -match '^\s*<!-- caliper:start -->\s*$') {
                    if ($inBlock) { $malformed = $true; break }
                    $inBlock = $true
                    continue
                }
                if ($ln -match '^\s*<!-- caliper:end -->\s*$') {
                    if (-not $inBlock) { $malformed = $true; break }
                    $inBlock = $false
                    continue
                }
                if (-not $inBlock) { $kept.Add($ln) }
            }
            if ($inBlock) { $malformed = $true }
            if ($malformed) {
                Write-Host "  [WARN] Unpaired caliper markers in $codexAgentsPath; skipped update to preserve user content." -ForegroundColor DarkYellow
            } else {
                while ($kept.Count -gt 0 -and [string]::IsNullOrWhiteSpace($kept[$kept.Count - 1])) {
                    $kept.RemoveAt($kept.Count - 1)
                }
                $updatedAgents = if ($kept.Count -eq 0) { $triggerBlock + "`n" } else { ($kept -join "`n") + "`n`n" + $triggerBlock + "`n" }
                Save-InstallItem $codexAgentsPath
                [System.IO.File]::WriteAllText($codexAgentsPath, $updatedAgents, [System.Text.UTF8Encoding]::new($false))
                Write-Host "  [OK] Codex auto-trigger -> $codexAgentsPath" -ForegroundColor Green
            }
        }
    }

    # UI is opt-in even in interactive mode. Reconfiguration resets an omitted choice.
    $wantHerdrUI = $previousUI -and -not $Reconfigure
    if ($env:CALIPER_HERDR_UI -in @('0', 'false', '1', 'true')) {
        $wantHerdrUI = $env:CALIPER_HERDR_UI -in @('1', 'true')
    }
    if ($PSBoundParameters.ContainsKey('InstallHerdrUI')) { $wantHerdrUI = [bool]$InstallHerdrUI }
    if ($NoHerdrUI) { $wantHerdrUI = $false }
    Sync-CaliperUI $wantHerdrUI

    # Save .kit-config so future upgrades run with zero interactive prompts (use -Reconfigure to change)
    $cfgLines = @(
        "PROFILE=$selectedProfile",
        "CODEX_MAIN_MODEL=$CodexMainModel",
        "CODEX_SEARCH_MODEL=$CodexSearchModel",
        "ENABLE_FAST=$(if ($enableFast) { '1' } else { '0' })",
        "SETUP_AGY_TITLE=$(if ($wantTitle) { '1' } else { '0' })",
        "SETUP_AGY_ALLOW_HC=$(if ($wantAllow) { '1' } else { '0' })",
        "SETUP_CODEX_ALLOW_HC=$(if ($wantCodexAllow) { '1' } else { '0' })",
        "SETUP_CODEX_AGENTS=$(if ($wantCodexAgents) { '1' } else { '0' })",
        "INSTALL_HERDR_UI=$(if ($wantHerdrUI) { '1' } else { '0' })",
        ""
    ) -join "`n"
    Save-InstallItem $configFile
    [System.IO.File]::WriteAllText($configFile, $cfgLines, [System.Text.UTF8Encoding]::new($false))

    if ($hasHc) {
        Write-Host "`n  Verifying 'hc templates'..." -ForegroundColor Cyan
        try {
            & hc templates
        } catch {
            Write-Host "  [WARN] Could not query running Herdr Core now. Open Herdr APP and run 'hc templates' to verify." -ForegroundColor DarkYellow
        }
    }

    if ($isUpgrade) {
        Write-Host "`n  [UPGRADE NOTE] Restart any running 'agy' / 'codex' sessions to load the updated skill & templates." -ForegroundColor Cyan
        Write-Host "  [UPGRADE NOTE] Project AGENTS.md overrides global SKILL.md: check existing repos for outdated skill/model names." -ForegroundColor Cyan
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    if ($pendingPath) {
        # The persistent PATH change is the final fallible operation before commit.
        [Environment]::SetEnvironmentVariable('Path', $pendingPath, 'User')
    }
    $committed = $true
    if ($pendingPath) {
        $env:PATH = "$env:PATH;$gitUsrBin"
        Write-Host "  [OK] Added $gitUsrBin to User PATH." -ForegroundColor Green
    }
    Write-Host "  Installation Complete! Next Step:" -ForegroundColor Green
    Write-Host "  Open any project in Herdr and tell your coordinator:" -ForegroundColor Green
    Write-Host '  "Generate AGENTS.md for this repo using caliper"' -ForegroundColor White
    Write-Host "==========================================================" -ForegroundColor Green
} finally {
    Complete-Install
    if ($tempDir -and (Test-Path $tempDir)) {
        Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
    }
}
