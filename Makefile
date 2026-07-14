.PHONY: help up down build logs ps restart seed seed-reset pull-ollama shell-api shell-db clean

help:
	@echo "Geonexis Docker commands"
	@echo "  make up          Build and start all services"
	@echo "  make down        Stop services"
	@echo "  make build       Rebuild images"
	@echo "  make logs        Tail all service logs"
	@echo "  make ps          Show service status"
	@echo "  make restart     Restart stack"
	@echo "  make seed        Ensure super admin exists (safe)"
	@echo "  make seed-reset  Reset users to super admin only (destructive)"
	@echo "  make pull-ollama Pull llama3.2 into Ollama container"
	@echo "  make shell-api   Shell into API container"
	@echo "  make shell-db    psql into PostgreSQL"
	@echo "  make clean       Stop and remove volumes"

up:
	@./scripts/docker-up.sh

down:
	docker compose down

build:
	docker compose build

logs:
	docker compose logs -f

ps:
	docker compose ps

restart:
	docker compose restart

seed:
	docker compose exec api python -m app.database.bootstrap

seed-reset:
	docker compose exec api python -m app.database.seed

pull-ollama:
	docker compose run --rm -e OLLAMA_HOST=ollama:11434 ollama-init

shell-api:
	docker compose exec api /bin/sh

shell-db:
	docker compose exec db psql -U geonexis -d geonexis_vlcc

clean:
	docker compose down -v
