# Receipt Ingestion + Analytics Workflow

Pipeline: every receipt from email or Adobe Document Cloud -> Postgres (structured) + Paperless-ngx (PDFs), exposed to `ai.thecol.in`. Companion to `architecture/`.

**Note:** "Phase A-G" in this file are internal stages of this playbook; "Phase 1-8" always means the `architecture/` Phase model.

**Status:** Spec ready. Builds in Phase 4 (Personal finance, SoT Phase model) — depends on Paperless-ngx and n8n (colinade) and Gideon_AI (M5 Max) inference being live. LiteLLM (colinade) routes to Gideon_AI; S3 fails closed if Gideon_AI is unreachable (queue or error, never cloud). Details: `architecture/03b-gideon-ai-stack.md` §3b.

## Table of contents

1 Architecture overview · 2 Data model · 3 Phase A (Adobe) · 4 Phase B (Uber + Venmo bulk) · 5 Phase C (Gmail monitor) · 6 Phase D (DB, dashboards, exports) · 7 Phase E (MCP wrapper) · 8 Phase F (maintenance) · 9 Phase G (bank + card) · 10 Honest assessment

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
     local Qwen 3.8 Flash (LiteLLM `qwen-3.8-flash`, served by Gideon_AI) extracts structured JSON from OCR text -> receipts table (paperless_doc_id linked)
   Matching engine (n8n, nightly + on-demand): for each unmatched transaction:
     1. Exact: amount + date + merchant_clean
     2. Fuzzy: amount + +/-2d + merchant_trgm > 0.7
     3. Window: amount + +/-3d (low confidence)
     4. Tip pattern (dining, 0.10<tip_pct<0.30, conf 0.80)
     5. LLM tiebreaker: local Qwen 3.8 Flash picks among candidates
     -> transaction_receipts (with match_confidence) -> ntfy on new matches; weekly orphan digest
   Outputs: Metabase (self-hosted dashboards) / CSV-XLSX (n8n webhook)
     -> MCP wrapper (Cloudflare Worker) -> ai.thecol.in / Claude Desktop
   "Show me Amex transactions with no matched receipt"
   "Find the receipt for that $87 Amazon charge"
   "How much did I spend on Uber Eats in Q3?"
