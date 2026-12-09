# Übernahme in Auftrag 324-2: Bis dahin lagen die Ressourcen im State direkt unter infra/, jetzt im Modul.
# moved sagt OpenTofu, dass es dieselben Ressourcen sind. Ohne diese Blöcke würde OpenTofu alles unter den
# alten Adressen abbauen und unter den neuen neu bauen: neue IP, leere Buckets, die Web-Konsole wäre weg.

moved {
  from = aws_security_group.web
  to   = module.tictactest.aws_security_group.web
}

moved {
  from = aws_instance.web
  to   = module.tictactest.aws_instance.web
}

moved {
  from = aws_eip.web
  to   = module.tictactest.aws_eip.web
}

moved {
  from = terraform_data.bucket
  to   = module.tictactest.terraform_data.bucket
}

moved {
  from = aws_s3_bucket_website_configuration.frontend
  to   = module.tictactest.aws_s3_bucket_website_configuration.frontend
}

moved {
  from = aws_s3_bucket_public_access_block.frontend
  to   = module.tictactest.aws_s3_bucket_public_access_block.frontend
}

moved {
  from = aws_s3_bucket_policy.frontend
  to   = module.tictactest.aws_s3_bucket_policy.frontend
}

moved {
  from = aws_s3_object.frontend_config
  to   = module.tictactest.aws_s3_object.frontend_config
}
