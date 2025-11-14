# Dolibarr Dev-Pipeline

Automatisierte CI/CD Pipeline für mehrere Dolibarr-Instanzen auf einem VPS mit Nginx Proxy Manager und n8n.

## Features

- 🚀 **Automatische Deployments** via GitHub Actions
- 🔄 **3-Tier Umgebungen**: dev, integration, production
- 🗄️ **Datenbank-Migrationen** mit Versionskontrolle
- 🔒 **SSL Management** via Nginx Proxy Manager
- 🤖 **Automatisierung** mit n8n
- 📦 **Docker-basiert** - einfaches Setup und Skalierung
- 💾 **Automatische Backups** mit Retention
- 📊 **Health Monitoring** aller Instanzen

## Architektur

```
VPS
├── Nginx Proxy Manager (Port 80/443, 81)
│   ├── dev.dolibarr.yourdomain.de → dolibarr-dev-app
│   ├── int.dolibarr.yourdomain.de → dolibarr-int-app
│   ├── dolibarr.yourdomain.de → dolibarr-prod-app
│   └── n8n.yourdomain.de → n8n
│
├── n8n (Port 5678)
│   ├── Deployment Automation
│   ├── Backup Workflows
│   └── Health Monitoring
│
└── Dolibarr Instances
    ├── dev (dolibarr-dev-app + dolibarr-dev-db)
    ├── int (dolibarr-int-app + dolibarr-int-db)
    └── prod (dolibarr-prod-app + dolibarr-prod-db)
```

## Repository-Struktur

```
dolibarr-pipeline/
├── docker/
│   ├── docker-compose.base.yml          # Basis-Konfiguration
│   ├── docker-compose.dev.yml           # Development
│   ├── docker-compose.int.yml           # Integration
│   ├── docker-compose.prod.yml          # Production
│   ├── nginx-proxy-manager/
│   │   └── docker-compose.yml
│   └── n8n/
│       └── docker-compose.yml
│
├── configs/
│   ├── dev/.env.example
│   ├── int/.env.example
│   └── prod/.env.example
│
├── migrations/
│   ├── 00000000_0000_init_migrations.sql
│   └── YYYYMMDD_HHMM_description.sql
│
├── scripts/
│   ├── setup-vps.sh                     # Initiales VPS Setup
│   ├── deploy.sh                        # Deployment Script
│   ├── backup-db.sh                     # Backup Script
│   ├── restore-db.sh                    # Restore Script
│   ├── apply-migrations.sh              # Migrationen anwenden
│   ├── create-migration.sh              # Neue Migration erstellen
│   └── export-db-structure.sh           # DB-Struktur exportieren
│
├── .github/workflows/
│   ├── deploy-dev.yml                   # Auto-Deploy zu dev
│   ├── deploy-int.yml                   # Auto-Deploy zu int
│   ├── deploy-prod.yml                  # Manual Deploy zu prod
│   └── validate-migrations.yml          # Migration Validierung
│
├── docs/
│   ├── GITHUB_SETUP.md                  # GitHub Actions Setup
│   └── n8n-workflows/                   # n8n Workflow Anleitungen
│       ├── deployment-workflow.md
│       ├── backup-workflow.md
│       ├── health-check-workflow.md
│       └── deployment-status-api.md
│
└── custom-modules/                      # Eigene Dolibarr-Module
```

## Quick Start

### 1. VPS Vorbereitung

```bash
# Klone Repository auf VPS
git clone https://github.com/yourusername/dolibarr-pipeline.git
cd dolibarr-pipeline

# Führe Setup-Script aus
chmod +x scripts/*.sh
./scripts/setup-vps.sh
```

Das Setup-Script installiert:
- Docker & Docker Compose
- Nginx Proxy Manager
- n8n
- Proxy Network

### 2. Umgebungen konfigurieren

```bash
# Erstelle .env Dateien aus Templates
for env in dev int prod; do
  cp configs/$env/.env.example configs/$env/.env
  # Editiere configs/$env/.env mit echten Werten
done
```

**Wichtig**: Ändere alle Passwörter in den `.env` Dateien!

### 3. Nginx Proxy Manager konfigurieren

1. Öffne: `http://YOUR_VPS_IP:81`
2. Login:
   - Email: `admin@example.com`
   - Password: `changeme`
3. Ändere sofort das Passwort!
4. Erstelle Proxy Hosts:

| Domain | Forward to | SSL |
|--------|-----------|-----|
| dev.dolibarr.yourdomain.de | dolibarr-dev-app:80 | ✓ |
| int.dolibarr.yourdomain.de | dolibarr-int-app:80 | ✓ |
| dolibarr.yourdomain.de | dolibarr-prod-app:80 | ✓ |
| n8n.yourdomain.de | n8n:5678 | ✓ |

