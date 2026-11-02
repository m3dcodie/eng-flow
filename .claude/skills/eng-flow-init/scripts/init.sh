#!/usr/bin/env bash
# eng-flow-init: scaffold a new project wired up for eng-flow.
#
# Usage:
#   init.sh --name NAME --lang python --kind app|lib|agent --mode mvp|prod
#           [--dir PATH] [--force] [--github private|public] [--no-commit]
#
#   --name     project name: lowercase letters, digits, dashes (e.g. my-tool)
#   --lang     python (typescript is planned, not built yet)
#   --kind     app (CLI entry point) | lib (importable package) | agent (Claude Agent SDK starter)
#   --mode     eng-flow default track: mvp | prod
#   --dir      where to scaffold (default: current directory; created if missing)
#   --force    allow a non-empty directory that eng-flow-init didn't create
#   --github   also create a GitHub repo with gh and push (publishes the code)
#   --no-commit  skip the initial commit
#
# Safe to re-run: existing files are never overwritten, each step checks
# whether it's already done, and a directory that eng-flow-init created before
# (eng-flow/project.json present) is accepted without --force.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES="$SCRIPT_DIR/../templates"
RENDER="$SCRIPT_DIR/render.py"

die() { echo "eng-flow-init: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }
usage() { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

NAME="" LANG_="" KIND="" MODE="" DIR="." FORCE=0 GITHUB="" COMMIT=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="${2:-}"; shift 2 ;;
    --lang) LANG_="${2:-}"; shift 2 ;;
    --kind) KIND="${2:-}"; shift 2 ;;
    --mode) MODE="${2:-}"; shift 2 ;;
    --dir) DIR="${2:-}"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --github) GITHUB="${2:-}"; shift 2 ;;
    --no-commit) COMMIT=0; shift ;;
    -h|--help) usage 0 ;;
    *) echo "eng-flow-init: unknown argument: $1" >&2; usage 2 ;;
  esac
done

# ---------- validate arguments ----------
[[ -n "$NAME" && -n "$LANG_" && -n "$KIND" && -n "$MODE" ]] || { echo "eng-flow-init: --name, --lang, --kind and --mode are required" >&2; usage 2; }
[[ "$NAME" =~ ^[a-z][a-z0-9-]*[a-z0-9]$ ]] || die "--name must be lowercase letters, digits and dashes, starting with a letter (got '$NAME')"
case "$LANG_" in
  python) ;;
  ts|typescript) die "TypeScript isn't supported yet; only --lang python is built so far" ;;
  *) die "--lang must be python (got '$LANG_')" ;;
esac
case "$KIND" in app|lib|agent) ;; *) die "--kind must be app, lib or agent (got '$KIND')" ;; esac
case "$MODE" in mvp|prod) ;; *) die "--mode must be mvp or prod (got '$MODE')" ;; esac
case "$GITHUB" in ""|private|public) ;; *) die "--github must be private or public (got '$GITHUB')" ;; esac

PKG="${NAME//-/_}"
ENV_PREFIX="$(echo "$PKG" | tr '[:lower:]' '[:upper:]')"

