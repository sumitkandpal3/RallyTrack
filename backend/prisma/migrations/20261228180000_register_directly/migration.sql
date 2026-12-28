-- Vehicles no longer wait for approval. An entry is registered as soon as it is
-- received; REJECTED now means "removed by an administrator". No row is deleted.

-- Where a vehicle was entered more than once in a campaign, one entry stays: the
-- approved one, else the first unflagged one, else the earliest.
WITH "ranked" AS (
  SELECT "id", ROW_NUMBER() OVER (
    PARTITION BY "campaign_id", "registration_key"
    ORDER BY "status" = 'APPROVED' DESC,
             'DUPLICATE_REGISTRATION' = ANY("flags") ASC,
             "created_at", "id"
  ) AS "place"
  FROM "vehicle_submissions"
  WHERE "status" <> 'REJECTED'
)
UPDATE "vehicle_submissions" s
SET "status" = 'REJECTED', "updated_at" = CURRENT_TIMESTAMP
FROM "ranked" r
WHERE r."id" = s."id" AND r."place" > 1;

UPDATE "vehicle_submissions"
SET "status" = 'APPROVED',
    "flags" = array_remove("flags", 'DUPLICATE_REGISTRATION'),
    "updated_at" = CURRENT_TIMESTAMP
WHERE "status" <> 'REJECTED'
  AND ("status" <> 'APPROVED' OR 'DUPLICATE_REGISTRATION' = ANY("flags"));

-- One vehicle, one registration per campaign, whatever the code does.
DROP INDEX "uq_submission_approved_registration";
DROP INDEX "uq_submission_unflagged_registration";
CREATE UNIQUE INDEX "uq_submission_registration"
  ON "vehicle_submissions" ("campaign_id", "registration_key")
  WHERE "status" <> 'REJECTED';

-- AlterTable
ALTER TABLE "vehicle_submissions" ALTER COLUMN "status" SET DEFAULT 'APPROVED';
