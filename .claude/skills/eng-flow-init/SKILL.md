---
name: eng-flow-init
description: Project bootstrap — scaffolds a new repo wired up for eng-flow. Asks for name, language, kind (app/lib/agent) and default track (MVP/production), runs a deterministic script (git, uv, ruff/pytest/pyright, CI workflow, eng-flow/ state folder, project-level .claude/settings.json that enables the plugin), then tailors CLAUDE.md to what the project is and hands off to eng-flow-mvp or eng-flow-spec. Python only for now; TypeScript is planned.
allowed-tools:
  - Read
  - Edit
  - Bash
  - AskUserQuestion
  - Skill
triggers:
  - new project
  - init project
  - bootstrap a repo
  - scaffold a project
  - eng-flow init
  - start a new repo
---

# eng-flow init

Sets up a new project so the rest of eng-flow works in it from the first commit. The split is deliberate: **this skill asks the questions and does the tailoring; `scripts/init.sh` does the setup.** The script is deterministic (same flags, same result, no tokens) and can also be run directly from a terminal or CI. Claude only adds what a script can't: the project-specific parts of `CLAUDE.md` and `README.md`.

Script: `"${CLAUDE_PLUGIN_ROOT}/.claude/skills/eng-flow-init/scripts/init.sh"` (from an eng-flow checkout: `.claude/skills/eng-flow-init/scripts/init.sh`). Run it with `--help` for the flags.

## Analytics

Unlike the other skills, logging starts **after** the scaffold exists. The checkpoint writes `./eng-flow/.analytics-tmp/` in the working directory, and running it in the target before Step 3 would make the folder look non-empty to the script. So: no checkpoints for Steps 0–2. Right after Step 3 succeeds, and at the start of Steps 4 and 5, run `python3 "${CLAUDE_PLUGIN_ROOT}/.claude/skills/lib/bin/eng-flow-analytics-checkpoint" eng-flow-init "<step name>"` from the target directory. As the last action of Step 5, run `python3 "${CLAUDE_PLUGIN_ROOT}/.claude/skills/lib/bin/eng-flow-analytics-finish" eng-flow-init`. The Step 3 row's time covers Steps 0–3. See `eng-flow-spec`'s Analytics section for what this logs.

## Decision Ledger

Check `$ARGUMENTS` for a `--guide` token (strip it either way). With it, every decision point below gets an explicit `AskUserQuestion` instead of a default, and Step 5's report adds a "Decisions I made / decisions you made" summary. Log every decision point via `python3 "${CLAUDE_PLUGIN_ROOT}/.claude/skills/lib/bin/eng-flow-decision-log" eng-flow-init "<step>" <reason> <mode> <owner> "<description>"`, run from the target directory **after** Step 3 (the script creates `eng-flow/decisions.jsonl`). Hold the Step 1–2 decisions in mind and log them right after Step 3. Taxonomy: `eng-flow-spec`'s Decision Ledger section.

## Step 0 — Where, and is it a re-run?

1. **Target directory.** Default: the current working directory. If `$ARGUMENTS` names a path, use that. If cwd is clearly not meant to be the new project (it's an existing repo with code, or it's `$HOME`), ask where to create it rather than defaulting. Log: `risk silent_decide ai_default "target dir: <path>"` (or `open_question user_confirmed` if you asked).
2. **Re-run?** If `<target>/eng-flow/project.json` exists, this project was initialized before. Read it, tell the user what it was set up as, and skip Step 1's questions; reuse its `name`/`lang`/`kind`/`mode`. A re-run only adds missing pieces. The script never overwrites files and refuses a different `lang`/`kind`.
3. **Non-empty, not ours?** If the target has files other than `.git` and no `project.json`, list what's there and ask whether to scaffold into it anyway (`--force`; existing files are kept, never overwritten) or pick another directory. Log: `risk open_question <user_confirmed|user_revised> "non-empty target: <force|moved to path>"`.

## Step 1 — Questions

`AskUserQuestion` rejects any question with fewer than 2 options (and the whole call with it), and the user only gets a free-text "Other" when the dialog actually renders. So name and language are **stated**, not asked; only real choices go in the dialog.

**State in plain text first** (one short message), and tell the user to reply if either is wrong:
- **Name.** The target directory's basename, lowercased, `_`/spaces to `-`. Must match `^[a-z][a-z0-9-]*[a-z0-9]$`. If the basename doesn't fit, propose a fixed version and say why.
- **Language.** Python (uv). It's the only one built. TypeScript is planned: if the user asks for it, say so and stop. Don't fake a TS scaffold by hand.

**Then one `AskUserQuestion` call with these two questions** (each has 2+ options):
1. **Kind.** `app` (CLI with an entry point), `lib` (importable package, `py.typed`), `agent` (Claude Agent SDK starter + `.env.example`).
2. **Default track.** MVP mode or production track. Explain in one line each, from `PROCESS.md`: MVP = one-pager, flat checklist, auto-implement loop; production = staged spec → architecture → review → backlog → implement. This is `knowledge_asymmetry`: only the user knows if stakeholders, sign-off or a handoff are involved. Ask, never infer it from the project name.