# ---------- preflight: tools ----------
step "Checking tools"
missing=()
for tool in git python3 uv; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
if [[ -n "$GITHUB" ]]; then command -v gh >/dev/null 2>&1 || missing+=("gh"); fi
[[ ${#missing[@]} -eq 0 ]] || die "missing required tools: ${missing[*]} (uv: https://docs.astral.sh/uv/, gh: https://cli.github.com/)"
if [[ -n "$GITHUB" ]]; then gh auth status --active >/dev/null 2>&1 || die "gh's active account isn't logged in; run 'gh auth status' to see why, or 'gh auth login'"; fi
echo "  ok: git, python3, uv${GITHUB:+, gh}"

# ---------- preflight: target directory ----------
mkdir -p "$DIR"
DIR="$(cd "$DIR" && pwd)"
STAMP="$DIR/eng-flow/project.json"
if [[ -f "$STAMP" ]]; then
  prev="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("name",""), d.get("lang",""), d.get("kind",""))' "$STAMP")"
  [[ "$prev" == "$NAME $LANG_ $KIND" ]] || die "$DIR was initialized as '$prev' (name lang kind); refusing to re-run as '$NAME $LANG_ $KIND'"
  echo "  re-run: $DIR was initialized by eng-flow-init before; only missing pieces will be added"
else
  # Anything other than .git counts as content.
  if [[ -n "$(find "$DIR" -mindepth 1 -maxdepth 1 ! -name .git -print -quit)" ]]; then
    [[ $FORCE -eq 1 ]] || die "$DIR isn't empty. Pass --force to scaffold into it anyway (existing files are never overwritten)."
    echo "  --force: scaffolding into a non-empty directory; existing files are kept as they are"
  fi
fi

# ---------- render variables ----------
case "$MODE" in
  mvp) MODE_LABEL="MVP mode"; START_SKILL='`/eng-flow-mvp`' ;;
  prod) MODE_LABEL="production track"; START_SKILL='`/eng-flow-spec` (Stage 1)' ;;
esac
case "$KIND" in
  lib) RUN_CMD="uv run python -c \"import $PKG\"" ;;
  *) RUN_CMD="uv run $NAME" ;;
