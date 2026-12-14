# Deployment

M324 Webapp, Aufträge 2 und 3, ergänzt in den Aufträgen 324-2 und 324-3 · Stand: 14.12.2026

OpenTofu stellt bereit, **wohin** deployt wird: Instanz, Dienst und Buckets (siehe [`INFRASTRUKTUR.md`](../INFRASTRUKTUR.md)). **Welche Version** läuft, bestimmt allein das Deployment. Ein neuer Release braucht deshalb weder `tofu apply` noch eine neue Instanz.

Seit Auftrag 3 deployt eine Pipeline in GitHub Actions jeden Release automatisch, und zwar nur die Teile, die sich geändert haben. Jede veröffentlichte Version lässt sich ausserdem von Hand deployen. Die Schritte der Pipeline sind dieselben wie beim Deployment von Hand aus Auftrag 2, das am Ende dieser Datei steht.

Seit Auftrag 324-2 gibt es zwei Umgebungen, staging und prod (siehe [`environments.md`](environments.md)). Seit Auftrag 324-3 geht jeder Release automatisch nach staging und erst nach Abnahme, Gates und Freigabe nach prod.

- [Ablauf: Release, staging, prod](#ablauf-release-staging-prod)
- [Promotion nach prod](#promotion-nach-prod)
- [Secrets-Konzept](#secrets-konzept)
- [Änderungen gegenüber der laufenden Version erkennen](#änderungen-gegenüber-der-laufenden-version-erkennen)
- [Backend deployen](#backend-deployen)
- [Frontend deployen](#frontend-deployen)
- [Gezielt eine Version deployen, Rollback](#gezielt-eine-version-deployen-rollback)
- [Hotfix: Anleitung für den Notfall](#hotfix-anleitung-für-den-notfall)
- [Nachweis Auftrag 324-3](#nachweis-auftrag-324-3)
- [Nachweis Auftrag 3](#nachweis-auftrag-3)
- [Reflexion und Ausblick: Umgebungen und Promotion](#reflexion-und-ausblick-umgebungen-und-promotion)
- [Deployment von Hand](#deployment-von-hand)

## Ablauf: Release, staging, prod

```
git tag v1.5.0 && git push origin v1.5.0
  └─ Workflow release (.github/workflows/release.yml)
       ├─ Job release:  Tests (G1), JAR, Frontend-Archiv, GitHub-Release v1.5.0
       └─ Job staging:  ruft deploy.yml mit environment=staging auf
            └─ Workflow deploy (.github/workflows/deploy.yml), Job deploy im Environment staging
                 ├─ laufende Version von staging lesen, nur die geänderten Teile deployen (Starttest G2)
                 ├─ Smoke-Tests (G3) und Umgebungsprüfungen (G4), Bericht als Artifact
                 └─ alles grün: pruefbericht-staging.xml an den Release (G6)

Abnahme auf staging (G5): scripts/abnahme.sh 1.5.0 bestanden "…"

Promotion: Actions → deploy → Run workflow (Branch main, Version 1.5.0, Umgebung prod)
  └─ Workflow deploy
       ├─ Job gates:   Release vollständig, Prüfbericht von staging (G6), Abnahme bestanden (G5)
       │               rot: Ende, GitHub fragt gar nicht erst nach einer Freigabe
       └─ Job deploy im Environment prod: wartet auf die Freigabe (G8)
            ├─ Vorfahren prüfen (G7), laufende Version von prod lesen, nur die geänderten Teile deployen
            └─ Smoke-Tests und Umgebungsprüfungen gegen prod, Bericht als Artifact
```

Die Gates G1 bis G9 und wer entscheidet, stehen in [`TESTKONZEPT.md`](../TESTKONZEPT.md), Abschnitt 12.

| Regel aus dem Auftrag | So ist sie umgesetzt |
|---|---|
| Jeder Release wird automatisch auf staging deployt | `release.yml` ruft nach jedem Release `deploy.yml` mit `environment: staging` auf |
| Ein Push auf `main` deployt nichts | `release.yml` startet nur bei einem Tag `v*`, `deploy.yml` nur von dort oder von Hand |
| Nach prod gelangt nur, was die Gates bestanden hat | Job `gates` vor der Freigabe, Schritt „Vorfahren prüfen“ nach der Freigabe und vor dem Deployment |
| prod erhält dieselben Artefakte wie staging, nichts wird neu gebaut | Beide laden JAR und Frontend-Archiv desselben GitHub-Releases mit `gh release download`. Die Zusammenfassung jedes Laufs zeigt die SHA-256 der Dateien und des JARs im Bucket |
| Pro Umgebung nur, was sich gegenüber der dort laufenden Version geändert hat | Schritt „Änderungen gegenüber der laufenden Version erkennen“, siehe unten |
| Zwei Deployments in dieselbe Umgebung nicht gleichzeitig | `concurrency: deploy-staging` und `deploy-prod`. Eines nach staging und eines nach prod dürfen parallel laufen |
| Konfiguration und Secrets pro Umgebung, nichts fest verdrahtet | Adressen, Buckets und Instanz kommen aus den Variables des Environments (`vars.*`), auch für die Prüfungen |
| Ein Deployment erstellt die Infrastruktur nicht neu | In der Pipeline gibt es kein `tofu`. `tofu apply` läuft nur lokal, wenn sich `infra/` ändert |

## Promotion nach prod

1. **Abnahme auf staging (G5):** die Punkte aus [`TESTKONZEPT.md`](../TESTKONZEPT.md), Abschnitt 12, auf staging prüfen. Dann `scripts/abnahme.sh 1.5.0 bestanden "Bemerkung"` oder `scripts/abnahme.sh 1.5.0 abgelehnt "Grund"`. Das Skript hängt das Protokoll `abnahme.md` an den Release.
2. **Starten:** *Actions → deploy → Run workflow*, Branch `main`, Version `1.5.0`, Umgebung `prod`. Oder:
   ```bash
   gh workflow run deploy.yml --repo Flashbibi/450-tictactest-mvk --ref main -f version=1.5.0 -f environment=prod
   ```
3. **Gates:** Der Job `gates` prüft Release, Prüfbericht von staging und Abnahme. Ist eines rot, endet der Lauf, und GitHub fragt nicht nach einer Freigabe.
4. **Freigabe (G8):** Der Job `deploy` wartet. In der Zusammenfassung des Jobs `gates` steht der Link auf den Release, dort hängen `abnahme.md` und `pruefbericht-staging.xml`. Freigeben unter *Review deployments → prod → Approve and deploy*, im Kommentar zum Beispiel „Abnahme siehe Release v1.5.0“.
5. **Deployment:** Der Job prüft den Vorfahren (G7), deployt nur die Teile, die sich gegenüber prod geändert haben, und prüft prod mit Smoke-Tests und Umgebungsprüfungen.

### Schutz von prod

[`scripts/github-prod-schutz.sh`](../scripts/github-prod-schutz.sh) richtet das Environment `prod` ein:

- **Required Reviewers:** Linus. Jedes Deployment nach prod wartet, bis er freigibt. In einem Team gäbe eine zweite Person frei, die Option *Prevent self-review* würde das erzwingen.
- **Deployment branches and tags:** nur `main`. Nach prod startet `deploy.yml` immer von `main` aus. Auch ein Hotfix kommt so nach prod: Sein Tag liegt auf einem Branch `hotfix/…`, nicht auf `main`. Der Workflow läuft trotzdem vom Stand auf `main` und holt die Dateien des Hotfix-Releases über die Version. Ein Release-Lauf auf einem Tag erreicht prod darum nie direkt, und wer `deploy.yml` von einem anderen Branch startet, wird abgewiesen.
- **Variables und Secrets:** jeder Job verwendet die Variables seines Environments (siehe Secrets-Konzept). Im Workflow steht keine Adresse.

### Abgelaufene Learner-Lab-Zugangsdaten bei der Freigabe

Die Freigabe kann Stunden oder Tage nach dem Deployment auf staging kommen, die Zugangsdaten des Learner Labs gelten aber nur eine Session lang:

- Der Job `gates` braucht kein AWS, er prüft nur den Release. Er läuft auch mit abgelaufenen Zugangsdaten.
- Der Job `deploy` liest die Secrets erst, wenn er nach der Freigabe startet. **Vor dem Freigeben** darum das Lab starten und `scripts/github-secrets.sh` ausführen, erst dann freigeben.
- Vergessen? Der Schritt „AWS-Zugangsdaten prüfen“ bricht ab, bevor etwas deployt ist. Secrets erneuern und den Lauf mit *Re-run failed jobs* wiederholen. GitHub verlangt dann die Freigabe nochmals.
- Ausserhalb des Learner Labs gäbe es das Problem nicht: Mit OIDC holt sich jeder Job beim Start kurzlebige Zugangsdaten selbst (siehe unten).

`release.yml` ruft `deploy.yml` direkt als Job auf (`workflow_call`). Ein eigener Workflow, der auf das Event „Release veröffentlicht“ wartet, würde nie starten. GitHub löst keine weiteren Workflows aus, wenn das Event mit dem `GITHUB_TOKEN` eines anderen Workflows entsteht, und genau so erstellt `release.yml` den Release.

## Secrets-Konzept

### Welche Zugangsdaten braucht die Pipeline?

| Zugangsdaten | wofür | woher | gültig | wo abgelegt |
|---|---|---|---|---|
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | JAR und Frontend nach S3, Neustart des Dienstes über SSM | Learner Lab, *AWS Details → AWS CLI* | bis zum Ende der Learner-Lab-Session, höchstens 4 Stunden | **GitHub Secrets** |
| `GITHUB_TOKEN` | Release-Dateien herunterladen | GitHub erzeugt es für jeden Lauf selbst | bis der Job endet | nirgends, nur `contents: read` |

Mehr braucht es nicht. SSH-Schlüssel gibt es keinen, weil die Pipeline über SSM mit der Instanz spricht (siehe [SSM oder SSH](#ssm-oder-ssh-für-die-pipeline)). Die Release-Dateien sind auch ohne Token öffentlich, das `GITHUB_TOKEN` ist nur für die GitHub CLI.

### Secrets und Variables

| | GitHub Secrets | GitHub Variables |
|---|---|---|
| Speicherung | verschlüsselt. Nach dem Speichern kann sie niemand mehr anzeigen, auch der Besitzer nicht | als Klartext, sichtbar für alle mit Zugriff auf die Einstellungen |
| in Logs | GitHub ersetzt den Wert durch `***` | erscheint so, wie er ist |
| bei uns | die drei AWS-Zugangsdaten | die Outputs von OpenTofu: `REGION`, `INSTANCE_ID`, `ARTIFACTS_BUCKET`, `FRONTEND_BUCKET`, `FRONTEND_URL`, `WEB_CONSOLE_URL`, `VERSION_URL`, seit Auftrag 324-2 pro Environment |

Die Outputs sind nicht geheim (siehe `INFRASTRUKTUR.md`, Abschnitt Outputs). Darum gehören sie in Variables. Die Pipeline kennt den State von OpenTofu nicht, der liegt nur lokal. Sie liest die Werte deshalb aus den Variables. [`scripts/github-variables.sh`](../scripts/github-variables.sh) überträgt sie nach jedem `tofu apply`, das eine Adresse oder die Instanz ändert, für eine Umgebung: `scripts/github-variables.sh staging` oder `prod`.

Zugangsdaten stehen nie im Repository, nie in einer Workflow-Datei und nie in einem Log. `deploy.yml` gibt sie nur den drei Schritten, die AWS brauchen, nicht dem ganzen Job. Die Antwort von `aws sts get-caller-identity` gibt der Workflow nicht aus, weil sie den Namen des Lab-Benutzers enthält.

### GitHub Environments: staging und prod

Seit Auftrag 324-2 liegen die Werte der beiden Umgebungen in zwei GitHub Environments, `staging` und `prod`. Ein Job sieht die Werte eines Environments nur, wenn er es mit `environment:` angibt. `deploy.yml` gibt `staging` an.

| Wert | wo | warum |
|---|---|---|
| `REGION`, `INSTANCE_ID`, `ARTIFACTS_BUCKET`, `FRONTEND_BUCKET`, `FRONTEND_URL`, `WEB_CONSOLE_URL`, `VERSION_URL` | **Environment Variables**, in beiden Environments mit denselben Namen | die Outputs von OpenTofu: pro Umgebung verschieden, aber nicht geheim. Weil die Namen gleich sind, ist der Deploy-Job für beide Umgebungen derselbe, nur `environment:` ändert sich |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | **Repository Secrets** | Beide Umgebungen liegen im selben Learner-Lab-Konto, die Zugangsdaten sind für beide dieselben |
| Environment Secrets | keine | Es gibt keinen SSH-Schlüssel und kein Geheimnis, das nur zu einer Umgebung gehört. In einem echten Konto hätte jede Umgebung eine eigene Rolle oder ein eigenes Konto. Dann wären die Zugangsdaten für prod ein Environment Secret von prod, und ein Job für staging käme nie an prod heran |
| State, `~/.aws/credentials`, Login des Learner Labs | **nicht in GitHub** | Der State enthält alle Details der Ressourcen, die Pipeline braucht ihn nicht. Die Zugangsdaten setzt `scripts/github-secrets.sh` als Secrets, die Datei selbst bleibt lokal |

Die Repository-Variables aus Auftrag 3 sind gelöscht. Gibt es eine Variable im Repository und im Environment, gilt die des Environments. Fehlt sie im Environment, nähme ein Job aber still den Wert aus dem Repository, also den von staging, auch in einem Job für prod. Ohne Repository-Variables ist sie leer, und `deploy.yml` bricht schon beim Prüfen der Variables ab.

`scripts/github-variables.sh staging` (oder `prod`) legt das Environment an, falls es fehlt, und setzt alle 7 Variables aus den Outputs genau dieser Umgebung.

**Was ändert sich in GitHub nach `tofu destroy` und `tofu apply` einer Umgebung?** `INSTANCE_ID`, `WEB_CONSOLE_URL` und `VERSION_URL`, weil Instanz und Elastic IP neu sind. Bucket-Namen, `FRONTEND_URL` und `REGION` bleiben gleich. Damit keiner vergessen geht, setzt das Skript immer alle 7 Werte, und zwar nur aus dem Ordner dieser einen Umgebung. Vergisst man das Skript ganz, wird das nächste Deployment rot, weil es die alte Instanz und die alte Adresse sucht.

Der Workflow [`environments.yml`](../.github/workflows/environments.yml) zeigt die Werte einer Umgebung: *Actions → environments → Run workflow*, Umgebung wählen. Er gibt nur Variables aus, nie Secrets. Jeder Lauf erscheint in GitHub als Deployment in dieser Umgebung, obwohl er nichts deployt.

### Learner Lab: neue Zugangsdaten nach jeder Session

1. Learner Lab starten, die Zugangsdaten wie bisher in `~/.aws/credentials` eintragen.
2. `scripts/github-secrets.sh` ausführen. Es liest die drei Werte aus `~/.aws/credentials` und setzt sie mit der GitHub CLI als Secrets. Ausgegeben wird keiner davon, und auf der Kommandozeile steht keiner, weil `gh` sie von der Standardeingabe liest.

**Release mit abgelaufenen Zugangsdaten:** Der Release selbst entsteht trotzdem, denn dafür braucht es kein AWS. Im Deployment bricht schon der erste AWS-Schritt „AWS-Zugangsdaten prüfen“ ab, mit `ExpiredToken` und einem Hinweis, was zu tun ist. Nichts wird deployt, die bisherige Version läuft weiter. Auf GitHub ist der Lauf rot, und GitHub schickt eine Mail.

**Nachdeployen:** Lab starten, `scripts/github-secrets.sh` ausführen, dann beim roten Lauf *Re-run jobs*. Ein neuer Lauf liest die Secrets neu. Alternativ die Version von Hand deployen (siehe unten).

### Wer kann die Secrets sehen oder benutzen?

- **Sehen:** niemand, auch nicht im Repository. Setzen und löschen kann nur, wer Admin des Repositorys ist.
- **Benutzen:** jeder Workflow in diesem Repository. Wer Schreibrechte hat, könnte einen Workflow schreiben, der die Secrets missbraucht. Schreibrechte hat nur der Besitzer.
- **Logs:** Das Repository ist öffentlich, also auch die Logs. GitHub ersetzt bekannte Secrets durch `***`, aber nicht, wenn ein Wert verändert ausgegeben wird, zum Beispiel Base64-kodiert. Darum gibt kein Schritt Zugangsdaten aus.
- **Forks und Pull Requests:** Workflows aus Pull Requests von Forks bekommen keine Secrets und nur ein `GITHUB_TOKEN` zum Lesen. Das Deployment läuft ohnehin nie bei einem Pull Request, nur bei einem Tag oder von Hand.

### Was wäre der Schaden, wenn ein Secret öffentlich würde?

Mit den drei AWS-Werten kann jeder im Learner-Lab-Konto handeln wie wir, bis die Session endet: die Infrastruktur löschen, Befehle auf der Instanz ausführen (SSM), die Buckets lesen und überschreiben, das Budget mit teuren Ressourcen aufbrauchen. Ein einzelner Wert allein nützt nichts, es braucht alle drei.

Reaktion: Session sofort beenden, die Secrets in GitHub löschen, im Konto nach fremden Ressourcen und Kosten schauen, die Lehrperson informieren. In einem echten Konto zusätzlich: die aktiven Sitzungen der Rolle widerrufen (IAM, *Revoke active sessions*), dauerhafte Schlüssel rotieren und in CloudTrail nachsehen, was mit den Zugangsdaten passiert ist.

### Wie man es ohne Learner Lab löst: OIDC

In einem echten Unternehmen speichert man keine AWS-Zugangsdaten in GitHub:

1. In AWS gibt es einen Identity Provider für `token.actions.githubusercontent.com` und eine IAM-Rolle für das Deployment.
2. Die Vertrauensrichtlinie der Rolle erlaubt nur Tokens dieses Repositorys, zum Beispiel nur für Tags `v*` oder nur für die Environment `prod`.
3. Der Workflow bekommt mit `permissions: id-token: write` von GitHub ein kurzlebiges OIDC-Token. `aws-actions/configure-aws-credentials` tauscht es gegen Zugangsdaten der Rolle, die nach rund einer Stunde ablaufen.

So gibt es kein Secret, das man rotieren muss oder das gestohlen werden kann. Im Learner Lab geht das nicht, weil wir dort weder Identity Provider noch Rollen anlegen dürfen.

## Änderungen gegenüber der laufenden Version erkennen

Seit Auftrag 324-3 vergleicht `deploy.yml` nicht mehr mit dem vorherigen Tag, sondern mit der Version, die **in der Zielumgebung läuft** (Auftrag 324-1, Szenario B). Frontend und Backend melden ihre Version selbst (`FRONTEND_URL/version.txt`, `VERSION_URL`). [`scripts/changes.sh`](../scripts/changes.sh) vergleicht für jeden Teil seine laufende Version mit der neuen: `git diff --name-only v<läuft> v<neu>`. Dafür checkt der Job das Repository mit allen Tags aus (`fetch-depth: 0`). Meldet eine Umgebung keine Version, zum Beispiel nach `tofu apply`, wird alles deployt.

Warum das nötig ist: prod hat 1.5.0, 1.6.0 wird abgelehnt, 1.7.0 kommt. Verglichen mit dem vorherigen Tag 1.6.0 fehlten auf prod die Änderungen aus 1.6.0. Verglichen mit 1.5.0, was auf prod läuft, kommen sie mit. Ebenso bei einem Hotfix: Auf staging läuft 1.8.0, der Hotfix 1.7.1 kommt vom Tag v1.7.0. Der vorherige Tag in seiner Historie wäre v1.7.0, auf staging läuft aber 1.8.0.

Welche Pfade zu welchem Teil gehören:

| Pfad | zählt zu | Warum |
|---|---|---|
| `src/main/` | Backend | daraus entsteht das JAR |
| `build.gradle` | Backend, **ausser** die Zeile `version = …` | Build des JARs. Die Versionsnummer ändert sich bei jedem Release, sie allein ändert das Spiel nicht. Sonst würde jeder Release auch das Backend deployen |
| `settings.gradle`, `gradle.properties`, `gradle/`, `gradlew` | Backend | Build des JARs |
| `frontend/` | Frontend | Inhalt des Frontend-Archivs |
| `src/test/` | nichts | Tests ändern das JAR nicht |
| `*.md`, `docs/` | nichts | Dokumentation |
| `.github/workflows/` | nichts | Betrieb: Sie ändern, **wie** deployt wird, nicht **was**. Ändert sich, wie ein Artefakt gebaut wird, deployt man die Version von Hand |
| `infra/` | nichts | Infrastruktur, dafür `tofu apply` von Hand |
| `webkonsole/`, `.devcontainer/`, `scripts/` | nichts | lokale Entwicklung und Werkzeuge |

Weil die Versionsnummer allein nichts auslöst, können Frontend und Backend verschiedene Versionen zeigen: Nach einem Release, der nur das Frontend ändert, steht unten zum Beispiel „Frontend 1.2.1 · Backend 1.2.0“.

**Warum nicht mit dem letzten Commit?** Ein Release fasst alle Commits seit dem letzten Release zusammen. Ändert ein früherer Commit das Backend und der letzte nur die Doku, würde der Vergleich mit dem letzten Commit die Änderung am Backend übersehen.

**Warum der `paths`-Filter von GitHub Actions nicht hilft:** Bei einem Push von Tags wertet GitHub `paths` gar nicht aus. Ausserdem vergleicht `paths` nur die Commits dieses einen Pushs, nicht die beiden Releases. Und er kann nur den ganzen Workflow starten oder auslassen, nicht pro Teil entscheiden.

Geprüft in Auftrag 3, damals noch mit dem vorherigen Release-Tag:

| Release | vorheriger Release | geändert | Ergebnis |
|---|---|---|---|
| v1.0.0 | – | erster Release | Backend und Frontend |
| v1.0.1 | v1.0.0 | Tippfehler in `HumanPlayer.java` | nur Backend |
| v1.0.2 | v1.0.1 | Eingabe über eine Pipe in `HumanPlayer.java` | nur Backend |
| v1.1.0 | v1.0.2 | neues Frontend, in `build.gradle` nur die Version | nur Frontend |
| v1.2.0 | v1.1.0 | Link im Frontend, `infra/`, Doku | nur Frontend |

## Backend deployen

Wenn sich das Backend geändert hat:

1. **Starttest:** Das JAR aus dem Release bekommt eine leere Eingabe. Ein lauffähiges Spiel zeigt das Spielfeld und fragt nach dem ersten Zug. Fehlt diese Frage, bricht der Workflow ab, bevor das JAR auf die Instanz kommt.
2. **Deployen:** JAR und `version.txt` in den privaten Artefakt-Bucket, dann über SSM `systemctl restart tictactest`. Der Dienst holt beides vor dem Start (`ExecStartPre`). Die Instanz bleibt dieselbe.
3. **Smoke-Tests:** [`scripts/pruefen.sh`](../scripts/pruefen.sh) fragt `VERSION_URL` und die Web-Konsole alle 2 Sekunden ab. Melden sie nach 60 Sekunden nicht die erwartete Version, schlägt der Workflow fehl.

**Nie zwei Deployments in dieselbe Umgebung gleichzeitig:** Der Job steht in der `concurrency`-Gruppe `deploy-staging` oder `deploy-prod`. Ein zweites Deployment in dieselbe Umgebung wartet, bis das erste fertig ist (`cancel-in-progress: false`). GitHub hält pro Gruppe höchstens ein wartendes Deployment. Kommt ein drittes dazu, ersetzt es das wartende.

**Was passiert mit Spielern, die gerade eine Partie spielen?** Der Neustart beendet ttyd und alle Java-Prozesse. Die Partie bricht ab, im Browser erscheint „Press ⏎ to Reconnect“, Enter startet ein neues Spiel mit der neuen Version. Verhindern könnte man das, umgesetzt ist es nicht:

- Vor dem Neustart prüfen, ob gerade jemand spielt (laufende Java-Prozesse), und warten, bis alle fertig sind.
- Die neue Version neben der alten starten (Blue-Green): Ein zweites ttyd auf einem anderen Port, nginx schickt nur neue Verbindungen dorthin, laufende Partien spielen auf der alten Version fertig.
- Deployments ankündigen oder in Zeiten legen, in denen niemand spielt.

**Woher weiss die Instanz nach einem Neustart im Learner Lab, welche Version sie starten soll?** Aus dem Artefakt-Bucket: Der Dienst holt vor jedem Start `tictactest.jar` und `version.txt`, und dort liegt immer die zuletzt deployte Version. Das hat Experiment 1 in Auftrag 2 gezeigt.

## Frontend deployen

Wenn sich das Frontend geändert hat:

1. Das Archiv aus dem Release in einen leeren Ordner ausserhalb des Repositorys entpacken (`$RUNNER_TEMP/frontend`). Der Job hat das Repository ausgecheckt, dort gibt es schon einen Ordner `frontend/`. Hinein entpackt, fragte `unzip` beim ersten Lauf nach und brach ab (Nachweis, Fall 1). Ausserdem kämen Dateien aus dem Checkout mit in den Bucket, bei einem Rollback also ein neuerer Stand.
2. `aws s3 cp --recursive … --exclude config.js` lädt alle Dateien hoch. Danach löscht `aws s3 sync --delete … --exclude config.js` alle Dateien, die es in dieser Version nicht mehr gibt. `sync` allein reicht nicht, weil es nur Grösse und Datum vergleicht: `version.txt` ist bei 1.3.0 und 1.2.0 gleich gross, und bei einem Rollback hätte die ältere Datei auch das ältere Datum.
3. Die Smoke-Tests prüfen, dass `FRONTEND_URL/version.txt` die neue Version liefert. Die Umgebungsprüfungen prüfen, dass `config.js` noch auf `WEB_CONSOLE_URL` zeigt und die Umgebung nennt.

**Was passiert, wenn das Frontend-Deployment die Konfiguration aus der Infrastruktur löscht?** Ohne `config.js` kennt das Frontend die Adresse der Web-Konsole nicht. Die Seite lädt, aber `app.js` bricht ab: kein Terminal, keine Versionen. Überschreibt das Deployment `config.js` mit der aus dem Archiv, zeigt sie auf `localhost`, und für Besucher bleibt das Terminal leer. So ist das verhindert:

- `--exclude config.js` bei `cp` und bei `sync`. Ausgeschlossene Dateien lädt `sync` weder hoch, noch löscht es sie.
- Die Prüfung in Schritt 3 macht den Workflow rot, falls `config.js` trotzdem fehlt oder falsch ist.
- `config.js` gehört OpenTofu. Ein `tofu apply` würde sie wiederherstellen, weil `tofu plan` jede Abweichung zeigt.

## Gezielt eine Version deployen, Rollback

Auf GitHub unter *Actions → deploy → Run workflow*, Branch `main`, die Version und die Umgebung wählen. Oder auf der Kommandozeile:

```bash
gh workflow run deploy.yml --repo Flashbibi/450-tictactest-mvk --ref main -f version=1.5.0 -f environment=staging
```

Deployt werden die Teile, die sich gegenüber der laufenden Version der Umgebung unterscheiden, mit denselben Prüfungen wie nach einem Release. Für prod gelten dieselben Gates und dieselbe Freigabe wie bei der Promotion: Eine abgelehnte oder auf staging nicht grün geprüfte Version kommt auch von Hand nicht nach prod. Das braucht man in drei Fällen:

- **Rollback auf prod:** Kam der Fehler mit dem neuen Release, und lief die Version davor ohne ihn, deployt man die Version, die vorher auf prod lief, mit Umgebung `prod`. Sie ist älter, darum lässt G7 sie zu. Abgenommen und freigegeben werden muss sie trotzdem (G5, G8). Wann Rollback und wann Hotfix: [`environments.md`](environments.md), Szenario D.
- **Kaputter Release:** Startet das JAR nicht, bricht der Starttest ab, bevor etwas deployt ist. Die bisherige Version läuft ohne Unterbruch weiter. Repariert wird mit einem neuen Release.
- **Nach `tofu destroy` und `tofu apply`:** Die Buckets sind leer, und Instanz und Elastic IP sind neu. In GitHub ändern sich `INSTANCE_ID`, `WEB_CONSOLE_URL` und `VERSION_URL`, also `scripts/github-variables.sh <Umgebung>` ausführen. Danach die aktuelle Version von Hand deployen. Die Umgebung meldet keine Version, also wird alles deployt.

## Hotfix: Anleitung für den Notfall

Auf prod läuft eine Version mit einem dringenden Fehler, auf staging ist vielleicht gerade ein neuerer Release in der Abnahme, und auf `main` liegen unfertige Commits. Der Fix soll nach prod, ohne etwas davon mitzunehmen (Konzept: [`environments.md`](environments.md), Szenario C). Beispiel: auf prod läuft 1.7.0.

1. **Version auf prod lesen:**
   ```bash
   curl -s http://<IP von prod>/version.txt          # zum Beispiel 1.7.0, Adresse im README
   ```
2. **Hotfix-Branch vom Tag in prod** (Patch-Version, SemVer):
   ```bash
   git fetch --tags
   git switch -c hotfix/1.7.1 v1.7.0
   ```
3. **Regressionstest zuerst:** einen Test schreiben, der den Fehler zeigt. Committen und pushen. Die CI (`build.yml`) läuft auf jedem Branch und muss jetzt **rot** sein. So ist bewiesen, dass der Test den Fehler findet.
4. **Fix:** den Fehler beheben, in `build.gradle` die Version auf `1.7.1`, in `CHANGELOG.md` einen Abschnitt `## 1.7.1 - <Datum>` direkt über 1.7.0. Committen und pushen, die CI muss **grün** sein.
5. **Release:**
   ```bash
   git tag -a v1.7.1 -m "Release v1.7.1"
   git push origin v1.7.1
   ```
   `release.yml` baut den Release auch, wenn der Tag nicht auf `main` liegt, und deployt ihn automatisch nach staging. Der Release in Abnahme wird dort vorübergehend ersetzt. Auf GitHub bleibt der neueste Release von `main` „Latest“.
6. **Abnahme auf staging:** wie immer, dazu den Fehler gezielt nachstellen. Dann `scripts/abnahme.sh 1.7.1 bestanden "…"`.
7. **Promotion:** *Actions → deploy → Run workflow*, Branch `main`, Version `1.7.1`, Umgebung `prod`, dann freigeben. G7 lässt 1.7.1 zu, weil v1.7.0 ein Vorfahre ist. Deployt wird nur, was sich gegenüber 1.7.0 geändert hat.
8. **Fix zurück nach `main`, per Merge, nie per Cherry-Pick:**
   ```bash
   git switch main && git pull
   git merge --no-ff hotfix/1.7.1
   ```
   Konflikte: In `build.gradle` die Version von `main` behalten, in `CHANGELOG.md` beide Abschnitte behalten (neueste Version oben). Nur durch den Merge ist v1.7.1 ein Vorfahre der nächsten Releases. Ohne ihn lehnt G7 jede neue Version für prod ab, weil der Fix sonst wieder verloren ginge.
9. **Nächster Release von `main`:** Er enthält den Fix und kommt automatisch nach staging. Danach hat staging wieder einen neueren Stand als vor dem Hotfix. Der Release, der vorher in Abnahme war, enthält den Fix nicht und kommt nicht mehr nach prod: G7 weist ihn ab.

**Was wir aus Auftrag 324-1 vermutet haben und was stimmt:**

| Frage | Ergebnis |
|---|---|
| Erzeugt `release.yml` einen Release, wenn der Tag nicht auf `main` liegt? | Ja. Der Workflow startet bei jedem Tag `v*`, egal auf welchem Branch. Er prüft Version und CHANGELOG auf dem Commit des Tags, beide stimmen auf dem Hotfix-Branch |
| Mit welchem Tag vergleicht die Änderungserkennung? | Früher mit dem vorherigen Tag in der Historie, beim Hotfix v1.7.1 also v1.7.0. Für prod stimmte das zufällig, für staging mit 1.8.0 nicht. Jetzt wird mit der Version verglichen, die in der Umgebung läuft |
| Welcher Release ist danach „Latest“? Spielt das eine Rolle? | Ohne Angabe entscheidet GitHub selbst, nach Datum und Version. Damit ein Hotfix für eine ältere Version nie als neuester Release erscheint, setzt `release.yml` jetzt `--latest=false` für jeden Tag, der nicht auf `main` liegt. Nach dem Hotfix bleibt 1.8.0 „Latest“ (Nachweis Fall 4). Für das Deployment spielt es keine Rolle: Die Instanz holt beim Neustart das JAR aus dem eigenen Artefakt-Bucket, nicht den Latest-Release |
| Was steht im Changelog? | Auf dem Hotfix-Branch steht 1.7.1 direkt über 1.7.0, 1.8.0 fehlt dort. Der Release 1.7.1 bekommt seine Notizen aus diesem Abschnitt. Nach dem Merge stehen auf `main` alle Versionen, die neueste oben |

## Nachweis Auftrag 324-3

Durchgeführt am 14.12.2026 im AWS Learner Lab. Uhrzeiten in UTC, die Links führen zu den Läufen auf GitHub Actions. Versionen als Backend/Frontend.

| Fall | Läufe | staging vorher → nachher | prod vorher → nachher | Ergebnis |
|---|---|---|---|---|
| 1. Normale Promotion (1.5.0) | 12:56 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49291255667) (rot), 13:09 [staging von Hand](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49293665973), 13:21 [Gates und prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49296071749) | 1.4.0/1.4.0 → 1.4.0/1.5.0 | 1.4.0/1.4.0 → 1.4.0/1.5.0 | **Abweichung:** Der Release-Lauf war rot im Schritt „Frontend deployen“. `unzip` fragte nach (`replace frontend/version.txt?`) und brach ab, weil der Job das Repository auscheckt und dort schon ein Ordner `frontend/` liegt. Deployt wurde nichts. Fix [92cba5c](https://github.com/Flashbibi/450-tictactest-mvk/commit/92cba5c870743f448431688c3c1899b34b787203): Das Archiv wird nach `$RUNNER_TEMP/frontend` entpackt. Danach staging von Hand deployt: grün, Backend `false`, Frontend `true`, Smoke-Tests und Umgebungsprüfungen ✅, ⏭️ für nginx. Der rote Lauf zeigt nebenbei G6: Ohne grünen Lauf auf staging hing kein `pruefbericht-staging.xml` am Release, eine Promotion wäre gescheitert. Abnahme bestanden, Gates grün, Freigabe durch Linus. prod: „v1.5.0 enthält v1.4.0: Promotion“, nur das Frontend, Prüfungen gegen prod grün. Dieselben Dateien auf staging und prod (SHA-256, erste 16 Zeichen): `index.html` 5e642f4f4a5bc3f6, `app.js` f2c19a80cc9fe1e3, `style.css` 1c80fe2fad85c78a, `version.txt` acb57a7135b2d7d6 |
| 2. Abgelehnt (1.6.0) und Überspringen (1.7.0) | 1.6.0: 13:25 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49296833707), 13:33 [Gates](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49298203255) (rot). 1.7.0: 13:33 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49298328447), 13:37 [Gates und prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49299040806) | 1.4.0/1.5.0 → 1.6.0/1.5.0 → 1.7.0/1.7.0 | 1.4.0/1.5.0 → 1.4.0/1.5.0 → 1.7.0/1.7.0 | 1.6.0: staging nur Backend, Prüfungen grün. Abnahme abgelehnt: „Freie Felder sind blau wie die O des Computers und damit verwechselbar“. Der Gegentest `scripts/abnahme.sh 1.6.0 bestanden "Gegentest"` brach ab mit „v1.6.0 ist schon abgelehnt …“, in `abnahme.md` blieb „Ergebnis: abgelehnt“. Promotion rot in `gates`: „v1.6.0 wurde bei der Abnahme abgelehnt und kommt nie nach prod“. GitHub fragte nicht nach einer Freigabe. 1.7.0: staging Backend und Frontend, abgenommen (freie Felder türkis), Freigabe durch Linus. prod: vorher Backend 1.4.0 und Frontend 1.5.0, „v1.7.0 enthält v1.5.0: Promotion“, deployt beides. Das Backend bringt die Änderungen aus 1.6.0 und 1.7.0 zusammen. Dasselbe JAR: Release v1.7.0, Bucket von staging, Bucket von prod und „SHA-256 des JARs im Bucket“ in den Zusammenfassungen beider Läufe `7c04849acbf87487ad98952ec3339a851a47394aaceaa68a5d1eb4a353f206a3` |
| 3. Fehlgeschlagenes Gate (1.8.0) | 13:41 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49299873914) (rot), 13:44 [Gates](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49300372213) (rot), 13:45 [staging nochmals](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49300521828) | 1.7.0/1.7.0 → 1.7.0/1.8.0 | 1.7.0/1.7.0 → 1.7.0/1.7.0 | Web-Konsole nur auf staging über SSM angehalten (`systemctl stop tictactest`, danach HTTP 502, prod weiter HTTP 200). Release grün, staging deployte das Frontend und wurde rot in „Smoke-Tests“: „Web-Konsole erreichbar“ nach 61 Sekunden (`curl: (22) The requested URL returned error: 502`). Am Release hing kein `pruefbericht-staging.xml`. Promotion rot in `gates`: „v1.8.0 hat auf staging keine grünen Smoke-Tests und Umgebungsprüfungen. Keine Freigabe möglich“. GitHub fragte nicht nach einer Freigabe. Nach `systemctl start tictactest` 1.8.0 nochmals nach staging: grün, nichts deployt (Backend und Frontend `false`), Prüfungen grün, Prüfbericht am Release. Die Abnahme von 1.8.0 blieb offen |
| 4. Hotfix (1.7.1), Fix im nächsten Release (1.9.0) | `hotfix/1.7.1`: 14:08 [build](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49305235515) (rot), 14:16 [build](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49306746693). 1.7.1: 14:18 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49307183479), 14:24 [Gates und prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49308476243). 1.9.0: 14:27 [Release und staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49309043434) (2. Versuch), 14:34 [Gates und prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49310495248) | 1.7.0/1.8.0 → 1.7.1/1.7.1 → 1.7.1/1.9.0 | 1.7.0/1.7.0 → 1.7.1/1.7.1 → 1.7.1/1.9.0 | Ausgangslage: prod 1.7.0, staging 1.8.0 in Abnahme, `main` einen Commit weiter („Fehler melden“). Linus stellte F2 auf prod nach: Nach `vier` kam `NumberFormatException: For input string: "vier"`, das Spiel war beendet. `hotfix/1.7.1` beginnt bei v1.7.0 (33a8e3a). Nur mit den Regressionstests war `build` rot: In `HumanPlayerTest` schlugen die drei Tests `asksAgain…` fehl, die übrigen 73 Unit-Tests waren grün. E2E-04 bis E2E-07 fehlen in diesem Lauf: Die E2E-Tests laufen im eigenen Task `e2eTest` nach `test`, und Gradle bricht nach dem roten `test` ab. Ergänzung, lokal auf demselben Commit: `./gradlew e2eTest` meldete 8 Tests, 4 rot, genau E2E-04 bis E2E-07. Mit dem Fix war `build` grün, mit allen Unit-Tests und 8 von 8 E2E-Tests. Release v1.7.1 entstand, obwohl der Tag nicht auf `main` liegt, „Latest“ blieb v1.8.0. staging Backend und Frontend, Abnahme: Nach `vier`, `9` und einem besetzten Feld fragt das Spiel nochmals. prod: „v1.7.1 enthält v1.7.0: Promotion“, beides deployt. `git log v1.7.0..v1.7.1` zeigt nur die zwei Commits des Hotfixes, auf prod fehlt der Link „Quellcode“ aus 1.8.0. Danach Merge von `hotfix/1.7.1` in `main` und v1.9.0: Der Fix ist in 1.9.0 und auf `main`, 1.8.0 hat ihn nicht. Der Release-Lauf von 1.9.0 war im ersten Versuch rot (HTTP 429 von Maven Central) und nach einem Re-run grün. staging nur Frontend, abgenommen. prod: G7 meldet „v1.9.0 enthält v1.7.1: Promotion“, nur das Frontend. Das JAR von 1.9.0 ist Byte für Byte das von 1.7.1 (`7fc8c8a8…6315`) |
| 5. Rollback auf prod (1.9.0 → 1.7.1) | 14:38 [Gates und prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/49311337678) | 1.7.1/1.9.0 → 1.7.1/1.9.0 | 1.7.1/1.9.0 → 1.7.1/1.7.1 | Annahme: Mit 1.9.0 ist auf prod ein Fehler aufgetaucht. Gates grün, weil 1.7.1 abgenommen ist und sein Prüfbericht noch am Release hängt. Freigabe durch Linus. „Rollback von 1.9.0 auf 1.7.1“, nur das Frontend deployt, Prüfungen gegen prod grün. Auf prod fehlen die Links „Quellcode“ und „Fehler melden“ wieder |

Einrichtung: Vorher hatte das Environment prod keinen Schutz (keine Reviewer, keine Regel für Branches). Linus hat `scripts/github-prod-schutz.sh` ohne Fehler ausgeführt. Danach standen unter „Required Reviewers“ `Flashbibi` und unter „Erlaubte Branches und Tags“ `branch: main`, nachgeprüft mit `gh api repos/Flashbibi/450-tictactest-mvk/environments/prod` und `…/environments/prod/deployment-branch-policies`. Danach wartete jeder Lauf nach prod auf die Freigabe. Linus hat alle fünf Deployments nach prod unter *Review deployments* mit Kommentar freigegeben. Läufe mit roten Gates fragten nicht nach einer Freigabe.

Am Schluss laufen auf staging 1.7.1/1.9.0 und auf prod 1.7.1/1.7.1.

## Nachweis Auftrag 3

Durchgeführt am 25.11.2026 im AWS Learner Lab. Die Links führen zu den Läufen auf GitHub Actions, Uhrzeiten in UTC.

### Die vier Fälle aus Teil 6

| Fall | Auslöser | Lauf | `changes` | deployt | danach Frontend · Backend |
|---|---|---|---|---|---|
| nur Frontend | Tag v1.2.1 | [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45585324563) | backend=false, frontend=true | nur Frontend | 1.2.1 · 1.2.0 |
| nur Backend | Tag v1.2.2 | [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45586431162) | backend=true, frontend=false | nur Backend | 1.2.1 · 1.2.2 |
| beides | Tag v1.3.0 | [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45587892163) | backend=true, frontend=true | beides | 1.3.0 · 1.3.0 |
| Push auf main ohne Tag | Merge von PR #20 | [build](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45584590514) | – | nichts: weder release noch deploy gestartet | unverändert |

Linus hat nach jedem Release im Browser geprüft: bei 1.2.1 und 1.2.2 die Versionen unten auf der Seite, die blaue Überschrift und X rot, O blau im Terminal, bei 1.3.0 die farbigen X und O in den Spielregeln und die grauen freien Felder. Alles stimmte.

Bei 1.2.1 sperrte zuerst der Webfilter des Netzwerks (FortiGuard) die Adresse der Web-Konsole. Die Version des Backends wurde darum nach diesem Release über SSM auf der Instanz gelesen. Danach lief alles über ein anderes Netz. Die Pipeline war nicht betroffen, sie prüft von GitHub aus.

### Tests aus Teil 5 und weitere Prüfungen

| Test | Lauf | Ergebnis |
|---|---|---|
| Rollback: 1.3.0 läuft, 1.2.0 von Hand deployt | [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45588587504) | grün in 37 Sekunden. Frontend und Backend 1.2.0, im Browser schwarze Überschrift und keine Farben |
| zwei Deployments kurz hintereinander | [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45588780420), [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45588798013) | Der zweite Lauf war `pending`, solange der erste lief (09:47:44 bis 09:48:17), und lief danach (09:48:18 bis 09:48:40). Beide grün, danach überall 1.3.0 |
| kaputter Release v1.3.1 | [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45589393361) | wie gewollt rot: `release` und `changes` grün (backend=true, frontend=false), im Job `deploy` scheiterte „Starttest des JARs“ mit „Error: Could not find or load main class ch.bbw.m450.tictactoe.Main“ und „Das JAR aus Release v1.3.1 startet nicht. Nichts wurde deployt, die bisherige Version läuft weiter“. Alle Schritte danach übersprungen, Frontend und Backend weiter 1.3.0 |
| Fix v1.3.2 | [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45590147198) | grün, nur Backend deployt, danach Frontend 1.3.0 und Backend 1.3.2. Vom Start des Laufs nach dem Push des Tags bis zur grünen Versionsprüfung 66 Sekunden |
| ungültige Zugangsdaten, danach scripts/github-secrets.sh und Re-run | [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45590721711) | Versuch 1 rot bei „AWS-Zugangsdaten prüfen“ (`InvalidClientTokenId`, „The security token included in the request is invalid“), alles danach übersprungen. Versuch 2 nach `scripts/github-secrets.sh` grün, Frontend und Backend 1.3.2. Getestet mit einem ungültigen Token, nicht mit einem echt abgelaufenen. Weil das Token zum Test „abgelaufen“ hiess, hat GitHub dieses Wort in der Fehlermeldung als `***` maskiert |
| nach tofu destroy und tofu apply | [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/45593612308) | 9 Ressourcen gelöscht und 9 neu erstellt. In den Variables änderten sich nur `INSTANCE_ID`, `WEB_CONSOLE_URL` und `VERSION_URL`. Danach grün, Frontend und Backend 1.3.2, im Browser gespielt, `tofu plan` meldet „No changes“ |
| Logs | – | in keinem Log von release und deploy Zugangsdaten (11 Logs durchsucht, 0 Treffer) |

## Reflexion und Ausblick: Umgebungen und Promotion

### Der Weg einer Änderung

```
Backend-Änderung (z.B. TicTacToeMain.java)
  Branch → Pull Request → build und coverage-gate grün → Merge auf main (deployt nichts)
  → Version und CHANGELOG (Pull Request) → Tag v1.x.y
  → release: Tests, JAR, Release → changes: backend=true → deploy: Starttest, S3, SSM-Neustart, /version.txt
  → Spieler bekommen beim nächsten Spiel die neue Version

Frontend-Änderung (z.B. style.css)
  Branch → Pull Request → build grün → Merge auf main (deployt nichts)
  → Version und CHANGELOG (Pull Request) → Tag v1.x.y
  → release: Frontend-Archiv, Release → changes: frontend=true → deploy: S3 ohne config.js, alte Dateien weg, prüfen
  → Spieler sehen die neue Seite beim nächsten Laden
```

| automatisch | noch von Hand |
|---|---|
| Tests, JAR, Frontend-Archiv, Release | den Tag setzen: ein Release ist ein bewusster Entscheid |
| erkennen, was sich geändert hat | `tofu apply`, wenn sich `infra/` ändert |
| Backend und Frontend deployen und prüfen | Learner Lab starten und `scripts/github-secrets.sh` nach jeder Session |
| | `scripts/github-variables.sh` nach einem `tofu apply`, das Adressen ändert |
| | Rollback: die Version wählen und starten |

### Mehrere Umgebungen

Damit dieselbe Infrastruktur dreimal entsteht (dev, staging, prod), bräuchte die OpenTofu-Konfiguration:

- eine Variable `environment`, die in jeden Namen und jedes Tag kommt, zum Beispiel `tictactest-dev-artifacts-<Konto-ID>`
- einen eigenen State pro Umgebung, zum Beispiel ein S3-Backend mit einem Schlüssel pro Umgebung oder Workspaces
- eine `.tfvars`-Datei pro Umgebung für das, was sich unterscheidet

| gleich in jeder Umgebung | pro Umgebung verschieden |
|---|---|
| die Konfiguration in `infra/` und damit der Aufbau | Namen, Instanz-ID und Adressen |
| Laufzeit und Dienst (`setup.sh.tftpl`) | Grösse, zum Beispiel `t2.micro` in dev und ein grösserer Typ in prod |
| der Ablauf des Deployments | Zugangsdaten, idealerweise ein eigenes AWS-Konto pro Umgebung |
| | wer deployen darf |

### Promotion-Strategie

```
Tag v1.4.0 → Release (einmal gebaut)
  → dev:      automatisch, sobald der Release steht
  → staging:  automatisch, wenn in dev Starttest und End-to-End-Test grün sind
  → prod:     Knopf mit Freigabe durch eine zweite Person (GitHub Environment prod mit Required Reviewers)
```

- **Dasselbe Artefakt weiterreichen, nicht neu bauen:** Nach prod kommt genau das JAR, das in dev und staging getestet wurde. Ein neuer Build könnte sich unterscheiden, zum Beispiel durch eine andere Version einer Abhängigkeit oder des Compilers, und wäre dann ungetestet. So machen wir es schon heute: deployt wird das JAR aus dem Release.
- **Was ein Deployment auslöst:** dev der Tag. staging ein grüner Test in dev. prod ein Mensch per Knopf. Ein Push auf `main` löst nirgends ein Deployment aus.
- **Prüfung vor der nächsten Umgebung:** der Starttest und die Versionsprüfung wie heute, dazu ein End-to-End-Test gegen die laufende Umgebung, zum Beispiel ein Playwright-Test, der im Browser über das Frontend eine Partie spielt.
- **Wer darf nach prod deployen?** Eine GitHub Environment `prod` mit *Required Reviewers*: Der Job wartet, bis eine berechtigte Person freigibt. Die Zugangsdaten für prod stehen nur in dieser Environment, andere Jobs bekommen sie nicht.
- **Änderungserkennung bei mehreren Umgebungen:** Unser Vergleich mit dem vorherigen Release-Tag setzt voraus, dass die Umgebung den vorherigen Release fährt. Hinkt prod drei Releases hinterher, wäre der Vergleich falsch. Man müsste mit der Version vergleichen, die in dieser Umgebung wirklich läuft, also mit ihrer `/version.txt`. Oder man deployt bei einer Promotion einfach immer beides.

## Deployment von Hand

Das Vorgehen aus Auftrag 2 und die Vorlage für die Pipeline. Seit Auftrag 324-2 gilt es für staging und prod. Alle Befehle laufen in einer Bash im Hauptordner des Repositorys, unter Windows in der Git Bash.

### Voraussetzungen

- Werkzeuge: OpenTofu, AWS CLI v2, GitHub CLI `gh` (angemeldet), `curl` und `unzip`
- Das Learner Lab ist gestartet. Die Zugangsdaten aus *AWS Details → AWS CLI* stehen in `~/.aws/credentials`. Sie gelten nur für diese Session und kommen nie ins Repository.
- Prüfen: `aws sts get-caller-identity` zeigt ein Konto und die Rolle `voclabs`.

### 0. Umgebung wählen und Infrastruktur erstellen

```bash
ENV=prod                           # oder staging
tf() { tofu -chdir="infra/envs/$ENV" "$@"; }   # alle tofu-Befehle für diese Umgebung
```

Nur beim ersten Mal und nach `tofu destroy`:

```bash
tf init
tf apply
scripts/github-variables.sh "$ENV"   # für die Pipeline: Outputs als Variables des Environments
```

`apply` legt die beiden Buckets mit der AWS CLI an, der Grund steht in [`INFRASTRUKTUR.md`](../INFRASTRUKTUR.md). Eine neue Instanz richtet sich beim ersten Start selbst ein (`infra/modules/tictactest/setup.sh.tftpl`). Das dauert einige Minuten. Fertig ist sie, wenn die Web-Konsole antwortet:

```bash
until curl -fs -o /dev/null "$(tf output -raw web_console_url)"; do sleep 10; done
```

### 1. Version wählen und Werte aus OpenTofu holen

```bash
VERSION=1.4.0                      # Version des Releases, ohne „v“

INSTANCE_ID=$(tf output -raw instance_id)
ARTIFACTS_BUCKET=$(tf output -raw artifacts_bucket)
FRONTEND_BUCKET=$(tf output -raw frontend_bucket)
export AWS_DEFAULT_REGION=$(tf output -raw region)
```

Die Outputs sind die Schnittstelle zwischen Infrastruktur und Deployment. Die Namen der Buckets enthalten die Konto-ID, darum stehen sie nirgends fest im Code.

### 2. Release herunterladen

```bash
WORK=$(mktemp -d)
gh release download "v$VERSION" --repo Flashbibi/450-tictactest-mvk --dir "$WORK"
ls "$WORK"                         # tictactest-<Version>.jar und tictactest-frontend-<Version>.zip
```

Deployt wird nur, was im Release liegt. Gebaut wird hier nichts.

### 3. Backend deployen

```bash
aws s3 cp "$WORK/tictactest-$VERSION.jar" "s3://$ARTIFACTS_BUCKET/backend/tictactest.jar"
echo "$VERSION" | aws s3 cp - "s3://$ARTIFACTS_BUCKET/backend/version.txt"

COMMAND_ID=$(aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --document-name AWS-RunShellScript \
  --parameters 'commands=["systemctl restart tictactest"]' \
  --query Command.CommandId --output text | tr -d '\r')
aws ssm wait command-executed --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID"
```

- JAR und Version kommen in den **privaten** Artefakt-Bucket, immer unter demselben Namen. Was dort liegt, ist die deployte Version.
- Der Dienst holt beides vor **jedem** Start aus dem Bucket (`ExecStartPre`). Der Neustart lädt also die neue Version. Auch nach einem Neustart der Instanz läuft so wieder genau diese Version.
- Den Neustart schickt **SSM** (AWS Systems Manager) an die Instanz, ohne SSH. `wait` wartet, bis der Befehl fertig ist, und bricht mit einem Fehler ab, wenn er fehlschlägt.
- `tr -d '\r'`: Unter Windows endet die Ausgabe der AWS CLI mit einem Wagenrücklauf. Ohne `tr` gehört er zur Command-ID, und `wait` findet den Befehl nicht.
- Laufende Spiele werden beim Neustart beendet.

### 4. Frontend deployen

```bash
unzip -q "$WORK/tictactest-frontend-$VERSION.zip" -d "$WORK/frontend"
aws s3 cp "$WORK/frontend/" "s3://$FRONTEND_BUCKET/" --recursive --exclude config.js --cache-control no-cache
aws s3 sync "$WORK/frontend/" "s3://$FRONTEND_BUCKET/" --delete --exclude config.js --cache-control no-cache
```

- `--exclude config.js`: Die `config.js` im Archiv zeigt auf `localhost`. Die richtige schreibt OpenTofu mit der Adresse der Instanz in den Bucket. Das Deployment darf sie weder überschreiben noch löschen.
- Zuerst `cp`, dann `sync --delete`: `cp` lädt immer alle Dateien hoch. `sync` allein vergleicht nur Grösse und Datum und würde bei einem Rollback die gleich grosse, aber ältere `version.txt` überspringen. Danach löscht `sync --delete` nur noch, was es in dieser Version nicht mehr gibt.
- `--cache-control no-cache`: Der Browser fragt bei jedem Laden nach, ob es eine neue Version gibt.

### 5. Prüfen

```bash
curl -s "$(tf output -raw version_url)"                 # Backend: die neue Version
curl -s "$(tf output -raw frontend_url)/version.txt"    # Frontend: die neue Version
curl -s "$(tf output -raw frontend_url)/config.js"      # die Elastic IP und die Umgebung, nicht localhost
tf plan                                                 # No changes.
```

Danach `frontend_url` im Browser öffnen und eine Partie spielen. Unten müssen Frontend und Backend die neue Version zeigen.

`tofu plan` muss „No changes“ melden: Das Deployment hat nur Dateien in Buckets geändert, die OpenTofu nicht verwaltet, und `config.js` nicht angefasst.

### 6. Aufräumen

```bash
rm -r "$WORK"
```

### Fehlersuche

Befehle auf der Instanz laufen ebenfalls über SSM. Die Ausgabe holt `get-command-invocation`:

```bash
COMMAND_ID=$(aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --document-name AWS-RunShellScript \
  --parameters 'commands=["systemctl status tictactest nginx --no-pager","journalctl -u tictactest -n 30 --no-pager","tail -n 30 /var/log/cloud-init-output.log"]' \
  --query Command.CommandId --output text | tr -d '\r')
aws ssm wait command-executed --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID"
aws ssm get-command-invocation --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" \
  --query StandardOutputContent --output text
```

| Symptom | Ursache | Lösung |
|---|---|---|
| `curl` auf die Web-Konsole antwortet nicht | die Einrichtung läuft noch oder ist fehlgeschlagen | warten, sonst `/var/log/cloud-init-output.log` lesen |
| `version.txt` gibt 404 | noch nichts deployt, der Artefakt-Bucket ist leer | Schritte 2 und 3 |
| `send-command` meldet `InvalidInstanceId` | der SSM-Agent auf der Instanz hat sich noch nicht gemeldet, oder die Instanz ist gestoppt | eine Minute warten, Learner Lab starten |
| `ExpiredToken` | die Learner-Lab-Session ist abgelaufen | Lab starten, neue Zugangsdaten eintragen, für die Pipeline `scripts/github-secrets.sh` |

### SSM oder SSH für die Pipeline?

| | SSM (gewählt) | SSH |
|---|---|---|
| Offene Ports | keine. Der SSM-Agent baut die Verbindung von der Instanz aus auf | Port 22, für GitHub Actions praktisch für alle (die Adressen der Runner wechseln) |
| Geheimnisse in GitHub | nur die AWS-Zugangsdaten, die das Deployment für S3 sowieso braucht | zusätzlich ein privater SSH-Schlüssel |
| Berechtigung | über IAM, jeder Befehl wird in AWS protokolliert | wer den Schlüssel hat, kann alles, was der Benutzer darf |
| Bedienung | asynchron: Befehl schicken, warten, Ausgabe abholen | direkt, die Ausgabe kommt sofort |
| Voraussetzung | SSM-Agent (in Amazon Linux vorinstalliert) und Instance Profile | Schlüsselpaar und Benutzer auf der Instanz |

Im Learner Lab gelten die AWS-Zugangsdaten nur für eine Session. Die Pipeline braucht sie trotzdem für S3, mit SSM kommt kein weiteres Geheimnis dazu.
