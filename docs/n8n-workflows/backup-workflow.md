# Backup Workflow

Automatische tägliche Backups aller Dolibarr Instanzen.

## Trigger
- **Schedule**: Täglich um 02:00 Uhr
- **Timezone**: Europe/Berlin

## Workflow Aufbau

### 1. Schedule Trigger Node
- **Node**: Schedule Trigger
- **Mode**: Every day
- **Hour**: 2
- **Minute**: 0

### 2. Set Node: Environments
```javascript
return [
  { json: { environment: 'dev', priority: 'low' } },
  { json: { environment: 'int', priority: 'medium' } },
  { json: { environment: 'prod', priority: 'critical' } }
];
```

### 3. Execute Command Node: Create Backup
```bash
cd /path/to/dolibarr-pipeline && ./scripts/backup-db.sh {{ $json.environment }}
```
- **Execute Once**: Deaktiviert (für jedes Environment)

### 4. Function Node: Parse Backup Result
```javascript
const output = $json.stdout;
const errors = $json.stderr;

// Extract backup file path from output
const fileMatch = output.match(/File: (.+)/);
const sizeMatch = output.match(/Size: (.+)/);

return {
  json: {
    environment: $('Set: Environments').item.json.environment,
    priority: $('Set: Environments').item.json.priority,
    success: !errors && fileMatch,
    backupFile: fileMatch ? fileMatch[1] : null,
    backupSize: sizeMatch ? sizeMatch[1] : null,
    timestamp: new Date().toISOString(),
    errors: errors
  }
};
```

### 5. IF Node: Check Success
- **Condition**: `{{ $json.success }}` equals `true`

### 6A. Success Branch: Optional Cloud Upload
Optional: Upload zu S3, Dropbox, etc.

**HTTP Request Node: Upload to Cloud**
```javascript
// Beispiel für S3 Upload
{
  "method": "PUT",
  "url": "https://your-bucket.s3.amazonaws.com/backups/{{ $json.environment }}/{{ $json.backupFile | basename }}",
  "authentication": "AWS",
  "body": "{{ $binary.data }}"
}
```

### 6B. Error Branch: Send Alert
**HTTP Request Node: Send Error Notification**
```javascript
{
  "text": "❌ Backup failed for {{ $json.environment }}",
  "priority": "{{ $json.priority }}",
  "error": "{{ $json.errors }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

### 7. Aggregate Node: Collect Results
- **Mode**: Combine all items
- Sammelt alle Ergebnisse

### 8. Function Node: Create Summary
```javascript
const items = $input.all();
const total = items.length;
const successful = items.filter(i => i.json.success).length;
const failed = total - successful;

let summary = `Backup Report - ${new Date().toISOString()}\n\n`;
summary += `Total: ${total} | Success: ${successful} | Failed: ${failed}\n\n`;

items.forEach(item => {
  const status = item.json.success ? '✅' : '❌';
  summary += `${status} ${item.json.environment.toUpperCase()}: `;

  if (item.json.success) {
    summary += `${item.json.backupSize}\n`;
  } else {
    summary += `Failed - ${item.json.errors}\n`;
  }
});

return {
  json: {
    summary: summary,
    total: total,
    successful: successful,
    failed: failed,
    allSuccess: failed === 0
  }
};
```

### 9. Send Summary Notification
**HTTP Request Node: Send Summary**
Sende Daily Summary via Email/Slack/Discord

```javascript
{
  "subject": "Dolibarr Backup Report - {{ $now.format('YYYY-MM-DD') }}",
  "text": "{{ $json.summary }}",
  "status": "{{ $json.allSuccess ? 'success' : 'warning' }}"
}
```

## Backup Retention

Die `backup-db.sh` Script behält automatisch die letzten 10 Backups.

Falls mehr Retention gewünscht:

### 10. Execute Command Node: Cleanup Old Backups (Optional)
```bash
# Behalte nur Backups der letzten 30 Tage
find /path/to/dolibarr-pipeline/backups/{{ $json.environment }}/ \
  -name "backup_*.sql.gz" \
  -mtime +30 \
  -delete
```

## Cloud Backup (Optional)

### S3 Upload
Falls S3 oder anderer Cloud-Storage gewünscht:

```bash
# Beispiel mit AWS CLI
aws s3 cp \
  /path/to/dolibarr-pipeline/backups/{{ $json.environment }}/backup_*.sql.gz \
  s3://your-bucket/dolibarr-backups/{{ $json.environment }}/ \
  --recursive \
  --exclude "*" \
  --include "backup_$(date +%Y%m%d)_*.sql.gz"
```

## Monitoring

### Backup Health Check
Zusätzlicher Check, ob Backups aktuell sind:

```bash
# Prüfe ob heutiges Backup existiert
LATEST_BACKUP=$(ls -t /path/to/dolibarr-pipeline/backups/prod/backup_*.sql.gz | head -n 1)
BACKUP_AGE=$((($(date +%s) - $(stat -c %Y "$LATEST_BACKUP")) / 3600))

if [ $BACKUP_AGE -gt 26 ]; then
  echo "ERROR: Latest backup is ${BACKUP_AGE} hours old"
  exit 1
fi
```

## Testing

Teste manuell:
```bash
# Trigger workflow via n8n
curl -X POST https://n8n.yourdomain.de/webhook/test-backup \
  -H "Authorization: Bearer YOUR_TOKEN"
```

Oder führe Script direkt aus:
```bash
ssh your-vps
cd /path/to/dolibarr-pipeline
./scripts/backup-db.sh dev
```

## Error Recovery

Bei fehlgeschlagenen Backups:
1. Check Logs: `docker logs dolibarr-{env}-db`
2. Check Disk Space: `df -h`
3. Manual Backup: `./scripts/backup-db.sh {env}`
4. Check n8n Logs
