<#
.SYNOPSIS
Safely dispatches a Codex CLI task from a UTF-8 prompt file using standardized
Antigravity x Codex collaboration roles.

.EXAMPLE
pwsh -NoProfile -File dispatch-codex.ps1 -Role builder -PromptFile scratch/batch1.txt -WorkDir D:\path\to\repo

.EXAMPLE
pwsh -NoProfile -File dispatch-codex.ps1 -Role auditor -PromptFile scratch/audit.txt -WorkDir D:\path\to\repo -OutputFile scratch/audit-report.md
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('builder', 'auditor')]
    [string]$Role,

    [Parameter(Mandatory)]
    [string]$PromptFile,

    [Parameter(Mandatory)]
    [string]$WorkDir,

    [string]$OutputFile = '',

    [string]$Model = '',

    [ValidateSet('low', 'medium', 'high')]
    [string]$Reasoning = 'high'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $PromptFile -PathType Leaf)) {
    throw "Prompt file not found: $PromptFile"
}
if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) {
    throw "Working directory not found: $WorkDir"
}

$resolvedModel = if ($Model) {
    $Model
} elseif ($Role -eq 'auditor') {
    'gpt-6.2-astra'
} else {
    'gpt-6.2-sol'
}

$sandbox = if ($Role -eq 'auditor') { 'read-only' } else { 'danger-full-access' }

$codexArgs = @(
    'exec',
    '-m', $resolvedModel,
    '-c', "model_reasoning_effort=`"$Reasoning`"",
    '-s', $sandbox
)

if ($OutputFile) {
    $outParent = Split-Path -Parent $OutputFile
    if ($outParent -and -not (Test-Path -LiteralPath $outParent)) {
        New-Item -ItemType Directory -Force -Path $outParent | Out-Null
    }
    $codexArgs += @('-o', $OutputFile)
}

$codexArgs += '-'

$promptText = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $PromptFile).Path, [System.Text.UTF8Encoding]::new($false))

Push-Location -LiteralPath $WorkDir
try {
    $promptText | & codex @codexArgs
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
