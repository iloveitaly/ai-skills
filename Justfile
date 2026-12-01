# Justfile for generating and updating skills

set quiet

skills_dir := home_directory() / ".agents/skills"

# List all available recipes
default:
    @just --list

# Update skills in this repo from installed copies in ~/.agents/skills
[script]
pull:
    updated=0
    for dest in skills/*/; do
        [ -d "$dest" ] || continue
        name=$(basename "$dest")
        src={{quote(skills_dir)}}/"$name"
        if [ ! -d "$src" ]; then
            echo "Skipping $name (not installed in {{skills_dir}})"
            continue
        fi
        if [ "$(cd "$src" && pwd -P)" = "$(cd "$dest" && pwd -P)" ]; then
            echo "Skipping $name (symlinked to repo)"
            continue
        fi
        changes=$(rsync -rlpci --delete --exclude='.DS_Store' "$src/" "$dest")
        if [ -n "$changes" ]; then
            echo "Updated $name"
            updated=$((updated + 1))
        fi
    done
    if [ "$updated" -eq 0 ]; then
        echo "All installed skills are up to date."
    fi

# Update the justfile skill using the Python script
generate:
    uv run scripts/update_just_skill.py

# Sync repository metadata from metadata.json
github_repo_set_metadata:
    gh repo edit \
      --description "$(jq -r '.description' metadata.json)" \
      --homepage "$(jq -r '.homepage' metadata.json)" \
      --add-topic "$(jq -r '.keywords | join(",")' metadata.json)"