### 4. n8n konfigurieren

1. Öffne: `https://n8n.yourdomain.de`
2. Erstelle Account
3. Importiere Workflows aus `docs/n8n-workflows/`
4. Konfiguriere Credentials (siehe [docs/n8n-workflows/README.md](docs/n8n-workflows/README.md))

### 5. GitHub Repository Setup

1. Pushe Code zu GitHub
2. Konfiguriere GitHub Actions (siehe [docs/GITHUB_SETUP.md](docs/GITHUB_SETUP.md))
3. Erstelle Branches:
   ```bash
   git checkout -b develop
   git push origin develop

   git checkout -b integration
   git push origin integration
   ```

### 6. Erste Deployments

```bash
# Development (automatisch bei Push zu develop)
git checkout develop
git push

# Integration (automatisch bei Push zu integration)
git checkout integration
git merge develop
git push

# Production (manuell via GitHub Actions UI)
# GitHub → Actions → Deploy to PROD → Run workflow
```

## Deployment-Flow

```
Feature Branch
    ↓
develop → Auto-Deploy zu DEV
    ↓ (Pull Request)
integration → Auto-Deploy zu INT
    ↓ (Pull Request + Review)
main
    ↓ (Manual Trigger + Approval)
Production
```

## Datenbank-Migrationen

### Neue Migration erstellen

```bash
# Template erstellen
./scripts/create-migration.sh "add_custom_field_to_products"

# Erzeugt: migrations/20250114_1200_add_custom_field_to_products.sql
```

### Migration bearbeiten

```sql
-- migrations/20250114_1200_add_custom_field_to_products.sql

-- Add custom field
ALTER TABLE `llx_product`
ADD COLUMN IF NOT EXISTS `custom_field` varchar(255) DEFAULT NULL;

-- Record migration
INSERT IGNORE INTO `llx_migrations` (`migration_file`, `applied_by`)
VALUES ('20250114_1200_add_custom_field_to_products.sql', 'manual');

SELECT 'Migration applied successfully' AS status;
```

### Migration testen

```bash
# Auf dev testen
./scripts/apply-migrations.sh dev

# Bei Erfolg: zu Git hinzufügen
git add migrations/20250114_1200_add_custom_field_to_products.sql
git commit -m "Add custom field to products"
git push
```

### Automatische Anwendung

Migrationen werden automatisch angewendet:
- Bei Deployment via GitHub Actions
- Durch n8n Deployment Workflow

## Backup & Restore

### Manuelles Backup

```bash
# Backup erstellen
./scripts/backup-db.sh dev
./scripts/backup-db.sh int
./scripts/backup-db.sh prod

# Backups sind in: backups/{env}/backup_{env}_{timestamp}.sql.gz
```

### Automatische Backups

n8n erstellt täglich um 02:00 Uhr Backups aller Umgebungen.

### Restore

```bash
# Restore aus Backup
./scripts/restore-db.sh dev backups/dev/backup_dev_20250114_120000.sql.gz

# WARNUNG: Ersetzt aktuelle Datenbank!
```

## Scripts

### deploy.sh
Deployed eine Umgebung

```bash
# Standard Deployment
./scripts/deploy.sh dev

# Ohne Backup
./scripts/deploy.sh dev --skip-backup

# Ohne Migrationen
./scripts/deploy.sh dev --skip-migrations
```

### backup-db.sh
Erstellt Datenbank-Backup

```bash
./scripts/backup-db.sh [dev|int|prod] [backup_dir]
```

### restore-db.sh
Stellt Datenbank wieder her

```bash
./scripts/restore-db.sh [dev|int|prod] [backup_file]
```

### apply-migrations.sh
Wendet ausstehende Migrationen an

```bash
./scripts/apply-migrations.sh [dev|int|prod]
```

### create-migration.sh
Erstellt neue Migration

```bash
./scripts/create-migration.sh "description"
```

### export-db-structure.sh
Exportiert DB-Struktur (ohne Daten)

```bash
./scripts/export-db-structure.sh [dev|int|prod] [output_file]
```

## Monitoring

### Container Status

```bash
# Alle Container anzeigen
docker ps

# Logs anzeigen
docker logs dolibarr-dev-app
docker logs dolibarr-dev-db

# Logs folgen
docker logs -f dolibarr-prod-app
```

### Health Checks

n8n überwacht alle 15 Minuten:
- HTTP-Endpoints
- Docker Container Status
- Database Connections

