<#
.SYNOPSIS
Windows dispatcher for Antigravity (Hajimi) x Codex CLI (Longlong) collaboration.
Supports new exec batches, builder multi-turn resume, read-only diff review,
git worktree isolation (new builder runs), image attachments, and UTF-8 (no BOM)
stdin text forwarding.
Compatible with Windows PowerShell 5.1 (powershell.exe) and PowerShell 7+ (pwsh).

.EXAMPLE
pwsh -NoProfile -File dispatch-codex.ps1 -Role builder -PromptFile "$env:TEMP\agy-scratch\batch1.txt" -WorkDir D:\path\to\repo

.EXAMPLE
powershell.exe -NoProfile -ExecutionPolicy Bypass -File dispatch-codex.ps1 -Role auditor -Reasoning xhigh -PromptFile "$env:TEMP\agy-scratch\audit.txt" -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\audit.md"

.EXAMPLE
pwsh -NoProfile -File dispatch-codex.ps1 -Role builder -Resume <session_id> -Model gpt-6.3-astra -Reasoning medium -PromptFile "$env:TEMP\agy-scratch\followup.txt" -WorkDir D:\path\to\repo -Image "$env:TEMP\agy-scratch\ui-bug.png"

.EXAMPLE
pwsh -NoProfile -File dispatch-codex.ps1 -Role auditor -Review -Base main -Reasoning high -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\review.md"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('builder', 'auditor')]
    [string]$Role,

    [Parameter(Mandatory)]
    [string]$WorkDir,

    [string]$PromptFile = '',

    [string]$Resume = '',

    [switch]$Review,

    [switch]$Uncommitted,

    [string]$Base = '',

    [string]$Commit = '',

    [string]$Title = '',

    [string]$OutputFile = '',

    [string]$OutputSchema = '',

    [string]$Model = '',

    [string]$Reasoning = '',

    [ValidateSet('', 'read-only', 'workspace-write', 'danger-full-access')]
    [string]$Sandbox = '',

    [string]$Profile = '',

    [switch]$Worktree,

    [string[]]$AddDir = @(),

    [string[]]$Image = @(),

    [switch]$Json,

    [switch]$SkipGitRepoCheck,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($PSVersionTable.PSVersion.Major -ge 7) {
    $PSNativeCommandArgumentPassing = 'Standard'
}

function Resolve-FullFilePath {
    param([Parameter(Mandatory)][string]$PathValue)
    if ([System.IO.Path]::IsPathRooted($PathValue)) {
        return [System.IO.Path]::GetFullPath($PathValue)
    }
    return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).ProviderPath $PathValue))
}

function Format-ShellArg {
    param([Parameter(Mandatory)][string]$Value)
    if ($Value -match '[\s"`$]') {
        return '"' + ($Value -replace '"', '\"') + '"'
    }
    return $Value
}

if ($Resume -and $Review) {
    throw 'Cannot combine -Resume and -Review in the same invocation.'
}

if ($Resume -and $Role -ne 'builder') {
    throw '-Resume is restricted to -Role builder because codex exec resume inherits the original session permissions and cannot enforce read-only.'
}

if ($Review -and $Role -ne 'auditor') {
    throw '-Review is strictly read-only and requires -Role auditor.'
}

$reviewSelectorCount = 0
if ($Uncommitted) { $reviewSelectorCount++ }
if ($Base) { $reviewSelectorCount++ }
if ($Commit) { $reviewSelectorCount++ }

if (-not $Review -and ($reviewSelectorCount -gt 0 -or $Title)) {
    throw '-Uncommitted, -Base, -Commit, and -Title are only valid with -Review.'
}

if ($Review) {
    $reviewInputCount = $reviewSelectorCount + $(if ($PromptFile) { 1 } else { 0 })
    if ($reviewInputCount -ne 1) {
        throw '-Review requires exactly one of -Uncommitted, -Base, -Commit, or -PromptFile.'
    }
    if ($Title -and -not $Commit) {
        throw '-Title is only valid together with -Commit in -Review mode.'
    }
    if ($OutputSchema) {
        throw '-OutputSchema is only supported for new exec and -Resume runs (not -Review).'
    }
} elseif (-not $PromptFile) {
    throw '-PromptFile is required unless -Review is specified.'
}

