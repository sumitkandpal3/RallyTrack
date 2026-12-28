-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "UserRole" AS ENUM ('ADMIN', 'MANDAL_PRESIDENT');

-- CreateEnum
CREATE TYPE "CampaignStatus" AS ENUM ('UPCOMING', 'ACTIVE', 'COMPLETED');

-- CreateEnum
CREATE TYPE "SubmissionStatus" AS ENUM ('PENDING', 'FLAGGED', 'NEEDS_CORRECTION', 'APPROVED', 'REJECTED');

-- CreateEnum
CREATE TYPE "SubmissionFlag" AS ENUM ('DUPLICATE_REGISTRATION', 'DUPLICATE_PHOTO', 'UNUSUAL_REGISTRATION', 'HIGH_PASSENGER_COUNT');

-- CreateEnum
CREATE TYPE "AuditAction" AS ENUM ('SUBMITTED', 'CORRECTED', 'APPROVED', 'REJECTED', 'CORRECTION_REQUESTED', 'AUTO_FLAGGED');

-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "username" VARCHAR(40) NOT NULL,
    "mobile" VARCHAR(10),
    "password_hash" TEXT NOT NULL,
    "role" "UserRole" NOT NULL,
    "mandal_id" UUID,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "token_version" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "refresh_tokens" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "family_id" UUID NOT NULL,
    "token_hash" CHAR(64) NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "revoked_at" TIMESTAMPTZ(3),
    "replaced_by_id" UUID,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "refresh_tokens_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "mandals" (
    "id" UUID NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "name_hi" VARCHAR(100),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "mandals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "campaigns" (
    "id" UUID NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "date" DATE NOT NULL,
    "venue" VARCHAR(200) NOT NULL,
    "description" VARCHAR(1000),
    "status" "CampaignStatus" NOT NULL DEFAULT 'UPCOMING',
    "confirmed_attendance" INTEGER,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "campaigns_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "campaign_mandals" (
    "campaign_id" UUID NOT NULL,
    "mandal_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "campaign_mandals_pkey" PRIMARY KEY ("campaign_id","mandal_id")
);

