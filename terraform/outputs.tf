output "nginx_container_name" {
  description = "Имя контейнера nginx, созданного Terraform"
  value       = docker_container.nginx.name
}

output "nginx_container_id" {
  description = "ID контейнера nginx"
  value       = docker_container.nginx.id
}

output "nginx_url" {
  description = "URL, по которому nginx отдаёт страницу (нестандартный порт)"
  value       = "http://localhost:${var.nginx_external_port}"
}

output "nginx_curl_check" {
  description = "Команда для проверки ответа 200 OK"
  value       = "curl -i http://localhost:${var.nginx_external_port}/"
}

output "network_name" {
  description = "Изолированная сеть проекта"
  value       = docker_network.project_net.name
}

output "volume_name" {
  description = "Именованный том с логами nginx"
  value       = docker_volume.nginx_logs.name
}
