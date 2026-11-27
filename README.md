# ДЗ №1 - инфраструктура под контейнеры

Первая часть сквозного проекта. Смысл: подготовить чистый хост под контейнеры,
описать инфраструктуру кодом и проверить, что всё работает.

Порядок выполнения взят из дополнения к заданию: сначала Ansible, потом Terraform.
Terraform работает через провайдер `kreuzwerker/docker`, то есть управляет Docker,
а не облаком - так проще проверить результат и не нужны креды провайдера.

## Что в проекте

```
ansible/     настройка хоста: пакеты, пользователь deployer, Docker
terraform/   сеть, том и контейнер nginx на порту 8080
app/         compose-стек: nginx-прокси + приложение Hello World на 8081
scripts/     monitor.sh - мониторинг сервиса
docs/        описание решений и скриншоты
```

## Как это выглядит

Два независимых стека в разных сетях:

- Terraform создаёт сеть `dz1-tf-net`, том `dz1-tf-nginx-logs` и контейнер
  `dz1-tf-nginx`, который отдаёт страницу на `http://localhost:8080`;
- Compose поднимает сеть `dz1-compose-net`, в ней прокси `dz1-proxy` (порт 8081)
  и приложение `dz1-app`, доступное только через прокси.

Порты 8080 и 8081 выбраны специально: 80 и 443 на машине обычно заняты.

## Что нужно

Ubuntu 20.04/22.04/24.04 (WSL2 или VM), Docker, Terraform 1.5+, Ansible 2.14+.
Playbook использует apt, systemd и sudo, поэтому запускать его нужно в Linux.

Установка в Ubuntu:

```bash
sudo apt-get update && sudo apt-get install -y ansible unzip curl
curl -fsSLo /tmp/tf.zip https://releases.hashicorp.com/terraform/1.9.8/terraform_1.9.8_linux_amd64.zip
sudo unzip -o /tmp/tf.zip -d /usr/local/bin
```

Если проект лежит на диске Windows, в WSL он доступен по пути
`/mnt/c/Users/<user>/Desktop/DevOps hw1`.

## Запуск

### 1. Ansible

```bash
cd ansible
ansible-galaxy collection install -r requirements.yml
ansible-playbook setup_host.yml --check --diff   # посмотреть, что изменится
ansible-playbook setup_host.yml -K               # применить
ansible-playbook setup_host.yml -K               # второй прогон: changed=0
```

Playbook делает три вещи:

- ставит базовые пакеты и обновляет apt-кэш;
- создаёт пользователя `deployer` и даёт ему sudo без пароля (файл в
  `/etc/sudoers.d/` пишется с проверкой через `visudo -cf`);
- проверяет, есть ли уже Docker. Если нет - добавляет репозиторий Docker,
  ставит `docker-ce` и compose-плагин, включает автозапуск. Если демон уже
  работает (например, Docker Desktop), установка пропускается, чтобы не
  поднимать второй демон на тот же сокет.

Важно: `-K` нужен, если у вашего пользователя sudo с паролем.

### 2. Terraform

```bash
cd terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform apply -auto-approve
terraform state list
terraform output
curl -i http://localhost:8080/
```

Ожидаемый результат - `HTTP/1.1 200 OK` и страница из `terraform/html/index.html`.

На Windows Terraform тоже работает, только адрес демона передаётся явно:

```powershell
terraform init
terraform apply -auto-approve -var="docker_host=npipe:////./pipe/docker_engine"
```

### 3. Compose

По заданию окружение лежит в `/opt/app`:

```bash
sudo mkdir -p /opt/app && sudo cp -r app/. /opt/app/ && cd /opt/app
docker compose up -d --build
docker compose ps
curl -i http://localhost:8081/
```

Оба контейнера должны быть `healthy`, `curl` - вернуть 200 и `Hello World`.

Если не хочется копировать в `/opt/app`, можно запускать прямо из папки проекта:
`docker compose -f app/docker-compose.yml up -d --build`.

### 4. Мониторинг

```bash
chmod +x scripts/monitor.sh

./scripts/monitor.sh docker          # активный сервис, код возврата 0
./scripts/monitor.sh nginx           # сервис не найден, код 1
./scripts/monitor.sh                 # без аргумента, код 2
./scripts/monitor.sh --help
```

Скрипт смотрит `systemctl is-active`, при падении печатает последние 10 строк
`journalctl`, и считает ошибки в `/var/log/syslog` за последний час через
`grep` и `awk`.

## Скриншоты

В папке `docs/screenshots/`:

- `01-terraform-state-list.png` - `terraform state list`
- `02-terraform-output.png` - `terraform output`
- `03-terraform-curl-200.png` - `curl -i` на 8080
- `04-ansible-second-run.png` - второй прогон playbook, `changed=0`
- `05-compose-ps.png` - `docker compose ps`
- `06-compose-curl.png` - `curl -i` на 8081
- `07-monitor-active.png` - `monitor.sh` на активном сервисе
- `08-monitor-failed.png` - `monitor.sh` на остановленном `cron`

## Ограничения

- Playbook рассчитан на Linux: apt, systemd, sudo.
- Если Docker Desktop раздаёт сокет в WSL, установка Docker в playbook
  пропускается. Чтобы прогнать установку «по заданию» с нуля, отключите
  `Settings → Resources → WSL Integration` для этого дистрибутива.
- `terraform.tfvars` и `*.tfstate` в репозиторий не попадают: первый может
  содержать локальные значения, второй - состояние.
