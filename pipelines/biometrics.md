# Biometrics Integration Playbook

Local-first health/fitness pipeline: Pixel Watch → Pixel 10 Pro Fold → Fitbit + Google Fit → Health Connect → Postgres on colinade → `ai.thecol.in`; cross-domain joins (finance, messaging, travel, media, nutrition).

Companion to `architecture/`, `pipelines/receipts.md`, `pipelines/messaging.md`, `pipelines/nutrition.md`.

**Version:** v2.0 (2026-05-21). **Status:** Spec ready. Builds in SoT Phase 5 (B1-B10 are its sub-phases); hypertension addendum (§B9, §B10) added May 2026 after BP diagnosis. Deploys after receipt playbook Phase D (Postgres + Metabase) is live.

**Naming:** "biometrics" not "health" (`architecture/08-system-health-power-observability.md` §8 "Health stack" = system health). **Privacy:** messaging-level: Tailscale or single-user Cloudflare Access only; never Google Sheets; isolated MCP wrapper with scope claim; encrypted at rest; right-to-delete. BP + medication = S3; aggregates = S2.

## Table of contents

1. Architecture overview
2. Identity strategy: the colinist@gmail.com Fitbit workaround
3. Data model
4. Phase B1 — On-device pipeline (watch → Fitbit/Google Fit → Health Connect)
5. Phase B2 — Health Connect → Home Assistant bridge
6. Phase B3 — Home Assistant → Postgres
7. Phase B4 — Augmentations (largely obviated by Fitbit reactivation)
8. Phase B5 — Cross-domain queries (the magic)
9. Phase B6 — MCP wrapper
10. Phase B7 — Dashboards (baseline)
11. Phase B8 — Privacy hardening
12. Phase B9 — Hypertension automation
13. Phase B10 — Hypertension dashboard
14. What works, what's fragile
15. Deployment order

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
   colinade (Minisforum AI X1 Pro-370)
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

- **Added:** HealthConnect_to_HomeAssistant, Fitbit (`colinist@gmail.com`), Omron Connect apps; 6 tables in `receipts` DB (4 `biometric_*` + `bp_readings` + `medication_log`); 4 n8n workflows (daily poller, workout/sleep subscriber, BP alerter, medication reminder/log); `mcp-biometrics.thecol.in`.
- **Reused:** Postgres, HA, n8n, Metabase, Cloudflare Workers + Access, Tailscale (sole external path), Restic, ntfy `gideon-alerts`.
- **Not used:** Strava/MyFitnessPal sync; cloud BP SaaS except Omron Connect (required for Evolv; mirrored locally).

## 2. Identity strategy: the colinist@gmail.com Fitbit workaround

### The original constraint (resolved May 2026)

`colin@thecol.in` is a Workspace account; Workspace accounts can't use Fitbit.

### The workaround

- `colinist@gmail.com` signed into Fitbit app on Pixel Fold; Google Fit + everything else stay on `colin@thecol.in`.
- HC is device-local, account-agnostic: Fitbit writes to HC; bridge pushes to colinade over Tailscale.
- Single-purpose (no email, no SSO); Vaultwarden + Authy TOTP; recovery = `colin@thecol.in`.

### What this unlocks

Via HC: continuous HR (sample-level), resting HR (daily), HRV RMSSD (overnight), sleep stages (light/deep/REM/awake), Fitbit sleep score (0-100).

### What likely remains Fitbit-app-only

**Daily Readiness Score**, **Stress Management Score**, **Cardio Fitness Score** (historically not written to HC); re-check periodically, else Gideon can't query them.

### Verification gate (run before claiming the gap is closed)

After 48 hours of normal wear:

1. Pixel Fold → Health Connect app → Data and access → Fitbit row
2. Confirm Fitbit has *write* permission for: Heart rate, Resting heart rate, Heart rate variability, Sleep, Sleep stages
3. Health Connect → browse each category; Fitbit data present in last 24h:
   - Vitals → Heart rate: many samples per hour, not just workouts
   - Vitals → Resting heart rate: daily value
   - Vitals → Heart rate variability: nightly value
   - Sleep → sessions with stage breakdown
4. Sample-level HR missing but daily aggregates present = partial closure; `biometric_timeseries` sparser.

### Privacy note

Second Google cloud surface holds body data (Fitbit `colinist@gmail.com` + Google Fit `colin@thecol.in`). Postgres canonical; rotate by deleting Fitbit.

## 3. Data model

Same Postgres DB as receipt/messaging; BP/medication tables unprefixed (S3 vs S2).

```sql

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

-- With Fitbit active, stages and score populate.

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

-- With Fitbit active, HR is continuous (5-15min cadence).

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

-- Omron Evolv → Omron Connect → Fit → HC → bridge → here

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

| Metric | Unit | Source |
|---|---|---|
| `steps`, `distance`, `active_minutes` | count, meters, min | HC (daily total) |
| `calories_total` (active + est. BMR), `calories_active` | kcal | HC |
| `floors` | count | HC |
| `weight` (last of day, manual until smart scale), `body_fat_pct` (manual/scale), `hydration_ml` | kg, pct, ml | HC |
| `resting_hr`, `hrv_rmssd` (overnight) | bpm, ms | HC (Fitbit) |
| `sleep_duration`, `sleep_efficiency`, `sleep_score` (0-100) | min, pct, count | HC (Fitbit), per session |
| `avg_hr` | bpm | derived from timeseries |
| `avg_hr_resting_hours` | bpm | derived, sleep-window timeseries average (rollup in §B3) |
| `sodium_total`, `calories_consumed` | mg, kcal | derived, `food_log` rollup (nutrition playbook) |
| `workout_count`, `workout_minutes` | count, min | derived from biometric_workouts |

Only if exposed via HC (verify §2): `daily_readiness_score`, `stress_score`, `cardio_fitness_score`.

## 4. Phase B1 — On-device pipeline (watch → Fitbit/Google Fit → Health Connect)

### B1.1 Watch setup with Fitbit re-enabled

Wear OS current (Settings → System); Fitbit app → sign in `colinist@gmail.com` (create first; Vaultwarden password + TOTP) → pair Pixel Watch; "Connected" in Fitbit + Pixel Watch apps.

### B1.2 Google Fit (already in place under colin@thecol.in)

Signed into `colin@thecol.in`; Permissions → Health Connect → write to all categories.

### B1.3 Omron Evolv pairing

Install Omron Connect, create account, pair Evolv via Bluetooth; Settings → connect to Google Fit → grant write. Flow: Evolv → Omron Connect → Google Fit → HC.

### B1.4 Verify Health Connect has data

After ~24h: Activity (Steps, Distance, Active calories); Vitals (continuous Heart rate, Resting HR, HRV, Blood pressure after first reading); Sleep sessions with stages. Sources: Fitbit = HR/sleep, Google Fit = steps/workouts, Omron = BP. Missing: §2 gate; usually Android-update permissions.

### B1.5 What to expect (post-workaround)

Steps continuous (Google Fit); HR ~5-15 min cadence; sleep with stages + score; workouts with GPS + HR; BP per reading (AM + PM daily, per doctor).

## 5. Phase B2 — Health Connect → Home Assistant bridge

Bridge = `AyraHikari/HealthConnect_to_HomeAssistant` (Android, WorkManager + foreground service, F-Droid/GitHub).

### B2.1 Install bridge app

F-Droid → "Health Connect to Home Assistant" → install, open.

### B2.2 Grant Health Connect permissions

"Allow All"; confirm read: Steps, Distance, Active Calories, Heart Rate, Resting Heart Rate, HRV, Exercise sessions, Sleep (including stages), Weight, Hydration, Body Temperature, Blood Oxygen, **Blood Pressure**; allow background sync.

### B2.3 Configure Home Assistant target

HA: Profile → Security → Long-lived access tokens → "Create Token" → "Health Connect Bridge" → Vaultwarden. Bridge app:

HA URL via Tailscale name (e.g. `http://homeassistant:8123`, Magic DNS, or Tailnet IP); paste token; entity prefix `health_connect_` (default); sync 15 minutes; "Background sync" on; "Login" → green checkmark.