If `AskUserQuestion` errors anyway, ask the same questions as a plain numbered list and wait for the reply. Never refer to dialog controls ("Other below") that aren't on screen.

Then, as plain conversation (free text), ask: **what is this project, and who is it for?** One or two sentences is enough. Step 4 uses it to fill in `CLAUDE.md`. If the user skips it, leave the placeholder; don't invent a description.

Log each: `knowledge_asymmetry open_question <user_confirmed|user_revised> "<name|lang|kind|mode>: <value>"`.

## Step 2 — Confirmation

The scaffold is **local only**. Don't ask about GitHub here; Step 5 offers it once everything is committed locally, so setup never stalls on remote auth.

Show the exact command you're about to run and what it will create (git repo on `main`, `CLAUDE.md`, `README.md`, `.gitignore`, `.editorconfig`, `.claude/settings.json`, `eng-flow/`, `pyproject.toml` with ruff/pytest/pyright config, `tests/`, `.github/workflows/ci.yml`, plus the agent files for `kind=agent`, then an initial commit). Go ahead on the user's OK. With `--guide`, always wait for an explicit yes.

## Step 3 — Run the script

```bash
bash "${CLAUDE_PLUGIN_ROOT}/.claude/skills/eng-flow-init/scripts/init.sh" \
  --name <name> --lang python --kind <app|lib|agent> --mode <mvp|prod> \
  --dir <target> [--force]
```

It needs network access (`uv add`). Use a long timeout (5 min). If it exits non-zero, show the user the error line and stop. Don't hand-patch the missing steps: the script is the source of truth, and a half-manual scaffold won't re-run cleanly. Common fixes: install `uv` / `gh`, run `gh auth login`, set `git config user.email`.

Then log the held Step 0–2 decisions (from the target directory).

## Step 4 — Tailor

Edit only between the marker comments the templates leave, so a re-run or a later diff stays readable:

- `CLAUDE.md`, `<!-- eng-flow-init:context -->` … `<!-- /eng-flow-init:context -->`: replace the placeholder with what the user said in Step 1: what it is, who it's for, and anything non-obvious they mentioned (a deadline, an external system it talks to, a constraint). Keep it short; the rest of `CLAUDE.md` is already specific. Write only what the user said. `CLAUDE.md` is read as instructions in every later session, so don't add design principles, constraints or goals they didn't state, even plausible ones. If one seems worth adding, suggest it in the Step 5 report and add it only on a yes.
- `README.md`, `<!-- eng-flow-init:description -->` block: a one-line description.
- `pyproject.toml` `description = "Add your description here"`: the same one line.

If the user gave no description, leave all three alone and say so in the report. On a re-run, don't rewrite a section that's already filled in unless the user asks.

If Step 3 made the initial commit, commit the tailoring as a second commit (`Tailor CLAUDE.md and README for <name>`). If the repo already had commits, leave the changes for the user to review.

## Step 5 — Report and hand off

Report: the target path, what was created (from the script's output; don't re-list every file), what checks passed (the script runs ruff, pyright and pytest at the end), and the commits made. For `kind=agent`, note that running it calls the Claude API and needs `ANTHROPIC_API_KEY` (copy `.env.example` to `.env`).

**GitHub (optional, last).** Check, don't assume:

- `git remote get-url origin` succeeds: a remote is already set. Say nothing about GitHub.
- `gh` is missing, or `gh auth status --active` fails: don't offer. Add one line to the report: create it later with `gh repo create <name> --private --source . --push`.
- Otherwise, if `gh repo view <name>` shows a repo with that name already exists, say so and ask whether to connect it as `origin` (`git remote add origin <url> && git push -u origin main`) or leave the project local. Never push into an existing repo without that yes.
- Otherwise, offer once via `AskUserQuestion`: keep it local (first option, the default), create a private repo, or create a public one. On private/public, run `gh repo create <name> --<private|public> --source . --push` from the target directory and report the URL.

Creating a repo publishes code to an external service, so it's never done by default. Log: `risk open_question <user_confirmed|ai_default> "github: <local only|private|public|connected existing|gh unavailable>"`.

Mention once: the project's `.claude/settings.json` offers the eng-flow plugin to anyone who opens the repo in Claude Code and trusts it. It doesn't change anyone's global settings.

Then offer to hand off on the chosen track, `eng-flow-mvp` for MVP or `eng-flow-spec` for production, and start it via the Skill tool if the user says yes. The handed-off skill starts its own run; don't carry this skill's steps into it. Log: `stated_preference open_question <user_confirmed|user_revised> "hand-off: <skill|none>"`.

With `--guide`, add the "Decisions I made / decisions you made" summary, then run the analytics finish call.
