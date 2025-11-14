#!/bin/bash

# Restore database from backup
# Usage: ./restore-db.sh [dev|int|prod] [backup_file]

set -e

ENVIRONMENT=${1}
BACKUP_FILE=${2}

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

if [ -z "$ENVIRONMENT" ] || [ -z "$BACKUP_FILE" ]; then
    echo "Usage: ./restore-db.sh [dev|int|prod] [backup_file]"
    echo ""
    echo "Example:"
    echo "  ./restore-db.sh dev backups/dev/backup_dev_20250114_120000.sql.gz"
    exit 1
fi

if [ ! -f "$BACKUP_FILE" ]; then
    echo -e "${RED}Error: Backup file not found: ${BACKUP_FILE}${NC}"
    exit 1
fi

echo "======================================"
echo -e "${YELLOW}WARNING: This will REPLACE the database!${NC}"
echo "Environment: ${ENVIRONMENT}"
echo "Backup file: ${BACKUP_FILE}"
echo "======================================"
echo ""
read -p "Are you sure you want to continue? (type 'yes' to confirm): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Restore cancelled"
    exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Load environment config
ENV_FILE="${PROJECT_ROOT}/configs/${ENVIRONMENT}/.env"
if [ ! -f "$ENV_FILE" ]; then
    echo -e "${RED}Error: Environment file not found: ${ENV_FILE}${NC}"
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

echo -e "${GREEN}✓ Creating safety backup before restore...${NC}"
SAFETY_BACKUP="${PROJECT_ROOT}/backups/${ENVIRONMENT}/before_restore_$(date +%Y%m%d_%H%M%S).sql.gz"
mkdir -p "$(dirname "$SAFETY_BACKUP")"
docker exec "$CONTAINER_NAME" mysqldump \
    -u"$MYSQL_USER" \
    -p"$MYSQL_PASSWORD" \
    --single-transaction \
    "$MYSQL_DATABASE" | gzip > "$SAFETY_BACKUP"
echo -e "${GREEN}✓ Safety backup created: ${SAFETY_BACKUP}${NC}"

echo ""
echo -e "${GREEN}→ Restoring database...${NC}"

# Restore backup
if [[ "$BACKUP_FILE" == *.gz ]]; then
    gunzip < "$BACKUP_FILE" | docker exec -i "$CONTAINER_NAME" mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"
else
    docker exec -i "$CONTAINER_NAME" mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE" < "$BACKUP_FILE"
fi

echo -e "${GREEN}✓ Database restored successfully${NC}"
echo ""
echo "If something went wrong, you can restore the safety backup:"
echo "  ./restore-db.sh ${ENVIRONMENT} ${SAFETY_BACKUP}"