### B2.4 Verify HA receives data

After 15 min: HA Developer Tools → States → filter `health_connect`. Expect `sensor.health_connect_` + `steps`, `distance`, `active_calories`, `total_calories`, `active_minutes`, `resting_heart_rate`, `hrv`, `heart_rate` (continuous), `sleep_session` (stages attribute), `weight` (if logged), `blood_pressure_systolic`, `blood_pressure_diastolic` (full names e.g. `sensor.health_connect_blood_pressure_systolic`, `sensor.health_connect_blood_pressure_diastolic`). Missing: check bridge "Last sync history"; regenerate HA token, verify Tailscale, recheck HC permissions.

### B2.5 Battery cost

Bridge 1-2%/day at 15-min interval, Fitbit app +3-5%/day; total ~5-7%/day.

## 6. Phase B3 — Home Assistant → Postgres

### B3.1 HA REST API token

Separate token (not bridge's): HA Profile → Security → Create Token → "n8n Biometrics Pipeline" → Vaultwarden → n8n credentials.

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

Daily roll-up cron (02:00 Pacific):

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
  AND (EXTRACT(hour FROM ts AT TIME ZONE 'America/Los_Angeles') >= 23 OR EXTRACT(hour FROM ts AT TIME ZONE 'America/Los_Angeles') <= 5)
GROUP BY 1
ON CONFLICT (date, metric, source) DO UPDATE SET value = EXCLUDED.value;
```

### B3.4 Workout session workflow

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

- **A, Google Takeout (recommended):** Fitbit (colinist) + Google Fit (colin) history; manual download, n8n ingests JSON → Postgres; covers months/years of pre-existing data. Do on activation day; rerun quarterly (Google Fit cloud REST deprecates end of 2026; Takeout remains).
- **B, Fitbit Web API:** OAuth via Fitbit dev portal under `colinist@gmail.com`; 150 req/hr; if Takeout misses fields.
- **C, Skip:** forward accumulation suffices.

## 7. Phase B4 — Augmentations (largely obviated by Fitbit reactivation)

### B4.1 Still potentially useful

- **Sleep as Android only if Fitbit sleep is unreliable** (decide after 2-3 weeks; can miss naps/short sessions).

### B4.2 No longer needed

- Heart Analyzer for Wear OS (redundant with Fitbit HR); Bouncer (Fitbit keeps HR sensor active). Skip.

### B4.3 If Fitbit verification (§2) reveals partial closure

Sample-level HR missing: Heart Analyzer can backfill timeseries; else skip.

## 8. Phase B5 — Cross-domain queries (the magic)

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

## 9. Phase B6 — MCP wrapper

### B6.1 Architecture

Separate wrapper `mcp-biometrics.thecol.in`, dedicated access control, explicit scope claim. BP/medication = S3; rest S2.

### B6.2 Cloudflare Worker setup (per `architecture/07-data-governance-privacy.md` §7.3)

Like `mcp-messages` (messaging playbook). **Tailnet devices auto-grant `biometrics:read`; work laptop default-denies. BP/medication reads also need `medical:read` scope, subject to §7.10 per-call grant.**

```typescript
// mcp-biometrics worker
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('biometrics:read')) {
      return new Response('biometrics:read scope required', { status: 403 });
    }
    // Check global lockdown flag (per architecture/07-data-governance-privacy.md §7.5)
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') {
      return new Response('lockdown active', { status: 503 });
    }
    const body = await request.json();
    const isMedicalQuery = ['bp_query', 'medication_query', 'hypertension_correlation', 'nutrition_bp_correlation']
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
    newHeaders.set('x-data-class', isMedicalQuery ? 'S3' : 'S2');
    return new Response(response.body, { status: response.status, headers: newHeaders });
  }
};
```

`x-data-class` pins downstream LLM calls to local Qwen 3.8 Flash on Gideon_AI (M5 Max; `architecture/03b-gideon-ai-stack.md` §3b) via LiteLLM on colinade (§7.2). **Biometric data never escalates to Anthropic API.**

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
  {
    name: "nutrition_bp_correlation",
    description: "BP × food_log (sodium, calories, dining/food_delivery receipts via receipts.vendor_category IN ('dining','food_delivery')). (S3 — per-call grant; x-data-class = highest class among tables touched)",
    inputSchema: {
      lookback_days: { type: "number", default: 30 },
      metrics: { type: "array", items: { type: "string", enum: ["sodium_total", "calories_consumed"] },
        default: ["sodium_total"] },
    },
  },
]
```

