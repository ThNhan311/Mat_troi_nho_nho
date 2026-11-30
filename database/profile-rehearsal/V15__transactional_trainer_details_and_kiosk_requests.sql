-- Additive only. V14 is reserved for DB01 legacy upgrades, not fresh demo.
-- Legacy filesystem values are imported by the application under the same DB transaction.
CREATE TABLE trainer_details (
 pt_id UUID PRIMARY KEY REFERENCES personal_trainers(id) ON DELETE CASCADE,
 phone VARCHAR(16), gender VARCHAR(6), legacy_source_digest VARCHAR(64),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CONSTRAINT ck_trainer_details_gender CHECK (gender IS NULL OR gender IN ('MALE','FEMALE')),
 CONSTRAINT ck_trainer_details_phone CHECK (phone IS NULL OR phone ~ '^\+?[0-9]{9,15}$'),
 CONSTRAINT ck_trainer_details_digest CHECK (legacy_source_digest IS NULL OR legacy_source_digest ~ '^[a-f0-9]{64}$')
);
CREATE TABLE kiosk_trainer_visits (
 id UUID PRIMARY KEY, pt_id UUID NOT NULL REFERENCES personal_trainers(id),
 checked_in_at TIMESTAMPTZ NOT NULL, identity_mode VARCHAR(32) NOT NULL DEFAULT 'UNVERIFIED_KIOSK',
 CONSTRAINT ck_kiosk_trainer_identity CHECK (identity_mode='UNVERIFIED_KIOSK')
);
CREATE INDEX ix_kiosk_trainer_visits_recent ON kiosk_trainer_visits(pt_id,checked_in_at DESC);
CREATE TABLE kiosk_scan_requests (
 request_id UUID PRIMARY KEY, profile_id UUID NOT NULL, request_fingerprint VARCHAR(64) NOT NULL,
 member_id UUID REFERENCES members(id), pt_id UUID REFERENCES personal_trainers(id),
 attendance_id UUID REFERENCES attendance_records(id), trainer_visit_id UUID REFERENCES kiosk_trainer_visits(id),
 access_allowed BOOLEAN NOT NULL, checked_at TIMESTAMPTZ NOT NULL,
 identity_mode VARCHAR(32) NOT NULL DEFAULT 'UNVERIFIED_KIOSK',
 CONSTRAINT ck_kiosk_request_identity CHECK(identity_mode='UNVERIFIED_KIOSK'),
 CONSTRAINT ck_kiosk_request_owner CHECK ((member_id IS NOT NULL)::int+(pt_id IS NOT NULL)::int=1),
 CONSTRAINT ck_kiosk_request_profile CHECK(profile_id=coalesce(member_id,pt_id)),
 CONSTRAINT ck_kiosk_request_fingerprint CHECK(request_fingerprint ~ '^[a-f0-9]{64}$')
);
