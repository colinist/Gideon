# Nutrition Integration Playbook

Local-first food pipeline: four input paths -> `food_log` (colinade) -> `biometric_daily` rollup (BP, sleep, medication adherence); sodium is the headline goal.
Companion to `architecture/`, `pipelines/biometrics.md`, `pipelines/receipts.md`.

**Status:** v1.0 (2026-05-21). Spec ready. Deploys after `pipelines/biometrics.md` Phase B3 is live (needs Postgres + n8n + HA spine). Sodium is the top BP lever (`pipelines/biometrics.md` §B9-§B10). Builds in SoT Phase 5 (N1-N11 are its sub-phases). Not started; Phase 1 in progress on colinade (2026-11-28). Model inference (Qwen 3.8 Flash, VLM) is planned for Gideon_AI (BOSGAME M5 Max, pre-ordered, not shipped; `architecture/03b-gideon-ai-stack.md` §3b); services run on colinade.

## Table of contents

1 Architecture · 2 Input paths · 3 Data model · 4 N1 Mirrors · 5 N2 Mealie · 6 N3 Barcode/label · 7 N4 Receipt · 8 N5 Photo+VLM · 9 N6 Routing · 10 N7 Clarification · 11 N8 Queries · 12 N9 MCP · 13 N10 Dashboards · 14 N11 Privacy · 15 Works/fragile · 16 Deployment order

## 1. Architecture overview

```
   Input paths (capture surface)
     A. Mealie cook-time    | pre-computed per-recipe nutrition; ~95% accuracy
     B. Barcode + label OCR | scan UPC or photograph the Nutrition Facts panel; ~90-95%
     C. Receipt-extension   | existing receipt pipeline (Ph4) + nutrition lookup per item; ~80% chains, ~50% local
     D. Photo + VLM clarify | Qwen-VL identifies items+portions, asks 1-3 questions; ~60% calories, ~40% sodium; depends on VLM (Phase 2 stretch)
                             v
   n8n router (colinade): input-type detection -> dispatch to extractor -> call Open WebUI for clarification -> write food_log + roll up to biometric_daily
                             v
   Nutrition data lookup (priority order):
     1. food_cache (local Postgres cache, by barcode/SKU)
     2. OpenFoodFacts mirror (coliNAS, ~40GB)
     3. USDA FoodData Central mirror (coliNAS, ~2GB)
     4. Nutritionix API (cloud, only for chain restaurants) [not S2/S3 egress — food names, not personal data]
                             v
   Postgres (colinade, same instance as receipts):
     food_log         (S2, one row per eating event)
     food_cache       (S0, nutrition data cache)
     food_clarification (S2, conversation context)
     nightly rollup -> biometric_daily: sodium_total, calories_consumed, carbs_g, protein_g, fat_g, sat_fat_g, fiber_g, sugar_g
                             v
   mcp-biometrics.thecol.in (extension — see Phase N9) inherits §7 governance
                             v
   ai.thecol.in / Claude Desktop
   "Sodium intake last 7 days, daily totals"
   "Sodium vs morning BP, 30-day correlation"
   "What did I eat the days my BP was flagged?"
```

- **Added:** OFF + USDA mirrors on coliNAS; 3 tables; 6 n8n workflows (router, mealie cook-event (N2.3), barcode, label-OCR, receipt, photo+VLM); HA Companion shortcuts "Log food (barcode)", "Log food (label photo)", "Log food (dish photo)"; food tools in `mcp-biometrics` worker (no new subdomain); optional tiny webhook receiver for Mealie cook-events (3 lines of Node).
- **Reused:** Postgres, n8n, HA + Companion, Mealie (Productivity subdomain), Paperless-ngx + receipt pipeline (Phase 4), Open WebUI (colinade) + Qwen 3.8 Flash (Gideon_AI), Qwen-VL on Gideon_AI (M5 Max; Phase 2 stretch, path D only), mcp-biometrics, coliNAS, Restic (food tables ride pg_dump).
- **Non-dependencies:** Cronometer cloud, MyFitnessPal (replaced); LogMeal / Bitesnap / Foodvisor cloud APIs (S2 LLM hops, violates §7.2).

## 2. The four input paths (accuracy tradeoffs)

