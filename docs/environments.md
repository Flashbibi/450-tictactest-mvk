# Umgebungskonzept

M324, Aufträge 324-1 und 324-2 · Stand: 09.12.2026

Bis Auftrag 324-2 gab es den DevContainer und eine Umgebung in AWS (Web-App-Auftrag 2). Seither ist die bestehende AWS-Umgebung **staging**, und **prod** ist neu dazugekommen ([Umsetzung](#umsetzung-staging-und-prod-auftrag-324-2)). Der Ausblick am Ende von [`deployment.md`](deployment.md) hatte noch drei Umgebungen in AWS. Ab jetzt gilt dieses Konzept: dev ist der DevContainer.

## Wozu mehrere Umgebungen?

### Was gehört zu unserer AWS-Umgebung?

| Bestandteil | bei uns |
|---|---|
| Infrastruktur | EC2-Instanz `t2.micro` mit Amazon Linux 2023, Elastic IP und Security Group. Darauf Corretto 25, ttyd, nginx und der Dienst `tictactest`. Frontend-Bucket als S3-Website, privater Artefakt-Bucket, das Instance Profile für S3 und SSM. Beschrieben in `infra/`, festgehalten im OpenTofu-State |
| Konfiguration | `config.js` mit der Adresse der Web-Konsole. Die Werte in `infra/modules/tictactest/variables.tf` (Region, Instanztyp, `max_clients`, ttyd-Version). GitHub Variables (Bucket-Namen, Instanz-ID, URLs) und Secrets (Zugangsdaten der Lab-Session) |
| Artefakt | `tictactest-<Version>.jar` im Artefakt-Bucket und der Inhalt von `tictactest-frontend-<Version>.zip` im Frontend-Bucket, beide aus dem GitHub-Release. `version.txt` zeigt, welche Version läuft |
| Daten | keine Spieldaten, TicTacTest speichert nichts. Nur die Logs von ttyd und nginx auf der Instanz, sie gehen beim Abbau verloren |
| Personen | Der Entwickler baut und betreibt sie (Learner Lab, Secrets, Variables). Die Pipeline deployt mit den Zugangsdaten aus den Secrets. Die Lehrperson schaut sie an, die Klasse spielt |

### Was hätte eine zweite Umgebung verhindert?

| Problem aus den Web-App-Aufträgen | mit staging verhindert? |
|---|---|
| 1.3.1 startet nicht, das Manifest ist kaputt | **ja.** Hier stoppte schon der Starttest das Deployment. Was der Starttest nicht findet, fiele auf staging bei der Abnahme auf |
| Jede Änderung, zum Beispiel die Farben in 1.3.0, war ohne Abnahme sofort für alle live | **ja**, man schaut sie zuerst auf staging an |
| Experiment 3 (`destroy`, `apply`): neue Adresse, 404 bis zum neuen Deployment | **ja**, Experimente macht man auf staging |
| Experiment 2 (`max_clients`): Instanz ersetzt, rund 2 Minuten weg | **teilweise.** staging zeigt den Unterbruch vorher. Auf prod kommt er trotzdem, aber angekündigt |
| Der erste `apply` scheitert an der Service Control Policy des Learner Labs | **nein**, staging und prod laufen im selben Lab mit denselben Regeln |
| Die Instanz stoppt, wenn die Lab-Session endet (Experiment 1) | **nein**, das trifft jede Umgebung im Lab |
| GitHub Actions gesperrt, Maven Central mit HTTP 429, abgelaufene Zugangsdaten | **nein**, das betrifft die Pipeline, nicht eine Umgebung |
| Der Webfilter (FortiGuard) sperrt die Web-Konsole | **nein**, das liegt am Netz der Person, die spielt |

### Warum genügt es nicht, lokal zu prüfen?

- Lokal läuft der eigene Build, nicht das Release-Artefakt. Bei 1.3.1 liefen `./gradlew check` und `./gradlew run` ohne Fehler, denn sie brauchen das Manifest nicht. Erst `java -jar` mit dem JAR aus dem Release scheiterte.
- Der DevContainer ist anders gebaut: Alpine und Zulu statt Amazon Linux und Corretto, `jwebserver` statt S3-Website, `localhost` statt Elastic IP.
- Was es nur in AWS gibt, prüft man lokal gar nicht: die Security Group, die Rechte des Instance Profiles, die Regeln des Learner Labs, die Adresse in `config.js`.

### Warum nicht direkt auf prod testen?

- Ein Fehler trifft sofort alle Spielenden.
- Tests verändern die Umgebung. Experiment 3 brachte eine neue Adresse und 4 Minuten 46 Sekunden ohne Spiel. Gäbe es Daten, landeten Testpartien in der echten Rangliste.
- Ein Rollback hilft erst danach. Er dauert bei uns 37 Sekunden, und was Spielende bis dahin erlebt haben, macht er nicht rückgängig.

### Wer arbeitet wo, und wer bemerkt einen Fehler?

| | wer arbeitet dort | wer bemerkt einen Fehler |
|---|---|---|
| dev | der Entwickler | der Entwickler selbst und die Tests |
| staging | Entwickler und Lehrperson bei der Abnahme, die Pipeline | die Pipeline (Starttest, Versionsprüfung) oder wer abnimmt, bevor Spielende etwas merken |
| prod | die Spielenden, der Entwickler nur für Logs und Rollback | meist zuerst die Spielenden, denn es gibt keine Überwachung |

### Was wird komplizierter?

- **Doppelte Infrastruktur und Kosten:** zwei Instanzen, vier Buckets, zwei Elastic IPs, rund 4 USD im Monat mehr.
- **Mehr Konfiguration, mehr Verwechslungen:** zwei States, zwei Sätze Variables, zwei `config.js`. Ein `tofu destroy` im falschen State trifft prod.
- **Mehrere Versionen gleichzeitig:** staging und prod fahren verschiedene Versionen. Die Änderungserkennung vergleicht heute mit dem vorherigen Tag, das stimmt für prod nicht mehr. Ein Hotfix braucht einen eigenen Weg.
- **Jede Änderung an der Infrastruktur zweimal:** zuerst auf staging, dann auf prod, sonst laufen die beiden auseinander.

### Genügt manchmal eine Umgebung?

Ja, wenn ein Fehler niemandem schadet und schnell behoben ist: ein Prototyp, eine Demo, ein Lernprojekt. So war es bei TicTacTest bis jetzt: keine echten Spielenden, keine Daten, ein Rollback in 37 Sekunden. Sobald echte Nutzende oder Daten dazukommen oder jemand anderes abnehmen muss, genügt eine nicht mehr.

### Fürs Plenum: unsere drei wichtigsten Gründe

1. **Fehler treffen zuerst staging**, nicht die Spielenden.
2. **Abgenommen wird genau das Artefakt, das danach auf prod läuft**, auf einem System wie prod. Lokal prüft man einen anderen Build auf einem anderen System.
3. **Experimente und Änderungen an der Infrastruktur** lassen sich ausprobieren, ohne dass prod ausfällt.

**Was dadurch komplizierter wird:** Es laufen gleichzeitig verschiedene Versionen, und Pipeline, Änderungserkennung und Hotfixes müssen damit umgehen.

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
| Woran erkennt man, in welcher Umgebung man ist? | `localhost` in der Adresse, Version `dev` unten auf der Seite | gelbes Banner „STAGING“, `[staging]` im Seitentitel, Tag `Environment = staging` | kein Banner, Namen mit `tictactest-prod`, Tag `Environment = prod` | ✅ |
| *Betriebssystem, Java, ttyd* | Alpine, Zulu JDK 25, ttyd aus dem Alpine-Paket | Amazon Linux 2023, Corretto 25, ttyd 1.7.7 | gleich wie staging | ✅ |
| *Konfiguration* | `frontend/config.js` aus dem Repo, zeigt auf `localhost:8080` | `config.js` von OpenTofu, Variables im GitHub Environment staging | eigenes `config.js` von OpenTofu, Variables im Environment prod | ✅ |
| *Welche Version läuft?* | der Stand im Arbeitsverzeichnis | der neueste Release | der letzte freigegebene Release, oft älter als auf staging | ✅ |
| *Kosten* | keine | rund 4 USD im Monat vom Learner-Lab-Guthaben, vor allem Elastic IP und Disk, auch bei pausiertem Lab | nochmals gleich viel | ✅ |

Nur im Konzept (💭):

- **Log-Level:** TicTacTest hat kein Logging. Stürzt das Spiel ab, steht der Stacktrace heute im Terminal der Spielenden. Das zu ändern hiesse den Originalcode ändern. Die Logs von ttyd und nginx gibt es schon.
- **Daten:** TicTacTest speichert nichts. Die Zeile gilt für den Fall, dass es Spielstände oder eine Rangliste gäbe.
- **Zugriff:** Das Learner Lab hat nur eine Rolle. Wer ins Lab kommt, darf in jeder Umgebung alles, und staging ist wie prod öffentlich erreichbar. Umgesetzt ist, dass niemand per SSH auf eine Instanz kommt: Offen ist nur Port 80, Befehle laufen über SSM.
- **Verfügbarkeit:** Ausserhalb einer Lab-Session sind alle Instanzen gestoppt, auch prod. Ein echtes prod liefe immer.

### staging und prod: gleich oder verschieden?

Eine Abnahme auf staging sagt nur etwas über prod aus, wenn beide gleich aufgebaut sind. Darum entstehen beide aus demselben Modul `infra/modules/tictactest`, nur mit einem anderen Wert für `environment` und je einem eigenen State.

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
- Alle Ressourcen tragen das Tag `Environment`, und die Namen von prod beginnen mit `tictactest-prod`.
- Nach prod deployt nur die Pipeline, und nur nach einer Freigabe von Hand. Für eine Abnahme muss niemand prod öffnen.
- Getestet und abgenommen wird nur auf staging. Auf prod wird nach einem Deployment nur geprüft, ob die richtige Version läuft (`/version.txt`).

## Szenarien

In den Tabellen steht, welche Version wo läuft. ◆ ist ein Entscheidungspunkt.

### A: Normale Promotion

| Schritt | `main` | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 + 3 Commits | lokal | v1.2.0 | v1.2.0 |
| Tag `v1.3.0` auf main, Release | v1.3.0 | lokal | v1.3.0, automatisch | v1.2.0 |
| ◆ Abnahme bestanden, ◆ Freigabe | v1.3.0 | lokal | v1.3.0 | v1.3.0 |

- **Artefakt:** das JAR und das Frontend-ZIP aus dem GitHub-Release v1.3.0. Für prod wird nichts neu gebaut. Ein neuer Build wäre ein anderes Artefakt, zum Beispiel mit einer anderen Version einer Abhängigkeit, und damit ungetestet.
- **Auslöser:** Ein Push startet nur Build und Tests. Der Tag `v*` startet den Release und das Deployment nach staging. Nach prod geht es nur per Knopf mit Freigabe.
- **Entscheidungspunkte:** Checks im PR, Starttest und Versionsprüfung beim Deployment, Abnahme auf staging, Freigabe für prod. Alle stehen im Promotion-Ablauf unten.

### B: Abgelehnter Release

| Schritt | `main` | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 | lokal | v1.2.0 | v1.2.0 |
| Release v1.3.0, nur Backend | v1.3.0 | lokal | Backend 1.3.0, Frontend 1.2.0 | v1.2.0 |
| ◆ Abnahme: abgelehnt | v1.3.0 + Korrektur | lokal | v1.3.0, abgelehnt | v1.2.0 |
| Release v1.4.0: Korrektur und neues Frontend | v1.4.0 | lokal | v1.4.0 | v1.2.0 |
| ◆ Abnahme bestanden, ◆ Freigabe | v1.4.0 | lokal | v1.4.0 | v1.4.0 |

- **Nach prod müssen beide Teile.** prod hat noch 1.2.0. Seither haben sich das Backend (1.3.0 und Korrektur) und das Frontend (1.4.0) geändert. v1.3.0 kommt nie nach prod.
- **Der Vergleich mit dem vorherigen Tag stimmt nicht mehr.** `scripts/changes.sh` vergleicht v1.4.0 mit v1.3.0 und meldet „nur Frontend“. prod bekäme das neue Frontend mit dem Backend 1.2.0. Künftig vergleichen wir mit der Version, die **in der Zielumgebung läuft**: Frontend und Backend je mit ihrer eigenen `version.txt`.

### C: Hotfix

prod hat v1.2.0 und einen dringenden Fehler. Auf staging ist v1.3.0 in der Abnahme, auf `main` liegen unfertige Commits für v1.4.0.

| Schritt | `main` | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.3.0 + Commits für v1.4.0 | lokal | v1.3.0, in Abnahme | v1.2.0, Fehler gemeldet |
| Branch `hotfix/1.2.1` von `v1.2.0`, Fix, Tag `v1.2.1` | unverändert | `hotfix/1.2.1` | v1.2.1, automatisch | v1.2.0 |
| ◆ Abnahme, ◆ Freigabe | unverändert | | v1.2.1 | **v1.2.1** |
| Branch `hotfix/1.3.1` von `v1.3.0`, `hotfix/1.2.1` hineingemergt, Tag `v1.3.1` | unverändert | `hotfix/1.3.1` | v1.3.1, Abnahme beginnt neu | v1.2.1 |
| `hotfix/1.3.1` per PR in main gemergt | v1.3.1 + Commits für v1.4.0 | lokal | v1.3.1 | v1.2.1 |
| ◆ Abnahme, ◆ Freigabe | | lokal | v1.3.1 | v1.3.1 |

```mermaid
gitGraph
  commit id: "1.2.0" tag: "v1.2.0"
  branch hotfix/1.2.1
  checkout main
  commit id: "1.3.0" tag: "v1.3.0"
  branch hotfix/1.3.1
  checkout main
  commit id: "unfertig für 1.4.0"
  checkout hotfix/1.2.1
  commit id: "Fix" tag: "v1.2.1"
  checkout hotfix/1.3.1
  merge hotfix/1.2.1 tag: "v1.3.1"
  checkout main
  merge hotfix/1.3.1
  commit id: "weiter für 1.4.0"
```

1. **Ausgangsstand:** der Tag in prod, `v1.2.0`. Ein Fix auf main mit neuem Release brächte v1.3.0 und die unfertigen Commits für v1.4.0 ungeprüft nach prod.
2. **Version:** v1.2.1, ein Patch nach SemVer. Der Tag kommt auf den Fix im Branch `hotfix/1.2.1`, nicht auf main.
3. **Wo testen:**

   | Möglichkeit | Vorteil | Nachteil |
   |---|---|---|
   | **staging kurz mit v1.2.1 belegen (gewählt)** | wie prod gebaut, nichts aufzubauen, passiert beim Tag automatisch | die Abnahme von v1.3.0 wird unterbrochen |
   | zweites staging nur für den Hotfix (`tofu apply` mit `environment = hotfix`) | die Abnahme von v1.3.0 läuft weiter | dauert Minuten, kostet, noch ein State und noch Variables |
   | nur lokal | am schnellsten | prüft weder das Release-Artefakt noch ein System wie prod |

   Danach bekommt staging v1.3.1, also v1.3.0 mit dem Fix, und die Abnahme beginnt neu.
4. **Zurück nach main:** `hotfix/1.3.1` enthält `hotfix/1.2.1` und kommt per PR in main. Konflikte gibt es bei der Version in `build.gradle` und im CHANGELOG, die löst man von Hand. Vergisst man den Merge, bringt die nächste Promotion von main den Fehler zurück nach prod.
5. **v1.3.0 ohne Fix nach prod?** Nein, der Fehler käme zurück. Darum v1.3.1: Branch von `v1.3.0`, `hotfix/1.2.1` hineinmergen, neuer Tag. Wir mergen statt cherry-picken. So ist v1.2.1 ein Vorfahre von v1.3.1, und die Pipeline kann vor jeder Promotion prüfen, dass nichts aus prod fehlt: `git merge-base --is-ancestor v1.2.1 v1.3.1`. *Umgesetzt in Auftrag 324-3 einfacher:* Der Hotfix-Branch kommt per Merge in `main`, der nächste Release von `main` enthält den Fix und ersetzt v1.3.0. Die Pipeline lässt v1.3.0 nicht mehr nach prod, weil v1.2.1 kein Vorfahre ist (Gate G7).
6. **Was heute davon ausgeht, dass jeder Tag auf main liegt** (Vermutungen, wir prüfen sie in Auftrag 324-3):
   - `scripts/changes.sh` vergleicht mit dem vorherigen Tag in der Historie. Für v1.2.1 ist das v1.2.0, auf staging läuft aber v1.3.0. staging bekäme nur das Backend 1.2.1 und behielte das Frontend 1.3.0.
   - `gh release create` macht v1.2.1 vielleicht zum „Latest“ Release, obwohl v1.3.0 neuer ist.
   - Der CHANGELOG auf main kennt 1.2.1 erst nach dem Merge, und `build.gradle` hat auf main schon eine höhere Version.
   - `RELEASE.md` beschreibt nur Releases von main.

**Vorgehen verglichen:**

| Vorgehen | so geht es | für uns |
|---|---|---|
| Fix forward, trunk-based | Fix auf main, nächster Release von main | nein, main hat unfertige Commits |
| **Hotfix-Branch** (aus GitFlow) | Branch vom Tag in prod, Fix und Tag dort, danach in main mergen | **gewählt:** ein kurzlebiger Branch, sonst bleibt alles wie heute |
| Release-Branches | ein dauerhafter Branch pro Version, Fixes per cherry-pick | nein, zu viele Branches für ein kleines Projekt |
| GitFlow komplett | `develop`, `release/*`, `hotfix/*`, `main` nur für Releases | nein, zu viel Ablauf für ein kleines Projekt |

### D: Rollback oder Hotfix?

| Schritt | `main` | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.4.0 | lokal | v1.4.0 | v1.4.0, Fehler |
| Rollback | v1.4.0 | lokal | v1.4.0, bleibt zur Analyse | v1.3.1 |
| Release v1.4.1 mit dem Fix | v1.4.1 | lokal | v1.4.1 | v1.3.1 |
| ◆ Abnahme, ◆ Freigabe | v1.4.1 | lokal | v1.4.1 | v1.4.1 |

- **Rollback genügt,** wenn der Fehler mit 1.4.0 kam und die Version davor ohne ihn lief. **Hotfix braucht es,** wenn der Fehler schon in 1.3.x steckt, wenn 1.4.0 etwas enthält, das nicht zurück darf (zum Beispiel einen Sicherheitsfix), oder wenn die Daten nicht mehr zur alten Version passen.
- **Schneller** ist der Rollback: ein Knopf, 37 Sekunden, und das Artefakt lief schon auf prod. **Riskanter** ist der Hotfix: neuer Code unter Zeitdruck. Darum geht auch er über staging.
- **Technisch:** `deploy.yml` von Hand starten, mit der Version, die vorher auf prod lief. Hier ist das v1.3.1, nicht v1.3.0, sonst fehlt der Fix aus Szenario C. Das Artefakt kommt aus dem GitHub-Release. Die Änderungserkennung vergleicht mit dem, was auf prod läuft (1.4.0), und deployt nur die geänderten Teile. Der vorherige Tag wäre hier falsch: Vor v1.3.1 liegt v1.3.0.
- **Mit Spielständen und neuem Datenformat in 1.4.0:** 1.3.1 kann die Daten nicht lesen, die 1.4.0 geschrieben hat. Ein Rollback machte sie kaputt. Darum ändert man ein Datenformat nur abwärtskompatibel (zuerst nur ergänzen, Altes erst später entfernen), macht vor jedem Deployment nach prod ein Backup und wählt im Zweifel den Hotfix.

## Unser Ablauf

### Promotion

```mermaid
flowchart TD
  A["dev: entwickeln im DevContainer"] -->|Pull Request| B{"build, coverage-gate"}
  B -->|"Merge in main, Tag v*"| C["Release: JAR und Frontend-ZIP, einmal gebaut"]
  C -->|automatisch| D{"Starttest"}
  D --> E["staging: deployen"]
  E --> F{"Versionsprüfung, Abnahme"}
  F -->|Knopf| G{"Freigabe, Version in prod ist Vorfahre"}
  G -->|dasselbe Artefakt| H["prod: deployen"]
  H --> I{"Versionsprüfung"}
  I -->|rot| J["Rollback"]
```

- Die Rauten sind die Entscheidungspunkte. Was dort geprüft wird und wer entscheidet, legt das Testkonzept fest ([`TESTKONZEPT.md`](../TESTKONZEPT.md), Auftrag 450-1).
- Verglichen wird immer mit der Version, die in der Zielumgebung läuft, für Frontend und Backend je mit ihrer `version.txt`.

### Branching und Tagging

- Entwickelt wird auf Branches. Nach `main` kommt alles per PR, wie heute.
- Ein normaler Release wird auf `main` getaggt: `vX.Y.Z` nach SemVer, wie in [`RELEASE.md`](../RELEASE.md).
- Ein Hotfix entsteht auf `hotfix/<neue Version>`, abgezweigt vom Tag, den er korrigiert. Der Tag kommt auf diesen Branch.
- Zurück nach main kommt ein Fix per Merge, nie per cherry-pick. So bleibt die Version in prod Vorfahre jeder neuen Version, und die Pipeline prüft das vor jeder Promotion.
- Tags werden nie verschoben oder gelöscht.

### Hotfix-Weg

```mermaid
flowchart TD
  A["Fehlerbericht aus prod"] --> B["Version in prod lesen: /version.txt, z.B. 1.2.0"]
  B --> C["Branch hotfix/1.2.1 von v1.2.0"]
  C --> D["Fix und ein Test, der den Fehler zeigt"]
  D --> E["Version und CHANGELOG auf 1.2.1, Tag v1.2.1"]
  E -->|automatisch| F["staging: v1.2.1"]
  F --> G{"Abnahme, Freigabe"}
  G --> H["prod: v1.2.1"]
  H --> M["Hotfix-Branch per Merge in main"]
  M --> N["nächster Release von main mit dem Fix: staging, Abnahme, prod"]
```

Umgesetzt in Auftrag 324-3, Schritt für Schritt als Anleitung in [`deployment.md`](deployment.md#hotfix-anleitung-für-den-notfall).

### Rollback

- **Wann:** Der Fehler kam mit dem neuen Release, und die Version davor lief ohne ihn. Sonst Hotfix.
- **Wie:** `deploy.yml` von Hand starten, Umgebung prod, mit der Version, die vorher auf prod lief. Das Artefakt kommt aus dem GitHub-Release. Die Pipeline deployt die geänderten Teile und prüft `/version.txt`.
- **Wohin:** nur prod. staging behält die fehlerhafte Version, damit man den Fehler dort untersuchen kann.
- **Danach:** der Fix über den normalen Weg oder den Hotfix-Weg. Die Prüfung auf den Vorfahren gilt für den Rollback nicht, er geht absichtlich zurück.

## Umsetzung: staging und prod (Auftrag 324-2)

```
infra/
├─ modules/tictactest/   alle Ressourcen, nur einmal beschrieben
├─ envs/staging/         Provider, Werte von staging, moved.tf, eigener State
└─ envs/prod/            Provider, Werte von prod, loeschschutz.tf, eigener State
```

### Ansatz

| | **Modul + Ordner pro Umgebung (gewählt)** | Root-Modul + `.tfvars` | Workspaces |
|---|---|---|---|
| So geht es | Das Modul beschreibt die Ressourcen. `infra/envs/staging` und `infra/envs/prod` rufen es mit ihren Werten auf, jeder Ordner hat seinen State | derselbe Code, `tofu apply -var-file=prod.tfvars`. Den State trennt erst `-backend-config` oder `-state`, sonst landen beide Umgebungen im selben | derselbe Code, `tofu workspace select prod`. Jeder Workspace hat seinen State in `terraform.tfstate.d/` |
| `tofu destroy` in der falschen Umgebung | Die Umgebung steht im Befehl (`-chdir=infra/envs/prod`). Auf prod bricht es trotzdem ab, wegen des Löschschutzes | Vertauscht man Datei oder State, landen die Werte der einen Umgebung im State der anderen. Ein vergessenes `-state` genügt | Der Befehl zeigt nicht, welcher Workspace gewählt ist. Ein `destroy` im falschen löscht prod |
| Bestehende Umgebung übernehmen | State in den Ordner kopieren und 8 `moved`-Blöcke | am einfachsten: Der bisherige State wird der von staging | einfach: den State in den Workspace `staging` schieben (`tofu state push`) |
| `prevent_destroy` nur für prod | geht, mit einer Ressource nur im Ordner von prod | geht nicht | geht nicht |

`prevent_destroy` braucht einen festen Wert, keine Variable. Bei `.tfvars` und bei Workspaces ist der Code für beide Umgebungen derselbe, also gälte der Schutz für beide oder für keine.

**Entscheid: Modul + Ordner pro Umgebung.** Die Umgebung steht in jedem Befehl, die States sind durch die Ordner getrennt, und nur prod hat einen Löschschutz. Die Übernahme braucht etwas mehr Arbeit, aber nur einmal.

### Bestehende Umgebung wird staging

1. Auf dem alten Stand `tofu plan`: No changes, State und Umgebung stimmen überein.
2. State sichern, ausserhalb des Repositorys.
3. Die Dateien aus `infra/` ins Modul verschieben, `infra/envs/staging` mit dem Modulaufruf und [`moved.tf`](../infra/envs/staging/moved.tf) anlegen.
4. `infra/terraform.tfstate` nach `infra/envs/staging/` kopieren, `tofu init` und `tofu plan`.
5. `tofu apply`, danach nochmals `tofu plan`: No changes.

| `tofu plan` | Ergebnis | warum |
|---|---|---|
| ohne `moved` (nur in der Simulation) | 11 to add, 0 to change, 9 to destroy | Für OpenTofu sind `aws_instance.web` und `module.tictactest.aws_instance.web` zwei verschiedene Ressourcen. Die alten Adressen fehlen im Code, also baut es sie ab und die neuen neu: neue IP, leere Buckets |
| mit `moved` | 2 to add, 4 to change, 0 to destroy | Alle 9 Ressourcen sind nur verschoben, ersetzt wird keine |

| Ressource | Änderung bei der Übernahme |
|---|---|
| Instanz, Elastic IP, Security Group | in-place: Tag `Environment = staging`. Bei Instanz und Elastic IP heisst das Tag `Name` jetzt `tictactest-staging` |
| `config.js` | in-place: dazu `environment: "staging"` für das Banner |
| Tags der beiden Buckets | neu, je ein `terraform_data.bucket_tags`. Buckets aus der CLI hatten keine Tags |
| neu erstellt oder ersetzt | nichts. IP, Instanz, Buckets und ihr Inhalt sind dieselben |

**Namen:** Bucket-Namen lassen sich nicht ändern, und die Security Group würde mit einem neuen Präfix ersetzt. Ein Name mit `staging` hiesse neue Buckets und eine neue Adresse des Frontends, und genau das soll die Übernahme verhindern. Darum behält staging seine Namen (`name_prefix = "tictactest"`) und gehört über das Tag `Environment` zu staging. prod heisst `tictactest-prod-…`. In Kauf genommen haben wir nur Änderungen an Tags, die gehen ohne Neubau.

`moved.tf` bleibt im Ordner von staging. Bei einem neuen State, zum Beispiel nach `tofu destroy`, tut es nichts.

### prod

- Dieselben Ressourcen aus dem Modul, im Ordner `infra/envs/prod` mit eigenem State: 12 Ressourcen, 11 aus dem Modul und der Löschschutz.
- Ein Deployment erstellt weiterhin keine Infrastruktur. Es lädt nur Dateien in die Buckets und startet den Dienst neu.
- Der Release kam von Hand nach prod, mit den Schritten aus [`deployment.md`](deployment.md#deployment-von-hand). Automatisch nach prod geht es erst mit der Promotion in Auftrag 324-3.

**Löschschutz:** [`loeschschutz.tf`](../infra/envs/prod/loeschschutz.tf) hängt an Instanz, Elastic IP und beiden Buckets. Ein `tofu destroy` oder ein Plan, der eines davon ersetzen würde, bricht mit „Resource instance cannot be destroyed“ ab, bevor etwas passiert. prod absichtlich abbauen: die Datei löschen, dann `tofu destroy`.

### Unterschiede zwischen staging und prod

| Anforderung aus der Matrix | umgesetzt | wie |
|---|---|---|
| auf prod kein SSH von aussen | ja, auf beiden | Die Security Group öffnet nur Port 80, Befehle laufen über SSM |
| Hinweis „STAGING“ im Frontend | ja, ab 1.4.0 | `environment` in `config.js`, die OpenTofu pro Umgebung schreibt. Die Dateien des Frontends sind überall dieselben |
| prod nicht versehentlich löschbar | ja | Löschschutz, siehe oben |
| Frontend-Dateien auf prod wiederherstellbar | ja, ohne Versionierung | Alles ausser `config.js` kommt aus dem GitHub-Release, neu deployen dauert unter einer Minute. `config.js` stellt `tofu apply` wieder her. Mit S3-Versionierung ginge es auch, dann entfernt `aws s3 rb --force` beim Abbau aber die alten Versionen nicht, und der Bucket lässt sich nicht löschen |
| Instanzgrösse pro Umgebung | ja | `instance_type` im Ordner der Umgebung. Beide `t2.micro`: Das Learner Lab erlaubt wenig, und staging soll prod gleichen |
| keine Debug-Ausgaben und internen Informationen auf prod | nein | TicTacTest hat keine Debug-Ausgaben. nginx nennt aber seine Version im Header. Das abzustellen ändert `user_data` und ersetzt die Instanz |

### Protokoll auf AWS

Durchgeführt am 09.12.2026 im AWS Learner Lab. Uhrzeiten in UTC, die Links führen zu den Läufen auf GitHub Actions.

| Schritt | Ergebnis |
|---|---|
| Vorher: `tofu plan` auf dem alten Stand | 08:20: „No changes. Your infrastructure matches the configuration.“ Danach den State ausserhalb des Repositorys gesichert |
| Übernahme: `tofu plan` in `infra/envs/staging` | 08:21: 2 to add, 4 to change, 0 to destroy. Alle 9 Ressourcen verschoben: 5 „has moved to module.tictactest.…“, 4 „(moved from …)“ mit Änderung in-place (Instanz, Elastic IP und Security Group nur Tags, `config.js` mit `environment: "staging"`). Neu nur die beiden `bucket_tags`. Kein `user_data`, kein `must be replaced` |
| Übernahme: `tofu apply`, danach `tofu plan` | Erster Versuch um 08:22 mit Fehler: Die `moved` und die 4 Änderungen gingen durch, die beiden `bucket_tags` scheiterten mit „Error parsing parameter '--tagging': Expected: '=', received: '"'“ (`ParamValidation`). Ursache: Unter Windows führt OpenTofu `local-exec` mit `cmd /C` aus, und die Anführungszeichen um `TagSet=…` kamen bei der AWS CLI als Teil des Werts an. In der Simulation trat der Fehler nicht auf. Fix: die Tags ohne Anführungszeichen übergeben ([c4391a1](https://github.com/Flashbibi/450-tictactest-mvk/commit/c4391a143bbf5ee57d2e86e627a93f40ee9867d4)). Danach Plan 2 to add, 0 to change, 2 to destroy, nur die zwei als *tainted* markierten `bucket_tags` (ihr destroy entfernt sie nur aus dem State). `apply` um 08:30: 2 added, 0 changed, 2 destroyed. `tofu plan` danach: No changes. Beide Buckets haben die Tags `Project = tictactest` und `Environment = staging` |
| Adressen von staging nach der Übernahme | gleich wie vorher: Frontend `http://tictactest-frontend-827848230032.s3-website-us-east-1.amazonaws.com`, Web-Konsole `http://100.56.90.107/`, Instanz `i-009e32b36802142f8`. `version.txt` meldet 1.3.2, `config.js` enthält `environment: "staging"`. Der Webfilter des Netzwerks (FortiGuard) sperrte die Adresse der Web-Konsole, geprüft wurde darum über ein anderes Netz |
| prod: `tofu apply`, danach `tofu plan` | Plan 12 to add, 0 to change, 0 to destroy. `apply` um 08:46: 12 added, `make_bucket` für `tictactest-prod-artifacts-…` und `tictactest-prod-frontend-…`, kein `AccessDenied`. `tofu plan` danach: No changes. Die Web-Konsole `http://32.198.139.211/` antwortete 36 Sekunden nach dem `apply`, Instanz `i-03598a4158c8c3694`, `config.js` mit `environment: "prod"` |
| Release 1.4.0 automatisch nach staging | Tag v1.4.0 um 09:23, [release](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/48270164597) grün. `changes`: previous=v1.3.2, backend=false, frontend=true. Der Job `deploy` lief im Environment staging und deployte nur das Frontend. Danach Frontend 1.4.0 · Backend 1.3.2, `config.js` mit `environment: "staging"`, Deployment `staging` für `v1.4.0` |
| 1.4.0 von Hand nach prod | um 10:06 nach [`deployment.md`](deployment.md#deployment-von-hand) mit `ENV=prod`, in 15 Sekunden. Backend 1.4.0, Frontend 1.4.0, `config.js` mit `http://32.198.139.211/` und `environment: "prod"`, `tofu plan` danach: No changes |
| Workflow `environments` | [staging](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/48277857134) und [prod](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/48277864661) grün, mit verschiedenen Werten: `INSTANCE_ID` `i-009e32b36802142f8` und `i-03598a4158c8c3694`, `WEB_CONSOLE_URL` `http://100.56.90.107/` und `http://32.198.139.211/`. In keinem Log ein Secret |
| Isolation: `tofu destroy` auf staging | Plan 0 to add, 0 to change, 11 to destroy, nur Ressourcen von staging. `apply` 10:17:39 bis 10:18:21: 11 destroyed, `remove_bucket` für beide Buckets. `tofu plan` auf prod danach: No changes |
| Isolation: prod während Abbau und Aufbau von staging | alle 5 Sekunden abgefragt, von 10:08:49 bis 10:25:41: 159 Abfragen, jede mit Frontend `200` und Backend `1.4.0`. Davon 7 während des Abbaus, 6 während des Aufbaus und 7 während des Deployments von staging |
| Isolation: `tofu apply` auf staging | nach 2 Minuten Wartezeit: Plan 11 to add, 0 to change, 0 to destroy. `apply` 10:20:36 bis 10:21:11: 11 added, `make_bucket` ohne `OperationAborted`. Frontend unter derselben Adresse, neue Instanz `i-0c8abd13d82854d0a`, neue IP: `http://100.56.90.107/` → `http://98.91.49.87/`. Web-Konsole um 10:21:53 da. Danach `scripts/github-variables.sh staging`: neue `INSTANCE_ID` und `WEB_CONSOLE_URL` |
| staging wieder mit 1.4.0 | [deploy](https://github.com/Flashbibi/450-tictactest-mvk/actions/runs/48280841299) mit version=1.4.0 grün, mit Starttest. Backend 1.4.0, Frontend 1.4.0, `config.js` zeigt auf `http://98.91.49.87/` |
| prod nach dem Isolationstest: `tofu plan` | No changes |
| Löschschutz: `tofu plan -destroy` auf prod | abgebrochen mit „Error: Resource instance cannot be destroyed“: „Resource instance terraform_data.loeschschutz has prevent_destroy set, but the plan calls for it to be destroyed.“ Nur `plan`, nichts gelöscht. prod danach: No changes, Backend 1.4.0 |

Linus hat danach beide Frontends im Browser geöffnet: staging zeigt oben das gelbe Banner „STAGING“, prod keines. Auf beiden zeigten Frontend und Backend 1.4.0. Auf prod hat er eine Partie gespielt, sie lief.
