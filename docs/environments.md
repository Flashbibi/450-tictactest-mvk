# Umgebungskonzept

M324, Auftrag 324-1 · Stand: 02.12.2026

Heute gibt es den DevContainer und eine Umgebung in AWS (Web-App-Auftrag 2). In Auftrag 324-2 wird die bestehende AWS-Umgebung zu **staging**, und **prod** kommt neu dazu.

## Umgebungsmatrix

✅ setzen wir in diesem Projekt um, heute schon oder in 324-2 und 324-3 · 💭 gilt nur im Konzept · eigene Zeilen sind *kursiv*

| Kriterium | dev | staging | prod | Projekt |
|---|---|---|---|---|
| Zweck | entwickeln, ausprobieren | einen Release prüfen und abnehmen, bevor Spielende ihn sehen | TicTacTest für alle Spielenden betreiben | ✅ |
| Wer benutzt die Umgebung? | Entwicklerinnen und Entwickler, jede und jeder im eigenen DevContainer | Entwickler und Lehrperson, für die Abnahme | Spielerinnen und Spieler | ✅ |
| Wo läuft sie? | Devcontainer, lokal | AWS (bestehende Umgebung) | AWS (neu) | ✅ |
| Was wird deployt (lokaler Build oder Release-Artefakt)? | lokaler Build (`./gradlew run`). Die Web-Konsole startet ein Release-JAR (`webkonsole/start.sh`) | die Release-Artefakte aus GitHub: `tictactest-<Version>.jar` und `tictactest-frontend-<Version>.zip` | **dieselben** Artefakte, die auf staging abgenommen wurden. Für prod wird nichts neu gebaut | ✅ |
| Was löst ein Deployment aus? | Entwickler von Hand | ein Release (Tag `v*`) | eine Freigabe von Hand nach der Abnahme auf staging (Knopf in GitHub Actions) | ✅ |
| Debug-Ausgaben, Fehlermeldungen, Log-Level | alles sichtbar, Stacktraces direkt in der Konsole | gleich wie prod, sonst sagt die Abnahme nichts | keine Stacktraces für Spielende, Fehler nur im Log (`journalctl -u tictactest`, nginx) | ✅ 💭 |
| Daten: Welche gibt es, dürfen sie verloren gehen? Backup? | Testdaten, dürfen verloren gehen, kein Backup | Testdaten, nie echte Spielstände. Dürfen verloren gehen, kein Backup | echte Spielstände und Rangliste. Dürfen nicht verloren gehen: Backup täglich, Wiederherstellen getestet | 💭 |
| Zugriff: Wer darf was (Applikation, Logs, SSH)? | alles, eigener Rechner | App: Entwickler und Lehrperson · Logs: Entwickler über SSM · SSH: niemand | App: alle · Logs: nur wer den Betrieb macht, über SSM · SSH: niemand · deployen darf nur die Pipeline | ✅ 💭 |
| Grösse der Infrastruktur | ein DevContainer auf dem eigenen Rechner | 1 EC2 `t2.micro` mit Elastic IP, 2 S3-Buckets | gleich wie staging | ✅ |
| Darf die Umgebung jederzeit abgebaut werden? | ja | ja, ausser während einer Abnahme. `tofu apply` und ein Deployment von Hand bauen sie in Minuten wieder auf | nein, das wäre ein Ausfall für alle Spielenden | ✅ |
| Woran erkennt man, in welcher Umgebung man ist? | `localhost` in der Adresse, Version `dev` unten auf der Seite | gelbes Banner „STAGING“, `[staging]` im Seitentitel, `staging` in Namen und Tags | kein Banner, `prod` in Namen und Tags | ✅ |
| *Betriebssystem, Java, ttyd* | Alpine, Zulu JDK 25, ttyd aus dem Alpine-Paket | Amazon Linux 2023, Corretto 25, ttyd 1.7.7 | gleich wie staging | ✅ |
| *Konfiguration* | `frontend/config.js` aus dem Repo, zeigt auf `localhost:8080` | `config.js` von OpenTofu, GitHub Variables für staging | eigenes `config.js` von OpenTofu, eigene Variables | ✅ |
| *Welche Version läuft?* | der Stand im Arbeitsverzeichnis | der neueste Release | der letzte freigegebene Release, oft älter als auf staging | ✅ |
| *Kosten* | keine | rund 4 USD im Monat vom Learner-Lab-Guthaben, vor allem Elastic IP und Disk, auch bei pausiertem Lab | nochmals gleich viel | ✅ |

