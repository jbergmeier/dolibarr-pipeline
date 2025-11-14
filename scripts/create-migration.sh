#!/bin/bash

# Create a new migration file with timestamp
# Usage: ./create-migration.sh "description_of_change"

set -e

if [ -z "$1" ]; then
    echo "Usage: ./create-migration.sh \"description_of_change\""
    echo "Example: ./create-migration.sh \"add_custom_field_to_products\""
    exit 1
fi

# Get timestamp
TIMESTAMP=$(date +"%Y%m%d_%H%M")
DESCRIPTION=$(echo "$1" | tr ' ' '_' | tr '[:upper:]' '[:lower:]')
FILENAME="${TIMESTAMP}_${DESCRIPTION}.sql"
FILEPATH="migrations/${FILENAME}"

# Create migration template
cat > "$FILEPATH" << EOF
-- Migration: ${DESCRIPTION}
-- Created: $(date +"%Y-%m-%d %H:%M:%S")
-- Description: $1

-- START MIGRATION
-- Add your SQL changes here


-- Example: Add column
-- ALTER TABLE \`llx_product\`
-- ADD COLUMN IF NOT EXISTS \`custom_field\` varchar(255) DEFAULT NULL;

-- Example: Create custom table
-- CREATE TABLE IF NOT EXISTS \`llx_custom_table\` (
--   \`rowid\` int(11) NOT NULL AUTO_INCREMENT,
--   \`label\` varchar(255) NOT NULL,
--   \`datec\` datetime DEFAULT NULL,
--   PRIMARY KEY (\`rowid\`)
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- END MIGRATION

-- Record this migration
INSERT IGNORE INTO \`llx_migrations\` (\`migration_file\`, \`applied_by\`)
VALUES ('${FILENAME}', 'manual');

-- Success message
SELECT 'Migration ${FILENAME} applied successfully' AS status;
EOF

echo "✓ Migration created: ${FILEPATH}"
echo ""
echo "Next steps:"
echo "1. Edit ${FILEPATH} and add your SQL changes"
echo "2. Test on dev: ./scripts/apply-migrations.sh dev"
echo "3. Commit to git: git add ${FILEPATH} && git commit -m 'Add migration: ${DESCRIPTION}'"
