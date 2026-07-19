# Receipt Ingestion + Analytics Workflow

Companion to `thecolinsourceoftruth.md`. Builds a unified pipeline that captures every receipt that touches your email or Adobe Document Cloud, stores structured data in Postgres + original PDFs in Paperless-ngx, and exposes it all to `ai.thecol.in` plus your reporting tools of choice.

**Status:** Spec ready. Deploy after Phase 4 (Productivity) — depends on Paperless-ngx, n8n, and the AI brain being live.

---

## Table of contents

1. Architecture overview
2. Data model
3. Phase A — Adobe Document Cloud one-time migration
4. Phase B — Uber + Venmo historical bulk import
5. Phase C — Gmail receipt monitor (ongoing)
6. Phase D — Database, dashboards, and exports
7. Phase E — AI brain integration (MCP wrapper)
8. Phase F — Maintenance, failure modes, and the Fixer agent loop
9. Phase G — Bank + credit card integration (BoA, Amex personal, Amex work, Chase United)
10. Honest assessment: what works, what's fragile

---

## 1. Architecture overview

```
   Adobe Document Cloud (one-time): Acrobat desktop sync -> rsync -> coliNAS -> /Paperless-Inbox/
   Uber privacy.uber.com (CSV+JSON, periodic): Python import script ->
   Venmo privacy data request (CSV/JSON): Python import script ->
                Postgres
              +----------------------------------+
              |  receipts          (line-item)   |
              |  transactions      (bank/card)   |
              |  accounts          (BoA/Amex/Ch) |
              |  transaction_receipts (matched)  |
              +----------------------------------+
   Gmail (live): n8n IMAP trigger -> Switch by sender -> parser
     - Vendor receipts (Uber, Amazon, Venmo,...) -> receipts table
     - Bank/card alerts (BoA, Amex x2, Chase) -> transactions table
   Scanned/photographed receipts: Pixel 10 Fold camera -> Seafile auto-upload ->
     /Paperless-Inbox/ -> Paperless OCR -> n8n watches docs tagged 'receipt' ->
     Haiku extracts structured JSON from OCR text -> receipts table (paperless_doc_id linked)
   Matching engine (n8n, nightly + on-demand): for each unmatched transaction:
     1. Exact: amount + date + merchant_clean
     2. Fuzzy: amount + +/-2d + merchant_trgm > 0.7
     3. Window: amount + +/-3d (low confidence)
     4. LLM tiebreaker: Haiku picks among candidates
     -> transaction_receipts (with match_confidence) -> ntfy on new matches; weekly orphan digest
   Outputs: Metabase (self-hosted dashboards) / Google Sheets (n8n sync, opt-in; NEVER work card) / CSV-XLSX (n8n webhook)
     -> MCP wrapper (Cloudflare Worker) -> ai.thecol.in / Claude Desktop
   "Show me Amex transactions with no matched receipt"
   "Find the receipt for that $87 Amazon charge"
   "How much did I spend on Uber Eats in Q3?"
```

**Components added to existing stack:**

- Postgres 16 (Docker on Gideon_AI) — new dependency
- Metabase (Docker on Gideon_AI) — new, optional but recommended
- n8n workflows (~10 flows total: receipts, bank alerts, scanned ingest, matching engine)
- Paperless-ngx tags + correspondents schema (extension)
- New MCP wrapper: `mcp-receipts.thecol.in` (covers transactions + matching)

**Already in stack, reused:**

- n8n, Paperless-ngx, LiteLLM, Haiku 4.5 API, ntfy, Cloudflare Workers, Obsidian (for parser docs), Restic (Postgres backup target), Seafile (auto-upload from phone camera)

**Explicit non-dependencies:**

- No SimpleFIN, Plaid, MX, or any aggregator — bank data comes from email alerts only
- No new SaaS subscriptions
- No bank credentials stored anywhere in the stack

---

## 2. Data model

### Postgres schema

```sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS pg_trgm;  -- fuzzy text search

CREATE TABLE receipts (
    id              SERIAL PRIMARY KEY,
    vendor          TEXT NOT NULL,
    vendor_category TEXT,                  -- rideshare, food_delivery, dining,
                                           -- retail, travel, software, utility, other
    transaction_date TIMESTAMPTZ NOT NULL,
    amount          NUMERIC(10,2) NOT NULL,
    currency        TEXT DEFAULT 'USD',
    description     TEXT,                  -- short human-readable summary

    -- Email source
    email_message_id TEXT UNIQUE,          -- Gmail Message-ID; prevents dupes
    raw_subject     TEXT,
    raw_from        TEXT,
    received_at     TIMESTAMPTZ,

    -- Vendor-specific structured payload
    metadata        JSONB,

    -- Cross-references
    paperless_doc_id INT,                  -- link to PDF in Paperless

    -- Tagging
    business_trip   TEXT,                  -- e.g. "berlin-2024-11"; NULL = personal
    reimbursable    BOOLEAN DEFAULT FALSE,
    tax_deductible  BOOLEAN DEFAULT FALSE,

    -- Direction + counterparty (mainly for P2P like Venmo)
    direction       TEXT DEFAULT 'outgoing'
                    CHECK (direction IN ('outgoing', 'incoming', 'merchant')),
    counterparty    TEXT,                  -- friend or merchant display name
    counterparty_handle TEXT,               -- @venmo-username, etc

    -- Provenance
    parser_version  TEXT NOT NULL,         -- "uber-v3", "haiku-fallback-v1", etc
    parser_confidence NUMERIC(3,2),        -- 0.0-1.0; LLM-extracted < regex
    needs_review    BOOLEAN DEFAULT FALSE,

    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_receipts_date ON receipts(transaction_date DESC);
CREATE INDEX idx_receipts_vendor ON receipts(vendor);
CREATE INDEX idx_receipts_category ON receipts(vendor_category);
CREATE INDEX idx_receipts_trip ON receipts(business_trip) WHERE business_trip IS NOT NULL;
CREATE INDEX idx_receipts_direction ON receipts(direction);
CREATE INDEX idx_receipts_counterparty ON receipts(counterparty) WHERE counterparty IS NOT NULL;
CREATE INDEX idx_receipts_metadata ON receipts USING GIN (metadata);
CREATE INDEX idx_receipts_description_trgm ON receipts USING GIN (description gin_trgm_ops);

-- ============================================================
-- Accounts: each card or bank account that emits transactions
-- ============================================================

CREATE TABLE accounts (
    id              SERIAL PRIMARY KEY,
    name            TEXT NOT NULL UNIQUE,    -- "Amex Personal", "Chase United", "BoA Checking"
    institution     TEXT NOT NULL,           -- "American Express", "Chase", "Bank of America"
    account_type    TEXT NOT NULL CHECK (account_type IN ('checking', 'savings', 'credit_card')),
    last4           TEXT,                    -- card last 4 for matching alerts
    is_work         BOOLEAN DEFAULT FALSE,   -- isolates work card from personal exports
    is_active       BOOLEAN DEFAULT TRUE,
    alert_sender    TEXT[],                  -- ['onlinebanking@ealerts.bankofamerica.com', ...]
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Seed your accounts
INSERT INTO accounts (name, institution, account_type, last4, is_work, alert_sender) VALUES
    ('BoA Checking', 'Bank of America', 'checking', '1234',
     FALSE, ARRAY['onlinebanking@ealerts.bankofamerica.com']),
    ('BoA Credit', 'Bank of America', 'credit_card', '5678',
     FALSE, ARRAY['onlinebanking@ealerts.bankofamerica.com']),
    ('Amex Personal', 'American Express', 'credit_card', '1001',
     FALSE, ARRAY['AmericanExpress@welcome.americanexpress.com',
                  'notification@member.americanexpress.com']),
    ('Amex Work', 'American Express', 'credit_card', '2002',
     TRUE, ARRAY['AmericanExpress@welcome.americanexpress.com',
                 'notification@member.americanexpress.com']),
    ('Chase United', 'Chase', 'credit_card', '3003',
     FALSE, ARRAY['no.reply.alerts@chase.com']);

-- ============================================================
-- Transactions: bank/card-level events from email alerts
-- ============================================================

CREATE TABLE transactions (
    id              SERIAL PRIMARY KEY,
    account_id      INT NOT NULL REFERENCES accounts(id),
    transaction_date DATE NOT NULL,           -- when charge occurred
    posted_date     DATE,                     -- when it posted to account (may differ)
    amount          NUMERIC(10,2) NOT NULL,   -- positive = debit/charge, negative = credit/refund
    currency        TEXT DEFAULT 'USD',

    -- Merchant info (banks send messy strings)
    merchant_raw    TEXT NOT NULL,            -- "AMZN MKTP US*1A2B3C"
    merchant_clean  TEXT,                     -- "Amazon" (after normalization)
    merchant_category TEXT,                   -- normalized category guess

    -- Source tracking
    source          TEXT NOT NULL DEFAULT 'email_alert'
                    CHECK (source IN ('email_alert', 'csv_import', 'manual')),
    email_message_id TEXT UNIQUE,             -- dedup key for email-sourced
    raw_subject     TEXT,
    raw_body_excerpt TEXT,

    -- Status
    pending         BOOLEAN DEFAULT FALSE,    -- pre-auth that may settle differently
    settled_to_transaction_id INT REFERENCES transactions(id),  -- link pre-auth -> final

    -- Provenance
    parser_version  TEXT NOT NULL,
    parser_confidence NUMERIC(3,2),
    needs_review    BOOLEAN DEFAULT FALSE,

    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_txn_date ON transactions(transaction_date DESC);
CREATE INDEX idx_txn_account ON transactions(account_id);
CREATE INDEX idx_txn_amount ON transactions(amount);
CREATE INDEX idx_txn_merchant_clean ON transactions(merchant_clean);
CREATE INDEX idx_txn_merchant_raw_trgm ON transactions USING GIN (merchant_raw gin_trgm_ops);
CREATE INDEX idx_txn_unmatched ON transactions(transaction_date DESC)
    WHERE NOT EXISTS (
        SELECT 1 FROM transaction_receipts tr WHERE tr.transaction_id = transactions.id
    );

-- ============================================================
-- Matching layer: transactions <-> receipts (many-to-many)
-- ============================================================

CREATE TABLE transaction_receipts (
    transaction_id  INT REFERENCES transactions(id) ON DELETE CASCADE,
    receipt_id      INT REFERENCES receipts(id) ON DELETE CASCADE,
    match_method    TEXT NOT NULL
                    CHECK (match_method IN ('exact', 'fuzzy', 'window', 'llm', 'manual')),
    match_confidence NUMERIC(3,2) NOT NULL,   -- 0.0-1.0
    matched_at      TIMESTAMPTZ DEFAULT NOW(),
    matched_by      TEXT,                     -- 'auto' or username
    notes           TEXT,
    PRIMARY KEY (transaction_id, receipt_id)
);

CREATE INDEX idx_tr_confidence ON transaction_receipts(match_confidence);

-- ============================================================
-- Merchant normalization rules (grows over time)
-- ============================================================

CREATE TABLE merchant_rules (
    id              SERIAL PRIMARY KEY,
    pattern         TEXT NOT NULL,            -- regex pattern to match merchant_raw
    pattern_type    TEXT DEFAULT 'regex'
                    CHECK (pattern_type IN ('regex', 'prefix', 'exact', 'contains')),
    merchant_clean  TEXT NOT NULL,            -- normalized name to assign
    category        TEXT,                     -- category to apply
    priority        INT DEFAULT 100,          -- lower = checked first
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (pattern, pattern_type)
);

-- Seed common rules
INSERT INTO merchant_rules (pattern, pattern_type, merchant_clean, category, priority) VALUES
    ('^AMZN MKTP', 'regex', 'Amazon', 'retail', 10),
    ('^AMAZON\.COM', 'regex', 'Amazon', 'retail', 10),
    ('^TST\*', 'regex', NULL, 'dining', 50),       -- Toast POS, vendor in suffix
    ('^SQ \*', 'regex', NULL, 'retail', 50),       -- Square, vendor in suffix
    ('^UBER\s*TRIP', 'regex', 'Uber', 'rideshare', 10),
    ('^UBER\s*EATS', 'regex', 'Uber Eats', 'food_delivery', 10),
    ('^DOORDASH', 'regex', 'DoorDash', 'food_delivery', 10),
    ('^WHOLEFDS', 'regex', 'Whole Foods', 'groceries', 10),
    ('^TRADER JOE', 'regex', 'Trader Joe''s', 'groceries', 10),
    ('^NETFLIX', 'regex', 'Netflix', 'subscription', 10),
    ('^SPOTIFY', 'regex', 'Spotify', 'subscription', 10);
-- Add more as you observe new patterns
```