### B6.4 Example AI queries

From `ai.thecol.in` after deploy:

- S2 (no per-call grant): "How active have I been this week vs last week?" · "HRV trend over the past month" · "Sleep score average — last 30 days vs prior 30 days" · "Did my activity drop during the Berlin trip?"
- S3 (phone-tap each): "BP averages, last 7 days morning vs evening" · "Days I missed an evening lisinopril dose in the last month" · "Show BP vs prior-night sleep duration for the past 30 days" · "How does morning BP correlate with prior-day sodium?" · "Adherence rate — last 30 days"

## 10. Phase B7 — Dashboards (baseline)

### B7.1 Metabase dashboards

"Biometrics" collection: daily snapshot (steps, active min, weight, resting HR, HRV, sleep score); steps heatmap vs target; workout log (sessions/week, duration, avg HR by type) + type pie (90 days); steps trend (30-day avg); weight trend (target overlay); sleep (duration, efficiency, stacked stages, score); HRV trend (7-day avg, travel/illness annotations). Hypertension: See §B10.

### B7.2 Cross-domain panel

Steps travel vs home days; workouts vs spend; activity vs message volume (scatter).

### B7.3 Phone-friendly dashboard

- Open WebUI renders charts inline (SVG, e.g. "Generate a step count chart for the last 30 days"); works on Pixel Fold inner screen.
- Optional tile `biometrics.thecol.in` (CF Access, single-user, direct Postgres), ~2 hours build.

## 11. Phase B8 — Privacy hardening

### B8.1 Network access

- `mcp-biometrics.thecol.in`: Cloudflare Access, single-user, MFA required, 12h session expiry.
- `biometrics:read` (S2) auto-granted to Tailnet devices, default-denied to work laptop; `medical:read` (S3) needs §7.10 per-call grant every invocation, any device.
- Postgres: localhost only, no LAN exposure.
- n8n HA token: n8n credentials (encrypted at rest). Bridge token: Vaultwarden, only on Pixel Fold.

### B8.2 Encryption

colinade NVMe LUKS-encrypted (installed Phase 1, in progress); Restic client-side, B2 sees only ciphertext.

### B8.3 Backup scope

`pg_dump receipts` covers `biometric_*`, `bp_readings`, `medication_log`. No additional Restic config needed.

### B8.4 What NEVER syncs externally

- Google Sheets sync: WHERE clause excludes all `biometric_*`, `bp_readings`, `medication_log`
- Any XLSX export endpoint: explicit allowlist, none of these on it
- AnythingLLM RAG: receipts knowledge base includes none of these tables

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

### B8.6 Retention policy with TTL (per `architecture/07-data-governance-privacy.md` §7.4)

TTLs per `architecture/07-data-governance-privacy.md` §7.4:

