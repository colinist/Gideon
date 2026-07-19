# Nutrition Integration Playbook

Companion to `thecolinsourceoftruth.md`, `biometrics-integration-playbook.md`, and `receipt-workflow-playbook.md`. Builds a local-first food/nutrition pipeline with four input paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo + VLM clarify) feeding a unified `food_log` table on Gideon_AI, with daily aggregates rolling up to `biometric_daily` for cross-domain queries against BP, sleep, and medication adherence.

**Status:** Spec ready. New playbook May 2026, written in response to BP diagnosis. Deploys after biometrics playbook Phase B3 is live (needs the Postgres + n8n + HA spine).

**Why this exists:** BP diagnosis elevated nutrition tracking from "nice-to-have" to clinical relevance. Sodium is the highest-leverage variable for BP that the rest of the stack misses. Without food logging, the hypertension addendum (§B9-B10 of biometrics) is half-blind.

**Privacy posture:** Food data is S2 (eating habits are PII). LiteLLM pins any query touching `food_log` to local Qwen3-14B per source-of-truth §7.2. Nutrition database lookups (OpenFoodFacts, USDA, Nutritionix) are *not* S2/S3 egress — queries are food names, not user data; allowed without per-call grant but logged in `mcp_audit`.

---

## Table of contents

1. Architecture overview
2. The four input paths (accuracy tradeoffs)
3. Data model
4. Phase N1 — Local nutrition database mirrors (OpenFoodFacts + USDA)
5. Phase N2 — Path A: Mealie cook-time logging (home cooking)
6. Phase N3 — Path B: Barcode + nutrition-label OCR (packaged food)
7. Phase N4 — Path C: Receipt-extension (restaurants)
8. Phase N5 — Path D: Photo + VLM clarify (someone else's cooking)
9. Phase N6 — n8n routing and dispatch
10. Phase N7 — Open WebUI clarification flow
11. Phase N8 — Cross-domain queries
12. Phase N9 — MCP wrapper (extension of mcp-biometrics)
13. Phase N10 — Dashboards
14. Phase N11 — Privacy hardening
15. What works, what's fragile
16. Build time and deployment order

---

## 1. Architecture overview

```
   Input paths (capture surface)
     A. Mealie cook-time    | pre-computed per-recipe nutrition; ~95% accuracy
     B. Barcode + label OCR | scan UPC or photograph the Nutrition Facts panel; ~90-95%
     C. Receipt-extension   | existing receipt pipeline (Ph4) + nutrition lookup per item; ~80% chains, ~50% local
     D. Photo + VLM clarify | Qwen-VL identifies items+portions, asks 1-3 questions; ~60% calories, ~40% sodium; depends on VLM (Phase 2 stretch)
                             v
   n8n router (Gideon_AI): input-type detection -> dispatch to extractor -> call Open WebUI for clarification -> write food_log + roll up to biometric_daily
                             v
   Nutrition data lookup (priority order):
     1. food_cache (local Postgres cache, by barcode/SKU)
     2. OpenFoodFacts mirror (coliNAS, ~40GB)
     3. USDA FoodData Central mirror (coliNAS, ~2GB)
     4. Nutritionix API (cloud, only for chain restaurants) [not S2/S3 egress — food names, not personal data]
                             v
   Postgres (Gideon_AI, same instance as receipts):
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

**Components added vs base stack:**

- OpenFoodFacts self-host mirror on coliNAS (~40GB data)
- USDA FoodData Central mirror on coliNAS (~2GB)
- 3 new Postgres tables (`food_log`, `food_cache`, `food_clarification`)
- 5 n8n workflows (router, barcode-extractor, label-OCR-extractor, receipt-lookup, photo+VLM)
- HA Companion shortcuts: "Log food (barcode)", "Log food (label photo)", "Log food (dish photo)"
- Extension to `mcp-biometrics` worker with food tools (no new subdomain — biometrics and nutrition share the MCP)
- Optional: tiny webhook receiver for Mealie cook-events (3 lines of Node)

**Reused from existing stack:**

- Postgres on Gideon_AI
- n8n on Gideon_AI
- Home Assistant + Companion app
- Mealie (already deployed for recipes — Productivity subdomain)
- Paperless-ngx + receipt pipeline (Phase 4)
- Open WebUI + local Qwen3-14B (clarification flow)
- Qwen-VL on Gideon_AI / Gideon_Beast (Phase 2 stretch, only needed for path D)
- mcp-biometrics worker (extended, not duplicated)
- coliNAS storage (mirrors)
- Restic backup (food tables ride existing pg_dump)

**Explicit non-dependencies:**

- Cronometer cloud — replaced by local pipeline
- MyFitnessPal — same
- LogMeal / Bitesnap / Foodvisor cloud APIs — would be LLM hops on S2 data, violates §7.2

---

## 2. The four input paths (accuracy tradeoffs)

| Path | Use case | Accuracy | VLM required | Time to log |
|---|---|---|---|---|
| A. Mealie cook-time | You're cooking dinner | ~95% (recipe-bound) | No | 5-10 sec (one tap when finished) |
| B. Barcode | Anything with a UPC | ~95% (database hit) | No | 8-15 sec (scan + portion confirm) |
| B. Nutrition label OCR | Packaged food, no barcode lookup hit | ~85% | No (Tesseract suffices; Qwen-VL helps with edge cases) | 15-25 sec |
| C. Receipt-extension | Restaurant meal | ~80% chains, ~50% local | No | Free (rides existing receipt pipeline) |
| D. Photo + VLM clarify | Someone else's cooking, plate of food | ~60% calories, ~40% sodium | Yes (Phase 2 stretch) | 30-60 sec (clarification dialog) |

**Strategic implication:** maximize paths A, B, C usage; minimize path D dependence. Path D is the sexy demo but the lowest-accuracy path on the macro you care about most (sodium). For BP management, prefer cooking at home (path A) and packaged food you can scan (path B).

---

## 3. Data model

```sql
-- ============================================================
-- food_log: one row per eating event (S2)
-- ============================================================

CREATE TABLE food_log (
    id              SERIAL PRIMARY KEY,
    consumed_at     TIMESTAMPTZ NOT NULL,           -- when the food was actually eaten
    logged_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),  -- when the entry was created
    name            TEXT NOT NULL,                  -- e.g. "Spicy chicken ramen", "Big Mac"
    portion_qty     NUMERIC,                        -- numeric portion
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

-- ============================================================
-- food_cache: nutrition data lookup cache (S0 — not personal)
-- Saves repeated lookups against OpenFoodFacts/USDA
-- ============================================================

CREATE TABLE food_cache (
    cache_key       TEXT PRIMARY KEY,               -- 'barcode:0123456789012' / 'usda:171688' / 'nutritionix:51d2fe3acc9bff111580fafa'
    name            TEXT NOT NULL,
    brand           TEXT,
    serving_grams   NUMERIC,
    nutrition_per_serving JSONB NOT NULL,           -- full macro breakdown
    nutrition_source TEXT NOT NULL,
    source_payload  JSONB,                          -- raw API response
    fetched_at      TIMESTAMPTZ DEFAULT NOW(),
    refreshed_at    TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_food_cache_name ON food_cache USING gin(to_tsvector('english', name));

-- ============================================================
-- food_clarification: ongoing clarification dialogs (S2)
-- Allows multi-turn questions before final write to food_log
-- ============================================================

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

---

## 4. Phase N1 — Local nutrition database mirrors

Both mirrors live on coliNAS, served to Gideon_AI over NFS. No internet roundtrip for the 95% case.

### N1.1 OpenFoodFacts mirror

OpenFoodFacts publishes nightly data dumps. Mirror once, refresh weekly.

```bash
# On coliNAS, in /mnt/data/nutrition/openfoodfacts/
wget https://static.openfoodfacts.org/data/openfoodfacts-mongodbdump.gz
gunzip openfoodfacts-mongodbdump.gz
# Restore into a Mongo container OR convert to Postgres
```

**Recommended approach:** convert to Postgres for query consistency with the rest of the stack.

```bash
# n8n weekly cron:
# 1. wget the JSONL dump (smaller than MongoDB dump)
wget https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz

# 2. Run loader (a small Python script on Gideon_AI):
python3 openfoodfacts_loader.py \
    --input /mnt/coliNAS/nutrition/openfoodfacts-products.jsonl.gz \
    --postgres-uri postgres://gideon@localhost/receipts \
    --table openfoodfacts_products
```

`openfoodfacts_loader.py` parses JSONL, extracts: `code` (barcode), `product_name`, `brands`, `serving_size`, `nutriments` (sodium_100g, energy-kcal_100g, etc.), UPSERTs into a dedicated `openfoodfacts_products` table.

**Storage:** ~40GB on coliNAS. Postgres index on `code` (barcode) is the primary lookup.

**Refresh cadence:** weekly on Sunday 03:00 Pacific. Captures community-contributed updates.

### N1.2 USDA FoodData Central mirror

USDA publishes ZIP dumps quarterly. Mirror at install, refresh quarterly via n8n cron.

```bash
# On coliNAS, in /mnt/data/nutrition/usda/
wget https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_csv_2024-10-31.zip
unzip FoodData_Central_csv_2024-10-31.zip

# n8n quarterly cron:
# 1. Detect latest version from https://fdc.nal.usda.gov/download-datasets
# 2. wget + unzip
# 3. COPY into Postgres
```

USDA dump contains: `food.csv`, `food_nutrient.csv`, `nutrient.csv`, etc. Load into:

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

Lookups: full-text search on description, then nutrient join.

**Storage:** ~2GB.

### N1.3 Nutritionix API (cloud, optional)

Only used as last-resort for chain restaurants where the local mirrors miss. Free tier: 200 queries/day. Paid: $100/mo for production.

API key in Vaultwarden + n8n credentials. Queries are food names (e.g. "Big Mac", "Chipotle burrito bowl"); **not user data, not S2/S3 egress.**

Rate-limit handling: n8n queues with exponential backoff; falls back to "best guess from USDA generic" if quota hits.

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

Every cache miss writes back to `food_cache` so the same lookup is free next time.

---

## 5. Phase N2 — Path A: Mealie cook-time logging

**The highest-accuracy path. Use it whenever you cook at home.**

### N2.1 Mealie nutrition prep

For each recipe in Mealie: set serving count; for each ingredient, link to a generic food in USDA (Mealie has an ingredient-linking feature); Mealie pre-computes per-serving macros automatically once ingredients are linked. One-time investment per recipe; reused every time you cook it. For ingredients Mealie doesn't recognize: manual entry on the ingredient row; Mealie stores it and subsequent recipes inherit.

### N2.2 Cook-event capture

Mealie has webhooks: `Mealie -> Settings -> Webhooks`, Event `meal_planned_cook -> POST https://n8n.thecol.in/webhook/mealie-cook`. Or simpler: HA Companion shortcut "I cooked this" -> opens Mealie picker -> select recipe + portions consumed -> posts to n8n.

### N2.3 n8n workflow

Webhook `mealie-cook` payload `{ recipe_id, recipe_name, servings_consumed, consumed_at }` -> Fetch Mealie recipe via API -> compute portion-scaled nutrition (`per_serving = recipe.nutrition / recipe.servings; actual = per_serving * servings_consumed`) -> Postgres INSERT into food_log with `input_path='mealie'`, `confidence='high'`, `nutrition_source='mealie_computed'`. No clarification needed.

### N2.4 Recipe vs reality

If you ate 1.5 servings or skipped an ingredient, adjust at log time (Companion shortcut accepts a portion multiplier + free-text note). The pre-computed nutrition scales linearly. For leftovers: create a Mealie tag `leftovers/{recipe-id}` or just log again.

---

## 6. Phase N3 — Path B: Barcode + nutrition-label OCR

**For packaged food. Highest single-event accuracy outside Mealie.**

### N3.1 Barcode path

HA Companion shortcut "Log food (barcode)": opens camera -> zbar/zxing scans UPC/EAN-13 -> POSTs barcode to n8n webhook -> Companion shows portion confirmation dialog (default 1 serving from OpenFoodFacts) -> n8n writes to `food_log`. Lookup: `SELECT * FROM openfoodfacts_products WHERE code = $barcode`. On hit, push "Detected: {brand} {name}. 1 serving = {sodium}mg sodium. Log?"; on confirm INSERT. On miss, push "Barcode not found in OFF. Photograph the label?" -> falls through to label OCR (N3.2). **Accuracy:** ~95% when OFF has the product.

### N3.2 Nutrition label OCR path

HA Companion shortcut "Log food (label photo)": photograph the Nutrition Facts panel -> image POSTed to n8n -> Tesseract OCR first (fast, free) -> parse NF format with regex/grammar -> if Tesseract garbage, fall back to Qwen-VL (Phase 2 stretch) -> Open WebUI clarification flow asks 1-2 questions ("Detected 180 cal, 580mg sodium per serving. How many servings did you eat?") -> INSERT.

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

---

## 7. Phase N4 — Path C: Receipt-extension (restaurants)

**Rides the existing receipt pipeline (Phase 4). No new capture surface; bolt-on lookup.**

Existing receipt pipeline extracts line items. After receipt rows land in the `receipts` table, an n8n workflow scans for food-category receipts (`merchant_category IN ('restaurant', 'fast_food')`) via Postgres NOTIFY and triggers nutrition lookup per line item: (1) OpenFoodFacts text search, (2) Nutritionix natural-language query, (3) USDA generic fallback, (4) if all miss, push "Couldn't auto-lookup {item}. Tap to clarify." INSERT with `input_path='receipt'`, `receipt_id=$receipt_id`, confidence per source (`nutritionix_exact_chain`='high', `openfoodfacts_text`='medium', `usda_generic`='low').

**Time-of-meal heuristic:** default `consumed_at` to receipt timestamp + 15 min (restaurant) or = receipt timestamp (takeout). User can override.

**Restaurant chain coverage:** Nutritionix has ~100 major chains (~80% accuracy). Local restaurants: generic category guess (~50% accuracy on sodium); honest via `confidence='low'`. A single receipt becomes multiple `food_log` rows (one per dish), all referencing the same `receipt_id`.

---

## 8. Phase N5 — Path D: Photo + VLM clarify

**For "someone else cooked this" scenarios. Lowest-accuracy path, biggest LLM dependency.** Depends on Qwen-VL (Phase 2 stretch). If VLM isn't built, Path D doesn't exist; fall back to a simple Companion estimation form.

Capture: HA Companion "Log food (dish photo)" -> photograph the plate (optional second angle) -> image(s) POSTed to n8n. VLM extraction: n8n calls LiteLLM -> Qwen-VL with a prompt asking for distinct items, portion estimates, cooking method, visible sauces/oils, returning JSON with `items`, `ambiguities`, `best_clarifying_questions` (max 3). Output goes into `food_clarification.initial_extract`. Clarification dialog: Open WebUI thread with inline image + detected items + up to 3 questions (dropdowns/short text). Clarified payload runs the nutrition lookup chain per N1.4, summing into a single `food_log` row.

**Confidence:** always `confidence='low'` on path D unless the user explicitly upgrades after answering all clarifications. Skip path: dismiss or no answer within 24h -> `status='abandoned'`, no row written; recoverable via "Pending food logs" tile. **Honest stance:** exists for buffets/friends'-dinners/catered lunches; not a primary path. When given a choice, route through A/B/C.

---

## 9. Phase N6 — n8n routing and dispatch

A single n8n "router" workflow receives all incoming food-log requests and dispatches to the path-specific extractor:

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

The rolling 7-day window catches late entries (you log yesterday's dinner the next morning).

---

## 10. Phase N7 — Open WebUI clarification flow

The clarification dialog (paths B-label-OCR, C-receipt-miss, D-photo) is a thin layer over Open WebUI + local Qwen3-14B.

**Three-question cap** (hard). LLM prompted: "You have at most 3 clarifying questions. Choose them to most reduce nutrition estimation error. Prefer questions where the user's answer changes the estimate by >20%. Never ask more than 3." Cap enforced at n8n layer: after 3 turns, force-write. **Question prioritization** (LLM picks 1-3): portion size, cooking method, sauces/dressings, drink, sides. **LLM provider:** local Qwen3-14B only (food data is S2 from the moment the photo lands; LiteLLM pins per §7.2). **Conversation state:** `food_clarification` persists the dialog; abandon-and-resume supported via "Pending food logs" tile.

---

## 11. Phase N8 — Cross-domain queries

The whole point. These justify the pipeline.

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

---

## 12. Phase N9 — MCP wrapper (extension of mcp-biometrics)

Food queries are added to `mcp-biometrics.thecol.in` rather than a separate `mcp-nutrition` subdomain. Rationale: queries are nearly always food × biometric; one MCP is simpler.

New tools on mcp-biometrics: `food_query` (filters + aggregation, S2), `food_search` (fuzzy name match, S2), `nutrition_bp_correlation` (joins BP -> S3, requires `medical:read` + §7.10 per-call grant). `food_query`/`food_search` return S2; `nutrition_bp_correlation` inherits S3.

---

## 13. Phase N10 — Dashboards

Two new Metabase dashboards. **Daily nutrition snapshot** (`/dashboard/nutrition-today`): today's totals vs targets, sodium gauge (default 2300mg, doctor sets), entry timeline, confidence breakdown. **Sodium-focused trend dashboard** (`/dashboard/sodium-bp`): 30-day sodium trend + 7-day rolling avg + doctor target line; sodium × next-morning BP scatter (N8.1); 7-day rolling sodium × BP (N8.2); flagged-BP day inputs; home vs restaurant. Phone view: "Today's nutrition" is mobile-friendly (Pixel Fold inner screen); Companion shortcut on home screen.

---

## 14. Phase N11 — Privacy hardening

- **Data classification:** `food_log` S2; `food_cache` S0; `food_clarification` S2; `openfoodfacts_products`/`usda_food`/`usda_nutrient_value` S0.
- **Network access:** nutrition-DB lookups (OFF mirror = local, USDA mirror = local, Nutritionix = cloud) NOT S2/S3 egress, no per-call grant, logged in `mcp_audit`. Image uploads (paths B/D) stay on Tailnet -> Gideon_AI. Photo storage on coliNAS, LUKS-encrypted.
- **LiteLLM routing:** any LLM call whose context includes `food_log`/`food_clarification` stays on local Qwen3-14B; never escalates. Clarification flow + VLM both local.
- **Retention:** `food_log` indefinite (small, long-term trend value); `food_cache` refresh-on-stale; `food_clarification` 90 days after `completed_at`; mirrors refresh as mirrors.
- **Right-to-delete:** `DELETE FROM food_log; DELETE FROM food_clarification; DELETE FROM food_cache;` (optionally drop public mirror tables).
- **Backup scope:** already covered (`pg_dump receipts` includes the food tables). Public-database mirror tables can be excluded from offsite backup (re-downloadable).

---

## 15. What works, what's fragile

### Works reliably
- OpenFoodFacts barcode lookup (~95% on US grocery packaged foods).
- Mealie cook-time logging (once recipes have nutrition linked).
- Nutrition Facts panel OCR (standard format, Tesseract on good photos).
- Receipt -> chain restaurant nutrition (Nutritionix).
- Cross-domain sodium × BP queries (fast Postgres joins).

### Fragile
- Local restaurant lookup (~50% sodium accuracy; honest via `confidence='low'`).
- Photo + VLM dish recognition (best with simple plates; confused by mixed dishes/sauces).
- Portion estimation from photos (±30% normal; sodium worse).
- OpenFoodFacts data-quality variance (community-maintained; missing fields).
- Nutritionix rate limits (free tier ceiling on heavy restaurant weeks).
- Mealie recipe maintenance (un-linked ingredients -> zero nutrition -> suspiciously low sodium totals).

### Doesn't work / out of scope
- Macro estimation from a single photo without VLM (fall back to manual form).
- Detailed micronutrient tracking (USDA has data; most paths don't surface it).
- Real-time blood glucose response (no CGM; could add Stelo later).

### Estimated build time
| Phase | Effort | Notes |
|---|---|---|
| N1 — Local DB mirrors | 2-3 hours | One-time download + loader script |
| N2 — Path A (Mealie) | 2 hours | Webhook + n8n workflow + initial recipe link-up |
| N3 — Path B (barcode + label) | 3-4 hours | Companion shortcuts + OCR + n8n |
| N4 — Path C (receipt extension) | 1-2 hours | n8n trigger off existing receipts table |
| N5 — Path D (photo + VLM) | 3-4 hours | Only if VLM exists |
| N6 — Routing | 1 hour | Switch logic |
| N7 — Clarification flow | 2 hours | Open WebUI + Qwen3-14B prompting |
| N8 — Cross-domain queries | 1 hour | Mostly query authoring |
| N9 — MCP wrapper extension | 1-2 hours | Add tools to existing mcp-biometrics |
| N10 — Dashboards | 2 hours | Metabase questions |
| N11 — Privacy hardening | 30 min | Verification |
| **Total** | **~18-23 hours** | Or **~14-18 hours skipping Path D** (no VLM) |

### Estimated ongoing cost
- All self-hosted: **$0/month**. Nutritionix free tier covers typical use (~$0 under 200 queries/day; $100/mo only if heavy restaurant use exceeds free tier). Storage: ~42GB on coliNAS for mirrors + ~5KB/day food_log growth. Battery: negligible.

---

## 16. Deployment order

1. **Phase N1 first** — mirrors before any input path can resolve lookups.
2. **Phase N3 (Paths A+B)** — Mealie cook-time + barcode/label are highest-value, lowest-complexity. Ship together as MVP.
3. **Phase N4 (Path C)** — once Phase 4 receipt pipeline is live, small bolt-on.
4. **Phase N5 (Path D)** — only after VLM (Phase 2 stretch). Skip if VLM never built.
5. **Phase N6 (routing)** ships incrementally with each path.
6. **Phase N7 (clarification)** ships with Paths B-label-OCR and D.
7. **Phase N8 (queries)** — once 2-4 weeks of data.
8. **Phase N9 (MCP)** — once `food_log` has a few hundred rows.
9. **Phase N10 (dashboards)** — alongside queries.
10. **Phase N11 (privacy)** — verify throughout, formal pass at the end.

**Critical-path shortcut for hypertension management:** Phases N1 + N2 + N3 = ~7-9 hours = sodium tracking via Mealie + barcode/label live within a weekend. Path C bolts on after Phase 4 receipts. Path D and VLM are optional polish.

---

*Last built: 2026-05-21. Companion to thecolinsourceoftruth.md, biometrics-integration-playbook.md, receipt-workflow-playbook.md. v1.0 — initial; written in response to BP diagnosis.*
