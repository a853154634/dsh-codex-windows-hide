# dsh-codex-windows-hide — release automation (justfile)
# Install: scoop install just  /  choco install just  /  cargo install just
# Run: just <recipe>

set shell := ["pwsh", "-c"]

# Default: show recipes
default:
    @just --list

# ---- Development ----

install:
    npm ci

build: install
    npm run build

lint: install
    npx tsc --noEmit

test: build
    node -e "import('./lib/index.js').then(m=>{console.log('exports:',Object.keys(m)); m.apply(null,{enabled:true,targetCommands:['codex']}); console.log('patch applied OK');})"

clean:
    Remove-Item -Recurse -Force lib, node_modules, package-lock.json -ErrorAction SilentlyContinue

dev: install build

# ---- Release ----

# Create annotated tag locally
# Usage: just tag v=0.1.1
tag v:
    test -n "$(v)" || (echo "Usage: just tag v=X.Y.Z"; exit 1)
    git diff --quiet || (echo "Working tree not clean; commit or stash first"; exit 1)
    echo "Updating package.json version to $(v)..."
    npm version $(v) --no-git-tag-version
    git add package.json package-lock.json
    git commit -m "chore: release v$(v)"
    git tag -a v$(v) -m "v$(v)"
    echo "Tag v$(v) created. Push with: git push origin main --tags"

# Create GitHub Release from existing tag (uses GitHub's auto-generated notes)
# Usage: just release v=0.1.1
release v:
    test -n "$(v)" || (echo "Usage: just release v=X.Y.Z"; exit 1)
    gh release create v$(v) --title "v$(v)" --generate-notes

# Preview GitHub auto-generated release notes (without creating release)
# Usage: just changelog [v=0.1.1]  (optional v to compare against specific tag)
changelog v := ""
changelog:
    $prevTag = git describe --tags --abbrev=0 HEAD^ 2>$null || git rev-list --max-parents=0 HEAD
    if ("$(v)" -ne "") { $prevTag = "$(v)" }
    $changelog = git log --pretty=format:'- %s (%an)' $prevTag..HEAD
    echo "## GitHub Auto-Generated Release Notes Preview (since $prevTag)"
    echo ""
    if ($changelog) {
        $changelog
    } else {
        echo "(no commits since $prevTag)"
    }

# All-in-one: tag + push + release
# Usage: just publish v=0.1.1
publish v:
    test -n "$(v)" || (echo "Usage: just publish v=X.Y.Z"; exit 1)
    just tag v=$(v)
    git push origin main --tags
    just release v=$(v)
    echo "Published v$(v). DSH install: github:a853154634/dsh-codex-windows-hide#v$(v)"

# ---- Helpers ----

# Quick smoke test without reinstall
smoke: build
    node -e "import('./lib/index.js').then(m=>m.apply(null,{enabled:true,targetCommands:['codex','claude']})) && console.log('OK')"

# Verify built lib/ exists and exports expected symbols
verify: build
    test -f lib/index.js && test -f lib/index.d.ts || (echo "Missing build output"; exit 1)
    node -e "import('./lib/index.js').then(m=>{ if(!m.apply||!m.name) throw Error('missing exports'); console.log('verify OK:', m.name); })"