-- CreateTable
CREATE TABLE "vehicle_types" (
    "id" UUID NOT NULL,
    "code" VARCHAR(40) NOT NULL,
    "name_en" VARCHAR(60) NOT NULL,
    "name_hi" VARCHAR(60) NOT NULL,
    "expected_occupancy" INTEGER NOT NULL,
    "sort_order" INTEGER NOT NULL DEFAULT 0,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "vehicle_types_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "vehicle_submissions" (
    "id" UUID NOT NULL,
    "campaign_id" UUID NOT NULL,
    "mandal_id" UUID NOT NULL,
    "submitted_by_id" UUID NOT NULL,
    "vehicle_type_id" UUID NOT NULL,
    "registration_number" VARCHAR(15) NOT NULL,
    "registration_key" VARCHAR(20) NOT NULL,
    "reported_passengers" INTEGER,
    "expected_occupancy" INTEGER NOT NULL,
    "remarks" VARCHAR(500),
    "status" "SubmissionStatus" NOT NULL DEFAULT 'PENDING',
    "flags" "SubmissionFlag"[],
    "review_note" VARCHAR(500),
    "version" INTEGER NOT NULL DEFAULT 1,
    "idempotency_key" UUID NOT NULL,
    "request_hash" CHAR(64) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "vehicle_submissions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "vehicle_images" (
    "id" UUID NOT NULL,
    "campaign_id" UUID NOT NULL,
    "uploaded_by_id" UUID NOT NULL,
    "submission_id" UUID,
    "superseded_at" TIMESTAMPTZ(3),
    "purged_at" TIMESTAMPTZ(3),
    "mime_type" VARCHAR(40) NOT NULL,
    "size_bytes" INTEGER NOT NULL,
    "width" INTEGER NOT NULL,
    "height" INTEGER NOT NULL,
    "sha256" CHAR(64) NOT NULL,
    "idempotency_key" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "vehicle_images_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "verification_audit_logs" (
    "id" UUID NOT NULL,
    "submission_id" UUID NOT NULL,
    "actor_id" UUID NOT NULL,
    "action" "AuditAction" NOT NULL,
    "from_status" "SubmissionStatus",
    "to_status" "SubmissionStatus" NOT NULL,
    "note" VARCHAR(500),
    "changes" JSONB,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "verification_audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_username_key" ON "users"("username");

-- CreateIndex
CREATE UNIQUE INDEX "users_mobile_key" ON "users"("mobile");

-- CreateIndex
CREATE INDEX "users_mandal_id_idx" ON "users"("mandal_id");

-- CreateIndex
CREATE UNIQUE INDEX "refresh_tokens_token_hash_key" ON "refresh_tokens"("token_hash");

-- CreateIndex
CREATE INDEX "refresh_tokens_user_id_idx" ON "refresh_tokens"("user_id");

-- CreateIndex
CREATE INDEX "refresh_tokens_family_id_idx" ON "refresh_tokens"("family_id");

-- CreateIndex
CREATE INDEX "refresh_tokens_expires_at_idx" ON "refresh_tokens"("expires_at");

-- CreateIndex
CREATE UNIQUE INDEX "mandals_name_key" ON "mandals"("name");

-- CreateIndex
CREATE INDEX "campaigns_status_date_idx" ON "campaigns"("status", "date");

-- CreateIndex
CREATE INDEX "campaign_mandals_mandal_id_idx" ON "campaign_mandals"("mandal_id");

-- CreateIndex
CREATE UNIQUE INDEX "vehicle_types_code_key" ON "vehicle_types"("code");

-- CreateIndex
CREATE INDEX "vehicle_submissions_campaign_id_registration_key_idx" ON "vehicle_submissions"("campaign_id", "registration_key");

-- CreateIndex
CREATE INDEX "vehicle_submissions_campaign_id_status_idx" ON "vehicle_submissions"("campaign_id", "status");

-- CreateIndex
CREATE INDEX "vehicle_submissions_campaign_id_mandal_id_idx" ON "vehicle_submissions"("campaign_id", "mandal_id");

-- CreateIndex
CREATE INDEX "vehicle_submissions_campaign_id_created_at_idx" ON "vehicle_submissions"("campaign_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "vehicle_submissions_submitted_by_id_created_at_idx" ON "vehicle_submissions"("submitted_by_id", "created_at" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "vehicle_submissions_submitted_by_id_idempotency_key_key" ON "vehicle_submissions"("submitted_by_id", "idempotency_key");

-- CreateIndex
CREATE INDEX "vehicle_images_submission_id_idx" ON "vehicle_images"("submission_id");

-- CreateIndex
CREATE INDEX "vehicle_images_campaign_id_sha256_idx" ON "vehicle_images"("campaign_id", "sha256");

-- CreateIndex
CREATE UNIQUE INDEX "vehicle_images_uploaded_by_id_idempotency_key_key" ON "vehicle_images"("uploaded_by_id", "idempotency_key");

-- CreateIndex
CREATE INDEX "verification_audit_logs_submission_id_created_at_idx" ON "verification_audit_logs"("submission_id", "created_at");

-- AddForeignKey
ALTER TABLE "users" ADD CONSTRAINT "users_mandal_id_fkey" FOREIGN KEY ("mandal_id") REFERENCES "mandals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "refresh_tokens" ADD CONSTRAINT "refresh_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "campaign_mandals" ADD CONSTRAINT "campaign_mandals_campaign_id_fkey" FOREIGN KEY ("campaign_id") REFERENCES "campaigns"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "campaign_mandals" ADD CONSTRAINT "campaign_mandals_mandal_id_fkey" FOREIGN KEY ("mandal_id") REFERENCES "mandals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_submissions" ADD CONSTRAINT "vehicle_submissions_campaign_id_fkey" FOREIGN KEY ("campaign_id") REFERENCES "campaigns"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_submissions" ADD CONSTRAINT "vehicle_submissions_mandal_id_fkey" FOREIGN KEY ("mandal_id") REFERENCES "mandals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_submissions" ADD CONSTRAINT "vehicle_submissions_submitted_by_id_fkey" FOREIGN KEY ("submitted_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_submissions" ADD CONSTRAINT "vehicle_submissions_vehicle_type_id_fkey" FOREIGN KEY ("vehicle_type_id") REFERENCES "vehicle_types"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_images" ADD CONSTRAINT "vehicle_images_campaign_id_fkey" FOREIGN KEY ("campaign_id") REFERENCES "campaigns"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_images" ADD CONSTRAINT "vehicle_images_uploaded_by_id_fkey" FOREIGN KEY ("uploaded_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "vehicle_images" ADD CONSTRAINT "vehicle_images_submission_id_fkey" FOREIGN KEY ("submission_id") REFERENCES "vehicle_submissions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "verification_audit_logs" ADD CONSTRAINT "verification_audit_logs_submission_id_fkey" FOREIGN KEY ("submission_id") REFERENCES "vehicle_submissions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "verification_audit_logs" ADD CONSTRAINT "verification_audit_logs_actor_id_fkey" FOREIGN KEY ("actor_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- ---------------------------------------------------------------------------
-- Rules Prisma cannot express in schema.prisma
-- ---------------------------------------------------------------------------

-- One vehicle can be approved only once per campaign, whatever the code does.
CREATE UNIQUE INDEX "uq_submission_approved_registration"
  ON "vehicle_submissions" ("campaign_id", "registration_key")
  WHERE "status" = 'APPROVED';

-- Only one unflagged claim per vehicle per campaign. If two requests race past
-- the application check, the second fails here and is retried as FLAGGED.
CREATE UNIQUE INDEX "uq_submission_unflagged_registration"
  ON "vehicle_submissions" ("campaign_id", "registration_key")
  WHERE "status" IN ('PENDING', 'APPROVED');

-- A submission shows exactly one current photograph.
CREATE UNIQUE INDEX "uq_image_current_per_submission"
  ON "vehicle_images" ("submission_id")
  WHERE "submission_id" IS NOT NULL AND "superseded_at" IS NULL;

-- One active president per mandal.
CREATE UNIQUE INDEX "uq_active_president_per_mandal"
  ON "users" ("mandal_id")
  WHERE "role" = 'MANDAL_PRESIDENT' AND "is_active";

-- Finds abandoned uploads quickly.
CREATE INDEX "ix_image_orphans" ON "vehicle_images" ("created_at")
  WHERE "submission_id" IS NULL;

ALTER TABLE "users" ADD CONSTRAINT "ck_president_has_mandal"
  CHECK ("role" <> 'MANDAL_PRESIDENT' OR "mandal_id" IS NOT NULL);
ALTER TABLE "vehicle_submissions" ADD CONSTRAINT "ck_reported_passengers"
  CHECK ("reported_passengers" IS NULL OR "reported_passengers" BETWEEN 1 AND 150);
ALTER TABLE "vehicle_types" ADD CONSTRAINT "ck_expected_occupancy"
  CHECK ("expected_occupancy" BETWEEN 1 AND 150);
ALTER TABLE "campaigns" ADD CONSTRAINT "ck_confirmed_attendance"
  CHECK ("confirmed_attendance" IS NULL OR "confirmed_attendance" >= 0);

-- Starting vehicle types. Occupancy values are planning estimates that the
-- administrator can change in the app.
INSERT INTO "vehicle_types"
  ("id", "code", "name_en", "name_hi", "expected_occupancy", "sort_order", "updated_at")
VALUES
  (gen_random_uuid(), 'BOLERO',          'Bolero',            'बोलेरो',             6, 10, now()),
  (gen_random_uuid(), 'SCORPIO',         'Scorpio',           'स्कॉर्पियो',           6, 20, now()),
  (gen_random_uuid(), 'INNOVA',          'Innova',            'इनोवा',              6, 30, now()),
  (gen_random_uuid(), 'OTHER_SUV',       'Other SUV',         'अन्य एसयूवी',         6, 40, now()),
  (gen_random_uuid(), 'HATCHBACK_SEDAN', 'Hatchback / Sedan', 'हैचबैक / सेडान',      4, 50, now()),
  (gen_random_uuid(), 'TEMPO_TRAVELLER', 'Tempo Traveller',   'टेम्पो ट्रैवलर',       12, 60, now()),
  (gen_random_uuid(), 'MINI_BUS',        'Mini Bus',          'मिनी बस',           20, 70, now()),
  (gen_random_uuid(), 'BUS',             'Bus',               'बस',                40, 80, now()),
  (gen_random_uuid(), 'OTHER',           'Other',             'अन्य',               4, 90, now());
