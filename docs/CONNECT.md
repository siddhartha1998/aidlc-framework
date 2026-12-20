# Connecting to the board and the repository — `aidlc connect`

Your AI agent reads work items, pushes branches, opens pull requests and creates tasks. It does
all of that **as you**, with your own sign-in. `aidlc connect` sets that sign-in up on your PC,
once, and checks it later.

- No token, password or key goes into the repository. Every sign-in stays on your PC, in the
  tool that owns it (Git Credential Manager, the Azure CLI, the GitHub CLI, your agent).
- Each person signs in with their own account. The board and the repository show who did what.
- The guardrails still apply after you connect: an agent reads freely, **asks you** before it
  creates, updates, merges or runs anything, and is **refused** any deletion (see §6).

---

## 1. Run it

```sh
aidlc connect            # check everything, and fix what is missing - it asks before each step
aidlc connect --check    # report only, change nothing (exit code 1 if something needs fixing)
```

You rarely type it yourself: **`aidlc join` runs it** when you join a project (GETTING-STARTED
Part E). Run it again whenever something stops working; it only touches what is missing.

Every fix is a question you answer with Enter (yes) or `n`:

```
Connections for Asha - tracker: azure, via: cli
  [ok]    git with a credential manager (manager): first push opens a browser sign-in
  [warn]  az (Azure CLI) not installed
  Install the Azure CLI now (winget install -e --id Microsoft.AzureCLI)? [Y/n]
          installed. Open a NEW terminal (restart VS Code) so it is on PATH, then run: aidlc connect
```

After an install, open a new terminal and run `aidlc connect` again. It continues where it
stopped: the next missing step is the sign-in.

## 2. What it checks, step by step

It reads two settings from the project's `aidlc.yaml`:

| Setting | Values | Meaning |
|---|---|---|
| `tracker` | `azure`, `github`, `gitlab`, `none` | where the board and the repository live (detected from the git remote when empty) |
| `connect` | `cli` (default), `mcp`, `both` | how agents reach it: command-line tools, MCP servers, or both |

Then, in this order:

**1. git (everyone).** Pushing and pulling use Git Credential Manager, which comes with Git for
Windows: the first `git push` opens a browser sign-in and remembers it. With an SSH remote your
SSH key signs you in. It warns if git stores your token in a plain-text file
(`credential.helper store`).

**2. The tracker's command-line tool** (`connect: cli` or `both`):

| Tracker | Tool | It offers to | Sign-in |
|---|---|---|---|
| Azure DevOps | Azure CLI `az` + the `azure-devops` extension | install `az`; add the extension; sign in; set the organisation and project defaults from `aidlc.yaml` | `az login` (browser) |
| GitHub | GitHub CLI `gh` | install `gh`; sign in | `gh auth login --web` (browser) |
| GitLab | GitLab CLI `glab` | install `glab`; sign in | `glab auth login` |

Installs use `winget` on Windows and `brew` on macOS. On Linux it prints the install command.

**3. The MCP servers** (`connect: mcp` or `both`):
- **Azure DevOps:** needs Node.js 20+ (it offers to install it). On Windows with Claude Code it
  offers to add a personal override that runs the server through `cmd /c`; the override is kept
  in this clone only, not committed.
- **GitHub:** the server signs in with your own token. With `gh` signed in, it offers to take the
  token from `gh` for every new terminal (`GITHUB_TOKEN`).
