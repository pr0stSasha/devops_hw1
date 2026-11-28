resource "docker_network" "project_net" {
  name   = "${var.project_name}-net"
  driver = var.network_driver

  labels {
    label = "project"
    value = var.labels["project"]
  }

  labels {
    label = "managed_by"
    value = var.labels["managed_by"]
  }
}

resource "docker_volume" "nginx_logs" {
  name = "${var.project_name}-nginx-logs"

  labels {
    label = "project"
    value = var.labels["project"]
  }

  labels {
    label = "managed_by"
    value = var.labels["managed_by"]
  }
}

resource "docker_image" "nginx" {
  name         = var.nginx_image
  keep_locally = false
}

resource "docker_container" "nginx" {
  name    = "${var.project_name}-nginx"
  image   = docker_image.nginx.image_id
  restart = var.restart_policy

  ports {
    internal = var.nginx_internal_port
    external = var.nginx_external_port
    protocol = "tcp"
  }

  networks_advanced {
    name = docker_network.project_net.name
  }

  volumes {
    volume_name    = docker_volume.nginx_logs.name
    container_path = "/var/log/nginx"
    read_only      = false
  }

  upload {
    source      = "${path.module}/html/index.html"
    file        = "/usr/share/nginx/html/index.html"
    source_hash = filemd5("${path.module}/html/index.html")
    executable  = false
  }

  healthcheck {
    test         = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:${var.nginx_internal_port}/ || exit 1"]
    interval     = "10s"
    timeout      = "3s"
    retries      = 3
    start_period = "5s"
  }

  labels {
    label = "project"
    value = var.labels["project"]
  }

  labels {
    label = "managed_by"
    value = var.labels["managed_by"]
  }

  lifecycle {
    ignore_changes = [image]
  }
}