| Table | TTL | Note |
|---|---|---|
| `biometric_timeseries` (HR sample-level) | **2 years** | Higher volume with continuous Fitbit HR |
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

### B8.7 LiteLLM domain-aware routing (per `architecture/07-data-governance-privacy.md` §7.2)

- Locked: LLM calls with `biometric_*`, `bp_readings`, `medication_log` in context stay on local Qwen 3.8 Flash (Gideon_AI); never Anthropic API (§7.2, §7.10). If Gideon_AI is unreachable, requests fail closed (queue or error), never cloud fallback.
- Accepted tradeoff: complex biometric queries get lower quality; that is the privacy floor. No carve-outs.
- Worker tags `x-data-class: S2` (`S3` medical, B6.2); LiteLLM pre-call hook pins any conversation that touched S2/S3 data to local for the rest of its life. Hook code: messaging playbook M7.4.1.

### B8.8 Health Connect itself

HC local-only by default. **Google Fit DOES sync** (`colin@thecol.in`); **Fitbit DOES sync** (`colinist@gmail.com`); neither fully disableable while keeping the apps functional. Postgres canonical; rotate by deleting accounts.

### B8.9 colinist@gmail.com account hygiene

Single-purpose (Fitbit only; no email, no SSO); Vaultwarden password; Authy TOTP; recovery `colin@thecol.in`; quarterly §7.11 check-in: no new connected apps or unfamiliar activity (Google Account → Security).

## 12. Phase B9 — Hypertension automation

### B9.1 BP threshold alerting

Doctor sets threshold; default 140/90 (`flagged_high` auto-computes); record real numbers in Vaultwarden notes, update column generation if different.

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

**Routing:** `gideon-alerts` (sound + push), not `gideon-incidents` (silent live commentary).

**Two-level threshold (optional, with doctor):** Level 1 140/90 → `gideon-alerts` (self-hosted ntfy); Level 2 urgent e.g. 180/110 → `gideon-alerts` (priority urgent) + email colin@thecol.in containing only a generic "urgent BP reading, check ntfy" line with no values (email leaves the perimeter; `architecture/14-dont-list.md` §14). No Discord. "Level" is unrelated to alert Tier 1/2/3.

```sql
-- Add tier column if doctor wants two thresholds
ALTER TABLE bp_readings
  ADD COLUMN flagged_urgent BOOLEAN GENERATED ALWAYS AS (
    systolic >= 180 OR diastolic >= 110
  ) STORED;
```

### B9.2 Medication tracking

HA `input_boolean` + Companion push + n8n logging (not bridging Medisafe).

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

n8n medication logger (HA rest_command):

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

n8n missed-dose detector (hourly):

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

Triggers `gideon-alerts` ntfy ("BP med missed: morning dose"). Quiet during overnight hours.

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

Postgres keeps history; HA booleans = today's UI state only.

### B9.4 What this is NOT

- Not a clinical-decision system: alerts notify you; they do not call 911, do not message the doctor, do not adjust dosing.
- Not a substitute for the doctor's office cuff; home readings supplement clinic measurements.
- Omron Evolv accuracy not validated at home; have the doctor compare it against their clinic cuff once.

## 13. Phase B10 — Hypertension dashboard

`metabase.thecol.in/dashboard/hypertension`: single page, mobile-first (Pixel Fold inner screen primary).

### B10.1 Cards (top to bottom)

1. **7-day BP summary:** AM/PM averages, flagged-high count, vs prior 7 days
2. **30-day BP trend:** systolic + diastolic lines, separate AM/PM, threshold line
3. **Sleep × BP scatter:** prior-night sleep duration (or score) vs morning systolic, 30 days
4. **Sodium × BP scatter:** prior-day `food_log` sodium vs morning systolic, 30 days
5. **Medication adherence:** 30-day daily bar (✓ ✓ both / ✓ - one / - - none), adherence % overlay
6. **BP × adherence overlay:** line, adherence as shaded background
7. **Flagged readings log:** flagged-high last 90 days, sleep/sodium/adherence inline
8. **Symptom journal entries:** feed from a journal path excluded from the obsidian MCP (wrapper path deny-list): `gideon/health/symptom-journal.md` (manual; denied to obsidian MCP, read by the Postgres/Metabase pipeline only)

