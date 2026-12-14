# Changelog

Alle wichtigen Änderungen an TicTacTest, die neueste Version zuoberst. Wie die Versionsnummer entsteht, steht in [`RELEASE.md`](RELEASE.md).

## 1.9.0 - 2026-12-14

### Added
- Frontend: Link „Fehler melden“ unten auf der Seite

### Fixed
- Enthält den Hotfix 1.7.1: Eine ungültige Eingabe beendet das Spiel nicht mehr

## 1.8.0 - 2026-12-14

### Added
- Frontend: Link auf den Quellcode unten auf der Seite

## 1.7.1 - 2026-12-14

### Fixed
- Backend: Eine ungültige Eingabe (Text, ein Feld ausserhalb des Bretts oder ein besetztes Feld) beendete das ganze Spiel mit einer Exception. Jetzt fragt das Spiel nochmals (Fehler F2, Hotfix)
- Frontend: Der Hinweis unter den Regeln beschreibt das neue Verhalten

## 1.7.0 - 2026-12-14

### Changed
- Backend: Die Nummern der freien Felder stehen türkis. Blau aus 1.6.0 war mit den O des Computers zu verwechseln, darum wurde 1.6.0 bei der Abnahme abgelehnt
- Frontend: Die Regeln nennen die Farbe der freien Felder

## 1.6.0 - 2026-12-14

### Changed
- Backend: Die Nummern der freien Felder stehen blau statt grau

## 1.5.0 - 2026-12-14

### Added
- Frontend: Unten auf der Seite steht neben den Versionen auch die Umgebung, zum Beispiel „Umgebung prod“

## 1.4.0 - 2026-12-09

### Added
- Frontend: Ausserhalb von prod steht oben ein Banner mit dem Namen der Umgebung, zum Beispiel STAGING. Der Name kommt aus `config.js`, nicht aus dem Code

## 1.3.2 - 2026-11-25

### Fixed
- Das JAR startet wieder: Das Manifest nennt wieder die richtige Main-Class (absichtlicher Fehler aus 1.3.1)

## 1.3.1 - 2026-11-25

### Changed
- Test für Auftrag 3, absichtlich kaputt: Das Manifest nennt eine Main-Class, die es nicht gibt, darum startet das JAR nicht. Das Deployment muss das erkennen und darf nichts deployen

## 1.3.0 - 2026-11-25

### Added
- Frontend: Die Spielregeln zeigen X und O in denselben Farben wie das Terminal

### Changed
- Im Terminal sind die Nummern der freien Felder grau, damit X und O besser auffallen

## 1.2.2 - 2026-11-25

### Changed
- Im Terminal ist X rot und O blau

## 1.2.1 - 2026-11-25

### Added
- Automatisches Deployment: Jeder Release deployt die Teile, die sich seit dem vorherigen Release geändert haben, auf AWS und prüft die laufende Version. Jede veröffentlichte Version lässt sich von Hand erneut deployen. Ablauf und Secrets-Konzept stehen in [`docs/deployment.md`](docs/deployment.md)

### Changed
- Frontend: Die Überschrift ist blau

## 1.2.0 - 2026-11-24

### Added
- TicTacTest auf AWS: OpenTofu richtet in `infra/` eine EC2-Instanz mit der Web-Konsole als Dienst, eine feste Adresse (Elastic IP) und das Frontend als S3-Website ein. Aufbau und Entscheidungen stehen in [`INFRASTRUKTUR.md`](INFRASTRUKTUR.md)
- Deployment von Hand: Jeder Befehl steht in [`docs/deployment.md`](docs/deployment.md). Ein neuer Release braucht weder `tofu apply` noch eine neue Instanz
- Frontend: Link, der das Terminal in einem eigenen Tab öffnet

## 1.1.0 - 2026-11-17

### Added
- TicTacTest im Browser: Die Web-Konsole startet für jeden Besucher das JAR aus dem Release in einem eigenen Terminal. Das Spiel selbst ist unverändert. Start und Aufbau stehen in [`WEBKONSOLE.md`](WEBKONSOLE.md)
- Frontend: eine Webseite mit Spielregeln, eingebettetem Terminal und den Versionen von Frontend und Backend. Sie liegt jedem Release als `tictactest-frontend-<Version>.zip` bei
- Die Version des laufenden Backends ist per HTTP abfragbar: `/version.txt`

## 1.0.2 - 2026-10-26

### Fixed
- Kommen mehrere Eingaben auf einmal an, zum Beispiel über eine Pipe, gehen keine Züge mehr verloren. Bisher brach das Spiel dann beim zweiten Zug ab.

### Added
- End-to-End-Tests: ganze Spiele über die Konsole, ungültige und böswillige Eingaben, im eigenen Gradle-Task `e2eTest`

## 1.0.1 - 2026-10-26

### Fixed
- Tippfehler in der Eingabeaufforderung: statt „where to to put the next …" heisst es jetzt „where to put the next …"

## 1.0.0 - 2026-10-26

### Added
- Spielbares TicTacToe in der Konsole: ein Mensch (X) gegen den Computerspieler GreedyPlayer (O)
- Ausführbares JAR, Start mit `java -jar tictactest-1.0.0.jar`
- Neuer Computerspieler PerfectPlayer, der nie verliert
- Automatisierte Tests mit JUnit, AssertJ, JUnit Pioneer und ArchUnit, Mutation Testing mit PITest
- Coverage-Messung mit JaCoCo: der Build bricht unter 90 % Branch Coverage ab
- Verlauf der Coverage von `main` auf GitHub Pages und ein Coverage Gate für Pull Requests
- DevContainer mit Java 25, versioniert in der GitHub Container Registry
