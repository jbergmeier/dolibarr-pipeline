# Contributing Guide

Vielen Dank, dass du zur Dolibarr Pipeline beitragen möchtest!

## Development Workflow

### 1. Feature entwickeln

```bash
# Neuen Feature Branch erstellen
git checkout develop
git pull origin develop
git checkout -b feature/your-feature-name

# Entwickle dein Feature
# ...

# Committe deine Änderungen
git add .
git commit -m "Add: Your feature description"
```

### 2. Pull Request erstellen

```bash
# Push zu GitHub
git push origin feature/your-feature-name

# Erstelle Pull Request auf GitHub:
# Base: develop
# Compare: feature/your-feature-name
```

### 3. Code Review

- Warte auf Review
- Behebe Review-Kommentare
- Push Updates zum gleichen Branch

### 4. Merge

Nach Approval:
- PR wird zu `develop` gemerged
- Automatisches Deployment zu DEV-Umgebung
- Feature testen auf dev.dolibarr.yourdomain.de

## Datenbank-Änderungen

### Migration erstellen

```bash
# Template generieren
./scripts/create-migration.sh "add_field_to_table"

# Migration-Datei bearbeiten
# migrations/YYYYMMDD_HHMM_add_field_to_table.sql
```

### Migration-Guidelines

1. **Immer idempotent**: Migration muss mehrfach ausführbar sein
2. **IF EXISTS verwenden**:
   ```sql
   ALTER TABLE `llx_table`
   ADD COLUMN IF NOT EXISTS `field` varchar(255);
   ```

3. **Für INDEXes prüfen**:
   ```sql
   SET @exist := (SELECT COUNT(*) FROM information_schema.statistics
                  WHERE table_name = 'llx_table'
                  AND index_name = 'idx_field');
   SET @sqlstmt := IF(@exist = 0,
     'ALTER TABLE llx_table ADD INDEX idx_field (field)',
     'SELECT "Index exists"');
   PREPARE stmt FROM @sqlstmt;
   EXECUTE stmt;
   ```

4. **Migration tracken**:
   ```sql
   INSERT IGNORE INTO `llx_migrations` (`migration_file`)
   VALUES ('YYYYMMDD_HHMM_description.sql');
   ```

5. **Testen auf dev**:
   ```bash
   ./scripts/apply-migrations.sh dev
   ```

## Code-Standards

### Commit Messages

Format: `Type: Description`

Types:
- `Add`: Neue Funktion
- `Update`: Verbesserung/Änderung
- `Fix`: Bug-Fix
- `Refactor`: Code-Refactoring
- `Docs`: Dokumentation
- `Test`: Tests hinzufügen
- `Chore`: Maintenance

Beispiele:
```
Add: Custom field to products
Fix: Migration syntax error
Update: Docker compose PHP memory limit
Docs: Add deployment troubleshooting guide
```

### Branch Namen

- Feature: `feature/description`
- Bugfix: `fix/description`
- Hotfix: `hotfix/description`
- Docs: `docs/description`

Beispiele:
```
feature/add-customer-portal
fix/database-connection-timeout
hotfix/critical-security-patch
docs/update-installation-guide
```

## Testing

### Lokales Testing

```bash
# Starte dev environment
cd docker
docker-compose -f docker-compose.base.yml -f docker-compose.dev.yml \
  --env-file ../configs/dev/.env up -d

# Logs prüfen
docker logs -f dolibarr-dev-app

# Teste Änderungen
# ...

# Cleanup
docker-compose -f docker-compose.base.yml -f docker-compose.dev.yml down
```

### Migration Testing

```bash
# Test auf dev
./scripts/apply-migrations.sh dev

# Prüfe Ergebnis
docker exec dolibarr-dev-db mysql -u$MYSQL_USER -p$MYSQL_PASSWORD $MYSQL_DATABASE \
  -e "DESCRIBE llx_your_table"

# Bei Fehler: Rollback
./scripts/restore-db.sh dev backups/dev/latest_backup.sql.gz
```

## Release Process

### Development → Integration

```bash
git checkout integration
git merge develop
git push origin integration

# Automatisches Deployment zu INT
# Teste auf int.dolibarr.yourdomain.de
```

### Integration → Production

```bash
git checkout main
git merge integration
git push origin main

# Manuelles Deployment:
# GitHub → Actions → Deploy to PROD → Run workflow
```

## Hotfixes

Für kritische Fixes in Production:

```bash
# Hotfix-Branch von main erstellen
git checkout main
git pull origin main
git checkout -b hotfix/critical-fix

# Fix implementieren
# ...

# Committe
git commit -m "Hotfix: Description of critical fix"

# Push und PR zu main
git push origin hotfix/critical-fix

# Nach Approval und Merge:
# Deploy zu Production via GitHub Actions

# Merge zurück zu develop und integration
git checkout develop
git merge main
git push origin develop

git checkout integration
git merge main
git push origin integration
```

## Custom Modules

Eigene Dolibarr-Module in `custom-modules/` ablegen:

```
custom-modules/
└── your_module/
    ├── core/
    ├── css/
    ├── js/
    ├── langs/
    └── your_module.php
```

Werden automatisch in alle Instanzen gemountet.

## Scripts hinzufügen

Neue Scripts in `scripts/`:

1. Shell-Script erstellen
2. Shebang hinzufügen: `#!/bin/bash`
3. Set error handling: `set -e`
4. Ausführbar machen: `chmod +x scripts/your-script.sh`
5. Dokumentieren in README.md

## Dokumentation

### README aktualisieren

Bei größeren Änderungen, aktualisiere:
- README.md (Haupt-Dokumentation)
- Relevante Docs in `docs/`
- CHANGELOG.md

### Neue Dokumentation

Erstelle neue Docs in `docs/`:
- Markdown-Format
- Klare Struktur
- Code-Beispiele
- Screenshots (falls hilfreich)

## n8n Workflows

### Workflow aktualisieren

1. Exportiere Workflow aus n8n (JSON)
2. Dokumentiere Änderungen in `docs/n8n-workflows/`
3. Committe Dokumentation (nicht JSON, zu groß)

### Neuer Workflow

1. Erstelle in n8n
2. Teste ausgiebig
3. Dokumentiere in `docs/n8n-workflows/new-workflow.md`
4. Update `docs/n8n-workflows/README.md`

## Security

### Secrets handhaben

- NIE `.env` Dateien committen
- NIE Passwörter in Code
- Nutze GitHub Secrets
- Nutze n8n Credentials

### Security Issues

Bei Sicherheitsproblemen:
1. NICHT öffentlich in Issues posten
2. Kontaktiere Maintainer direkt
3. Beschreibe Problem detailliert
4. Warte auf Koordination vor Disclosure

## Fragen?

- Erstelle ein Issue auf GitHub
- Beschreibe Problem klar
- Füge relevante Logs hinzu
- Gebe Schritte zur Reproduktion an

## Danke!

Jeder Beitrag ist wertvoll, egal ob:
- Code
- Dokumentation
- Bug Reports
- Feature Requests
- Tests
- Reviews

Vielen Dank für deine Unterstützung!