### Vendor metadata schemas (JSONB convention)

```jsonc
// Uber ride
{
  "type": "uber_ride",
  "pickup": "SFO Terminal 2",
  "dropoff": "Hotel Nikko, San Francisco",
  "pickup_at": "2024-11-04T18:23:00-08:00",
  "dropoff_at": "2024-11-04T18:51:00-08:00",
  "distance_miles": 14.2,
  "duration_min": 28,
  "vehicle_type": "UberX",
  "driver_first_name": "Chen",
  "surge_multiplier": 1.0,
  "subtotal": 38.42,
  "tip": 7.00,
  "total": 45.42
}

// Uber Eats order
{
  "type": "uber_eats",
  "restaurant": "Ippudo Ramen",
  "restaurant_address": "65 4th Ave, New York, NY",
  "items": [
    {"name": "Akamaru Modern Ramen", "qty": 1, "price": 18.00},
    {"name": "Pork Buns", "qty": 2, "price": 9.50}
  ],
  "subtotal": 37.00,
  "delivery_fee": 4.99,
  "service_fee": 5.55,
  "tax": 3.43,
  "tip": 8.00,
  "total": 58.97
}

// Amazon order
{
  "type": "amazon_order",
  "order_id": "112-1234567-7654321",
  "items": [
    {"name": "Seagate Exos X20 20TB", "qty": 1, "price": 285.99, "asin": "B09X..."}
  ],
  "shipping": 0.00,
  "tax": 25.74,
  "total": 311.73
}

// Venmo P2P payment (you sent)
{
  "type": "venmo_p2p",
  "direction": "outgoing",
  "counterparty_display": "Sarah Chen",
  "counterparty_handle": "@sarah-chen",
  "note": "Tuesday dinner",
  "funding_source": "Venmo balance",
  "audience": "private",
  "venmo_transaction_id": "4123456789012345678"
}

// Venmo P2P payment (you received)
{
  "type": "venmo_p2p",
  "direction": "incoming",
  "counterparty_display": "Mike Torres",
  "counterparty_handle": "@miketorres",
  "note": "concert tickets",
  "venmo_transaction_id": "4123456789012345679"
}

// Venmo merchant payment (Venmo Card or Pay with Venmo)
{
  "type": "venmo_merchant",
  "direction": "merchant",
  "merchant_name": "BLUE BOTTLE COFFEE",
  "merchant_category": "Coffee Shops",
  "card_last4": "1234",
  "venmo_transaction_id": "4123456789012345680"
}
```

### Paperless-ngx tag scheme

Create these tags up front so n8n can apply them on ingest:

| Tag | Color | Auto-applied when |
|---|---|---|
| `receipt` | green | Always, for anything from this pipeline |
| `receipt-uber-ride` | blue | Uber ride parser succeeded |
| `receipt-uber-eats` | blue | Uber Eats parser succeeded |
| `receipt-amazon` | orange | Amazon parser succeeded |
| `receipt-doordash` | red | DoorDash parser |
| `receipt-venmo-p2p` | teal | Venmo person-to-person payment |
| `receipt-venmo-merchant` | teal | Venmo Card or Pay with Venmo |
| `receipt-airline` | purple | Airline confirmation parser |
| `receipt-hotel` | purple | Hotel confirmation parser |
| `receipt-software` | gray | SaaS/subscription receipts |
| `receipt-needs-review` | yellow | Parser failed or low confidence |
| `business-trip-XXX` | cyan | Manually applied per trip |

Correspondents: one per vendor (`Uber`, `Amazon`, `DoorDash`, `Delta Airlines`, etc).

---

## 3. Phase A — Adobe Document Cloud one-time migration

**Goal:** Get years of archived receipts out of Adobe and into Paperless. One-time effort, no ongoing dependency.

### A.1 Bulk extraction (manual, ~1 evening)

Adobe has no useful API for personal users. The blessed bulk path is Acrobat desktop sync.

1. Install Adobe Acrobat (desktop) on Gideon_AI XFCE session OR your Mac. Sign in.
2. Settings -> Files -> enable "Sync Document Cloud files to this computer"
3. Wait for full sync to complete. Default location: `~/Documents/Adobe/Document Cloud/`
4. Verify completeness: count files in Adobe web UI vs local folder. They should match.
5. From Gideon_AI (or rsync from Mac -> Gideon_AI):
   ```bash
   rsync -avh --progress \
     ~/Documents/Adobe/Document\ Cloud/ \
     /mnt/storage/seafile-data/Paperless-Inbox/adobe-migration/
   ```

### A.2 Paperless ingestion + bulk tagging

