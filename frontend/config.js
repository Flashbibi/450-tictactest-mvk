// Konfiguration für eine Umgebung. Beim Deployment wird nur diese Datei ersetzt, der Code bleibt gleich.
// Lokal: die Web-Konsole aus webkonsole/start.sh. Auf AWS schreibt OpenTofu diese Datei für staging und prod.
window.TICTACTEST_CONFIG = {
	webConsoleUrl: "http://localhost:8080/",
	environment: "dev"
};
