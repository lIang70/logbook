# Markdown notes: formatting + convention checks, and the published site.
# Four tools with distinct jobs:
#   - prettier owns *formatting*: the notes (**/*.md) plus the site code and
#     config (css / html / js / json / yml) and the CI workflow. It runs through
#     npx at a pinned version, so no package.json or node_modules is committed
#     and the output cannot drift with a version bump.
#   - ruff owns *Python*: formatting and lint for scripts/ and web/, pinned
#     through uvx for the same reason (no dev-requirements file to drift).
#   - scripts/format.py owns *repo policy* (fence language tags, no `---`, no
#     emoji, relative links must resolve, no heading jumps). Prettier has no
#     notion of any of these, which is why both still run.
#   - scripts/check_diagrams.py owns *diagram geometry*: inside a ```text fence
#     a CJK character is two columns wide and prettier never touches fence
#     contents, so box art needs its own gate. Report-only; art is not
#     auto-fixable.
#
# Targets: `fmt` / `fmt-check` are the two formatters alone, `lint` is policy
# plus `ruff check`, and `format` / `check` are the union. CI runs the two
# halves as separate steps.
#
# The site targets are a thin wrapper over web/build.py (Zensical), and all
# web code/config lives under web/.

PYTHON ?= python3
FORMAT := scripts/format.py
DIAGRAMS := scripts/check_diagrams.py
PRETTIER := npx --yes prettier@3.9.10
RUFF := uvx ruff@0.17.2
# Notes + every file prettier can parse in the site and CI layer. Order does not
# matter; braces keep the second pass out of the notes tree.
PRETTIER_GLOBS := "**/*.md" "web/**/*.{css,html,js,json,yml}" ".github/**/*.{yml,yaml}" ".prettierrc.json"

.DEFAULT_GOAL := help
.PHONY: help fmt fmt-check lint format format-check format-strict check stats site site-check serve clean

help: ## list targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %-16s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

fmt: ## rewrite formatting only: prettier (notes + site) and ruff (scripts/web)
	@$(PRETTIER) --write --log-level warn $(PRETTIER_GLOBS)
	@$(RUFF) format --quiet scripts web

fmt-check: ## report only; exit 1 on formatter drift (prettier / ruff)
	@$(PRETTIER) --check $(PRETTIER_GLOBS) || { echo "  -> run: make fmt"; exit 1; }
	@$(RUFF) format --check --quiet scripts web || { echo "  -> run: make fmt"; exit 1; }

lint: ## report only; repo policy (fences/links/headings/diagrams) + ruff check
	@$(RUFF) check --quiet scripts web
	@$(PYTHON) $(FORMAT) --check
	@$(PYTHON) $(DIAGRAMS)

format: fmt ## fix formatting, then whitespace / fence policy
	@$(PYTHON) $(FORMAT) --quiet

format-check: fmt-check lint ## report only; the full gate (fmt + policy)

format-strict: ## report only; warnings (emoji, `---`, heading jumps) also fail
	@$(PYTHON) $(FORMAT) --check --strict

check: format-check ## alias for format-check

stats: ## note count per area, to keep the README header honest
	@$(PYTHON) web/build.py --stats

# ── published site (all web code lives in web/) ──

site-src: ## install/refresh the site toolchain into web/.venv
	@test -d web/.venv || $(PYTHON) -m venv web/.venv
	@web/.venv/bin/pip install -q -r web/requirements.txt

site: site-src ## build the static site into web/.build/site
	@web/.venv/bin/python web/build.py

site-check: site-src ## build with --strict: fails on broken links / bad anchors
	@web/.venv/bin/python web/build.py --strict

serve: site-src ## live preview on http://127.0.0.1:8000
	@web/.venv/bin/python web/build.py --serve

clean: ## drop build output
	@rm -rf web/.build
