# Biometrics Integration Playbook

Companion to `thecolinsourceoftruth.md`, `receipt-workflow-playbook.md`, `messaging-integration-playbook.md`, and `nutrition-integration-playbook.md`. Builds a local-first health/fitness data pipeline from Pixel Watch → Pixel 10 Pro Fold → Fitbit + Google Fit → Health Connect → Postgres on Gideon_AI → `ai.thecol.in`, with cross-domain joins to financial, messaging, travel, media, and nutrition data for queries no commercial fitness app can answer.

**Status:** Spec ready. Hypertension addendum (§B9, §B10) added May 2026 following BP diagnosis. Deploys after receipt playbook Phase D (Postgres + Metabase) is live.

**Naming note:** This is "biometrics" not "health" because Section 8 of the source of truth ("Health stack") covers UPS coordination, auto-power-on, observability, and self-healing — system health, not body health. Different domains, separate vocabulary.

**Privacy posture:** Body data is sensitive. Same strictness as messaging — Tailscale or single-user Cloudflare Access only, never synced to Google Sheets, isolated MCP wrapper with explicit scope claim, encrypted at rest, controllable right-to-delete. BP readings and medication adherence are S3 (medical); aggregates are S2.

---

## Table of contents

1. Architecture overview
2. Identity strategy: the colinist@gmail.com Fitbit workaround
3. Data model
4. Phase B1 — On-device pipeline (watch → Fitbit/Google Fit → Health Connect)
5. Phase B2 — Health Connect → Home Assistant bridge
6. Phase B3 — Home Assistant → Postgres
7. Phase B4 — Optional augmentations (largely obviated by Fitbit reactivation)
8. Phase B5 — Cross-domain queries (the magic)
9. Phase B6 — MCP wrapper
10. Phase B7 — Dashboards (baseline)
11. Phase B8 — Privacy hardening
12. Phase B9 — Hypertension automation (BP threshold + medication tracking)
13. Phase B10 — Hypertension dashboard
14. What works, what's fragile
15. Build time and deployment order

---

## 1. Architecture overview

```
   Pixel Watch (Fitbit firmware, signed into colinist@gmail.com)
        │ (Bluetooth → Pixel Fold, automatic)
        ▼
   Pixel 10 Pro Fold
   ┌─────────────────────────────────────────────────────┐
   │  Fitbit app (signed in: colinist@gmail.com)         │
   │   - Continuous HR, RHR, HRV                         │
   │   - Sleep stages + sleep score                      │
   │   - Daily Readiness / Stress / Cardio Fitness       │
   │     (proprietary — may not export to HC; see §2)    │
   │   ↓ writes to                                       │
   │  Google Fit (signed in: colin@thecol.in)            │
   │   - Steps, distance, calories, active min           │
   │   - Workouts                                        │
   │   ↓ both write to                                   │
   │  Health Connect (device-local, account-agnostic)    │
   │                                                     │
   │  Omron Connect (Omron Evolv BP monitor pairing)     │
   │   - Writes BP readings to Google Fit → HC           │
   │                                                     │
   │  HealthConnect_to_HomeAssistant bridge              │
   │   - reads HC, pushes to HA REST API                 │
   │   - 15-minute interval, battery-friendly            │
   └──────────────────────┬──────────────────────────────┘
                          │ Tailscale
                          ▼
   Gideon_AI (Minisforum AI X1 Pro-370)
   ┌─────────────────────────────────────────────────────┐
   │  Home Assistant                                     │
   │   - exposes sensor.health_connect_*                 │
   │   - exposes sensor.health_connect_bp_*              │
   │   - emits events on workout, sleep, BP reading      │
   │   - input_boolean.bp_med_taken (§B9)                │
   │                                                     │
   │  n8n (subscriber)                                   │
   │   - polls HA REST every 15 min for daily            │
   │   - listens for new workout/sleep/BP sessions       │
   │   - normalizes and writes to Postgres               │
   │   - medication reminder cron (§B9)                  │
   │                                                     │
   │  Postgres (same instance as receipts)               │
   │  ╔════════════════════════════════════════════════╗ │
   │  ║  biometric_daily   (per-metric/day)            ║ │
   │  ║  biometric_workouts (sessions)                 ║ │
   │  ║  biometric_sleep   (sessions, full w/ Fitbit)  ║ │
   │  ║  biometric_timeseries (HR, continuous w/ FB)   ║ │
   │  ║  bp_readings       (S3, per reading)           ║ │
   │  ║  medication_log    (S3, doses/skips)           ║ │
   │  ║                                                ║ │
   │  ║  + shared with: receipts, transactions,        ║ │
   │  ║    messages, contacts, food_log (cross-domain) ║ │
   │  ╚════════════════════════════════════════════════╝ │
   └──────────────────────┬──────────────────────────────┘
                          │
                          ▼
   MCP wrapper (mcp-biometrics.thecol.in)
        │ Tailscale-only OR Cloudflare Access
        │ requires biometrics:read scope claim
        │ S3 reads (bp_readings, medication_log) require
        │ §7.10 per-call phone-tap auth
        ▼
   ai.thecol.in / Claude Desktop
   "Was BP worse the week I missed two evening doses?"
   "Sodium intake vs morning BP, 30-day rolling"
   "HRV during stressful messaging weeks?"
   "Activity level vs evening Plex viewing?"
```

**Components added vs base stack:**

- HealthConnect_to_HomeAssistant Android app on Pixel 10 Pro Fold
- Fitbit app on Pixel Fold signed into `colinist@gmail.com` (personal Google account, separate from Workspace identity)
- Omron Connect app on Pixel Fold for BP monitor pairing
- New tables in existing `receipts` Postgres database (6 tables: 4 prefixed `biometric_`, plus `bp_readings` and `medication_log`)
- 4 new n8n workflows (daily metrics poller, workout/sleep event subscriber, BP threshold alerter, medication reminder/log)
- New MCP wrapper subdomain: `mcp-biometrics.thecol.in`

**Reused from existing stack:**

- Postgres on Gideon_AI (from receipt playbook)
- Home Assistant on Gideon_AI (already in Phase 4 of source of truth)
- n8n on Gideon_AI (already deployed)
- Metabase (from receipt playbook, new dashboards added)
- Cloudflare Workers + Access (already deployed)
- Tailscale (sole external access path)
- Restic (encrypted backups extend to new tables automatically)
- ntfy (BP threshold alerts ride existing `gideon-alerts` topic)

**Explicit non-dependencies:**

- No third-party fitness aggregators (Strava, MyFitnessPal cloud sync, etc.) — Health Connect on-device only
- No cloud-side SaaS for BP tracking (Omron Connect cloud is acceptable since Omron Evolv requires it for device pairing; data is mirrored locally)

---

## 2. Identity strategy: the colinist@gmail.com Fitbit workaround

### The original constraint (resolved May 2026)

The Google identity `colin@thecol.in` is a Workspace account. Fitbit accounts require personal Google accounts — Workspace accounts cannot create or sign into Fitbit. This was originally a hard block on the high-value metrics (continuous HR, RHR, HRV, sleep stages, sleep score).

### The workaround

Create a personal Google account dedicated to Fitbit (`colinist@gmail.com`). Sign into the Fitbit app on the Pixel Fold under that identity. Continue to sign into Google Fit and everything else under `colin@thecol.in`.

**Why this works:** Health Connect is a device-local layer, not an account-bound cloud service. It is account-agnostic for apps with write permission. The Fitbit app (under `colinist@gmail.com`) writes its data to Health Connect on the device. The HealthConnect_to_HomeAssistant bridge reads from HC and pushes to Gideon over Tailscale. The bridge does not care which Google account wrote the data, only that it lives in HC.

