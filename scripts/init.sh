#!/usr/bin/env bash
# One-shot initialiser for a just-plug-template clone.
# Prompts for module metadata, replaces placeholders, renames MODULE.just,
# then removes itself so it never ships with the published module.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f MODULE.just ]; then
  echo "MODULE.just not found — has this script already been run?" >&2
  exit 1
fi

# Derive defaults from the git remote, if any.
remote_url=$(git remote get-url origin 2>/dev/null || true)
default_owner=""
default_repo=""
if [ -n "$remote_url" ]; then
  # Strip protocol, .git, then split owner/repo.
  trimmed=${remote_url#*github.com[:/]}
  trimmed=${trimmed%.git}
  default_owner=${trimmed%%/*}
  default_repo=${trimmed##*/}
fi
default_module=${default_repo#just-}
default_author=$(git config user.name 2>/dev/null || echo "")

prompt() {
  local var=$1 label=$2 default=$3 reply
  if [ -n "$default" ]; then
    read -r -p "$label [$default]: " reply
    reply=${reply:-$default}
  else
    read -r -p "$label: " reply
  fi
  printf -v "$var" '%s' "$reply"
}

prompt MODULE_NAME "Module name (used as filename and recipe namespace)" "$default_module"
prompt OWNER       "GitHub owner"                                       "$default_owner"
prompt REPO_NAME   "Repo name"                                          "$default_repo"
prompt DESCRIPTION "One-line description"                               ""
prompt AUTHOR      "Author (for LICENSE)"                               "$default_author"
YEAR=$(date +%Y)

if [ -z "$MODULE_NAME" ] || [ -z "$OWNER" ] || [ -z "$REPO_NAME" ] || [ -z "$AUTHOR" ]; then
  echo "module name, owner, repo name, and author are all required" >&2
  exit 1
fi

# Portable in-place sed: write to a temp file and move (no GNU/BSD -i bickering).
replace_in() {
  local file=$1
  local tmp
  tmp=$(mktemp)
  sed \
    -e "s|__MODULE_NAME__|${MODULE_NAME}|g" \
    -e "s|__OWNER__|${OWNER}|g" \
    -e "s|__REPO_NAME__|${REPO_NAME}|g" \
    -e "s|__DESCRIPTION__|${DESCRIPTION}|g" \
    -e "s|__AUTHOR__|${AUTHOR}|g" \
    -e "s|__YEAR__|${YEAR}|g" \
    "$file" > "$tmp"
  mv "$tmp" "$file"
}

replace_in README.md
replace_in LICENSE
replace_in MODULE.just
replace_in .github/workflows/release.yml
replace_in .github/workflows/test.yml

# Rename the sample file and drop this script. Use git's tools when the files
# are tracked so the rename shows up as a rename in the next commit.
in_git_repo=0
if git ls-files --error-unmatch MODULE.just >/dev/null 2>&1; then
  in_git_repo=1
  git mv MODULE.just "${MODULE_NAME}.just"
  git rm -rf scripts
else
  mv MODULE.just "${MODULE_NAME}.just"
  rm -rf scripts
fi

# Stage placeholder substitutions so `git commit` picks them up in one go.
if [ "$in_git_repo" = "1" ]; then
  git add -A
fi

cat <<EOF

Done. Next steps:
  1. Review the changes: git diff --cached
  2. Edit ${MODULE_NAME}.just to write your real recipes.
  3. Commit and push:    git commit -m "init from template" && git push
  4. Tag a release:      git tag v0.1.0 && git push --tags

Others can then install with:
  just plug install github.com/${OWNER}/${REPO_NAME}@v0.1.0
EOF
