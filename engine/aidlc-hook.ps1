# aidlc-hook.ps1 <agent> <event> -- Windows shim for agents that run hooks through PowerShell
# (Codex commandWindows, Copilot "powershell"). Finds Git for Windows' sh.exe and pipes the hook
# payload through aidlc-hook.sh unchanged. The guardrails stay one POSIX implementation.
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding $false
$OutputEncoding = $utf8
[Console]::OutputEncoding = $utf8
[Console]::InputEncoding = $utf8

$sh = $null
$cmd = Get-Command sh -ErrorAction SilentlyContinue
if ($cmd) { $sh = $cmd.Source }
if (-not $sh) {
  $git = Get-Command git -ErrorAction SilentlyContinue
  if ($git) {
    $root = Split-Path (Split-Path $git.Source)            # ...\Git\cmd\git.exe -> ...\Git
    foreach ($c in @("$root\bin\sh.exe", "$root\usr\bin\sh.exe")) { if (Test-Path $c) { $sh = $c; break } }
  }
}
if (-not $sh) {
  # Fail open with a visible warning: pre-commit and CI still enforce the standards.
  [Console]::Error.WriteLine('aidlc: Git for Windows (sh.exe) not found - agent guardrails skipped. Install Git for Windows.')
  exit 0
}
$payload = [Console]::In.ReadToEnd()
# --org: called from an org-wide (machine-level) agent config -> the launcher that steps aside
# when the project registers its own hooks.
$script = 'aidlc-hook.sh'
$rest = @($args)
if ($rest.Count -gt 0 -and $rest[0] -eq '--org') { $script = 'aidlc-org-hook.sh'; $rest = @($rest | Select-Object -Skip 1) }
$payload | & $sh "$PSScriptRoot/$script" @rest
exit $LASTEXITCODE
