# n8n Workflows für Dolibarr Pipeline

Diese n8n Workflows automatisieren das Deployment, Backups und Monitoring.

## Übersicht

1. **Deployment Workflow** - Führt Deployments aus (triggered von GitHub Actions)
2. **Backup Workflow** - Automatische tägliche Backups
3. **Health Check Workflow** - Überwacht alle Instanzen
4. **Deployment Status** - API Endpoint für GitHub Actions

## Voraussetzungen

- n8n ist installiert und läuft
- Docker Socket ist in n8n Container gemountet (`/var/run/docker.sock`)
- SSH-Zugriff zum VPS (falls n8n extern läuft)

## Wichtig: Credentials in n8n

Erstelle folgende Credentials in n8n:

1. **HTTP Header Auth**: `github-webhook-token`
   - Name: `Authorization`
   - Value: `Bearer YOUR_TOKEN_HERE` (gleicher Token wie N8N_WEBHOOK_TOKEN)

2. **SSH**: `vps-ssh` (nur wenn n8n extern läuft)
   - Host: Deine VPS IP
   - User: root oder deploy user
   - SSH Key

## Workflows

Siehe einzelne Dateien für Details:
- [Deployment Workflow](./deployment-workflow.md)
- [Backup Workflow](./backup-workflow.md)
- [Health Check Workflow](./health-check-workflow.md)
- [Deployment Status API](./deployment-status-api.md)
