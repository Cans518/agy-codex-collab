<#
.SYNOPSIS
Windows smoke test suite for scripts/dispatch-codex.ps1.
Automatically runs under the invoking PowerShell host (pwsh or powershell.exe)
so both PowerShell 7+ and Windows PowerShell 5.1 can be verified directly.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$dispatcher = Join-Path $scriptDir 'dispatch-codex.ps1'
$hostExe = (Get-Process -Id $PID).Path
$hostBaseArgs = @('-NoProfile')
if ($PSVersionTable.PSVersion.Major -lt 7) {
    $hostBaseArgs += @('-ExecutionPolicy', 'Bypass')
}

$passed = 0
$failed = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        $script:passed++
        Write-Host "[PASS] $Message"
    } else {
        $script:failed++
        Write-Host "[FAIL] $Message"
    }
}

function Invoke-Dispatcher {
    param([string[]]$DispatchArgs)
    $forwardedArgs = $DispatchArgs
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        $forwardedArgs = @($DispatchArgs | ForEach-Object { $_ -replace '"', '\"' })
    }
    $allArgs = @($hostBaseArgs) + @('-File', $dispatcher) + $forwardedArgs
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $hostExe @allArgs 2>&1
        $code = if (Test-Path Variable:LASTEXITCODE) { [int]$LASTEXITCODE } else { 0 }
    } finally {
        $ErrorActionPreference = $prevEap
    }
    return @{
        ExitCode = $code
        Output = ($out -join "`n")
    }
}

Write-Host "Running smoke suite with host: $hostExe (PS $($PSVersionTable.PSVersion))"

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("agy-codex-test-" + [Guid]::NewGuid().ToString('N'))
$workDir = Join-Path $tempRoot 'repo'
$callerDir = Join-Path $tempRoot 'caller'
$extraDir = Join-Path $tempRoot 'extra'
New-Item -ItemType Directory -Force -Path $workDir, $callerDir, $extraDir | Out-Null

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$promptPath = Join-Path $callerDir 'prompt.txt'
$cjkSample = ([char]0x4E2D) + ([char]0x6587) + ([char]0x6D4B) + ([char]0x8BD5)
$unicodeText = 'Test UTF-8 prompt: Chinese=' + $cjkSample + ', Backticks=`code`, Dollar=$HOME, Quotes=''a'' "b"'
[System.IO.File]::WriteAllText($promptPath, $unicodeText, $utf8NoBom)

$imgPath = Join-Path $callerDir 'shot.png'
[System.IO.File]::WriteAllBytes($imgPath, [byte[]](137, 80, 78, 71))

$schemaPath = Join-Path $callerDir 'schema.json'
[System.IO.File]::WriteAllText($schemaPath, '{"type":"object"}', $utf8NoBom)

# Create a relative .ps1 mock codex shim (matching npm's codex.ps1 shim pattern) inside callerDir
# to verify relative AGY_CODEX_BIN resolution, UTF-8 text forwarding, and quoted argv round-trip across PS 5.1 and PS 7+.
$mockOut = Join-Path $tempRoot 'mock-stdin.txt'
$mockArgs = Join-Path $tempRoot 'mock-args.txt'
$mockPs = Join-Path $callerDir 'mock-codex.ps1'
@'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($env:MOCK_ARGS_FILE, ($args -join "`n"), $utf8)
$piped = @($input)
if ($piped.Count -gt 0) {
    [System.IO.File]::WriteAllText($env:MOCK_OUT_FILE, ($piped -join "`n"), $utf8)
} else {
    [System.IO.File]::WriteAllText($env:MOCK_OUT_FILE, '', $utf8)
}
exit 0
'@ | Set-Content -Path $mockPs -Encoding Ascii

$savedEnv = @{
    AGY_CODEX_MODEL = $env:AGY_CODEX_MODEL
    AGY_CODEX_BUILDER_MODEL = $env:AGY_CODEX_BUILDER_MODEL
    AGY_CODEX_AUDITOR_MODEL = $env:AGY_CODEX_AUDITOR_MODEL
    AGY_CODEX_REASONING = $env:AGY_CODEX_REASONING
    AGY_CODEX_BUILDER_SANDBOX = $env:AGY_CODEX_BUILDER_SANDBOX
    AGY_CODEX_BIN = $env:AGY_CODEX_BIN
    MOCK_OUT_FILE = $env:MOCK_OUT_FILE
    MOCK_ARGS_FILE = $env:MOCK_ARGS_FILE
}

