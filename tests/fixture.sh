#!/bin/sh
# fixture.sh <dir> — builds a self-contained copy of the DataPlane layout the guard suites need:
#   <dir>/                      planning workspace (git), aaid_artifacts/implementation
#   <dir>/backend/              service repo (git, git-ignored by the workspace), branch mainStable,
#                               no story on the branch, > 20 tracked files under Core/
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
W="$1"; rm -rf "$W"; mkdir -p "$W/aaid_artifacts/implementation" "$W/aaid_artifacts/exports"
git -C "$W" init -q; printf 'backend/\nfrontend/\n' > "$W/.gitignore"
i=1; while [ $i -le 25 ]; do mkdir -p "$W/aaid_artifacts/implementation/E-01-$i"; echo "# story" > "$W/aaid_artifacts/implementation/E-01-$i/story.md"; i=$((i + 1)); done
git -C "$W" add -A >/dev/null 2>&1

B="$W/backend"; mkdir -p "$B/Core/src" "$B/Host/src/FewaTms.Api/bin" "$B/bin" "$B/obj" "$B/docs" "$B/.claude/hooks" "$B/.githooks"
git -C "$B" init -q; git -C "$B" symbolic-ref HEAD refs/heads/mainStable
i=1; while [ $i -le 25 ]; do echo "class C$i {}" > "$B/Core/src/C$i.cs"; echo "class H$i {}" > "$B/Host/src/H$i.cs"; i=$((i + 1)); done
echo '<Project/>' > "$B/Core/Core.csproj"; echo 'x' > "$B/docs/readme.md"; echo '{}' > "$B/.claude/settings.json"
printf 'bin/\nobj/\n' > "$B/.gitignore"
git -C "$B" add -A >/dev/null 2>&1
mkdir -p "$W/frontend"; git -C "$W/frontend" init -q
