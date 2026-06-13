-- CreateEnum
CREATE TYPE "StatusCategory" AS ENUM ('ACTIVE', 'PIPELINE', 'ON_HOLD', 'LATE_TO_VERIFY', 'INACTIVE', 'WITHDRAWN', 'REJECTED', 'OTHER');

-- CreateEnum
CREATE TYPE "EventType" AS ENUM ('PROJECT_LISTED', 'STATUS_CHANGE', 'ISSUANCE', 'RETIREMENT', 'CANCELLATION', 'BUFFER_RESERVE', 'BUFFER_REVERSAL', 'TRANSFER', 'OTHER');

-- CreateEnum
CREATE TYPE "AnchorStatus" AS ENUM ('PENDING', 'CONFIRMED', 'FAILED');

-- CreateEnum
CREATE TYPE "FlagSeverity" AS ENUM ('INFO', 'WARN', 'CRITICAL');

-- CreateEnum
CREATE TYPE "FlagStatus" AS ENUM ('OPEN', 'REVIEWED', 'PUBLISHED', 'DISMISSED');

-- CreateTable
CREATE TABLE "Registry" (
    "id" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Registry_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Project" (
    "id" TEXT NOT NULL,
    "registryId" TEXT NOT NULL,
    "registryProjectId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "proponent" TEXT,
    "projectType" TEXT,
    "afoluActivities" TEXT,
    "methodology" TEXT,
    "status" TEXT,
    "statusCategory" "StatusCategory" NOT NULL DEFAULT 'OTHER',
    "country" TEXT,
    "region" TEXT,
    "estAnnualReductions" DOUBLE PRECISION,
    "registrationDate" TIMESTAMP(3),
    "creditingPeriodStart" TIMESTAMP(3),
    "creditingPeriodEnd" TIMESTAMP(3),
    "sourceUrl" TEXT,
    "contentHash" TEXT NOT NULL,
    "firstSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "lastSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Project_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ProjectVersion" (
    "id" TEXT NOT NULL,
    "projectId" TEXT NOT NULL,
    "snapshotId" TEXT NOT NULL,
    "observedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "status" TEXT,
    "statusCategory" "StatusCategory" NOT NULL,
    "contentHash" TEXT NOT NULL,
    "payload" JSONB NOT NULL,

    CONSTRAINT "ProjectVersion_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CreditEvent" (
    "id" TEXT NOT NULL,
    "registryId" TEXT NOT NULL,
    "projectId" TEXT,
    "registryProjectId" TEXT NOT NULL,
    "type" "EventType" NOT NULL,
    "vintageYear" INTEGER,
    "quantity" DOUBLE PRECISION,
    "serialStart" TEXT,
    "serialEnd" TEXT,
    "beneficiary" TEXT,
    "retirementReason" TEXT,
    "eventDate" TIMESTAMP(3),
    "observedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "snapshotId" TEXT NOT NULL,
    "contentHash" TEXT NOT NULL,
    "payload" JSONB NOT NULL,

    CONSTRAINT "CreditEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Snapshot" (
    "id" TEXT NOT NULL,
    "registryId" TEXT NOT NULL,
    "dataset" TEXT NOT NULL,
    "fetchedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "rowCount" INTEGER NOT NULL,
    "rawHash" TEXT NOT NULL,
    "blobKey" TEXT NOT NULL,
    "contentHash" TEXT NOT NULL,
    "prevSnapshotId" TEXT,

    CONSTRAINT "Snapshot_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Anchor" (
    "id" TEXT NOT NULL,
    "chain" TEXT NOT NULL,
    "contractAddress" TEXT NOT NULL,
    "batchId" BIGINT,
    "merkleRoot" TEXT NOT NULL,
    "leafCount" INTEGER NOT NULL,
    "txHash" TEXT,
    "blockNumber" BIGINT,
    "status" "AnchorStatus" NOT NULL DEFAULT 'PENDING',
    "anchoredAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "confirmedAt" TIMESTAMP(3),
    "meta" TEXT,

    CONSTRAINT "Anchor_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AnchorLeaf" (
    "id" TEXT NOT NULL,
    "anchorId" TEXT NOT NULL,
    "leafHash" TEXT NOT NULL,
    "proof" JSONB NOT NULL,
    "refType" TEXT NOT NULL,
    "refId" TEXT NOT NULL,
    "snapshotId" TEXT,

    CONSTRAINT "AnchorLeaf_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Flag" (
    "id" TEXT NOT NULL,
    "projectId" TEXT,
    "type" TEXT NOT NULL,
    "severity" "FlagSeverity" NOT NULL,
    "status" "FlagStatus" NOT NULL DEFAULT 'OPEN',
    "detail" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "reviewedBy" TEXT,
    "reviewedAt" TIMESTAMP(3),

    CONSTRAINT "Flag_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "WatchlistItem" (
    "id" TEXT NOT NULL,
    "ownerId" TEXT NOT NULL,
    "registry" TEXT NOT NULL,
    "registryProjectId" TEXT,
    "serial" TEXT,
    "note" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "WatchlistItem_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "Registry_slug_key" ON "Registry"("slug");

-- CreateIndex
CREATE INDEX "Project_statusCategory_idx" ON "Project"("statusCategory");

-- CreateIndex
CREATE INDEX "Project_country_idx" ON "Project"("country");

-- CreateIndex
CREATE INDEX "Project_methodology_idx" ON "Project"("methodology");

-- CreateIndex
CREATE UNIQUE INDEX "Project_registryId_registryProjectId_key" ON "Project"("registryId", "registryProjectId");

-- CreateIndex
CREATE INDEX "ProjectVersion_projectId_observedAt_idx" ON "ProjectVersion"("projectId", "observedAt");

-- CreateIndex
CREATE INDEX "ProjectVersion_contentHash_idx" ON "ProjectVersion"("contentHash");

-- CreateIndex
CREATE UNIQUE INDEX "CreditEvent_contentHash_key" ON "CreditEvent"("contentHash");

-- CreateIndex
CREATE INDEX "CreditEvent_registryProjectId_idx" ON "CreditEvent"("registryProjectId");

-- CreateIndex
CREATE INDEX "CreditEvent_type_idx" ON "CreditEvent"("type");

-- CreateIndex
CREATE INDEX "CreditEvent_serialStart_idx" ON "CreditEvent"("serialStart");

-- CreateIndex
CREATE INDEX "CreditEvent_beneficiary_idx" ON "CreditEvent"("beneficiary");

-- CreateIndex
CREATE INDEX "Snapshot_registryId_dataset_fetchedAt_idx" ON "Snapshot"("registryId", "dataset", "fetchedAt");

-- CreateIndex
CREATE INDEX "Snapshot_rawHash_idx" ON "Snapshot"("rawHash");

-- CreateIndex
CREATE INDEX "Anchor_merkleRoot_idx" ON "Anchor"("merkleRoot");

-- CreateIndex
CREATE INDEX "Anchor_status_idx" ON "Anchor"("status");

-- CreateIndex
CREATE INDEX "AnchorLeaf_leafHash_idx" ON "AnchorLeaf"("leafHash");

-- CreateIndex
CREATE INDEX "AnchorLeaf_refType_refId_idx" ON "AnchorLeaf"("refType", "refId");

-- CreateIndex
CREATE INDEX "Flag_status_severity_idx" ON "Flag"("status", "severity");

-- CreateIndex
CREATE INDEX "Flag_projectId_idx" ON "Flag"("projectId");

-- CreateIndex
CREATE INDEX "WatchlistItem_ownerId_idx" ON "WatchlistItem"("ownerId");

-- AddForeignKey
ALTER TABLE "Project" ADD CONSTRAINT "Project_registryId_fkey" FOREIGN KEY ("registryId") REFERENCES "Registry"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProjectVersion" ADD CONSTRAINT "ProjectVersion_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProjectVersion" ADD CONSTRAINT "ProjectVersion_snapshotId_fkey" FOREIGN KEY ("snapshotId") REFERENCES "Snapshot"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CreditEvent" ADD CONSTRAINT "CreditEvent_registryId_fkey" FOREIGN KEY ("registryId") REFERENCES "Registry"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CreditEvent" ADD CONSTRAINT "CreditEvent_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CreditEvent" ADD CONSTRAINT "CreditEvent_snapshotId_fkey" FOREIGN KEY ("snapshotId") REFERENCES "Snapshot"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Snapshot" ADD CONSTRAINT "Snapshot_registryId_fkey" FOREIGN KEY ("registryId") REFERENCES "Registry"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AnchorLeaf" ADD CONSTRAINT "AnchorLeaf_anchorId_fkey" FOREIGN KEY ("anchorId") REFERENCES "Anchor"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AnchorLeaf" ADD CONSTRAINT "AnchorLeaf_snapshotId_fkey" FOREIGN KEY ("snapshotId") REFERENCES "Snapshot"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Flag" ADD CONSTRAINT "Flag_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE SET NULL ON UPDATE CASCADE;
