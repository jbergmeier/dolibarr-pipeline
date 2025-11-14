# Quick Start Guide

Schnellstart für die Dolibarr Dev-Pipeline in 30 Minuten.

## Voraussetzungen

- VPS mit Ubuntu 20.04+ (min. 4GB RAM, 50GB Disk)
- Root/Sudo Zugriff
- Domain mit DNS-Zugriff
- GitHub Account

## DNS Setup (mache das zuerst!)

Erstelle A-Records für deine Domain:

```
dev.dolibarr.yourdomain.de  →  YOUR_VPS_IP
int.dolibarr.yourdomain.de  →  YOUR_VPS_IP
dolibarr.yourdomain.de      →  YOUR_VPS_IP
n8n.yourdomain.de           →  YOUR_VPS_IP
```

## Installation (auf VPS)

### 1. Repository klonen

```bash
cd /opt
git clone https://github.com/yourusername/dolibarr-pipeline.git
cd dolibarr-pipeline
```

### 2. Setup ausführen

```bash
chmod +x scripts/*.sh
./scripts/setup-vps.sh
```

Folge den Prompts. Das Script installiert:
- Docker
- Nginx Proxy Manager
- n8n
- Docker Networks

### 3. Konfigurationen erstellen

```bash
# DEV
cp configs/dev/.env.example configs/dev/.env
nano configs/dev/.env
# Ändere: Passwörter, Domain

# INT
cp configs/int/.env.example configs/int/.env
nano configs/int/.env
# Ändere: Passwörter, Domain

# PROD
cp configs/prod/.env.example configs/prod/.env
nano configs/prod/.env
# Ändere: Passwörter, Domain, Version pinnen
```

### 4. Nginx Proxy Manager

```bash
# Öffne im Browser:
http://YOUR_VPS_IP:81

# Login:
Email: admin@example.com
Password: changeme

# WICHTIG: Passwort sofort ändern!
```

#### Proxy Hosts erstellen

1. Klicke "Proxy Hosts" → "Add Proxy Host"

**DEV:**
- Domain: `dev.dolibarr.yourdomain.de`
- Scheme: `http`
- Forward Hostname: `dolibarr-dev-app`
- Forward Port: `80`
- SSL: Request new certificate, Force SSL

**INT:**
- Domain: `int.dolibarr.yourdomain.de`
- Forward to: `dolibarr-int-app:80`
- SSL: Request new certificate, Force SSL

**PROD:**
- Domain: `dolibarr.yourdomain.de`
- Forward to: `dolibarr-prod-app:80`
- SSL: Request new certificate, Force SSL

**n8n:**
- Domain: `n8n.yourdomain.de`
- Forward to: `n8n:5678`
- SSL: Request new certificate, Force SSL

### 5. Deploy Environments

```bash
# Deploy DEV
./scripts/deploy.sh dev

# Warte 2 Minuten, dann prüfe:
curl https://dev.dolibarr.yourdomain.de

# Deploy INT
./scripts/deploy.sh int

# Teste Production später nach GitHub Setup
```

### 6. n8n Setup

```bash
# Öffne im Browser:
https://n8n.yourdomain.de

# Erstelle Account
# Username: admin
# Password: [SICHERES PASSWORT]
```

#### Workflows importieren

1. Erstelle Credentials:
   - Settings → Credentials → New
   - Type: "Header Auth"
   - Name: `github-webhook-token`
   - Header Name: `Authorization`
   - Header Value: `Bearer [GENERIERE TOKEN: openssl rand -hex 32]`

2. Erstelle Workflows:
   - Folge Anleitungen in `docs/n8n-workflows/`
   - Deployment Workflow
   - Backup Workflow
   - Health Check Workflow
   - Status API

3. Aktiviere alle Workflows

### 7. GitHub Setup

#### Repository erstellen

```bash
# Lokal auf deinem Rechner:
git init
git add .
git commit -m "Initial commit"
git branch -M main
git remote add origin https://github.com/yourusername/dolibarr-pipeline.git
git push -u origin main

# Branches erstellen
git checkout -b develop
git push -u origin develop

git checkout -b integration
git push -u origin integration
```

#### Secrets hinzufügen