### B10.2 Build approach

Metabase questions on views `v_bp_daily`, `v_biometric_sleep_by_date` (§3), `v_food_daily` (nutrition playbook).

### B10.3 Sharing

Single-user. Do **not** share publicly; do **not** generate an unlisted-link "send to doctor" version (export specific charts as PNG/PDF). Quarterly read-only PDF for appointments OK (n8n → Paperless).

### B10.4 Mobile entry path

HA Companion tile "Log BP": manual fallback when Omron pairing fails (rare).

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

## 14. What works, what's fragile

### Works reliably

Steps/workouts; HR, RHR, HRV, sleep stages + score (verify §2); bridge; BP via Omron → HC (failures: manual entry §B10.4); Postgres + n8n; cross-domain queries (meaningful after 4-8 weeks); BP ntfy alerts (no LLM in path); medication tracking.

### Fragile

- HR samples drop when watch loses skin contact (density, not integrity)
- Bridge permissions can revoke after major Android updates; quarterly check (§7.11)
- Google Fit cloud REST API deprecates end of 2026 (HC unaffected; affects Takeout cadence)
- DST/travel: `(end_at AT TIME ZONE 'America/Los_Angeles')` may misattribute sleep dates ±1 day (acceptable)
- `colinist@gmail.com` adds attack surface (§B8.9); Omron BT pair drops occasionally (manual entry)
- Medication false-misses if HA down at dose time; HA is Tier 1 in self-heal (§6.5); log retroactively from phone

### Doesn't work / out of scope

Apple Health import (no iOS device); recovery scoring without Fitbit's algorithm (HRV captured; "Daily Readiness" stays Fitbit-app-only); investment-grade body composition (smart scale deferred; manual weight); real-time SpO2 alerting (spot SpO2 during sleep only).

### Estimated build time

B1 on-device verification (Fitbit + Omron, incl. colinist account) 45 min · B2 bridge 30 min · B3 n8n workflows (daily + workouts + sleep + HR timeseries + BP) 3-4 hours · B4 augmentations (probably skipped; only if gaps) 0-1 hour · B5 cross-domain SQL 1 hour · B6 MCP wrapper (incl. S3 medical gating) 3-4 hours · B7 baseline dashboards 1-2 hours · B8 privacy hardening (verification) 30 min · **B9 hypertension automation 2-3 hours** · **B10 hypertension dashboard 2 hours** (8 Metabase cards) · **Total ~14-19 hours active**, over 2-3 weekends.

### Estimated ongoing cost

All self-hosted **$0/month** (bge-m3 / Haiku not used); storage ~15KB/day (up from 10KB pre-Fitbit); battery ~5-7%/day on Pixel Fold.

## 15. Deployment order

1. **B1:** verify on-device pipeline; run §2 gate explicitly.
2. **B2:** bridge; confirm HA sees Fitbit metrics + BP.
3. **B3:** n8n → Postgres; accumulate 1-2 weeks.
4. **B9 parallel with B3:** BP alerts + med tracking live from day one of diagnosis.
5. **B5, B7:** once data exists.
6. **B10:** once 2-4 weeks of BP + medication + sleep data.
7. **B6:** once `biometric_daily`, `bp_readings`, `medication_log` have enough rows.
8. **B4:** only if verification reveals gaps.
9. **B8:** verify throughout, formal pass at end.

**Critical-path shortcut:** B1 + B2 + B3 + B9 in one weekend (~6-8 hours) gets BP alerting + med tracking live ASAP.

*Last built: 2026-05-21. v2.0.*