if ($Role -eq 'auditor' -and $Sandbox -and $Sandbox -ne 'read-only') {
    throw 'Role auditor is strictly read-only; -Sandbox cannot be set to a writable mode.'
}

if ($Resume -and ($Profile -or $AddDir.Count -gt 0)) {
    throw '-Profile and -AddDir are only supported for new exec runs (not -Resume).'
}

if ($Review -and ($Profile -or $AddDir.Count -gt 0 -or $Image.Count -gt 0)) {
    throw '-Profile, -AddDir, and -Image are not supported with -Review.'
}

$mode = 'exec'
if ($Resume) {
    $mode = 'resume'
} elseif ($Review) {
    $mode = 'review'
}

if ($Worktree -and ($mode -ne 'exec' -or $Role -ne 'builder')) {
    throw '-Worktree is only supported for new -Role builder runs.'
}

if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) {
    throw "Working directory not found: $WorkDir"
}
$resolvedWorkDir = (Resolve-Path -LiteralPath $WorkDir).ProviderPath

$resolvedPromptFile = ''
if ($PromptFile) {
    if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) {
        throw "Prompt file not found: $PromptFile"
    }
    $resolvedPromptFile = (Resolve-Path -LiteralPath $PromptFile).ProviderPath
}

$resolvedOutputFile = ''
if ($OutputFile) {
    $resolvedOutputFile = Resolve-FullFilePath -PathValue $OutputFile
}

$resolvedOutputSchema = ''
if ($OutputSchema) {
    if (-not (Test-Path -LiteralPath $OutputSchema -PathType Leaf)) {
        throw "Output schema file not found: $OutputSchema"
    }
    $resolvedOutputSchema = (Resolve-Path -LiteralPath $OutputSchema).ProviderPath
}

$resolvedAddDirs = New-Object System.Collections.Generic.List[string]
foreach ($dirItem in $AddDir) {
    if (-not (Test-Path -LiteralPath $dirItem -PathType Container)) {
        throw "Additional directory not found: $dirItem"
    }
    $resolvedAddDirs.Add((Resolve-Path -LiteralPath $dirItem).ProviderPath)
}

$resolvedImages = New-Object System.Collections.Generic.List[string]
foreach ($imgItem in $Image) {
    if (-not (Test-Path -LiteralPath $imgItem -PathType Leaf)) {
        throw "Image file not found: $imgItem"
    }
    $resolvedImages.Add((Resolve-Path -LiteralPath $imgItem).ProviderPath)
}

# Resolve model:
# - In resume mode: omit -m by default so codex exec resume inherits the original session's model
#   and preserves prompt cache affinity; only forward -m when -Model is explicitly specified.
# - In exec/review modes: explicit flag -> role env -> global env -> built-in pool (builder=gpt-6.3-astra, auditor=gpt-6.3-astra; gpt-6.2-sol / gpt-6.2-astra via explicit override)
#   Pass 'default' explicitly to omit -m and use ~/.codex/config.toml.
$inheritModel = $false
$resolvedModel = $Model
if ($mode -eq 'resume' -and -not $resolvedModel) {
    $inheritModel = $true
    $resolvedModel = 'inherit'
} elseif (-not $resolvedModel) {
    if ($Role -eq 'auditor' -and $env:AGY_CODEX_AUDITOR_MODEL) {
        $resolvedModel = $env:AGY_CODEX_AUDITOR_MODEL
    } elseif ($Role -eq 'builder' -and $env:AGY_CODEX_BUILDER_MODEL) {
        $resolvedModel = $env:AGY_CODEX_BUILDER_MODEL
    } elseif ($env:AGY_CODEX_MODEL) {
        $resolvedModel = $env:AGY_CODEX_MODEL
    } elseif ($Role -eq 'auditor') {
        $resolvedModel = 'gpt-6.3-astra'
    } else {
        $resolvedModel = 'gpt-6.3-astra'
    }
}

