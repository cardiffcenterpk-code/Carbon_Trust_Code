# Carbon-Trust — Project Handoff

> Context document for continuing this project in Claude Code. The codebase is the
> `carbon-trust/` monorepo (TypeScript, pnpm + Turborepo). Drop this file in the repo root.
> **Tip:** rename it `CLAUDE.md` and Claude Code will load it automatically as project context.

---

## 1. Project goal

**Carbon-Trust is a tamper-evident integrity layer for the voluntary carbon market.**

The core thesis is _radical after-the-fact transparency_. We are **not** trying to gatekeep
which credits get issued or judge quality up front. We make a credit's entire lifecycle —
status changes, issuances, retirements, cancellations, buffer-pool reversals — **permanently
visible and impossible to quietly rewrite**, so a buyer or auditor can always prove what was
true about a credit and when. The product exists to restore buyer trust in a market plagued by
"phantom credits," silent reversals, and double-counting.

**The market gap we fill.** Ratings agencies (BeZero, Sylvera, Calyx, Renoster) do _predictive,
pre-purchase_ quality scores. The Berkeley Carbon Trading Project and CarbonPlan's OffsetsDB
aggregate registry data but are static/research-grade with no tamper-evidence. **Nobody owns
after-the-fact, credit-level, tamper-evident failure/reversal/double-counting monitoring.** That
is our wedge.

**Phased roadmap:**

- **Phase 1 — Audit trail (CURRENT).** Verra (VCS) only. Ingest → normalize → snapshot → detect →
  anchor → serve buyers a search + dossier + verification experience.
- **Phase 2 — Tokenized marketplace.** Using the registry-sanctioned **immobilization** model
  (lock credit in a registry subaccount → mint 1:1 token → burn-to-retire triggers real registry
  retirement). **Not** retire-then-tokenize (that was banned; both Verra and Gold Standard require
  express written consent and immobilization since May 2022).
- **Phase 3 — White-label SaaS + AI layer.** Entity resolution (cross-registry double-counting),
  PDD document extraction, satellite/geospatial reversal detection, adverse-media monitoring.

**Founding principles (preserve these):**

- The blockchain is a **tamper-evidence notary only** — it stores Merkle roots of _our observations_,
  never registry data itself. This is a centralized web app with a thin anchor, **not a dApp**.
- **AI proposes, the chain disposes.** AI (later phases) produces signals/inferences that are
  human-reviewed before publication; the chain only ever anchors observed facts. **Never anchor an
  AI guess.**
- **Human-review gate.** Anything adverse about a named project must be reviewed by a person before
  it is `PUBLISHED` publicly. Flags are detected automatically but surfaced publicly only after review.

---

## 2. Architectural choices

**Shape: ~95% conventional cloud backend + a deliberately tiny on-chain notary.** The discipline
that keeps Phase 1 small is resisting the urge to make the chain layer bigger than "commit a root."

**Language / environment — TypeScript end-to-end monorepo (pnpm + Turborepo).**
- Rationale: one language across ingestion, API, frontend, and contract calls; canonical types live
  once in `packages/shared` so the shape of a normalized record can't drift between the pipeline that
  writes it and the UI that reads it. Vercel-native frontend; runs cleanly on Render; `viem`/`Prisma`/
  `Next` are first-class TS.
- Python is **reserved** for Phase 3 AI/geospatial work as **separate services** behind the same API —
  available when needed, not imposed now.

**Blockchain — Base (OP-stack Ethereum L2), chain-abstracted via `viem`.**
- Rationale: cheap (cents per anchor), reliable, reputable, inherits Ethereum security as a rollup,
  and is **proof-of-stake / low-energy** — which matters for the credibility of a _carbon_ product.
- Abstracted so switching to **Celo** (carbon-negative, narrative-aligned), **Arbitrum**, or adding
  periodic **Ethereum L1 checkpoints** (for maximum permanence) is a config change (`ANCHOR_CHAIN` +
  RPC), not a rewrite. Default is **Base Sepolia** (staging); set `ANCHOR_CHAIN=base` for mainnet.

**Cryptographic core.** Merkle tree uses **keccak256 with sorted pairs**, compatible with
OpenZeppelin's `MerkleProof`, so proofs verify both **off-chain** (`verifyProof`) and **on-chain**
(`RegistryAnchor.verify`). A leaf is `keccak256(canonicalJSON(record))`; canonical JSON sorts keys
recursively so a record always hashes identically. **This core is unit-tested and verified.**

**Component choices:**
- **API:** Fastify (lean, scalable, low boilerplate).
- **DB:** Postgres + Prisma.
- **Blob storage:** content-addressed by keccak256 hash; pluggable driver (`local` filesystem for dev,
  S3 / Cloudflare R2 for prod). Immutable by construction — altering bytes changes the key.
