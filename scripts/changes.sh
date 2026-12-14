#!/usr/bin/env bash
# Welche Teile unterscheiden sich zwischen dem Release, der in einer Umgebung läuft, und dem Release, der kommt?
# Seit Auftrag 324-3 wird mit der Version verglichen, die in der Zielumgebung läuft, nicht mehr mit dem vorherigen
# Tag (Auftrag 324-1, Szenario B). Ausgabe im Format für $GITHUB_OUTPUT, zum Beispiel:
#   backend=false
#   frontend=true
# Aufruf: scripts/changes.sh v1.5.0 v1.7.0   (läuft dort, wird deployt; braucht alle Tags)
# Ist die laufende Version leer oder kein Tag (neue Umgebung, version.txt fehlt, "dev"): alles deployen.
set -euo pipefail

from=${1:-}
to=$2

if [ -z "$from" ] || ! git rev-parse -q --verify "refs/tags/$from" > /dev/null; then
  echo "backend=true"
  echo "frontend=true"
  exit 0
fi

files=$(git diff --name-only "$from" "$to")
backend=false
frontend=false

# Backend: alles, woraus das JAR entsteht. Code unter src/main und der Build mit Gradle
if grep -qE '^(src/main/|settings\.gradle$|gradle\.properties$|gradle/|gradlew)' <<< "$files"; then
  backend=true
fi

# build.gradle ändert sich bei jedem Release, weil dort die Versionsnummer steht. Die neue Nummer allein ist keine
# Änderung am Backend. Zählt nur, wenn sich in build.gradle noch eine andere Zeile geändert hat
if git diff -U0 "$from" "$to" -- build.gradle | grep -E '^[+-]' | grep -vE '^(\+\+\+|---) ' | grep -vqE "^[+-]version = '"; then
  backend=true
fi

# Frontend: der Ordner, den der Release-Workflow als ZIP packt
if grep -q '^frontend/' <<< "$files"; then
  frontend=true
fi

# Alles andere ändert am Spiel nichts: Tests, Dokumentation, Workflows, infra/, webkonsole/, DevContainer
echo "backend=$backend"
echo "frontend=$frontend"
