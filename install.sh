#!/bin/sh
# install.sh — lightweight install of the imark-aidlc framework on any PC (macOS, Linux, Git Bash).
#
#   curl -fsSL <raw url of this file> | sh            # or: sh install.sh
#
# It does NOT download the whole framework. It makes a shallow, sparse git clone holding only:
#   bin/ (the aidlc command), engine/ (the guardrail scripts), context/, and the stack index.
# Everything else - an AI agent's files, a language stack, a process, the standards, a CI
# template - is fetched by `aidlc init` only when a project chooses it.
#
# Settings (environment variables):
#   AIDLC_REPO   git URL of the framework   (default: iMark's Azure DevOps repository)
#   AIDLC_REF    tag or branch to install    (default: v0.10.0)
#   AIDLC_HOME   where to install            (default: ~/.aidlc)
#   AIDLC_NO_PATH=1  do not put `aidlc` on PATH
# Uses your normal git login (Git Credential Manager), so no token handling here.

set -u
REPO=${AIDLC_REPO:-https://github.com/siddhartha1998/aidlc-framework.git}
REF=${AIDLC_REF:-v0.10.0}
DIR=${AIDLC_HOME:-$HOME/.aidlc}
BASE="bin engine context stacks/common"

command -v git >/dev/null 2>&1 || { echo "install: git is required (Windows: Git for Windows)"; exit 1; }

if [ -d "$DIR/.git" ]; then
  echo "imark-aidlc is already installed in $DIR - updating to $REF"
  git -C "$DIR" fetch --depth 1 origin "$REF" && git -C "$DIR" checkout -q FETCH_HEAD || exit 1
else
  echo "Installing imark-aidlc $REF (lightweight) into $DIR"
  # Partial clone where the server supports it; a plain shallow clone where it does not.
  git -c advice.detachedHead=false clone -q --depth 1 --branch "$REF" --filter=blob:none --sparse "$REPO" "$DIR" 2>/dev/null \
    || git -c advice.detachedHead=false clone -q --depth 1 --branch "$REF" --sparse "$REPO" "$DIR" || { echo "install: clone failed ($REPO)"; exit 1; }
  # shellcheck disable=SC2086
  git -C "$DIR" sparse-checkout set $BASE || exit 1
fi

"$DIR/bin/aidlc" version >/dev/null 2>&1 || sh "$DIR/bin/aidlc" version >/dev/null 2>&1 || { echo "install: $DIR/bin/aidlc does not run"; exit 1; }
echo ""
echo "Installed: $(sh "$DIR/bin/aidlc" version)  ($(du -sk "$DIR" 2>/dev/null | cut -f1) KB on disk)"
echo ""
# Make `aidlc` a command in every shell (bash/zsh startup files; on Windows also the user PATH,
# so cmd and PowerShell find it). AIDLC_NO_PATH=1 skips it.
[ "${AIDLC_NO_PATH:-}" = 1 ] || sh "$DIR/bin/aidlc" path
echo ""
echo "Then, in a project:  aidlc init .      (a teammate on a project already set up:  aidlc join .)"