- **Scheduler:** `node-cron` for the MVP (every 6h default). **Scale path:** BullMQ + Redis (each
  pipeline step is already a discrete, queueable unit).
- **Frontend:** Next.js (App Router). Deliberately **decoupled** — it talks to the API only over HTTP
  and imports no workspace packages, so it builds independently on Vercel.

**Data model (`packages/db/prisma/schema.prisma`) — designed for all phases:**
- **Multi-registry from day one** (every record hangs off a `Registry`; new registries = new adapter).
- **Bitemporal & append-only:** we keep both "event happened" dates and "we observed it" dates.
  `ProjectVersion` + `Snapshot` are immutable history; the `Project` row is a fast-read projection of
  the latest version. Nothing is overwritten.
- **Provability:** `Anchor` + `AnchorLeaf` (with stored proofs) make any single observation independently
  verifiable against an on-chain root.
- **Flags:** detected anomalies with a `FlagStatus` (`OPEN → REVIEWED → PUBLISHED`/`DISMISSED`) gate.
- Forward models for Phase 2 (`TokenizedCredit`, `RetirementCertificate`) are present but **commented**.

**The six-step pipeline → file mapping:**

| # | Step | Where |
|---|------|-------|
| 1 | Pull Verra data | `apps/ingestion/src/sources/verra.ts` |
| 2 | Normalize | same adapter → `packages/shared` types + `categorizeVerraStatus` |
| 3 | Snapshot immutably | `apps/ingestion/src/snapshot.ts` + `blobstore.ts` |
| 4 | Diff & detect | `apps/ingestion/src/diff.ts` |
| 5 | Anchor | `apps/ingestion/src/pipeline.ts` → `packages/anchor` |
| 6 | Serve buyers | `apps/api/src/index.ts` + `apps/web/app/*` |

**Deploy topology:** backend (API web service + ingestion worker + Postgres) → **Render** via
`render.yaml`; frontend → **Vercel** (root directory `apps/web`). Anchor contract → **Base** via Foundry.

---

## 3. Current status of the files in the ZIP

**Overall: a complete, runnable Phase 1 scaffold (~45 files). The load-bearing pipeline is real;
the edges are cleanly stubbed at honest extension points.**

### Verified, not just written
- **Merkle core** (`packages/shared/src/hash.ts`): unit-tested — proofs generate and verify, tampering
  is detected, and edge cases hold (absent leaf → null, wrong root → false, single-leaf tree correct).
- **Verra projects parser** (`sources/verra.ts`): validated against the real `data/allprojects.csv` —
  **4,993 records**, all 13 columns map, status bucketing distributes sensibly (e.g. ACTIVE 1,564,
  LATE_TO_VERIFY 874, WITHDRAWN 279, REJECTED 271, INACTIVE 240, ON_HOLD 41, PIPELINE 1,644).

### Real and working
- Projects ingestion (steps 1–2), immutable snapshotting (3), diff/detection + flags (4).
- Merkle anchoring (5) — **with a no-op mode** so the pipeline runs and stores proofs _before_ a
  contract is deployed (computes the root, skips the tx).
- API (6): `/health`, `/stats`, `/projects` search, `/projects/:registry/:projectId` dossier with
  per-version on-chain proofs, `/verify/leaf/:hash`, `/verify/serial/:serial`, `/anchors/latest`.
- Web (6): search page, project dossier with the lifecycle ledger, and the verification page with the
  signature **proof-receipt** element.
- Full Prisma schema, the `RegistryAnchor.sol` contract, Render blueprint, `.env.example`, README.
- **Env wiring fixed:** root scripts use `dotenv-cli` so a single root `.env` is auto-loaded across all
  workspaces (this was a gap in the very first zip).

### Stubbed / off by default (intentional)
- **Transactions adapter** (issuances/retirements/cancellations/reversals): `parseTransactions` exists
  but `VERRA_TRANSACTIONS_MODE=off`. Its column aliases are best-guess and must be confirmed against a
  real Verra transaction export. **This is the most important gap** — reversals and retirements are
  where the integrity signal actually lives.
- **Anchor contract not yet deployed:** `ANCHOR_ENABLED=false`. Pipeline still builds trees and stores
  proofs; flip on after deploying to Base Sepolia.
- **Live Verra HTTP source not confirmed:** projects default to `file` mode (the bundled CSV). The new
  Verra registry is mid-transition (new transaction-ready APIs announced), so the live export URL/API
  for `http` mode needs confirming.
- **Buyer auth + watchlists:** `WatchlistItem` model exists; not wired to an auth layer.
- **Human-review console:** the `Flag` data + `PUBLISHED` gate exist; the API only serves published
  flags publicly, but there's no internal review UI yet.

