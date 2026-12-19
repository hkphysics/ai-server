SHELL := /bin/bash

# Whole-stack targets
.PHONY: up down logs logs.tail restart ps pull build build.nocache \
        prune prune.build df df.verbose health top config env

# Per-service targets — wildcard is the compose service name
.PHONY: up.% down.% logs.% tail.% restart.% build.% pull.% exec.%

# --- Core ---
up:
	docker compose up -d

down:
	docker compose down

logs:
	docker compose logs -f

logs.tail:
	docker compose logs --tail=100 -f

restart:
	docker compose restart

ps:
	docker compose ps

pull:
	docker compose pull

build:
	docker compose build

build.nocache:
	docker compose build --no-cache

# --- Per-service (wildcard = service name, e.g. make up.openclaw) ---
up.%:
	docker compose up -d $*

down.%:
	docker compose down $*

logs.%:
	docker compose logs -f $*

tail.%:
	docker compose logs --tail=100 -f $*

restart.%:
	docker compose restart $*

build.%:
	docker compose build $*

pull.%:
	docker compose pull $*

exec.%:
	docker compose exec $* bash

# --- Maintenance ---
prune:
	docker system prune -f

prune.build:
	docker buildx prune -a

df:
	docker system df

df.verbose:
	docker system df -a

health:
	docker compose ps --format 'table {{.Name}}\t{{.Status}}\t{{.Health}}'

top:
	docker compose top

config:
	docker compose config

env:
	docker compose config --env-file .env