# Resolve and validate reasoning effort strictly (case-sensitive floor=medium, ceiling=max)
# In resume mode, omit -c model_reasoning_effort=... by default to inherit the session's baseline
# and prevent unnecessary prompt cache invalidation unless -Reasoning is explicitly passed.
$inheritReasoning = $false
$resolvedReasoning = $Reasoning
if ($mode -eq 'resume' -and -not $resolvedReasoning) {
    $inheritReasoning = $true
    $resolvedReasoning = 'inherit'
} else {
    if (-not $resolvedReasoning) {
        if ($env:AGY_CODEX_REASONING) {
            $resolvedReasoning = $env:AGY_CODEX_REASONING
        } elseif ($Role -eq 'builder') {
            $resolvedReasoning = 'medium'
        } else {
            $resolvedReasoning = 'high'
        }
    }
    $validReasonings = @('medium', 'high', 'xhigh', 'max')
    if ($validReasonings -cnotcontains $resolvedReasoning) {
        throw "Invalid reasoning effort: '$resolvedReasoning' (expected one of: medium, high, xhigh, max)."
    }
}

# Resolve sandbox for new exec runs
$resolvedSandbox = ''
if ($mode -eq 'exec') {
    if ($Role -eq 'auditor') {
        $resolvedSandbox = 'read-only'
    } elseif ($Sandbox) {
        $resolvedSandbox = $Sandbox
    } elseif ($env:AGY_CODEX_BUILDER_SANDBOX) {
        $validSandboxes = @('read-only', 'workspace-write', 'danger-full-access')
        if ($validSandboxes -cnotcontains $env:AGY_CODEX_BUILDER_SANDBOX) {
            throw "Invalid AGY_CODEX_BUILDER_SANDBOX value: '$($env:AGY_CODEX_BUILDER_SANDBOX)'"
        }
        $resolvedSandbox = $env:AGY_CODEX_BUILDER_SANDBOX
    } else {
        $resolvedSandbox = 'workspace-write'
    }
}

# Resolve codex binary path before switching into WorkDir
$rawCodexBin = if ($env:AGY_CODEX_BIN) { $env:AGY_CODEX_BIN } else { 'codex' }
$codexBin = $rawCodexBin
$codexCmdType = 'Application'
if ($rawCodexBin -match '[\\/]' -or $rawCodexBin.StartsWith('.')) {
    $codexBin = Resolve-FullFilePath -PathValue $rawCodexBin
}
if (-not $DryRun) {
    $cmdInfo = Get-Command $codexBin -ErrorAction SilentlyContinue
    if (-not $cmdInfo) {
        throw "Codex CLI binary not found: $codexBin"
    }
    if ($cmdInfo.Source) {
        $codexBin = $cmdInfo.Source
    }
    $codexCmdType = [string]$cmdInfo.CommandType
}

$codexArgs = New-Object System.Collections.Generic.List[string]
$codexArgs.Add('exec')

if ($mode -eq 'resume') {
    $codexArgs.Add('resume')
} elseif ($mode -eq 'review') {
    $codexArgs.Add('review')
}

if (-not $inheritModel -and $resolvedModel -and $resolvedModel -cne 'default') {
    $codexArgs.Add('-m')
    $codexArgs.Add($resolvedModel)
}

if (-not $inheritReasoning -and $resolvedReasoning) {
    $codexArgs.Add('-c')
    $codexArgs.Add("model_reasoning_effort=$resolvedReasoning")
}

if ($mode -eq 'exec') {
    $codexArgs.Add('-s')
    $codexArgs.Add($resolvedSandbox)
    if ($Profile) {
        $codexArgs.Add('-p')
        $codexArgs.Add($Profile)
    }
    foreach ($dirPath in $resolvedAddDirs) {
        $codexArgs.Add('--add-dir')
        $codexArgs.Add($dirPath)
    }
}

