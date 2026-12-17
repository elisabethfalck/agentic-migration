#!/usr/bin/env bash
# Call it with:   source switch-profile <profile>   or   source switch-profile show

# 0. Show current DBT_* vars
if [[ "$1" == "show" || -z "$1" ]]; then
  env | grep -i '^DBT_' | sort
  if [[ ! -f "/home/vscode/.dbt/profiles.yml" ]]; then
    echo "⚠️  No profile is set yet."
  fi
  return 0
fi

profile="$1"
src="/home/vscode/profiles/$profile"
dst="/home/vscode/.dbt"

# 1. Copy everything (dot-files included) to ~/.dbt
mkdir -p "$dst"
rsync -a --delete "$src"/ "$dst"/   

# Remove Windows line endings if any
sed -i 's/\r$//' "$dst/.env" 

# 2. Export vars for this shell
export DBT_PROFILES_DIR="$dst"
set -a                           # auto-export everything we source
source "$dst/.env"
set +a

echo "✅  Switched to profile: $profile"
echo "Use CTRL+SHIFT+P > Reload Window to apply changes to dbt Power User extension."