- **GitLab:** nothing to install.
- It checks that the project's agent configs register the server (`init` writes them).
- The MCP sign-in itself happens **inside your agent**, the first time it uses a board tool:

  | Agent | Where |
  |---|---|
  | Claude Code | `/mcp` |
  | Antigravity CLI | as its MCP docs describe (https://antigravity.google/docs/mcp/); the server is in `.agents/mcp_config.json` |
  | Gemini CLI (legacy) | `/mcp auth azure-devops` (or `github`, `gitlab`) |
  | Codex | `codex mcp login azure-devops` |
  | Cursor | Settings → MCP |
  | VS Code / Copilot | **Start** on the server in `.mcp.json` |

## 3. CLI or MCP?

| | `cli` (default) | `mcp` |
|---|---|---|
| Works with | every agent | agents with MCP support (all five supported ones) |
| What the agent gets | shell commands (`az boards`, `gh pr`, `glab mr`) | typed tools: work items, PRs, pipelines, wikis |
| Sign-in | once, in the terminal | once per agent, inside the agent |
| Guardrails | the shell guard | the MCP tool guard |

`both`: workflows prefer MCP and fall back to the CLI. To change it, edit `connect:` in
`aidlc.yaml` (by pull request), then everyone runs `aidlc connect` again.

## 4. Where your sign-ins are kept

| What | Kept by | Where |
|---|---|---|
| git push / pull | Git Credential Manager | Windows Credential Manager, macOS Keychain, Linux secret service |
| Azure DevOps CLI | Azure CLI | `~/.azure` (your user profile) |
| GitHub CLI | GitHub CLI | the system keyring |
| GitHub MCP | your environment | `GITHUB_TOKEN`, read from `gh` in each new terminal |
| MCP sign-ins | your agent | the agent's own credential store |

None of it is in the project. A teammate who clones the project gets **no** access through it;
they run `aidlc connect` with their own account.

## 5. A new PC, a new teammate

```sh
git clone <project url> && cd <project>
.aidlc\aidlc join          # cmd / PowerShell   (Git Bash, macOS, Linux: sh .aidlc/aidlc join)
```

`join` installs the framework if needed, turns on the commit checks, asks your role, then runs
`aidlc connect`. Answer Enter to each question.

## 6. What an agent may do once you are connected

| Action | Through the CLI | Through MCP |
|---|---|---|
| Read: work items, PRs, pipelines, files | runs | runs |
| Change: create or update a work item, push, open, merge or comment on a PR, run a pipeline | **asks you first** | **asks you first** (Gemini and Codex: their own confirmation) |
| Delete anything on the board or repository | **refused** | **refused** |
| Delete the repository or the project, by any route (`az repos delete`, `gh repo delete`, `glab repo delete`, a `DELETE` to the REST API with `curl`, `gh api`, `Invoke-RestMethod` or `az devops invoke`) | **refused** | **refused** |
| Force-push, delete a remote branch, push `--mirror` | **refused** | — |

A person deletes things in the web UI, deliberately. See [ROLES.md](ROLES.md) for what each role's
agent may change in the files.

## 7. When something goes wrong

| You see | Fix |
|---|---|
| `az (Azure CLI) not installed` after installing it | open a new terminal (restart VS Code): the install changed PATH |
| `az devops default organisation is 'unset'` | answer yes, or run the `az devops configure` line it prints |
| `ado_org is empty in aidlc.yaml` | ask the tech lead to set `ado_org` (and `ado_project`) in `aidlc.yaml` |
| `GITHUB_TOKEN is not set` | sign in with `gh` first, then run `aidlc connect` again and answer yes |
| `no MCP config with the tracker server` | the tech lead runs `aidlc init` again (it adds what is missing) and commits |
| Claude Code on Windows: Azure DevOps MCP does not start | run `aidlc connect` in the project and answer yes to the `cmd /c` override |
| The agent says a board action was refused | deletions are always refused; for anything else, answer the approval prompt |

## 8. By hand

These are the same steps `aidlc connect` takes, if you prefer to run them yourself.

| You need | Install (Windows / macOS) | Sign in, with your own account |
|---|---|---|
| git push / pull | Git for Windows (includes Git Credential Manager) / `brew install git` | happens on your first `git push`: a browser window opens |
| Azure DevOps by CLI | `winget install -e --id Microsoft.AzureCLI` / `brew install azure-cli`, then `az extension add --name azure-devops` | `az login`, then `az devops configure --defaults organization=<ado_org> project="<ado_project>"` |
| GitHub by CLI | `winget install -e --id GitHub.cli` / `brew install gh` | `gh auth login --web` |
| GitLab by CLI | `winget install -e --id GLab.GLab` / `brew install glab` | `glab auth login` |
| Azure DevOps by MCP | Node.js 20+ (`winget install -e --id OpenJS.NodeJS.LTS`) | inside the agent (table in §2) |
| GitHub by MCP | the GitHub CLI (above) | `export GITHUB_TOKEN=$(gh auth token)` in `~/.bashrc`, or on Windows `setx GITHUB_TOKEN (gh auth token)` |
| GitLab by MCP | nothing | inside the agent |

Windows + Claude Code + Azure DevOps MCP:
`claude mcp add --scope local azure-devops -- cmd /c npx -y @azure-devops/mcp <org>`