if ($mode -eq 'review') {
    if ($Uncommitted) {
        $codexArgs.Add('--uncommitted')
    } elseif ($Base) {
        $codexArgs.Add('--base')
        $codexArgs.Add($Base)
    } elseif ($Commit) {
        $codexArgs.Add('--commit')
        $codexArgs.Add($Commit)
    }
    if ($Title) {
        $codexArgs.Add('--title')
        $codexArgs.Add($Title)
    }
}

foreach ($imgPath in $resolvedImages) {
    $codexArgs.Add('--image')
    $codexArgs.Add($imgPath)
}

if ($Worktree) {
    $codexArgs.Add('--worktree')
}

if ($SkipGitRepoCheck) {
    $codexArgs.Add('--skip-git-repo-check')
}

if ($Json) {
    $codexArgs.Add('--json')
}

if ($resolvedOutputSchema) {
    $codexArgs.Add('--output-schema')
    $codexArgs.Add($resolvedOutputSchema)
}

if ($resolvedOutputFile) {
    if (-not $DryRun) {
        $outParent = Split-Path -Parent $resolvedOutputFile
        if ($outParent -and -not (Test-Path -LiteralPath $outParent)) {
            New-Item -ItemType Directory -Force -Path $outParent | Out-Null
        }
    }
    $codexArgs.Add('-o')
    $codexArgs.Add($resolvedOutputFile)
}

if ($mode -eq 'resume') {
    if ($Resume.ToLowerInvariant() -eq 'last') {
        $codexArgs.Add('--last')
    } else {
        $codexArgs.Add($Resume)
    }
}

if ($resolvedPromptFile) {
    $codexArgs.Add('-')
}

if ($DryRun) {
    $formattedArgs = ($codexArgs | ForEach-Object { Format-ShellArg -Value $_ }) -join ' '
    Write-Output "DRY_RUN=true"
    Write-Output "MODE=$mode"
    Write-Output "ROLE=$Role"
    Write-Output "MODEL=$resolvedModel"
    Write-Output "REASONING=$resolvedReasoning"
    Write-Output "WORKDIR=$resolvedWorkDir"
    Write-Output "PROMPT_FILE=$resolvedPromptFile"
    Write-Output "OUTPUT_FILE=$resolvedOutputFile"
    Write-Output "COMMAND=$(Format-ShellArg -Value $codexBin) $formattedArgs"
    exit 0
}

# Prepare invocation args: on Windows PowerShell 5.1 calling native .exe, escape embedded quotes.
$invokeArgs = New-Object System.Collections.Generic.List[string]
$needsPs5NativeQuoteEscape = ($PSVersionTable.PSVersion.Major -lt 7) -and ($codexCmdType -eq 'Application') -and ($codexBin -notmatch '\.(cmd|bat)$')
foreach ($argItem in $codexArgs) {
    if ($needsPs5NativeQuoteEscape) {
        $invokeArgs.Add(($argItem -replace '"', '\"'))
    } else {
        $invokeArgs.Add($argItem)
    }
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$prevOutputEncoding = $OutputEncoding
$OutputEncoding = $utf8NoBom
try {
    [Console]::OutputEncoding = $utf8NoBom
    [Console]::InputEncoding = $utf8NoBom
} catch {
    # Non-interactive redirected console hosts may reject Console encoding mutation.
}

Push-Location -LiteralPath $resolvedWorkDir
try {
    $global:LASTEXITCODE = 0
    if ($resolvedPromptFile) {
        $promptText = [System.IO.File]::ReadAllText($resolvedPromptFile, $utf8NoBom)
        $promptText | & $codexBin @invokeArgs
    } else {
        & $codexBin @invokeArgs
    }
    $exitCode = if (Test-Path Variable:LASTEXITCODE) { [int]$LASTEXITCODE } else { 0 }
    exit $exitCode
} finally {
    Pop-Location
    $OutputEncoding = $prevOutputEncoding
}
