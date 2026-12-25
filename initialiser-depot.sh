#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
repo="janintibo-art/veilleurs-obsidienne"
gh auth status
if [ ! -d .git ]; then
  git init -b main
fi

if ! git config user.name >/dev/null; then
  git config user.name "$(gh api user --jq '.login')"
fi
if ! git config user.email >/dev/null; then
  git config user.email "$(gh api user --jq '(.id|tostring) + "+" + .login + "@users.noreply.github.com"')"
fi

git add .
if ! git diff --cached --quiet; then
  git commit -m "V1 - prologue jouable Windows et Android"
fi

if git remote get-url origin >/dev/null 2>&1; then
  remote="$(git remote get-url origin)"
  case "$remote" in
    "https://github.com/$repo"|"https://github.com/$repo.git"|"git@github.com:$repo.git") ;;
    *) printf 'Dépôt distant inattendu : %s\n' "$remote" >&2; exit 1 ;;
  esac
  git push -u origin main
else
  gh repo create "$repo" --public --source=. --remote=origin --push
fi
printf '\nDépôt : https://github.com/%s\n' "$repo"