Bei Problemen werden Alerts gesendet.

### Manueller Health Check

```bash
# App Status
docker ps | grep dolibarr

# App Health
docker inspect --format='{{.State.Health.Status}}' dolibarr-prod-app

# Database Connection
docker exec dolibarr-prod-db mysql -u$MYSQL_USER -p$MYSQL_PASSWORD -e "SELECT 1"
```

## Troubleshooting

### Container startet nicht

```bash
# Logs prüfen
docker logs dolibarr-dev-app

# Container neu starten
docker restart dolibarr-dev-app

# Container komplett neu bauen
cd docker
docker-compose -f docker-compose.base.yml -f docker-compose.dev.yml --env-file ../configs/dev/.env down
docker-compose -f docker-compose.base.yml -f docker-compose.dev.yml --env-file ../configs/dev/.env up -d
```

### Migration schlägt fehl

```bash
# Migration-Status prüfen
docker exec dolibarr-dev-db mysql -u$MYSQL_USER -p$MYSQL_PASSWORD $MYSQL_DATABASE \
  -e "SELECT * FROM llx_migrations ORDER BY applied_at DESC LIMIT 10"

# Migration manuell anwenden
docker exec -i dolibarr-dev-db mysql -u$MYSQL_USER -p$MYSQL_PASSWORD $MYSQL_DATABASE \
  < migrations/PROBLEMATIC_MIGRATION.sql
```

### Deployment schlägt fehl

1. Check GitHub Actions Logs
2. Check n8n Workflow Execution
3. Check VPS Docker Logs
4. Check Disk Space: `df -h`
5. Check Memory: `free -h`

### Dolibarr lädt nicht

1. Check Container: `docker ps | grep dolibarr-prod`
2. Check Logs: `docker logs dolibarr-prod-app`
3. Check Nginx Proxy Manager Config
4. Check DNS/Domain Settings
5. Check SSL Certificate

## Maintenance

### Updates

```bash
# Dolibarr Version updaten
# 1. In configs/{env}/.env anpassen:
DOLIBARR_VERSION=19.0.5

# 2. Deployment durchführen
./scripts/deploy.sh prod
```

### Cleanup

```bash
# Alte Docker Images löschen
docker system prune -a

# Alte Backups löschen (älter als 30 Tage)
find backups/ -name "*.sql.gz" -mtime +30 -delete
```

### Disk Space Management

```bash
# Größe der Volumes prüfen
docker system df -v

# Größte Verzeichnisse finden
du -h --max-depth=1 /var/lib/docker/volumes | sort -h
```

## Security Best Practices

1. ✅ Starke Passwörter in allen `.env` Dateien
2. ✅ `.env` Dateien NICHT in Git committen
3. ✅ GitHub Secrets für sensitive Daten
4. ✅ n8n Webhooks mit Token absichern
5. ✅ Nginx Proxy Manager nur über VPN/IP-Whitelist erreichbar
6. ✅ Regelmäßige Updates von Docker Images
7. ✅ Firewall konfigurieren (nur 80, 443, 22 offen)
8. ✅ SSH Key-based Authentication
9. ✅ Regelmäßige Backups testen
10. ✅ Production Deployments nur von `main` Branch

## Erweiterungen

### Slack Notifications

In n8n Workflows:
- Slack Node hinzufügen
- Webhook-URL konfigurieren
- Notifications für Deployments/Alerts senden

### Monitoring Dashboard

Integration mit:
- Grafana + Prometheus
- Uptime Kuma
- Netdata

### Multi-VPS Setup

Für größere Setups:
- Database auf separatem Server
- Load Balancer vor App-Servern
- Redis für Caching/Sessions

### Staging Environment

Weitere Umgebung hinzufügen:
1. `docker/docker-compose.staging.yml` erstellen
2. `configs/staging/.env` erstellen
3. GitHub Workflow `deploy-staging.yml` erstellen
4. n8n Workflows anpassen

## Support

- **Dolibarr Dokumentation**: https://www.dolibarr.org/documentation
- **Docker Dokumentation**: https://docs.docker.com
- **n8n Dokumentation**: https://docs.n8n.io
- **GitHub Actions**: https://docs.github.com/actions

## Lizenz

Dieses Setup ist frei verwendbar. Dolibarr selbst steht unter GPL v3.

## Changelog

### 2025-01-14 - Initial Release
- Docker-basiertes Multi-Environment Setup
- Automatische Deployments via GitHub Actions
- Datenbank-Migrations-System
- n8n Automatisierung
- Nginx Proxy Manager Integration
- Backup & Monitoring Workflows