Paperless will OCR (or skip if already OCR'd) and ingest each file. Out of the box it won't know these are receipts. After ingestion completes, bulk-apply the `receipt` tag and trigger Paperless's auto-classifier training:

```bash
# Inside paperless-ngx container
docker exec -it paperless-ngx \
  python manage.py document_retagger --tags --use-first
```

Then in the Paperless UI, manually tag ~50 representative receipts with their vendor and trip context. Paperless's auto-classifier trains on these and auto-tags the rest.

### A.3 Backfill into Postgres (optional)

```python
# scripts/adobe_backfill.py
# Iterates Paperless docs tagged 'receipt' with no Postgres row,
# sends each PDF text to Haiku for structured extraction,
# inserts into receipts table.
# Cost estimate: ~$0.001 per receipt. 2000 receipts = $2.
```

### A.4 Cancel Adobe (optional)

After verification, cancel Document Cloud and save ~$15/month. New receipts flow through Gmail anyway.

---

## 4. Phase B — Historical bulk imports (Uber + Venmo)

**Goal:** Import every Uber ride, Uber Eats order, and Venmo transaction ever, in one shot. Both follow the same pattern: official privacy data request -> CSV/JSON dump -> Python importer.

### B.1 Uber: submit privacy data request

1. Browse to https://privacy.uber.com (must be signed in)
2. "Request your data" -> "Download your data"
3. Confirm via email + 2FA
4. Wait. Delivery is typically 24-72 hours.
5. Download the ZIP when ready. Contains CSVs for trips, Eats orders, payments, etc.

### B.2 Uber: process the export

Place the ZIP in `/mnt/storage/seafile-data/uber-export/`. Run the importer:

```python
# scripts/uber_import.py
import csv, json, psycopg2
from datetime import datetime
from pathlib import Path

conn = psycopg2.connect("postgresql://receipts:PASS@localhost/receipts")
cur = conn.cursor()

# Trips CSV
with open("rides_data.csv") as f:
    reader = csv.DictReader(f)
    for row in reader:
        if row["Trip or Order Status"] != "COMPLETED":
            continue
        cur.execute("""
            INSERT INTO receipts (vendor, vendor_category, transaction_date,
                amount, currency, description, metadata, parser_version,
                parser_confidence)
            VALUES (%s, %s, %s, %s, %s, %s, %s::jsonb, %s, %s)
            ON CONFLICT (email_message_id) DO NOTHING
        """, (
            "Uber",
            "rideshare",
            row["Begin Trip Time"],
            float(row["Fare Amount"]),
            row["Fare Currency"],
            f"{row['Begin Trip Address']} -> {row['Dropoff Address']}",
            json.dumps({
                "type": "uber_ride",
                "pickup": row["Begin Trip Address"],
                "dropoff": row["Dropoff Address"],
                "city": row["City"],
                "distance_miles": float(row["Distance (miles)"] or 0),
                "duration_min": (
                    datetime.fromisoformat(row["Dropoff Time"])
                    - datetime.fromisoformat(row["Begin Trip Time"])
                ).total_seconds() / 60,
                "vehicle_type": row["Product Type"],
            }),
            "uber-bulk-import-v1",
            1.0,
        ))

# Eats CSV — similar pattern, different fields
# ...

conn.commit()
```

### B.3 Uber: schedule re-requests

Add a calendar reminder every 6 months: re-submit the privacy request, run the importer in `--update-only` mode (skips existing rows by transaction_date + amount fingerprint, inserts new ones).

### B.4 Venmo: submit privacy data request

1. Browse to https://venmo.com -> sign in
2. Settings -> Privacy -> "Request Your Data"
3. Check **Transaction History** in the data type list
4. Choose CSV or JSON (JSON has more fields; pick that)
5. Submit, wait for email notification (typically 24-72 hours)
6. Download the ZIP, save to `/mnt/storage/seafile-data/venmo-export/`

The export covers your full account history — no time limit.

### B.5 Venmo: process the export

```python
# scripts/venmo_import.py
import json, psycopg2
from pathlib import Path

conn = psycopg2.connect("postgresql://receipts:PASS@localhost/receipts")
cur = conn.cursor()

with open("venmo_transaction_history.json") as f:
    data = json.load(f)

for txn in data["transactions"]:
    actor_is_me = txn["actor"]["id"] == MY_VENMO_USER_ID
    txn_type = txn.get("type", "payment")  # payment, transfer, charge, etc

    if txn_type == "payment":
        if actor_is_me:
            direction = "outgoing"
            counterparty = txn["target"]["user"]["display_name"]
            counterparty_handle = "@" + txn["target"]["user"]["username"]
            amount = abs(float(txn["amount"]))
        else:
            direction = "incoming"
            counterparty = txn["actor"]["display_name"]
            counterparty_handle = "@" + txn["actor"]["username"]
            amount = abs(float(txn["amount"]))
        sub_type = "venmo_p2p"
        category = "p2p_transfer"
    elif txn_type == "merchant_payment":
        direction = "merchant"
        counterparty = txn["merchant"]["name"]
        counterparty_handle = None
        amount = abs(float(txn["amount"]))
        sub_type = "venmo_merchant"
        category = map_merchant_category(txn["merchant"].get("category"))
    else:
        continue  # skip transfers to/from bank, top-ups, etc

    cur.execute("""
        INSERT INTO receipts (
            vendor, vendor_category, transaction_date, amount, currency,
            description, direction, counterparty, counterparty_handle,
            metadata, parser_version, parser_confidence
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s::jsonb, %s, %s)
        ON CONFLICT (email_message_id) DO NOTHING
    """, (
        "Venmo", category, txn["date_completed"], amount, "USD",
        txn.get("note", "")[:200], direction, counterparty, counterparty_handle,
        json.dumps({
            "type": sub_type,
            "venmo_transaction_id": txn["id"],
            "note": txn.get("note"),
            "audience": txn.get("audience"),
            "funding_source": txn.get("funding_source", {}).get("display_name"),
            **({"merchant_category": txn["merchant"]["category"]}
               if sub_type == "venmo_merchant" else {}),
        }),
        "venmo-bulk-import-v1", 1.0,
    ))

conn.commit()
```

### B.6 Venmo: schedule re-requests

Same 6-month cadence as Uber. Same `--update-only` mode (uses `metadata->>'venmo_transaction_id'` as the dedup key).

### B.7 Important: P2P transactions are not always expenses

A Venmo payment to a friend for a shared dinner is not the same as buying something. After import, spend an evening reviewing and tagging:

```sql
-- tag P2P payments that are reimbursements (not expenses)
UPDATE receipts SET tax_deductible = false, vendor_category = 'p2p_transfer'
WHERE vendor = 'Venmo' AND metadata->>'type' = 'venmo_p2p';

-- incoming P2P from a roommate is rent reimbursement, not income
UPDATE receipts SET vendor_category = 'rent_reimbursement'
WHERE vendor = 'Venmo' AND direction = 'incoming' AND counterparty_handle = '@roommate-handle';
```

Build rules for frequent counterparties — Metabase or `ai.thecol.in` can help spot patterns.

---

## 5. Phase C — Gmail receipt monitor (ongoing, the core flow)

**Goal:** Every new receipt that hits your Gmail gets parsed and stored within 60 seconds, automatically, forever.

### C.1 Gmail setup

Label structure: `Receipts/Auto-parsed/`, `Receipts/Needs-review/`, `Receipts/Imported/`. Gmail filters auto-label incoming mail from noreply@uber.com, uber.us@uber.com, noreply@ubereats.com, auto-confirm@amazon.com, shipment-tracking@amazon.com, no-reply@doordash.com, venmo@venmo.com, notify@venmo.com, receipts@stripe.com, plus subject contains receipt/invoice/order confirmation -> label Receipts. Run a one-time historical scan to apply the label retroactively.

### C.2 Google Cloud OAuth setup

1. Google Cloud Console -> new project "thecol-homelab"
2. APIs & Services -> Enable Gmail API
3. OAuth consent screen -> External, Testing -> add yourself as test user
4. Credentials -> OAuth client ID -> Web application
5. Authorized redirect URI: `https://n8n.thecol.in/rest/oauth2-credential/callback`
6. Save client ID + secret in n8n credential store

Test users in External/Testing get 7-day token expiry — re-auth weekly OR submit for OAuth verification.

### C.3 The n8n workflow (high-level)

Gmail Trigger (poll every 1 min, label Receipts, not yet Imported) -> Switch by sender domain (uber.com/ubereats.com/amazon.com/doordash.com/venmo.com/stripe.com/airline domains/default->LLM fallback) -> Validate parser output (amount>0, valid date, vendor present; valid + confidence>=0.85 continue, else Move to Needs-review + ntfy Tier 2 + stop) -> Postgres INSERT (ON CONFLICT email_message_id DO NOTHING) -> Save to Paperless (POST body + attachments to consume folder, apply tags) -> Update Postgres row with paperless_doc_id -> Move Gmail to Imported -> optional Google Sheets sync.

### C.4 Vendor parser pattern (Uber example)

Each parser is an n8n Code node.

```javascript
// Uber Ride Parser - n8n Code node
const $body = $input.first().json.text || $input.first().json.html;
const totalMatch = $body.match(/Total\s*\$?([\d,]+\.\d{2})/);
const dateMatch = $body.match(/(\w+ \d{1,2}, \d{4})/);
const pickupMatch = $body.match(/Pickup[\s\S]*?(\d{1,2}:\d{2} (?:AM|PM))[\s\S]*?\n([^\n]+)/);
const dropoffMatch = $body.match(/Dropoff[\s\S]*?(\d{1,2}:\d{2} (?:AM|PM))[\s\S]*?\n([^\n]+)/);
const distanceMatch = $body.match(/([\d.]+)\s*miles?/i);

if (!totalMatch || !dateMatch) {
  return [{ json: { parser_version: "uber-v3", parser_confidence: 0.0, needs_review: true, reason: "missing total or date" } }];
}

return [{
  json: {
    vendor: "Uber", vendor_category: "rideshare",
    transaction_date: new Date(dateMatch[1]).toISOString(),
    amount: parseFloat(totalMatch[1].replace(",", "")),
    currency: "USD",
    description: `${pickupMatch?.[2] || "?"} -> ${dropoffMatch?.[2] || "?"}`,
    metadata: { type: "uber_ride", pickup: pickupMatch?.[2], pickup_time: pickupMatch?.[1],
      dropoff: dropoffMatch?.[2], dropoff_time: dropoffMatch?.[1],
      distance_miles: distanceMatch ? parseFloat(distanceMatch[1]) : null },
    parser_version: "uber-v3", parser_confidence: 0.95, needs_review: false,
  },
}];
```

Keep parsers under version control in the Obsidian Git repo at `homelab/n8n-parsers/`.

**Venmo parser** routes to one of three sub-parsers by subject line ("You paid X $N" -> outgoing P2P; "X paid you $N" -> incoming P2P; "Venmo [Card] payment" -> merchant). Handle + note pulled from body; `vendor_category='p2p_transfer'` default for P2P keeps these out of spending rollups by default (recategorize recurring counterparties per B.7).

### C.5 LLM fallback parser

For unknown senders / low-confidence: n8n HTTP Request to LiteLLM, model `claude-haiku-4-5`, prompt asks for strict JSON (vendor, vendor_category enum, transaction_date ISO, amount, currency, description<=100 chars, metadata, confidence 0-1; `{"not_a_receipt": true}` if not a receipt). Set `parser_version="haiku-fallback-v1"`, cap `parser_confidence` at 0.85 (always < regex so regex wins ties). Cost ~$0.0005/fallback; ~$0.10/mo at 200 fallbacks.

### C.6 Paperless ingestion from n8n

n8n saves full `.eml` (preserves attached PDFs) to `/mnt/storage/seafile-data/Paperless-Inbox/{vendor}-{date}-{hash}.eml`. Paperless picks up within 30s. Apply tags via `PATCH /api/documents/{id}/` with tags + correspondent + title.

---

## 6. Phase D — Database, dashboards, exports

### D.1 Postgres deployment

```yaml
# docker-compose.yml addition
services:
  postgres-receipts:
    image: postgres:16
    container_name: postgres-receipts
    restart: unless-stopped
    environment:
      POSTGRES_DB: receipts
      POSTGRES_USER: receipts
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_pw
    volumes:
      - /mnt/local-fast/postgres-receipts:/var/lib/postgresql/data
    ports:
      - "127.0.0.1:5432:5432"  # localhost only; Tailscale for remote
    secrets:
      - postgres_pw
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U receipts"]
      interval: 10s
```

Postgres data on Gideon_AI's local NVMe, NOT NFS (same rule as Plex/Sonarr DBs). Add to Restic: nightly `pg_dump receipts | restic backup --stdin`.

### D.2 Metabase deployment (recommended default)

```yaml
  metabase:
    image: metabase/metabase:latest
    container_name: metabase
    restart: unless-stopped
    ports:
      - "127.0.0.1:3001:3000"  # behind Caddy + Cloudflare Access
    environment:
      MB_DB_TYPE: postgres
      MB_DB_HOST: postgres-receipts
      MB_DB_DBNAME: metabase  # separate DB from receipts
      MB_DB_USER: metabase
      MB_DB_PASS_FILE: /run/secrets/metabase_pw
    secrets:
      - metabase_pw
    depends_on:
      - postgres-receipts
```

Subdomain `metabase.thecol.in`, gated by Cloudflare Access. Dashboards: monthly spend by category, vendor leaderboard, Uber rides over time, Uber Eats restaurants, business trip rollup, recurring subscriptions detector, Venmo netflow, top Venmo counterparties, card spend by account, match status overview, unmatched transactions queue, work card dashboard (separate, gated).

### D.3 Google Sheets sync (opt-in)

n8n cron every 5 min: `SELECT * FROM receipts WHERE updated_at > last_sync` -> append/update rows in Google Sheet (one tab per year). **Privacy tradeoff:** every receipt is now in Google's cloud. Make it opt-in per category — e.g. only `business_trip = true` rows sync.

### D.4 LibreOffice / CSV / XLSX export

n8n webhook: `GET https://exports.thecol.in/receipts.xlsx?from=...&to=...&trip=...` behind Cloudflare Access; n8n Spreadsheet File node produces XLSX directly.

### D.5 Direct Postgres access (the power user path)

DBeaver or psql over Tailscale. Example queries:

```sql
-- "What did I spend on the Berlin trip?"
SELECT vendor_category, COUNT(*), SUM(amount) FROM receipts
WHERE business_trip = 'berlin-2024-11' GROUP BY vendor_category ORDER BY SUM(amount) DESC;

-- "Venmo netflow per month — am I a net giver or receiver?"
SELECT DATE_TRUNC('month', transaction_date) AS month,
  SUM(CASE WHEN direction = 'incoming' THEN amount ELSE 0 END) AS received,
  SUM(CASE WHEN direction = 'outgoing' THEN amount ELSE 0 END) AS sent,
  SUM(CASE WHEN direction = 'incoming' THEN amount WHEN direction = 'outgoing' THEN -amount END) AS net
FROM receipts WHERE vendor = 'Venmo' AND metadata->>'type' = 'venmo_p2p'
GROUP BY month ORDER BY month DESC;

-- "Find the $87.42 charge — which card and when?"
SELECT a.name AS account, t.transaction_date, t.merchant_clean, t.merchant_raw, t.amount
FROM transactions t JOIN accounts a ON a.id = t.account_id
WHERE t.amount = 87.42 ORDER BY t.transaction_date DESC LIMIT 5;

-- "Amex Personal transactions over $50 with no receipt this month"
SELECT t.transaction_date, t.merchant_clean, t.amount, t.id AS transaction_id
FROM transactions t JOIN accounts a ON a.id = t.account_id
LEFT JOIN transaction_receipts tr ON tr.transaction_id = t.id
WHERE a.name = 'Amex Personal' AND t.transaction_date >= DATE_TRUNC('month', NOW())
  AND t.amount > 50 AND tr.transaction_id IS NULL ORDER BY t.amount DESC;

-- "What did I buy on that $312 Amazon charge?" (joined view)
SELECT t.transaction_date, t.amount, a.name AS card,
  r.metadata->'items' AS line_items, r.metadata->>'order_id' AS order_id
FROM transactions t JOIN accounts a ON a.id = t.account_id
JOIN transaction_receipts tr ON tr.transaction_id = t.id
JOIN receipts r ON r.id = tr.receipt_id
WHERE t.merchant_clean = 'Amazon' AND t.amount = 311.73;
```

---

## 7. Phase E — AI brain integration (MCP wrapper)

Cloudflare Worker exposing Postgres + Paperless as an MCP server at `mcp-receipts.thecol.in`, gated by Cloudflare Access with `receipts:read` scope (per source-of-truth §7.3).

### E.0 Worker auth + scope + data-class tagging (per §7.2 + §7.3)

Receipts are class **S3** (sensitive financial/behavioral).

```typescript
// mcp-receipts worker
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('receipts:read')) return new Response('receipts:read scope required', { status: 403 });
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') return new Response('lockdown active', { status: 503 });
    const response = await handleMCP(request, env);
    const newHeaders = new Headers(response.headers);
    newHeaders.set('x-data-class', 'S3');
    return new Response(response.body, { status: response.status, headers: newHeaders });
  }
};
```

Tailnet + personal-device-via-CF auto-grant `receipts:read`; work laptop default-denies (upgrade via `scope-grant.thecol.in` from a Tailnet device). `x-data-class: S3` pins any conversation touching receipts to local Qwen3-14B — receipts never escalate to Anthropic. See messaging M7.4.1 for the routing hook.

### E.1 MCP tools to expose

`query_receipts`, `find_receipt`, `get_receipt_pdf`, `spending_summary`, `detect_subscriptions`, `venmo_netflow`, `query_transactions` (defaults `include_work: false`), `find_transaction`, `match_status`, `manual_match`, `tag_business_trip`. (Full input schemas in the project doc.)

### E.2 Example queries after deploy

"How much on Uber Eats this year by month?" / "Find the receipt for the laptop stand" / "Berlin trip total?" / "Recurring subscriptions over $10/mo" / "Who do I Venmo most, net giving or receiving?" / "Amex Personal over $100 this month with no matched receipt" / "Find the $87.42 charge — which card?" / "What did I buy on that $312 Amazon charge?" / "Reconciliation: every Berlin trip transaction with linked receipt, export XLSX".

---

## 8. Phase F — Maintenance, failure modes, Fixer integration

### F.1 The single biggest failure mode

Vendors change email templates. Safety net: parse failures flow to `Receipts/Needs-review` + `receipt-needs-review` Paperless tag. Weekly review:

```sql
SELECT vendor, COUNT(*), MAX(received_at) AS last_seen
FROM receipts WHERE needs_review = true GROUP BY vendor ORDER BY COUNT(*) DESC;
```

### F.2 Fixer agent integration

Fixer allowlist (Tier B — propose, wait): when `receipt-needs-review` count for a single vendor exceeds 5 in 24h, fetch a sample failed email + current parser code, propose a regex patch as a diff for human review. Do not auto-apply.

### F.3 Notifications

Postgres conn lost -> Tier 1; n8n failed >3x/1h -> Tier 1; single parse failure -> Tier 3; >10 needs-review/24h -> Tier 2; new unknown vendor -> Tier 3; monthly spending summary -> Tier 3.

### F.4 Backups

Postgres pg_dump nightly (Restic -> B2); Paperless docs via Restic; n8n workflows + parser code in Obsidian Git repo.

### F.5 Health checks

Uptime Kuma: n8n `/healthz`; Postgres conn; "last receipt within 7 days"; "last bank transaction within 48h"; Metabase login reachable.

### F.6 Retention policy with TTL (per §7.4)

`receipts` indefinite (tax/audit; apply scope strictness E.0 instead of expiry); `transactions` indefinite; `email_raw_cache` (if caching raw emails for re-parsing) **5 years**.

```sql
DELETE FROM email_raw_cache WHERE received_at < NOW() - INTERVAL '5 years' AND keep = FALSE RETURNING id;
INSERT INTO retention_audit (table_name, rows_purged, ran_at) VALUES ('email_raw_cache', :count, NOW());
```

Tax lookback 7y federal / 4y CA — indefinite for structured rows; raw email bodies age out at 5y (`keep=true` to preserve individual rows).

### F.7 Privacy hardening (per §7)

Receipts are S3. `mcp-receipts.thecol.in` behind CF Access, single-user, 12h session, `receipts:read` scope. Postgres localhost-only; Paperless base-scope UI (receipt-tagged docs are S3). LUKS at rest; Restic client-side encryption. Google Sheets sync excludes memos/notes/location; AnythingLLM RAG excludes `email_raw_cache`. `x-data-class: S3` pins to local Qwen; receipts never reach Anthropic. Right-to-delete by date range or vendor + `restic forget --keep-last 1 --prune`.

---

## 9. Phase G — Bank + credit card integration (email-only)

**Goal:** Capture every charge on BoA (checking + credit), Amex Personal, Amex Work, Chase United into `transactions` via email-alert parsing — no aggregator, no SaaS, no stored bank credentials. Plus scanned-receipt flow (camera -> Seafile -> Paperless -> AI extraction) and a matching engine.

### G.0 Why email-only (and what you trade off)

**Get:** real-time (alerts seconds after charge), zero SaaS, no stored credentials, work-card inbox isolation, free. **Give up:** statement-level data (balances/fees/interest/posts), historical backfill (forward-only), reliability floor (turning off alerts = silent gap). Email alerts cover ~95% of value at $0. Upgrade path if needed: SimpleFIN ($1.50/mo), same schema via `source` column.

### G.1 Per-bank alert configuration (~10 min each)

**BoA:** bankofamerica.com -> Alerts -> Debit Card Purchase + Credit Card Transaction (threshold $0.01) + Direct Deposit Posted -> email. Sender `onlinebanking@ealerts.bankofamerica.com`. **Amex** (both cards): americanexpress.com -> Manage Alerts -> Charge Notifications "All charges" -> email. Sender `AmericanExpress@welcome.americanexpress.com` / `notification@member.americanexpress.com`. For work card, confirm employer allows personal-email alerts. **Chase United:** chase.com -> Alerts -> "single transaction exceeded $1" + declined + refund -> email. Sender `no.reply.alerts@chase.com`.

### G.2 Gmail labels and filters

`Bank-Alerts/{BoA,Amex-Personal,Amex-Work,Chase}`. Amex split by last-4 in body (both cards same sender): filter `from:(AmericanExpress@welcome.americanexpress.com) "1001"` -> Amex-Personal, `"2002"` -> Amex-Work.

### G.3 n8n workflow for bank alerts

Gmail Trigger (poll 1 min, Bank-Alerts/*) -> Switch by label -> parser (BoA / Amex account_id=3 / Amex account_id=4 / Chase) -> Validate -> Postgres INSERT into transactions (ON CONFLICT DO NOTHING) -> trigger matching engine -> Move to Imported.

### G.4 Bank parser examples

```javascript
// BoA alert parser (n8n Code node)
const $body = $input.first().json.text;
const $subject = $input.first().json.subject;
const amountMatch = $body.match(/\$?([\d,]+\.\d{2})\s+was\s+authorized/i);
const dateMatch = $body.match(/on\s+(\d{2}\/\d{2}\/\d{2,4})/);
const merchantMatch = $body.match(/at\s+([A-Z0-9*#.&'\s-]{3,})/);
const last4Match = $body.match(/ending\s+in\s+(\d{4})/i);
if (!amountMatch || !merchantMatch || !last4Match) {
  return [{ json: { parser_version: "boa-alert-v1", parser_confidence: 0.0, needs_review: true, reason: "missing required field" } }];
}
const last4 = last4Match[1];
const account_id = await lookupAccountByLast4("Bank of America", last4);
const is_credit = /credit|refund|deposit|received/i.test($subject + $body);
return [{ json: {
  account_id, transaction_date: parseDate(dateMatch[1]),
  amount: parseFloat(amountMatch[1].replace(",", "")) * (is_credit ? -1 : 1),
  merchant_raw: merchantMatch[1].trim(), merchant_clean: null,
  source: "email_alert", raw_subject: $subject,
  parser_version: "boa-alert-v1", parser_confidence: 0.95,
} }];
```

Amex parser: `Merchant:` + `Date:` + first `$N.NN`, account_id from Switch, `amex-alert-v2`. Chase parser: same pattern, different regex (Account ending / Amount / Merchant / Date and time).

### G.5 Merchant normalization

n8n Code node matches `merchant_raw` against `merchant_rules` (ordered by priority; regex/prefix/contains/exact), falling back to `cleanGenericString` (strip TST*/SQ */PAYPAL */SP * prefixes, trailing digits, collapse whitespace). After a month, query top unnormalized merchants and add rules; ask `ai.thecol.in` to propose `merchant_rules` entries.

### G.6 Scanned receipt flow (Pixel camera -> matching layer)

Photo/doc-scan -> Seafile auto-sync album to `/Paperless-Inbox/` -> Paperless OCR + `receipt` tag -> n8n watches new `receipt` docs without a receipts row -> fetch OCR text -> Haiku extract (vendor, vendor_category, date, amount incl tax/tip, subtotal/tax/tip, items, payment_method_last4, confidence; `{"unparseable": true}` if garbled) -> INSERT with `paperless_doc_id` + `parser_version:'paperless-haiku-v1'` -> trigger matcher. `payment_method_last4` gives the matcher a direct join to `accounts.last4`. Cost ~$0.0005/receipt.

### G.7 The matching engine

Nightly cron + on-demand. Per unmatched transaction T: (1) exact (amount+date+merchant_clean, conf 0.99); (2) tight fuzzy (amount + +/-2d + trgm>0.7, conf 0.85); (3) amount+date window +/-3d (conf 0.6, needs_review); (4) tip pattern for dining (0.10<tip_pct<0.30, conf 0.80, record implied_tip); (5) LLM tiebreaker (Haiku picks among remaining candidates). No match -> retry next run. Implement as series of n8n Execute-SQL nodes; first match short-circuits; log every attempt. Notifications: auto-match silent; low-confidence -> Tier 3; txn unmatched >7d and >$50 -> Tier 2; receipt unmatched >14d -> Tier 3.

### G.8 Work card isolation

`is_work=TRUE` on Amex Work propagates: default queries exclude work (`include_work: false`); Google Sheets sync excludes work (hard-coded); Metabase separate work vs personal dashboards; backups partitioned (separate key or excluded). Workflows: quarterly expense report (Haiku formats XLSX to Concur/Expensify template); real-time reconciliation nudge if a work charge lacks a receipt after 5 days.

### G.9 The backfill question (one-time, optional)

**A: skip** (forward-only). **B: CSV statement import** (BoA 12mo credit, Amex ~6 statements, Chase 12-24mo) via a per-bank importer mapping columns to `transactions`, `source='csv_import'`, `parser_confidence=1.0`. **C: defer** to v2.

```python
# scripts/boa_csv_import.py
import csv, psycopg2
from datetime import datetime
# BoA credit CSV columns: Posted Date, Reference Number, Payee, Address, Amount
def import_boa_credit(csv_path, account_id):
    conn = psycopg2.connect("...")
    cur = conn.cursor()
    with open(csv_path) as f:
        reader = csv.DictReader(f)
        for row in reader:
            cur.execute("""
                INSERT INTO transactions (account_id, transaction_date, posted_date, amount,
                  merchant_raw, source, parser_version, parser_confidence)
                VALUES (%s, %s, %s, %s, %s, 'csv_import', 'boa-csv-v1', 1.0)
                ON CONFLICT DO NOTHING
            """, (account_id, row['Posted Date'], row['Posted Date'],
                  -float(row['Amount']),  # BoA uses negative for charges
                  row['Payee']))
    conn.commit()
```

### G.10 Updated build sequence and time

G.0-G.1 bank alerts 30 min; G.2 labels/filters 30 min; G.3 n8n scaffolding 1h; G.4 three parsers 2-3h; G.5 normalization 1-2h; G.6 scanned flow 1-2h; G.7 matching engine 2-3h (meatiest); G.8 work isolation 30 min; G.9 CSV backfill 2-3h. **Phase G total ~10-15 hours.**

---

## 10. Honest assessment: what works, what's fragile

**Works reliably:** Gmail capture for major vendors (12-24mo stable regex); bank email alerts (very stable, esp Amex); scanned OCR + Haiku (>90% legible); matching for clean cases (~70-80% exact); Postgres + Metabase; Paperless tag classifier (90%+ after training); MCP layer; CSV/XLSX export.

**Fragile:** LLM fallback invents fields (0.85 cap; always needs-review first); Adobe migration (manual, once); Uber/Venmo privacy refresh (manual /6mo); OAuth token weekly expiry; vendor template changes (~quarterly, 30 min); Venmo P2P categorization (evening of bulk-tagging + ongoing); restaurant tip settlement (tip-pattern handles most); merchant normalization (growing rules table, never zero); disabled bank alerts = silent gap (Uptime Kuma probe catches within 2 days).

**Doesn't work / out of scope:** real-time push from Uber/Adobe (email only); statement-level bank data (SimpleFIN upgrade); splitting shared expenses; investment tracking (Ghostfolio later); historical backfill beyond CSV (BoA 12mo / Amex 6 statements).

### Estimated build time

A Adobe 1 evening + bg sync; B Uber+Venmo 4h + waiting + Venmo recategorization evening; C Gmail monitor 7-12h (most of the work); D Postgres+Metabase 3h; E MCP 3-4h; F maintenance 1h; G bank+scanned+matching 10-15h. **Total ~28-40 hours active, spread over 5-7 weekends.**

### Estimated ongoing cost

Haiku fallback <$1/mo; scanned extraction <$1/mo; matching tiebreakers <$0.50/mo; Postgres+Metabase $0; storage <2GB/yr; Gmail OAuth free; bank alerts free; Adobe canceled saves ~$15/mo. Net: pays for itself month one.

---

## Deployment order

1. **Phase D first** (Postgres + Metabase). 2. **Phase C** (Gmail monitor). 3. **Phase G.1 in parallel** (turn on bank alerts same day). 4. **Phase E** (MCP) once Postgres has a few hundred rows. 5. **Phase B in parallel** (Uber/Venmo exports take days). 6. **Phase A whenever** (backfill, not blocking). 7. **Phase G.3-G.5** (bank parsers + normalization) once a few weeks of alerts exist. 8. **Phase G.6** (scanned) after Paperless + receipts stable. 9. **Phase G.7** (matching engine) last. 10. **Phase F** (maintenance) at the end. Get C+D+G.1 running first so data collects, then iterate.

---

*Last built: 2026-05-03. Companion to thecolinsourceoftruth.md. v1.3 — Bank/card email parsing + scanned receipts + matching engine added; hardware references corrected to Gideon_AI.*