```

- **New:** Postgres 16 (Docker, colinade); Metabase (Docker, optional, recommended); ~10 n8n flows; Paperless tags + correspondents; MCP wrapper `mcp-receipts.thecol.in`.
- **Reused:** n8n, Paperless-ngx, LiteLLM (local Qwen 3.8 Flash lane only for receipt content; no Anthropic path), ntfy, Cloudflare Workers, Obsidian (parser docs), Restic, Seafile (phone camera upload).
- **Not used:** SimpleFIN/Plaid/MX/any aggregator (bank data = email alerts only); no new SaaS; no stored bank credentials.

## 2. Data model

### Postgres schema

```sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE receipts (
    id SERIAL PRIMARY KEY,
    vendor TEXT NOT NULL,
    vendor_category TEXT, -- rideshare, food_delivery, dining,
                                           -- retail, travel, software, utility, other
    transaction_date TIMESTAMPTZ NOT NULL,
    amount NUMERIC(10,2) NOT NULL,
    currency TEXT DEFAULT 'USD',
    description TEXT,

    email_message_id TEXT UNIQUE,
    raw_subject TEXT,
    raw_from TEXT,
    received_at TIMESTAMPTZ,

    metadata JSONB,

    paperless_doc_id INT,

    business_trip TEXT, -- e.g. "berlin-2024-11"; NULL = personal
    reimbursable BOOLEAN DEFAULT FALSE,
    tax_deductible BOOLEAN DEFAULT FALSE,

    direction TEXT DEFAULT 'outgoing'
                    CHECK (direction IN ('outgoing', 'incoming', 'merchant')),
    counterparty TEXT,
    counterparty_handle TEXT,

    parser_version TEXT NOT NULL, -- "uber-v3", "qwen-fallback-v1", etc
    parser_confidence NUMERIC(3,2),
    needs_review BOOLEAN DEFAULT FALSE,

    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_receipts_date ON receipts(transaction_date DESC);
CREATE INDEX idx_receipts_vendor ON receipts(vendor);
CREATE INDEX idx_receipts_category ON receipts(vendor_category);
CREATE INDEX idx_receipts_trip ON receipts(business_trip) WHERE business_trip IS NOT NULL;
CREATE INDEX idx_receipts_direction ON receipts(direction);
CREATE INDEX idx_receipts_counterparty ON receipts(counterparty) WHERE counterparty IS NOT NULL;
CREATE INDEX idx_receipts_metadata ON receipts USING GIN (metadata);
CREATE INDEX idx_receipts_description_trgm ON receipts USING GIN (description gin_trgm_ops);

-- Accounts: each card or bank account that emits transactions
CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    institution TEXT NOT NULL,
    account_type TEXT NOT NULL CHECK (account_type IN ('checking', 'savings', 'credit_card')),
    last4 TEXT,
    is_work BOOLEAN DEFAULT FALSE, -- isolates work card from personal exports
    is_active BOOLEAN DEFAULT TRUE,
    alert_sender TEXT[], -- ['onlinebanking@ealerts.bankofamerica.com', ...]
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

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

-- Transactions: bank/card-level events from email alerts
CREATE TABLE transactions (
    id SERIAL PRIMARY KEY,
    account_id INT NOT NULL REFERENCES accounts(id),
    transaction_date DATE NOT NULL,
    posted_date DATE,
    amount NUMERIC(10,2) NOT NULL, -- positive = debit/charge, negative = credit/refund
    currency TEXT DEFAULT 'USD',

    merchant_raw TEXT NOT NULL, -- "AMZN MKTP US*1A2B3C"
    merchant_clean TEXT, -- "Amazon" (after normalization)
    merchant_category TEXT,

    source TEXT NOT NULL DEFAULT 'email_alert'
                    CHECK (source IN ('email_alert', 'csv_import', 'manual')),
    email_message_id TEXT UNIQUE,
    raw_subject TEXT,
    raw_body_excerpt TEXT,

    pending BOOLEAN DEFAULT FALSE, -- pre-auth that may settle differently
    settled_to_transaction_id INT REFERENCES transactions(id),

    parser_version TEXT NOT NULL,
    parser_confidence NUMERIC(3,2),
    needs_review BOOLEAN DEFAULT FALSE,

    created_at TIMESTAMPTZ DEFAULT NOW()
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

-- Matching layer: transactions <-> receipts (many-to-many)
CREATE TABLE transaction_receipts (
    transaction_id INT REFERENCES transactions(id) ON DELETE CASCADE,
    receipt_id INT REFERENCES receipts(id) ON DELETE CASCADE,
    match_method TEXT NOT NULL
                    CHECK (match_method IN ('exact', 'fuzzy', 'window', 'llm', 'manual')),
    match_confidence NUMERIC(3,2) NOT NULL,
    matched_at TIMESTAMPTZ DEFAULT NOW(),
    matched_by TEXT,  -- 'auto' or username
    notes TEXT,
    PRIMARY KEY (transaction_id, receipt_id)
);

CREATE INDEX idx_tr_confidence ON transaction_receipts(match_confidence);

-- Merchant normalization rules (grows over time)
CREATE TABLE merchant_rules (
    id SERIAL PRIMARY KEY,
    pattern TEXT NOT NULL,
    pattern_type TEXT DEFAULT 'regex'
                    CHECK (pattern_type IN ('regex', 'prefix', 'exact', 'contains')),
    merchant_clean TEXT NOT NULL,
    category TEXT,
    priority INT DEFAULT 100, -- lower = checked first
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE (pattern, pattern_type)
);

INSERT INTO merchant_rules (pattern, pattern_type, merchant_clean, category, priority) VALUES
    ('^AMZN MKTP', 'regex', 'Amazon', 'retail', 10),
    ('^AMAZON\.COM', 'regex', 'Amazon', 'retail', 10),
    ('^TST\*', 'regex', NULL, 'dining', 50), -- Toast POS, vendor in suffix
    ('^SQ \*', 'regex', NULL, 'retail', 50), -- Square, vendor in suffix
    ('^UBER\s*TRIP', 'regex', 'Uber', 'rideshare', 10),
    ('^UBER\s*EATS', 'regex', 'Uber Eats', 'food_delivery', 10),
    ('^DOORDASH', 'regex', 'DoorDash', 'food_delivery', 10),
    ('^WHOLEFDS', 'regex', 'Whole Foods', 'groceries', 10),
    ('^TRADER JOE', 'regex', 'Trader Joe''s', 'groceries', 10),
    ('^NETFLIX', 'regex', 'Netflix', 'subscription', 10),
    ('^SPOTIFY', 'regex', 'Spotify', 'subscription', 10);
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

Create up front for n8n. Correspondents: one per vendor (`Uber`, `Amazon`, `DoorDash`, `Delta Airlines`, etc).

- `receipt` (green): always, anything from this pipeline
- `receipt-uber-ride`, `receipt-uber-eats` (blue): Uber parser succeeded
- `receipt-amazon` (orange); `receipt-doordash` (red)
- `receipt-venmo-p2p`, `receipt-venmo-merchant` (teal): person-to-person / Venmo Card or Pay with Venmo
- `receipt-airline`, `receipt-hotel` (purple): confirmation parsers
- `receipt-software` (gray): SaaS/subscription
- `receipt-needs-review` (yellow): parser failed or low confidence
- `business-trip-XXX` (cyan): manually applied per trip

## 3. Phase A — Adobe Document Cloud one-time migration

**Goal:** one-time move of archived receipts from Adobe to Paperless.

### A.1 Bulk extraction (manual, ~1 evening)

Adobe has no useful API; Acrobat desktop sync is the bulk path.

1. Install Adobe Acrobat (desktop) on a colinade XFCE desktop session OR your Mac; sign in.
2. Settings -> Files -> enable "Sync Document Cloud files to this computer".
3. Wait for full sync. Default location: `~/Documents/Adobe/Document Cloud/`.
4. Verify file count in Adobe web UI matches local folder.
5. From colinade (or rsync from Mac -> colinade):
   ```bash
   rsync -avh --progress \
     ~/Documents/Adobe/Document\ Cloud/ \
     /mnt/storage/seafile-data/Paperless-Inbox/adobe-migration/
   ```

### A.2 Paperless ingestion + bulk tagging

Paperless OCRs (skips if already OCR'd) and ingests; it won't know they're receipts. Bulk-apply `receipt` tag, train classifier:

```bash
# Inside paperless-ngx container
docker exec -it paperless-ngx \
  python manage.py document_retagger --tags --use-first
```

Then hand-tag ~50 representative receipts (vendor + trip) in the UI; classifier tags the rest.

### A.3 Backfill into Postgres (optional)

```python
# scripts/adobe_backfill.py
# Iterates Paperless docs tagged 'receipt' with no Postgres row,
# sends each PDF text to local Qwen 3.8 Flash (via LiteLLM) for structured extraction,
# inserts into receipts table.
# Cost estimate: $0 (local LLM).
```

### A.4 Cancel Adobe (optional)

After verification, cancel Document Cloud (saves ~$15/month).

## 4. Phase B — Historical bulk imports (Uber + Venmo)

**Goal:** import all Uber rides, Uber Eats orders, Venmo transactions: privacy data request -> CSV/JSON -> Python importer.

### B.1 Uber: submit privacy data request

1. Browse to https://privacy.uber.com (signed in).
2. "Request your data" -> "Download your data".
3. Confirm via email + 2FA.
4. Wait ~24-72 hours.
5. Download ZIP (CSVs for trips, Eats orders, payments, etc.).

### B.2 Uber: process the export

ZIP in `/mnt/storage/seafile-data/uber-export/`; run importer:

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

Every 6 months: re-request, run importer with `--update-only` (skips existing by transaction_date + amount fingerprint).

### B.4 Venmo: submit privacy data request

1. https://venmo.com -> sign in.
2. Settings -> Privacy -> "Request Your Data".
3. Check **Transaction History**.
4. Choose JSON (more fields than CSV).
5. Submit; email in ~24-72 hours.
6. Download ZIP to `/mnt/storage/seafile-data/venmo-export/`.

The export covers your full account history, no time limit.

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

Same 6-month cadence and `--update-only` mode as Uber (dedup key `metadata->>'venmo_transaction_id'`).

### B.7 Important: P2P transactions are not always expenses

- P2P (e.g. shared dinner) is not a purchase; review and tag after import (one evening):

```sql
-- tag P2P payments that are reimbursements (not expenses)
UPDATE receipts SET tax_deductible = false, vendor_category = 'p2p_transfer'
WHERE vendor = 'Venmo' AND metadata->>'type' = 'venmo_p2p';

-- incoming P2P from a roommate is rent reimbursement, not income
UPDATE receipts SET vendor_category = 'rent_reimbursement'
WHERE vendor = 'Venmo' AND direction = 'incoming' AND counterparty_handle = '@roommate-handle';
```

- Build rules for frequent counterparties; Metabase or `ai.thecol.in` can help spot patterns.

## 5. Phase C — Gmail receipt monitor (ongoing, the core flow)

**Goal:** every new Gmail receipt parsed and stored within 60 seconds.

### C.1 Gmail setup

- Labels: `Receipts/Auto-parsed/`, `Receipts/Needs-review/`, `Receipts/Imported/`.
- Filters auto-label (-> label Receipts) mail from noreply@uber.com, uber.us@uber.com, noreply@ubereats.com, auto-confirm@amazon.com, shipment-tracking@amazon.com, no-reply@doordash.com, venmo@venmo.com, notify@venmo.com, receipts@stripe.com, plus subject contains receipt/invoice/order confirmation.
- One-time historical scan applies label retroactively.

### C.2 Google Cloud OAuth setup

1. Google Cloud Console -> new project "thecol-homelab".
2. APIs & Services -> Enable Gmail API.
3. OAuth consent screen -> External, Testing -> add yourself as test user.
4. Credentials -> OAuth client ID -> Web application.
5. Authorized redirect URI: `https://n8n.thecol.in/rest/oauth2-credential/callback`.
6. Save client ID + secret in n8n credential store.

External/Testing: 7-day token expiry; re-auth weekly OR submit for OAuth verification.

### C.3 The n8n workflow (high-level)

Gmail Trigger (poll 1 min, label Receipts, not yet Imported) -> Switch by sender domain (uber.com/ubereats.com/amazon.com/doordash.com/venmo.com/stripe.com/airline domains/default->LLM fallback) -> Validate (amount>0, valid date, vendor present; valid + confidence>=0.85 continues, else Needs-review + ntfy Tier 2 + stop) -> Postgres INSERT (ON CONFLICT email_message_id DO NOTHING) -> Paperless (POST body + attachments to consume folder, apply tags) -> set paperless_doc_id -> Gmail to Imported -> done.

### C.4 Vendor parser pattern (Uber example)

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

Parsers (n8n Code nodes) versioned in Forgejo (git.thecol.in) at `homelab/n8n-parsers/`.

**Venmo parser** routes by subject: "You paid X $N" -> outgoing P2P; "X paid you $N" -> incoming P2P; "Venmo [Card] payment" -> merchant. Handle + note from body; default `vendor_category='p2p_transfer'` keeps P2P out of spending rollups (recategorize per B.7).

### C.5 LLM fallback parser

- Unknown senders / low confidence: n8n HTTP Request to LiteLLM, model `qwen-3.8-flash` (local, Gideon_AI); strict JSON (vendor, vendor_category enum, transaction_date ISO, amount, currency, description<=100 chars, metadata, confidence 0-1; `{"not_a_receipt": true}` if not a receipt).
- `parser_version="qwen-fallback-v1"`; cap `parser_confidence` at 0.85 (regex wins ties).
- Cost: $0 (local LLM).

### C.6 Paperless ingestion from n8n

Save full `.eml` (keeps PDFs) to `/mnt/storage/seafile-data/Paperless-Inbox/{vendor}-{date}-{hash}.eml`; picked up within 30s. Tags via `PATCH /api/documents/{id}/` (tags + correspondent + title).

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
      - /opt/homelab/data/postgres-receipts:/var/lib/postgresql/data
    ports:
      - "127.0.0.1:5432:5432"  # localhost only; remote access via SSH tunnel over Tailscale (ssh -L 5432:localhost:5432 colinade)
    secrets:
      - postgres_pw
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U receipts"]
      interval: 10s
```

Data on colinade local NVMe, NOT NFS (same rule as Plex/Sonarr DBs). Restic: nightly `pg_dump receipts | restic backup --stdin`.

### D.2 Metabase deployment (recommended default)

```yaml
  metabase:
    image: metabase/metabase:<PINNED_VERSION>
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

`metabase.thecol.in`, Cloudflare Access. Dashboards: monthly spend by category, vendor leaderboard, Uber rides, Uber Eats restaurants, business trip rollup, subscriptions detector, Venmo netflow, top Venmo counterparties, card spend by account, match status, unmatched queue, work card (separate, gated).

### D.3 Google Sheets sync (opt-in)

DISABLED by default (S3 egress, `architecture/07-data-governance-privacy.md` §7.10). If wanted, run only as a manual n8n workflow that requests a per-call grant before each export.

### D.4 LibreOffice / CSV / XLSX export

n8n webhook `GET https://exports.thecol.in/receipts.xlsx?from=...&to=...&trip=...` behind Cloudflare Access; n8n Spreadsheet File node produces XLSX directly.

### D.5 Direct Postgres access (the power user path)

DBeaver or psql through an SSH tunnel over Tailscale (Postgres is localhost-bound). Examples:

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

## 7. Phase E — AI brain integration (MCP wrapper)

Cloudflare Worker: Postgres + Paperless as MCP server at `mcp-receipts.thecol.in`, Cloudflare Access, `receipts:read` scope (`architecture/07-data-governance-privacy.md` §7.3).

### E.0 Worker auth + scope + data-class tagging (per §7.2 + §7.3)

Receipts = class **S3**.

```typescript
// mcp-receipts worker
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('receipts:read')) return new Response('receipts:read scope required', { status: 403 });
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') return new Response('lockdown active', { status: 503 });
    const toolName = (await request.clone().json())?.params?.name;
    await checkPerCallGrant(env, claims.email, toolName); // architecture/07-data-governance-privacy.md §7.10 single-use phone-tap grant
    const response = await handleMCP(request, env);
    const newHeaders = new Headers(response.headers);
    newHeaders.set('x-data-class', 'S3');
    return new Response(response.body, { status: response.status, headers: newHeaders });
  }
};
```

Tailnet + personal-device-via-CF auto-grant `receipts:read`; work laptop default-denies (upgrade via `scope-grant.thecol.in` from Tailnet device). `x-data-class: S3` pins receipt conversations to local Qwen 3.8 Flash; never to Anthropic. Routing hook: messaging M7.4.1.

### E.1 MCP tools to expose

`query_receipts`, `find_receipt`, `get_receipt_pdf`, `spending_summary`, `detect_subscriptions`, `venmo_netflow`, `query_transactions` (default `include_work: false`), `find_transaction`, `match_status`, `manual_match`, `tag_business_trip`. Schemas in the project doc.

### E.2 Example queries after deploy

"How much on Uber Eats this year by month?" / "Find the receipt for the laptop stand" / "Berlin trip total?" / "Recurring subscriptions over $10/mo" / "Who do I Venmo most, net giving or receiving?" / "Amex Personal over $100 this month with no matched receipt" / "Find the $87.42 charge — which card?" / "What did I buy on that $312 Amazon charge?" / "Reconciliation: every Berlin trip transaction with linked receipt, export XLSX"

## 8. Phase F — Maintenance, failure modes, Fixer integration

### F.1 The single biggest failure mode

Vendors change email templates. Vendors change email templates. Parse failures -> `Receipts/Needs-review` + `receipt-needs-review` tag. Weekly review:

```sql
SELECT vendor, COUNT(*), MAX(received_at) AS last_seen
FROM receipts WHERE needs_review = true GROUP BY vendor ORDER BY COUNT(*) DESC;
```

### F.2 Fixer agent integration

Fixer allowlist (Tier B — propose, wait): >5 `receipt-needs-review` for one vendor in 24h -> fetch sample failed email + parser code, propose regex patch as diff. Do not auto-apply.

### F.3 Notifications

Postgres conn lost -> Tier 1; n8n failed >3x/1h -> Tier 1; single parse failure -> Tier 3; >10 needs-review/24h -> Tier 2; new unknown vendor -> Tier 3; monthly spending summary -> Tier 3.

### F.4 Backups

pg_dump nightly (Restic -> B2); Paperless docs via Restic; n8n workflows + parsers in Forgejo (git.thecol.in).

### F.5 Health checks

Uptime Kuma: n8n `/healthz`; Postgres conn; "last receipt within 7 days"; "last bank transaction within 48h"; Metabase login reachable.

### F.6 Retention policy with TTL (per §7.4)

TTLs per `architecture/07-data-governance-privacy.md` §7.4 (receipts and transactions indefinite; `email_raw_cache` 5 years if used per `architecture/07-data-governance-privacy.md` §7.4, `keep=true` preserves a row; table is NOT in this DDL, so create it only if a raw-body cache is added; the receipts DDL stores only raw_body_excerpt). Purge SQL template:

```sql
CREATE TABLE retention_audit (id SERIAL PRIMARY KEY, table_name TEXT, rows_purged INT, ran_at TIMESTAMPTZ);
DELETE FROM email_raw_cache WHERE received_at < NOW() - INTERVAL '5 years' AND keep = FALSE RETURNING id;
INSERT INTO retention_audit (table_name, rows_purged, ran_at) VALUES ('email_raw_cache', :count, NOW());
```

Tax lookback 7y federal / 4y CA; receipts indefinite, so rely on scope strictness (E.0), not expiry.

### F.7 Privacy hardening (per §7)

Policy: `architecture/07-data-governance-privacy.md` §7. Receipt-specific:

- `mcp-receipts.thecol.in` behind CF Access, single-user, 12h session, `receipts:read` scope.
- Postgres localhost-only; Paperless base-scope UI (receipt-tagged docs are S3).
- LUKS at rest; Restic client-side encryption.
- Google Sheets sync excludes memos/notes/location; AnythingLLM RAG excludes `email_raw_cache`.
- `x-data-class: S3` pins to local Qwen 3.8 Flash on Gideon_AI; receipts never reach Anthropic.
- Right-to-delete by date range or vendor + `restic forget --keep-last 1 --prune`.

## 9. Phase G — Bank + credit card integration (email-only)

**Goal:** every charge on BoA (checking + credit), Amex Personal, Amex Work, Chase United -> `transactions` via email-alert parsing; plus scanned-receipt flow and matching engine.

### G.0 Why email-only (and what you trade off)

- No aggregator, no SaaS, no stored bank credentials; free, real-time (alerts seconds after charge), work-card inbox isolation.
- Give up: statement-level data (balances/fees/interest/posts), historical backfill (forward-only), reliability floor (turning off alerts = silent gap).
- Covers ~95% of value at $0. Upgrade: SimpleFIN ($1.50/mo), same schema via `source` column.

### G.1 Per-bank alert configuration (~10 min each)

- **BoA:** bankofamerica.com -> Alerts -> Debit Card Purchase + Credit Card Transaction (threshold $0.01) + Direct Deposit Posted -> email. Sender `onlinebanking@ealerts.bankofamerica.com`.
- **Amex** (both cards): americanexpress.com -> Manage Alerts -> Charge Notifications "All charges" -> email. Sender `AmericanExpress@welcome.americanexpress.com` / `notification@member.americanexpress.com`. For work card, confirm employer allows personal-email alerts.
- **Chase United:** chase.com -> Alerts -> "single transaction exceeded $1" + declined + refund -> email. Sender `no.reply.alerts@chase.com`.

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

n8n Code node matches `merchant_raw` against `merchant_rules` (by priority; regex/prefix/contains/exact), fallback `cleanGenericString` (strip TST*/SQ */PAYPAL */SP * prefixes, trailing digits, collapse whitespace). After a month, query top unnormalized merchants, add rules; `ai.thecol.in` can propose entries.

### G.6 Scanned receipt flow (Pixel camera -> matching layer)

Photo/doc-scan -> Seafile auto-sync album to `/Paperless-Inbox/` -> Paperless OCR + `receipt` tag -> n8n watches `receipt` docs lacking a receipts row -> local Qwen 3.8 Flash extract (vendor, vendor_category, date, amount incl tax/tip, subtotal/tax/tip, items, payment_method_last4, confidence; `{"unparseable": true}` if garbled) -> INSERT with `paperless_doc_id` + `parser_version:'paperless-qwen-v1'` -> trigger matcher. `payment_method_last4` gives the matcher a direct join to `accounts.last4`. Cost ~$0.0005/receipt.

### G.7 The matching engine

Nightly cron + on-demand. Per unmatched transaction T:

1. Exact (amount+date+merchant_clean): conf 0.99.
2. Tight fuzzy (amount + +/-2d + trgm>0.7): conf 0.85.
3. Amount+date window +/-3d: conf 0.6, needs_review.
4. Tip pattern for dining (0.10<tip_pct<0.30): conf 0.80, record implied_tip.
5. LLM tiebreaker (local Qwen 3.8 Flash picks among remaining candidates).

No match -> retry next run. n8n Execute-SQL nodes; first match short-circuits; log every attempt. Notifications: auto-match silent; low-confidence -> Tier 3; txn unmatched >7d and >$50 -> Tier 2; receipt unmatched >14d -> Tier 3.

### G.8 Work card isolation

`is_work=TRUE` on Amex Work: default queries exclude work (`include_work: false`); Sheets sync excludes work (hard-coded); separate Metabase work/personal dashboards; backups partitioned (separate key or excluded). Workflows: quarterly expense report (local Qwen 3.8 Flash formats XLSX to Concur/Expensify template); nudge if work charge lacks receipt after 5 days.

### G.9 The backfill question (one-time, optional)

**A: skip** (forward-only). **B: CSV statement import** (BoA 12mo credit, Amex ~6 statements, Chase 12-24mo): per-bank importer, `source='csv_import'`, `parser_confidence=1.0`. **C: defer** to v2.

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

## 10. Honest assessment: what works, what's fragile

**Works:** Gmail capture for major vendors (12-24mo stable regex); bank alerts (very stable, esp Amex); scanned OCR + local Qwen 3.8 Flash (>90% legible); clean-case matching (~70-80% exact); Postgres + Metabase; Paperless classifier (90%+ after training); MCP; CSV/XLSX export.

**Fragile:** LLM fallback invents fields (0.85 cap; always needs-review first); Adobe migration (manual, once); Uber/Venmo refresh (manual /6mo); OAuth weekly expiry; vendor template changes (~quarterly, 30 min); Venmo P2P categorization (evening of bulk-tagging + ongoing); restaurant tip settlement (tip-pattern handles most); merchant normalization (rules table never done); disabled bank alerts = silent gap (Uptime Kuma probe catches within 2 days).

**Out of scope:** real-time push from Uber/Adobe (email only); statement-level bank data (SimpleFIN upgrade); splitting shared expenses; investment tracking (Ghostfolio later); backfill beyond CSV (BoA 12mo / Amex 6 statements).

### Estimated build time

A Adobe 1 evening + bg sync; B Uber+Venmo 4h + waiting + Venmo recategorization evening; C Gmail monitor 7-12h (most of the work); D Postgres+Metabase 3h; E MCP 3-4h; F maintenance 1h; G bank+scanned+matching 10-15h. **Total ~28-40 hours active, spread over 5-7 weekends.** (serial, pre-multi-agent manual estimate from 2026-05-03; the Phase 4 budget in `architecture/00-overview-and-phases.md` Phase model / `architecture/12-build-execution.md` §12.3 is authoritative)

### Estimated ongoing cost

LLM steps $0 (local Qwen 3.8 Flash); Postgres+Metabase $0; storage <2GB/yr; Gmail OAuth, bank alerts free; Adobe canceled saves ~$15/mo. Net: pays for itself month one.

## Deployment order

1. **Phase D first** (Postgres + Metabase). 2. **Phase C** (Gmail monitor). 3. **Phase G.1 in parallel** (turn on bank alerts same day). 4. **Phase E** (MCP) once Postgres has a few hundred rows. 5. **Phase B in parallel** (Uber/Venmo exports take days). 6. **Phase A whenever** (backfill, not blocking). 7. **Phase G.3-G.5** (bank parsers + normalization) once a few weeks of alerts exist. 8. **Phase G.6** (scanned) after Paperless + receipts stable. 9. **Phase G.7** (matching engine) last. 10. **Phase F** (maintenance) at the end. C+D+G.1 first so data collects.

- **TODO — restaurant-capture workflow (Phase 4):** Obsidian `places/restaurants/` notes captured via HA Companion + n8n + Google Places (decision: `architecture/15-open-questions.md` §15 "Restaurant tracking tool"); spec still to be written here.

*Last built: 2026-05-03. v1.3.*
