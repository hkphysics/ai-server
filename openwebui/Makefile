SHELL := /bin/bash

.PHONY: up down logs logs.tail restart ps pull build build.nocache up.build down.volumes down.remove.orphans prune prune.build df df.verbose exec.openclaw exec.jupyter exec.openpibot exec.terminal health top config env traefik.up traefik.down traefik.logs jupyter.up jupyter.down jupyter.logs openclaw.up openclaw.down openclaw.logs openpibot.up openpibot.down openpibot.logs terminal.up terminal.down terminal.logs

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

# Build a single service: make build.openclaw
build.%:
	docker compose build $*

up.build:
	@echo "Building first..."
	docker compose build

down.volumes:
	docker compose down -v

down.remove.orphans:
	docker compose down --remove-orphans

prune:
	docker system prune -f

prune.build:
	docker buildx prune -a

df:
	docker system df

df.verbose:
	docker system df -a

exec.openclaw:
	docker compose exec openclaw bash

exec.jupyter:
	docker compose exec jupyter bash

exec.openpibot:
	docker compose exec openpibot bash

exec.terminal:
	docker compose exec terminal bash

health:
	docker compose ps --format 'table {{.Name}}\t{{.Status}}\t{{.Health}}'

top:
	docker compose top

config:
	docker compose config

env:
	docker compose config --env-file .env

# --- Traefik ---
traefik.up:
	docker compose --profile traefik up -d

traefik.down:
	docker compose --profile traefik down

traefik.logs:
	docker compose --profile traefik logs -f traefik

# --- Jupyter ---
jupyter.up:
	docker compose --profile jupyter up -d

jupyter.down:
	docker compose --profile jupyter down

jupyter.logs:
	docker compose --profile jupyter logs -f jupyter

# --- Openclaw ---
openclaw.up:
	docker compose --profile openclaw up -d

openclaw.down:
	docker compose --profile openclaw down

openclaw.logs:
	docker compose --profile openclaw logs -f openclaw

# --- Openpibot ---
openpibot.up:
	docker compose --profile openpibot up -d

openpibot.down:
	docker compose --profile openpibot down

openpibot.logs:
	docker compose --profile openpibot logs -f openpibot

# --- Terminal ---
terminal.up:
	docker compose --profile terminal up -d

terminal.down:
	docker compose --profile terminal down

terminal.logs:
	docker compose --profile terminal logs -f terminal