# eng-flow

[![Latest Release](https://img.shields.io/github/v/release/m3dcodie/eng-flow)](https://github.com/m3dcodie/eng-flow/releases) — see [CHANGELOG.md](CHANGELOG.md) for release history.

A lightweight, tool-agnostic engineering process — from rapid MVP to production-grade — for one engineer or a shared team.

It's a playbook (`PROCESS.md`) plus a set of live Claude Code skills that implement it, distributed as a Claude Code plugin — install once, use in any project.

## The model

Two phases, one gate between them.

```
                    ┌─────────────┐
  new idea/feature  │   ROUTING   │
  ─────────────────>│  (Phase 0)  │
                    └──────┬──────┘
                           │
        ┌──────────────────┼──────────────────┐
        v                  v                  v
  not yet decided     stakeholder-        feature/story in
  (you decide)        greenlit            existing product
        │                  │                  │
        v                  │                  │
  idea validation           │                  │
  (trimmed forcing          │                  │
  questions)                │                  │
        │                  │                  │
        └────────┬─────────┘                  │
                 v                            │
           ┌───────────┐                       │
           │ MVP MODE  │<──────────────────────┘
           └─────┬─────┘
                 │
                 v
       graduation checklist met?
                 │ yes
                 v
         ┌───────────────┐
         │ PRODUCTION MODE│
         └───────┬────────┘
                 v
   1. Spec/BRD (pure requirements)
                 v
   2. Domain model
                 v
   3. Architecture
                 v
   3.5. Engineering Review
                 v
   3.6. UI/UX Design (only if the spec has UI journeys)
                 v
   4. Epics / Stories / Tasks
                 v
   5. Implementation (per task, on demand)
                 v
   6. Code Review (diff, before it ships)
                 v
   7. QA (browser-based, front-end only)
                 v
   8. Ship (gate check, merge, version, push, PR)
                 v
   9. Retro (capture learnings, feeds back into Stage 5)
                 v
  10. Analytics (on-demand rollup, read-only)
```

- **MVP mode** — move fast, autonomously, minimal ceremony. A spec if you have one; a one-page brief if you don't. A flat checklist, a ballpark estimate + go/no-go, then an auto-continuous implement loop that keeps committing until done or a hard stop. No mandated testing/security process beyond that.
- **Production mode** — entered deliberately, as a judgment call ("graduation gate" above), not a checklist artifact. Ten staged, non-overlapping stages: pure requirements → domain model → architecture → engineering review → UI design → epics/stories/tasks → implementation → code review → QA → ship → retro → analytics. Each stage only asks what it owns — requirements never touches tech stack, architecture never re-litigates requirements.

MVP mode and production mode are not a maturity ranking — they're a match to context. Route on what the work actually needs, not on ambition. See `PROCESS.md` for the full routing logic and what each stage does.

## Install

```
/plugin marketplace add m3dcodie/eng-flow
/plugin install eng-flow@m3dcodie-eng-flow
```

> **SSH errors?** The marketplace clones over SSH by default. If you don't have SSH keys set up
> on GitHub, use the full HTTPS URL instead: `/plugin marketplace add https://github.com/m3dcodie/eng-flow.git`.

The plugin bundles its own Playwright MCP server (`@playwright/mcp`, pinned version) via
`plugin.json`'s `mcpServers` field — it auto-starts when the plugin is enabled, so
browser-based skills (`eng-flow-browse`, `eng-flow-qa`) work out of the box with no separate
`claude mcp add` step.

It also registers one hook: after a context compaction or a resumed session, a read-only
script reminds Claude of unfinished eng-flow drafts, stories and MVP checklists in the
project, so a long interview stage isn't continued from a lossy summary. It prints nothing
in projects without an `eng-flow/` folder. Set `ENG_FLOW_NO_HOOKS=1` to turn it off. See
`PROCESS.md`, "Session hook".

It ships six subagents under `agents/`, which the skills call by name. Four do independent
passes: `eng-flow-adversarial-reviewer` and `eng-flow-security-reviewer` (code review),
`eng-flow-doc-reviewer` (architecture and domain-model review) and `eng-flow-repro-test-writer`
(bug-fix tests in implement). The three reviewers have no Write or Edit tool; the test writer can
write new files but not edit existing ones. Two keep bulky work out of the main context:
`eng-flow-qa-explorer` (QA's browser exploration, no Write/Edit/Bash) and
`eng-flow-mvp-item-builder` (one MVP checklist item per call). Pass `--inline` to `eng-flow-qa` or
`eng-flow-mvp` to run that work in the main conversation instead. They show up in the Agent tool as
`eng-flow:<name>`.
See `PROCESS.md`, "Plugin agents".

**Local / development** (no push required, edits take effect immediately):

```bash
git clone https://github.com/m3dcodie/eng-flow.git
claude --plugin-dir /path/to/eng-flow
```

Updating: `/plugin update` picks up new skill versions in every project that installed it — no
per-project copy or re-scaffold step.

## Starting a new project

`/eng-flow-init` scaffolds a new repo that's ready for eng-flow from its first commit. It asks for
a name, language, kind (`app`, `lib` or `agent`) and default track (MVP or production), then runs
`.claude/skills/eng-flow-init/scripts/init.sh`, which sets up git on `main`, uv with ruff, pytest
and pyright (strict), a GitHub Actions workflow, the `eng-flow/` state folder, and a project-level
`.claude/settings.json` that offers this plugin to anyone who opens the repo. For `agent`, it adds a
Claude Agent SDK starter and `.env.example`. Claude then fills in the project-specific part of
`CLAUDE.md` and offers to hand off to `eng-flow-mvp` or `eng-flow-spec`. Python only for now;
TypeScript is planned.

The script works without Claude too:

```bash
bash .claude/skills/eng-flow-init/scripts/init.sh --name my-tool --lang python --kind app --mode mvp
```

It refuses a non-empty directory unless you pass `--force`, never overwrites existing files, and is
safe to re-run. `gh repo create` runs only with `--github private|public`.

## Why this exists

This isn't a reinvention of existing SDLC tooling — see `docs/DECISIONS.md` for what was deliberately reused from prior art (gstack, agent-skills, a personal project's own battle-tested skills) versus what's genuinely new here and why.

## Layout

```
PROCESS.md                       # the playbook: routing + phase gate
.claude-plugin/
  plugin.json                    # plugin manifest — skills field points at .claude/skills/
  marketplace.json               # marketplace listing, installed via /plugin marketplace add
hooks/
  hooks.json                     # SessionStart (compact|resume) — in-progress work reminder
agents/                          # tool-restricted subagents the skills call by name
  eng-flow-adversarial-reviewer.md  # Stage 6 — blind diff review (read-only)
  eng-flow-security-reviewer.md     # Stage 6 — security audit of the diff (read-only)
  eng-flow-doc-reviewer.md          # Stages 2 and 3.5 — blind doc review (read-only)
  eng-flow-repro-test-writer.md     # Stage 5 — bug reproduction test (Write, no Edit)
  eng-flow-qa-explorer.md           # Stage 7 — browser exploration, returns findings only
  eng-flow-mvp-item-builder.md      # MVP mode — one checklist item: implement, test, commit
.claude/skills/
  eng-flow-init/                 # bootstrap — scaffold a new repo (script + templates)
  eng-flow-mvp/                  # MVP mode — one-pager, checklist, auto-implement loop, ship
  eng-flow-browse/               # utility — general-purpose visual verification (Playwright MCP)
  eng-flow-spec/                 # Stage 1 — requirements
  eng-flow-domain-model/         # Stage 2 — domain model
  eng-flow-architecture/         # Stage 3 — technical design
  eng-flow-eng-review/           # Stage 3.5 — architecture review
  eng-flow-ui-design/            # Stage 3.6 — UI/UX design
  eng-flow-epics-stories-tasks/  # Stage 4 — backlog
  eng-flow-implement/            # Stage 5 — implementation
  eng-flow-code-review/          # Stage 6 — code review
  eng-flow-qa/                   # Stage 7 — QA
  eng-flow-ship/                 # Stage 8 — ship
  eng-flow-retro/                # Stage 9 — retro
  eng-flow-analytics/            # Stage 10 — analytics rollup
docs/
  DECISIONS.md                   # design rationale, comparisons, external validation
CHANGELOG.md                     # release history
```
