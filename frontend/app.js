// Bettet das Terminal der Web-Konsole ein und zeigt die Versionen von Frontend und Backend.
// Die Adresse der Web-Konsole kommt aus config.js, nicht aus diesem Code.
const webConsoleUrl = window.TICTACTEST_CONFIG.webConsoleUrl;

document.getElementById("terminal").src = webConsoleUrl;
document.getElementById("terminal-link").href = webConsoleUrl;

// Ausserhalb von prod ein Banner mit dem Namen der Umgebung, damit niemand aus Versehen auf prod testet.
// Der Name kommt wie die Adresse aus config.js. Das Frontend selbst ist in jeder Umgebung dasselbe.
const environment = window.TICTACTEST_CONFIG.environment;
if (environment && environment !== "prod") {
	const banner = document.getElementById("environment-banner");
	banner.textContent = environment.toUpperCase();
	banner.hidden = false;
	document.title = "[" + environment + "] " + document.title;
}

document.getElementById("environment-name").textContent = environment || "unbekannt";

showVersion("frontend-version", "version.txt");                          // liegt neben dieser Seite
showVersion("backend-version", new URL("version.txt", webConsoleUrl));   // liefert nginx vor der Web-Konsole

async function showVersion(elementId, url) {
	const element = document.getElementById(elementId);
	try {
		const response = await fetch(url, { cache: "no-store" });
		if (!response.ok) {
			throw new Error("HTTP " + response.status);
		}
		element.textContent = (await response.text()).trim();
	} catch (error) {
		element.textContent = "nicht erreichbar";
		console.error("Version von " + url + " nicht lesbar:", error);
	}
}