try {
    Remove-Item Env:AGY_CODEX_MODEL, Env:AGY_CODEX_BUILDER_MODEL, Env:AGY_CODEX_AUDITOR_MODEL, Env:AGY_CODEX_REASONING, Env:AGY_CODEX_BUILDER_SANDBOX, Env:AGY_CODEX_BIN -ErrorAction SilentlyContinue

    Push-Location -LiteralPath $callerDir
    try {
        # 1. Default builder dry-run (gpt-6.3-astra, reasoning=medium, workspace-write, caller-relative OutputFile)
        $r1 = Invoke-Dispatcher @('-Role', 'builder', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-OutputFile', 'out/result.md', '-DryRun')
        Assert-True ($r1.ExitCode -eq 0) 'Builder default dry-run exits 0'
        Assert-True ($r1.Output -match 'MODE=exec') 'Builder mode is exec'
        Assert-True ($r1.Output -match '-m gpt-6\.3-astra') 'Builder defaults to gpt-6.3-astra'
        Assert-True ($r1.Output -match '-c model_reasoning_effort=medium') 'Builder defaults to reasoning=medium'
        Assert-True ($r1.Output -match '-s workspace-write') 'Builder defaults to workspace-write sandbox'
        $expectedOutFile = [System.IO.Path]::GetFullPath((Join-Path $callerDir 'out/result.md'))
        Assert-True ($r1.Output.Contains("OUTPUT_FILE=$expectedOutFile")) 'Relative OutputFile resolves against caller CWD before cd'

        # 2. Auditor default dry-run (gpt-6.3-astra, read-only, max reasoning) & explicit lightweight override (gpt-6.2-astra)
        $r2 = Invoke-Dispatcher @('-Role', 'auditor', '-Reasoning', 'max', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-OutputSchema', 'schema.json', '-Json', '-DryRun')
        Assert-True ($r2.ExitCode -eq 0) 'Auditor max dry-run exits 0'
        Assert-True ($r2.Output -match '-m gpt-6\.3-astra') 'Auditor defaults to gpt-6.3-astra'
        Assert-True ($r2.Output -match '-c model_reasoning_effort=max') 'Auditor forwards reasoning=max'
        Assert-True ($r2.Output -match '-s read-only') 'Auditor enforces read-only sandbox'
        Assert-True ($r2.Output -match '--json') 'Auditor forwards --json'
        Assert-True ($r2.Output -match '--output-schema') 'Auditor forwards --output-schema in exec mode'

        $r2b = Invoke-Dispatcher @('-Role', 'auditor', '-Model', 'gpt-6.2-astra', '-Reasoning', 'medium', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r2b.ExitCode -eq 0) 'Auditor lightweight gpt-6.2-astra override exits 0'
        Assert-True ($r2b.Output -match '-m gpt-6\.2-astra') 'Auditor forwards explicit gpt-6.2-astra override'
        Assert-True ($r2b.Output -match '-c model_reasoning_effort=medium') 'Auditor forwards reasoning=medium'

        # 3. Reasoning floor/validation parity (reject low and invalid env var)
        $r3a = Invoke-Dispatcher @('-Role', 'builder', '-Reasoning', 'low', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r3a.ExitCode -ne 0) 'Rejects reasoning below medium (low)'
        $env:AGY_CODEX_REASONING = 'invalid'
        $r3b = Invoke-Dispatcher @('-Role', 'builder', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r3b.ExitCode -ne 0) 'Rejects invalid AGY_CODEX_REASONING env var'
        Remove-Item Env:AGY_CODEX_REASONING -ErrorAction SilentlyContinue

        # 4. Security & role guardrails (H1, H3, auditor writable sandbox)
        $r4a = Invoke-Dispatcher @('-Role', 'auditor', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-Sandbox', 'workspace-write', '-DryRun')
        Assert-True ($r4a.ExitCode -ne 0) 'Auditor rejects writable sandbox'
        $r4b = Invoke-Dispatcher @('-Role', 'auditor', '-Resume', 'last', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r4b.ExitCode -ne 0) 'Auditor rejects -Resume (H1)'
        $r4c = Invoke-Dispatcher @('-Role', 'auditor', '-Worktree', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r4c.ExitCode -ne 0) 'Auditor rejects -Worktree (H3)'

        # 5. Builder resume: cache-preserving inheritance by default, explicit UUID, explicit overrides, rejects -Worktree
        $env:AGY_CODEX_BUILDER_MODEL = 'gpt-6.2-sol'
        $env:AGY_CODEX_REASONING = 'high'
        $sampleUuid = '019a0000-1111-7222-8333-444455556666'
        $r5a = Invoke-Dispatcher @('-Role', 'builder', '-Resume', $sampleUuid, '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-Image', 'shot.png', '-DryRun')
        Remove-Item Env:AGY_CODEX_BUILDER_MODEL, Env:AGY_CODEX_REASONING -ErrorAction SilentlyContinue
        Assert-True ($r5a.ExitCode -eq 0) 'Builder resume (inherit) dry-run exits 0'
        Assert-True ($r5a.Output -match 'MODE=resume') 'Resume mode is resume'
        Assert-True ($r5a.Output -match 'MODEL=inherit') 'Resume omits model override by default (preserves prompt cache)'
        Assert-True ($r5a.Output -match 'REASONING=inherit') 'Resume omits reasoning override by default (preserves prompt cache)'
        Assert-True ($r5a.Output -notmatch ' -m ') 'Resume without -Model does not inject -m even when env var is set'
        Assert-True ($r5a.Output -notmatch 'model_reasoning_effort=') 'Resume without -Reasoning does not inject reasoning override even when env var is set'
        Assert-True ($r5a.Output -match ('exec resume .*' + [regex]::Escape($sampleUuid))) 'Resume passes explicit session UUID'
        Assert-True ($r5a.Output -match '--image') 'Resume forwards --image'

        $r5b = Invoke-Dispatcher @('-Role', 'builder', '-Resume', 'last', '-Model', 'gpt-6.2-sol', '-Reasoning', 'medium', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r5b.ExitCode -eq 0) 'Builder resume with explicit model/reasoning dry-run exits 0'
        Assert-True ($r5b.Output -match '--last') 'Resume last maps to --last'
        Assert-True ($r5b.Output -match '-m gpt-6\.2-sol') 'Resume forwards explicit -Model'
        Assert-True ($r5b.Output -match '-c model_reasoning_effort=medium') 'Resume forwards explicit -Reasoning'

        $r5c = Invoke-Dispatcher @('-Role', 'builder', '-Resume', 'last', '-Reasoning', 'inherit', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r5c.ExitCode -ne 0) 'Resume rejects literal -Reasoning inherit'

        $r5d = Invoke-Dispatcher @('-Role', 'builder', '-Resume', 'last', '-Worktree', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r5d.ExitCode -ne 0) 'Resume rejects -Worktree (H3)'

        # 6. Review contract guardrails (H2, M4)
        $r6a = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-Base', 'main', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6a.ExitCode -eq 0) 'Review --base main dry-run exits 0'
        $r6b = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6b.ExitCode -eq 0) 'Review standalone prompt dry-run exits 0'
        $r6c = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-Base', 'main', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6c.ExitCode -ne 0) 'Review rejects selector + prompt combination (H2)'
        $r6d = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6d.ExitCode -ne 0) 'Review rejects missing target (H2)'
        $r6e = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-Base', 'main', '-Title', 'Test', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6e.ExitCode -ne 0) 'Review rejects -Title without -Commit (H2)'
        $r6f = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-Base', 'main', '-OutputSchema', 'schema.json', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6f.ExitCode -ne 0) 'Review rejects -OutputSchema (M4)'
        $r6g = Invoke-Dispatcher @('-Role', 'builder', '-Review', '-Uncommitted', '-WorkDir', $workDir, '-DryRun')
        Assert-True ($r6g.ExitCode -ne 0) 'Review rejects builder role'

        # 7. Builder worktree + AddDir + danger-full-access + Model=default omits -m
        $r7 = Invoke-Dispatcher @('-Role', 'builder', '-Model', 'default', '-Reasoning', 'xhigh', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir, '-Worktree', '-AddDir', $extraDir, '-Sandbox', 'danger-full-access', '-DryRun')
        Assert-True ($r7.ExitCode -eq 0) 'Builder worktree + AddDir dry-run exits 0'
        Assert-True ($r7.Output -notmatch ' -m ') 'Model=default omits -m'
        Assert-True ($r7.Output -match '--worktree') 'Forwards --worktree for new builder'
        Assert-True ($r7.Output -match '--add-dir') 'Forwards --add-dir'
        Assert-True ($r7.Output -match '-s danger-full-access') 'Forwards explicit danger-full-access'

        # 8. Real relative AGY_CODEX_BIN resolution (M2), UTF-8 text forwarding (L2), and quoted argv round-trip (M3)
        $env:AGY_CODEX_BIN = '.\mock-codex.ps1'
        $env:MOCK_OUT_FILE = $mockOut
        $env:MOCK_ARGS_FILE = $mockArgs
        $r8a = Invoke-Dispatcher @('-Role', 'builder', '-PromptFile', 'prompt.txt', '-WorkDir', $workDir)
        Assert-True ($r8a.ExitCode -eq 0) 'Relative AGY_CODEX_BIN execution exits 0 after cd to WorkDir (M2)'
        $receivedText = [System.IO.File]::ReadAllText($mockOut, $utf8NoBom).TrimEnd("`r", "`n")
        Assert-True ($receivedText -eq $unicodeText) 'UTF-8 Chinese/backtick/dollar/quote prompt survives Windows text forwarding'

        $quotedTitle = 'Release "candidate"'
        $r8b = Invoke-Dispatcher @('-Role', 'auditor', '-Review', '-Commit', 'abc1234', '-Title', $quotedTitle, '-WorkDir', $workDir)
        Assert-True ($r8b.ExitCode -eq 0) 'Quoted review title execution exits 0'
        $receivedArgs = [System.IO.File]::ReadAllText($mockArgs, $utf8NoBom) -split "`n"
        Assert-True ($receivedArgs -contains $quotedTitle) 'Quoted -Title round-trips intact through argv (M3)'
    } finally {
        Pop-Location
    }
} finally {
    foreach ($k in $savedEnv.Keys) {
        if ($null -eq $savedEnv[$k]) {
            Remove-Item "Env:$k" -ErrorAction SilentlyContinue
        } else {
            Set-Item "Env:$k" -Value $savedEnv[$k]
        }
    }
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host "Summary: $passed passed, $failed failed."
if ($failed -gt 0) {
    exit 1
}
exit 0
