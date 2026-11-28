variable "docker_host" {
  description = "Docker endpoint, которым управляет провайдер"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "project_name" {
  description = "Префикс для имён ресурсов"
  type        = string
  default     = "dz1-tf"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}$", var.project_name))
    error_message = "project_name: только строчные буквы, цифры и дефис, 2-31 символ."
  }
}

variable "nginx_image" {
  description = "Образ nginx"
  type        = string
  default     = "nginx:1.27-alpine"
}

variable "nginx_internal_port" {
  description = "Порт nginx внутри контейнера"
  type        = number
  default     = 80
}

variable "nginx_external_port" {
  description = "Порт на хосте"
  type        = number
  default     = 8080

  validation {
    condition     = var.nginx_external_port >= 1024 && var.nginx_external_port <= 65535
    error_message = "nginx_external_port должен быть в диапазоне 1024-65535."
  }
}

variable "restart_policy" {
  description = "Политика перезапуска контейнера"
  type        = string
  default     = "unless-stopped"

  validation {
    condition     = contains(["no", "always", "on-failure", "unless-stopped"], var.restart_policy)
    error_message = "restart_policy: no | always | on-failure | unless-stopped."
  }
}

variable "network_driver" {
  description = "Драйвер сети Docker"
  type        = string
  default     = "bridge"
}

variable "labels" {
  description = "Метки для создаваемых ресурсов"
  type        = map(string)
  default = {
    project     = "devops-hw1"
    managed_by  = "terraform"
    environment = "study"
  }
}
