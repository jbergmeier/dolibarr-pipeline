#!/bin/bash

# Apply pending migrations to a specific environment
# Usage: ./apply-migrations.sh [dev|int|prod]

set -e

ENVIRONMENT=${1:-dev}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
MIGRATIONS_DIR="${PROJECT_ROOT}/migrations"

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo "======================================"
echo "Applying migrations to: ${ENVIRONMENT}"
echo "======================================"

# Load environment config
ENV_FILE="${PROJECT_ROOT}/configs/${ENVIRONMENT}/.env"
if [ ! -f "$ENV_FILE" ]; then
    echo -e "${RED}Error: Environment file not found: ${ENV_FILE}${NC}"
    echo "Please create it from .env.example"
    exit 1
fi

source "$ENV_FILE"

# Get container name
CONTAINER_NAME="dolibarr-${ENVIRONMENT}-db"

# Check if container is running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo -e "${RED}Error: Database container ${CONTAINER_NAME} is not running${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Found database container: ${CONTAINER_NAME}${NC}"

# Get list of migration files (sorted)
MIGRATION_FILES=$(find "${MIGRATIONS_DIR}" -name "*.sql" -type f | sort)

if [ -z "$MIGRATION_FILES" ]; then
    echo -e "${YELLOW}No migration files found${NC}"
    exit 0
fi

APPLIED_COUNT=0
SKIPPED_COUNT=0

# Apply each migration
for MIGRATION_FILE in $MIGRATION_FILES; do
    MIGRATION_NAME=$(basename "$MIGRATION_FILE")

    # Check if migration was already applied
    ALREADY_APPLIED=$(docker exec "$CONTAINER_NAME" mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE" \
        -sN -e "SELECT COUNT(*) FROM llx_migrations WHERE migration_file='$MIGRATION_NAME'" 2>/dev/null || echo "0")

    if [ "$ALREADY_APPLIED" = "1" ]; then
        echo -e "${YELLOW}⊘ Skipping (already applied): ${MIGRATION_NAME}${NC}"
        ((SKIPPED_COUNT++))
        continue
    fi

    echo -e "${GREEN}→ Applying: ${MIGRATION_NAME}${NC}"

    # Apply migration
    if docker exec -i "$CONTAINER_NAME" mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE" < "$MIGRATION_FILE"; then
        echo -e "${GREEN}  ✓ Success${NC}"
        ((APPLIED_COUNT++))
    else
        echo -e "${RED}  ✗ Failed to apply migration: ${MIGRATION_NAME}${NC}"
        exit 1
    fi
done

echo ""
echo "======================================"
echo -e "${GREEN}✓ Migrations complete${NC}"
echo "  Applied: ${APPLIED_COUNT}"
echo "  Skipped: ${SKIPPED_COUNT}"
echo "======================================"
