# GitHub Actions Setup

Diese Anleitung beschreibt die Einrichtung der GitHub Actions für automatische Deployments.

## Repository Secrets einrichten

Gehe zu: **Settings** → **Secrets and variables** → **Actions** → **New repository secret**

Füge folgende Secrets hinzu:

### 1. N8N_WEBHOOK_URL
Die Webhook-URL deiner n8n Deployment-Workflow.

```
https://n8n.yourdomain.de/webhook/deploy-dolibarr
```

### 2. N8N_WEBHOOK_TOKEN
Ein sicherer Token für die Authentifizierung.

```bash
# Generiere einen Token:
openssl rand -hex 32
```

### 3. N8N_STATUS_URL
Die URL zum Abfragen des Deployment-Status.

```
https://n8n.yourdomain.de/webhook/deployment-status
```

## Environments konfigurieren

Gehe zu: **Settings** → **Environments**

### Development Environment
- Name: `development`
- Deployment branches: `develop`
- No protection rules needed

### Integration Environment
- Name: `integration`
- Deployment branches: `integration`
- Optional: Required reviewers

### Production Environment
- Name: `production`
- Deployment branches: `main` only
- **Required reviewers**: Mindestens 1 Person
- **Wait timer**: Optional (z.B. 5 Minuten)

## Branch Protection Rules

Gehe zu: **Settings** → **Branches** → **Add rule**

### Für `main` Branch
- ✅ Require a pull request before merging
- ✅ Require approvals (mindestens 1)
- ✅ Require status checks to pass
- ✅ Require branches to be up to date

### Für `integration` Branch
- ✅ Require a pull request before merging
- ✅ Require status checks to pass

## Workflows

### Deploy to DEV
- **Trigger**: Automatisch bei Push auf `develop`
- **File**: `.github/workflows/deploy-dev.yml`
- **Environment**: development

### Deploy to INT
- **Trigger**: Automatisch bei Push auf `integration`
- **File**: `.github/workflows/deploy-int.yml`
- **Environment**: integration

### Deploy to PROD
- **Trigger**: Manuell via GitHub UI
- **File**: `.github/workflows/deploy-prod.yml`
- **Environment**: production
- **Requires**: Manual approval

### Validate Migrations
- **Trigger**: Automatisch bei Pull Requests mit Migration-Änderungen
- **File**: `.github/workflows/validate-migrations.yml`
- **Prüft**: Dateinamen-Konventionen und SQL-Syntax

## Deployment-Flow

```
1. Feature entwickeln auf Feature-Branch
   ↓
2. Pull Request zu develop
   → Validate Migrations Workflow läuft
   ↓
3. Merge zu develop
   → Deploy to DEV Workflow startet
   → n8n führt Deployment durch
   ↓
4. Pull Request zu integration
   ↓
5. Merge zu integration
   → Deploy to INT Workflow startet
   ↓
6. Pull Request zu main
   → Code Review
   ↓
7. Merge zu main
   ↓
8. Manueller Trigger: Deploy to PROD
   → Approval erforderlich
   → n8n führt Deployment durch
```

## Manuelles Deployment triggern

1. Gehe zu: **Actions** → **Deploy to PROD**
2. Klicke: **Run workflow**
3. Wähle Branch: `main`
4. Optional: Skip backup (nicht empfohlen)
5. Klicke: **Run workflow**
6. Warte auf Approval
7. Approve das Deployment

## Troubleshooting

### Workflow schlägt fehl
1. Prüfe GitHub Actions Logs
2. Prüfe n8n Workflow Logs
3. Prüfe VPS Docker Logs: `docker logs dolibarr-{env}-app`

### Webhook erreicht n8n nicht
- Prüfe N8N_WEBHOOK_URL Secret
- Prüfe n8n Container: `docker logs n8n`
- Prüfe Nginx Proxy Manager Konfiguration

### Deployment-Status nicht abrufbar
- Prüfe N8N_STATUS_URL Secret
- Stelle sicher, dass n8n Status-Endpoint existiert

## Best Practices

1. **Immer über develop entwickeln**: Niemals direkt auf main pushen
2. **Pull Requests nutzen**: Code Review ist wichtig
3. **Migrations validieren**: Vor dem Merge testen
4. **Production Backups**: Niemals `skip_backup` in Production
5. **Rollback-Plan**: Immer vor Production-Deployment bereit haben