### Not yet generated (created on first run, then committed)
- `pnpm-lock.yaml` (first `pnpm install`), `packages/db/prisma/migrations/` (first `pnpm db:migrate`,
  name it `init`), `node_modules/`.

### Data
- `data/allprojects.csv` — the bundled VCS **projects** export (the default first-run source). Note it
  is **projects, not credit events** — issuances/retirements/reversals are separate Verra exports, and
  it is VCS-only (not CCB / SD VISta / Plastic).

---

## 4. Immediate next steps & agreed direction

### Step 0 — Get it running locally (do this first)
1. Provision Postgres (free hosted Neon/Supabase, a Docker `postgres:16` container, or native install).
2. `cp .env.example .env` and set `DATABASE_URL` (the only value required for the first run).
3. `pnpm install`
4. `pnpm db:generate`
5. `pnpm db:migrate` → name it `init`, then **commit** `packages/db/prisma/migrations/`.
6. `pnpm ingest:once` → reads the CSV, normalizes ~4,993 projects, snapshots, builds the Merkle tree
   (anchoring stays off — no chain or gas needed).
7. Inspect with `pnpm db:studio`, or `pnpm dev:api` + `pnpm dev:web`.

### The agreed highest-value build: wire the transactions adapter
This is the priority because **retirements and reversals are the actual integrity signal.**
- File: `apps/ingestion/src/sources/verra.ts` → `parseTransactions` (confirm/extend column aliases
  against a real Verra transaction export); flip `VERRA_TRANSACTIONS_MODE`.
- Normalization reference: **CarbonPlan's OffsetsDB (`offsets-db-data`)** — issuance vs retirement is
  inferred from whether a retirement date is present; retirement vs cancellation is **not**
  distinguishable in Verra exports. Mirror that logic.
- This activates the `BUFFER_REVERSAL` / `CANCELLATION` / `DOUBLE_RETIREMENT` flags in `diff.ts`.

### In parallel: deploy the anchor contract and do a real anchored run
- Deploy `packages/anchor/contracts/RegistryAnchor.sol` to **Base Sepolia** via Foundry
  (needs `forge install OpenZeppelin/openzeppelin-contracts`).
- Set `ANCHOR_CONTRACT_ADDRESS`, `ANCHOR_RPC_URL`, `ANCHOR_PRIVATE_KEY`, `ANCHOR_ENABLED=true`,
  `ANCHOR_CHAIN=base-sepolia`.
- Run `pnpm ingest:once` and confirm a real tx, then verify a leaf end-to-end via `/verify/leaf/:hash`
  and the web verify page.

### Then: deploy
- Backend → Render (New → Blueprint → `render.yaml`); set secrets in the dashboard; the worker runs
  `prisma migrate deploy` on release.
- Frontend → Vercel (root directory `apps/web`, set `NEXT_PUBLIC_API_BASE_URL`).
- Confirm the live Verra export URL/API and switch projects to `http` mode for scheduled refreshes.

### Medium term, toward the full product
- **Multi-registry adapters** (Gold Standard, ACR, CAR) — same `Normalized*` output; this is what
  unlocks **cross-registry double-counting** detection.
- **Scale:** swap `node-cron` for **BullMQ + Redis**; move blobs to **S3/R2** (driver already built).
- **Buyer features:** auth, watchlists, and change alerts (wire `WatchlistItem`).
- **Human-review console** for flags (the `PUBLISHED` gate already exists).
- **Phase 2 tokenization** via the immobilization model (uncomment the forward schema models).

### Guardrails for whoever continues (keep these intact)
- AI proposes, the chain disposes — **never anchor an AI guess.**
- Human-review gate before any adverse flag goes `PUBLISHED`.
- Keep the web app decoupled from workspace packages.
- Keep the anchor layer thin — it commits roots, nothing more.

---

## Quick reference

**Commands**
```
pnpm install          pnpm db:generate      pnpm db:migrate       pnpm db:studio
pnpm ingest:once      pnpm dev:api          pnpm dev:web          pnpm build / typecheck
```

**Key files**
```
packages/shared/src/{hash,types,events}.ts   canonical types, hashing, Merkle
packages/db/prisma/schema.prisma             the data model
packages/anchor/{contracts/RegistryAnchor.sol, src/index.ts}   notary contract + service
apps/ingestion/src/{pipeline,diff,snapshot,sources/verra}.ts   the 6-step pipeline
apps/api/src/index.ts                        buyer read API
apps/web/app/*                               search / dossier / verify
render.yaml  .env.example  README.md         deploy + config
```

**Stack:** TypeScript · pnpm + Turborepo · Postgres + Prisma · Fastify · Next.js · viem · Base L2 ·
Node 20+. **Source data:** Verra VCS, project detail URL pattern
`https://registry.verra.org/app/projectDetail/VCS/{id}`.