esac
CONVENTIONS="- Source lives in \`src/$PKG/\`, tests in \`tests/\` (pytest). Every behavior change comes with a test.
- Dependencies go through uv: \`uv add <pkg>\` / \`uv add --dev <pkg>\`. Commit \`uv.lock\`.
- Type hints everywhere; pyright runs in strict mode.
- Ruff owns formatting and import order. Don't hand-format."
if [[ "$KIND" == "agent" ]]; then
  CONVENTIONS+="
- The agent is built on the Claude Agent SDK (\`src/$PKG/agent.py\`). Default model: \`claude-opus-5-5\`, overridable with \`${ENV_PREFIX}_MODEL\`.
- Secrets come from the environment or a gitignored \`.env\` (template: \`.env.example\`). Never commit keys.
- Tools are read-only by default. Widening \`allowed_tools\` (Write, Edit, Bash) is a deliberate decision, not a default."
fi

VARS="$(mktemp)"
trap 'rm -f "$VARS"' EXIT
NAME="$NAME" PKG="$PKG" ENV_PREFIX="$ENV_PREFIX" KIND="$KIND" MODE="$MODE" MODE_LABEL="$MODE_LABEL" \
START_SKILL="$START_SKILL" RUN_CMD="$RUN_CMD" CONVENTIONS="$CONVENTIONS" \
python3 - "$VARS" <<'PY'
import json, os, sys
keys = ["NAME", "PKG", "ENV_PREFIX", "KIND", "MODE", "MODE_LABEL", "START_SKILL", "RUN_CMD", "CONVENTIONS"]
v = {k: os.environ[k] for k in keys}
v.update({
    "LANG_LABEL": "Python (uv)",
    "SYNC_CMD": "uv sync",
    "TEST_CMD": "uv run pytest",
    "LINT_CMD": "uv run ruff check .",
    "FORMAT_CMD": "uv run ruff format .",
    "TYPECHECK_CMD": "uv run pyright",
})
json.dump(v, open(sys.argv[1], "w"))
PY

cd "$DIR"

# append_once FILE MARKER FRAGMENT: append FRAGMENT to FILE unless MARKER is already in it.
append_once() {
  local file="$1" marker="$2" fragment="$3"
  if [[ -f "$file" ]] && grep -qF -- "$marker" "$file"; then
    echo "  skip      $file ($marker already present)"
  else
    cat "$fragment" >> "$file"
    echo "  append    $file ($marker)"
  fi
}

# ---------- layer 1: common ----------
step "Common setup"
if [[ -d .git ]]; then
  echo "  skip      git init (already a repository)"
else
  git init -q -b main
  echo "  create    git repository (branch main)"
fi
python3 "$RENDER" "$TEMPLATES/common" "$DIR" "$VARS"

# ---------- layer 2: python ----------
step "Python setup (uv)"
FRESH_UV=0
if [[ -f pyproject.toml ]]; then
  echo "  skip      uv init (pyproject.toml exists)"
else
  case "$KIND" in
    lib) uv init -q --lib --name "$NAME" --vcs none . ;;
    *) uv init -q --package --name "$NAME" --vcs none . ;;
  esac
  FRESH_UV=1
  echo "  create    pyproject.toml, src/$PKG/ (uv init --$([[ $KIND == lib ]] && echo lib || echo package))"
fi
append_once pyproject.toml "[tool.ruff]" "$TEMPLATES/fragments/python-pyproject.toml"
append_once .gitignore "# --- python (eng-flow-init) ---" "$TEMPLATES/fragments/python-gitignore"
python3 "$RENDER" "$TEMPLATES/python" "$DIR" "$VARS"
uv add -q --dev ruff pytest "pyright[nodejs]"
echo "  ok        dev deps: ruff, pytest, pyright"

# ---------- layer 3: agent ----------
if [[ "$KIND" == "agent" ]]; then
  step "Agent setup (Claude Agent SDK)"
  overwrite=()
  # uv's generated __init__.py is a hello-world stub; replace it only when uv
  # created it in this run, never a file the user may have edited.
  [[ $FRESH_UV -eq 1 ]] && overwrite=(--overwrite "src/$PKG/__init__.py")
  python3 "$RENDER" "$TEMPLATES/agent-python" "$DIR" "$VARS" ${overwrite[@]+"${overwrite[@]}"}
  uv add -q claude-agent-sdk python-dotenv
  echo "  ok        deps: claude-agent-sdk, python-dotenv"
fi

# ---------- stamp ----------
if [[ ! -f "$STAMP" ]]; then
  python3 - "$STAMP" "$NAME" "$LANG_" "$KIND" "$MODE" <<'PY'
import json, sys, time
path, name, lang, kind, mode = sys.argv[1:]
json.dump({"name": name, "lang": lang, "kind": kind, "mode": mode,
           "initialized_by": "eng-flow-init",
           "initialized_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())},
          open(path, "w"), indent=2)
open(path, "a").write("\n")
PY
  echo; echo "  create    eng-flow/project.json"
fi

# ---------- verify ----------
step "Verifying the scaffold"
uv run -q ruff format . >/dev/null
uv run -q ruff check . && echo "  ok        ruff"
uv run -q pyright >/dev/null && echo "  ok        pyright"
uv run -q pytest -q >/dev/null && echo "  ok        pytest"

# ---------- finish: commit ----------
step "Finishing"
if [[ $COMMIT -eq 0 ]]; then
  echo "  skip      commit (--no-commit)"
elif git rev-parse -q --verify HEAD >/dev/null; then
  echo "  skip      commit (repository already has commits; review and commit the changes yourself)"
else
  git add -A
  if git commit -q -m "Initial scaffold (eng-flow-init: $LANG_ $KIND, $MODE)"; then
    echo "  create    initial commit $(git rev-parse --short HEAD)"
  else
    echo "  warn      commit failed (is git user.name/user.email set?). Files are staged; commit them yourself."
  fi
fi

# ---------- finish: GitHub (opt-in only) ----------
if [[ -n "$GITHUB" ]]; then
  if git remote get-url origin >/dev/null 2>&1; then
    echo "  skip      gh repo create (remote 'origin' already set: $(git remote get-url origin))"
  elif ! git rev-parse -q --verify HEAD >/dev/null; then
    echo "  skip      gh repo create (nothing committed yet)"
  else
    gh repo create "$NAME" "--$GITHUB" --source . --push
  fi
fi

echo
echo "Done: $NAME ($LANG_ $KIND, eng-flow $MODE_LABEL) in $DIR"
