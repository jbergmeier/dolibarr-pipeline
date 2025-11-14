#!/bin/bash

# Deploy Dolibarr to specified environment
# Usage: ./deploy.sh [dev|int|prod] [--skip-backup] [--skip-migrations]

set -e

ENVIRONMENT=${1}
SKIP_BACKUP=false
SKIP_MIGRATIONS=false

# Parse arguments
shift
while [[ $# -gt 0 ]]; do
    case $1 in
        --skip-backup)
            SKIP_BACKUP=true
            shift
            ;;
        --skip-migrations)
            SKIP_MIGRATIONS=true
            shift
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

if [ -z "$ENVIRONMENT" ]; then
    echo "Usage: ./deploy.sh [dev|int|prod] [--skip-backup] [--skip-migrations]"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo "======================================"
echo -e "${BLUE}Deploying to: ${ENVIRONMENT}${NC}"
echo "======================================"

# Load environment config
ENV_FILE="${PROJECT_ROOT}/configs/${ENVIRONMENT}/.env"
if [ ! -f "$ENV_FILE" ]; then
    echo -e "${RED}Error: Environment file not found: ${ENV_FILE}${NC}"
    echo "Please create it from .env.example"
    exit 1
fi

# Confirmation for production
if [ "$ENVIRONMENT" = "prod" ]; then
    echo -e "${YELLOW}WARNING: You are deploying to PRODUCTION!${NC}"
    read -p "Are you sure? (type 'yes' to confirm): " CONFIRM
    if [ "$CONFIRM" != "yes" ]; then
        echo "Deployment cancelled"
        exit 0
    fi
fi

# Step 1: Backup
if [ "$SKIP_BACKUP" = false ]; then
    echo ""
    echo -e "${GREEN}[1/5] Creating backup...${NC}"
    "${SCRIPT_DIR}/backup-db.sh" "$ENVIRONMENT"
else
    echo -e "${YELLOW}[1/5] Skipping backup (--skip-backup flag)${NC}"
fi

# Step 2: Pull latest code (if in git repo)
echo ""
echo -e "${GREEN}[2/5] Pulling latest code...${NC}"
if [ -d "${PROJECT_ROOT}/.git" ]; then
    cd "$PROJECT_ROOT"
    git pull origin "$(git branch --show-current)"
    echo -e "${GREEN}✓ Code updated${NC}"
else
    echo -e "${YELLOW}⊘ Not a git repository, skipping${NC}"
fi

# Step 3: Pull Docker images
echo ""
echo -e "${GREEN}[3/5] Pulling Docker images...${NC}"
cd "${PROJECT_ROOT}/docker"
docker-compose -f docker-compose.base.yml -f "docker-compose.${ENVIRONMENT}.yml" --env-file "${ENV_FILE}" pull
echo -e "${GREEN}✓ Images updated${NC}"

# Step 4: Deploy containers
echo ""
echo -e "${GREEN}[4/5] Deploying containers...${NC}"
docker-compose -f docker-compose.base.yml -f "docker-compose.${ENVIRONMENT}.yml" --env-file "${ENV_FILE}" up -d
echo -e "${GREEN}✓ Containers deployed${NC}"

# Wait for database to be ready
echo ""
echo -e "${GREEN}Waiting for database to be ready...${NC}"
sleep 10

# Step 5: Apply migrations
if [ "$SKIP_MIGRATIONS" = false ]; then
    echo ""
    echo -e "${GREEN}[5/5] Applying migrations...${NC}"
    "${SCRIPT_DIR}/apply-migrations.sh" "$ENVIRONMENT"
else
    echo -e "${YELLOW}[5/5] Skipping migrations (--skip-migrations flag)${NC}"
fi

# Health check
echo ""
echo -e "${GREEN}Performing health check...${NC}"
CONTAINER_NAME="dolibarr-${ENVIRONMENT}-app"
if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    HEALTH_STATUS=$(docker inspect --format='{{.State.Health.Status}}' "$CONTAINER_NAME" 2>/dev/null || echo "unknown")
    echo "Container: ${CONTAINER_NAME}"
    echo "Status: ${HEALTH_STATUS}"
else
    echo -e "${RED}Warning: Container ${CONTAINER_NAME} not found${NC}"
fi

echo ""
echo "======================================"
echo -e "${GREEN}✓ Deployment completed successfully${NC}"
echo "======================================"
echo ""
echo "Environment: ${ENVIRONMENT}"
echo "Time: $(date)"
echo ""
echo "Next steps:"
echo "  - Check application: docker logs ${CONTAINER_NAME}"
echo "  - View all containers: docker ps"
echo "  - Configure Nginx Proxy Manager for domain: configs/${ENVIRONMENT}/.env"
