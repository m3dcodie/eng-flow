# Proposal — enforcing coding style

**Status:** proposal, not decided. Parked 2026-10-29 to revisit.
**Compiled:** 2026-10-29
**Scope:** how eng-flow can enforce coding style, starting from ECC's `rules/coding-style.md` (`../everything-claude-code/rules/`).

---

## Bottom line

Coding style is only enforced when a tool checks it, so eng-flow should choose, run and gate a linter and formatter rather than ship style rules as text.

---

## Context

- **Plugins can't ship rules.** The plugin manifest has no rules component. A `CLAUDE.md` at the plugin root isn't loaded, and the docs say instructions for Claude's context belong in a skill ([plugin manifest reference](https://code.claude.com/docs/en/plugins-reference)).
- **ECC ships its rules by hand-copy.** Its README tells users to copy `rules/*.md` into `~/.claude/rules/`.
- **eng-flow's gap today.** `eng-flow-implement` Step 5 and `eng-flow-mvp` item 3 run lint only "if the stack has them". A project with no lint config gets no checks, and nothing says a lint failure blocks a commit.

---

## Proposal: five enforcement layers

The layers are listed strongest first. Layers 1, 2 and 4 fit the staged design; layer 3 also covers plain conversation.

| # | Layer | Where it lives | What it enforces |
| --- | --- | --- | --- |
| 1 | Lint and formatter config | `eng-flow-architecture` (Stage 3), next to the tech-stack choice | Stage 3 picks the linter and formatter for the chosen stack and turns the agreed thresholds into lint rules |
| 2 | `eng-flow/coding-standards.md` | Project level, the same pattern as `security-policy.md` | Thresholds plus the lint and format commands, created once and reused across specs |
| 3 | PostToolUse hook on `Write\|Edit` | `hooks/hooks.json` in the plugin | Runs the standards file's commands on each edited file. Exit code 2 sends the error back to Claude. Does nothing without a standards file. Honours `ENG_FLOW_NO_HOOKS=1` |
| 4 | Stage gates | Implement / MVP, code review (Stage 6), ship (Stage 8) | Implement and MVP: lint must pass before the commit. Code review: checks what lint can't (naming, cohesion, organising by feature). Ship: runs lint again after merging the base branch |
| 5 | Backstop outside Claude | Pre-commit hook or CI lint job | Catches edits made by humans and other tools. Offered at Stage 3, never installed silently |

---

## Mapping the style rules to lint rules

Most of ECC's `coding-style.md` checklist becomes lint config. ESLint is shown as an example; Python (ruff) and Go (golangci-lint) have equivalents that Stage 3 would pick for the chosen stack.

| ECC rule | ESLint rule | Lint can check it? |
| --- | --- | --- |
| Files under 800 lines | `max-lines: 800` | Yes |
| Functions under 50 lines | `max-lines-per-function: 50` | Yes |
| Nesting no deeper than 4 levels | `max-depth: 4` | Yes |
| No console.log | `no-console` | Yes |
| No mutation | `prefer-const` + `eslint-plugin-functional` | Partly |
| No hardcoded values | `no-magic-numbers` | Partly |
| Readable, well-named code | none | No: code review (Stage 6) |
| Organise by feature, not by type | none | No: code review (Stage 6) |
| Proper error handling | none | No: code review (Stage 6) |

---

## ECC rules not to copy as written

- **They point at agents eng-flow doesn't have.** `planner`, `tdd-guide`, `code-reviewer`, `build-error-resolver` and others live in `~/.claude/agents/`.
- **Some are JS/TS-only.** zod, Prettier, tsc, React hooks and the immutability examples don't fit a tool-agnostic process.
- **Some clash with eng-flow's design.** "Immediate agent usage, no prompt needed" and "always run agents in parallel" work against the staged process and the rule to surface decisions rather than make them silently.
- **Some are out of date or depend on that author's setup.** The model advice still names Sonnet 4.5 and Haiku 4.5, and "Attribution disabled" relies on their personal settings.
- **"80% coverage, all three test types mandatory" is a team policy, not a default.** It's a `stated_preference`, so the user or team should decide it.

---

## Recommendation and open decisions

Implement layers 1, 2 and 4 together. Add layer 3 if style should also be enforced outside skill runs, at the cost of a lint run after every edit.

Open decisions (all `stated_preference`, owner: user):

- [ ] Which layers to build: 1 + 2 + 4 only, or also 3 (the edit hook)?
- [ ] Default thresholds offered in `coding-standards.md`: ECC's numbers (800 / 50 / 4) or ask with no default?
- [ ] Should Stage 3 offer a pre-commit or CI backstop (layer 5)?
