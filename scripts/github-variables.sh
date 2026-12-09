#!/usr/bin/env bash
# Legt das GitHub Environment an und überträgt die Outputs von OpenTofu als seine Variables. Die Pipeline kennt
# den State nicht, sie liest die Werte dort. In beiden Environments heissen die Variables gleich.
# Nach jedem tofu apply ausführen, das eine Adresse oder die Instanz ändert, zum Beispiel nach destroy und apply.
# Keiner der Werte ist geheim (siehe docs/deployment.md). Braucht OpenTofu und die GitHub CLI.
# Aufruf im Hauptordner: scripts/github-variables.sh staging   oder   scripts/github-variables.sh prod
set -euo pipefail

env=${1:-}
case "$env" in
  staging | prod) ;;
  *)
    echo "Aufruf: scripts/github-variables.sh staging|prod" >&2
    exit 1
    ;;
esac

repo=Flashbibi/450-tictactest-mvk

# Ein Environment anlegen geht nur über die API. Gibt es das Environment schon, ändert sich nichts
gh api --method PUT "repos/$repo/environments/$env" --silent

for output in region instance_id artifacts_bucket frontend_bucket frontend_url web_console_url version_url; do
  value=$(tofu -chdir="infra/envs/$env" output -raw "$output")
  gh variable set "${output^^}" --repo "$repo" --env "$env" --body "$value"
  echo "$env: ${output^^} = $value"
done
