#!/usr/bin/env bash
# Hält das Ergebnis der Abnahme auf staging fest (Auftrag 324-3, Gate G5 in TESTKONZEPT.md). Das Protokoll hängt als
# abnahme.md am GitHub-Release. Dort findet es die Person, die prod freigibt, und der Gate-Job von deploy.yml liest es:
# Nur "bestanden" darf nach prod. "abgelehnt" sperrt die Version für immer, auch für ein Deployment von Hand.
# Vor der Abnahme: auf staging die Punkte aus TESTKONZEPT.md, Abschnitt 12 prüfen.
# Aufruf im Hauptordner: scripts/abnahme.sh 1.5.0 bestanden "Bemerkung"   oder   ... abgelehnt "Grund"
set -euo pipefail

version=${1#v}
ergebnis=${2:-}
bemerkung=${3:-keine}
repo=Flashbibi/450-tictactest-mvk

case "$ergebnis" in
  bestanden | abgelehnt) ;;
  *)
    echo "Aufruf: scripts/abnahme.sh <Version> bestanden|abgelehnt \"Bemerkung\"" >&2
    exit 1
    ;;
esac

assets=$(gh release view "v$version" --repo "$repo" --json assets --jq '.assets[].name')

# Abgenommen wird nur, was die Pipeline auf staging geprüft hat
if [ "$ergebnis" = bestanden ] && ! grep -qx "pruefbericht-staging.xml" <<< "$assets"; then
  echo "v$version hat keinen grünen Prüfbericht von staging. Abnahme nicht möglich: zuerst nach staging deployen" >&2
  exit 1
fi
if grep -qx "abnahme.md" <<< "$assets"; then
  if gh release download "v$version" --repo "$repo" --pattern abnahme.md --output - | grep -q "^Ergebnis: abgelehnt"; then
    echo "v$version ist schon abgelehnt. Eine abgelehnte Version bleibt abgelehnt, der Fix kommt mit einem neuen Release" >&2
    exit 1
  fi
fi

datei=$(mktemp -d)/abnahme.md
cat > "$datei" << EOF
# Abnahme von TicTacTest v$version auf staging

Ergebnis: $ergebnis

| | |
|---|---|
| Datum | $(date -u '+%d.%m.%Y %H:%M') UTC |
| Geprüft von | Linus |
| Umgebung | staging |
| Prüfbericht der Pipeline | pruefbericht-staging.xml an diesem Release |

## Geprüft (TESTKONZEPT.md, Abschnitt 12)

- Frontend und Backend zeigen die erwarteten Versionen (Zusammenfassung des Laufs auf staging)
- Banner „STAGING“ sichtbar
- eine Partie gespielt, der Sieger stimmt
- die Änderungen aus dem CHANGELOG sind sichtbar und wie erwartet

## Bemerkung

$bemerkung
EOF

gh release upload "v$version" "$datei" --repo "$repo" --clobber
echo "Abnahme von v$version: $ergebnis. Protokoll: https://github.com/$repo/releases/tag/v$version"
