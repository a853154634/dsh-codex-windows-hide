# dsh-codex-windows-hide — release automation
# Usage: make <target>
# Requires: npm, git, gh (GitHub CLI)

.PHONY: help install build lint test clean tag release publish dev

# Default target
help:
	@echo "Targets:"
	@echo "  install   - npm ci (restore dev deps)"
	@echo "  build     - tsc compile to lib/"
	@echo "  lint      - tsc --noEmit (type-check only)"
	@echo "  test      - smoke test built module"
	@echo "  clean     - rm -rf lib node_modules package-lock.json"
	@echo "  dev       - install + build (local dev cycle)"
	@echo ""
	@echo "Release targets (need gh auth):"
	@echo "  tag v=X.Y.Z     - create annotated tag vX.Y.Z"
	@echo "  release v=X.Y.Z - create GitHub Release from tag"
	@echo "  publish v=X.Y.Z - tag + push + release (all-in-one)"
	@echo ""
	@echo "Example:"
	@echo "  make publish v=0.1.1"

# ---- Development ----

install: package-lock.json
package-lock.json: package.json
	npm ci

build: install
	npm run build

lint: install
	npx tsc --noEmit

test: build
	node -e "import('./lib/index.js').then(m=>{console.log('exports:',Object.keys(m)); m.apply(null,{enabled:true,targetCommands:['codex']}); console.log('patch applied OK');})"

clean:
	rm -rf lib node_modules package-lock.json

dev: install build

# ---- Release ----

# Create annotated tag locally
# Usage: make tag v=0.1.1
tag:
	@test -n "$(v)" || (echo "Usage: make tag v=X.Y.Z"; exit 1)
	git diff --quiet || (echo "Working tree not clean; commit or stash first"; exit 1)
	@echo "Updating package.json version to $(v)..."
	npm version $(v) --no-git-tag-version
	git add package.json package-lock.json
	git commit -m "chore: release v$(v)"
	git tag -a v$(v) -m "v$(v)"
	@echo "Tag v$(v) created. Push with: git push origin main --tags"

# Create GitHub Release from existing tag (uses GitHub's auto-generated notes)
# Usage: make release v=0.1.1
release:
	@test -n "$(v)" || (echo "Usage: make release v=X.Y.Z"; exit 1)
	gh release create v$(v) --title "v$(v)" --generate-notes

# Preview GitHub auto-generated release notes (without creating release)
# Usage: make changelog [v=0.1.1]
changelog:
	@PREV_TAG=$$(git describe --tags --abbrev=0 HEAD^ 2>/dev/null || git rev-list --max-parents=0 HEAD); \
	if [ -n "$(v)" ]; then PREV_TAG="$(v)"; fi; \
	CHANGELOG=$$(git log --pretty=format:'- %s (%an)' $$PREV_TAG..HEAD); \
	echo "## GitHub Auto-Generated Release Notes Preview (since $$PREV_TAG)"; \
	echo ""; \
	if [ -n "$$CHANGELOG" ]; then echo "$$CHANGELOG"; else echo "(no commits since $$PREV_TAG)"; fi

# All-in-one: tag + push + release
# Usage: make publish v=0.1.1
publish:
	@test -n "$(v)" || (echo "Usage: make publish v=X.Y.Z"; exit 1)
	$(MAKE) tag v=$(v)
	git push origin main --tags
	$(MAKE) release v=$(v)
	@echo "Published v$(v). DSH install: github:a853154634/dsh-codex-windows-hide#v$(v)"

# ---- Helpers ----

# Quick smoke test without reinstall
smoke: build
	node -e "import('./lib/index.js').then(m=>m.apply(null,{enabled:true,targetCommands:['codex','claude']})) && console.log('OK')"

# Verify built lib/ exists and exports expected symbols
verify: build
	@test -f lib/index.js && test -f lib/index.d.ts || (echo "Missing build output"; exit 1)
	node -e "import('./lib/index.js').then(m=>{ if(!m.apply||!m.name) throw Error('missing exports'); console.log('verify OK:', m.name); })"