**Identity isolation:** `colinist@gmail.com` is single-purpose. Not used for email, not used for anything else. Reduces blast radius if compromised. Vaultwarden holds credentials + TOTP. No SSO connections.

### What this unlocks

Body metrics now flowing through HC (and therefore through Gideon's pipeline):

- **Continuous background heart rate** — sample-level, written to HC throughout the day
- **Resting heart rate** — computed by Fitbit, written to HC daily
- **HRV (RMSSD)** — computed overnight by Fitbit, written to HC daily
- **Sleep stages** — light/deep/REM/awake, written to HC per session
- **Sleep score** — Fitbit's 0-100 composite, written to HC

### What likely remains Fitbit-app-only

These are proprietary Fitbit-computed scores that historically do not write to Health Connect. Verify status periodically:

- **Daily Readiness Score**
- **Stress Management Score**
- **Cardio Fitness Score**

If any of these appear in HC after Fitbit activation, capture them. Otherwise, they remain visible only in the Fitbit app and cannot be queried by Gideon.

### Verification gate (run before claiming the gap is closed)

After 48 hours of normal wear:

1. Pixel Fold → Health Connect app → Data and access → Fitbit row
2. Confirm Fitbit has *write* permission for: Heart rate, Resting heart rate, Heart rate variability, Sleep, Sleep stages
3. Pixel Fold → Health Connect → browse each category, confirm Fitbit-sourced data is present in the last 24h:
   - Vitals → Heart rate: should show many samples per hour, not just workout periods
   - Vitals → Resting heart rate: daily value
   - Vitals → Heart rate variability: nightly value
   - Sleep → sessions with stage breakdown
4. If sample-level HR is missing but daily aggregates are present: partial closure. `biometric_timeseries` will be sparser than expected.

### Privacy note

Adding `colinist@gmail.com` introduces a second Google cloud surface storing body data. Fitbit cloud (under `colinist@gmail.com`) and Google Fit cloud (under `colin@thecol.in`) both retain copies. Not materially worse than the pre-existing Google Fit cloud sync, but a real expansion of cloud-held PII. Mitigation: the local mirror in Postgres is canonical; cloud copies are upstream truth Colin cannot fully control but can rotate by deleting the Fitbit account if needed.

---

## 3. Data model

Add to the same Postgres database the receipt and messaging workflows use. New tables prefixed `biometric_` to avoid namespace collision. BP and medication tables sit alongside but are not `biometric_*`-prefixed because they classify differently (S3 vs S2).

```sql
-- Already enabled if you ran receipt playbook + messaging playbook:
-- CREATE EXTENSION IF NOT EXISTS pg_trgm;
-- CREATE EXTENSION IF NOT EXISTS vector;

-- ============================================================
-- biometric_daily: one row per metric per day
-- ============================================================

CREATE TABLE biometric_daily (
    id              SERIAL PRIMARY KEY,
    date            DATE NOT NULL,
    metric          TEXT NOT NULL,              -- see catalog below
    value           NUMERIC NOT NULL,
    unit            TEXT NOT NULL,              -- 'count', 'min', 'kcal', 'meters', 'kg', 'bpm', 'ms', 'mg'
    source          TEXT NOT NULL DEFAULT 'health_connect',
                    -- 'health_connect', 'manual', 'derived', 'fitbit_via_hc'
    metadata        JSONB,                      -- e.g. source app, confidence
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (date, metric, source)
);

CREATE INDEX idx_biometric_daily_date ON biometric_daily(date DESC);
CREATE INDEX idx_biometric_daily_metric ON biometric_daily(metric);

-- ============================================================
-- biometric_workouts: one row per workout session
-- ============================================================

CREATE TABLE biometric_workouts (
    id              SERIAL PRIMARY KEY,
    start_at        TIMESTAMPTZ NOT NULL,
    end_at          TIMESTAMPTZ NOT NULL,
    workout_type    TEXT,                       -- 'running', 'walking', 'cycling', etc.
    duration_min    NUMERIC,
    distance_km     NUMERIC,
    calories        NUMERIC,
    avg_hr          NUMERIC,
    max_hr          NUMERIC,
    avg_pace_min_km NUMERIC,
    elevation_gain_m NUMERIC,
    gps_track       JSONB,
    metadata        JSONB,
    source          TEXT NOT NULL DEFAULT 'health_connect',
    source_session_id TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (source, source_session_id)
);

CREATE INDEX idx_workouts_start ON biometric_workouts(start_at DESC);
CREATE INDEX idx_workouts_type ON biometric_workouts(workout_type);

-- ============================================================
-- biometric_sleep: one row per sleep session
-- With Fitbit active, stages and score populate.
-- ============================================================

CREATE TABLE biometric_sleep (
    id              SERIAL PRIMARY KEY,
    start_at        TIMESTAMPTZ NOT NULL,
    end_at          TIMESTAMPTZ NOT NULL,
    duration_min    NUMERIC NOT NULL,
    in_bed_min      NUMERIC,
    asleep_min      NUMERIC,
    efficiency_pct  NUMERIC,
    awakenings      INT,
    stages          JSONB,                      -- {deep_min, light_min, rem_min, awake_min}
    score           INT,                        -- Fitbit 0-100 composite
    source          TEXT NOT NULL DEFAULT 'health_connect',
    source_session_id TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (source, source_session_id)
);

CREATE INDEX idx_sleep_start ON biometric_sleep(start_at DESC);

CREATE VIEW v_biometric_sleep_by_date AS
SELECT
    (end_at AT TIME ZONE 'America/Los_Angeles')::date AS sleep_date,
    duration_min,
    asleep_min,
    efficiency_pct,
    awakenings,
    stages,
    score,
    start_at,
    end_at,
    source
FROM biometric_sleep;

-- ============================================================
-- biometric_timeseries: high-frequency samples
-- With Fitbit active, HR is continuous (5-15min cadence).
-- ============================================================

CREATE TABLE biometric_timeseries (
    ts              TIMESTAMPTZ NOT NULL,
    metric          TEXT NOT NULL,              -- 'hr', 'spo2'
    value           NUMERIC NOT NULL,
    workout_id      INT REFERENCES biometric_workouts(id),
    source          TEXT NOT NULL DEFAULT 'health_connect',
    keep            BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (ts, metric, source)
);

CREATE INDEX idx_ts_metric_ts ON biometric_timeseries(metric, ts DESC);
CREATE INDEX idx_ts_workout ON biometric_timeseries(workout_id) WHERE workout_id IS NOT NULL;

-- ============================================================
-- bp_readings: one row per BP measurement (S3)
-- Omron Evolv → Omron Connect → Fit → HC → bridge → here
-- ============================================================

CREATE TABLE bp_readings (
    id              SERIAL PRIMARY KEY,
    reading_at      TIMESTAMPTZ NOT NULL,
    systolic        INT NOT NULL,               -- mmHg
    diastolic       INT NOT NULL,               -- mmHg
    pulse           INT,                        -- bpm, often included
    arm             TEXT,                       -- 'left' / 'right' / NULL
    posture         TEXT,                       -- 'sitting' / 'standing' / NULL
    notes           TEXT,                       -- manual annotation
    flagged_high    BOOLEAN GENERATED ALWAYS AS (
                        systolic >= 140 OR diastolic >= 90
                    ) STORED,                   -- adjust thresholds per doctor
    source          TEXT NOT NULL DEFAULT 'omron_via_hc',
    source_session_id TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (source, source_session_id)
);

CREATE INDEX idx_bp_reading_at ON bp_readings(reading_at DESC);
CREATE INDEX idx_bp_flagged ON bp_readings(reading_at DESC) WHERE flagged_high;

-- Convenience view: AM vs PM averages
CREATE VIEW v_bp_daily AS
SELECT
    (reading_at AT TIME ZONE 'America/Los_Angeles')::date AS date,
    CASE
        WHEN EXTRACT(hour FROM reading_at AT TIME ZONE 'America/Los_Angeles') < 12 THEN 'AM'
        ELSE 'PM'
    END AS period,
    AVG(systolic)::INT AS avg_systolic,
    AVG(diastolic)::INT AS avg_diastolic,
    AVG(pulse)::INT AS avg_pulse,
    COUNT(*) AS reading_count,
    BOOL_OR(flagged_high) AS any_flagged
FROM bp_readings
GROUP BY 1, 2;

-- ============================================================
-- medication_log: doses taken or explicitly skipped (S3)
-- ============================================================

CREATE TABLE medication_log (
    id              SERIAL PRIMARY KEY,
    medication      TEXT NOT NULL,              -- e.g. 'lisinopril_10mg' (per-dose canonical name)
    scheduled_at    TIMESTAMPTZ NOT NULL,       -- when the dose was due
    taken_at        TIMESTAMPTZ,                -- when actually taken; NULL if skipped/missed
    status          TEXT NOT NULL,              -- 'taken' / 'skipped' / 'missed' / 'late'
    delay_min       NUMERIC GENERATED ALWAYS AS (
                        CASE WHEN taken_at IS NOT NULL
                        THEN EXTRACT(EPOCH FROM (taken_at - scheduled_at)) / 60
                        ELSE NULL END
                    ) STORED,
    notes           TEXT,
    source          TEXT NOT NULL DEFAULT 'ha_companion',
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_med_scheduled ON medication_log(scheduled_at DESC);
CREATE INDEX idx_med_med ON medication_log(medication);
```

### Metric catalog (canonical names for `biometric_daily.metric`)

With Fitbit active (post-workaround):

| Metric | Unit | Source | Notes |
|---|---|---|---|
| `steps` | count | HC | Daily total |
| `distance` | meters | HC | Daily total |
| `active_minutes` | min | HC | Daily total |
| `calories_total` | kcal | HC | Active + estimated BMR |
| `calories_active` | kcal | HC | Active only |
| `floors` | count | HC | Stairs climbed |
| `weight` | kg | HC | Last reading of day, manual until smart scale |
| `body_fat_pct` | pct | HC | Manual or scale |
| `hydration_ml` | ml | HC | If logged |
| `resting_hr` | bpm | HC (Fitbit) | Daily, Fitbit-computed |
| `hrv_rmssd` | ms | HC (Fitbit) | Overnight, Fitbit-computed |
| `avg_hr` | bpm | derived | From timeseries |
| `sleep_duration` | min | HC (Fitbit) | Per session |
| `sleep_efficiency` | pct | HC (Fitbit) | Per session |
| `sleep_score` | count | HC (Fitbit) | 0-100, Fitbit-computed |
| `sodium_total` | mg | derived | From `food_log` rollup (see nutrition playbook) |
| `calories_consumed` | kcal | derived | From `food_log` rollup |
| `workout_count` | count | derived | From biometric_workouts |
| `workout_minutes` | min | derived | Sum of workout durations |

Fitbit-app-only (likely NOT in HC; verify per §2):

| Metric | Unit | Notes |
|---|---|---|
| `daily_readiness_score` | count | If exposed via HC |
| `stress_score` | count | If exposed via HC |
| `cardio_fitness_score` | count | If exposed via HC |

---

## 4. Phase B1 — On-device pipeline (watch → Fitbit/Google Fit → Health Connect)

This phase mostly happens automatically. Verification only.

### B1.1 Watch setup with Fitbit re-enabled

1. On the watch: Settings → System → confirm Wear OS version is current
2. On Pixel Fold: Fitbit app → sign in with `colinist@gmail.com` (create the account first if needed; use Vaultwarden-generated password + TOTP)
3. Fitbit app → device pairing → pair the Pixel Watch
4. Confirm watch shows "Connected" in both Fitbit app and Pixel Watch app

### B1.2 Google Fit (already in place under colin@thecol.in)

1. On Pixel Fold: confirm Google Fit is installed and signed into `colin@thecol.in`
2. Permissions → Health Connect → grant Google Fit write access to all categories
3. Both Fitbit (under colinist) and Google Fit (under colin) now write to the same Health Connect store on the device

### B1.3 Omron Evolv pairing

1. On Pixel Fold: install Omron Connect, sign in (create Omron account)
2. Pair Omron Evolv via Bluetooth following app prompts
3. Omron Connect → Settings → connect to Google Fit → grant write access
4. BP readings now flow: Evolv → Omron Connect → Google Fit → Health Connect

### B1.4 Verify Health Connect has data

After ~24 hours of normal wear:

1. On Pixel Fold: open Health Connect (Settings → Apps → Health Connect, or standalone app)
2. Spot-check each category:
   - Activity → Steps, Distance, Active calories
   - Vitals → Heart rate (should now show continuous samples, not just workout)
   - Vitals → Resting heart rate, HRV
   - Sleep → sessions with stage breakdown
   - Vitals → Blood pressure (after first Omron reading)
3. Confirm data source attribution for each — Fitbit for HR/sleep, Google Fit for steps/workouts, Omron Connect for BP

If anything missing: see §2 verification gate; usually a permissions issue after Android updates.

### B1.5 What to expect (post-workaround)

Normal day's data after B1 is complete:

- Steps, distance, active minutes: continuous via Google Fit
- HR: continuous via Fitbit (~5-15 minute cadence)
- Sleep: full session with stages and score via Fitbit
- Workouts: explicit-start sessions with GPS + HR
- BP: per reading via Omron (target: AM + PM daily, per doctor)

---

## 5. Phase B2 — Health Connect → Home Assistant bridge

The bridge is `AyraHikari/HealthConnect_to_HomeAssistant`, an open-source Android app. Battery-efficient (uses WorkManager with foreground service for reliability), maintained on F-Droid and GitHub.

### B2.1 Install bridge app

1. On Pixel Fold: install F-Droid client if not already
2. F-Droid: search "Health Connect to Home Assistant" → install
3. Open the app

### B2.2 Grant Health Connect permissions

In the bridge app:

1. Tap "Allow All" on the permission prompt
2. Confirm read access to: Steps, Distance, Active Calories, Heart Rate, Resting Heart Rate, HRV, Exercise sessions, Sleep (including stages), Weight, Hydration, Body Temperature, Blood Oxygen, **Blood Pressure**
3. Allow background sync if prompted

### B2.3 Configure Home Assistant target

The bridge app needs HA's URL and a long-lived access token.

In Home Assistant on Gideon_AI:

1. Profile → Security → Long-lived access tokens
2. Click "Create Token"
3. Name: "Health Connect Bridge"
4. Save the token in Vaultwarden

In the bridge app on Pixel Fold:

1. Enter HA URL: use Tailscale name (e.g. `http://homeassistant:8123` if Magic DNS is set up, or the Tailnet IP)
2. Paste the access token
3. Set sensor entity prefix to `health_connect_` (default is fine)
4. Set sync interval to 15 minutes
5. Toggle on "Background sync"
6. Tap "Login" → confirm green checkmark

### B2.4 Verify HA receives data

Wait 15 minutes, then in Home Assistant:

1. Developer Tools → States
2. Filter by `health_connect`
3. Should see entities including:
   - `sensor.health_connect_steps`
   - `sensor.health_connect_distance`
   - `sensor.health_connect_active_calories`
   - `sensor.health_connect_total_calories`
   - `sensor.health_connect_active_minutes`
   - `sensor.health_connect_resting_heart_rate`
   - `sensor.health_connect_hrv`
   - `sensor.health_connect_heart_rate` (continuous now)
   - `sensor.health_connect_sleep_session` (with stages attribute)
   - `sensor.health_connect_weight` (if logged)
   - `sensor.health_connect_blood_pressure_systolic`
   - `sensor.health_connect_blood_pressure_diastolic`

If entities missing: bridge app's "Last sync history" shows errors. Common fixes: regenerate HA token, verify Tailscale connectivity, check Health Connect permissions still granted after Android updates.

### B2.5 Battery cost

Real-world: 1-2% per day with 15-minute sync interval. Fitbit app adds another ~3-5% per day for continuous HR. Total: ~5-7% per day for the full pipeline.

---

## 6. Phase B3 — Home Assistant → Postgres

Workflows: daily metrics poller, workout/sleep event subscriber, BP reading subscriber, and (per §B9) medication reminder/log.

### B3.1 HA REST API token

Create a separate long-lived access token in HA for n8n (don't reuse the bridge app's token):

1. HA Profile → Security → Create Token → "n8n Biometrics Pipeline"
2. Save in Vaultwarden
3. Add to n8n credentials store

### B3.2 Daily metrics workflow

```
[Cron Trigger: every 15 minutes]
        ↓
[HTTP Request: HA REST API]
   GET http://homeassistant:8123/api/states
   Authorization: Bearer {token}
        ↓
[Filter]
   Only entities starting with sensor.health_connect_
   AND not workout/sleep/BP session entities (handled separately)
        ↓
[Map HA entity → metric catalog]
   sensor.health_connect_steps              → metric='steps', unit='count'
   sensor.health_connect_distance           → metric='distance', unit='meters'
   sensor.health_connect_active_minutes     → metric='active_minutes', unit='min'
   sensor.health_connect_total_calories     → metric='calories_total', unit='kcal'
   sensor.health_connect_active_calories    → metric='calories_active', unit='kcal'
   sensor.health_connect_weight             → metric='weight', unit='kg'
   sensor.health_connect_resting_heart_rate → metric='resting_hr', unit='bpm'
   sensor.health_connect_hrv                → metric='hrv_rmssd', unit='ms'
   ...
        ↓
[Postgres UPSERT]
   INSERT INTO biometric_daily (date, metric, value, unit, source)
   VALUES (CURRENT_DATE, $metric, $value, $unit, 'health_connect')
   ON CONFLICT (date, metric, source)
   DO UPDATE SET value = EXCLUDED.value, updated_at = NOW();
```

### B3.3 Continuous HR timeseries workflow

With Fitbit active, the HR entity in HA updates with each Fitbit sample. Capture them:

```
[State Change Trigger via HA WebSocket]
   Listen for sensor.health_connect_heart_rate state updates
        ↓
[Filter]
   Skip if new state equals previous (debounce)
        ↓
[Postgres INSERT]
   INSERT INTO biometric_timeseries (ts, metric, value, source)
   VALUES (NOW(), 'hr', $value, 'health_connect')
   ON CONFLICT (ts, metric, source) DO NOTHING;
```

Daily roll-up cron (runs at 02:00 Pacific):

```sql
INSERT INTO biometric_daily (date, metric, value, unit, source)
SELECT
  (CURRENT_DATE - 1) AS date,
  'avg_hr_resting_hours' AS metric,
  AVG(value) AS value,
  'bpm' AS unit,
  'derived' AS source
FROM biometric_timeseries
WHERE metric = 'hr'
  AND ts::date = CURRENT_DATE - 1
  AND EXTRACT(hour FROM ts AT TIME ZONE 'America/Los_Angeles') BETWEEN 23 AND 5
GROUP BY 1
ON CONFLICT (date, metric, source) DO UPDATE SET value = EXCLUDED.value;
```

### B3.4 Workout session workflow

Workouts come in as state changes on `sensor.health_connect_exercise` with attributes containing session details:

```
[State Change Trigger via HA WebSocket]
   Listen for sensor.health_connect_exercise* state updates
        ↓
[Read attributes]
   {
     start_time, end_time, exercise_type, duration_min,
     distance_meters, calories, avg_heart_rate, max_heart_rate
   }
        ↓
[Determine session_id]
   Hash(exercise_type + start_time) as source_session_id
        ↓
[Postgres INSERT]
   INSERT INTO biometric_workouts (...)
   ON CONFLICT (source, source_session_id) DO NOTHING;
```

### B3.5 Sleep session workflow

Sleep is one row per session, typically once per day after wake-up. With Fitbit active, stages and score populate:

```
[Cron Trigger: every hour, 6am-noon Pacific]
        ↓
[HA: GET sensor.health_connect_sleep_session attributes]
   { start_time, end_time, stages: {deep, light, rem, awake},
     score, efficiency, awakenings }
        ↓
[Postgres INSERT]
   INSERT INTO biometric_sleep (...)
   ON CONFLICT (source, source_session_id) DO NOTHING;
```

### B3.6 BP reading workflow (new — §B9 also references)

```
[State Change Trigger via HA WebSocket]
   Listen for sensor.health_connect_blood_pressure_* state updates
        ↓
[Coalesce systolic + diastolic + pulse from same reading]
   Use timestamp + ~5s window to associate the three sensor updates
        ↓
[Postgres INSERT]
   INSERT INTO bp_readings (
     reading_at, systolic, diastolic, pulse, source, source_session_id
   ) VALUES (...)
   ON CONFLICT (source, source_session_id) DO NOTHING
   RETURNING id, systolic, diastolic, flagged_high;
        ↓
[If flagged_high] → §B9 alerting branch fires
```

### B3.7 Backfill historical data

With Fitbit reactivated, run a one-time historical pull on the day you set everything up:

**Option A — Google Takeout** (recommended): Takeout includes Fitbit history (under colinist) + Google Fit history (under colin). One-shot, manual download, n8n ingests JSON → Postgres. Covers months/years of pre-existing data.

**Option B — Fitbit Web API**: OAuth flow with the Fitbit dev portal under `colinist@gmail.com`. Rate-limited (150 req/hr) but allows scripted backfill. Useful if Takeout misses fields.

**Option C — Skip**: forward-looking accumulation is enough for most queries within a few weeks.

Recommendation: do Takeout (Option A) on activation day to get the historical curve. Run quarterly as belt-and-suspenders (Google Fit cloud REST is deprecating end of 2026; Takeout remains).

---

## 7. Phase B4 — Augmentations (largely obviated by Fitbit reactivation)

The Fitbit workaround (§2) recovers most of what Phase B4 was designed to compensate for. Phase B4 becomes optional and largely unnecessary.

### B4.1 Still potentially useful

- **Sleep as Android** — only if you discover Fitbit sleep tracking is unreliable for you personally (some users find the Pixel Watch's Fitbit sleep detection misses naps or short sessions). Decide after 2-3 weeks of Fitbit sleep data.

### B4.2 No longer needed

- **Heart Analyzer for Wear OS** — Fitbit continuous HR makes this redundant. Skip.
- **Bouncer (Wear OS)** — Fitbit keeps HR sensor active. Skip.

### B4.3 If Fitbit verification (§2) reveals partial closure

If sample-level HR is missing but daily aggregates flow: Heart Analyzer can backfill the timeseries. Otherwise skip.

---

## 8. Phase B5 — Cross-domain queries (the magic)

This is why we put biometric data in the same Postgres database as everything else. These queries are not possible in any commercial fitness app. New BP/medication-related queries added.

### B5.1 Biometrics × Finance

```sql
-- Activity level vs Uber Eats spend (weekly granularity)
SELECT
  date_trunc('week', d.date) AS week,
  AVG(d.value) FILTER (WHERE d.metric = 'steps') AS avg_daily_steps,
  COALESCE(SUM(t.amount) FILTER (
    WHERE t.merchant_clean = 'Uber Eats'
  ), 0) AS uber_eats_spend
FROM biometric_daily d
LEFT JOIN transactions t ON t.transaction_date = d.date
WHERE d.metric = 'steps'
  AND d.date > NOW() - INTERVAL '6 months'
GROUP BY week ORDER BY week;

-- Workouts on days following alcohol purchases
SELECT
  w.start_at::date AS workout_date,
  w.workout_type,
  w.duration_min,
  w.avg_hr,
  EXISTS(SELECT 1 FROM transactions t
         WHERE t.transaction_date = w.start_at::date - 1
           AND t.merchant_category IN ('alcohol', 'bar')) AS alcohol_night_before
FROM biometric_workouts w
WHERE w.start_at > NOW() - INTERVAL '3 months'
ORDER BY w.start_at DESC;
```

### B5.2 Biometrics × Travel

```sql
-- Activity level during international trips vs baseline
SELECT
  CASE WHEN r.id IS NOT NULL THEN 'travel_day' ELSE 'home_day' END AS day_type,
  AVG(d.value) AS avg_steps,
  COUNT(DISTINCT d.date) AS n_days
FROM biometric_daily d
LEFT JOIN receipts r ON r.transaction_date::date = d.date
                     AND r.metadata->>'type' = 'flight'
WHERE d.metric = 'steps'
  AND d.date > NOW() - INTERVAL '1 year'
GROUP BY day_type;

-- Sleep duration the night before a flight (with Fitbit, this now works)
SELECT
  r.transaction_date AS flight_date,
  r.metadata->>'origin' || ' → ' || r.metadata->>'destination' AS route,
  s.duration_min AS prior_night_sleep_min,
  s.efficiency_pct,
  s.score
FROM receipts r
LEFT JOIN v_biometric_sleep_by_date s ON s.sleep_date = r.transaction_date::date
WHERE r.metadata->>'type' = 'flight'
  AND r.transaction_date > NOW() - INTERVAL '2 years'
ORDER BY r.transaction_date DESC;
```

### B5.3 BP × Sleep × Sodium × Medication (the hypertension stack)

```sql
-- BP trend with prior-night sleep, prior-day sodium, and same-day med adherence
SELECT
  b.date,
  b.avg_systolic FILTER (WHERE b.period = 'AM') AS am_sys,
  b.avg_diastolic FILTER (WHERE b.period = 'AM') AS am_dia,
  b.avg_systolic FILTER (WHERE b.period = 'PM') AS pm_sys,
  b.avg_diastolic FILTER (WHERE b.period = 'PM') AS pm_dia,
  s.duration_min AS prior_sleep_min,
  s.score AS prior_sleep_score,
  prior_sodium.total_mg AS prior_day_sodium_mg,
  med.adherence_pct AS today_med_adherence
FROM v_bp_daily b
LEFT JOIN v_biometric_sleep_by_date s ON s.sleep_date = b.date
LEFT JOIN LATERAL (
  SELECT SUM(sodium_mg) AS total_mg
  FROM food_log
  WHERE consumed_at::date = b.date - 1
) prior_sodium ON true
LEFT JOIN LATERAL (
  SELECT
    100.0 * COUNT(*) FILTER (WHERE status = 'taken')::numeric
    / NULLIF(COUNT(*), 0) AS adherence_pct
  FROM medication_log
  WHERE scheduled_at::date = b.date
) med ON true
WHERE b.date > NOW() - INTERVAL '90 days'
ORDER BY b.date DESC;
```

### B5.4 Biometrics × Messaging

```sql
-- Steps vs incoming message volume
SELECT
  d.date,
  d.value AS steps,
  COUNT(m.id) AS incoming_messages
FROM biometric_daily d
LEFT JOIN messages m ON m.sent_at::date = d.date
                     AND m.direction = 'incoming'
WHERE d.metric = 'steps'
  AND d.date > NOW() - INTERVAL '3 months'
GROUP BY d.date, d.value
ORDER BY d.date DESC;
```

### B5.5 Biometrics × Plex (evening behavior)

```sql
-- Steps vs evening Plex viewing
SELECT
  d.date,
  d.value AS steps,
  COALESCE(p.evening_minutes, 0) AS evening_plex_min
FROM biometric_daily d
LEFT JOIN (
  SELECT
    started_at::date AS date,
    SUM(duration_min) AS evening_minutes
  FROM plex_sessions
  WHERE EXTRACT(hour FROM started_at) BETWEEN 19 AND 23
  GROUP BY started_at::date
) p ON p.date = d.date
WHERE d.metric = 'steps' AND d.date > NOW() - INTERVAL '3 months';
```

### B5.6 Trip biometric report

```sql
-- "Berlin trip biometric summary"
WITH trip_dates AS (
  SELECT generate_series('2024-11-04'::date, '2024-11-18'::date, '1 day') AS date
)
SELECT
  td.date,
  d_steps.value AS steps,
  d_active.value AS active_min,
  s.duration_min AS sleep_min,
  s.score AS sleep_score,
  COUNT(w.id) AS workout_count
FROM trip_dates td
LEFT JOIN biometric_daily d_steps ON d_steps.date = td.date AND d_steps.metric = 'steps'
LEFT JOIN biometric_daily d_active ON d_active.date = td.date AND d_active.metric = 'active_minutes'
LEFT JOIN v_biometric_sleep_by_date s ON s.sleep_date = td.date
LEFT JOIN biometric_workouts w ON w.start_at::date = td.date
GROUP BY td.date, d_steps.value, d_active.value, s.duration_min, s.score
ORDER BY td.date;
```

---

## 9. Phase B6 — MCP wrapper

### B6.1 Architecture

Separate MCP wrapper at `mcp-biometrics.thecol.in`. Same rationale as messaging: privacy posture is meaningfully stricter, dedicated access control, explicit scope claim required. BP readings and medication adherence are S3; standard biometrics are S2.

### B6.2 Cloudflare Worker setup (per source of truth §7.3)

Same shape as `mcp-messages` from the messaging playbook. **Tailnet devices auto-grant `biometrics:read`; work laptop default-denies. BP and medication reads require additional `medical:read` scope subject to §7.10 per-call grant.**

```typescript
// mcp-biometrics worker
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('biometrics:read')) {
      return new Response('biometrics:read scope required', { status: 403 });
    }
    // Check global lockdown flag (per source of truth §7.5)
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') {
      return new Response('lockdown active', { status: 503 });
    }
    const body = await request.json();
    const isMedicalQuery = ['bp_query', 'medication_query', 'hypertension_correlation']
      .includes(body.tool);
    if (isMedicalQuery) {
      // S3 — require medical:read scope + §7.10 per-call grant
      if (!claims.scopes?.includes('medical:read')) {
        return new Response('medical:read scope required', { status: 403 });
      }
      const grantOk = await checkPerCallGrant(env, claims.email, body.tool);
      if (!grantOk) return new Response('per-call grant required (§7.10)', { status: 403 });
    }
    const response = await handleMCP(request, env);
    const newHeaders = new Headers(response.headers);
    // S3 medical queries get x-data-class: S3; standard biometrics stay S2
    newHeaders.set('x-data-class', isMedicalQuery ? 'S3' : 'S2');
    return new Response(response.body, { status: response.status, headers: newHeaders });
  }
};
```

The `x-data-class` header pins downstream LLM calls to local Qwen3-14B per §7.2. **Biometric data never escalates to Anthropic API.**

### B6.3 MCP tools

```typescript
tools: [
  {
    name: "query_biometrics",
    description: "Query daily biometric metrics with filters and aggregation. (S2)",
    inputSchema: {
      metric: { type: "string",
        description: "e.g. 'steps', 'active_minutes', 'weight', 'resting_hr', 'hrv_rmssd', 'sleep_score'" },
      from_date: { type: "string", optional: true },
      to_date: { type: "string", optional: true },
      aggregation: { type: "string",
        enum: ["raw", "daily", "weekly_avg", "monthly_avg", "trend"],
        default: "raw" },
    },
  },
  {
    name: "workout_history",
    description: "List or aggregate workout sessions. (S2)",
    inputSchema: { /* unchanged from prior spec */ },
  },
  {
    name: "sleep_summary",
    description: "Sleep stats including stages and score (Fitbit-derived). (S2)",
    inputSchema: { /* unchanged from prior spec */ },
  },
  {
    name: "biometric_correlation",
    description: "Cross-domain correlation between a biometric and another data source. (S2)",
    inputSchema: { /* unchanged from prior spec */ },
  },
  {
    name: "trip_biometric_report",
    description: "Biometric summary during a tagged trip period. (S2)",
    inputSchema: { trip_id: { type: "string", required: true } },
  },
  {
    name: "activity_streak",
    description: "Track streaks of meeting an activity goal. (S2)",
    inputSchema: { /* unchanged from prior spec */ },
  },
  // ---- S3 medical tools ----
  {
    name: "bp_query",
    description: "Blood pressure readings, AM/PM/daily aggregations, flagged-high counts. (S3 — per-call grant)",
    inputSchema: {
      from_date: { type: "string", optional: true },
      to_date: { type: "string", optional: true },
      period: { type: "string", enum: ["AM", "PM", "all"], default: "all" },
      aggregation: { type: "string", enum: ["raw", "daily_avg", "weekly_avg"], default: "daily_avg" },
      flagged_only: { type: "boolean", default: false },
    },
  },
  {
    name: "medication_query",
    description: "Medication adherence rates, missed doses, late doses. (S3 — per-call grant)",
    inputSchema: {
      medication: { type: "string", optional: true },
      from_date: { type: "string", optional: true },
      to_date: { type: "string", optional: true },
      group_by: { type: "string", enum: ["none", "week", "month"], default: "week" },
    },
  },
  {
    name: "hypertension_correlation",
    description: "BP × sleep × sodium × med adherence joins (the hypertension stack query). (S3 — per-call grant)",
    inputSchema: {
      lookback_days: { type: "number", default: 30 },
      include: { type: "array", items: { type: "string",
        enum: ["sleep", "sodium", "medication", "activity", "alcohol_purchases"] },
        default: ["sleep", "sodium", "medication"] },
    },
  },
]
```

### B6.4 Example AI queries

From `ai.thecol.in` after deploy:

**S2 (standard biometrics, no per-call grant):**
- "How active have I been this week vs last week?"
- "HRV trend over the past month"
- "Sleep score average — last 30 days vs prior 30 days"
- "Did my activity drop during the Berlin trip?"

**S3 (medical, phone-tap each query):**
- "BP averages — last 7 days morning vs evening"
- "Days I missed an evening lisinopril dose in the last month"
- "Show BP vs prior-night sleep duration for the past 30 days"
- "How does morning BP correlate with prior-day sodium?"
- "Adherence rate — last 30 days"

---

## 10. Phase B7 — Dashboards (baseline)

### B7.1 Metabase dashboards

Reuse Metabase from receipt playbook. Create a "Biometrics" collection:

- **Daily snapshot** — today's steps, active minutes, weight, resting HR, HRV, sleep score
- **Activity heatmap** — GitHub-style calendar showing daily steps vs target
- **Workout log** — sessions per week, total duration, avg HR by type
- **Workout type breakdown** — pie chart, last 90 days
- **Steps trend** — rolling 30-day average, line chart
- **Weight trend** — line chart with target overlay
- **Sleep dashboard** — duration, efficiency, stages stacked bar, score trend
- **HRV trend** — rolling 7-day average with annotations on travel/illness days

Hypertension-specific dashboards live in §B10.

### B7.2 Cross-domain panel

A single Metabase dashboard combining biometric and non-biometric data:

- **Activity vs travel days** — bar chart, average steps on travel vs home
- **Workouts vs spend** — does spending change on workout days?
- **Activity vs message volume** — scatter plot

### B7.3 Phone-friendly dashboard

Open WebUI handles charts inline. Ask: "Generate a step count chart for the last 30 days" → AI returns SVG that renders in chat. Works well on Pixel Fold inner screen.

For permanent quick-access: a tiny custom dashboard at `biometrics.thecol.in` (CF Access gated, single-user) that hits Postgres directly. Optional, ~2 hours of build.

---

## 11. Phase B8 — Privacy hardening

### B8.1 Network access

- `mcp-biometrics.thecol.in` — Cloudflare Access, single-user policy, MFA required, 12h session expiry.
- `biometrics:read` (S2) auto-granted to Tailnet devices, default-denied to work laptop.
- `medical:read` (S3) requires §7.10 per-call grant on every invocation, regardless of device.
- Postgres data: localhost binding only, no LAN exposure.
- HA REST API token for n8n: stored in n8n credentials (encrypted at rest by n8n).
- HA REST API token for bridge app: stored in Vaultwarden, only on the Pixel Fold.

### B8.2 Encryption

- Disk: Gideon_AI's NVMe is LUKS-encrypted (verified during Phase 1 setup per source of truth).
- Postgres data inherits disk encryption.
- Backups: Restic encrypts client-side; B2 only sees ciphertext.

### B8.3 Backup scope

Already in scope from receipt playbook (`pg_dump receipts` includes the `biometric_*`, `bp_readings`, and `medication_log` tables automatically). No additional Restic config needed.

### B8.4 What NEVER syncs externally

Hard exclusions in n8n workflows:

- Google Sheets sync: WHERE clause excludes all `biometric_*`, `bp_readings`, `medication_log` tables
- Any XLSX export endpoint: explicit allowlist, none of these on it
- AnythingLLM RAG: receipts knowledge base does not include any of these tables

### B8.5 Right-to-delete

```sql
-- Purge all biometric data
DELETE FROM biometric_timeseries;
DELETE FROM biometric_workouts;
DELETE FROM biometric_sleep;
DELETE FROM biometric_daily;
DELETE FROM bp_readings;
DELETE FROM medication_log;

-- Force backup re-snapshot
restic forget --keep-last 1 --prune
restic backup /var/lib/postgresql/data
```

### B8.6 Retention policy with TTL (per source of truth §7.4)

| Table | TTL | Notes |
|---|---|---|
| `biometric_timeseries` (HR sample-level) | **2 years** | Higher volume now with continuous Fitbit HR |
| `biometric_daily` | Indefinite | |
| `biometric_workouts` | Indefinite | |
| `biometric_sleep` | Indefinite | |
| `bp_readings` | **Indefinite** | Clinical record — keep all |
| `medication_log` | **Indefinite** | Adherence history — keep all |

```sql
-- Purge timeseries >2y unless keep=true (nightly n8n cron)
DELETE FROM biometric_timeseries
WHERE ts < NOW() - INTERVAL '2 years'
  AND keep = FALSE
RETURNING ts;
```

### B8.7 LiteLLM domain-aware routing (per source of truth §7.2)

Locked rule: any LLM call whose retrieved context includes rows from `biometric_*`, `bp_readings`, or `medication_log` tables stays on local Qwen3-14B. Never escalates to Anthropic API.

The `mcp-biometrics` worker tags every response with `x-data-class: S2` (or `S3` for medical queries per B6.2). LiteLLM's pre-call hook pins any conversation that has touched S2/S3 data to the local provider for the rest of its life. See messaging playbook M7.4.1 for the routing hook code.

The honest tradeoff: complex queries on biometrics will be lower quality. That's the privacy floor. No carve-outs.

### B8.8 Health Connect itself

Health Connect on Android is local-only by default. Apps with permission can read/write but data doesn't sync to Google's cloud unless an app explicitly opts in. **Google Fit DOES sync** (under `colin@thecol.in`). **Fitbit DOES sync** (under `colinist@gmail.com`). Both cloud surfaces hold copies you cannot fully disable while keeping the apps functional. Mitigation: Postgres is canonical; cloud copies are upstream you can rotate by deleting the Fitbit/Fit accounts if needed.

### B8.9 colinist@gmail.com account hygiene

- Single-purpose account (Fitbit only — no email use, no SSO connections to anything else)
- Strong password generated by Vaultwarden, stored in Vaultwarden
- TOTP enabled (Authy)
- Recovery email = `colin@thecol.in`
- Account audit on the quarterly §7.11 check-in: confirm no new connected apps, no unfamiliar activity in Google Account → Security

---

## 12. Phase B9 — Hypertension automation

*New section May 2026 following BP diagnosis. Builds the actionable layer on top of the data plumbing in B3.*

### B9.1 BP threshold alerting

Doctor sets the threshold; this section assumes 140/90 as the default flag (`flagged_high` column auto-computes). Configure your real numbers in Vaultwarden notes and update the column generation if different.

**Flow:**

```
Omron reading → Omron Connect → Fit → HC → bridge → HA
                                            ↓
                                  sensor.health_connect_blood_pressure_*
                                            ↓
                                  n8n workflow B3.6 inserts to bp_readings
                                            ↓
                                  if flagged_high:
                                      → ntfy gideon-alerts topic
                                        title: "BP flagged: 152/94"
                                        priority: high (sound + push)
                                        action: open Metabase dashboard
                                      → Obsidian incident log entry
                                        path: incidents/bp/{date}.md
```

**ntfy payload example:**

```json
{
  "topic": "gideon-alerts",
  "title": "BP flagged: 152/94",
  "message": "Reading at 7:42 AM. Pulse 78. Open BP dashboard to view trend.",
  "priority": "high",
  "tags": ["heart", "warning"],
  "click": "https://metabase.thecol.in/dashboard/hypertension",
  "actions": [
    {"action": "view", "label": "Dashboard", "url": "https://metabase.thecol.in/dashboard/hypertension"},
    {"action": "view", "label": "Log note", "url": "https://notes.thecol.in/incidents/bp/today.md"}
  ]
}
```

**Notification routing:** Uses `gideon-alerts` (sound + push) per source-of-truth notification topology. Not `gideon-incidents` (which is silent live commentary). BP flags meet the bar for active phone interruption.

**Two-tier threshold (optional refinement, decide with doctor):**

- Tier 1 (flag): default 140/90 — sends ntfy
- Tier 2 (urgent): e.g. 180/110 — sends ntfy + Discord webhook + emails colin@thecol.in

```sql
-- Add tier column if doctor wants two thresholds
ALTER TABLE bp_readings
  ADD COLUMN flagged_urgent BOOLEAN GENERATED ALWAYS AS (
    systolic >= 180 OR diastolic >= 110
  ) STORED;
```

### B9.2 Medication tracking

Stack-native approach: HA `input_boolean` + Companion app push notification + n8n logging. Cleaner than installing Medisafe and trying to bridge it.

**HA entities:**

```yaml
# configuration.yaml
input_boolean:
  bp_med_morning_taken:
    name: "Morning BP med taken"
    icon: mdi:pill
  bp_med_evening_taken:
    name: "Evening BP med taken"
    icon: mdi:pill

input_datetime:
  bp_med_morning_time:
    name: "Morning dose schedule"
    has_time: true
    has_date: false
    initial: "08:00:00"
  bp_med_evening_time:
    name: "Evening dose schedule"
    has_time: true
    has_date: false
    initial: "20:00:00"
```

**HA automation — dose reminder:**

```yaml
automation:
  - alias: "BP Med — Morning Reminder"
    trigger:
      - platform: time
        at: input_datetime.bp_med_morning_time
    action:
      - service: notify.mobile_app_pixel_fold
        data:
          title: "Morning BP med"
          message: "Tap when taken"
          data:
            actions:
              - action: "BP_MED_MORNING_TAKEN"
                title: "Taken"
              - action: "BP_MED_MORNING_SKIP"
                title: "Skip (with reason)"
            tag: bp_med_morning
            channel: medication

  - alias: "BP Med — Morning Action Handler"
    trigger:
      - platform: event
        event_type: mobile_app_notification_action
        event_data:
          action: BP_MED_MORNING_TAKEN
    action:
      - service: input_boolean.turn_on
        target: { entity_id: input_boolean.bp_med_morning_taken }
      - service: rest_command.log_med_taken
        data:
          medication: lisinopril_10mg
          dose: morning
```

**n8n medication logger (called by HA rest_command):**

```
[Webhook trigger from HA] → 
  payload: { medication, dose, status: 'taken'|'skipped'|'missed', notes? }
        ↓
[Postgres INSERT]
  INSERT INTO medication_log (medication, scheduled_at, taken_at, status, notes, source)
  VALUES (
    $medication,
    -- compute scheduled_at from medication + dose:
    -- e.g. morning = today's 08:00 local, evening = today's 20:00 local
    $scheduled_at,
    CASE WHEN $status = 'taken' THEN NOW() ELSE NULL END,
    $status,
    $notes,
    'ha_companion'
  );
```

**n8n missed-dose detector (runs hourly):**

```sql
-- Find scheduled doses with no log entry, >2 hours past scheduled time
INSERT INTO medication_log (medication, scheduled_at, status, source)
SELECT
  med,
  scheduled,
  'missed',
  'auto_detected'
FROM (
  SELECT 'lisinopril_10mg' AS med,
    (CURRENT_DATE + (SELECT TIME FROM HA WHERE entity = 'input_datetime.bp_med_morning_time'))::timestamp
    AT TIME ZONE 'America/Los_Angeles' AS scheduled
  UNION ALL
  SELECT 'lisinopril_10mg',
    (CURRENT_DATE + (SELECT TIME FROM HA WHERE entity = 'input_datetime.bp_med_evening_time'))::timestamp
    AT TIME ZONE 'America/Los_Angeles'
) expected
WHERE scheduled < NOW() - INTERVAL '2 hours'
  AND NOT EXISTS (
    SELECT 1 FROM medication_log m
    WHERE m.medication = expected.med
      AND m.scheduled_at = expected.scheduled
  );
```

Triggers a `gideon-alerts` ntfy ("BP med missed: morning dose"). Quiet during overnight hours.

### B9.3 Reset booleans nightly

```yaml
automation:
  - alias: "BP Meds — Nightly Reset"
    trigger:
      - platform: time
        at: "23:55:00"
    action:
      - service: input_boolean.turn_off
        target:
          entity_id:
            - input_boolean.bp_med_morning_taken
            - input_boolean.bp_med_evening_taken
```

The Postgres log retains history; HA booleans are just today's UI state.

### B9.4 What this is NOT

- Not a clinical-decision system. Threshold alerts notify you; they do not call 911, do not message the doctor, do not adjust dosing.
- Not a substitute for the doctor's BP cuff in their office. Home readings supplement but don't replace clinic measurements.
- Not validated against the Omron Evolv's specific accuracy in your home environment. Have the doctor compare Omron readings against their clinic cuff once.

---

## 13. Phase B10 — Hypertension dashboard

Dedicated Metabase dashboard at `metabase.thecol.in/dashboard/hypertension`. Single page, mobile-friendly layout (the Pixel Fold inner screen is the primary viewing device when checking trends).

### B10.1 Cards (top to bottom)

1. **7-day BP summary** — table with AM/PM averages, flagged-high count, vs prior 7 days. One row of numbers; tells you "is this week better than last."
2. **30-day BP trend** — line chart, two lines (systolic, diastolic), separate AM/PM. Reference line at threshold.
3. **Sleep × BP scatter** — x-axis: prior night sleep duration (or score). y-axis: morning systolic. 30-day window. Shows whether your sleep matters for your BP.
4. **Sodium × BP scatter** — x-axis: prior-day sodium total (from `food_log`). y-axis: morning systolic. 30-day window. The query most likely to confirm what your doctor is telling you about salt.
5. **Medication adherence** — bar chart, last 30 days. Each day: ✓ ✓ (both doses) / ✓ - (one taken) / - - (both missed). Adherence rate % overlay.
6. **BP × adherence overlay** — line chart with adherence shaded background. Visual: did BP rise the week you skipped doses?
7. **Flagged readings log** — table of all flagged-high readings in the last 90 days, with sleep/sodium/adherence context inline.
8. **Symptom journal entries** — text feed from Obsidian `gideon/health/symptom-journal.md` (manual notes you write when something feels off).

### B10.2 Build approach

Each card is a Metabase question. Postgres views from §3 (`v_bp_daily`, `v_biometric_sleep_by_date`) and from nutrition playbook (`v_food_daily`) do the heavy lifting; Metabase cards are mostly SELECTs against those views.

### B10.3 Sharing

Dashboard is single-user (you only). Do **not** share publicly. Do **not** generate an unlisted-link "send to doctor" version — instead, export specific charts as PNG/PDF when you actually want to share with the doctor.

A read-only export to PDF on a quarterly cadence is fine for taking to appointments. n8n can automate that → Paperless ingest → searchable record.

### B10.4 Mobile entry path

On the Pixel Fold, a HA Companion shortcut tile labeled "Log BP" (already happens automatically via Omron, but a manual fallback for the days the Bluetooth pair fails):

```yaml
# HA scripts.yaml
script:
  log_bp_manual:
    alias: "Manual BP entry"
    sequence:
      - service: input_text.set_value
        target: { entity_id: input_text.bp_manual_systolic }
      # ... gather values via UI prompts
      - service: rest_command.insert_bp_manual
        data:
          systolic: "{{ states('input_text.bp_manual_systolic') | int }}"
          diastolic: "{{ states('input_text.bp_manual_diastolic') | int }}"
          notes: "manual entry"
```

Rarely used in practice; Omron's BT pairing is reliable. Built once for the day it fails.

---

## 14. What works, what's fragile

### Works reliably

- **Steps, distance, active minutes via Google Fit + Health Connect.** Stable.
- **Workout sessions** with GPS, duration, distance, HR-during-workout, calories, pace.
- **Continuous HR, RHR, HRV, sleep stages, sleep score** (post-Fitbit workaround). Verify per §2 before trusting.
- **HealthConnect_to_HomeAssistant bridge.** Battery-friendly, well-maintained.
- **BP readings via Omron Evolv → HC.** Reliable when Bluetooth pairs; rare failures handled by manual entry path (§B10.4).
- **Postgres + n8n pipeline.** Battle-tested in your stack.
- **Cross-domain queries.** Once data accumulates 4-8 weeks, correlations become meaningful.
- **BP threshold ntfy alerts.** Simple, reliable, no LLM in the path.
- **Medication tracking via HA boolean + n8n.** Cleaner than any third-party med-tracker app.

### Fragile

- **Fitbit-app-only proprietary scores** (Daily Readiness, Stress, Cardio Fitness) — likely never reach HC, monitor for changes
- **HR samples can drop out** when watch loses skin contact. Affects timeseries density, not data integrity.
- **Bridge app permissions can revoke after Android updates.** Major Android versions sometimes reset HC grants. Quarterly verification (§7.11) catches this.
- **Google Fit cloud REST API deprecation end of 2026.** Affects only the cloud REST path — Health Connect path is unaffected. Affects Takeout backfill cadence post-deprecation.
- **Daylight savings + international timezone bugs.** Sleep aggregation `(end_at AT TIME ZONE 'America/Los_Angeles')` is correct for home but international travel may misattribute sleep dates by ±1 day. Acceptable noise.
- **colinist@gmail.com account.** A second Google account adds attack surface. Mitigated by hygiene rules in §B8.9 but not eliminated.
- **Omron BT pair drops occasionally.** Manual entry path covers it.
- **Medication false-misses if HA goes down at dose time.** Mitigation: HA is Tier 1 in self-heal (§6.5); restart is fast. Worst case: log entry retroactively from phone.

### Doesn't work / out of scope

- **Apple Health import.** No iOS device. Skip.
- **Recovery scoring without Fitbit's algorithm.** HRV alone is captured; "Daily Readiness" specifically remains Fitbit-app-only.
- **Investment-grade body composition tracking.** Smart scale decision deferred — manual weight only for now.
- **Real-time SpO2 alerting.** Watch captures spot SpO2 during sleep, but no continuous alerting.

### Estimated build time

| Phase | Effort | Notes |
|---|---|---|
| B1 — On-device verification (with Fitbit + Omron) | 45 min | Includes colinist account creation, Omron pairing |
| B2 — Bridge app setup | 30 min | |
| B3 — n8n workflows (daily + workouts + sleep + HR timeseries + BP) | 3-4 hours | |
| B4 — Augmentations (probably skipped) | 0-1 hour | Only if Fitbit verification reveals gaps |
| B5 — Cross-domain SQL | 1 hour | Query authoring |
| B6 — MCP wrapper | 3-4 hours | More tools than the prior spec, includes S3 medical gating |
| B7 — Baseline dashboards | 1-2 hours | Metabase questions |
| B8 — Privacy hardening | 30 min | Verification |
| **B9 — Hypertension automation** | **2-3 hours** | BP alerts + med tracking + missed-dose detector |
| **B10 — Hypertension dashboard** | **2 hours** | 8 Metabase cards |
| **Total** | **~14-19 hours active** | Spread over 2-3 weekends |

### Estimated ongoing cost

- All self-hosted: **$0/month**
- bge-m3 / Haiku not used in this pipeline
- Storage: trivial. ~15KB/day across all metrics (up from 10KB pre-Fitbit due to continuous HR).
- Battery: ~5-7% per day on Pixel Fold for the full pipeline (Fitbit + bridge)

---

## 15. Deployment order

Sequence the phases:

1. **Phase B1 first** — verify on-device pipeline (Fitbit + Google Fit + Omron) before doing anything else. Run §2 verification gate explicitly.
2. **Phase B2 second** — install bridge app, confirm HA sees data including new Fitbit-derived metrics and BP.
3. **Phase B3 third** — n8n workflows write to Postgres. Accumulate 1-2 weeks of data.
4. **Phase B9 in parallel with B3** — BP threshold alerts and medication tracking should be live from day one of the diagnosis. Don't wait for 2 weeks of data; the alert and adherence logging are valuable immediately.
5. **Phase B5 (queries) and B7 (baseline dashboards)** — once data exists.
6. **Phase B10 — Hypertension dashboard** — once 2-4 weeks of BP + medication + sleep data populate.
7. **Phase B6** (MCP wrapper) — once `biometric_daily`, `bp_readings`, `medication_log` have enough rows to be queryable.
8. **Phase B4** (augmentations) — only if Fitbit verification reveals gaps. Otherwise skip.
9. **Phase B8** (privacy hardening) — verify throughout, formal pass at the end.

**Critical-path shortcut:** B1 + B2 + B3 + B9 can ship together in a single weekend (~6-8 hours) to get BP alerting + med tracking live ASAP after diagnosis. Everything else accumulates after.

---

*Last built: 2026-05-21. Companion to thecolinsourceoftruth.md, receipt-workflow-playbook.md, messaging-integration-playbook.md, nutrition-integration-playbook.md. v2.0 — Fitbit gap closure via colinist@gmail.com workaround; hypertension addendum (§B9, §B10); BP and medication data model added; medical-class S3 separation in MCP wrapper.*
