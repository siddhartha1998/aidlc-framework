# install.ps1 - lightweight install of the imark-aidlc framework on Windows (PowerShell).
#
#   irm <raw url of this file> | iex        # or: powershell -ExecutionPolicy Bypass -File install.ps1
#
# A shallow, sparse git clone holding only bin/, engine/, context/ and the stack index.
# `aidlc init` fetches an agent's files, a stack, a process, the standards or a CI template only
# when a project chooses it. Needs Git for Windows (it provides git and the sh the engine runs on).
#
# Settings: $env:AIDLC_REPO, $env:AIDLC_REF (default v0.3.0), $env:AIDLC_HOME (default ~\.aidlc)
$ErrorActionPreference = 'Stop'
$repo = if ($env:AIDLC_REPO) { $env:AIDLC_REPO } else { 'https://dev.azure.com/imarkdevops/aidlc-framework/_git/aidlc-framework' }
$ref  = if ($env:AIDLC_REF)  { $env:AIDLC_REF }  else { 'v0.3.0' }
$dir  = if ($env:AIDLC_HOME) { $env:AIDLC_HOME } else { Join-Path $HOME '.aidlc' }

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host 'install: Git for Windows is required - https://git-scm.com/download/win'; exit 1
}
if (Test-Path (Join-Path $dir '.git')) {
  Write-Host "imark-aidlc is already installed in $dir - updating to $ref"
  git -C $dir fetch --depth 1 origin $ref; git -C $dir checkout -q FETCH_HEAD
} else {
  Write-Host "Installing imark-aidlc $ref (lightweight) into $dir"
  git clone -q --depth 1 --branch $ref --filter=blob:none --sparse $repo $dir 2>$null
  if ($LASTEXITCODE -ne 0) { git clone -q --depth 1 --branch $ref --sparse $repo $dir }
  if ($LASTEXITCODE -ne 0) { Write-Host "install: clone failed ($repo)"; exit 1 }
  git -C $dir sparse-checkout set bin engine context stacks/common
}
$cmd = Join-Path $dir 'bin\aidlc.cmd'
Write-Host ''
Write-Host "Installed: $(& $cmd version)"
Write-Host ''
Write-Host 'Add the command to PowerShell (once):'
Write-Host "  Add-Content `$PROFILE `"Set-Alias aidlc '$cmd'`""
Write-Host ''
Write-Host 'Then, in a project (Git Bash recommended for the interactive wizard):  aidlc init .'
