# __NAME__

<!-- eng-flow-init:description -->
_One-line description goes here._
<!-- /eng-flow-init:description -->

## Development

| Task | Command |
|------|---------|
| Install deps | `__SYNC_CMD__` |
| Run | `__RUN_CMD__` |
| Test | `__TEST_CMD__` |
| Lint | `__LINT_CMD__` |
| Format | `__FORMAT_CMD__` |
| Type-check | `__TYPECHECK_CMD__` |

CI (`.github/workflows/ci.yml`) runs lint, type-check and tests on every push and pull request.

## Process

This project uses [eng-flow](https://github.com/m3dcodie/eng-flow). Opening it in Claude Code offers to install the plugin (see `.claude/settings.json`). Process state lives in `eng-flow/`.
