---
name: github-repo-setup
description: Scaffold and configure standardized GitHub repository settings—metadata.json, default-branch force-push protection rulesets, squash-only merge enforcement, GitHub Actions workflow permissions, .github/PULL_REQUEST_TEMPLATE.md, and Justfile github_* management recipes (github_setup, github_repo_set_metadata, github_enforce_squash_merge, github_ruleset_protect_*, github_repo_permissions_create, github_last_build_failure, github_rerun_failed). Use whenever adding GitHub repo configuration, setting up metadata.json, protecting main/master from force pushes, enforcing squash merges, adding a PR template, or copying/updating Justfile GitHub recipes in any repository—even if the user only asks to "add GitHub stuff", "set up repo metadata", or "configure branch protection".
---

# GitHub Repo Setup

Add standardized, idempotent GitHub repository configuration to a new or existing repository: repository metadata (`metadata.json` or `pyproject.toml`), `.github/PULL_REQUEST_TEMPLATE.md`, and `Justfile` recipes to manage branch protection, squash merges, Actions permissions, metadata sync, and CI debugging via `gh` and `jq`.

Bundled templates live in `assets/`:
- [assets/metadata.json](assets/metadata.json) — starter schema for repository metadata
- [assets/github.just](assets/github.just) — full set of `github_*` Justfile recipes
- [assets/PULL_REQUEST_TEMPLATE.md](assets/PULL_REQUEST_TEMPLATE.md) — conventional-commit PR template

## 1. Inspect the target repository

Before creating or editing files, gather repository facts with read-only commands so every generated value matches the real repo:

```bash
git remote -v
git branch --show-current
gh repo view --json nameWithOwner,url,defaultBranchRef,description,homepageUrl,repositoryTopics 2>/dev/null || true
```

Check what already exists in the repo root:
- **Default branch**: Determine whether the repo uses `master`, `main`, or another default branch (`defaultBranchRef.name`, falling back to `git symbolic-ref --short refs/remotes/origin/HEAD` or `git branch --show-current`). Never blindly hardcode `master` on a `main` repo—a ruleset targeting `refs/heads/master` will silently leave `main` unprotected.
- **Metadata source**: Check for an existing `metadata.json` or `pyproject.toml` with `[project]` (`description`, `urls.Repository`, `keywords`).
  - Use `metadata.json` + `jq` for non-Python repos, template repos (where `pyproject.toml` is a `.jinja` file), or whenever the user asks for `metadata.json`.
  - Keep `pyproject.toml` + `yq` only when the repo is a Python package that already maintains `[project]` metadata in `pyproject.toml` and does not use `metadata.json`.
- **Existing `Justfile` / `justfile`**: Check whether one already exists and inspect its `set shell`, `set script-interpreter`, `default` recipe, and any existing `github_*` recipes.
- **Existing PR template**: Check for `.github/PULL_REQUEST_TEMPLATE.md` (or case variants / `.github/PULL_REQUEST_TEMPLATE/`). Preserve existing templates unless the user asks to replace them.
- **Project summary**: Skim `README.md` (and manifest files like `package.json`, `Cargo.toml`, `pyproject.toml`, or top-level folders) to write an accurate `description` and topic `keywords`.

## 2. Create or update `metadata.json`

When using `metadata.json`, start from [assets/metadata.json](assets/metadata.json) and populate:

- `description`: Concise one-sentence summary of the repository (under 350 characters).
- `homepage`: Repository URL (`https://github.com/<owner>/<repo>`) or dedicated documentation site URL if the repo already has one.
- `keywords`: 5–9 accurate GitHub topics. Follow GitHub topic rules so `gh repo edit --add-topic` never rejects them: lowercase alphanumeric and hyphens only (`^[a-z0-9][a-z0-9-]*$`), no dots (`.`), underscores, or spaces.

If `metadata.json` already exists, preserve intentional values and update only missing or requested fields.

## 3. Add or merge `Justfile` GitHub recipes

Use [assets/github.just](assets/github.just) as the source of truth.

### New `Justfile`
Copy [assets/github.just](assets/github.just) to the repo root as `Justfile`, keeping:
- `set shell := ["zsh", "-euo", "pipefail", "-c"]` and `set script-interpreter := ["zsh", "-euo", "pipefail"]`
- `export GH_PAGER := "cat"` (prevents `gh` commands from hanging on an interactive pager in scripts or agent sessions)
- The `default` recipe (`@just --list --justfile {{justfile()}}`) as the first recipe so running bare `just` lists recipes instead of mutating GitHub settings.

### Merging into an existing `Justfile`
- Preserve existing `set ...` directives, variables, `default` recipe, and unrelated recipes.
- Add `export GH_PAGER := "cat"` near the top if not already present.
- Append the `github_*` recipes (or update existing `github_*` recipes in place without duplicating recipe names).
- Because the recipes in [assets/github.just](assets/github.just) avoid bash/zsh-only syntax (`[[`, `<<<`), they work both with `zsh -euo pipefail` and with `just`'s default `sh` interpreter.

### Adapt recipes to the repository
- **Default branch**: In [assets/github.just](assets/github.just), replace `master` with the repo's actual default branch in:
  - `GITHUB_PROTECT_<BRANCH>_RULESET` (variable name, ruleset `"name"`, and `"include": ["refs/heads/<branch>"]`)
  - `github_ruleset_protect_<branch>_delete` and `github_ruleset_protect_<branch>_create`
  - `github_setup` dependencies
- **Metadata recipe**:
  - Default (`metadata.json`): reads `.description`, `.homepage`, and `.keywords | join(",")` via `jq -r`.
  - Python package (`pyproject.toml` only): read `.project.description`, `.project.urls.Repository`, and `.project.keywords | join(",")` via `yq`.
- **Ruleset deletion**: Keep the `[script]` `if [ -z "$ruleset_id" ]` check in `github_ruleset_protect_<branch>_delete` so re-running `create` cleanly replaces an existing ruleset with the same name.
- **CI helper recipes**: Keep `github_last_build_failure` and `github_rerun_failed` unless the user asks to omit CI workflow helpers.

## 4. Add `.github/PULL_REQUEST_TEMPLATE.md`

If the repository does not already have a PR template, copy [assets/PULL_REQUEST_TEMPLATE.md](assets/PULL_REQUEST_TEMPLATE.md) to `.github/PULL_REQUEST_TEMPLATE.md`.

Do not copy language-specific workflows or `dependabot.yml` ecosystems (such as `uv`) unless the target repository actually uses them and the user asks for them.

## 5. Validate locally without mutating remote state

Run read-only checks to confirm every file and recipe parses cleanly:

```bash
# If metadata.json is used
jq -e '{description, homepage, topics: (.keywords | join(","))}' metadata.json

# Verify Justfile syntax, recipe descriptions, and expanded commands
just --list
just --dry-run github_setup

# If a GitHub remote is configured
just _github_repo
```

Check `just --list` output to verify every public recipe has a clean doc comment (remember `just` uses the comment line immediately above the recipe/attributes as the doc string).

## 6. Remote application & git safety

- **Do not run `just github_setup`** or any mutating `gh api` / `gh repo edit` recipe against GitHub unless the user explicitly asks to apply the configuration remotely. Instead, let the user know they can run `just github_setup` (or individual recipes) when ready.
- **Do not commit or push** unless the user explicitly asks.
- When the user *does* ask to apply `just github_setup`, run it and confirm the resulting repo settings (`gh repo view --json description,homepageUrl,repositoryTopics,squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed,deleteBranchOnMerge` and `gh api repos/<owner>/<repo>/rulesets`).
