#!/usr/bin/env bash
# Prüfungen nach jedem Deployment, auf staging wie auf prod (Auftrag 324-3, Teil 2). Zwei Arten:
#   smoke     Läuft die Umgebung grundsätzlich? Frontend, Web-Konsole und die Versionen
#   umgebung  Umgebungsprüfungen: Hält die Umgebung, was die Umgebungsmatrix verlangt? (docs/environments.md)
# Die Prüfungen lesen nur, sie ändern nichts. Jede Prüfung ist ein Testfall im JUnit-Bericht. Schlägt eine fehl, endet
# das Skript mit Exit-Code 1, und der Workflow wird rot.
# Alle Adressen kommen aus der Konfiguration der Umgebung (Variables des GitHub Environments), nichts ist hier fest:
#   ENVIRONMENT, FRONTEND_URL, WEB_CONSOLE_URL, VERSION_URL, EXPECTED_FRONTEND, EXPECTED_BACKEND
#   für "umgebung" dazu INSTANCE_ID, ARTIFACTS_BUCKET, FRONTEND_BUCKET und AWS-Zugangsdaten (nur lesend)
# Aufruf: scripts/pruefen.sh smoke build/pruefbericht/smoke.xml
set -uo pipefail

art=$1
bericht=$2
mkdir -p "$(dirname "$bericht")"

namen=()
ergebnisse=() # leer: bestanden. "NICHT:Grund": nicht umgesetzt. Sonst: was nicht stimmt

# pruefe "Name" Befehl ...: Der Befehl meldet, was nicht stimmt, und endet dann mit einem Exit-Code ungleich 0
pruefe() {
  local name=$1 meldung
  shift
  if meldung=$("$@" 2>&1); then
    namen+=("$name")
    ergebnisse+=("")
    echo "OK    $name"
  else
    namen+=("$name")
    ergebnisse+=("${meldung:-fehlgeschlagen}")
    echo "FEHLT $name: $meldung"
  fi
}

nicht_umgesetzt() {
  namen+=("$1")
  ergebnisse+=("NICHT:$2")
  echo "--    $1: nicht umgesetzt, $2"
}

# Wiederholt eine Prüfung bis zu 30 Mal im Abstand von 2 Sekunden, für einen Dienst, der gerade neu startet
mehrmals() {
  local meldung
  for _ in $(seq 30); do
    meldung=$("$@" 2>&1) && return 0
    sleep 2
  done
  echo "$meldung"
  return 1
}

# ---- Bausteine ----

erreichbar() { # URL [Text, der vorkommen muss]
  local inhalt
  inhalt=$(curl -fsS --max-time 10 "$1" 2>&1) || { echo "$1 nicht erreichbar: $inhalt"; return 1; }
  if [ -n "${2:-}" ] && ! grep -qF -- "$2" <<< "$inhalt"; then
    echo "$1 enthält '$2' nicht"
    return 1
  fi
}

meldet() { # URL erwarteter Inhalt
  local inhalt
  inhalt=$(curl -fsS --max-time 10 "$1" 2>&1) || { echo "$1 nicht erreichbar: $inhalt"; return 1; }
  [ "$inhalt" = "$2" ] || { echo "$1 meldet '$inhalt' statt '$2'"; return 1; }
}

port_zu() { # Host Port
  if timeout 5 bash -c "exec 3<>/dev/tcp/$1/$2" 2> /dev/null; then
    echo "Port $2 auf $1 ist offen"
    return 1
  fi
}

nicht_oeffentlich() { # URL
  local code
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$1")
  [ "$code" = "403" ] || { echo "$1 antwortet mit HTTP $code statt 403"; return 1; }
}

instanz_tag() {
  local wert
  wert=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
    --query "Reservations[0].Instances[0].Tags[?Key=='Environment'].Value | [0]" --output text 2>&1) || { echo "$wert"; return 1; }
  [ "$wert" = "$ENVIRONMENT" ] || { echo "Tag Environment der Instanz ist '$wert'"; return 1; }
}

bucket_tags() {
  local bucket wert
  for bucket in "$ARTIFACTS_BUCKET" "$FRONTEND_BUCKET"; do
    wert=$(aws s3api get-bucket-tagging --bucket "$bucket" \
      --query "TagSet[?Key=='Environment'].Value | [0]" --output text 2>&1) || { echo "$bucket: $wert"; return 1; }
    [ "$wert" = "$ENVIRONMENT" ] || { echo "Tag Environment von $bucket ist '$wert'"; return 1; }
  done
}

