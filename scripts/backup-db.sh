#!/bin/bash

# Backup database (full backup with data)
# Usage: ./backup-db.sh [dev|int|prod] [output_dir]

set -e

ENVIRONMENT=${1:-dev}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKUP_DIR=${2:-"${PROJECT_ROOT}/backups/${ENVIRONMENT}"}
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/backup_${ENVIRONMENT}_${TIMESTAMP}.sql.gz"

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo "======================================"
echo "Creating backup of: ${ENVIRONMENT}"
echo "======================================"

# Create backup directory if not exists
mkdir -p "$BACKUP_DIR"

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

echo -e "${GREEN}✓ Starting backup from: ${CONTAINER_NAME}${NC}"

# Create backup with compression
docker exec "$CONTAINER_NAME" mysqldump \
    -u"$MYSQL_USER" \
    -p"$MYSQL_PASSWORD" \
    --single-transaction \
    --quick \
    --lock-tables=false \
    --routines \
    --triggers \
    "$MYSQL_DATABASE" | gzip > "$BACKUP_FILE"

# Get file size
FILE_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo -e "${GREEN}✓ Backup completed successfully${NC}"
echo ""
echo "File: ${BACKUP_FILE}"
echo "Size: ${FILE_SIZE}"
echo ""

# Keep only last 10 backups
echo "Cleaning old backups (keeping last 10)..."
ls -t "${BACKUP_DIR}"/backup_${ENVIRONMENT}_*.sql.gz 2>/dev/null | tail -n +11 | xargs -r rm -f
echo -e "${GREEN}✓ Cleanup complete${NC}"

# List all backups
echo ""
echo "Available backups for ${ENVIRONMENT}:"
ls -lh "${BACKUP_DIR}"/backup_${ENVIRONMENT}_*.sql.gz 2>/dev/null || echo "None"
