# Deployment Status API

Einfacher API Endpoint für GitHub Actions, um den Deployment-Status abzufragen.

## Webhook URL
```
https://n8n.yourdomain.de/webhook/deployment-status
```

## Workflow Aufbau

### 1. Webhook Node
- **Path**: `deployment-status`
- **Method**: GET
- **Authentication**: Header Auth (`github-webhook-token`)
- **Response Mode**: Last Node

### 2. Function Node: Parse Query Parameters
```javascript
const query = $json.query;

return {
  json: {
    environment: query.environment,
    commit: query.commit,
    timestamp: new Date().toISOString()
  }
};
```

### 3. Function Node: Get Deployment Status
```javascript
const environment = $json.environment;
const commit = $json.commit;

// Get status from context (stored by deployment workflow)
const statusKey = `deployment_${environment}_${commit}`;
const deploymentData = $context.get(statusKey);

if (!deploymentData) {
  return {
    json: {
      status: 'unknown',
      message: 'No deployment found for this commit',
      environment: environment,
      commit: commit
    }
  };
}

return {
  json: {
    status: deploymentData.status,
    environment: deploymentData.environment,
    commit: deploymentData.commit,
    started_at: deploymentData.started_at,
    completed_at: deploymentData.completed_at,
    duration: deploymentData.duration,
    message: deploymentData.message
  }
};
```

### 4. Respond to Webhook Node
```javascript
{
  "status": "{{ $json.status }}",
  "environment": "{{ $json.environment }}",
  "commit": "{{ $json.commit }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

## Integration mit Deployment Workflow

Der Deployment Workflow muss den Status speichern:

### In Deployment Workflow: Store Status Node
```javascript
const environment = $json.environment;
const commit = $json.commit;
const statusKey = `deployment_${environment}_${commit}`;

const deploymentData = {
  status: $json.success ? 'success' : 'failed',
  environment: environment,
  commit: commit,
  started_at: $('Parse Request').item.json.timestamp,
  completed_at: new Date().toISOString(),
  duration: calculateDuration(),
  message: $json.success ? 'Deployment completed' : $json.errors
};

// Store in context (expires after 24h)
$context.set(statusKey, deploymentData, { ttl: 86400 });

return { json: deploymentData };
```

## Alternative: Database Storage

Für persistente Status-Speicherung, nutze eine Datenbank:

### PostgreSQL/MySQL Node
```sql
INSERT INTO deployment_status
  (environment, commit, status, started_at, completed_at, message)
VALUES
  ('{{ $json.environment }}',
   '{{ $json.commit }}',
   '{{ $json.status }}',
   '{{ $json.started_at }}',
   '{{ $json.completed_at }}',
   '{{ $json.message }}')
ON DUPLICATE KEY UPDATE
  status = '{{ $json.status }}',
  completed_at = '{{ $json.completed_at }}',
  message = '{{ $json.message }}';
```

Query Status:
```sql
SELECT status, environment, commit, started_at, completed_at, message
FROM deployment_status
WHERE environment = '{{ $json.environment }}'
  AND commit = '{{ $json.commit }}'
ORDER BY started_at DESC
LIMIT 1;
```

## Alternative: File-Based Storage

### Deployment Workflow: Write Status File
```bash
echo '{
  "status": "{{ $json.status }}",
  "environment": "{{ $json.environment }}",
  "commit": "{{ $json.commit }}",
  "timestamp": "{{ $json.timestamp }}"
}' > /tmp/deployment_status_{{ $json.environment }}_{{ $json.commit }}.json
```

### Status API: Read Status File
```bash
cat /tmp/deployment_status_{{ $json.environment }}_{{ $json.commit }}.json
```

## Extended Status Information

### Deployment History Endpoint

**Webhook**: `/webhook/deployment-history`

```javascript
// Get last 10 deployments for environment
const environment = $json.query.environment;
const history = [];

// Read from context or database
for (let i = 0; i < 10; i++) {
  const key = `deployment_history_${environment}_${i}`;
  const data = $context.get(key);
  if (data) history.push(data);
}

return { json: { environment, history } };
```

### Environment Status Endpoint

**Webhook**: `/webhook/environment-status`

Returns status of all environments:

```javascript
const environments = ['dev', 'int', 'prod'];
const status = {};

for (const env of environments) {
  const healthKey = `health_${env}`;
  const health = $context.get(healthKey) || 'unknown';

  const lastDeployKey = `last_deployment_${env}`;
  const lastDeploy = $context.get(lastDeployKey);

  status[env] = {
    health: health,
    lastDeployment: lastDeploy || null
  };
}

return { json: { environments: status, timestamp: new Date() } };
```

## Testing

Teste Status API:
```bash
# Query status
curl "https://n8n.yourdomain.de/webhook/deployment-status?environment=dev&commit=abc123" \
  -H "Authorization: Bearer YOUR_TOKEN"

# Expected response:
{
  "status": "success",
  "environment": "dev",
  "commit": "abc123",
  "timestamp": "2025-01-14T12:00:00Z"
}
```

## Cleanup

Automatisches Cleanup alter Status-Einträge:

### Schedule Trigger: Daily Cleanup
```javascript
// Clean up old deployment status (older than 7 days)
const keys = $context.keys();
const now = Date.now();
const maxAge = 7 * 24 * 60 * 60 * 1000; // 7 days

keys.forEach(key => {
  if (key.startsWith('deployment_')) {
    const data = $context.get(key);
    if (data && data.completed_at) {
      const age = now - new Date(data.completed_at).getTime();
      if (age > maxAge) {
        $context.delete(key);
      }
    }
  }
});

return { json: { cleaned: true, timestamp: new Date() } };
```

## Security

- Nutze Authentication Header für alle Webhooks
- Rotiere Token regelmäßig
- Rate Limiting in n8n aktivieren
- Logs regelmäßig prüfen

## Monitoring

Überwache API-Aufrufe:
- Response Times
- Error Rates
- Usage Patterns
- Failed Authentication Attempts
