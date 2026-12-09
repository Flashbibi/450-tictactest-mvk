variable "environment" {
  description = "Name der Umgebung. Er steht im Tag Name und in config.js, das Frontend zeigt ihn als Banner"
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment ist staging oder prod."
  }
}

variable "name_prefix" {
  description = "Anfang der Namen, die sich nachträglich nicht ändern lassen: Buckets und Security Group"
  type        = string
}

variable "instance_type" {
  description = "Instanztyp. t2.micro hat 1 GB RAM, das reicht für rund 10 Spiele gleichzeitig"
  type        = string
  default     = "t2.micro"
}

variable "max_clients" {
  description = "Höchstens so viele Spiele gleichzeitig. Jedes Spiel ist eine eigene JVM mit rund 45 MB"
  type        = number
  default     = 10
}

variable "ttyd_version" {
  description = "Version von ttyd. ttyd ist nicht im Repository von Amazon Linux, es kommt vom GitHub-Release"
  type        = string
  default     = "1.7.7"
}

variable "ttyd_sha256" {
  description = "SHA-256 von ttyd.x86_64 dieser Version, aus der Datei SHA256SUMS des Releases"
  type        = string
  default     = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55"
}
