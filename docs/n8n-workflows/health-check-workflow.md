# Health Check Workflow

Überwacht alle Dolibarr Instanzen und sendet Alerts bei Problemen.

## Trigger
- **Schedule**: Alle 15 Minuten
- **Timezone**: Europe/Berlin

## Workflow Aufbau

### 1. Schedule Trigger Node
- **Node**: Schedule Trigger
- **Mode**: Every 15 minutes

### 2. Set Node: Define Checks
```javascript
return [
  {
    json: {
      environment: 'dev',
      url: 'https://dev.dolibarr.yourdomain.de',
      container_app: 'dolibarr-dev-app',
      container_db: 'dolibarr-dev-db',
      alert_critical: false
    }
  },
  {
    json: {
      environment: 'int',
      url: 'https://int.dolibarr.yourdomain.de',
      container_app: 'dolibarr-int-app',
      container_db: 'dolibarr-int-db',
      alert_critical: false
    }
  },
  {
    json: {
      environment: 'prod',
      url: 'https://dolibarr.yourdomain.de',
      container_app: 'dolibarr-prod-app',
      container_db: 'dolibarr-prod-db',
      alert_critical: true
    }
  }
];
```

### 3. HTTP Request Node: Check Web Endpoint
- **Method**: GET
- **URL**: `{{ $json.url }}/public/test/version.php`
- **Timeout**: 10000ms
- **Continue On Fail**: Aktiviert
- **Output**: Full Response

### 4. Execute Command Node: Check Docker Containers
```bash
# Check if containers are running and healthy
echo "=== Container Status ==="
docker ps --filter "name={{ $json.container_app }}" --format "{{.Status}}"
docker ps --filter "name={{ $json.container_db }}" --format "{{.Status}}"

echo "=== Container Health ==="
docker inspect --format='{{.State.Health.Status}}' {{ $json.container_app }} 2>/dev/null || echo "no-healthcheck"
docker inspect --format='{{.State.Health.Status}}' {{ $json.container_db }} 2>/dev/null || echo "no-healthcheck"

echo "=== Container Uptime ==="
docker ps --filter "name={{ $json.container_app }}" --format "{{.Status}}"
```

### 5. Function Node: Analyze Health
```javascript
const env = $('Set: Define Checks').item.json;
const httpResponse = $('HTTP Request').item;
const dockerOutput = $json.stdout;

// Parse HTTP health
const httpHealthy = httpResponse.json &&
                    httpResponse.statusCode >= 200 &&
                    httpResponse.statusCode < 300;

// Parse Docker health
const containersRunning = dockerOutput.includes('Up');
const containersHealthy = dockerOutput.includes('healthy') ||
                          dockerOutput.includes('no-healthcheck');

// Calculate overall health
const isHealthy = httpHealthy && containersRunning && containersHealthy;

// Calculate uptime
const uptimeMatch = dockerOutput.match(/Up (\d+) (second|minute|hour|day)/);
const uptime = uptimeMatch ? uptimeMatch[0] : 'unknown';

return {
  json: {
    environment: env.environment,
    url: env.url,
    timestamp: new Date().toISOString(),

    // Overall status
    healthy: isHealthy,
    status: isHealthy ? 'ok' : 'error',

    // Detailed checks
    http: {
      healthy: httpHealthy,
      status_code: httpResponse.statusCode,
      response_time: httpResponse.headers['x-response-time'] || 'unknown'
    },

    docker: {
      running: containersRunning,
      healthy: containersHealthy,
      uptime: uptime,
      output: dockerOutput
    },

    // Alert settings
    alert_critical: env.alert_critical
  }
};
```

### 6. IF Node: Is Unhealthy?
- **Condition**: `{{ $json.healthy }}` equals `false`

### 7A. Unhealthy Branch: Check Alert Threshold

**Function Node: Check Previous Status**
```javascript
// Store status in n8n context or external DB
// This checks if this is the first failure or repeated

const environment = $json.environment;
const currentStatus = $json.status;

// Get previous status from context
const previousStatus = $context.get(`health_${environment}`) || 'ok';
const failureCount = $context.get(`failures_${environment}`) || 0;

// Update status
$context.set(`health_${environment}`, currentStatus);

if (currentStatus === 'error') {
  $context.set(`failures_${environment}`, failureCount + 1);
} else {
  $context.set(`failures_${environment}`, 0);
}

return {
  json: {
    ...$json,
    previousStatus: previousStatus,
    failureCount: failureCount + 1,
    newFailure: previousStatus === 'ok',
    persistentFailure: failureCount >= 3
  }
};
```

