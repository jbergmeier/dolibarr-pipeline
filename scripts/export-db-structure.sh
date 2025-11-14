#!/bin/bash

# Export database structure (schema only, no data) from an environment
# Useful for comparing structures or creating full schema dumps
# Usage: ./export-db-structure.sh [dev|int|prod] [output_file]

set -e

ENVIRONMENT=${1:-dev}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
OUTPUT_FILE=${2:-"${PROJECT_ROOT}/migrations/schema_${ENVIRONMENT}_$(date +%Y%m%d_%H%M).sql"}

# Color output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "======================================"
echo "Exporting DB structure from: ${ENVIRONMENT}"
echo "======================================"

# Load environment config
ENV_FILE="${PROJECT_ROOT}/configs/${ENVIRONMENT}/.env"
if [ ! -f "$ENV_FILE" ]; then
    echo "Error: Environment file not found: ${ENV_FILE}"
    exit 1
fi

source "$ENV_FILE"

# Get container name
CONTAINER_NAME="dolibarr-${ENVIRONMENT}-db"

# Check if container is running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Error: Database container ${CONTAINER_NAME} is not running"
    exit 1
fi

echo -e "${GREEN}✓ Exporting schema from: ${CONTAINER_NAME}${NC}"

# Export structure only (no data)
docker exec "$CONTAINER_NAME" mysqldump \
    -u"$MYSQL_USER" \
    -p"$MYSQL_PASSWORD" \
    --no-data \
    --skip-triggers \
    --skip-add-drop-table \
    --skip-comments \
    "$MYSQL_DATABASE" > "$OUTPUT_FILE"

echo -e "${GREEN}✓ Structure exported to: ${OUTPUT_FILE}${NC}"
echo ""
echo "File size: $(du -h "$OUTPUT_FILE" | cut -f1)"
echo ""
echo "Use this to:"
echo "  - Compare structures between environments"
echo "  - Generate migration SQL by diffing schemas"
echo "  - Document current database structure"