Nur im Konzept (💭):

- **Log-Level:** TicTacTest hat kein Logging. Stürzt das Spiel ab, steht der Stacktrace heute im Terminal der Spielenden. Das zu ändern hiesse den Originalcode ändern. Die Logs von ttyd und nginx gibt es schon.
- **Daten:** TicTacTest speichert nichts. Die Zeile gilt für den Fall, dass es Spielstände oder eine Rangliste gäbe.
- **Zugriff:** Das Learner Lab hat nur eine Rolle. Wer ins Lab kommt, darf in jeder Umgebung alles, und staging ist wie prod öffentlich erreichbar. Umgesetzt ist, dass niemand per SSH auf eine Instanz kommt: Offen ist nur Port 80, Befehle laufen über SSM.
- **Verfügbarkeit:** Ausserhalb einer Lab-Session sind alle Instanzen gestoppt, auch prod. Ein echtes prod liefe immer.

### staging und prod: gleich oder verschieden?

Eine Abnahme auf staging sagt nur etwas über prod aus, wenn beide gleich aufgebaut sind. Darum entstehen beide aus demselben Code in `infra/`, nur mit einem anderen Wert für `environment` und je einem eigenen State.

**Muss gleich sein:**

- **Artefakt:** dasselbe JAR und dasselbe Frontend-ZIP aus dem GitHub-Release (build once, deploy many)
- **Betriebssystem und Software:** Amazon Linux 2023, Corretto 25, ttyd 1.7.7 mit derselben Prüfsumme, dieselbe nginx-Konfiguration und dieselbe systemd-Unit
- **Netzwerk:** Port 80 rein, Port 443 raus, kein SSH. Frontend als S3-Website, Backend auf EC2 hinter einer Elastic IP
- **Grösse:** `t2.micro`, höchstens 10 Spielende gleichzeitig
- **Deployment:** derselbe Workflow `deploy.yml`, nur mit den Variables der Umgebung

**Darf oder muss sich unterscheiden:**

| Unterschied | kommt aus |
|---|---|
| Adresse der Web-Konsole in `config.js` | Konfiguration, OpenTofu schreibt sie |
| Umgebungsname und Banner „STAGING“ | Konfiguration (`config.js`) |
| Elastic IP, Bucket-Namen, Instanz-ID, Tag `Environment` | Infrastruktur: eigene Ressourcen und eigener State pro Umgebung |
| GitHub Variables, wer deployen darf | Konfiguration in GitHub (Environments `staging` und `prod`) |
| Version, die gerade läuft | Promotion: prod bekommt eine Version erst nach der Abnahme |
| Daten, wenn es welche gäbe | Infrastruktur: eigene Datenbank pro Umgebung |

Aus dem **Artefakt** kommt kein Unterschied. Das Frontend-ZIP enthält zwar das `config.js` für dev, aber das Deployment lädt es nie hoch (`--exclude config.js`). Jede Umgebung behält ihr eigenes.

### Nicht aus Versehen auf prod testen

- staging zeigt oben ein gelbes Banner „STAGING“ und `[staging]` im Seitentitel. prod hat kein Banner.
- Namen und Tags aller Ressourcen enthalten die Umgebung, zum Beispiel `Environment = prod`.
- Nach prod deployt nur die Pipeline, und nur nach einer Freigabe von Hand. Für eine Abnahme muss niemand prod öffnen.
- Getestet und abgenommen wird nur auf staging. Auf prod wird nach einem Deployment nur geprüft, ob die richtige Version läuft (`/version.txt`).
