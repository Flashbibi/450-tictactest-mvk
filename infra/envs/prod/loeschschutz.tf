# Löschschutz für prod. Ein tofu destroy bricht ab, bevor etwas gelöscht wird, ebenso ein Plan, der die
# Instanz, die Elastic IP oder einen Bucket ersetzen würde. prevent_destroy braucht einen festen Wert, im
# Modul gälte er darum für beide Umgebungen. Hier im Ordner von prod gilt er nur für prod.
# prod absichtlich abbauen: diese Datei löschen, dann tofu destroy.

resource "terraform_data" "loeschschutz" {
  triggers_replace = [
    module.tictactest.instance_id,
    module.tictactest.web_console_url,
    module.tictactest.artifacts_bucket,
    module.tictactest.frontend_bucket,
  ]

  lifecycle {
    prevent_destroy = true
  }
}
