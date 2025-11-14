# Makefile for Dolibarr Pipeline
# Shortcuts for common operations

.PHONY: help setup deploy-dev deploy-int deploy-prod backup-dev backup-int backup-prod migrate status logs clean

# Default target
help:
	@echo "Dolibarr Pipeline - Available Commands:"
	@echo ""
	@echo "Setup:"
	@echo "  make setup              - Initial VPS setup"
	@echo ""
	@echo "Deployment:"
	@echo "  make deploy-dev         - Deploy to development"
	@echo "  make deploy-int         - Deploy to integration"
	@echo "  make deploy-prod        - Deploy to production"
	@echo ""
	@echo "Backup & Restore:"
	@echo "  make backup-dev         - Backup dev database"
	@echo "  make backup-int         - Backup int database"
	@echo "  make backup-prod        - Backup prod database"
	@echo "  make backup-all         - Backup all databases"
	@echo ""
	@echo "Migrations:"
	@echo "  make migrate-dev        - Apply migrations to dev"
	@echo "  make migrate-int        - Apply migrations to int"
	@echo "  make migrate-prod       - Apply migrations to prod"
	@echo ""
	@echo "Monitoring:"
	@echo "  make status             - Show all container status"
	@echo "  make logs-dev           - Show dev logs"
	@echo "  make logs-int           - Show int logs"
	@echo "  make logs-prod          - Show prod logs"
	@echo ""
	@echo "Maintenance:"
	@echo "  make restart-dev        - Restart dev containers"
	@echo "  make restart-int        - Restart int containers"
	@echo "  make restart-prod       - Restart prod containers"
	@echo "  make clean              - Clean Docker resources"
	@echo ""

# Setup
setup:
	@./scripts/setup-vps.sh

# Deployments
deploy-dev:
	@./scripts/deploy.sh dev

deploy-int:
	@./scripts/deploy.sh int

deploy-prod:
	@echo "⚠️  WARNING: Deploying to PRODUCTION"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ] || exit 1
	@./scripts/deploy.sh prod

# Backups
backup-dev:
	@./scripts/backup-db.sh dev

backup-int:
	@./scripts/backup-db.sh int

backup-prod:
	@./scripts/backup-db.sh prod

backup-all: backup-dev backup-int backup-prod
	@echo "✓ All backups completed"

# Migrations
migrate-dev:
	@./scripts/apply-migrations.sh dev

migrate-int:
	@./scripts/apply-migrations.sh int

migrate-prod:
	@echo "⚠️  WARNING: Applying migrations to PRODUCTION"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ] || exit 1
	@./scripts/apply-migrations.sh prod

# Status & Logs
status:
	@echo "=== Docker Containers ==="
	@docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
	@echo ""
	@echo "=== Disk Usage ==="
	@df -h | grep -E '(Filesystem|/var/lib/docker|/$)'
	@echo ""
	@echo "=== Docker Volumes ==="
	@docker volume ls | grep dolibarr

logs-dev:
	@docker logs -f --tail=100 dolibarr-dev-app

logs-int:
	@docker logs -f --tail=100 dolibarr-int-app

logs-prod:
	@docker logs -f --tail=100 dolibarr-prod-app

logs-n8n:
	@docker logs -f --tail=100 n8n

logs-npm:
	@docker logs -f --tail=100 nginx-proxy-manager

# Restart containers
restart-dev:
	@docker restart dolibarr-dev-app dolibarr-dev-db
	@echo "✓ Dev containers restarted"

restart-int:
	@docker restart dolibarr-int-app dolibarr-int-db
	@echo "✓ Int containers restarted"

restart-prod:
	@echo "⚠️  WARNING: Restarting PRODUCTION"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ] || exit 1
	@docker restart dolibarr-prod-app dolibarr-prod-db
	@echo "✓ Prod containers restarted"

restart-all:
	@docker restart dolibarr-dev-app dolibarr-dev-db
	@docker restart dolibarr-int-app dolibarr-int-db
	@docker restart n8n nginx-proxy-manager
	@echo "✓ All containers restarted (except prod)"

# Maintenance
clean:
	@echo "Cleaning Docker resources..."
	@docker system prune -f
	@echo "✓ Cleanup complete"

clean-all:
	@echo "⚠️  WARNING: This will remove all unused Docker resources"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ] || exit 1
	@docker system prune -a -f --volumes
	@echo "✓ Deep cleanup complete"

# Health checks
health-dev:
	@echo "=== Dev Health Check ==="
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-dev-app 2>/dev/null || echo "No health check"
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-dev-db 2>/dev/null || echo "No health check"

health-int:
	@echo "=== Int Health Check ==="
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-int-app 2>/dev/null || echo "No health check"
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-int-db 2>/dev/null || echo "No health check"

health-prod:
	@echo "=== Prod Health Check ==="
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-prod-app 2>/dev/null || echo "No health check"
	@docker inspect --format='{{.State.Health.Status}}' dolibarr-prod-db 2>/dev/null || echo "No health check"

health-all: health-dev health-int health-prod

# Database operations
db-shell-dev:
	@docker exec -it dolibarr-dev-db mysql -u$$MYSQL_USER -p$$MYSQL_PASSWORD $$MYSQL_DATABASE

db-shell-int:
	@docker exec -it dolibarr-int-db mysql -u$$MYSQL_USER -p$$MYSQL_PASSWORD $$MYSQL_DATABASE

db-shell-prod:
	@echo "⚠️  WARNING: Accessing PRODUCTION database"
	@read -p "Are you sure? (yes/no): " confirm && [ "$$confirm" = "yes" ] || exit 1
	@docker exec -it dolibarr-prod-db mysql -u$$MYSQL_USER -p$$MYSQL_PASSWORD $$MYSQL_DATABASE

# Export structure
export-structure-dev:
	@./scripts/export-db-structure.sh dev

export-structure-int:
	@./scripts/export-db-structure.sh int

export-structure-prod:
	@./scripts/export-db-structure.sh prod

# Quick development workflow
dev: deploy-dev migrate-dev
	@echo "✓ Dev environment updated"

int: deploy-int migrate-int
	@echo "✓ Int environment updated"
