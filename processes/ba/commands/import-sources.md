---
description: Turn what the BA attaches (Word, Excel, PowerPoint, PDF, e-mails, meeting transcripts, notes) and any typed brief into numbered requirement sources (SRC-n) the BRD and PRD cite.
role: ba
next: write-brd requirements-from-code
phase: 1
argument-hint: "[files or folder] [\"typed brief\"]"
---

Register the raw material requirements will be written from. Each file and each typed brief
becomes a numbered **source** (`SRC-n`) with its extracted text, so that every requirement in the
BRD and PRD can say where it came from. A requirement that cites no source is either a fact
someone has not written down yet, or an invention — the plan check (`trace-check.sh --plan`)
flags both.

The extraction is done by a script, not by you: the same file always gives the same text,
whichever AI agent reads it.

---

## Step 1 — Collect the material

Ask the person what they have. Typical inputs:

| Input | Examples |
|---|---|
| Documents | business case, RFP, contract, regulation, existing spec (`.docx`, `.pdf`, `.md`) |
| Spreadsheets | requirement lists, fee tables, field mappings (`.xlsx`, `.csv`) |
| Slides | kickoff deck, sponsor presentation (`.pptx`) |
| Conversations | meeting transcripts (`.vtt`, `.srt`, `.txt`), e-mails (`.eml`), chat exports |
| Pictures | whiteboard photos, screenshots, mock-ups (`.png`, `.jpg`) |
| A typed brief | what the BA writes or pastes into this conversation |

Accept a folder too: list its files and confirm which to import. If something arrived as an
attachment in this conversation, save it to a file first (for example under
`<planning_dir>/sources/originals/`) so it can be registered.

## Step 2 — Register them

Read `aidlc.yaml` for `planning_dir`. Then run:

```sh
sh .aidlc/hooks/extract-text.sh --brief "<the typed brief, verbatim>" <file> <file> ...
```

Leave out `--brief` when there is no typed text. Keep the brief **verbatim** — do not tidy or
summarise it before registering; the source is what the person said.

The script writes `<planning_dir>/sources/SRC-<n>-<name>.md` per input and adds a row to
`<planning_dir>/sources/index.md`. A file already registered (same content) is not added twice.

## Step 3 — Deal with what could not be extracted

The script marks some inputs **not extracted**: images, PDFs where `pdftotext` is missing, legacy
`.doc`/`.xls`. For each:
- if you can read that format yourself (images, PDFs), open the original, and append a section
  `## Read by the agent` to its `SRC-n` file with what it contains — mark anything uncertain
  (handwriting, blurred numbers) as uncertain rather than guessing;
- otherwise ask the person to save it as `.docx` / `.xlsx` / text and register it again.

## Step 4 — Summarise each source

For each new source, tell the person in two lines: what it is, and what kind of requirements it
holds (objectives, rules, fees, NFRs, constraints…). Point out conflicts between sources now —
"SRC-2 says refunds within 30 days, the meeting (SRC-5) said 14" — they become open questions in
the BRD.

## Step 5 — Hand over

```
Next: write-brd - draft the BRD from SRC-1..SRC-n
```