| Path | Use case | Accuracy | VLM | Time to log |
|---|---|---|---|---|
| A. Mealie cook-time | Cooking dinner | ~95% (recipe-bound) | No | 5-10 sec (one tap when finished) |
| B. Barcode (any UPC) | Anything with a UPC | ~95% (database hit) | No | 8-15 sec (scan + portion confirm) |
| B. Nutrition label OCR (no barcode hit) | Packaged food, no barcode lookup hit | ~85% | No (Tesseract suffices; Qwen-VL helps edge cases) | 15-25 sec |
| C. Receipt-extension (restaurant) | Restaurant meal | ~80% chains, ~50% local | No | Free (rides receipt pipeline) |
| D. Photo + VLM clarify (others' cooking) | Someone else's cooking, plate of food | ~60% calories, ~40% sodium | Yes (Phase 2 stretch) | 30-60 sec (clarification dialog) |

Maximize A/B/C; minimize D (lowest accuracy on sodium). For BP management, prefer cooking at home (A) and scanned packaged food (B).

## 3. Data model

```sql
-- food_log: one row per eating event (S2)

CREATE TABLE food_log (
    id              SERIAL PRIMARY KEY,
    consumed_at     TIMESTAMPTZ NOT NULL,           -- when the food was actually eaten
    logged_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    name            TEXT NOT NULL,                  -- e.g. "Spicy chicken ramen", "Big Mac"
    portion_qty     NUMERIC,
    portion_unit    TEXT,                           -- 'g', 'ml', 'serving', 'cup', 'oz', 'piece'
    portion_grams   NUMERIC,                        -- normalized for math
    -- Macros (per the logged portion, not per 100g)
    calories        NUMERIC NOT NULL,
    sodium_mg       NUMERIC NOT NULL,               -- the headline metric for BP
    carbs_g         NUMERIC,
    protein_g       NUMERIC,
    fat_g           NUMERIC,
    sat_fat_g       NUMERIC,
    fiber_g         NUMERIC,
    sugar_g         NUMERIC,
    potassium_mg    NUMERIC,                        -- counter-balances sodium
    caffeine_mg     NUMERIC,                        -- relevant for BP
    alcohol_g       NUMERIC,                        -- relevant for BP
    -- Provenance
    input_path      TEXT NOT NULL,                  -- 'mealie' / 'barcode' / 'label_ocr' / 'receipt' / 'photo_vlm' / 'manual'
    source_id       TEXT,                           -- barcode / receipt_id / mealie_recipe_id / photo_hash
    confidence      TEXT,                           -- 'high' / 'medium' / 'low'
    nutrition_source TEXT,                          -- 'openfoodfacts' / 'usda' / 'nutritionix' / 'mealie_computed' / 'manual'
    nutrition_source_id TEXT,                       -- DB-specific ID for traceability
    metadata        JSONB,                          -- raw extraction output, image refs, etc.
    notes           TEXT,
    -- Optional links
    receipt_id      INT REFERENCES receipts(id),    -- if path C
    mealie_recipe_id INT,                           -- if path A
    clarification_id INT,                           -- if path B/D triggered clarification
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_food_consumed ON food_log(consumed_at DESC);
CREATE INDEX idx_food_path ON food_log(input_path);
CREATE INDEX idx_food_receipt ON food_log(receipt_id) WHERE receipt_id IS NOT NULL;

-- Convenience view: daily totals (used by biometric_daily rollup and dashboards)
CREATE VIEW v_food_daily AS
SELECT
    (consumed_at AT TIME ZONE 'America/Los_Angeles')::date AS date,
    SUM(calories) AS calories_total,
    SUM(sodium_mg) AS sodium_total_mg,
    SUM(carbs_g) AS carbs_total_g,
    SUM(protein_g) AS protein_total_g,
    SUM(fat_g) AS fat_total_g,
    SUM(sat_fat_g) AS sat_fat_total_g,
    SUM(fiber_g) AS fiber_total_g,
    SUM(sugar_g) AS sugar_total_g,
    SUM(potassium_mg) AS potassium_total_mg,
    SUM(caffeine_mg) AS caffeine_total_mg,
    SUM(alcohol_g) AS alcohol_total_g,
    COUNT(*) AS entry_count,
    AVG(CASE confidence
        WHEN 'high' THEN 1.0
        WHEN 'medium' THEN 0.7
        WHEN 'low' THEN 0.4
        ELSE 0.5 END) AS avg_confidence
FROM food_log
GROUP BY 1;

-- food_cache: nutrition data lookup cache (S0 — not personal)
-- Saves repeated lookups against OpenFoodFacts/USDA

CREATE TABLE food_cache (
    cache_key       TEXT PRIMARY KEY,               -- 'barcode:0123456789012' / 'usda:171688' / 'nutritionix:51d2fe3acc9bff111580fafa'
    name            TEXT NOT NULL,
    brand           TEXT,
    serving_grams   NUMERIC,
    nutrition_per_serving JSONB NOT NULL,
    nutrition_source TEXT NOT NULL,
    source_payload  JSONB,
    fetched_at      TIMESTAMPTZ DEFAULT NOW(),
    refreshed_at    TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_food_cache_name ON food_cache USING gin(to_tsvector('english', name));

-- food_clarification: ongoing clarification dialogs (S2)
-- Allows multi-turn questions before final write to food_log

CREATE TABLE food_clarification (
    id              SERIAL PRIMARY KEY,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    completed_at    TIMESTAMPTZ,
    input_path      TEXT NOT NULL,
    initial_extract JSONB NOT NULL,                 -- VLM/OCR output, image hash
    questions       JSONB,                          -- [{q: "...", a: "..."}, ...]
    final_entry     JSONB,                          -- resolved food_log payload
    status          TEXT NOT NULL DEFAULT 'pending', -- 'pending' / 'completed' / 'abandoned'
    image_path      TEXT                            -- path on coliNAS if photo input
);

CREATE INDEX idx_clar_status ON food_clarification(status);
CREATE INDEX idx_clar_created ON food_clarification(created_at DESC);
```

## 4. Phase N1 — Local nutrition database mirrors

Mirrors on coliNAS, served over NFS; no internet roundtrip for the 95% case.

### N1.1 OpenFoodFacts mirror

```bash
# On coliNAS, in /mnt/storage/nutrition/openfoodfacts/
wget https://static.openfoodfacts.org/data/openfoodfacts-mongodbdump.gz
gunzip openfoodfacts-mongodbdump.gz
# Restore into a Mongo container OR convert to Postgres
```

**Recommended:** convert to Postgres.

```bash
# n8n weekly cron:
# 1. wget the JSONL dump (smaller than MongoDB dump)
wget https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz

# 2. Run loader (a small Python script on colinade):
python3 openfoodfacts_loader.py \
    --input /mnt/storage/nutrition/openfoodfacts-products.jsonl.gz \
    --postgres-uri postgres://receipts@localhost/receipts \
    --table openfoodfacts_products
```

`openfoodfacts_loader.py` parses JSONL (`code`, `product_name`, `brands`, `serving_size`, `nutriments` e.g. sodium_100g, energy-kcal_100g), UPSERTs into `openfoodfacts_products`. **Storage:** ~40GB; index on `code` (barcode) is the primary lookup. **Refresh:** weekly, Sunday 03:00 Pacific.

### N1.2 USDA FoodData Central mirror

Quarterly dumps; mirror at install, refresh quarterly via n8n cron.

```bash
# On coliNAS, in /mnt/storage/nutrition/usda/
wget https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_csv_2024-10-31.zip
unzip FoodData_Central_csv_2024-10-31.zip

# n8n quarterly cron:
# 1. Detect latest version from https://fdc.nal.usda.gov/download-datasets
# 2. wget + unzip
# 3. COPY into Postgres
```

Load `food.csv`, `food_nutrient.csv`, `nutrient.csv` etc. into:

```sql
CREATE TABLE usda_food (
    fdc_id INT PRIMARY KEY,
    data_type TEXT,           -- 'foundation_food' / 'sr_legacy_food' / 'branded_food'
    description TEXT NOT NULL,
    food_category_id INT,
    publication_date DATE
);

CREATE TABLE usda_nutrient_value (
    fdc_id INT REFERENCES usda_food(fdc_id),
    nutrient_id INT,          -- 1093 = sodium, 1008 = energy, etc.
    amount NUMERIC,
    unit TEXT,
    PRIMARY KEY (fdc_id, nutrient_id)
);

CREATE INDEX idx_usda_food_desc ON usda_food USING gin(to_tsvector('english', description));
```

Lookup: full-text on description, then nutrient join. **Storage:** ~2GB.

### N1.3 Nutritionix API (cloud, optional)

Last resort for chains where local mirrors miss. Free tier 200 queries/day; paid $100/mo. API key in Vaultwarden + n8n credentials. Queries are food names ("Big Mac"); **not S2/S3 egress.** n8n queues with exponential backoff; on quota hit falls back to "best guess from USDA generic".

### N1.4 Lookup priority

```
def get_nutrition(query, kind):
    # 1. Postgres cache hit?
    if cached := food_cache.get_by_key(cache_key(query, kind)):
        return cached
    # 2. By barcode -> OpenFoodFacts
    if kind == 'barcode':
        if hit := openfoodfacts.lookup_by_barcode(query):
            food_cache.put(hit); return hit
    # 3. By name (generic ingredient) -> USDA
    if hit := usda.search(query):
        food_cache.put(hit); return hit
    # 4. By name (branded or restaurant) -> OpenFoodFacts text search
    if hit := openfoodfacts.search_by_name(query):
        food_cache.put(hit); return hit
    # 5. Last resort: Nutritionix for chains
    if is_likely_restaurant_chain(query):
        if hit := nutritionix.natural_query(query):
            food_cache.put(hit); return hit
    # 6. Give up — return None, trigger clarification dialog
    return None
```

## 5. Phase N2 — Path A: Mealie cook-time logging

Highest-accuracy path. Use it whenever you cook at home.

### N2.1 Mealie nutrition prep

Per recipe, once: set serving count; link each ingredient to a generic USDA food (Mealie ingredient-linking); Mealie pre-computes per-serving macros. Unrecognized ingredient: manual entry; later recipes inherit.

### N2.2 Cook-event capture

Mealie webhook: `Mealie -> Settings -> Webhooks`, Event `meal_planned_cook -> POST https://n8n.thecol.in/webhook/mealie-cook`. Alternative: HA Companion shortcut "I cooked this" -> Mealie picker -> recipe + portions -> n8n.

### N2.3 n8n workflow

Webhook `mealie-cook` payload `{ recipe_id, recipe_name, servings_consumed, consumed_at }` -> fetch recipe via Mealie API -> scale (`per_serving = recipe.nutrition / recipe.servings; actual = per_serving * servings_consumed`) -> INSERT `food_log` with `input_path='mealie'`, `confidence='high'`, `nutrition_source='mealie_computed'`. No clarification.

### N2.4 Recipe vs reality

Adjust at log time (Companion: portion multiplier + free-text note); scales linearly. Leftovers: Mealie tag `leftovers/{recipe-id}` or log again.

## 6. Phase N3 — Path B: Barcode + nutrition-label OCR

### N3.1 Barcode path

HA Companion "Log food (barcode)": camera -> zbar/zxing scans UPC/EAN-13 -> POST to n8n -> Companion portion confirmation (default 1 serving from OpenFoodFacts) -> `food_log`. Lookup: `SELECT * FROM openfoodfacts_products WHERE code = $barcode`. Hit: push "Detected: {brand} {name}. 1 serving = {sodium}mg sodium. Log?"; confirm -> INSERT. Miss: push "Barcode not found in OFF. Photograph the label?" -> N3.2. **Accuracy:** ~95% when OFF has the product.

### N3.2 Nutrition label OCR path

HA Companion "Log food (label photo)": photograph Nutrition Facts panel -> n8n -> Tesseract first (fast, free) -> regex/grammar parse -> if garbage, Qwen-VL fallback (Phase 2 stretch) -> Open WebUI asks 1-2 questions ("Detected 180 cal, 580mg sodium per serving. How many servings did you eat?") -> INSERT.

```python
# Pseudo-code for the OCR extractor
def extract_nutrition_label(image_path):
    text = tesseract.image_to_string(image_path)
    parsed = parse_nutrition_facts(text)  # regex/grammar-based
    if parsed.confidence < 0.7:
        parsed = qwen_vl.extract_nutrition(image_path)  # Fall back to VLM
    return parsed
```

**Accuracy:** ~85% Tesseract alone, ~90% with Qwen-VL fallback.

## 7. Phase N4 — Path C: Receipt-extension (restaurants)

Rides the existing receipt pipeline (Phase 4).

n8n workflow (Postgres NOTIFY on `receipts` insert) scans food-category receipts (`merchant_category IN ('restaurant', 'fast_food')`), looks up each line item: (1) OpenFoodFacts text search, (2) Nutritionix natural-language, (3) USDA generic, (4) all miss -> push "Couldn't auto-lookup {item}. Tap to clarify." INSERT with `input_path='receipt'`, `receipt_id=$receipt_id`, confidence per source (`nutritionix_exact_chain`='high', `openfoodfacts_text`='medium', `usda_generic`='low').

- **Time-of-meal:** default `consumed_at` = receipt timestamp + 15 min (restaurant) or = receipt timestamp (takeout); user can override.
- **Coverage:** Nutritionix ~100 major chains (~80% accuracy). Local restaurants: generic category guess (~50% on sodium), `confidence='low'`. One receipt -> multiple `food_log` rows (one per dish), same `receipt_id`.

## 8. Phase N5 — Path D: Photo + VLM clarify

Lowest accuracy; needs Qwen-VL (Phase 2 stretch). If VLM not built, Path D doesn't exist; fall back to a simple Companion estimation form.

- **Capture:** HA Companion "Log food (dish photo)" -> plate photo (optional second angle) -> n8n.
- **VLM:** n8n -> LiteLLM (colinade) -> Qwen-VL (Gideon_AI); prompt asks for distinct items, portion estimates, cooking method, visible sauces/oils; returns JSON `items`, `ambiguities`, `best_clarifying_questions` (max 3) -> `food_clarification.initial_extract`.
- **Clarification:** Open WebUI thread with inline image + items + up to 3 questions (dropdowns/short text). Answers run the N1.4 lookup chain per item, summed into one `food_log` row.
- **Confidence:** always `'low'` unless user explicitly upgrades after answering all clarifications.
- **Skip:** dismissed or no answer within 24h -> `status='abandoned'`, no row written; recoverable via "Pending food logs" tile.
- Exists for buffets/friends'-dinners/catered lunches; not a primary path. When given a choice, route through A/B/C.

## 9. Phase N6 — n8n routing and dispatch

One n8n router workflow dispatches all food-log requests:

```
[Webhook: /webhook/food-log] payload { input_path, payload, source_metadata }
   [Switch on input_path]
     - 'mealie'    -> food_extractor_mealie    (N2)
     - 'barcode'   -> food_extractor_barcode   (N3.1)
     - 'label_ocr' -> food_extractor_label     (N3.2)
     - 'receipt'   -> food_extractor_receipt   (N4)
     - 'photo_vlm' -> food_extractor_photo_vlm (N5)
     - 'manual'    -> food_extractor_manual    (manual entry form)
   [Common post-step] write food_log row (or food_clarification if pending); on final write trigger nightly rollup queue marker
   [Companion notification] "Logged: {name}, {sodium}mg sodium. Daily total: {today_total}mg." (include daily total on flagged-BP days)
```

### N6.1 Nightly rollup to biometric_daily

Cron at 02:30 Pacific (after biometrics rollup at 02:00):

```sql
INSERT INTO biometric_daily (date, metric, value, unit, source)
SELECT date, 'sodium_total' AS metric, sodium_total_mg AS value, 'mg' AS unit, 'food_log_rollup' AS source
FROM v_food_daily
WHERE date >= CURRENT_DATE - 7
ON CONFLICT (date, metric, source)
DO UPDATE SET value = EXCLUDED.value, updated_at = NOW();
-- Repeat for: calories_consumed, carbs_g, protein_g, fat_g, sat_fat_g, fiber_g, sugar_g, potassium_mg, caffeine_mg, alcohol_g
```

7-day window catches late entries.

## 10. Phase N7 — Open WebUI clarification flow

Open WebUI (colinade) + local Qwen 3.8 Flash (Gideon_AI); used by B-label-OCR, C-receipt-miss, D-photo.

- **Three-question cap (hard).** Prompt: "You have at most 3 clarifying questions. Choose them to most reduce nutrition estimation error. Prefer questions where the user's answer changes the estimate by >20%. Never ask more than 3." Enforced in n8n: after 3 turns, force-write.
- **Question priority** (LLM picks 1-3): portion size, cooking method, sauces/dressings, drink, sides.
- **LLM:** local Qwen 3.8 Flash only (S2 from photo landing; §7.2). If Gideon_AI is unreachable, requests fail closed (queue or error), never cloud.
- **State:** `food_clarification` persists the dialog; abandon-and-resume via "Pending food logs" tile.

## 11. Phase N8 — Cross-domain queries

### N8.1 Sodium × BP

```sql
-- Daily sodium vs next-morning systolic
SELECT fd.date AS food_date, fd.sodium_total_mg AS sodium_mg,
       next_bp.avg_systolic AS next_morning_systolic, next_bp.avg_diastolic AS next_morning_diastolic
FROM v_food_daily fd
LEFT JOIN v_bp_daily next_bp ON next_bp.date = fd.date + 1 AND next_bp.period = 'AM'
WHERE fd.date > NOW() - INTERVAL '60 days'
ORDER BY fd.date DESC;
```

### N8.2 7-day rolling sodium vs BP trend

```sql
WITH rolling AS (
  SELECT date, AVG(sodium_total_mg) OVER (ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS sodium_7day_avg
  FROM v_food_daily
)
SELECT r.date, r.sodium_7day_avg, b.avg_systolic, b.avg_diastolic
FROM rolling r
LEFT JOIN v_bp_daily b ON b.date = r.date AND b.period = 'AM'
WHERE r.date > NOW() - INTERVAL '90 days'
ORDER BY r.date DESC;
```

### N8.3 What did I eat on flagged-BP days?

```sql
SELECT bp.reading_at::date AS bp_date, bp.systolic, bp.diastolic,
       prior.name AS prior_day_food, prior.sodium_mg, prior.consumed_at
FROM bp_readings bp
LEFT JOIN food_log prior ON prior.consumed_at::date = bp.reading_at::date - 1
WHERE bp.flagged_high AND bp.reading_at > NOW() - INTERVAL '90 days'
ORDER BY bp.reading_at DESC, prior.consumed_at;
```

### N8.4 Restaurant meals vs home cooking — BP impact

```sql
SELECT CASE WHEN fd.restaurant_meals > 0 THEN 'restaurant_day' ELSE 'home_day' END AS day_type,
       AVG(b.avg_systolic) FILTER (WHERE b.period = 'AM') AS next_morning_systolic,
       AVG(fd.sodium_total_mg) AS avg_sodium_mg, COUNT(*) AS n_days
FROM (
  SELECT (consumed_at AT TIME ZONE 'America/Los_Angeles')::date AS date,
         SUM(sodium_mg) AS sodium_total_mg,
         COUNT(*) FILTER (WHERE input_path = 'receipt') AS restaurant_meals
  FROM food_log GROUP BY 1
) fd
LEFT JOIN v_bp_daily b ON b.date = fd.date + 1
WHERE fd.date > NOW() - INTERVAL '90 days'
GROUP BY day_type;
```

### N8.5 Food × Sleep (caffeine, alcohol effects)

```sql
-- Caffeine after 2pm vs that night's sleep score
SELECT fl.consumed_at::date AS food_date,
       SUM(fl.caffeine_mg) FILTER (WHERE EXTRACT(hour FROM fl.consumed_at AT TIME ZONE 'America/Los_Angeles') >= 14) AS late_caffeine_mg,
       s.score AS sleep_score, s.duration_min
FROM food_log fl
LEFT JOIN v_biometric_sleep_by_date s ON s.sleep_date = fl.consumed_at::date
WHERE fl.consumed_at > NOW() - INTERVAL '60 days'
GROUP BY fl.consumed_at::date, s.score, s.duration_min
ORDER BY food_date DESC;
```

## 12. Phase N9 — MCP wrapper (extension of mcp-biometrics)

Food queries extend `mcp-biometrics.thecol.in`; no separate `mcp-nutrition` subdomain. New tools: `food_query` (filters + aggregation, S2), `food_search` (fuzzy name match, S2), `nutrition_bp_correlation` (joins BP -> S3, requires `medical:read` + §7.10 per-call grant; inherits S3).

## 13. Phase N10 — Dashboards

Two Metabase dashboards:
- **Daily nutrition snapshot** (`/dashboard/nutrition-today`): today's totals vs targets, sodium gauge (default 2300mg, doctor sets), entry timeline, confidence breakdown. Mobile-friendly (Pixel Fold inner screen); Companion home-screen shortcut.
- **Sodium-focused trend** (`/dashboard/sodium-bp`): 30-day sodium trend + 7-day rolling avg + doctor target line; sodium × next-morning BP scatter (N8.1); 7-day rolling sodium × BP (N8.2); flagged-BP day inputs; home vs restaurant.

## 14. Phase N11 — Privacy hardening

See `architecture/07-data-governance-privacy.md` §7.1 / §7.2.

- **Classes:** `food_log` S2; `food_cache` S0; `food_clarification` S2; `openfoodfacts_products`/`usda_food`/`usda_nutrient_value` S0.
- **Network:** nutrition-DB lookups (OFF/USDA local, Nutritionix cloud) NOT S2/S3 egress, no per-call grant, logged in `mcp_audit`. Image uploads (B/D) stay on Tailnet (colinade -> Gideon_AI for VLM); photos on coliNAS, LUKS-encrypted.
- **LiteLLM:** any call with `food_log`/`food_clarification` in context stays on local Qwen 3.8 Flash (Gideon_AI), never escalates; pinned per §7.2. Clarification flow + Path D VLM both local, never cloud.
- **Retention:** `food_log` indefinite (small, trend value); `food_cache` refresh-on-stale; `food_clarification` 90 days after `completed_at`; mirrors refresh as mirrors.
- **Right-to-delete:** `DELETE FROM food_log; DELETE FROM food_clarification; DELETE FROM food_cache;` (optionally drop public mirror tables).
- **Backup:** `pg_dump receipts` includes food tables; public mirror tables MUST be excluded from the offsite pg_dump (`--exclude-table=openfoodfacts_products --exclude-table=usda_food --exclude-table=usda_nutrient_value`); SoT backup diagram says NOT backed up offsite.

## 15. What works, what's fragile

### Works reliably
- OFF barcode lookup (~95% US grocery); Mealie cook-time (once recipes linked); Nutrition Facts OCR (Tesseract, good photos); receipt -> chain restaurant (Nutritionix); sodium × BP queries (fast Postgres joins)

### Fragile
- Local restaurant lookup (~50% sodium; `confidence='low'`)
- Photo + VLM (best with simple plates; confused by mixed dishes/sauces); portion estimation from photos (±30%; sodium worse)
- OFF data quality (community-maintained; missing fields); Nutritionix free-tier ceiling on heavy restaurant weeks
- Mealie un-linked ingredients -> zero nutrition -> suspiciously low sodium totals

### Doesn't work / out of scope
- Macro estimation from a single photo without VLM (use manual form)
- Detailed micronutrient tracking (USDA has data; most paths don't surface it)
- Real-time blood glucose response (no CGM; could add Stelo later)

### Estimated build time
N1 mirrors 2-3h (download + loader) · N2 Mealie 2h (webhook + n8n + recipe link-up) · N3 barcode+label 3-4h (Companion shortcuts + OCR + n8n) · N4 receipt 1-2h (n8n trigger off receipts table) · N5 photo+VLM 3-4h (only if VLM exists) · N6 routing 1h · N7 clarification 2h (Open WebUI + Qwen 3.8 Flash prompting) · N8 queries 1h · N9 MCP 1-2h (tools in mcp-biometrics) · N10 dashboards 2h (Metabase) · N11 privacy 30 min.
**Total ~18-23 hours**, or **~14-18 hours skipping Path D** (no VLM).

### Estimated ongoing cost
**$0/month** self-hosted. Nutritionix free tier (<200 queries/day; $100/mo only if heavy restaurant use exceeds it). Storage ~42GB on coliNAS for mirrors + ~5KB/day food_log growth. Battery negligible.

## 16. Deployment order

1. **N1 first** — mirrors before any path resolves lookups.
2. **N2 + N3 (Paths A+B)** — Mealie + barcode/label; highest value, lowest complexity; ship together as MVP.
3. **N4 (Path C)** — once Phase 4 receipt pipeline is live.
4. **N5 (Path D)** — only after VLM (Phase 2 stretch); skip if never built.
5. **N6 (routing)** incrementally with each path; **N7 (clarification)** with B-label-OCR and D.
6. **N8 (queries)** — after 2-4 weeks of data; **N9 (MCP)** — once `food_log` has a few hundred rows; **N10 (dashboards)** alongside queries.
7. **N11 (privacy)** — verify throughout, formal pass at the end.

**Critical-path shortcut (hypertension):** N1 + N2 + N3 = ~7-9 hours = sodium tracking via Mealie + barcode/label in a weekend. Path C after Phase 4 receipts; Path D/VLM optional.

*Last built: 2026-05-21. v1.0.*
