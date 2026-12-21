# install.ps1 - lightweight install of the imark-aidlc framework on Windows (PowerShell).
#
#   irm <raw url of this file> | iex        # or: powershell -ExecutionPolicy Bypass -File install.ps1
#
# A shallow, sparse git clone holding only bin/, engine/, context/ and the stack index.
# `aidlc init` fetches an agent's files, a stack, a process, the standards or a CI template only
# when a project chooses it. Needs Git for Windows (it provides git and the sh the engine runs on).
# Then it makes `aidlc` a command in cmd, PowerShell and Git Bash (`aidlc path`).
#
# Settings: $env:AIDLC_REPO, $env:AIDLC_REF (default v0.10.0), $env:AIDLC_HOME (default ~\.aidlc), $env:AIDLC_NO_PATH=1 (do not touch PATH)
#
# Runs inside a script block and ends with `return`, never `exit`: under `irm | iex` an exit would
# close the person's PowerShell window. git writes progress notes to stderr, which Windows
# PowerShell 5.1 turns into errors, so native commands run with ErrorActionPreference Continue
# and are judged by their exit code.
& {
  $ErrorActionPreference = 'Continue'
  $repo = if ($env:AIDLC_REPO) { $env:AIDLC_REPO } else { 'https://github.com/siddhartha1998/aidlc-framework.git' }
  $ref  = if ($env:AIDLC_REF)  { $env:AIDLC_REF }  else { 'v0.10.0' }
  $dir  = Join-Path $HOME '.aidlc'
  if ($env:AIDLC_HOME) { $dir = $env:AIDLC_HOME; Write-Host "Using AIDLC_HOME=$dir" }

  if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host 'install: Git for Windows is required - https://git-scm.com/download/win'; return
  }
  $q = @('-c', 'advice.detachedHead=false')
  if (Test-Path (Join-Path $dir '.git')) {
    Write-Host "imark-aidlc is already installed in $dir - updating to $ref"
    git -C $dir fetch -q --depth 1 origin $ref 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host "install: could not fetch $ref from $repo"; return }
    git @q -C $dir checkout -q FETCH_HEAD 2>&1 | Out-Null
  } else {
    Write-Host "Installing imark-aidlc $ref (lightweight) into $dir"
    git @q clone -q --depth 1 --branch $ref --filter=blob:none --sparse $repo $dir 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
      if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
      git @q clone -q --depth 1 --branch $ref --sparse $repo $dir 2>&1 | ForEach-Object { Write-Host "  $_" }
    }
    if ($LASTEXITCODE -ne 0) { Write-Host "install: clone failed ($repo $ref)"; return }
    git -C $dir sparse-checkout set bin engine context stacks/common 2>&1 | Out-Null
  }
  $cmd = Join-Path $dir 'bin\aidlc.cmd'
  if (-not (Test-Path $cmd)) { Write-Host "install: $cmd is missing - the clone is incomplete"; return }
  Write-Host ''
  Write-Host "Installed: $(& $cmd version)"
  Write-Host ''
  # Make `aidlc` a command in cmd, PowerShell and Git Bash: the framework's bin folder goes on the
  # user PATH (aidlc.cmd for cmd/PowerShell, the sh script for Git Bash). AIDLC_NO_PATH=1 skips it.
  if ($env:AIDLC_NO_PATH -ne '1') {
    & $cmd path
    $bin = Join-Path $dir 'bin'
    if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$env:Path;$bin" }   # this window too
  }
  Write-Host ''
  Write-Host 'Then, in a project:  aidlc init .      (a teammate on a project already set up:  aidlc join .)'
}
