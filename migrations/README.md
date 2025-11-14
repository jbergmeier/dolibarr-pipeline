# Database Migrations

Dieses Verzeichnis enthält alle Datenbank-Struktur-Änderungen für Dolibarr.

## Namenskonvention

Dateiname: `YYYYMMDD_HHMM_description.sql`

Beispiele:
- `20250114_1200_add_custom_table.sql`
- `20250115_0930_alter_user_fields.sql`

## Workflow

1. **Entwicklung**: Migration in `dev` erstellen und testen
2. **Export**: Struktur exportieren mit `./scripts/export-db-structure.sh dev`
3. **Commit**: Migration-Datei zu Git hinzufügen
4. **Deploy**: Automatisch via GitHub Actions auf int/prod angewendet

## Migration erstellen

```bash
# Neues Template erstellen
./scripts/create-migration.sh "description_of_change"

# Erzeugt: migrations/YYYYMMDD_HHMM_description_of_change.sql
```

## Manuelle Anwendung

```bash
# Auf bestimmter Umgebung
./scripts/apply-migrations.sh dev
./scripts/apply-migrations.sh int
./scripts/apply-migrations.sh prod
```

## Wichtig

- **NUR Struktur-Änderungen**, keine Daten!
- Migrations sind **idempotent** (mehrfach ausführbar)
- Bei ALTER TABLE immer `IF EXISTS` verwenden
- Bei CREATE TABLE immer `IF NOT EXISTS` verwenden