# ---- Prüfungen ----

case "$art" in
  smoke)
    pruefe "Frontend erreichbar, mit Anzeige der Version" erreichbar "$FRONTEND_URL/" 'id="frontend-version"'
    pruefe "Frontend meldet Version $EXPECTED_FRONTEND" meldet "$FRONTEND_URL/version.txt" "$EXPECTED_FRONTEND"
    pruefe "Web-Konsole erreichbar" mehrmals erreichbar "$WEB_CONSOLE_URL"
    pruefe "Backend meldet Version $EXPECTED_BACKEND" mehrmals meldet "$VERSION_URL" "$EXPECTED_BACKEND"
    ;;
  umgebung)
    host=$(sed -E 's#^https?://([^/:]+).*#\1#' <<< "$WEB_CONSOLE_URL")
    pruefe "config.js zeigt auf die Web-Konsole dieser Umgebung" erreichbar "$FRONTEND_URL/config.js" "webConsoleUrl: \"$WEB_CONSOLE_URL\""
    pruefe "config.js nennt die Umgebung $ENVIRONMENT, Banner nur ausserhalb von prod" erreichbar "$FRONTEND_URL/config.js" "environment: \"$ENVIRONMENT\""
    pruefe "Kein SSH von aussen, Port 22 ist zu" port_zu "$host" 22
    pruefe "Artefakt-Bucket ist nicht öffentlich" nicht_oeffentlich "https://$ARTIFACTS_BUCKET.s3.amazonaws.com/backend/version.txt"
    pruefe "Instanz trägt das Tag Environment=$ENVIRONMENT" instanz_tag
    pruefe "Beide Buckets tragen das Tag Environment=$ENVIRONMENT" bucket_tags
    nicht_umgesetzt "nginx nennt seine Version nicht" "siehe docs/environments.md, Unterschiede zwischen staging und prod"
    ;;
  *)
    echo "Aufruf: scripts/pruefen.sh smoke|umgebung <bericht.xml>" >&2
    exit 2
    ;;
esac

# ---- Bericht ----

xml() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' <<< "$1"; }

fehlgeschlagen=0
nicht=0
for ergebnis in "${ergebnisse[@]}"; do
  case "$ergebnis" in
    "") ;;
    NICHT:*) nicht=$((nicht + 1)) ;;
    *) fehlgeschlagen=$((fehlgeschlagen + 1)) ;;
  esac
done

{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo "<testsuite name=\"$art $ENVIRONMENT\" tests=\"${#namen[@]}\" failures=\"$fehlgeschlagen\" skipped=\"$nicht\" timestamp=\"$(date -u +%FT%TZ)\">"
  for i in "${!namen[@]}"; do
    name=$(xml "${namen[$i]}")
    ergebnis=${ergebnisse[$i]}
    case "$ergebnis" in
      "") echo "  <testcase classname=\"$art.$ENVIRONMENT\" name=\"$name\"/>" ;;
      NICHT:*) echo "  <testcase classname=\"$art.$ENVIRONMENT\" name=\"$name\"><skipped message=\"nicht umgesetzt: $(xml "${ergebnis#NICHT:}")\"/></testcase>" ;;
      *) echo "  <testcase classname=\"$art.$ENVIRONMENT\" name=\"$name\"><failure message=\"$(xml "$ergebnis")\"/></testcase>" ;;
    esac
  done
  echo "</testsuite>"
} > "$bericht"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "#### $art auf $ENVIRONMENT"
    echo ""
    echo "| Prüfung | Ergebnis |"
    echo "|---|---|"
    for i in "${!namen[@]}"; do
      ergebnis=${ergebnisse[$i]}
      case "$ergebnis" in
        "") echo "| ${namen[$i]} | ✅ |" ;;
        NICHT:*) echo "| ${namen[$i]} | ⏭️ nicht umgesetzt |" ;;
        *) echo "| ${namen[$i]} | ❌ $ergebnis |" ;;
      esac
    done
    echo ""
  } >> "$GITHUB_STEP_SUMMARY"
fi

echo "${#namen[@]} Prüfungen, $fehlgeschlagen fehlgeschlagen, $nicht nicht umgesetzt. Bericht: $bericht"
[ "$fehlgeschlagen" -eq 0 ]
