#!/usr/bin/env bash
# Schützt das GitHub Environment prod (Auftrag 324-3, Teil 1). Einmal ausführen, als Besitzer des Repositorys:
# - Required Reviewer: wer das Skript ausführt. Jedes Deployment nach prod wartet auf diese Freigabe
# - Deployment branches and tags: nur main. Nach prod deployt deploy.yml immer von main aus, auch einen Hotfix:
#   Der Workflow läuft vom Stand auf main und holt die Dateien des Hotfix-Releases über die Version. Ein Lauf von
#   einem Tag oder einem anderen Branch, zum Beispiel ein Release, kommt so nie direkt nach prod
# Aufruf im Hauptordner: scripts/github-prod-schutz.sh
set -euo pipefail

repo=Flashbibi/450-tictactest-mvk
user_id=$(gh api user --jq .id)

gh api --method PUT "repos/$repo/environments/prod" --silent --input - << EOF
{
  "reviewers": [{ "type": "User", "id": $user_id }],
  "deployment_branch_policy": { "protected_branches": false, "custom_branch_policies": true }
}
EOF

# Gibt es die Regel schon, meldet GitHub einen Fehler. Den ignorieren, die Kontrolle unten zeigt den Stand
gh api --method POST "repos/$repo/environments/prod/deployment-branch-policies" -f name=main -f type=branch --silent 2> /dev/null || true

echo "Required Reviewers:"
gh api "repos/$repo/environments/prod" --jq '.protection_rules[] | select(.type == "required_reviewers") | .reviewers[].reviewer.login'
echo "Erlaubte Branches und Tags:"
gh api "repos/$repo/environments/prod/deployment-branch-policies" --jq '.branch_policies[] | "\(.type): \(.name)"'
