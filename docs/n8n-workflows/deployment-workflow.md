# Deployment Workflow

Dieser Workflow wird von GitHub Actions getriggert und führt das Deployment durch.

## Webhook URL
```
https://n8n.yourdomain.de/webhook/deploy-dolibarr
```

## Workflow Aufbau

### 1. Webhook Node
- **Node**: Webhook
- **Path**: `deploy-dolibarr`
- **Method**: POST
- **Authentication**: Header Auth (Credential: `github-webhook-token`)
- **Response Mode**: Last Node

### 2. Function Node: Parse Request
```javascript
const payload = $json.body;

return {
  json: {
    environment: payload.environment,
    branch: payload.branch,
    commit: payload.commit,
    commitMessage: payload.commit_message,
    author: payload.author,
    repository: payload.repository,
    skipBackup: payload.skip_backup === 'true',
    timestamp: new Date().toISOString()
  }
};
```

### 3. IF Node: Check Environment
- **Condition**: `{{ $json.environment }}` is one of `dev`, `int`, `prod`
- **True**: Continue
- **False**: Return error

### 4. IF Node: Skip Backup?
- **Condition**: `{{ $json.skipBackup }}` equals `false`
- **True**: Create backup
- **False**: Skip to deployment

### 5. Execute Command Node: Backup
- **Node**: Execute Command
- **Command**:
```bash
cd /path/to/dolibarr-pipeline && ./scripts/backup-db.sh {{ $json.environment }}
```
- **Error**: On error, stop workflow and return error

### 6. Execute Command Node: Pull Code
```bash
cd /path/to/dolibarr-pipeline && git pull origin {{ $json.branch }}
```

### 7. Execute Command Node: Deploy
```bash
cd /path/to/dolibarr-pipeline && ./scripts/deploy.sh {{ $json.environment }} {{ $json.skipBackup ? '--skip-backup' : '' }}
```

### 8. Function Node: Check Deployment Success
```javascript
const output = $input.all()[0].json.stdout;
const errors = $input.all()[0].json.stderr;

const success = output.includes('Deployment completed successfully');

return {
  json: {
    success: success,
    environment: $('Parse Request').item.json.environment,
    commit: $('Parse Request').item.json.commit,
    timestamp: new Date().toISOString(),
    output: output,
    errors: errors
  }
};
```

### 9. IF Node: Deployment Success?
- **True**: Send success notification
- **False**: Send error notification

### 10. HTTP Request Node: Send Notification (Success)
Optional: Slack, Discord, Email, etc.
```javascript
{
  "text": "✅ Deployment successful",
  "environment": "{{ $json.environment }}",
  "commit": "{{ $json.commit }}",
  "author": "{{ $('Parse Request').item.json.author }}"
}
```

### 11. HTTP Request Node: Send Notification (Error)
```javascript
{
  "text": "❌ Deployment failed",
  "environment": "{{ $json.environment }}",
  "commit": "{{ $json.commit }}",
  "error": "{{ $json.errors }}"
}
```

### 12. Set Node: Store Status
Speichert den Status für die Status-API
```javascript
{
  "deployment_id": "{{ $('Parse Request').item.json.commit }}",
  "environment": "{{ $json.environment }}",
  "status": "{{ $json.success ? 'success' : 'failed' }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

### 13. Respond to Webhook Node
Gibt Response an GitHub Actions zurück
```javascript
{
  "status": "{{ $json.success ? 'success' : 'failed' }}",
  "environment": "{{ $json.environment }}",
  "commit": "{{ $json.commit }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

## Error Handling

Alle Execute Command Nodes sollten:
- **Continue On Fail**: Deaktiviert (Stop workflow on error)
- **Error Output**: Aktiviert für Logging

## Variablen anpassen

In den Execute Command Nodes, passe an:
- `/path/to/dolibarr-pipeline` → Tatsächlicher Pfad auf dem VPS
- Falls n8n extern läuft, nutze SSH Node statt Execute Command

## Testing

1. Erstelle den Workflow in n8n
2. Aktiviere den Webhook
3. Teste mit curl:

```bash
curl -X POST https://n8n.yourdomain.de/webhook/deploy-dolibarr \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{
    "environment": "dev",
    "branch": "develop",
    "commit": "test123",
    "commit_message": "Test deployment",
    "author": "testuser",
    "repository": "user/repo"
  }'
```

## Alternative: SSH Deployment

Falls n8n nicht auf dem gleichen Server läuft:

### SSH Node statt Execute Command
- **Authentication**: SSH Credential `vps-ssh`
- **Command**: Gleiche Commands wie oben
- **Working Directory**: `/path/to/dolibarr-pipeline`