### 7B. IF Node: Should Alert?
- **Condition**: `{{ $json.newFailure || $json.persistentFailure }}`

### 8. Send Alert
**HTTP Request Node: Send Critical Alert**
```javascript
{
  "title": "🚨 Dolibarr {{ $json.environment.toUpperCase() }} is DOWN",
  "priority": "{{ $json.alert_critical ? 'critical' : 'high' }}",
  "environment": "{{ $json.environment }}",
  "url": "{{ $json.url }}",
  "status": {
    "http": "{{ $json.http.healthy ? 'OK' : 'FAILED' }} ({{ $json.http.status_code }})",
    "docker": "{{ $json.docker.running ? 'Running' : 'Stopped' }}",
    "uptime": "{{ $json.docker.uptime }}"
  },
  "failure_count": "{{ $json.failureCount }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

### 9. Healthy Branch: Send Recovery Alert (Optional)

**Function Node: Check Recovery**
```javascript
const environment = $json.environment;
const previousStatus = $context.get(`health_${environment}`) || 'ok';

$context.set(`health_${environment}`, 'ok');
$context.set(`failures_${environment}`, 0);

return {
  json: {
    ...$json,
    recovered: previousStatus === 'error',
    previousStatus: previousStatus
  }
};
```

**IF Node: Was Down?**
- **Condition**: `{{ $json.recovered }}` equals `true`

**Send Recovery Notification**
```javascript
{
  "title": "✅ Dolibarr {{ $json.environment.toUpperCase() }} is UP again",
  "environment": "{{ $json.environment }}",
  "url": "{{ $json.url }}",
  "uptime": "{{ $json.docker.uptime }}",
  "timestamp": "{{ $json.timestamp }}"
}
```

### 10. Store Metrics (Optional)
Speichere Metriken für Dashboards

**Function Node: Format Metrics**
```javascript
return {
  json: {
    metric: 'dolibarr_health',
    environment: $json.environment,
    value: $json.healthy ? 1 : 0,
    http_status: $json.http.status_code,
    timestamp: Math.floor(Date.now() / 1000)
  }
};
```

## Extended Checks

### Database Connection Check
Zusätzlicher Check für DB-Verbindung:

```bash
docker exec {{ $json.container_db }} mysql \
  -u${MYSQL_USER} -p${MYSQL_PASSWORD} \
  -e "SELECT 1" ${MYSQL_DATABASE}
```

### Disk Space Check
```bash
df -h | grep -E '(Filesystem|/var/lib/docker)'
```

### Memory Usage Check
```bash
docker stats --no-stream --format "table {{.Name}}\t{{.MemPerc}}\t{{.CPUPerc}}" | grep dolibarr
```

## Alert Channels

### Slack Integration
```javascript
{
  "channel": "#alerts",
  "username": "Dolibarr Monitor",
  "icon_emoji": ":warning:",
  "text": "{{ $json.title }}",
  "attachments": [{
    "color": "{{ $json.alert_critical ? 'danger' : 'warning' }}",
    "fields": [
      {"title": "Environment", "value": "{{ $json.environment }}", "short": true},
      {"title": "Status", "value": "{{ $json.status.http }}", "short": true}
    ]
  }]
}
```

### Email Notification
- **To**: your-email@domain.de
- **Subject**: `[ALERT] Dolibarr {{ $json.environment }} - {{ $json.status }}`
- **Body**: Full status details

### Discord/Telegram
Ähnlich wie Slack, nutze entsprechende Webhook-URLs

## Monitoring Dashboard

Optional: Sende Metriken an:
- Prometheus/Grafana
- InfluxDB/Telegraf
- Datadog
- Custom Dashboard

## Testing

Teste Health Check manuell:
```bash
# Stoppe Container
docker stop dolibarr-dev-app

# Warte auf Alert (innerhalb 15 Min)

# Starte Container wieder
docker start dolibarr-dev-app

# Sollte Recovery Alert senden
```

## Maintenance Mode

Deaktiviere Alerts während Maintenance:

```javascript
// In "Should Alert?" IF Node
const maintenanceMode = $context.get('maintenance_mode') || false;
return !maintenanceMode && ($json.newFailure || $json.persistentFailure);
```

Set maintenance mode:
```bash
curl -X POST https://n8n.yourdomain.de/webhook/maintenance \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{"enabled": true, "duration_minutes": 30}'
```