GitHub → Settings → Secrets → Actions → New repository secret

```
N8N_WEBHOOK_URL:
https://n8n.yourdomain.de/webhook/deploy-dolibarr

N8N_WEBHOOK_TOKEN:
[DEIN TOKEN VON OBEN]

N8N_STATUS_URL:
https://n8n.yourdomain.de/webhook/deployment-status
```

#### Environments erstellen

GitHub → Settings → Environments → New environment

**development:**
- Name: `development`
- Keine Protections

**integration:**
- Name: `integration`
- Keine Protections

**production:**
- Name: `production`
- Required reviewers: [Dein Username]
- Deployment branches: Only `main`

### 8. Test Deployment

```bash
# Erstelle eine Änderung
git checkout develop
echo "# Test" >> test.txt
git add test.txt
git commit -m "Test: Initial deployment test"
git push origin develop

# GitHub Actions wird automatisch triggern
# Check: GitHub → Actions

# Nach erfolgreicher Deployment:
# Öffne: https://dev.dolibarr.yourdomain.de
```

## Erster Login Dolibarr

```
URL: https://dev.dolibarr.yourdomain.de
Username: admin
Password: [DOLI_ADMIN_PASSWORD aus configs/dev/.env]
```

## Erste Migration erstellen

```bash
# Auf VPS
cd /opt/dolibarr-pipeline

# Neue Migration
./scripts/create-migration.sh "test_custom_field"

# Bearbeiten
nano migrations/YYYYMMDD_HHMM_test_custom_field.sql

# Anwenden
./scripts/apply-migrations.sh dev

# Zu Git hinzufügen
git add migrations/
git commit -m "Add: Test migration"
git push
```

## Cheat Sheet

### Häufige Commands

```bash
# Status prüfen
docker ps

# Logs anzeigen
docker logs -f dolibarr-dev-app
docker logs -f dolibarr-dev-db
docker logs -f n8n

# Backup erstellen
./scripts/backup-db.sh dev

# Migration anwenden
./scripts/apply-migrations.sh dev

# Deployment
./scripts/deploy.sh dev

# Container neu starten
docker restart dolibarr-dev-app
```

### URLs

```
DEV:  https://dev.dolibarr.yourdomain.de
INT:  https://int.dolibarr.yourdomain.de
PROD: https://dolibarr.yourdomain.de
n8n:  https://n8n.yourdomain.de
NPM:  http://YOUR_VPS_IP:81
```

## Troubleshooting

### Container startet nicht

```bash
docker logs dolibarr-dev-app
# Prüfe Fehler, meist:
# - Falsche .env Werte
# - Port bereits belegt
# - Kein Disk Space
```

### Domain nicht erreichbar

1. Check DNS: `dig dev.dolibarr.yourdomain.de`
2. Check Container: `docker ps | grep dolibarr`
3. Check NPM: Proxy Host existiert?
4. Check SSL: Certificate erstellt?

### n8n Webhook funktioniert nicht

1. Check n8n Container: `docker logs n8n`
2. Check Workflow: Aktiviert?
3. Check Token: Richtig in GitHub Secrets?
4. Test mit curl:
   ```bash
   curl -X POST https://n8n.yourdomain.de/webhook/deploy-dolibarr \
     -H "Authorization: Bearer YOUR_TOKEN" \
     -H "Content-Type: application/json" \
     -d '{"environment":"dev","branch":"develop","commit":"test"}'
   ```

### GitHub Actions schlägt fehl

1. Check Actions Tab auf GitHub
2. Check n8n Execution
3. Check VPS Logs
4. Check Secrets korrekt?

## Nächste Schritte

- [ ] Teste kompletten Deployment-Flow (dev → int → prod)
- [ ] Erstelle erste echte Migration
- [ ] Konfiguriere Backup-Notifications
- [ ] Aktiviere Health-Check Alerts
- [ ] Dokumentiere eigene Dolibarr-Anpassungen
- [ ] Setup Monitoring Dashboard (optional)
- [ ] Konfiguriere Firewall
- [ ] Setup SSH-Key Auth (disable password)

## Support

Siehe vollständige Dokumentation: [README.md](README.md)

Bei Problemen: GitHub Issues

Viel Erfolg! 🚀
