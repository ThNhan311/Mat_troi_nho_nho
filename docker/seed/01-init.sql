--
-- PostgreSQL database dump
--

\restrict ZaUdKf29zGZVUi4gVTZ2Oz68al5xeayTWTMZDWi661XIrEi8kuACZVNZ4sDLgAo

-- Dumped from database version 17.12 (Debian 17.12-1.pgdg13+1)
-- Dumped by pg_dump version 17.12 (Debian 17.12-1.pgdg13+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: attendance_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.attendance_records (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    checked_in_at timestamp with time zone DEFAULT now() NOT NULL,
    source character varying(20) DEFAULT 'FACE'::character varying NOT NULL,
    kiosk_id character varying(50),
    dedupe_key character varying(150),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_attendance_source CHECK (((source)::text = 'FACE'::text))
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor_user_id uuid,
    actor_type character varying(10) NOT NULL,
    action character varying(60) NOT NULL,
    entity_type character varying(40) NOT NULL,
    entity_id uuid,
    details jsonb,
    correlation_id character varying(64),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_audit_actor_type CHECK (((actor_type)::text = ANY ((ARRAY['USER'::character varying, 'KIOSK'::character varying, 'GATEWAY'::character varying, 'SYSTEM'::character varying])::text[])))
);


--
-- Name: availability_slots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.availability_slots (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    pt_id uuid NOT NULL,
    start_at timestamp with time zone NOT NULL,
    end_at timestamp with time zone NOT NULL,
    status character varying(10) DEFAULT 'AVAILABLE'::character varying NOT NULL,
    version bigint DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_slot_status CHECK (((status)::text = ANY ((ARRAY['AVAILABLE'::character varying, 'BOOKED'::character varying, 'DISABLED'::character varying])::text[]))),
    CONSTRAINT ck_slot_time CHECK ((end_at > start_at))
);


--
-- Name: booking_policy; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.booking_policy (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    max_advance_days integer NOT NULL,
    min_notice_hours integer NOT NULL,
    cancel_deadline_hours integer NOT NULL,
    max_future_bookings integer NOT NULL,
    effective_from timestamp with time zone DEFAULT now() NOT NULL,
    active boolean DEFAULT true NOT NULL,
    updated_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_policy_advance CHECK ((max_advance_days > 0)),
    CONSTRAINT ck_policy_deadline CHECK ((cancel_deadline_hours >= 0)),
    CONSTRAINT ck_policy_future CHECK ((max_future_bookings > 0)),
    CONSTRAINT ck_policy_notice CHECK ((min_notice_hours >= 0))
);


--
-- Name: bookings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bookings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    pt_id uuid NOT NULL,
    slot_id uuid NOT NULL,
    start_at timestamp with time zone NOT NULL,
    end_at timestamp with time zone NOT NULL,
    status character varying(10) DEFAULT 'CONFIRMED'::character varying NOT NULL,
    cancelled_by character varying(10),
    cancel_reason character varying(500),
    cancelled_at timestamp with time zone,
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_booking_cancel_at_status CHECK ((((status)::text = 'CANCELLED'::text) = (cancelled_at IS NOT NULL))),
    CONSTRAINT ck_booking_cancel_by_status CHECK ((((status)::text = 'CANCELLED'::text) = (cancelled_by IS NOT NULL))),
    CONSTRAINT ck_booking_cancelled_by CHECK (((cancelled_by)::text = ANY ((ARRAY['MEMBER'::character varying, 'PT'::character varying])::text[]))),
    CONSTRAINT ck_booking_completed CHECK ((((status)::text = 'COMPLETED'::text) = (completed_at IS NOT NULL))),
    CONSTRAINT ck_booking_pt_reason CHECK ((((cancelled_by)::text IS DISTINCT FROM 'PT'::text) OR (COALESCE(length(btrim((cancel_reason)::text)), 0) > 0))),
    CONSTRAINT ck_booking_status CHECK (((status)::text = ANY ((ARRAY['CONFIRMED'::character varying, 'CANCELLED'::character varying, 'COMPLETED'::character varying])::text[]))),
    CONSTRAINT ck_booking_time CHECK ((end_at > start_at))
);


--
-- Name: checkin_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.checkin_requests (
    request_id uuid NOT NULL,
    kiosk_id character varying(50) NOT NULL,
    request_fingerprint character(64) NOT NULL,
    member_id uuid,
    facial_profile_id uuid,
    attendance_id uuid,
    attendance_created boolean NOT NULL,
    identity_mode character varying(24) NOT NULL,
    decision character varying(40) NOT NULL,
    checked_at timestamp with time zone NOT NULL,
    response_snapshot jsonb NOT NULL,
    CONSTRAINT checkin_requests_check CHECK (((NOT attendance_created) OR (attendance_id IS NOT NULL))),
    CONSTRAINT checkin_requests_check1 CHECK (((attendance_id IS NULL) OR (member_id IS NOT NULL))),
    CONSTRAINT checkin_requests_check2 CHECK (((facial_profile_id IS NULL) OR (member_id IS NOT NULL))),
    CONSTRAINT checkin_requests_identity_mode_check CHECK (((identity_mode)::text = 'SIMULATED_TEST'::text)),
    CONSTRAINT checkin_requests_request_fingerprint_check CHECK ((request_fingerprint ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT checkin_requests_response_snapshot_check CHECK ((jsonb_typeof(response_snapshot) = 'object'::text))
);


--
-- Name: face_enrollments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.face_enrollments (
    id uuid NOT NULL,
    member_id uuid NOT NULL,
    proposed_profile_id uuid NOT NULL,
    previous_profile_id uuid,
    activated_profile_id uuid,
    template_ref character varying(255) NOT NULL,
    idempotency_key uuid NOT NULL,
    request_fingerprint character(64) NOT NULL,
    status character varying(10) NOT NULL,
    consent_version character varying(64) NOT NULL,
    consent_at timestamp with time zone NOT NULL,
    started_by uuid NOT NULL,
    started_at timestamp with time zone NOT NULL,
    finalized_by uuid,
    finalized_at timestamp with time zone,
    failure_code character varying(64),
    identity_mode character varying(24) NOT NULL,
    CONSTRAINT face_enrollments_check CHECK (((activated_profile_id IS NULL) OR (activated_profile_id = proposed_profile_id))),
    CONSTRAINT face_enrollments_check1 CHECK ((((status)::text <> 'ACTIVE'::text) OR (activated_profile_id IS NOT NULL))),
    CONSTRAINT face_enrollments_identity_mode_check CHECK (((identity_mode)::text = 'SIMULATED_TEST'::text)),
    CONSTRAINT face_enrollments_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'ACTIVE'::character varying, 'FAILED'::character varying, 'REVOKED'::character varying])::text[])))
);


--
-- Name: face_gallery_cleanup; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.face_gallery_cleanup (
    id uuid NOT NULL,
    member_id uuid NOT NULL,
    template_ref character varying(255) NOT NULL,
    status character varying(20) NOT NULL,
    created_at timestamp with time zone NOT NULL,
    completed_at timestamp with time zone,
    CONSTRAINT face_gallery_cleanup_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'DONE'::character varying, 'MANUAL_REQUIRED'::character varying])::text[])))
);


--
-- Name: face_revocations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.face_revocations (
    idempotency_key uuid NOT NULL,
    member_id uuid NOT NULL,
    profile_id uuid NOT NULL,
    revoked_by uuid NOT NULL,
    revoked_at timestamp with time zone NOT NULL
);


--
-- Name: facial_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facial_profiles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    template_ref character varying(255) NOT NULL,
    status character varying(10) DEFAULT 'ACTIVE'::character varying NOT NULL,
    enrolled_at timestamp with time zone DEFAULT now() NOT NULL,
    revoked_at timestamp with time zone,
    CONSTRAINT ck_facial_revoked CHECK ((((status)::text = 'REVOKED'::text) = (revoked_at IS NOT NULL))),
    CONSTRAINT ck_facial_status CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'REVOKED'::character varying])::text[])))
);


--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flyway_schema_history (
    installed_rank integer NOT NULL,
    version character varying(50),
    description character varying(200) NOT NULL,
    type character varying(20) NOT NULL,
    script character varying(1000) NOT NULL,
    checksum integer,
    installed_by character varying(100) NOT NULL,
    installed_on timestamp without time zone DEFAULT now() NOT NULL,
    execution_time integer NOT NULL,
    success boolean NOT NULL
);


--
-- Name: member_account_activation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_account_activation (
    user_id uuid NOT NULL,
    user_role character varying(10) DEFAULT 'MEMBER'::character varying NOT NULL,
    otp_digest character varying(100),
    otp_expires_at timestamp with time zone,
    attempts smallint DEFAULT 0 NOT NULL,
    send_window_started_at timestamp with time zone NOT NULL,
    send_count smallint NOT NULL,
    last_sent_at timestamp with time zone NOT NULL,
    grant_digest character(64),
    grant_expires_at timestamp with time zone,
    completed_at timestamp with time zone,
    CONSTRAINT ck_activation_completed CHECK (((completed_at IS NULL) OR ((otp_digest IS NULL) AND (grant_digest IS NULL)))),
    CONSTRAINT ck_activation_phase CHECK (((otp_digest IS NULL) OR (grant_digest IS NULL))),
    CONSTRAINT ck_grant_pair CHECK (((grant_digest IS NULL) = (grant_expires_at IS NULL))),
    CONSTRAINT ck_otp_pair CHECK (((otp_digest IS NULL) = (otp_expires_at IS NULL))),
    CONSTRAINT member_account_activation_attempts_check CHECK (((attempts >= 0) AND (attempts <= 5))),
    CONSTRAINT member_account_activation_send_count_check CHECK (((send_count >= 1) AND (send_count <= 5))),
    CONSTRAINT member_account_activation_user_role_check CHECK (((user_role)::text = 'MEMBER'::text))
);


--
-- Name: members; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.members (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    user_role character varying(10) DEFAULT 'MEMBER'::character varying NOT NULL,
    full_name character varying(150) NOT NULL,
    dob date,
    gender character varying(20),
    phone character varying(20),
    avatar_url character varying(500),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_members_user_role CHECK (((user_role)::text = 'MEMBER'::text))
);


--
-- Name: membership_initial_activations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.membership_initial_activations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    membership_id uuid NOT NULL,
    payment_transaction_id uuid NOT NULL,
    idempotency_key uuid NOT NULL,
    request_fingerprint character(64) NOT NULL,
    receipt_ref character varying(100) NOT NULL,
    receipt_key character varying(100) NOT NULL,
    confirmed_by_user_id uuid NOT NULL,
    confirmed_at timestamp with time zone NOT NULL,
    listed_price_snapshot numeric(12,2) NOT NULL,
    duration_days_snapshot integer NOT NULL,
    currency character(3) NOT NULL,
    note character varying(500),
    response_snapshot jsonb NOT NULL,
    CONSTRAINT ck_m03_currency CHECK ((currency = 'VND'::bpchar)),
    CONSTRAINT ck_m03_duration CHECK ((duration_days_snapshot > 0)),
    CONSTRAINT ck_m03_fingerprint CHECK ((request_fingerprint ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT ck_m03_listed_price CHECK ((listed_price_snapshot >= (0)::numeric)),
    CONSTRAINT ck_m03_receipt_ref CHECK ((length(btrim((receipt_ref)::text)) > 0)),
    CONSTRAINT ck_m03_response CHECK ((jsonb_typeof(response_snapshot) = 'object'::text))
);


--
-- Name: membership_paid_periods; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.membership_paid_periods (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    membership_id uuid NOT NULL,
    plan_id uuid NOT NULL,
    plan_name_snapshot character varying(100),
    source character varying(24) NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    amount_snapshot numeric(12,2),
    duration_days_snapshot integer,
    currency character(3),
    payment_transaction_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT membership_paid_periods_amount_snapshot_check CHECK ((amount_snapshot >= (0)::numeric)),
    CONSTRAINT membership_paid_periods_check CHECK ((end_date >= start_date)),
    CONSTRAINT membership_paid_periods_check1 CHECK ((((source)::text = 'LEGACY_AGGREGATE'::text) OR ((payment_transaction_id IS NOT NULL) AND (plan_name_snapshot IS NOT NULL) AND (amount_snapshot IS NOT NULL) AND (duration_days_snapshot IS NOT NULL) AND (currency IS NOT NULL) AND ((end_date - start_date) = (duration_days_snapshot - 1))))),
    CONSTRAINT membership_paid_periods_currency_check CHECK ((currency = 'VND'::bpchar)),
    CONSTRAINT membership_paid_periods_duration_days_snapshot_check CHECK ((duration_days_snapshot > 0)),
    CONSTRAINT membership_paid_periods_source_check CHECK (((source)::text = ANY ((ARRAY['LEGACY_AGGREGATE'::character varying, 'INITIAL_COUNTER'::character varying, 'RENEWAL'::character varying])::text[])))
);


--
-- Name: membership_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.membership_plans (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    duration_days integer NOT NULL,
    price numeric(12,2) NOT NULL,
    status character varying(10) DEFAULT 'ACTIVE'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_plan_duration CHECK ((duration_days > 0)),
    CONSTRAINT ck_plan_price CHECK ((price >= (0)::numeric)),
    CONSTRAINT ck_plan_status CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'INACTIVE'::character varying])::text[])))
);


--
-- Name: memberships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.memberships (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    plan_id uuid NOT NULL,
    start_date date,
    expiry_date date,
    status character varying(20) DEFAULT 'PENDING_ACTIVATION'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_membership_dates CHECK ((expiry_date >= start_date)),
    CONSTRAINT ck_membership_dates_required CHECK ((((status)::text = 'PENDING_ACTIVATION'::text) OR ((start_date IS NOT NULL) AND (expiry_date IS NOT NULL)))),
    CONSTRAINT ck_membership_status CHECK (((status)::text = ANY ((ARRAY['PENDING_ACTIVATION'::character varying, 'ACTIVE'::character varying, 'SUSPENDED'::character varying, 'EXPIRED'::character varying, 'CANCELLED'::character varying])::text[])))
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    type character varying(50) NOT NULL,
    title character varying(200) NOT NULL,
    body text,
    read_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: payment_transactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_transactions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid NOT NULL,
    plan_id uuid NOT NULL,
    membership_id uuid,
    provider character varying(30) DEFAULT 'SIMULATOR'::character varying NOT NULL,
    provider_ref character varying(100) NOT NULL,
    amount numeric(12,2) NOT NULL,
    status character varying(10) DEFAULT 'PENDING'::character varying NOT NULL,
    processed_at timestamp with time zone,
    period_start date,
    period_end date,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_payment_amount CHECK ((amount >= (0)::numeric)),
    CONSTRAINT ck_payment_period CHECK ((((period_start IS NULL) = (period_end IS NULL)) AND (period_end >= period_start))),
    CONSTRAINT ck_payment_status CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'SUCCESS'::character varying, 'FAILED'::character varying, 'CANCELLED'::character varying, 'REFUNDED'::character varying])::text[])))
);


--
-- Name: personal_trainers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.personal_trainers (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    user_role character varying(10) DEFAULT 'PT'::character varying NOT NULL,
    full_name character varying(150) NOT NULL,
    bio text,
    specialization character varying(200),
    experience_summary text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_pt_user_role CHECK (((user_role)::text = 'PT'::text))
);


--
-- Name: pt_account_activation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pt_account_activation (
    user_id uuid NOT NULL,
    user_role character varying(10) DEFAULT 'PT'::character varying NOT NULL,
    otp_digest character varying(100),
    otp_expires_at timestamp with time zone,
    attempts smallint DEFAULT 0 NOT NULL,
    send_window_started_at timestamp with time zone NOT NULL,
    send_count smallint NOT NULL,
    last_sent_at timestamp with time zone NOT NULL,
    grant_digest character(64),
    grant_expires_at timestamp with time zone,
    completed_at timestamp with time zone,
    CONSTRAINT ck_activation_completed CHECK (((completed_at IS NULL) OR ((otp_digest IS NULL) AND (grant_digest IS NULL)))),
    CONSTRAINT ck_activation_phase CHECK (((otp_digest IS NULL) OR (grant_digest IS NULL))),
    CONSTRAINT ck_grant_pair CHECK (((grant_digest IS NULL) = (grant_expires_at IS NULL))),
    CONSTRAINT ck_otp_pair CHECK (((otp_digest IS NULL) = (otp_expires_at IS NULL))),
    CONSTRAINT pt_account_activation_attempts_check CHECK (((attempts >= 0) AND (attempts <= 5))),
    CONSTRAINT pt_account_activation_send_count_check CHECK (((send_count >= 1) AND (send_count <= 5))),
    CONSTRAINT pt_account_activation_user_role_check CHECK (((user_role)::text = 'PT'::text))
);


--
-- Name: renewal_payment_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.renewal_payment_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    event_key uuid NOT NULL,
    payment_id uuid NOT NULL,
    request_fingerprint character(64) NOT NULL,
    reported_status character varying(10) NOT NULL,
    supplied_provider_ref character varying(100) NOT NULL,
    supplied_amount numeric(12,2) NOT NULL,
    supplied_currency character(3) NOT NULL,
    outcome character varying(40) NOT NULL,
    error_code character varying(64),
    http_status integer NOT NULL,
    actor_user_id uuid NOT NULL,
    checked_at timestamp with time zone NOT NULL,
    response_snapshot jsonb NOT NULL,
    CONSTRAINT renewal_payment_events_http_status_check CHECK ((http_status = ANY (ARRAY[200, 409]))),
    CONSTRAINT renewal_payment_events_reported_status_check CHECK (((reported_status)::text = ANY ((ARRAY['SUCCESS'::character varying, 'FAILED'::character varying, 'CANCELLED'::character varying])::text[]))),
    CONSTRAINT renewal_payment_events_request_fingerprint_check CHECK ((request_fingerprint ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT renewal_payment_events_response_snapshot_check CHECK ((jsonb_typeof(response_snapshot) = 'object'::text)),
    CONSTRAINT renewal_payment_events_supplied_amount_check CHECK ((supplied_amount >= (0)::numeric))
);


--
-- Name: renewal_payment_quotes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.renewal_payment_quotes (
    payment_id uuid NOT NULL,
    member_id uuid NOT NULL,
    membership_id uuid NOT NULL,
    plan_id uuid NOT NULL,
    idempotency_key uuid NOT NULL,
    request_fingerprint character(64) NOT NULL,
    plan_name_snapshot character varying(100) NOT NULL,
    amount_snapshot numeric(12,2) NOT NULL,
    duration_days_snapshot integer NOT NULL,
    currency character(3) NOT NULL,
    fulfillment_status character varying(32) DEFAULT 'NOT_APPLIED'::character varying NOT NULL,
    reconciliation_reason character varying(64),
    applied_period_id uuid,
    created_at timestamp with time zone NOT NULL,
    CONSTRAINT renewal_payment_quotes_amount_snapshot_check CHECK ((amount_snapshot >= (0)::numeric)),
    CONSTRAINT renewal_payment_quotes_check CHECK ((((fulfillment_status)::text = 'APPLIED'::text) = (applied_period_id IS NOT NULL))),
    CONSTRAINT renewal_payment_quotes_check1 CHECK ((((fulfillment_status)::text = 'RECONCILIATION_REQUIRED'::text) = (reconciliation_reason IS NOT NULL))),
    CONSTRAINT renewal_payment_quotes_currency_check CHECK ((currency = 'VND'::bpchar)),
    CONSTRAINT renewal_payment_quotes_duration_days_snapshot_check CHECK ((duration_days_snapshot > 0)),
    CONSTRAINT renewal_payment_quotes_fulfillment_status_check CHECK (((fulfillment_status)::text = ANY ((ARRAY['NOT_APPLIED'::character varying, 'APPLIED'::character varying, 'RECONCILIATION_REQUIRED'::character varying])::text[]))),
    CONSTRAINT renewal_payment_quotes_request_fingerprint_check CHECK ((request_fingerprint ~ '^[0-9a-f]{64}$'::text))
);


--
-- Name: renewal_result_keys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.renewal_result_keys (
    event_key uuid NOT NULL,
    payment_id uuid NOT NULL,
    first_fingerprint character(64) NOT NULL,
    created_at timestamp with time zone NOT NULL,
    CONSTRAINT renewal_result_keys_first_fingerprint_check CHECK ((first_fingerprint ~ '^[0-9a-f]{64}$'::text))
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email character varying(255) NOT NULL,
    password_hash character varying(255) NOT NULL,
    role character varying(10) NOT NULL,
    status character varying(10) DEFAULT 'ACTIVE'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_users_email_format CHECK ((POSITION(('@'::text) IN (email)) > 1)),
    CONSTRAINT ck_users_role CHECK (((role)::text = ANY ((ARRAY['MEMBER'::character varying, 'PT'::character varying, 'ADMIN'::character varying])::text[]))),
    CONSTRAINT ck_users_status CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'SUSPENDED'::character varying, 'DISABLED'::character varying])::text[])))
);


--
-- Name: workout_completions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.workout_completions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    item_id uuid NOT NULL,
    member_id uuid NOT NULL,
    status character varying(15) NOT NULL,
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_completion_status CHECK (((status)::text = ANY ((ARRAY['COMPLETED'::character varying, 'NOT_COMPLETED'::character varying])::text[]))),
    CONSTRAINT ck_completion_time CHECK ((((status)::text = 'COMPLETED'::text) = (completed_at IS NOT NULL)))
);


--
-- Name: workout_plan_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.workout_plan_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    workout_plan_id uuid NOT NULL,
    exercise_name character varying(200) NOT NULL,
    instructions text,
    sort_order integer DEFAULT 0 NOT NULL
);


--
-- Name: workout_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.workout_plans (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    pt_id uuid NOT NULL,
    member_id uuid NOT NULL,
    title character varying(200) NOT NULL,
    status character varying(10) DEFAULT 'ACTIVE'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ck_workout_plan_status CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'ARCHIVED'::character varying])::text[])))
);


--
-- Data for Name: attendance_records; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.attendance_records (id, member_id, checked_in_at, source, kiosk_id, dedupe_key, created_at) FROM stdin;
e219f8cb-1bd4-4c88-aec8-37d987af016a	61974572-9783-462e-ac1b-d98c75d61302	2026-11-27 23:14:13.726302+00	FACE	local-kiosk-no-liveness	kiosk:8d86a2f9-3a68-4016-9d19-338bfc215dfa	2026-11-27 23:14:13.717086+00
195c8177-4bc7-4805-8e7d-73c04d545224	61974572-9783-462e-ac1b-d98c75d61302	2026-11-30 08:57:22.160415+00	FACE	local-kiosk-no-liveness	kiosk:a2ac3cc4-ccb8-43e5-8ff0-65e7e6bb41eb	2026-11-30 08:57:22.140587+00
6394422f-5194-4e42-b079-7c2c83ed7821	61974572-9783-462e-ac1b-d98c75d61302	2026-11-30 11:13:27.949732+00	FACE	local-kiosk-no-liveness	kiosk:853936f9-44bd-4af9-8d99-5e8326af6784	2026-11-30 11:13:27.94583+00
626a4fc8-ab7a-4df3-a2d5-39cfb1eaaa30	61974572-9783-462e-ac1b-d98c75d61302	2026-12-01 12:39:19.615437+00	FACE	local-kiosk-no-liveness	kiosk:cb0fd9af-fc81-4e6e-8275-b28bf72eefd2	2026-12-01 12:39:19.614328+00
a20c2e20-7cd2-41e7-aee4-da48af790f7b	61974572-9783-462e-ac1b-d98c75d61302	2026-12-01 13:20:37.261792+00	FACE	local-kiosk-no-liveness	kiosk:bcd90909-1aea-41c0-bc3b-e08031a9d412	2026-12-01 13:20:37.259531+00
\.


--
-- Data for Name: audit_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.audit_logs (id, actor_user_id, actor_type, action, entity_type, entity_id, details, correlation_id, created_at) FROM stdin;
f7e3e593-caf7-42d0-81ee-bb13b30f9fc9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ca823811-9c6f-41aa-b80e-fe64e19f30d7	{"role": "MEMBER"}	\N	2026-11-26 13:23:29.088252+00
6909b66d-27cc-46c6-9d3f-394075b30599	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	86c25451-5e5f-4585-a905-0cd832a7cf69	{"role": "MEMBER"}	\N	2026-11-26 13:27:00.876873+00
1aaa50ca-b17e-433f-8080-842029961de2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	840e34c9-4e0d-4374-9689-856ed450e7d2	{"role": "PT"}	\N	2026-11-26 13:41:33.823226+00
7cbfb762-64a9-4013-a029-d7497ea549ce	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	5ada617d-4719-4d67-bcc9-cd97885b1cb9	{"role": "MEMBER"}	\N	2026-11-26 13:58:45.536216+00
cca5436d-3847-45c5-bc51-6e910e079a60	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ffbc032d-2405-4a38-837c-bd17dcd56d5d	{"role": "MEMBER"}	\N	2026-11-26 16:56:39.321324+00
ae6fd091-a81e-45fc-bc7e-ec4696b4b424	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	7e06e6af-ce94-44c9-b3da-cb2609147395	{"role": "MEMBER"}	\N	2026-11-26 17:05:11.226569+00
615a68f4-73dd-4432-b8b6-08df332a70f9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	7e06e6af-ce94-44c9-b3da-cb2609147395	\N	\N	2026-11-26 17:05:11.501035+00
8468746c-1da1-4d0b-aeae-27799ee3720d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	7e06e6af-ce94-44c9-b3da-cb2609147395	\N	\N	2026-11-26 17:05:12.073401+00
979f7249-65cf-4b1b-a091-728779179c61	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	b16929b3-d03a-4c10-b9e3-9d433c142996	{"role": "MEMBER"}	\N	2026-11-26 17:27:47.858934+00
bd4064e8-adbd-404e-8f53-2110430fa49a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	b16929b3-d03a-4c10-b9e3-9d433c142996	\N	\N	2026-11-26 17:27:48.388432+00
9f1df154-de17-4193-a01f-70e900244a2d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	ca823811-9c6f-41aa-b80e-fe64e19f30d7	\N	\N	2026-11-26 17:33:21.145072+00
e2d1d737-253f-4f9b-8ac1-67dc06139d97	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	86c25451-5e5f-4585-a905-0cd832a7cf69	\N	\N	2026-11-26 17:33:23.203794+00
6428c9e4-e7fd-439d-ad51-4013e1359c99	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	ffbc032d-2405-4a38-837c-bd17dcd56d5d	\N	\N	2026-11-26 17:33:48.358033+00
b91bee33-4f7f-4253-9685-3ff096ae0e87	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	ffbc032d-2405-4a38-837c-bd17dcd56d5d	\N	\N	2026-11-26 17:35:16.900089+00
71faa7f2-f6fd-40b9-9f89-613cd9eac41f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	7c7b45f8-29fb-4c45-a7d7-ce3f42c75f0d	{"paymentId": "08ed9c4f-c43b-407e-8df6-44625973fc82", "activationId": "7677cb6a-10d4-4628-9551-c203dfcd355f"}	1e11b9b9-3d03-42e6-9ba4-4cc5dc09437d	2026-11-26 18:31:58.708122+00
3c5cec97-fbc6-45e3-b17b-0b8932bdb359	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	PLAN_UPDATED	MEMBERSHIP_PLAN	1f0f4132-e67f-48d5-8dcf-b047a2270e3c	\N	\N	2026-11-26 18:33:40.909786+00
07b50441-f5cb-4e20-a507-503d02dc0126	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	PLAN_DELETED	MEMBERSHIP_PLAN	1f0f4132-e67f-48d5-8dcf-b047a2270e3c	\N	\N	2026-11-26 18:33:41.207435+00
06fbc185-a65d-4984-910c-30c81d00f079	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	88864cad-7865-43cf-8afe-a898bb46798d	{"eventId": "07f55eec-d13c-434d-8b11-d332c4155247", "outcome": "APPLIED"}	\N	2026-11-27 12:44:20.610937+00
6eee199d-b63a-4cd9-82d4-8d25e1dbb69e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	c4ff6c98-b595-4859-903a-50644380ecf0	{"eventId": "bbd71c2d-efb3-4bdf-a3da-a9e1eb05f012", "outcome": "APPLIED"}	\N	2026-11-27 13:44:12.361198+00
1b6f5efc-e809-4592-9cf2-cc990c82f7b2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_CANCELLED	PAYMENT	04be7c2c-2f38-496c-85eb-96a12ed1082a	{"eventId": "9fd1c159-bb75-4772-97e8-45d2a59a296e", "outcome": "CANCELLED"}	\N	2026-11-27 13:44:34.26203+00
f72d080d-6918-4ee1-9439-99d88f093dff	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ae7e2b6b-e3ea-4df8-b1a7-2893324a932e	{"role": "MEMBER"}	\N	2026-11-27 13:58:14.824099+00
a3462c8c-3d9f-4bd7-9ffa-b9fbfde5e890	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	a77446ef-3117-41d0-b06f-bb3a25c90176	{"paymentId": "88f598d9-bb47-4588-8c8d-d3a49436fe3f", "activationId": "fcd3f4d5-114d-4c96-868a-ccf292e851ae"}	4f929253-92ac-43ff-9c92-add96dc6a817	2026-11-27 13:58:15.193173+00
f43a4018-b0a6-449e-803d-51eec0d06c7b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	bfe1462b-75c0-462f-87c3-7b15d6b1b2e1	{"role": "MEMBER"}	\N	2026-11-27 16:03:23.942046+00
11c82e51-3378-4302-bbd5-8a7205d0fc05	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_DELETED	USER	bfe1462b-75c0-462f-87c3-7b15d6b1b2e1	\N	\N	2026-11-27 16:03:43.928917+00
df93056d-9b3a-4675-bd24-399b7930e7ea	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	dd1314a6-f95d-4193-a55b-c9468cfb6aa4	{"role": "MEMBER"}	\N	2026-11-27 16:21:20.293455+00
d36b9935-c28f-4f30-936d-a0370441f462	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	06c51614-203a-443d-a4ec-80256fc77911	{"paymentId": "5a992f46-432f-497c-9cb4-74b4a42073ea", "activationId": "e6c9f269-d6f3-4e5f-8b6c-ecf2108fc576"}	d80b8f7f-63e9-4746-83cf-d16932cfa9c9	2026-11-27 16:21:20.55421+00
96df5c6a-3616-448e-a5d5-d2dd9b1c51de	dd1314a6-f95d-4193-a55b-c9468cfb6aa4	USER	MEMBER_ACCOUNT_ACTIVATED	USER	dd1314a6-f95d-4193-a55b-c9468cfb6aa4	\N	\N	2026-11-27 17:35:25.437242+00
2b31ef7a-e4f6-4ffb-bdf9-2a41f7e8332e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	{"eventId": "b4fd45d8-a03d-4f20-8d87-93e66f8b11c7", "outcome": "APPLIED"}	\N	2026-11-27 22:31:45.435919+00
78e29b6c-9922-4bc6-91d8-b41bd9968256	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	9d7b3efb-92c3-4146-b66d-9e5be3daef52	{"eventId": "77c2684c-7bd4-4a66-a7bd-8b69d02847fa", "outcome": "APPLIED"}	\N	2026-11-27 22:31:48.08372+00
a5a79dfd-6a53-4039-9b57-d263ad0397fa	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	5a692fc9-1c6e-4561-9085-5315a34e8351	{"role": "PT"}	\N	2026-11-27 23:09:43.418601+00
8e3053f1-88cb-4af8-a4c2-3e2f63b21d56	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	5a692fc9-1c6e-4561-9085-5315a34e8351	\N	\N	2026-11-28 02:47:48.194556+00
aa08e913-8d4d-4702-9e99-ef5143161041	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	dd1314a6-f95d-4193-a55b-c9468cfb6aa4	\N	\N	2026-11-28 03:40:43.9307+00
b98733f9-1ec8-44a5-a979-b736a80650b6	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	5a692fc9-1c6e-4561-9085-5315a34e8351	\N	\N	2026-11-28 03:40:53.937177+00
b13a2b3c-db6b-4ed5-9be9-6d9e3b54b0be	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_CANCELLED	PAYMENT	c66e8696-77c5-474b-9af8-a975e50c300d	{"eventId": "20b39132-f7c5-435e-a5a7-d428f7a865a7", "outcome": "CANCELLED"}	\N	2026-11-30 11:32:33.057769+00
2a0e53d6-baaa-4a74-946a-0857bd536b0a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	66e79b6a-7331-419f-a527-305117d30767	{"role": "PT"}	\N	2026-12-01 13:03:26.475656+00
b5e2a150-52bc-4098-a973-4b0468273e6d	66e79b6a-7331-419f-a527-305117d30767	USER	PT_ACCOUNT_ACTIVATED	USER	66e79b6a-7331-419f-a527-305117d30767	\N	\N	2026-12-01 13:03:27.016994+00
4e3b0bba-d614-4910-9888-7e4500a87f90	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	86ef1b58-df5d-4111-a052-2ae5acedb2e5	{"role": "PT"}	\N	2026-12-01 13:03:27.216119+00
f2ba8385-9876-433d-a9e3-e25d56f8e2b7	86ef1b58-df5d-4111-a052-2ae5acedb2e5	USER	PT_ACCOUNT_ACTIVATED	USER	86ef1b58-df5d-4111-a052-2ae5acedb2e5	\N	\N	2026-12-01 13:03:27.516556+00
72eaf3d0-1284-4633-bded-c774386ab959	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ceb9cd66-15ce-423a-a02f-eab7c67fca84	{"role": "PT"}	\N	2026-12-01 13:03:27.735818+00
e49e3270-3dd1-4ed1-94b8-0a5b75633aa4	ceb9cd66-15ce-423a-a02f-eab7c67fca84	USER	PT_ACCOUNT_ACTIVATED	USER	ceb9cd66-15ce-423a-a02f-eab7c67fca84	\N	\N	2026-12-01 13:03:28.065772+00
1b2a826c-cd2f-426e-b325-dc86bb880a51	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	57c6cf44-4469-4a1e-bb26-817f100de1fe	{"role": "PT"}	\N	2026-12-01 13:03:28.250282+00
2a5a23a0-604b-4685-b825-80c84deb3b08	57c6cf44-4469-4a1e-bb26-817f100de1fe	USER	PT_ACCOUNT_ACTIVATED	USER	57c6cf44-4469-4a1e-bb26-817f100de1fe	\N	\N	2026-12-01 13:03:28.54793+00
3ce7dac3-f9bd-4366-b32b-5ff88b8b94ea	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	{"role": "PT"}	\N	2026-12-01 13:03:28.731071+00
c156a747-2112-4344-bf07-ea8ddca4243f	48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	USER	PT_ACCOUNT_ACTIVATED	USER	48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	\N	\N	2026-12-01 13:03:29.067464+00
15eb58b7-dc7d-4589-ab00-3d3c29deca0d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	2b864803-4f86-44ef-8690-cb92a339357a	{"role": "PT"}	\N	2026-12-01 13:03:29.26351+00
efa7d1fa-eaea-4593-ac33-6f2314d1e5f6	2b864803-4f86-44ef-8690-cb92a339357a	USER	PT_ACCOUNT_ACTIVATED	USER	2b864803-4f86-44ef-8690-cb92a339357a	\N	\N	2026-12-01 13:03:29.547741+00
6ce7888e-da25-4e93-9090-e328b02fc350	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	3d4a21e6-2deb-478c-91fd-375bb88e320a	{"role": "PT"}	\N	2026-12-01 13:03:29.725419+00
e1fce271-784c-4636-accc-ef8bae46bbe1	3d4a21e6-2deb-478c-91fd-375bb88e320a	USER	PT_ACCOUNT_ACTIVATED	USER	3d4a21e6-2deb-478c-91fd-375bb88e320a	\N	\N	2026-12-01 13:03:29.995912+00
657a87b4-33a9-4a76-87f2-062d1cabb49a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	{"role": "PT"}	\N	2026-12-01 13:03:30.190649+00
d484db98-81fb-4a97-bb2f-fe296818741b	c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	USER	PT_ACCOUNT_ACTIVATED	USER	c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	\N	\N	2026-12-01 13:03:30.503954+00
6108fcbf-ea85-4611-a34c-cbbd663f6e48	\N	USER	PT_ACCOUNT_ACTIVATED	USER	5a692fc9-1c6e-4561-9085-5315a34e8351	\N	\N	2026-11-27 23:17:12.909339+00
61bae863-58c0-4b3a-b6fb-4552a9a303e4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	3f23fd9c-52bb-4687-831a-44c005be1e32	{"role": "PT"}	\N	2026-12-01 13:03:30.687513+00
ab070f22-835c-4f11-9ac6-94ef9e7c9569	3f23fd9c-52bb-4687-831a-44c005be1e32	USER	PT_ACCOUNT_ACTIVATED	USER	3f23fd9c-52bb-4687-831a-44c005be1e32	\N	\N	2026-12-01 13:03:30.956626+00
6130f940-bc6e-40aa-bd66-8d03720f167a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	{"role": "PT"}	\N	2026-12-01 13:03:31.131092+00
9af6c103-1890-4e6b-8f4e-49d65a752d49	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	{"role": "PT"}	\N	2026-12-01 13:03:31.632586+00
354e33c8-7ea6-4916-9296-35a24d70f742	fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	USER	PT_ACCOUNT_ACTIVATED	USER	fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	\N	\N	2026-12-01 13:03:31.937351+00
accb6869-46f1-4f70-8083-9007c6b7d521	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	144cdb83-f91e-4455-9651-b2300e8f3dd2	{"role": "PT"}	\N	2026-12-01 13:03:32.136434+00
16b84c20-85db-4e52-ad1c-3e6f4d49a274	144cdb83-f91e-4455-9651-b2300e8f3dd2	USER	PT_ACCOUNT_ACTIVATED	USER	144cdb83-f91e-4455-9651-b2300e8f3dd2	\N	\N	2026-12-01 13:03:32.418663+00
58bd6c5c-4481-4409-8e3c-410d27e32525	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ceec9e25-3475-4dad-86da-56904465b24c	{"role": "PT"}	\N	2026-12-01 13:03:32.599511+00
1fdd8a63-0b6e-4bc4-b472-5dcd228492e3	ceec9e25-3475-4dad-86da-56904465b24c	USER	PT_ACCOUNT_ACTIVATED	USER	ceec9e25-3475-4dad-86da-56904465b24c	\N	\N	2026-12-01 13:03:32.90149+00
7173f950-17d8-4ed7-baec-3fc6a264a1e8	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	82a27e41-b83f-4bce-9fca-ac7226b27bff	{"role": "PT"}	\N	2026-12-01 13:03:33.069009+00
ed2a73a4-06f5-4d86-84b9-e7e36779059e	82a27e41-b83f-4bce-9fca-ac7226b27bff	USER	PT_ACCOUNT_ACTIVATED	USER	82a27e41-b83f-4bce-9fca-ac7226b27bff	\N	\N	2026-12-01 13:03:33.330578+00
5fd016e1-2d45-454c-b835-f6cb0bfe6e06	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	{"role": "PT"}	\N	2026-12-01 13:03:33.491542+00
b304dd52-7b7e-4960-8928-2b0b8006aa76	7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	USER	PT_ACCOUNT_ACTIVATED	USER	7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	\N	\N	2026-12-01 13:03:33.763865+00
9195762f-f140-4e30-a7c1-0149ae3901b7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	25202b97-433a-4831-be66-71518d4ff3cf	{"role": "PT"}	\N	2026-12-01 13:03:33.947951+00
211b958b-9ca0-4aa0-9918-e8b8171eb00d	25202b97-433a-4831-be66-71518d4ff3cf	USER	PT_ACCOUNT_ACTIVATED	USER	25202b97-433a-4831-be66-71518d4ff3cf	\N	\N	2026-12-01 13:03:34.255106+00
0f4bfe11-c5b8-45ec-8545-c34f63e83c30	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	07011457-729b-4a17-ad7a-49054116a8ab	{"role": "PT"}	\N	2026-12-01 13:03:34.413808+00
3f11a219-cdf7-47a8-ab18-6daf9fad6294	07011457-729b-4a17-ad7a-49054116a8ab	USER	PT_ACCOUNT_ACTIVATED	USER	07011457-729b-4a17-ad7a-49054116a8ab	\N	\N	2026-12-01 13:03:34.67163+00
5c9e53cf-b509-4421-8d58-245d008bee5e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	789df510-832e-403c-9f81-afb81be18ac4	{"role": "PT"}	\N	2026-12-01 13:03:34.830544+00
2e5817d5-3184-43c9-a034-7ef5ccc18b22	789df510-832e-403c-9f81-afb81be18ac4	USER	PT_ACCOUNT_ACTIVATED	USER	789df510-832e-403c-9f81-afb81be18ac4	\N	\N	2026-12-01 13:03:35.133556+00
51143c4d-84ba-4cd8-9138-180d7b46a6a9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	{"role": "PT"}	\N	2026-12-01 13:03:35.316864+00
cf9637d2-a220-4269-8b00-2525f238193c	37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	USER	PT_ACCOUNT_ACTIVATED	USER	37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	\N	\N	2026-12-01 13:03:35.60077+00
4f6fc74f-3d49-49a1-9746-2d1ac59bfafd	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	6bc3e565-7f9b-400f-95be-d6a5a321f6ec	{"role": "PT"}	\N	2026-12-01 13:03:35.76083+00
db1171c2-55c1-4e6b-b1fa-285ecfab4a9c	6bc3e565-7f9b-400f-95be-d6a5a321f6ec	USER	PT_ACCOUNT_ACTIVATED	USER	6bc3e565-7f9b-400f-95be-d6a5a321f6ec	\N	\N	2026-12-01 13:03:36.022334+00
b134ea77-3b07-436c-b99c-54b23b537d2b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	a39263e0-afaf-4bed-b147-c28c9707bc3f	{"role": "MEMBER"}	\N	2026-12-01 13:03:36.18669+00
4245229c-6efa-40b9-a9a1-8e4ff5f306a6	a39263e0-afaf-4bed-b147-c28c9707bc3f	USER	MEMBER_ACCOUNT_ACTIVATED	USER	a39263e0-afaf-4bed-b147-c28c9707bc3f	\N	\N	2026-12-01 13:03:36.496418+00
6b9bd5cb-542d-4823-98c5-a95814b7e3d5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	997c12bb-2fdc-41fd-84bb-d60942d11e38	{"paymentId": "7206a9ab-1d4d-4e55-b935-4afa9bbc84ac", "activationId": "e2d9d4ea-50d3-4acb-a2a1-6f491e44d147"}	fb1476a8-1eda-4b05-823d-b3182caee92b	2026-12-01 13:03:36.709575+00
52b66df5-27be-4397-9f11-6cb8d4cab7b2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c1668192-eb1c-4081-910f-c886f55c4323	{"role": "MEMBER"}	\N	2026-12-01 13:03:36.750451+00
d2e84fc9-31b3-406f-b100-3229d6eb347e	c1668192-eb1c-4081-910f-c886f55c4323	USER	MEMBER_ACCOUNT_ACTIVATED	USER	c1668192-eb1c-4081-910f-c886f55c4323	\N	\N	2026-12-01 13:03:37.007374+00
35d259f3-0869-4271-a0d1-260a882f9add	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	7f146716-20aa-4dd6-a8a7-afd06efeaf06	{"paymentId": "cfc088ca-27be-41c8-b0cd-fb3609cbee6b", "activationId": "c09dbcb6-f75a-4e6b-bd87-a626f138c44d"}	e759eaa8-fbe0-4da4-8057-0e3212c69fbf	2026-12-01 13:03:37.195478+00
8e7c87d8-f8ee-41fb-b361-7e99a2e0c6b9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	106f36a1-7df3-4178-9932-ec066ce3572b	{"role": "MEMBER"}	\N	2026-12-01 13:03:37.242451+00
b2451525-bb6b-4fc7-98e7-129b27095aed	106f36a1-7df3-4178-9932-ec066ce3572b	USER	MEMBER_ACCOUNT_ACTIVATED	USER	106f36a1-7df3-4178-9932-ec066ce3572b	\N	\N	2026-12-01 13:03:37.516883+00
d3a11a81-fb79-485c-8cdc-33363a11fe7a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	3af87dd2-a19d-445a-a168-5bcd4d256779	{"paymentId": "c5ffac73-c23c-4a8c-a105-ed68f12240fa", "activationId": "c40ebe6b-177c-46b3-b681-5672d74c7791"}	d624c967-d7d0-42ab-b690-bb25e03947e7	2026-12-01 13:03:37.710404+00
3215298f-8627-4f8a-b0fe-c1b502d13ec2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	{"role": "MEMBER"}	\N	2026-12-01 13:03:37.74306+00
a973d22f-7f4e-459a-8c80-4aa745cdf678	4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	USER	MEMBER_ACCOUNT_ACTIVATED	USER	4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	\N	\N	2026-12-01 13:03:38.035943+00
f36c9a4a-3c93-4a53-a1eb-dc3642dd9be1	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	441c6611-2c98-4542-b7d3-fb6fb7b7c949	{"paymentId": "391210eb-a4d8-4abc-ad94-d4b2033bb7ac", "activationId": "131c9605-e8b6-4f0f-a773-c529eca67d90"}	adc3cc84-4826-47a1-82a1-fbd1cf8cd5fb	2026-12-01 13:03:38.213008+00
aa75a03e-795a-4165-bedb-c276cb5e4b4a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	80e5c8b7-701c-48d0-8f59-ecbf596779cc	{"role": "MEMBER"}	\N	2026-12-01 13:03:38.243359+00
46084f4f-61fb-4bea-a4b3-a35a319c6a71	80e5c8b7-701c-48d0-8f59-ecbf596779cc	USER	MEMBER_ACCOUNT_ACTIVATED	USER	80e5c8b7-701c-48d0-8f59-ecbf596779cc	\N	\N	2026-12-01 13:03:38.504838+00
e685e1c5-f5d1-48ad-a48c-a13c756cd6d7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	049ef4a4-e35c-4bd1-affe-b588a46ad041	{"paymentId": "644ed06d-7ae3-4562-a355-4588d832eb8e", "activationId": "344ae410-7429-40c3-b902-f654c8fe17aa"}	e013088d-ec80-4015-9fcd-b8bb9a62893b	2026-12-01 13:03:38.682846+00
32be303a-a542-4fa6-90e5-0a674fa7e154	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c1fe9f7c-0128-49c1-b32d-3d76383ec99b	{"role": "MEMBER"}	\N	2026-12-01 13:03:38.720473+00
bc440740-ca61-4921-98b8-44febf333042	c1fe9f7c-0128-49c1-b32d-3d76383ec99b	USER	MEMBER_ACCOUNT_ACTIVATED	USER	c1fe9f7c-0128-49c1-b32d-3d76383ec99b	\N	\N	2026-12-01 13:03:39.026591+00
4be496d1-2d8c-419b-90e2-530855b3ddaf	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	15e54c52-1215-4f5d-a3b7-8756d94684a9	{"paymentId": "2240c978-70c2-49f5-8b2e-51eca84a546a", "activationId": "e3082cef-59ad-4dc7-8994-cc213df584a8"}	89717857-89c2-4551-9f5f-b908bcd424ad	2026-12-01 13:03:39.214125+00
d5b15f04-251c-4397-bf89-98f186de00b4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	{"role": "MEMBER"}	\N	2026-12-01 13:03:39.251172+00
0d71a923-dc2e-4f47-9b2b-d7e390f29a6b	1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	USER	MEMBER_ACCOUNT_ACTIVATED	USER	1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	\N	\N	2026-12-01 13:03:39.5145+00
f5fe55f1-ba39-4b27-8e59-8d1fc0478b49	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	{"paymentId": "526d0e85-040a-4929-91ee-12c95c6a5f50", "activationId": "80156950-82af-4fc3-97d6-369effbf50e0"}	43407d73-e780-44ff-bce3-d33eaa9b854b	2026-12-01 13:03:39.686371+00
169f02d2-dd3e-43b3-91cf-dae6d9725f18	d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	USER	MEMBER_ACCOUNT_ACTIVATED	USER	d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	\N	\N	2026-12-01 13:03:40.000971+00
876af0b3-0a91-4cb6-a797-548e4f12bb6e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	{"paymentId": "ba7ea4e2-2508-4dde-a404-395a2b3255cb", "activationId": "cefde0d3-9808-45db-993c-54799f6bd4e2"}	87313dbc-f75a-4d48-84c6-65cfb9730efe	2026-12-01 13:03:40.243246+00
e509b90d-5fa9-4517-bb98-2fb50942aa5b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	4c6d356a-fdba-457b-83e3-764eb32b5935	{"role": "MEMBER"}	\N	2026-12-01 13:03:40.285355+00
c5925c7e-61d5-40fc-b04f-9d8c268b58c5	4c6d356a-fdba-457b-83e3-764eb32b5935	USER	MEMBER_ACCOUNT_ACTIVATED	USER	4c6d356a-fdba-457b-83e3-764eb32b5935	\N	\N	2026-12-01 13:03:40.580853+00
9c331a3b-8fc5-4ad5-a186-076144ba0372	26a3343d-feff-418c-93be-f406ad27bad3	USER	MEMBER_ACCOUNT_ACTIVATED	USER	26a3343d-feff-418c-93be-f406ad27bad3	\N	\N	2026-12-01 13:03:57.08092+00
04d19745-0bce-4868-a64d-5456506a6609	c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	USER	PT_ACCOUNT_ACTIVATED	USER	c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	\N	\N	2026-12-01 13:03:31.437617+00
0c1bd6b4-480b-4636-9438-26a636ebf5e9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	{"role": "MEMBER"}	\N	2026-12-01 13:03:39.719279+00
0c5082ea-4994-4fb4-b8f0-808d2a9cd75d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	{"role": "MEMBER"}	\N	2026-12-01 13:03:41.278717+00
01d82c06-5bf7-4df9-aca4-895549f536cc	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	99e1f992-8e43-4748-8df0-8c9f035f7b02	{"paymentId": "2bd73277-9407-4020-ab0f-a035e31ed187", "activationId": "cac076d8-cd03-4ffc-aa35-6fd076ab3778"}	ad8ec0f5-1ce7-43c2-b083-75b4dac96067	2026-12-01 13:03:42.83324+00
d9b3a1c7-21b3-4685-bd1d-276b9ec29888	3fe1625b-b7c3-45e7-b741-91c659f25c93	USER	MEMBER_ACCOUNT_ACTIVATED	USER	3fe1625b-b7c3-45e7-b741-91c659f25c93	\N	\N	2026-12-01 13:03:43.687644+00
1a991d2b-a32a-4dd6-a3c2-fbdd3ce0f91c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	f80ef847-2cb4-4cff-b286-199321fcad2e	{"paymentId": "2eb03589-e823-4c54-9fc8-42c8515ff237", "activationId": "6c284b76-792c-48fd-9d71-a7260c8b40d9"}	84c526d9-fc50-45bd-9725-c5c89b475b66	2026-12-01 13:03:44.407573+00
183c86e7-678e-4cde-80b6-21e132524a56	5678a885-c9fe-4a7d-8e08-3d0a69536d57	USER	MEMBER_ACCOUNT_ACTIVATED	USER	5678a885-c9fe-4a7d-8e08-3d0a69536d57	\N	\N	2026-12-01 13:03:45.243072+00
6bbacd23-0e2b-46ce-87c4-bff8081ecba0	81d39f09-00de-47bc-b75e-aa0587fdfa89	USER	MEMBER_ACCOUNT_ACTIVATED	USER	81d39f09-00de-47bc-b75e-aa0587fdfa89	\N	\N	2026-12-01 13:03:46.704753+00
62997319-8bf1-47c9-bc4d-1ebee0a3668b	4d32d400-3214-475c-b104-924952dfbde2	USER	MEMBER_ACCOUNT_ACTIVATED	USER	4d32d400-3214-475c-b104-924952dfbde2	\N	\N	2026-12-01 13:03:48.21934+00
6983997c-0ebd-457f-ade1-5f24d4c5d400	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	00be3e6f-ecb8-4ae5-8600-61e42a5b15e3	{"paymentId": "fb2b305e-4e95-4f8f-b946-2d3f0a9501c0", "activationId": "8257428f-4217-4900-8916-0d31cee72164"}	3ebb548b-60d6-4adb-a126-8119df3a6636	2026-12-01 13:03:49.871417+00
280510f2-b9c2-4497-96b3-caf35313c3b8	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	adbb8e45-6318-487d-a0bb-20650251f5bc	{"paymentId": "fb3112ab-2956-4821-9965-51c797c565d9", "activationId": "22e9abe3-ceb3-4d22-9ad6-d9b15b52d563"}	fc934698-226a-4e5f-8b02-11b5d73728cf	2026-12-01 13:03:51.361015+00
6f549827-107a-45b6-8234-191907ee2017	3ab09ed0-9116-43da-9e3a-be690d64acd2	USER	MEMBER_ACCOUNT_ACTIVATED	USER	3ab09ed0-9116-43da-9e3a-be690d64acd2	\N	\N	2026-12-01 13:03:52.150388+00
67f97415-c1ab-4210-b606-a285fad12307	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	f5088d0d-4e9b-4969-815d-40022662aa3a	{"paymentId": "b2989191-2f1c-4bd0-96aa-a928e977da74", "activationId": "08ffe0df-00ae-468d-a186-e5c9cfe3dffb"}	9194b5c2-010a-4fa5-9a9b-2554b16c9bce	2026-12-01 13:03:53.841845+00
df2b8c90-528a-4a9f-a559-659d22aca990	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	79e0c96a-ec0a-4877-bb24-17db9117edc1	{"paymentId": "d2999df8-2818-4854-ad7e-93d81fe64ce5", "activationId": "b9106e9b-5a23-4e16-91f1-ba688cb6eedb"}	29ab412c-7a81-4dc5-a628-810bdae1cfe0	2026-12-01 13:03:55.307936+00
701371df-0157-4c07-8928-3774e404ab36	f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	USER	MEMBER_ACCOUNT_ACTIVATED	USER	f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	\N	\N	2026-12-01 13:03:56.128138+00
9f42e8b1-9d8a-4ab9-bf61-bbac3a562493	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	7a9d6f88-fad0-4692-98e3-96e6900f05e6	{"paymentId": "836a559c-1d15-4170-b8b4-940306c1d3b5", "activationId": "46672b6e-0173-45ee-b758-2b9eb98a48d1"}	9572dcf0-b4ef-4b02-bb2e-83c6bf1ff5fa	2026-12-01 13:03:56.789668+00
9c76adad-f9c3-4ee6-8f37-18c4609fb2c8	19786b5d-a774-487d-bce4-955ecb0a427c	USER	MEMBER_ACCOUNT_ACTIVATED	USER	19786b5d-a774-487d-bce4-955ecb0a427c	\N	\N	2026-12-01 13:03:57.610766+00
368f2b99-4e79-4f1a-a151-0216a834d3ed	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	e55e85eb-a449-44c1-af24-5fbc88e34487	{"paymentId": "71b2f9f8-ee17-4a8b-ba8c-a7f8030de704", "activationId": "33862582-f51d-4399-b519-1708a3c98a9d"}	4ac42a6b-8896-4cc4-8dc9-e9f0ee29589b	2026-12-01 13:03:58.271943+00
a426628b-53e6-4812-8037-2b3f334ff2f3	4ab4c007-d3e2-4266-a462-ea4c99b19df8	USER	MEMBER_ACCOUNT_ACTIVATED	USER	4ab4c007-d3e2-4266-a462-ea4c99b19df8	\N	\N	2026-12-01 13:03:59.122965+00
6888d806-eacd-4356-a57e-f4f851c99498	89d006ac-7539-409a-ade3-0cbab45de065	USER	MEMBER_ACCOUNT_ACTIVATED	USER	89d006ac-7539-409a-ade3-0cbab45de065	\N	\N	2026-12-01 13:04:00.564314+00
f164fbb3-16c1-40e0-807a-5491b63ff11a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	559f8832-ae59-4290-9e94-212f6f46d3f8	{"paymentId": "0d5378ab-009c-4b30-b871-12da6fb1c6e5", "activationId": "1be96b97-469d-45ff-8858-a09dfd9c47e0"}	3f79ed11-1cd8-4372-bc5a-b2fa72d3e50f	2026-12-01 13:03:40.752594+00
fa9ff4ba-5927-451b-875e-b37e6824787a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	{"role": "MEMBER"}	\N	2026-12-01 13:03:40.782991+00
22cae026-2b97-484c-b06f-4f9ed6cabb1a	fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	USER	MEMBER_ACCOUNT_ACTIVATED	USER	fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	\N	\N	2026-12-01 13:03:41.043644+00
d8f1ed52-5d68-4391-8d0e-bc3f77adc7f5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	57b92f9a-6ed6-4637-a949-490006c22168	{"paymentId": "4405d397-1716-425e-88d6-24538e10a1d5", "activationId": "dd4e3fc0-5254-4f9b-a029-2f13f3cdf1ce"}	fc7c14e5-84ff-490e-a841-d10c20beddf6	2026-12-01 13:03:41.239309+00
122a238a-9627-4d9b-88a0-70cf8e797329	6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	USER	MEMBER_ACCOUNT_ACTIVATED	USER	6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	\N	\N	2026-12-01 13:03:41.590455+00
ba479049-2975-4083-aa41-48f6bce30262	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5	{"paymentId": "2f3194dc-a045-4cad-a9c6-dc86cd031ca2", "activationId": "6128b810-16ca-4a7a-b511-4a56725a8363"}	d3a8a352-1310-4a8d-9732-bb524e8bf80c	2026-12-01 13:03:41.765091+00
4a19c170-c176-4b2e-8655-8102f06a2edf	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	d2eb8778-a214-4a76-9c1f-199cbdef030e	{"role": "MEMBER"}	\N	2026-12-01 13:03:41.796031+00
56f2c401-b752-4a85-bbf1-1a75f2d0bfab	d2eb8778-a214-4a76-9c1f-199cbdef030e	USER	MEMBER_ACCOUNT_ACTIVATED	USER	d2eb8778-a214-4a76-9c1f-199cbdef030e	\N	\N	2026-12-01 13:03:42.069549+00
bf6d79b3-22fa-47d5-9336-b7f011909575	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	bf7598b7-4248-4b01-bb15-af445cf3853b	{"paymentId": "954afe2a-4448-4c3c-9351-c4f1fe5124b0", "activationId": "99a9fcc7-f4b7-49f7-997c-d056608fc21f"}	a56240b9-4e3e-4097-9565-ad51874f8dbb	2026-12-01 13:03:42.253872+00
1788250c-0fd6-4247-b722-b2e163055cde	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	{"role": "MEMBER"}	\N	2026-12-01 13:03:42.282128+00
2b970491-1872-47e5-9cb1-5b72eec2e989	7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	USER	MEMBER_ACCOUNT_ACTIVATED	USER	7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	\N	\N	2026-12-01 13:03:42.634524+00
112ec098-2224-401b-a64f-f13277c5c95e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	130d560b-cadf-4edc-ab61-595f0aac7968	{"role": "MEMBER"}	\N	2026-12-01 13:03:42.872274+00
1b4ade6d-56e2-4ec7-8a8d-c9d9fed3cc4a	130d560b-cadf-4edc-ab61-595f0aac7968	USER	MEMBER_ACCOUNT_ACTIVATED	USER	130d560b-cadf-4edc-ab61-595f0aac7968	\N	\N	2026-12-01 13:03:43.199942+00
24a836f1-1ef9-4465-ab9c-013fb36b4e52	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	37869c63-d554-49dc-8dfa-26464cb70e24	{"paymentId": "9586b93a-feb9-4c85-b03f-fa71da379ffe", "activationId": "41eb2f7f-c7d7-457e-ac7a-e4c3e06de0cb"}	518e7da1-0f2e-422e-8cec-6e15e062be7c	2026-12-01 13:03:43.370426+00
ccd7639f-bb84-4b86-b539-84d323408050	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	3fe1625b-b7c3-45e7-b741-91c659f25c93	{"role": "MEMBER"}	\N	2026-12-01 13:03:43.399767+00
b0e1dd82-4b52-479f-89fb-95bae8e5616c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	a0e2a9c6-85f5-48a1-a7c9-3034398b8de8	{"paymentId": "8ed982d3-eb3b-41f7-9c92-665803606e67", "activationId": "65e20e7f-a62a-4085-8888-b79939852a00"}	25310752-18ca-4129-b8b1-84a9aa0ec326	2026-12-01 13:03:43.886391+00
d3b0d68e-691b-426a-8885-36363808d495	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	{"role": "MEMBER"}	\N	2026-12-01 13:03:43.922067+00
f4d35254-90f4-4860-8997-aff4359d5ba5	00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	USER	MEMBER_ACCOUNT_ACTIVATED	USER	00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	\N	\N	2026-12-01 13:03:44.219798+00
6b91840f-9db2-4b10-afce-04edaf53096f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	7d3344e1-f105-4118-af7c-5cb7bb2bc026	{"role": "MEMBER"}	\N	2026-12-01 13:03:44.446944+00
73fbc332-470e-4383-a928-37bf9b623245	7d3344e1-f105-4118-af7c-5cb7bb2bc026	USER	MEMBER_ACCOUNT_ACTIVATED	USER	7d3344e1-f105-4118-af7c-5cb7bb2bc026	\N	\N	2026-12-01 13:03:44.722334+00
11083b7f-6438-4f1c-b718-c60c4ae4e6b4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9	{"paymentId": "a72deac8-0255-4076-b8a2-a423e7db322c", "activationId": "6a7df802-528b-4a7e-82bd-ee469d8c4e5a"}	18a53f4a-7ead-4ad2-8128-888621ff35a6	2026-12-01 13:03:44.909706+00
76ff5f72-a2d0-483d-b1a9-982dab7d6b43	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	5678a885-c9fe-4a7d-8e08-3d0a69536d57	{"role": "MEMBER"}	\N	2026-12-01 13:03:44.942421+00
a603693f-e429-4a1c-aa28-bf49f87167c3	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	b1052c48-09a4-4003-a4bd-caf7276d490a	{"paymentId": "e7f4e8af-1e04-4897-999c-9b3f65d70912", "activationId": "39159546-3c22-4d06-b579-e0b93b372738"}	6d8ece87-8720-489e-ab58-50377ecb48bb	2026-12-01 13:03:45.424762+00
fba33419-9aa0-46c5-89e7-b9d345c9888f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	f0fa5232-755e-4bd1-b921-3ae98b21d23f	{"role": "MEMBER"}	\N	2026-12-01 13:03:45.458924+00
193960f5-e269-4c4e-9273-c17739a2ecab	f0fa5232-755e-4bd1-b921-3ae98b21d23f	USER	MEMBER_ACCOUNT_ACTIVATED	USER	f0fa5232-755e-4bd1-b921-3ae98b21d23f	\N	\N	2026-12-01 13:03:45.720285+00
cfc3e308-5692-4868-9df7-9e61cbacfb06	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	89f5e329-3e3e-460b-90c6-8495afca660d	{"paymentId": "c626cebf-f1b2-46e8-a4ae-0655953a677d", "activationId": "750ae54d-d1ac-42e8-8251-5f1fcd65ebc5"}	78640b34-72d6-4210-9b45-ac27122fc6f9	2026-12-01 13:03:45.884942+00
6e97f6fa-fb53-47ae-83e2-982b85339e4d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c5d72af9-2edd-4488-b4a8-f16e1eac7b10	{"role": "MEMBER"}	\N	2026-12-01 13:03:45.914913+00
3c1f9181-929c-4d96-ba3c-5c52043a1a0f	c5d72af9-2edd-4488-b4a8-f16e1eac7b10	USER	MEMBER_ACCOUNT_ACTIVATED	USER	c5d72af9-2edd-4488-b4a8-f16e1eac7b10	\N	\N	2026-12-01 13:03:46.197165+00
27204ebe-80ce-4374-b838-2213e5ff105c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	3aecf5a0-2b94-448a-8741-f3a17f2745da	{"paymentId": "71a5b5e5-987f-4c92-a596-61f9c904abba", "activationId": "9d9b2726-3ac1-4049-b632-6c6dff37f1b7"}	1a0757a7-233b-49dc-bd62-9d8d1fbde286	2026-12-01 13:03:46.399333+00
b0618abf-563b-4613-b5d2-09843d4b135f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	81d39f09-00de-47bc-b75e-aa0587fdfa89	{"role": "MEMBER"}	\N	2026-12-01 13:03:46.432322+00
149ddfcf-a436-459c-a4cc-9e7d074022c4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	28020665-bd1b-40a2-9c9a-1d3f6b54e4a3	{"paymentId": "574880a8-fecc-4643-a2d9-7577673181eb", "activationId": "2565e781-b93e-4748-8e9b-e09b866b9269"}	3ba7c6fb-4bf7-4f87-9cfe-9f8de5bfbee1	2026-12-01 13:03:46.874948+00
af2cbdb1-e2fc-426b-a5af-593640d4f0a5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	adf7bfb1-fd68-47fa-8a93-29398ba13a39	{"role": "MEMBER"}	\N	2026-12-01 13:03:46.911247+00
b7d660c5-2e78-4153-af1a-c1dcd05a45ab	adf7bfb1-fd68-47fa-8a93-29398ba13a39	USER	MEMBER_ACCOUNT_ACTIVATED	USER	adf7bfb1-fd68-47fa-8a93-29398ba13a39	\N	\N	2026-12-01 13:03:47.165782+00
0e9f88e8-e130-4017-bdc5-c47c05bb610e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	533f7b90-2d7b-41f7-8e7d-c554c44adc26	{"paymentId": "7b7f7e10-1aa6-4a08-805b-57b33a80dc59", "activationId": "43a50a8f-4a82-4ce2-87de-94ddb2542381"}	b4bfb38b-ba75-48cc-8aed-030898e91831	2026-12-01 13:03:47.351571+00
465a3fd5-54c7-431f-a7f6-1569e2aff9d7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	eced0e3b-0524-4907-b8fc-1133c8ed3cb4	{"role": "MEMBER"}	\N	2026-12-01 13:03:47.387173+00
5b8566fa-11e5-4aaf-a4b5-3e0e5319fe80	eced0e3b-0524-4907-b8fc-1133c8ed3cb4	USER	MEMBER_ACCOUNT_ACTIVATED	USER	eced0e3b-0524-4907-b8fc-1133c8ed3cb4	\N	\N	2026-12-01 13:03:47.695438+00
85ef00f3-ea54-489c-b6fb-92760539ede0	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	3de3d716-5a36-47ad-ba67-3ea341392c2c	{"paymentId": "955dd778-a05c-40d0-98f0-104954938e2f", "activationId": "75c00bc5-85fe-4935-98ef-45484da51c5c"}	809d1de9-7f30-4584-8285-86397185cf2d	2026-12-01 13:03:47.877358+00
e85a95c2-f891-4bf5-a16b-e24bcab70f0a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	4d32d400-3214-475c-b104-924952dfbde2	{"role": "MEMBER"}	\N	2026-12-01 13:03:47.907522+00
a1ebb65a-5a67-49a9-80e0-5445f0ec9699	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	31643e95-f4d7-4469-91d9-3f123c4686ef	{"paymentId": "2137b556-c457-4ab1-81b6-a925b0bdf794", "activationId": "f8b66481-c03e-4e4c-8aa6-079d5f787fbe"}	eec3d2df-4f37-4f9b-9418-3c43d1efa5a1	2026-12-01 13:03:48.389644+00
54c5d255-aea6-4170-9224-2f62ff904e8f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	b5c4d43d-c700-44bf-9621-7403863ce0f0	{"role": "MEMBER"}	\N	2026-12-01 13:03:48.422537+00
04860757-7a08-48c7-a37e-4b8ba67e72ab	b5c4d43d-c700-44bf-9621-7403863ce0f0	USER	MEMBER_ACCOUNT_ACTIVATED	USER	b5c4d43d-c700-44bf-9621-7403863ce0f0	\N	\N	2026-12-01 13:03:48.718159+00
674303c3-1a83-4002-8cd4-baa374425a3c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	\N	\N	2026-12-01 15:12:39.34204+00
38f828ee-4c1f-4b65-8203-911d7991f230	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8	{"paymentId": "52f328e4-8770-44c2-b7c7-983e1e30390d", "activationId": "1af761ff-bf54-430a-8717-fc2837603924"}	0801761d-61e5-4aca-a30e-1a176f01679d	2026-12-01 13:03:48.909277+00
819ce674-32d1-4991-8ebf-1d73e7b3dfda	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	871c3b76-a257-4628-b760-4a2c3a37e106	{"role": "MEMBER"}	\N	2026-12-01 13:03:48.942966+00
644a9da3-f51a-4865-b6a2-7c5af5834836	871c3b76-a257-4628-b760-4a2c3a37e106	USER	MEMBER_ACCOUNT_ACTIVATED	USER	871c3b76-a257-4628-b760-4a2c3a37e106	\N	\N	2026-12-01 13:03:49.228432+00
7e528d9f-eeef-46b0-87bf-282da4919657	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	6be567d3-610d-4c89-a008-eda4bfa0c250	{"paymentId": "2be44ad0-30bc-4bc5-b670-a09f611b0064", "activationId": "3c67a5e9-7e35-4264-a5ef-3ec4fee755ac"}	ece7a31d-56af-4a1d-91d0-504646893dc2	2026-12-01 13:03:49.397632+00
012afaa6-cf7d-4dbd-aa25-da84933ffebb	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	df1c21c4-a955-445f-a178-e92f3265b8d3	{"role": "MEMBER"}	\N	2026-12-01 13:03:49.431666+00
38eb8b98-87ff-4b23-8aab-211437861b0c	df1c21c4-a955-445f-a178-e92f3265b8d3	USER	MEMBER_ACCOUNT_ACTIVATED	USER	df1c21c4-a955-445f-a178-e92f3265b8d3	\N	\N	2026-12-01 13:03:49.68912+00
50133a68-1971-4f3f-86e9-8ab387420bf9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ac1b7d0b-099d-485e-895c-894ef25deda4	{"role": "MEMBER"}	\N	2026-12-01 13:03:49.907566+00
b02afd2f-a700-4edf-bc83-0abe7302f31e	ac1b7d0b-099d-485e-895c-894ef25deda4	USER	MEMBER_ACCOUNT_ACTIVATED	USER	ac1b7d0b-099d-485e-895c-894ef25deda4	\N	\N	2026-12-01 13:03:50.202786+00
1407e7a6-75eb-4080-8047-85c1975ad4be	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	dc3747cd-8bc4-4dfb-bfd4-a6beabc59078	{"paymentId": "9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a", "activationId": "a72fe540-b70a-4086-aa18-d0c518f53db4"}	e672f968-77f0-4e86-88dc-ebba2adf9c0b	2026-12-01 13:03:50.383149+00
f03c1333-d035-401b-a530-4e8bbe97c614	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	27388da6-7684-4fee-946a-c5f1a31ba4ae	{"role": "MEMBER"}	\N	2026-12-01 13:03:50.417849+00
ffedcc09-63c7-4e9e-a162-7d937167556f	27388da6-7684-4fee-946a-c5f1a31ba4ae	USER	MEMBER_ACCOUNT_ACTIVATED	USER	27388da6-7684-4fee-946a-c5f1a31ba4ae	\N	\N	2026-12-01 13:03:50.678735+00
c8a70f93-a30e-4256-a864-b05602536154	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	8e3d1156-4629-42fe-bcb5-c1d10a49ed65	{"paymentId": "252836fe-a58d-42c8-b252-cf77f9b12b14", "activationId": "d67c6f9b-d816-4251-8eb9-4db858aeb84c"}	3d134001-9690-40eb-a93a-9ff5e3c96968	2026-12-01 13:03:50.848263+00
763cd1ca-677a-4a37-ae86-d07e28b63561	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	d40d58ac-ed7f-4acd-bb90-9af46edca7a2	{"role": "MEMBER"}	\N	2026-12-01 13:03:50.879482+00
8920146f-1b97-4d91-b165-dc5dc8b58cd1	d40d58ac-ed7f-4acd-bb90-9af46edca7a2	USER	MEMBER_ACCOUNT_ACTIVATED	USER	d40d58ac-ed7f-4acd-bb90-9af46edca7a2	\N	\N	2026-12-01 13:03:51.16819+00
ad8c3f2e-2907-4bb6-ae4d-d30d4e02f4fc	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	433a1132-e188-4a54-9891-4dd2b87c4af0	{"role": "MEMBER"}	\N	2026-12-01 13:03:51.395462+00
7ea027b9-e47f-479c-b824-7f829e9d0212	433a1132-e188-4a54-9891-4dd2b87c4af0	USER	MEMBER_ACCOUNT_ACTIVATED	USER	433a1132-e188-4a54-9891-4dd2b87c4af0	\N	\N	2026-12-01 13:03:51.675083+00
1292e86c-9384-404e-a042-592e1bab4957	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	1d46eb0f-7477-43c5-b209-d4a0aefff069	{"paymentId": "6210dd21-a06b-4a1f-a17d-7c5b97cd192b", "activationId": "eeb8ede0-0af3-4b30-a958-b5c804398e10"}	6f42e65b-a98c-4fba-86fb-fddef056b8c1	2026-12-01 13:03:51.836741+00
72c6f602-e432-446c-b355-3d8414f853b1	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	3ab09ed0-9116-43da-9e3a-be690d64acd2	{"role": "MEMBER"}	\N	2026-12-01 13:03:51.868084+00
094f97e0-3587-47a0-bb41-0a80f7eed24b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	66abe0f8-28ce-40e4-be26-6057458691f8	{"paymentId": "58397d26-b2af-49c7-a765-8e455c2e4722", "activationId": "5ffef3a8-3022-4a21-beb0-0165f10bf1e9"}	e3be4e2d-e109-4505-a370-5009dbaa6fd5	2026-12-01 13:03:52.342104+00
ce706b65-7d05-4461-af5a-cc6d359222b9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	{"role": "MEMBER"}	\N	2026-12-01 13:03:52.374806+00
7343f8b4-9e28-473f-9a2f-42dbffd11b85	15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	USER	MEMBER_ACCOUNT_ACTIVATED	USER	15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	\N	\N	2026-12-01 13:03:52.671856+00
af4ee48c-3a38-471b-be3d-e025919cd20f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	20d51adf-2a21-4d58-ab8a-1873f5530242	{"paymentId": "834dcd16-30d1-4a0d-af5a-c68ab283b801", "activationId": "aaa92db6-513f-4634-9692-fbde55e1629f"}	e492bbfb-c3ec-438c-96a5-0dfb318ed535	2026-12-01 13:03:52.845716+00
4560904a-a664-4fba-95d4-40e4621a1c5c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	{"role": "MEMBER"}	\N	2026-12-01 13:03:52.879956+00
c87a27be-12ad-4767-9d91-a0182ada85f4	b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	USER	MEMBER_ACCOUNT_ACTIVATED	USER	b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	\N	\N	2026-12-01 13:03:53.154777+00
054e0a29-1148-480e-be5d-de347d4be9fe	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	ff778fb9-ba61-412c-a1d1-611c3693510e	{"paymentId": "e8be2975-ef72-43ff-994d-43d44306c0ad", "activationId": "ec3fa1bb-9446-4c0b-af59-037624d58504"}	69f68b90-c6dd-4c19-9a3e-5d312f337de4	2026-12-01 13:03:53.326233+00
89cc2638-1144-4c0d-9a5d-43f7255ddc5b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	e403dd36-845a-43fb-9eca-e11ac316f7b1	{"role": "MEMBER"}	\N	2026-12-01 13:03:53.353395+00
268b5f9a-0227-4455-954f-65a8c1c04da9	e403dd36-845a-43fb-9eca-e11ac316f7b1	USER	MEMBER_ACCOUNT_ACTIVATED	USER	e403dd36-845a-43fb-9eca-e11ac316f7b1	\N	\N	2026-12-01 13:03:53.645006+00
06567eca-2433-4b0c-9dd3-4a2718ee90f2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	078a758b-2d82-498c-a1f0-0059ad06591b	{"role": "MEMBER"}	\N	2026-12-01 13:03:53.876409+00
f3beed32-02e2-4bdc-a71a-e20639d67ee1	078a758b-2d82-498c-a1f0-0059ad06591b	USER	MEMBER_ACCOUNT_ACTIVATED	USER	078a758b-2d82-498c-a1f0-0059ad06591b	\N	\N	2026-12-01 13:03:54.140126+00
98315210-5a03-4489-b1e6-7acbccc1e308	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	d38e7006-1ff1-42c8-82e0-b8cca5ca9d61	{"paymentId": "8efd2f9e-6f02-40d7-8439-ffcb5b356c69", "activationId": "98c02244-ef11-4f3a-b600-04f399f4a687"}	66eb8c97-2ca3-49b3-b736-3ed369017af4	2026-12-01 13:03:54.307443+00
c9152b8c-d3cc-4a3b-ad1b-914080e550a4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	2e80e201-a97d-4ff0-96b7-8569407e81cd	{"role": "MEMBER"}	\N	2026-12-01 13:03:54.339372+00
d63e0744-86a5-4296-b4cb-42e1ddc0ad70	2e80e201-a97d-4ff0-96b7-8569407e81cd	USER	MEMBER_ACCOUNT_ACTIVATED	USER	2e80e201-a97d-4ff0-96b7-8569407e81cd	\N	\N	2026-12-01 13:03:54.602158+00
7d7be643-178f-4656-a2cf-7920d08739b7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e	{"paymentId": "857c8b3a-077c-4133-8d26-ec927cedc3f3", "activationId": "fdc3a7fa-5767-4f6c-835a-f79a29c90a18"}	a26a4c06-8507-4178-ab9e-c9d84a3f3e7f	2026-12-01 13:03:54.800573+00
ccc49753-b8a9-455f-87ef-d1402caa7b49	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	0045dd40-af1c-4b8d-9e56-af124cd85894	{"role": "MEMBER"}	\N	2026-12-01 13:03:54.831406+00
cf689a55-8eb5-4d18-86f1-8ee2fb0c5f9a	0045dd40-af1c-4b8d-9e56-af124cd85894	USER	MEMBER_ACCOUNT_ACTIVATED	USER	0045dd40-af1c-4b8d-9e56-af124cd85894	\N	\N	2026-12-01 13:03:55.132771+00
5024397b-c0af-40f3-98f5-ba5d2748b316	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	ec35fca8-1815-42a8-adfd-fbd84f3c16ef	{"role": "MEMBER"}	\N	2026-12-01 13:03:55.341398+00
d219a43e-dd48-4b8f-839f-5c3f251e47c8	ec35fca8-1815-42a8-adfd-fbd84f3c16ef	USER	MEMBER_ACCOUNT_ACTIVATED	USER	ec35fca8-1815-42a8-adfd-fbd84f3c16ef	\N	\N	2026-12-01 13:03:55.602616+00
2cb20a8c-8c79-471c-92c8-553944e96cd2	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	4df2ac90-6f5e-46fc-8ab8-28f84b0bf409	{"paymentId": "d0fa741c-a677-460e-9d5e-e48b034733e1", "activationId": "cc195ba2-3949-4d17-8e42-c32f054ed924"}	bd612b97-cf3d-40f7-beeb-0fbe33048150	2026-12-01 13:03:55.772529+00
9eb82ef0-42db-4d9f-a982-77a1a02532d4	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	{"role": "MEMBER"}	\N	2026-12-01 13:03:55.818307+00
9d0e6ff8-829d-4733-848c-929d0259fc7e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	9ba3f716-50ea-4eaf-a5a2-859eebc9684c	{"paymentId": "e1562c20-3331-4ead-863d-22e43d760eb1", "activationId": "8936a0c0-aaeb-4c0f-851b-c6672aba1393"}	59eaa6d4-ff19-4c71-9179-b491784d1b56	2026-12-01 13:03:56.327865+00
296a24c4-fb0b-4c12-ba9b-0fb508b8d4fa	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	{"role": "MEMBER"}	\N	2026-12-01 13:03:56.357822+00
0651ca94-a828-4e2e-bd7d-e7f4b759a700	82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	USER	MEMBER_ACCOUNT_ACTIVATED	USER	82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	\N	\N	2026-12-01 13:03:56.618895+00
03438fa0-2db4-4880-828f-3ae9a0be5081	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	26a3343d-feff-418c-93be-f406ad27bad3	{"role": "MEMBER"}	\N	2026-12-01 13:03:56.819912+00
75263356-3ac5-446c-b120-b6502cb67335	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	074fdcac-c95b-4fb0-b060-404fcd2e5e58	{"paymentId": "8ca6f0a9-8881-45ea-86d7-f28294bf9715", "activationId": "6b21ec22-c4f1-4737-a41d-7ffb6a3f2d74"}	27feb21b-ac16-4231-b023-fe94abc8ffab	2026-12-01 13:03:57.275999+00
68ed89fd-9f46-4a3d-aebd-f91243a3dc78	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	19786b5d-a774-487d-bce4-955ecb0a427c	{"role": "MEMBER"}	\N	2026-12-01 13:03:57.310272+00
213b2bb9-5c3e-452c-967b-f8c6d67a66f1	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	64bbc25d-09c1-4a11-ad56-bfcb8bc4516b	{"paymentId": "515148ca-5104-4608-ba2a-7bfc87d3b825", "activationId": "41b7e678-648b-4d8c-ab54-227064067934"}	9ebb9d87-8f34-49e5-9410-23c6e6d7bd3e	2026-12-01 13:03:57.786084+00
966be072-aaf4-4fd0-a5cd-d16433a60104	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	88b5aa1e-21e7-49a1-81c1-72129ca06914	{"role": "MEMBER"}	\N	2026-12-01 13:03:57.818352+00
78fb3043-83da-411e-8f0a-a3cce0265341	88b5aa1e-21e7-49a1-81c1-72129ca06914	USER	MEMBER_ACCOUNT_ACTIVATED	USER	88b5aa1e-21e7-49a1-81c1-72129ca06914	\N	\N	2026-12-01 13:03:58.09225+00
b44200d8-ee61-430a-8341-828c46fffb15	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	{"role": "MEMBER"}	\N	2026-12-01 13:03:58.30229+00
91f4a29e-37fb-463d-9086-1a405e2520be	c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	USER	MEMBER_ACCOUNT_ACTIVATED	USER	c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	\N	\N	2026-12-01 13:03:58.597352+00
47fd7b6a-2123-4d82-b842-fd0e66b63e39	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	7694fb91-9729-4505-8ea0-5e86be04c155	{"paymentId": "b9f8acb4-35a7-4d4b-bf6c-9987f34708eb", "activationId": "3a7ac14f-3366-49e0-a1c8-2741c60f8c20"}	b7dafbc6-1905-4c5c-9fa4-c2574d267fcb	2026-12-01 13:03:58.785846+00
5ca7a7b0-e9ce-4fee-97a8-abdc3f9723b9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	4ab4c007-d3e2-4266-a462-ea4c99b19df8	{"role": "MEMBER"}	\N	2026-12-01 13:03:58.856744+00
b657710e-e5d0-486d-b742-d8ab7afd4b89	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	aebcb4e4-1003-4abb-abbe-097490991cc8	{"paymentId": "dc222f4e-da04-4c00-aaa9-c6973caed211", "activationId": "ce49d57a-47a4-457e-a93f-5d4fee342b32"}	1690d5dc-6821-428b-80b0-4824cb6904f1	2026-12-01 13:03:59.286767+00
44607e6b-2ff3-4d2e-9c85-26070d4e6221	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	85c8b844-5bef-49f7-b5fd-322ea70ffbef	{"role": "MEMBER"}	\N	2026-12-01 13:03:59.317388+00
45c4496d-e184-42d0-8768-e8dc470f349c	85c8b844-5bef-49f7-b5fd-322ea70ffbef	USER	MEMBER_ACCOUNT_ACTIVATED	USER	85c8b844-5bef-49f7-b5fd-322ea70ffbef	\N	\N	2026-12-01 13:03:59.579333+00
ce839579-3e9b-4dc0-abbe-482e4b0f548c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	cbabc6be-df1b-42e0-a932-1d11a03ae6c0	{"paymentId": "9e483583-2a8c-4445-90f6-3fa4bb205ecc", "activationId": "ca287a9d-74c1-4a03-ba4b-9fac94fa0022"}	40bae5e2-2a99-41e9-8caa-a30274109a2e	2026-12-01 13:03:59.767251+00
13001757-6609-4276-92f0-2f7e32166b09	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	10308e23-dc8d-4362-b4a3-9eeb50a77751	{"role": "MEMBER"}	\N	2026-12-01 13:03:59.803758+00
7f04dcd6-eea3-4a76-8f58-82cc07ab7dca	10308e23-dc8d-4362-b4a3-9eeb50a77751	USER	MEMBER_ACCOUNT_ACTIVATED	USER	10308e23-dc8d-4362-b4a3-9eeb50a77751	\N	\N	2026-12-01 13:04:00.106589+00
3104e0f0-6b13-4fd5-b688-f5a1403f79d1	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	aff98e1f-82c2-4aaa-a65f-fe4ef3a63130	{"paymentId": "802670d1-bae5-42d6-8a01-364e2da693f4", "activationId": "e5e3a060-5616-4e6e-bc00-bb2c280ea01c"}	1808bd17-1483-4a71-89fb-3f507271e00a	2026-12-01 13:04:00.267539+00
2edbd0b2-f9ba-4793-88cc-171463396040	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	89d006ac-7539-409a-ade3-0cbab45de065	{"role": "MEMBER"}	\N	2026-12-01 13:04:00.302505+00
f1f55afd-63e2-42fd-bcd8-b70b9873d116	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	098356a4-13f4-4256-9124-a3bf671b31bf	{"paymentId": "3e3244f8-35c4-4647-9237-0f0d6175eb24", "activationId": "054335e8-025c-4b0b-aa0d-023807d00927"}	69829b6e-8c87-4761-abf6-341196407694	2026-12-01 13:04:00.72466+00
32dacd96-4a7f-4c9c-959f-e4b38dfb3ef7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_CREATED_PENDING_ACTIVATION	USER	83aed336-9799-46de-b948-1b0f8ad48367	{"role": "MEMBER"}	\N	2026-12-01 13:04:00.757451+00
115835e7-d8a6-4843-a5c0-26f2b1f53c82	83aed336-9799-46de-b948-1b0f8ad48367	USER	MEMBER_ACCOUNT_ACTIVATED	USER	83aed336-9799-46de-b948-1b0f8ad48367	\N	\N	2026-12-01 13:04:01.057944+00
24697bc7-fbdb-4122-87b6-0c432bb9e2cd	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	MEMBERSHIP_INITIAL_ACTIVATED	MEMBERSHIP	0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16	{"paymentId": "39fd01c6-5deb-4703-b290-caf125ff11f1", "activationId": "b182e355-ed47-4402-acfa-3b23e0dd2e94"}	d59ef752-1870-4ad0-b311-d36aa06494cf	2026-12-01 13:04:01.253654+00
04f65743-c463-4fb7-9ee4-8a6c90cf6baf	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	5e20f11a-3991-4b3a-aab6-a209e02e1d4b	{"eventId": "dc758e19-0e8b-4f3f-9cb0-37689cc4ff1c", "outcome": "APPLIED"}	\N	2026-12-01 13:04:13.27025+00
d3ed7751-3661-4223-a870-1f92906f2e3b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	665c3022-840e-4c9a-8223-8dd1ad1b88ff	{"eventId": "12b98e48-71a1-4a0d-b429-5dff851326aa", "outcome": "APPLIED"}	\N	2026-12-01 13:04:13.447766+00
24b1f454-b40b-47d1-9fb3-e4fb02b5a9e0	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	05ea796e-e356-487b-b692-76dd4bd55140	{"eventId": "c1d58098-101b-4da5-96f3-588835cd390f", "outcome": "APPLIED"}	\N	2026-12-01 13:04:13.599852+00
7102c79d-911e-47c7-b3d0-fe5eccfca9e7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	{"eventId": "26d2a61d-c334-4476-bed5-1cb918486d45", "outcome": "APPLIED"}	\N	2026-12-01 13:04:13.757703+00
9dc2defd-2680-475c-ae7e-821ca6244361	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	{"eventId": "0b6757ce-db4c-48ff-a526-61c9523840cb", "outcome": "APPLIED"}	\N	2026-12-01 13:04:13.90471+00
bb80979a-d33d-4802-8a7f-65fe0bae2420	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_FAILED	PAYMENT	bfd67acd-93e9-40af-9a53-5ef0f88579ac	{"eventId": "7e55950e-c91f-42a2-9eb6-a92daf480cd5", "outcome": "FAILED"}	\N	2026-12-01 13:04:14.293064+00
5dc13295-10f7-43d7-ad3f-2dd3f867267c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_CANCELLED	PAYMENT	c518f1b3-8a05-4bb5-8077-8fa226738bb4	{"eventId": "24dc5b80-7e3f-4c9a-b252-6dac3009423a", "outcome": "CANCELLED"}	\N	2026-12-01 13:04:14.458515+00
69a52aad-34cd-43e4-9ef7-7beea5eddc71	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	PLAN_ARCHIVED	MEMBERSHIP_PLAN	82500f01-572f-4bff-938e-c4b19229e1fe	\N	\N	2026-12-01 13:22:27.34984+00
8cd8c3ab-879b-41c0-ae0e-310edfa554f5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_CANCELLED	PAYMENT	b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	{"eventId": "2699a7c5-c5f9-4ea7-9304-9b5435de9aef", "outcome": "CANCELLED"}	\N	2026-12-01 13:22:42.215197+00
66bdae4c-3dd0-499d-9b3b-632951e51826	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	SIMULATOR_PAYMENT_SUCCESS	PAYMENT	344629d6-18b3-448c-bd8e-2816fe135d52	{"eventId": "9007cd25-bba6-4b14-ad9d-fd68892bf84c", "outcome": "APPLIED"}	\N	2026-12-01 14:16:09.872041+00
7cd83c1c-2a36-4f70-9e95-1f760d10397b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	a39263e0-afaf-4bed-b147-c28c9707bc3f	\N	\N	2026-12-01 15:12:38.778976+00
472e3663-a057-449f-a68a-c81984766ee1	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c1668192-eb1c-4081-910f-c886f55c4323	\N	\N	2026-12-01 15:12:38.920135+00
319d26da-844f-4715-8f20-0fc8255e30f0	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	106f36a1-7df3-4178-9932-ec066ce3572b	\N	\N	2026-12-01 15:12:38.947779+00
8c8b1c00-de11-4b97-a74f-93bb5f0e7bbe	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	\N	\N	2026-12-01 15:12:38.973729+00
ecfac573-993e-483b-8fee-258aece0cccb	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	80e5c8b7-701c-48d0-8f59-ecbf596779cc	\N	\N	2026-12-01 15:12:39.005717+00
ca957db2-c2ee-475c-9ace-1099d0b33e31	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c1fe9f7c-0128-49c1-b32d-3d76383ec99b	\N	\N	2026-12-01 15:12:39.038799+00
220a24db-4035-4fcc-a9ed-5462585845cb	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	\N	\N	2026-12-01 15:12:39.070983+00
7128970a-b690-46e6-b6e6-540d7b29a1e6	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	\N	\N	2026-12-01 15:12:39.10249+00
9dabb70d-8bdf-476f-9098-63519cb1d87f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	4c6d356a-fdba-457b-83e3-764eb32b5935	\N	\N	2026-12-01 15:12:39.131935+00
b598fa99-8522-487f-8a8a-a1e0ff47ac3b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	\N	\N	2026-12-01 15:12:39.16183+00
2e78d0ec-2b2c-4352-be0d-4fab26483ceb	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	\N	\N	2026-12-01 15:12:39.188478+00
1b33f75a-7cf0-4472-98e2-42a1c55cd490	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	d2eb8778-a214-4a76-9c1f-199cbdef030e	\N	\N	2026-12-01 15:12:39.226175+00
894d9dc1-0320-44eb-a4cc-9efce39c4e8d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	\N	\N	2026-12-01 15:12:39.252948+00
8f44ab1b-28be-44c3-97e0-9adfcc942784	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	130d560b-cadf-4edc-ab61-595f0aac7968	\N	\N	2026-12-01 15:12:39.288256+00
ed542584-f9d1-47a9-a25c-272394903e48	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	3fe1625b-b7c3-45e7-b741-91c659f25c93	\N	\N	2026-12-01 15:12:39.316654+00
abb2129c-008f-495e-a5ca-4a3d2b613ede	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	7d3344e1-f105-4118-af7c-5cb7bb2bc026	\N	\N	2026-12-01 15:12:39.366785+00
a96b6df2-05cd-4282-acc1-ea3384d7bbe9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	5678a885-c9fe-4a7d-8e08-3d0a69536d57	\N	\N	2026-12-01 15:12:39.411479+00
32e776de-4cea-43df-a237-783a335ec9ef	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	f0fa5232-755e-4bd1-b921-3ae98b21d23f	\N	\N	2026-12-01 15:12:39.437324+00
956e8caf-b80d-4490-935c-8519efd5b75e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c5d72af9-2edd-4488-b4a8-f16e1eac7b10	\N	\N	2026-12-01 15:12:39.473173+00
246fdf68-4d8e-4af5-9d6f-8b33e846c7cd	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	81d39f09-00de-47bc-b75e-aa0587fdfa89	\N	\N	2026-12-01 15:12:39.519659+00
6febf19e-93aa-4775-bf28-6e21d484f081	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	adf7bfb1-fd68-47fa-8a93-29398ba13a39	\N	\N	2026-12-01 15:12:39.546347+00
6920de60-03e9-42c4-8c8d-d3ef0cc48445	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	eced0e3b-0524-4907-b8fc-1133c8ed3cb4	\N	\N	2026-12-01 15:12:39.573353+00
f9cdc1a6-3fd3-4e1c-a593-a12f7f7dd797	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	4d32d400-3214-475c-b104-924952dfbde2	\N	\N	2026-12-01 15:12:39.601775+00
31baf8cc-5c3a-4721-b7df-fbca18e5f5a5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	b5c4d43d-c700-44bf-9621-7403863ce0f0	\N	\N	2026-12-01 15:12:39.631099+00
0c782bc6-d178-4f32-b0e8-709efe2c73a5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	871c3b76-a257-4628-b760-4a2c3a37e106	\N	\N	2026-12-01 15:12:39.660187+00
fc782938-3e2d-490f-bf86-eace4a51ede8	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	df1c21c4-a955-445f-a178-e92f3265b8d3	\N	\N	2026-12-01 15:12:39.687422+00
8ad866e2-719e-451c-991d-f57360624891	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	ac1b7d0b-099d-485e-895c-894ef25deda4	\N	\N	2026-12-01 15:12:39.715016+00
4025d47d-1d58-4adb-be0d-6194ce58e52e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	27388da6-7684-4fee-946a-c5f1a31ba4ae	\N	\N	2026-12-01 15:12:39.738384+00
41b1b0cc-b79b-42ac-ae30-fda4668833af	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	d40d58ac-ed7f-4acd-bb90-9af46edca7a2	\N	\N	2026-12-01 15:12:39.76401+00
45b99091-997b-452b-8455-48287bfa948b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	433a1132-e188-4a54-9891-4dd2b87c4af0	\N	\N	2026-12-01 15:12:39.810238+00
c8fd3198-3af6-45f2-9cff-038848480a23	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	3ab09ed0-9116-43da-9e3a-be690d64acd2	\N	\N	2026-12-01 15:12:39.835431+00
fb279414-86c9-4b7c-be8e-c444f898e1c9	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	\N	\N	2026-12-01 15:12:39.872989+00
6ccd94bb-9bda-405e-bbe3-d4758b866277	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	\N	\N	2026-12-01 15:12:39.917797+00
86e151c5-e779-4bf9-b35e-575108cad78c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	e403dd36-845a-43fb-9eca-e11ac316f7b1	\N	\N	2026-12-01 15:12:39.941206+00
687e759d-ed99-4c6f-840f-bb4e1d6e001b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	078a758b-2d82-498c-a1f0-0059ad06591b	\N	\N	2026-12-01 15:12:39.966951+00
da3340e0-8dd8-4c7c-8392-4b559277b237	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	2e80e201-a97d-4ff0-96b7-8569407e81cd	\N	\N	2026-12-01 15:12:40.012105+00
0982da73-ce3f-4c4c-b245-9d12656dad17	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	0045dd40-af1c-4b8d-9e56-af124cd85894	\N	\N	2026-12-01 15:12:40.057526+00
1596e535-731e-4c15-a236-0e32168fc180	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	ec35fca8-1815-42a8-adfd-fbd84f3c16ef	\N	\N	2026-12-01 15:12:40.105169+00
d58dcaed-f3e2-4cd6-9e80-c038309bbc1f	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	\N	\N	2026-12-01 15:12:40.131561+00
19189757-bfa1-472c-9641-00e154c7ad20	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	\N	\N	2026-12-01 15:12:40.162445+00
185277f3-935a-4533-9af9-03f6dc081275	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	26a3343d-feff-418c-93be-f406ad27bad3	\N	\N	2026-12-01 15:12:40.1916+00
4d414575-8cdd-4518-a16a-5215e0a17370	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	19786b5d-a774-487d-bce4-955ecb0a427c	\N	\N	2026-12-01 15:12:40.220878+00
9dc9a5f2-29fc-4bf2-8942-22e6c7ef5691	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	88b5aa1e-21e7-49a1-81c1-72129ca06914	\N	\N	2026-12-01 15:12:40.246153+00
e190c3f3-d947-4e33-8380-f2ec67b75f74	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	\N	\N	2026-12-01 15:12:40.271302+00
e3a2b3f7-5a6e-4104-b6fc-5bf462a91a83	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	4ab4c007-d3e2-4266-a462-ea4c99b19df8	\N	\N	2026-12-01 15:12:40.297045+00
39f49c5e-9e9b-4a70-9f20-0f2a6690034b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	85c8b844-5bef-49f7-b5fd-322ea70ffbef	\N	\N	2026-12-01 15:12:40.326016+00
562ba4cf-cd36-4f37-8ff3-ba717fcfe150	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	10308e23-dc8d-4362-b4a3-9eeb50a77751	\N	\N	2026-12-01 15:12:40.353405+00
5cbf450a-a1f2-4c02-a2c3-2f3c299ee75a	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	89d006ac-7539-409a-ade3-0cbab45de065	\N	\N	2026-12-01 15:12:40.382839+00
f4e4b37c-e439-4b4b-9b1c-5672e9f3c79e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	83aed336-9799-46de-b948-1b0f8ad48367	\N	\N	2026-12-01 15:12:40.413167+00
8d600a3d-7f17-48fb-aa4d-77f45ef49460	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	66e79b6a-7331-419f-a527-305117d30767	\N	\N	2026-12-01 15:12:40.441239+00
696fbd2c-e537-4ada-a3dc-fa301c873c5d	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	86ef1b58-df5d-4111-a052-2ae5acedb2e5	\N	\N	2026-12-01 15:12:40.479461+00
8e25f0eb-6bb5-47dc-b100-4bd952ff6816	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	ceb9cd66-15ce-423a-a02f-eab7c67fca84	\N	\N	2026-12-01 15:12:40.533519+00
00d16cac-b5a8-4c67-8aa6-ea00522c8490	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	57c6cf44-4469-4a1e-bb26-817f100de1fe	\N	\N	2026-12-01 15:12:40.5666+00
83e6a2e7-4b1f-4af4-a856-f39523a297a5	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	\N	\N	2026-12-01 15:12:40.60199+00
994c2a68-a8e8-4f82-86a5-68e95c288ce7	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	2b864803-4f86-44ef-8690-cb92a339357a	\N	\N	2026-12-01 15:12:40.65635+00
bda06796-b54a-45da-a14a-300aed929a1b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	3d4a21e6-2deb-478c-91fd-375bb88e320a	\N	\N	2026-12-01 15:12:40.691799+00
147a269e-66fa-4ded-a1a3-7ce978a20cf6	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	\N	\N	2026-12-01 15:12:40.730722+00
a4fcf5f8-b393-4b2e-80cd-0ddf812cc86b	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	3f23fd9c-52bb-4687-831a-44c005be1e32	\N	\N	2026-12-01 15:12:40.767423+00
a58c7014-8aa5-486a-8c37-b25cd4a45f30	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	\N	\N	2026-12-01 15:12:40.801335+00
1002d183-6f85-4971-be7f-9baffab95d7c	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	\N	\N	2026-12-01 15:12:40.838349+00
2be49c7f-0d27-495f-8a79-18da6c2ba282	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	144cdb83-f91e-4455-9651-b2300e8f3dd2	\N	\N	2026-12-01 15:12:40.874568+00
9785e482-d447-464d-8b86-f8b0240fe95e	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	ceec9e25-3475-4dad-86da-56904465b24c	\N	\N	2026-12-01 15:12:40.910025+00
458c873a-cdaa-4e83-a834-fa5c3f86d5bb	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	82a27e41-b83f-4bce-9fca-ac7226b27bff	\N	\N	2026-12-01 15:12:40.946218+00
3cb2d813-becc-49d0-9c14-06077341a341	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	\N	\N	2026-12-01 15:12:40.980673+00
d6e6116f-dda8-4298-b3a9-b8da1fe85abd	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	25202b97-433a-4831-be66-71518d4ff3cf	\N	\N	2026-12-01 15:12:41.040597+00
d751bce4-d686-4daa-bf9e-12e476f49564	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	07011457-729b-4a17-ad7a-49054116a8ab	\N	\N	2026-12-01 15:12:41.076729+00
6bee7a8c-19a0-4853-840d-30eb50499ccf	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	789df510-832e-403c-9f81-afb81be18ac4	\N	\N	2026-12-01 15:12:41.11488+00
abda26b9-827e-4be4-b6e9-ad4f4b757992	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	\N	\N	2026-12-01 15:12:41.150429+00
f8cfa7cd-c231-4055-bc89-35da21d32b92	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	USER	ACCOUNT_UPDATED	USER	6bc3e565-7f9b-400f-95be-d6a5a321f6ec	\N	\N	2026-12-01 15:12:41.188753+00
\.


--
-- Data for Name: availability_slots; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.availability_slots (id, pt_id, start_at, end_at, status, version, created_at, updated_at) FROM stdin;
a52f505d-37db-4e8f-8edb-9e3283772b24	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.561801+00	2026-12-01 13:04:01.561801+00
59b28d57-a06d-4f8e-9568-8696e1a70fb3	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.596357+00	2026-12-01 13:04:01.596357+00
8e5630a6-85cf-4f3f-ab53-6b6b4bc77b14	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.631212+00	2026-12-01 13:04:01.631212+00
66af31e6-1681-4e72-8f55-e1659ca43f9a	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.833781+00	2026-12-01 13:04:01.833781+00
33785b57-98f7-422d-9483-f8b7327823f2	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.871121+00	2026-12-01 13:04:01.871121+00
f629f24b-68c1-4aa6-983c-798aabaed74b	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:01.905418+00	2026-12-01 13:04:01.905418+00
09529d3e-a6b9-4d91-95e7-73e3d71f685e	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.1577+00	2026-12-01 13:04:02.1577+00
e2ba33d6-ca56-4783-aec4-633fa728f30e	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.202746+00	2026-12-01 13:04:02.202746+00
7ed6a7e9-4c06-4dac-b38f-c42f00dbe9af	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.23816+00	2026-12-01 13:04:02.23816+00
c0d2eded-227b-44bf-b061-f1221a7ed926	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.450752+00	2026-12-01 13:04:02.450752+00
83b78484-0c8b-4001-a3a4-b62484558b17	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.4837+00	2026-12-01 13:04:02.4837+00
5f1b8a3f-7096-460c-901e-6e9b5a3b2cb8	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.520972+00	2026-12-01 13:04:02.520972+00
79ff5ab9-e14e-4c0a-8db2-acdb6240d08e	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.733121+00	2026-12-01 13:04:02.733121+00
9e5e511d-b791-45e7-adee-c57784e3572b	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.766223+00	2026-12-01 13:04:02.766223+00
05fad044-5f56-495e-bd30-9fc17780ac61	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:02.803131+00	2026-12-01 13:04:02.803131+00
ad40e778-475c-4a6d-8674-c64c6a0e2014	b6155359-7517-4154-a086-a77f93fd6058	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.038821+00	2026-12-01 13:04:03.038821+00
c5f62785-cf85-4e62-8822-2d352b5824f4	b6155359-7517-4154-a086-a77f93fd6058	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.078027+00	2026-12-01 13:04:03.078027+00
94728d0a-123d-4860-a10a-772b901f7bd5	b6155359-7517-4154-a086-a77f93fd6058	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.117156+00	2026-12-01 13:04:03.117156+00
fb04269e-5b01-43f6-b8ff-405e438dbc46	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.385861+00	2026-12-01 13:04:03.385861+00
02673a30-7834-43ac-86c4-c26919c14d07	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.430575+00	2026-12-01 13:04:03.430575+00
863e20f8-288f-41fc-a60a-2895d80f3a27	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.467482+00	2026-12-01 13:04:03.467482+00
aaab7ccb-8e8a-4be0-a4da-cb6cf70c9c1b	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.706655+00	2026-12-01 13:04:03.706655+00
b0a6d3dc-7ae2-41d4-9fa6-167ffadc0ed2	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.739668+00	2026-12-01 13:04:03.739668+00
d216e6fe-ada0-4288-89d0-7503e181325f	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:03.771494+00	2026-12-01 13:04:03.771494+00
eeb85077-6568-46fd-9c54-0916426f5539	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.037356+00	2026-12-01 13:04:04.037356+00
b07d411c-e8a3-45d6-903d-2fc9b15d8e0d	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.070907+00	2026-12-01 13:04:04.070907+00
43af9e97-abad-448a-97be-7b6c53711a54	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.101354+00	2026-12-01 13:04:04.101354+00
fba8e8a3-eb63-4bd0-bd22-29e8866b812a	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.310491+00	2026-12-01 13:04:04.310491+00
f82d23fe-5670-43aa-a061-f0e23e0ca801	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.342279+00	2026-12-01 13:04:04.342279+00
96db9fc0-abff-441f-8160-eed378303f30	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.376592+00	2026-12-01 13:04:04.376592+00
4470b7dc-b206-41a8-b7b9-01d3d302b417	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.529282+00	2026-12-01 13:04:04.529282+00
e461da80-b8ee-4f7b-aa3b-0bfd8c8edf53	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.565656+00	2026-12-01 13:04:04.565656+00
1f7ab9e6-ae1b-4ecf-b8f1-27bbaadc6b85	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.600175+00	2026-12-01 13:04:04.600175+00
43f71cca-a1ac-4490-869a-5a91f20c7df2	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.635631+00	2026-12-01 13:04:04.635631+00
80ddf6dc-c069-4e55-a319-e61c66241b06	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:01.7284+00	2026-12-01 13:04:07.457281+00
b9d66fe1-ebad-466d-a8b4-e30d93f7e291	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:02.0117+00	2026-12-01 13:04:07.591469+00
1aca1ffd-7f2e-4d31-a409-674082e1cb1d	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:02.350565+00	2026-12-01 13:04:07.722656+00
cd882ebf-a00f-449b-93c1-c48cd4136a45	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:02.629392+00	2026-12-01 13:04:07.848147+00
2bdae278-33dd-45c2-a6b5-f0b3129a892c	b6155359-7517-4154-a086-a77f93fd6058	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:02.924137+00	2026-12-01 13:04:07.972195+00
844a4b3c-b794-4de2-a22c-c08165657f6e	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:03.245502+00	2026-12-01 13:04:08.095758+00
83501630-5dd5-452e-b7d5-da164f2ee4a0	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:03.589713+00	2026-12-01 13:04:08.246739+00
60ae2782-2e13-4c99-8774-68b8f80f7b16	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:03.931613+00	2026-12-01 13:04:08.39172+00
965bff84-22ec-43df-b90d-3dd56281091a	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:04.206652+00	2026-12-01 13:04:08.546751+00
1c770a7b-3fc5-43a4-aec1-087285739378	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:04.488552+00	2026-12-01 13:04:08.676634+00
ab627f10-4e63-40ff-838b-abc7cd34b86e	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:01.489648+00	2026-12-01 13:04:10.014993+00
7509889e-02fd-4d80-be67-375e448c4bd2	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:01.762351+00	2026-12-01 13:04:10.139376+00
23e956f1-8d3b-469c-861f-d98eeaa00e72	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:02.064165+00	2026-12-01 13:04:10.267526+00
7b1caeb2-10e2-4aa5-b8c9-3452e82c29c2	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:02.383786+00	2026-12-01 13:04:10.387806+00
549f1f99-a511-4b01-a528-7d654f02f06a	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:02.66549+00	2026-12-01 13:04:10.504206+00
ce2de962-b294-4ee0-8d49-db683a0dd8a8	b6155359-7517-4154-a086-a77f93fd6058	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:02.959238+00	2026-12-01 13:04:10.643613+00
c749f733-0198-4fb7-8bf8-0dbe6a151523	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:03.287645+00	2026-12-01 13:04:10.784827+00
4c83c34c-7fe2-43b0-94ca-6bb4b3eeade7	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:03.638461+00	2026-12-01 13:04:10.923972+00
257807ca-0c36-4725-9a4e-18fefef2b771	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:03.968947+00	2026-12-01 13:04:11.066649+00
a7ae3fc5-5a22-47b7-9704-5409f43d6fcb	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	BOOKED	1	2026-12-01 13:04:04.24335+00	2026-12-01 13:04:11.190295+00
9eb07235-b1bc-4a69-9f5a-ac1d8c660a9d	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:01.524475+00	2026-12-01 13:04:11.374857+00
e2accc9f-cc3d-4aa4-8d12-b26573ed0057	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:01.797213+00	2026-12-01 13:04:11.576197+00
93695928-a19b-423d-b6d9-93b6ec58d0b3	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:02.110542+00	2026-12-01 13:04:11.745048+00
6b981618-19e2-45f5-a2d3-3d4e1c4bf1ec	c1098e65-ec21-4b98-8253-f72561942e4f	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:02.414758+00	2026-12-01 13:04:11.943789+00
67cb9bd7-0f2b-45a8-bdd8-7fe26b8216c8	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:02.700351+00	2026-12-01 13:04:12.139927+00
3c547d33-5911-4fcc-947e-df9c3713061b	b6155359-7517-4154-a086-a77f93fd6058	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:02.995877+00	2026-12-01 13:04:12.341396+00
7b333514-1fbb-4683-90b9-ff9b9e846f74	596ddd06-7d98-4431-866d-39301d5243cf	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:03.32977+00	2026-12-01 13:04:12.522808+00
6db4c0b4-a8fb-428a-aba1-14906f9a7e47	e6ae3278-2076-4d49-b849-c08b9d153035	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:03.672587+00	2026-12-01 13:04:12.692756+00
d2349beb-372a-4415-8446-cdee67921663	c988d008-6440-4fc1-a8b7-1420f4a4be60	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:04.002771+00	2026-12-01 13:04:12.864828+00
822a633b-d862-4780-8cd1-fa6575f6d668	896d6d52-1eeb-44cc-9419-155779738bba	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	2	2026-12-01 13:04:04.27608+00	2026-12-01 13:04:13.064856+00
18bcce4e-02a1-4f70-b4b4-2df45d7c2b53	e01f0cc7-45bf-4f29-be83-42291ec76cdf	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.672174+00	2026-12-01 13:04:04.672174+00
45170bff-8dca-4068-a02f-b569957d82f6	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.828249+00	2026-12-01 13:04:04.828249+00
d97665d5-0254-496e-8d49-df64f48c8ccb	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.863886+00	2026-12-01 13:04:04.863886+00
ee163c3e-14ea-4c14-bb63-3dc331467ca6	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.899372+00	2026-12-01 13:04:04.899372+00
412b10e2-6aa0-4be6-a2d0-dcebf3738c83	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.932804+00	2026-12-01 13:04:04.932804+00
7822f92b-67d8-44dd-ae0c-8668ef52c8fa	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:04.964336+00	2026-12-01 13:04:04.964336+00
dbdf02f4-7790-4df5-a455-9ed55603d4dd	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.096116+00	2026-12-01 13:04:05.096116+00
635189fa-621b-477c-884e-dcf2cfd931af	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.164031+00	2026-12-01 13:04:05.164031+00
33b2d4b9-206d-4a4c-b232-650217052a26	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.196968+00	2026-12-01 13:04:05.196968+00
a104b368-5f19-42f9-b2f0-24fc309dac9a	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.235436+00	2026-12-01 13:04:05.235436+00
b08a785e-3a7c-49f9-ba88-caa14a042836	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.385745+00	2026-12-01 13:04:05.385745+00
addff0e0-2e11-4377-9849-f00d2305c6c7	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.422023+00	2026-12-01 13:04:05.422023+00
804f9cda-a194-41ff-88cf-6fc4097addb4	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.453007+00	2026-12-01 13:04:05.453007+00
6a358006-6174-4f19-a4f5-e9f8cc9fe587	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.484456+00	2026-12-01 13:04:05.484456+00
851e20aa-b579-4ae0-870a-ca120626facb	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.642079+00	2026-12-01 13:04:05.642079+00
ca8a5576-37d8-4afa-9965-77f1ecdd2bb0	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.684121+00	2026-12-01 13:04:05.684121+00
937214e1-a09a-4616-9890-46a734c7b21b	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.722677+00	2026-12-01 13:04:05.722677+00
389ff27f-0880-4b43-985f-d10764e645f7	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.76347+00	2026-12-01 13:04:05.76347+00
d02218fa-3daa-43f3-886f-f16c09b146e2	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.799224+00	2026-12-01 13:04:05.799224+00
2db1af59-c8fa-403e-b537-29f02852c5f0	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.981591+00	2026-12-01 13:04:05.981591+00
27d9371b-c405-43a0-9f2c-02daf51696ee	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.01822+00	2026-12-01 13:04:06.01822+00
afb9be73-8c00-4de8-a0b6-8407de3d3214	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.053639+00	2026-12-01 13:04:06.053639+00
3d4e7234-20ce-4d8d-a21f-198f1a31cba1	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.084838+00	2026-12-01 13:04:06.084838+00
d546034d-97aa-43f2-9ec2-a8d29d53346b	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.227668+00	2026-12-01 13:04:06.227668+00
c6ff3b5c-de8d-4974-b67d-b0221706b0a4	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.260229+00	2026-12-01 13:04:06.260229+00
af5cba63-df7b-4eed-9412-6f1548572394	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.291626+00	2026-12-01 13:04:06.291626+00
4c277172-acd2-4457-ad3a-fbbc8979d8ee	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.323285+00	2026-12-01 13:04:06.323285+00
7eb0f7ef-4014-4c30-b77f-66d878fd5e52	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.353831+00	2026-12-01 13:04:06.353831+00
ec053fb7-6800-4d7b-9486-cbbaf5531b91	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.491026+00	2026-12-01 13:04:06.491026+00
71f4cef9-5900-4bc8-8faa-654f288adc88	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.525223+00	2026-12-01 13:04:06.525223+00
9c625065-4517-4903-9cf8-7766f98c5482	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.556107+00	2026-12-01 13:04:06.556107+00
aa62af3b-2b11-4c41-a59d-f43b2583b3fd	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.625351+00	2026-12-01 13:04:06.625351+00
cc1f7d66-5cb3-45ba-aeeb-d7c1f7ff55ce	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.749231+00	2026-12-01 13:04:06.749231+00
ccf2fe5f-18ce-44b4-881d-b5388984577d	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.776528+00	2026-12-01 13:04:06.776528+00
e9309c9a-2f2c-404f-9598-7970acc55362	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.806718+00	2026-12-01 13:04:06.806718+00
19ff871b-f448-4de9-8173-8092fb408d45	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.837077+00	2026-12-01 13:04:06.837077+00
1c8cfad6-dba5-4139-b6db-c78f3f769628	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.866323+00	2026-12-01 13:04:06.866323+00
32a6d8c4-a9f3-4be0-971f-a502409abac1	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:07.016133+00	2026-12-01 13:04:07.016133+00
7aa8ff88-5174-4d00-9007-169001bb2ccd	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:07.049974+00	2026-12-01 13:04:07.049974+00
d91432ca-b6b5-49ff-9d75-758b309029bf	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-04 09:00:00+00	2026-12-04 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:07.079827+00	2026-12-01 13:04:07.079827+00
db00f8cc-6e6c-4b92-99dd-d0472652e441	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:07.115094+00	2026-12-01 13:04:07.115094+00
cd7cc9cc-15bb-46cb-84d1-4f7e68527de7	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:07.146491+00	2026-12-01 13:04:07.146491+00
2937b30f-ac82-4140-9277-3641c8cac798	8b3263b3-c795-4d95-9976-e08971ce20f4	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:01.366972+00	2026-12-01 13:04:07.263536+00
b4584a4c-4e70-499e-abd0-041726cd844e	a50abce7-0459-4a4e-b712-c3b28a1b9787	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:04.792393+00	2026-12-01 13:04:08.805262+00
597e4058-5209-4ac7-9ac5-e350b1209a0a	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:05.065201+00	2026-12-01 13:04:08.932818+00
9c7c7bf5-6e64-44b4-ad1a-9dc08b26608b	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:05.351412+00	2026-12-01 13:04:09.059965+00
72149945-df71-45d7-996d-e16f121718a9	d62c16b9-96da-433f-b704-54e1d317b06b	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:05.60907+00	2026-12-01 13:04:09.185053+00
c475b3dc-c814-4cdd-a115-e9e1ef7b92d4	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:05.91445+00	2026-12-01 13:04:09.310264+00
d0a1c79a-77b2-4838-8623-7d495eebb784	416bcd62-b602-428f-b000-3e1d5ef3f61c	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:06.194645+00	2026-12-01 13:04:09.446744+00
5faaa6fa-bf8e-4774-8159-8f782c319afc	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:06.452687+00	2026-12-01 13:04:09.629384+00
15f47209-468a-4d02-be40-a1855e11ae5d	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:06.717718+00	2026-12-01 13:04:09.771714+00
a155fcfc-e30f-4e5f-9301-1db85546aab1	26e679cf-1b5e-4047-b8e9-d5647a7572be	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.127352+00	2026-12-01 13:04:05.127352+00
0f732b6c-1939-4b4f-be44-663d543ec394	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	2026-12-05 09:00:00+00	2026-12-05 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.512313+00	2026-12-01 13:04:05.512313+00
e851083d-38f5-4a0b-8178-e0cc842fb11c	551fa04a-c20d-4036-9ca3-6364e096aa74	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	AVAILABLE	0	2026-12-01 13:04:05.948107+00	2026-12-01 13:04:05.948107+00
6c5005d2-7d24-47fe-9a4d-f206b2d46d21	61d1eb2f-7bc5-4669-9cac-b3968af346b0	2026-12-05 02:00:00+00	2026-12-05 03:30:00+00	AVAILABLE	0	2026-12-01 13:04:06.588874+00	2026-12-01 13:04:06.588874+00
7ca259df-f615-4c78-8ec1-88e6cc15fb89	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	BOOKED	1	2026-12-01 13:04:06.979915+00	2026-12-01 13:04:09.894375+00
6f15b8c3-9cc8-4e6e-a2b9-fa2de20149d3	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-02 01:00:00+00	2026-12-02 02:30:00+00	DISABLED	1	2026-12-01 14:01:27.458857+00	2026-12-01 14:01:30.652151+00
24b8bd4a-b674-464a-aa1f-a12aabfa8549	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-02 08:00:00+00	2026-12-02 09:30:00+00	AVAILABLE	0	2026-12-01 14:09:40.325381+00	2026-12-01 14:09:40.325381+00
bde1831f-4f94-40e2-bfeb-bdaa8364675d	65471fc4-6257-4f91-ac84-7cdd7576a708	2026-12-06 01:00:00+00	2026-12-06 02:30:00+00	BOOKED	1	2026-12-01 14:13:44.858935+00	2026-12-01 14:14:36.528044+00
\.


--
-- Data for Name: booking_policy; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.booking_policy (id, max_advance_days, min_notice_hours, cancel_deadline_hours, max_future_bookings, effective_from, active, updated_by, created_at, updated_at) FROM stdin;
aa81c5e8-c200-455a-b087-89901fce341d	30	1	2	5	2026-11-30 11:17:29.136506+00	t	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-11-26 21:40:47.768377+00	2026-11-30 11:17:29.122529+00
\.


--
-- Data for Name: bookings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bookings (id, member_id, pt_id, slot_id, start_at, end_at, status, cancelled_by, cancel_reason, cancelled_at, completed_at, created_at, updated_at) FROM stdin;
9df736a1-baa0-4fb1-8aeb-b86c7c5ff63c	127c899d-5a57-4db7-8581-5239a4f91e4c	8b3263b3-c795-4d95-9976-e08971ce20f4	2937b30f-ac82-4140-9277-3641c8cac798	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.263536+00	2026-12-01 13:04:07.263536+00
8f4d1a7f-0ee2-4f81-866f-f81469d7404a	a10253da-0c79-44ff-a466-caf27c5b15b0	65471fc4-6257-4f91-ac84-7cdd7576a708	80ddf6dc-c069-4e55-a319-e61c66241b06	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.457281+00	2026-12-01 13:04:07.457281+00
b00cf5a2-4dcd-4de6-8100-782864715e0c	eeaa5eef-e271-4ad2-b567-b4adca458ef8	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	b9d66fe1-ebad-466d-a8b4-e30d93f7e291	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.591469+00	2026-12-01 13:04:07.591469+00
3dcb7fc8-3f24-4ac7-9199-5c0f256df8dc	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	c1098e65-ec21-4b98-8253-f72561942e4f	1aca1ffd-7f2e-4d31-a409-674082e1cb1d	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.722656+00	2026-12-01 13:04:07.722656+00
c267fbbf-55ca-4ec8-9da7-d6a118086b1a	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	cd882ebf-a00f-449b-93c1-c48cd4136a45	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.848147+00	2026-12-01 13:04:07.848147+00
a1f92ebd-e80a-475d-bd16-e52fecec9985	c00b29c4-0d27-458a-87cf-69ec5e098f0c	b6155359-7517-4154-a086-a77f93fd6058	2bdae278-33dd-45c2-a6b5-f0b3129a892c	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:07.972195+00	2026-12-01 13:04:07.972195+00
a626fab6-d871-4aa4-b8c1-ebd88951fd63	ea2a75bd-a83a-4970-a44e-302a49b06f3c	596ddd06-7d98-4431-866d-39301d5243cf	844a4b3c-b794-4de2-a22c-c08165657f6e	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.095758+00	2026-12-01 13:04:08.095758+00
0a9fef0c-2587-4fdc-9a21-4437b165e9c1	35fbb3ad-0615-4b1b-9534-ba9e36269fce	e6ae3278-2076-4d49-b849-c08b9d153035	83501630-5dd5-452e-b7d5-da164f2ee4a0	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.246739+00	2026-12-01 13:04:08.246739+00
79b140d9-0f0b-41fb-896b-b00757880ea4	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	c988d008-6440-4fc1-a8b7-1420f4a4be60	60ae2782-2e13-4c99-8774-68b8f80f7b16	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.39172+00	2026-12-01 13:04:08.39172+00
55f07ac6-40e2-4428-a0c4-57b0fe640608	d862bd65-1397-41dd-bed9-6ad9e6394fe1	896d6d52-1eeb-44cc-9419-155779738bba	965bff84-22ec-43df-b90d-3dd56281091a	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.546751+00	2026-12-01 13:04:08.546751+00
17f01b7d-47d8-4ab3-80fc-b6f543f13c9f	4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	e01f0cc7-45bf-4f29-be83-42291ec76cdf	1c770a7b-3fc5-43a4-aec1-087285739378	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.676634+00	2026-12-01 13:04:08.676634+00
f7eb063a-6bad-4d3a-bb39-0ab435eaafcb	64e142b7-7f16-482b-b419-48e36cc2966c	a50abce7-0459-4a4e-b712-c3b28a1b9787	b4584a4c-4e70-499e-abd0-041726cd844e	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.805262+00	2026-12-01 13:04:08.805262+00
402d3b1b-62cc-4fbb-b6e0-6a00255c1258	59ee8c6e-1027-4cd1-8003-f0abe61f131f	26e679cf-1b5e-4047-b8e9-d5647a7572be	597e4058-5209-4ac7-9ac5-e350b1209a0a	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:08.932818+00	2026-12-01 13:04:08.932818+00
9d3ad24f-e554-43ff-a903-2fef45854bc3	2760171d-f3f0-4615-ba40-be2b94529060	1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	9c7c7bf5-6e64-44b4-ad1a-9dc08b26608b	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.059965+00	2026-12-01 13:04:09.059965+00
53957a36-f94e-4c86-a0b0-5325e2501d6c	9d292d6c-ad64-485a-ba27-d341d41f075b	d62c16b9-96da-433f-b704-54e1d317b06b	72149945-df71-45d7-996d-e16f121718a9	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.185053+00	2026-12-01 13:04:09.185053+00
385cdab6-e9e8-49ec-99f0-cd47467216c6	1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	551fa04a-c20d-4036-9ca3-6364e096aa74	c475b3dc-c814-4cdd-a115-e9e1ef7b92d4	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.310264+00	2026-12-01 13:04:09.310264+00
d10fae3d-21e9-4f08-bd91-4151d06e1b05	44bf9049-039f-46ed-86f1-5ef1f95d5698	416bcd62-b602-428f-b000-3e1d5ef3f61c	d0a1c79a-77b2-4838-8623-7d495eebb784	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.446744+00	2026-12-01 13:04:09.446744+00
051c3ac8-e29a-41af-9f43-abf11c6cd649	616c3412-96d3-4868-b58f-29f99b8990f5	61d1eb2f-7bc5-4669-9cac-b3968af346b0	5faaa6fa-bf8e-4774-8159-8f782c319afc	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.629384+00	2026-12-01 13:04:09.629384+00
8c6b31a0-5513-4929-90fb-ec123b8eb334	ea186826-6288-4e26-a03c-1c1090ebe38c	0ba21ab6-3957-41b6-b91e-610cc1d5cb30	15f47209-468a-4d02-be40-a1855e11ae5d	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.771714+00	2026-12-01 13:04:09.771714+00
928b512a-e5fc-42d6-b539-3b5941bb71cb	8ac4387b-97eb-40a1-8929-ba35177dae57	2eb64069-f185-4daa-bf8b-c61b14cbd2cd	7ca259df-f615-4c78-8ec1-88e6cc15fb89	2026-12-03 02:00:00+00	2026-12-03 03:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:09.894375+00	2026-12-01 13:04:09.894375+00
b87ed94b-5aff-417b-9fae-7034288b0a08	34996f1e-09d6-4846-b8d9-0bf73e1b1396	8b3263b3-c795-4d95-9976-e08971ce20f4	ab627f10-4e63-40ff-838b-abc7cd34b86e	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.014993+00	2026-12-01 13:04:10.014993+00
f1c8ee81-adc2-4eda-ab1b-9e86b6c57518	eb0fc457-2f80-44a4-9003-4c57a970cd7b	65471fc4-6257-4f91-ac84-7cdd7576a708	7509889e-02fd-4d80-be67-375e448c4bd2	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.139376+00	2026-12-01 13:04:10.139376+00
5aee10b4-1443-406f-9ec9-3790c4089bcd	425e2b6f-e0a6-41f9-978a-b4c4253e9045	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	23e956f1-8d3b-469c-861f-d98eeaa00e72	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.267526+00	2026-12-01 13:04:10.267526+00
710df7c4-4b12-487b-bc97-cf9775a2ae8f	a34f8912-6c23-4be3-a3ea-08f05a9e0a86	c1098e65-ec21-4b98-8253-f72561942e4f	7b1caeb2-10e2-4aa5-b8c9-3452e82c29c2	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.387806+00	2026-12-01 13:04:10.387806+00
a36de5a3-fcdb-4099-ab71-47d52dd1ce76	3ab2482d-b000-4e3a-94a2-af7b324582c5	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	549f1f99-a511-4b01-a528-7d654f02f06a	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.504206+00	2026-12-01 13:04:10.504206+00
9459dad6-5781-4a25-b825-398f21e3da5a	7f3b48bd-df7b-461e-9bb0-85790c01009f	b6155359-7517-4154-a086-a77f93fd6058	ce2de962-b294-4ee0-8d49-db683a0dd8a8	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.643613+00	2026-12-01 13:04:10.643613+00
5a2915e8-a334-447d-8632-1263ba2e6fb6	2e052045-bddd-4d53-879b-28694fa7c5bb	596ddd06-7d98-4431-866d-39301d5243cf	c749f733-0198-4fb7-8bf8-0dbe6a151523	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.784827+00	2026-12-01 13:04:10.784827+00
14b3f94c-a516-44ea-9cb6-430e538ec25b	37f9bca5-0fe4-48f2-b261-31a747fb5aac	e6ae3278-2076-4d49-b849-c08b9d153035	4c83c34c-7fe2-43b0-94ca-6bb4b3eeade7	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:10.923972+00	2026-12-01 13:04:10.923972+00
48387417-c187-48c4-a065-90d8b9e6e848	14ed0d8e-99b1-4240-99f0-40baab316d5f	c988d008-6440-4fc1-a8b7-1420f4a4be60	257807ca-0c36-4725-9a4e-18fefef2b771	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:11.066649+00	2026-12-01 13:04:11.066649+00
0a9ac566-68c5-4007-a481-307969e476f6	9d66cccf-4be6-4e92-80bd-814d98a2461d	896d6d52-1eeb-44cc-9419-155779738bba	a7ae3fc5-5a22-47b7-9704-5409f43d6fcb	2026-12-03 09:00:00+00	2026-12-03 10:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 13:04:11.190295+00	2026-12-01 13:04:11.190295+00
7264f5bc-42ec-45da-8999-39188f32c239	c31b0e5a-da24-4cef-8aa8-2803747b269d	8b3263b3-c795-4d95-9976-e08971ce20f4	9eb07235-b1bc-4a69-9f5a-ac1d8c660a9d	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:11.413681+00	\N	2026-12-01 13:04:11.322215+00	2026-12-01 13:04:11.374857+00
14aa9006-7401-4a91-aa2a-00b4ac54accb	0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	65471fc4-6257-4f91-ac84-7cdd7576a708	e2accc9f-cc3d-4aa4-8d12-b26573ed0057	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:11.59175+00	\N	2026-12-01 13:04:11.52057+00	2026-12-01 13:04:11.576197+00
e2e9dbbe-4446-44b5-a14d-af1698f0aadd	c1801c78-d611-449b-a094-eec398d2977d	1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	93695928-a19b-423d-b6d9-93b6ec58d0b3	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:11.769928+00	\N	2026-12-01 13:04:11.689337+00	2026-12-01 13:04:11.745048+00
937be4bc-a064-4acc-b3e1-b5357b22337f	561dd508-a7eb-40be-9aca-d6d6592745ff	c1098e65-ec21-4b98-8253-f72561942e4f	6b981618-19e2-45f5-a2d3-3d4e1c4bf1ec	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:11.959898+00	\N	2026-12-01 13:04:11.879376+00	2026-12-01 13:04:11.943789+00
52279f17-4567-4ad7-9d5d-921bc2f6c1ac	fc436838-6844-4bd1-b2c8-47b8f4d8dd22	fa807fd3-bccf-4a8c-8a17-9862e296ecc7	67cb9bd7-0f2b-45a8-bdd8-7fe26b8216c8	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:12.171874+00	\N	2026-12-01 13:04:12.075273+00	2026-12-01 13:04:12.139927+00
bb68a173-33db-4ce6-8470-86299777dd38	9799ee52-2482-4e2d-9f53-ec2496162451	b6155359-7517-4154-a086-a77f93fd6058	3c547d33-5911-4fcc-947e-df9c3713061b	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:12.359169+00	\N	2026-12-01 13:04:12.286382+00	2026-12-01 13:04:12.341396+00
862b32bc-3ace-4a10-9bb4-6a1963e03764	d4729810-17a1-41e6-91d8-d588c5d31724	596ddd06-7d98-4431-866d-39301d5243cf	7b333514-1fbb-4683-90b9-ff9b9e846f74	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:12.539398+00	\N	2026-12-01 13:04:12.470975+00	2026-12-01 13:04:12.522808+00
d08e8b8e-d005-4fd0-9e6e-f0a3873dbdfa	676d6193-43a5-48d8-be86-da7630d060e0	e6ae3278-2076-4d49-b849-c08b9d153035	6db4c0b4-a8fb-428a-aba1-14906f9a7e47	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:12.711016+00	\N	2026-12-01 13:04:12.636544+00	2026-12-01 13:04:12.692756+00
3cd3aa27-fb8c-4cfd-af82-2c48b82f55fd	6eab6a05-47f6-4726-9b2a-d9980314f568	c988d008-6440-4fc1-a8b7-1420f4a4be60	d2349beb-372a-4415-8446-cdee67921663	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:12.883502+00	\N	2026-12-01 13:04:12.811872+00	2026-12-01 13:04:12.864828+00
5dbd532d-ee55-4cff-b0c6-19f4f75830c7	d5f8d070-e763-448d-b7aa-eac04103ab6c	896d6d52-1eeb-44cc-9419-155779738bba	822a633b-d862-4780-8cd1-fa6575f6d668	2026-12-04 02:00:00+00	2026-12-04 03:30:00+00	CANCELLED	MEMBER	\N	2026-12-01 13:04:13.082898+00	\N	2026-12-01 13:04:12.99599+00	2026-12-01 13:04:13.064856+00
81ac62ba-fcbc-4026-853c-a3fab9958c7e	eeaa5eef-e271-4ad2-b567-b4adca458ef8	65471fc4-6257-4f91-ac84-7cdd7576a708	bde1831f-4f94-40e2-bfeb-bdaa8364675d	2026-12-06 01:00:00+00	2026-12-06 02:30:00+00	CONFIRMED	\N	\N	\N	\N	2026-12-01 14:14:36.528044+00	2026-12-01 14:14:36.528044+00
\.


--
-- Data for Name: checkin_requests; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.checkin_requests (request_id, kiosk_id, request_fingerprint, member_id, facial_profile_id, attendance_id, attendance_created, identity_mode, decision, checked_at, response_snapshot) FROM stdin;
\.


--
-- Data for Name: face_enrollments; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.face_enrollments (id, member_id, proposed_profile_id, previous_profile_id, activated_profile_id, template_ref, idempotency_key, request_fingerprint, status, consent_version, consent_at, started_by, started_at, finalized_by, finalized_at, failure_code, identity_mode) FROM stdin;
\.


--
-- Data for Name: face_gallery_cleanup; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.face_gallery_cleanup (id, member_id, template_ref, status, created_at, completed_at) FROM stdin;
\.


--
-- Data for Name: face_revocations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.face_revocations (idempotency_key, member_id, profile_id, revoked_by, revoked_at) FROM stdin;
\.


--
-- Data for Name: facial_profiles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.facial_profiles (id, member_id, template_ref, status, enrolled_at, revoked_at) FROM stdin;
\.


--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	core users members	SQL	V1__core_users_members.sql	1458726014	fitcenter_account_app	2026-11-26 13:01:29.065466	70	t
2	2	membership payment	SQL	V2__membership_payment.sql	989506803	fitcenter_account_app	2026-11-26 13:01:29.199468	36	t
3	3	checkin	SQL	V3__checkin.sql	-515824181	fitcenter_account_app	2026-11-26 13:01:29.266408	26	t
4	4	pt booking	SQL	V4__pt_booking.sql	568475058	fitcenter_account_app	2026-11-26 13:01:29.326731	45	t
5	5	workout notification	SQL	V5__workout_notification.sql	1125685481	fitcenter_account_app	2026-11-26 13:01:29.409192	36	t
6	6	audit log	SQL	V6__audit_log.sql	-1514799074	fitcenter_account_app	2026-11-26 13:01:29.48012	19	t
7	8	pt account activation	SQL	V8__pt_account_activation.sql	-750065425	fitcenter_account_app	2026-11-26 13:01:29.531718	17	t
8	9	membership initial activation	SQL	V9__membership_initial_activation.sql	2048807649	fitcenter_account_app	2026-11-26 13:01:29.588084	25	t
9	10	member account activation	SQL	V10__member_account_activation.sql	1490426486	fitcenter_account_app	2026-11-26 13:01:29.648898	11	t
10	11	membership renewal simulator	SQL	V11__membership_renewal_simulator.sql	2066778787	fitcenter_account_app	2026-11-26 13:01:29.688155	47	t
11	12	checkin request ledger	SQL	V12__checkin_request_ledger.sql	1844552835	fitcenter_account_app	2026-11-26 13:01:29.76833	17	t
12	13	face enrollment lifecycle	SQL	V13__face_enrollment_lifecycle.sql	247602960	fitcenter_account_app	2026-11-26 13:01:29.812717	31	t
\.


--
-- Data for Name: member_account_activation; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.member_account_activation (user_id, user_role, otp_digest, otp_expires_at, attempts, send_window_started_at, send_count, last_sent_at, grant_digest, grant_expires_at, completed_at) FROM stdin;
130d560b-cadf-4edc-ab61-595f0aac7968	MEMBER	\N	\N	0	2026-12-01 13:03:42.967339+00	1	2026-12-01 13:03:42.967339+00	\N	\N	2026-12-01 13:03:43.204284+00
dd1314a6-f95d-4193-a55b-c9468cfb6aa4	MEMBER	\N	\N	0	2026-11-27 17:22:54.00883+00	2	2026-11-27 17:34:49.849622+00	\N	\N	2026-11-27 17:35:25.451584+00
a39263e0-afaf-4bed-b147-c28c9707bc3f	MEMBER	\N	\N	0	2026-12-01 13:03:36.299058+00	1	2026-12-01 13:03:36.299058+00	\N	\N	2026-12-01 13:03:36.501284+00
c1668192-eb1c-4081-910f-c886f55c4323	MEMBER	\N	\N	0	2026-12-01 13:03:36.838383+00	1	2026-12-01 13:03:36.838383+00	\N	\N	2026-12-01 13:03:37.012307+00
106f36a1-7df3-4178-9932-ec066ce3572b	MEMBER	\N	\N	0	2026-12-01 13:03:37.337392+00	1	2026-12-01 13:03:37.337392+00	\N	\N	2026-12-01 13:03:37.521192+00
4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	MEMBER	\N	\N	0	2026-12-01 13:03:37.848271+00	1	2026-12-01 13:03:37.848271+00	\N	\N	2026-12-01 13:03:38.039237+00
80e5c8b7-701c-48d0-8f59-ecbf596779cc	MEMBER	\N	\N	0	2026-12-01 13:03:38.331322+00	1	2026-12-01 13:03:38.331322+00	\N	\N	2026-12-01 13:03:38.508919+00
c1fe9f7c-0128-49c1-b32d-3d76383ec99b	MEMBER	\N	\N	0	2026-12-01 13:03:38.821398+00	1	2026-12-01 13:03:38.821398+00	\N	\N	2026-12-01 13:03:39.031712+00
1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	MEMBER	\N	\N	0	2026-12-01 13:03:39.347811+00	1	2026-12-01 13:03:39.347811+00	\N	\N	2026-12-01 13:03:39.515913+00
d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	MEMBER	\N	\N	0	2026-12-01 13:03:39.813612+00	1	2026-12-01 13:03:39.813612+00	\N	\N	2026-12-01 13:03:40.006181+00
4c6d356a-fdba-457b-83e3-764eb32b5935	MEMBER	\N	\N	0	2026-12-01 13:03:40.39278+00	1	2026-12-01 13:03:40.39278+00	\N	\N	2026-12-01 13:03:40.584496+00
fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	MEMBER	\N	\N	0	2026-12-01 13:03:40.872144+00	1	2026-12-01 13:03:40.872144+00	\N	\N	2026-12-01 13:03:41.047707+00
6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	MEMBER	\N	\N	0	2026-12-01 13:03:41.384832+00	1	2026-12-01 13:03:41.384832+00	\N	\N	2026-12-01 13:03:41.593631+00
d2eb8778-a214-4a76-9c1f-199cbdef030e	MEMBER	\N	\N	0	2026-12-01 13:03:41.885927+00	1	2026-12-01 13:03:41.885927+00	\N	\N	2026-12-01 13:03:42.073503+00
7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	MEMBER	\N	\N	0	2026-12-01 13:03:42.427406+00	1	2026-12-01 13:03:42.427406+00	\N	\N	2026-12-01 13:03:42.639177+00
3fe1625b-b7c3-45e7-b741-91c659f25c93	MEMBER	\N	\N	0	2026-12-01 13:03:43.486136+00	1	2026-12-01 13:03:43.486136+00	\N	\N	2026-12-01 13:03:43.692222+00
00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	MEMBER	\N	\N	0	2026-12-01 13:03:44.033318+00	1	2026-12-01 13:03:44.033318+00	\N	\N	2026-12-01 13:03:44.22384+00
7d3344e1-f105-4118-af7c-5cb7bb2bc026	MEMBER	\N	\N	0	2026-12-01 13:03:44.54186+00	1	2026-12-01 13:03:44.54186+00	\N	\N	2026-12-01 13:03:44.725467+00
5678a885-c9fe-4a7d-8e08-3d0a69536d57	MEMBER	\N	\N	0	2026-12-01 13:03:45.044568+00	1	2026-12-01 13:03:45.044568+00	\N	\N	2026-12-01 13:03:45.24882+00
f0fa5232-755e-4bd1-b921-3ae98b21d23f	MEMBER	\N	\N	0	2026-12-01 13:03:45.551822+00	1	2026-12-01 13:03:45.551822+00	\N	\N	2026-12-01 13:03:45.723596+00
c5d72af9-2edd-4488-b4a8-f16e1eac7b10	MEMBER	\N	\N	0	2026-12-01 13:03:46.008335+00	1	2026-12-01 13:03:46.008335+00	\N	\N	2026-12-01 13:03:46.20113+00
81d39f09-00de-47bc-b75e-aa0587fdfa89	MEMBER	\N	\N	0	2026-12-01 13:03:46.533347+00	1	2026-12-01 13:03:46.533347+00	\N	\N	2026-12-01 13:03:46.708217+00
adf7bfb1-fd68-47fa-8a93-29398ba13a39	MEMBER	\N	\N	0	2026-12-01 13:03:46.999132+00	1	2026-12-01 13:03:46.999132+00	\N	\N	2026-12-01 13:03:47.168835+00
eced0e3b-0524-4907-b8fc-1133c8ed3cb4	MEMBER	\N	\N	0	2026-12-01 13:03:47.494302+00	1	2026-12-01 13:03:47.494302+00	\N	\N	2026-12-01 13:03:47.699032+00
4d32d400-3214-475c-b104-924952dfbde2	MEMBER	\N	\N	0	2026-12-01 13:03:47.997662+00	1	2026-12-01 13:03:47.997662+00	\N	\N	2026-12-01 13:03:48.222894+00
b5c4d43d-c700-44bf-9621-7403863ce0f0	MEMBER	\N	\N	0	2026-12-01 13:03:48.514187+00	1	2026-12-01 13:03:48.514187+00	\N	\N	2026-12-01 13:03:48.721281+00
871c3b76-a257-4628-b760-4a2c3a37e106	MEMBER	\N	\N	0	2026-12-01 13:03:49.052965+00	1	2026-12-01 13:03:49.052965+00	\N	\N	2026-12-01 13:03:49.232528+00
df1c21c4-a955-445f-a178-e92f3265b8d3	MEMBER	\N	\N	0	2026-12-01 13:03:49.522595+00	1	2026-12-01 13:03:49.522595+00	\N	\N	2026-12-01 13:03:49.693299+00
ac1b7d0b-099d-485e-895c-894ef25deda4	MEMBER	\N	\N	0	2026-12-01 13:03:50.012327+00	1	2026-12-01 13:03:50.012327+00	\N	\N	2026-12-01 13:03:50.205838+00
27388da6-7684-4fee-946a-c5f1a31ba4ae	MEMBER	\N	\N	0	2026-12-01 13:03:50.511806+00	1	2026-12-01 13:03:50.511806+00	\N	\N	2026-12-01 13:03:50.682793+00
d40d58ac-ed7f-4acd-bb90-9af46edca7a2	MEMBER	\N	\N	0	2026-12-01 13:03:50.970612+00	1	2026-12-01 13:03:50.970612+00	\N	\N	2026-12-01 13:03:51.171505+00
433a1132-e188-4a54-9891-4dd2b87c4af0	MEMBER	\N	\N	0	2026-12-01 13:03:51.505414+00	1	2026-12-01 13:03:51.505414+00	\N	\N	2026-12-01 13:03:51.679572+00
3ab09ed0-9116-43da-9e3a-be690d64acd2	MEMBER	\N	\N	0	2026-12-01 13:03:51.958893+00	1	2026-12-01 13:03:51.958893+00	\N	\N	2026-12-01 13:03:52.153737+00
15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	MEMBER	\N	\N	0	2026-12-01 13:03:52.473949+00	1	2026-12-01 13:03:52.473949+00	\N	\N	2026-12-01 13:03:52.674389+00
b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	MEMBER	\N	\N	0	2026-12-01 13:03:52.981812+00	1	2026-12-01 13:03:52.981812+00	\N	\N	2026-12-01 13:03:53.157857+00
e403dd36-845a-43fb-9eca-e11ac316f7b1	MEMBER	\N	\N	0	2026-12-01 13:03:53.452037+00	1	2026-12-01 13:03:53.452037+00	\N	\N	2026-12-01 13:03:53.648314+00
078a758b-2d82-498c-a1f0-0059ad06591b	MEMBER	\N	\N	0	2026-12-01 13:03:53.972323+00	1	2026-12-01 13:03:53.972323+00	\N	\N	2026-12-01 13:03:54.143574+00
2e80e201-a97d-4ff0-96b7-8569407e81cd	MEMBER	\N	\N	0	2026-12-01 13:03:54.43371+00	1	2026-12-01 13:03:54.43371+00	\N	\N	2026-12-01 13:03:54.606547+00
0045dd40-af1c-4b8d-9e56-af124cd85894	MEMBER	\N	\N	0	2026-12-01 13:03:54.933878+00	1	2026-12-01 13:03:54.933878+00	\N	\N	2026-12-01 13:03:55.135351+00
ec35fca8-1815-42a8-adfd-fbd84f3c16ef	MEMBER	\N	\N	0	2026-12-01 13:03:55.433479+00	1	2026-12-01 13:03:55.433479+00	\N	\N	2026-12-01 13:03:55.605867+00
f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	MEMBER	\N	\N	0	2026-12-01 13:03:55.924446+00	1	2026-12-01 13:03:55.924446+00	\N	\N	2026-12-01 13:03:56.131126+00
82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	MEMBER	\N	\N	0	2026-12-01 13:03:56.450792+00	1	2026-12-01 13:03:56.450792+00	\N	\N	2026-12-01 13:03:56.622371+00
26a3343d-feff-418c-93be-f406ad27bad3	MEMBER	\N	\N	0	2026-12-01 13:03:56.905721+00	1	2026-12-01 13:03:56.905721+00	\N	\N	2026-12-01 13:03:57.084018+00
19786b5d-a774-487d-bce4-955ecb0a427c	MEMBER	\N	\N	0	2026-12-01 13:03:57.415446+00	1	2026-12-01 13:03:57.415446+00	\N	\N	2026-12-01 13:03:57.614049+00
88b5aa1e-21e7-49a1-81c1-72129ca06914	MEMBER	\N	\N	0	2026-12-01 13:03:57.91369+00	1	2026-12-01 13:03:57.91369+00	\N	\N	2026-12-01 13:03:58.095516+00
c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	MEMBER	\N	\N	0	2026-12-01 13:03:58.394601+00	1	2026-12-01 13:03:58.394601+00	\N	\N	2026-12-01 13:03:58.600272+00
4ab4c007-d3e2-4266-a462-ea4c99b19df8	MEMBER	\N	\N	0	2026-12-01 13:03:58.944252+00	1	2026-12-01 13:03:58.944252+00	\N	\N	2026-12-01 13:03:59.125365+00
85c8b844-5bef-49f7-b5fd-322ea70ffbef	MEMBER	\N	\N	0	2026-12-01 13:03:59.407894+00	1	2026-12-01 13:03:59.407894+00	\N	\N	2026-12-01 13:03:59.581887+00
10308e23-dc8d-4362-b4a3-9eeb50a77751	MEMBER	\N	\N	0	2026-12-01 13:03:59.909835+00	1	2026-12-01 13:03:59.909835+00	\N	\N	2026-12-01 13:04:00.109669+00
89d006ac-7539-409a-ade3-0cbab45de065	MEMBER	\N	\N	0	2026-12-01 13:04:00.396027+00	1	2026-12-01 13:04:00.396027+00	\N	\N	2026-12-01 13:04:00.567514+00
83aed336-9799-46de-b948-1b0f8ad48367	MEMBER	\N	\N	0	2026-12-01 13:04:00.863254+00	1	2026-12-01 13:04:00.863254+00	\N	\N	2026-12-01 13:04:01.06122+00
\.


--
-- Data for Name: members; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.members (id, user_id, user_role, full_name, dob, gender, phone, avatar_url, created_at, updated_at) FROM stdin;
61974572-9783-462e-ac1b-d98c75d61302	dd1314a6-f95d-4193-a55b-c9468cfb6aa4	MEMBER	Lê Quốc Bảo	1989-04-05	MALE	0374269710	\N	2026-11-27 16:21:20.293455+00	2026-12-01 15:12:41.418571+00
127c899d-5a57-4db7-8581-5239a4f91e4c	a39263e0-afaf-4bed-b147-c28c9707bc3f	MEMBER	Nguyễn Lan Anh	1990-02-03	FEMALE	0913240692	\N	2026-12-01 13:03:36.18669+00	2026-12-01 15:12:41.418571+00
a10253da-0c79-44ff-a466-caf27c5b15b0	c1668192-eb1c-4081-910f-c886f55c4323	MEMBER	Trần Ngọc Mai	1995-01-27	FEMALE	0912354033	\N	2026-12-01 13:03:36.750451+00	2026-12-01 15:12:41.418571+00
eeaa5eef-e271-4ad2-b567-b4adca458ef8	106f36a1-7df3-4178-9932-ec066ce3572b	MEMBER	Lê Hải Nam	2004-11-04	MALE	0962935251	\N	2026-12-01 13:03:37.242451+00	2026-12-01 15:12:41.418571+00
a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	MEMBER	Phạm Thu Hà	2002-10-18	FEMALE	0932758187	\N	2026-12-01 13:03:37.74306+00	2026-12-01 15:12:41.418571+00
5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	80e5c8b7-701c-48d0-8f59-ecbf596779cc	MEMBER	Hoàng Minh Châu	2004-09-27	FEMALE	0985527019	\N	2026-12-01 13:03:38.243359+00	2026-12-01 15:12:41.418571+00
c00b29c4-0d27-458a-87cf-69ec5e098f0c	c1fe9f7c-0128-49c1-b32d-3d76383ec99b	MEMBER	Vũ Bảo Ngọc	1997-08-20	FEMALE	0984227719	\N	2026-12-01 13:03:38.720473+00	2026-12-01 15:12:41.418571+00
ea2a75bd-a83a-4970-a44e-302a49b06f3c	1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	MEMBER	Đặng Gia Linh	1988-09-12	FEMALE	0979834069	\N	2026-12-01 13:03:39.251172+00	2026-12-01 15:12:41.418571+00
35fbb3ad-0615-4b1b-9534-ba9e36269fce	d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	MEMBER	Bùi Khánh Hòa	1985-12-24	FEMALE	0977383790	\N	2026-12-01 13:03:39.719279+00	2026-12-01 15:12:41.418571+00
ef865d78-58f8-4643-979b-4d8e2a6fa3b3	4c6d356a-fdba-457b-83e3-764eb32b5935	MEMBER	Đỗ Phương Anh	1990-07-02	FEMALE	0935226603	\N	2026-12-01 13:03:40.285355+00	2026-12-01 15:12:41.418571+00
d862bd65-1397-41dd-bed9-6ad9e6394fe1	fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	MEMBER	Hồ Đức Khải	1990-05-16	MALE	0965715638	\N	2026-12-01 13:03:40.782991+00	2026-12-01 15:12:41.418571+00
4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	MEMBER	Phan Mỹ Linh	2001-07-21	FEMALE	0902616272	\N	2026-12-01 13:03:41.278717+00	2026-12-01 15:12:41.418571+00
64e142b7-7f16-482b-b419-48e36cc2966c	d2eb8778-a214-4a76-9c1f-199cbdef030e	MEMBER	Võ Thành Công	1990-04-17	MALE	0936664223	\N	2026-12-01 13:03:41.796031+00	2026-12-01 15:12:41.418571+00
59ee8c6e-1027-4cd1-8003-f0abe61f131f	7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	MEMBER	Ngô Quỳnh Anh	2005-07-28	FEMALE	0914526688	\N	2026-12-01 13:03:42.282128+00	2026-12-01 15:12:41.418571+00
2760171d-f3f0-4615-ba40-be2b94529060	130d560b-cadf-4edc-ab61-595f0aac7968	MEMBER	Dương Nhật Hào	2002-10-05	MALE	0963906776	\N	2026-12-01 13:03:42.872274+00	2026-12-01 15:12:41.418571+00
9d292d6c-ad64-485a-ba27-d341d41f075b	3fe1625b-b7c3-45e7-b741-91c659f25c93	MEMBER	Lý Thanh Trúc	1999-01-08	FEMALE	0974777140	\N	2026-12-01 13:03:43.399767+00	2026-12-01 15:12:41.418571+00
1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	MEMBER	Mai Ngọc Hân	2004-02-17	FEMALE	0931945955	\N	2026-12-01 13:03:43.922067+00	2026-12-01 15:12:41.418571+00
44bf9049-039f-46ed-86f1-5ef1f95d5698	7d3344e1-f105-4118-af7c-5cb7bb2bc026	MEMBER	Đinh Quang Huy	1995-09-07	MALE	0989438322	\N	2026-12-01 13:03:44.446944+00	2026-12-01 15:12:41.418571+00
616c3412-96d3-4868-b58f-29f99b8990f5	5678a885-c9fe-4a7d-8e08-3d0a69536d57	MEMBER	Cao Bảo Trâm	1995-12-16	FEMALE	0931724956	\N	2026-12-01 13:03:44.942421+00	2026-12-01 15:12:41.418571+00
ea186826-6288-4e26-a03c-1c1090ebe38c	f0fa5232-755e-4bd1-b921-3ae98b21d23f	MEMBER	Lâm Minh Tâm	1999-04-09	FEMALE	0971929547	\N	2026-12-01 13:03:45.458924+00	2026-12-01 15:12:41.418571+00
8ac4387b-97eb-40a1-8929-ba35177dae57	c5d72af9-2edd-4488-b4a8-f16e1eac7b10	MEMBER	Tạ Hải Yến	1999-04-23	FEMALE	0979618537	\N	2026-12-01 13:03:45.914913+00	2026-12-01 15:12:41.418571+00
34996f1e-09d6-4846-b8d9-0bf73e1b1396	81d39f09-00de-47bc-b75e-aa0587fdfa89	MEMBER	Nguyễn Anh Khoa	1992-05-04	MALE	0987565017	\N	2026-12-01 13:03:46.432322+00	2026-12-01 15:12:41.418571+00
eb0fc457-2f80-44a4-9003-4c57a970cd7b	adf7bfb1-fd68-47fa-8a93-29398ba13a39	MEMBER	Trần Thanh Lam	1988-08-01	FEMALE	0913416038	\N	2026-12-01 13:03:46.911247+00	2026-12-01 15:12:41.418571+00
425e2b6f-e0a6-41f9-978a-b4c4253e9045	eced0e3b-0524-4907-b8fc-1133c8ed3cb4	MEMBER	Lê Quốc Việt	1998-12-03	MALE	0983278556	\N	2026-12-01 13:03:47.387173+00	2026-12-01 15:12:41.418571+00
a34f8912-6c23-4be3-a3ea-08f05a9e0a86	4d32d400-3214-475c-b104-924952dfbde2	MEMBER	Phạm Hồng Nhung	1987-06-23	FEMALE	0989944462	\N	2026-12-01 13:03:47.907522+00	2026-12-01 15:12:41.418571+00
3ab2482d-b000-4e3a-94a2-af7b324582c5	b5c4d43d-c700-44bf-9621-7403863ce0f0	MEMBER	Hoàng Đức Lâm	2003-08-11	MALE	0938004811	\N	2026-12-01 13:03:48.422537+00	2026-12-01 15:12:41.418571+00
7f3b48bd-df7b-461e-9bb0-85790c01009f	871c3b76-a257-4628-b760-4a2c3a37e106	MEMBER	Vũ Tú Anh	2004-03-08	FEMALE	0982340412	\N	2026-12-01 13:03:48.942966+00	2026-12-01 15:12:41.418571+00
2e052045-bddd-4d53-879b-28694fa7c5bb	df1c21c4-a955-445f-a178-e92f3265b8d3	MEMBER	Đặng Minh Hiếu	1994-02-18	MALE	0901540099	\N	2026-12-01 13:03:49.431666+00	2026-12-01 15:12:41.418571+00
37f9bca5-0fe4-48f2-b261-31a747fb5aac	ac1b7d0b-099d-485e-895c-894ef25deda4	MEMBER	Bùi Ngọc Diệp	1986-08-25	FEMALE	0965065883	\N	2026-12-01 13:03:49.907566+00	2026-12-01 15:12:41.418571+00
14ed0d8e-99b1-4240-99f0-40baab316d5f	27388da6-7684-4fee-946a-c5f1a31ba4ae	MEMBER	Đỗ Khánh Linh	2002-08-18	FEMALE	0988955842	\N	2026-12-01 13:03:50.417849+00	2026-12-01 15:12:41.418571+00
9d66cccf-4be6-4e92-80bd-814d98a2461d	d40d58ac-ed7f-4acd-bb90-9af46edca7a2	MEMBER	Hồ Gia Phúc	1986-07-07	MALE	0978116569	\N	2026-12-01 13:03:50.879482+00	2026-12-01 15:12:41.418571+00
c31b0e5a-da24-4cef-8aa8-2803747b269d	433a1132-e188-4a54-9891-4dd2b87c4af0	MEMBER	Phan Thanh Tùng	1992-07-22	MALE	0964147826	\N	2026-12-01 13:03:51.395462+00	2026-12-01 15:12:41.418571+00
0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	3ab09ed0-9116-43da-9e3a-be690d64acd2	MEMBER	Võ Minh Thư	2001-06-27	FEMALE	0934189594	\N	2026-12-01 13:03:51.868084+00	2026-12-01 15:12:41.418571+00
c1801c78-d611-449b-a094-eec398d2977d	15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	MEMBER	Ngô Hải Anh	1994-02-08	FEMALE	0915935676	\N	2026-12-01 13:03:52.374806+00	2026-12-01 15:12:41.418571+00
561dd508-a7eb-40be-9aca-d6d6592745ff	b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	MEMBER	Dương Hoài An	1993-01-17	FEMALE	0930524647	\N	2026-12-01 13:03:52.879956+00	2026-12-01 15:12:41.418571+00
fc436838-6844-4bd1-b2c8-47b8f4d8dd22	e403dd36-845a-43fb-9eca-e11ac316f7b1	MEMBER	Lý Đức Thịnh	1996-07-05	MALE	0935089118	\N	2026-12-01 13:03:53.353395+00	2026-12-01 15:12:41.418571+00
9799ee52-2482-4e2d-9f53-ec2496162451	078a758b-2d82-498c-a1f0-0059ad06591b	MEMBER	Mai Phương Linh	2000-01-27	FEMALE	0934347023	\N	2026-12-01 13:03:53.876409+00	2026-12-01 15:12:41.418571+00
d4729810-17a1-41e6-91d8-d588c5d31724	2e80e201-a97d-4ff0-96b7-8569407e81cd	MEMBER	Đinh Nhật Tân	1998-02-27	MALE	0903344447	\N	2026-12-01 13:03:54.339372+00	2026-12-01 15:12:41.418571+00
676d6193-43a5-48d8-be86-da7630d060e0	0045dd40-af1c-4b8d-9e56-af124cd85894	MEMBER	Cao Ngọc Ánh	1995-05-26	FEMALE	0939099477	\N	2026-12-01 13:03:54.831406+00	2026-12-01 15:12:41.418571+00
6eab6a05-47f6-4726-9b2a-d9980314f568	ec35fca8-1815-42a8-adfd-fbd84f3c16ef	MEMBER	Lâm Gia Khánh	1997-10-09	MALE	0968662132	\N	2026-12-01 13:03:55.341398+00	2026-12-01 15:12:41.418571+00
d5f8d070-e763-448d-b7aa-eac04103ab6c	f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	MEMBER	Tạ Thanh Hằng	2004-09-19	FEMALE	0967521239	\N	2026-12-01 13:03:55.818307+00	2026-12-01 15:12:41.418571+00
f407984e-b6ea-4a51-9b79-86bcdc358609	82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	MEMBER	Nguyễn Trung Hiếu	1998-12-20	MALE	0967824947	\N	2026-12-01 13:03:56.357822+00	2026-12-01 15:12:41.418571+00
28cc16e2-a8e2-433d-b5de-4306c4c30fc8	26a3343d-feff-418c-93be-f406ad27bad3	MEMBER	Trần Bảo An	1985-02-17	FEMALE	0911128016	\N	2026-12-01 13:03:56.819912+00	2026-12-01 15:12:41.418571+00
ff1a0b85-117b-48d7-b94b-ad957a6950c3	19786b5d-a774-487d-bce4-955ecb0a427c	MEMBER	Lê Ngọc Dung	2000-11-22	FEMALE	0906000891	\N	2026-12-01 13:03:57.310272+00	2026-12-01 15:12:41.418571+00
d2067d48-016f-4362-89c4-672fc4f85349	88b5aa1e-21e7-49a1-81c1-72129ca06914	MEMBER	Phạm Quốc Cường	1988-09-06	MALE	0939092332	\N	2026-12-01 13:03:57.818352+00	2026-12-01 15:12:41.418571+00
c3045313-9b6d-425c-aba6-962ff528ef63	c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	MEMBER	Hoàng Mai Chi	1999-06-19	FEMALE	0977007396	\N	2026-12-01 13:03:58.30229+00	2026-12-01 15:12:41.418571+00
5beab232-3078-4f9b-b341-efedca1f9ce6	4ab4c007-d3e2-4266-a462-ea4c99b19df8	MEMBER	Vũ Anh Dũng	1992-06-06	MALE	0986408225	\N	2026-12-01 13:03:58.856744+00	2026-12-01 15:12:41.418571+00
a496c42c-532a-47a3-aa9a-cf4ee4b73a1f	85c8b844-5bef-49f7-b5fd-322ea70ffbef	MEMBER	Đặng Hồng Anh	1988-02-18	FEMALE	0911838343	\N	2026-12-01 13:03:59.317388+00	2026-12-01 15:12:41.418571+00
648000c3-a050-4f2c-a95d-670eb0029eeb	10308e23-dc8d-4362-b4a3-9eeb50a77751	MEMBER	Bùi Đức Trí	1999-10-13	MALE	0975349943	\N	2026-12-01 13:03:59.803758+00	2026-12-01 15:12:41.418571+00
2008c661-c027-4c75-a90c-d685aa80b719	89d006ac-7539-409a-ade3-0cbab45de065	MEMBER	Đỗ Minh Ngọc	2001-09-07	FEMALE	0968365221	\N	2026-12-01 13:04:00.302505+00	2026-12-01 15:12:41.418571+00
54b892d5-9dd9-4645-892f-ccd780005c3c	83aed336-9799-46de-b948-1b0f8ad48367	MEMBER	Hồ Quang Tú	1989-06-18	MALE	0975134730	\N	2026-12-01 13:04:00.757451+00	2026-12-01 15:12:41.418571+00
\.


--
-- Data for Name: membership_initial_activations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.membership_initial_activations (id, member_id, membership_id, payment_transaction_id, idempotency_key, request_fingerprint, receipt_ref, receipt_key, confirmed_by_user_id, confirmed_at, listed_price_snapshot, duration_days_snapshot, currency, note, response_snapshot) FROM stdin;
e6c9f269-d6f3-4e5f-8b6c-ecf2108fc576	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	5a992f46-432f-497c-9cb4-74b4a42073ea	9b78212b-5989-43e5-8eb4-c4f0e80ca222	ad5bc8d6d085ae01a902ec81aa3db8210c569ae4d4a501c1b17042a03b5de1a5	CK-FCDCED1F9454	CK-FCDCED1F9454	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-11-27 16:21:20.55421+00	100000.00	30	VND	\N	{"payment": {"id": "5a992f46-432f-497c-9cb4-74b4a42073ea", "amount": 100000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-11-27T16:21:20.554210200Z", "providerRef": "counter:5a992f46-432f-497c-9cb4-74b4a42073ea"}, "receipt": {"note": null, "receiptRef": "CK-FCDCED1F9454", "confirmedAt": "2026-11-27T16:21:20.554210200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "61974572-9783-462e-ac1b-d98c75d61302", "requestId": "9b78212b-5989-43e5-8eb4-c4f0e80ca222", "membership": {"id": "06c51614-203a-443d-a4ec-80256fc77911", "planId": "82500f01-572f-4bff-938e-c4b19229e1fe", "status": "ACTIVE", "endDate": "2026-12-26", "planName": "Sieu Nhan", "startDate": "2026-11-27"}, "activationId": "e6c9f269-d6f3-4e5f-8b6c-ecf2108fc576", "planSnapshot": {"name": "Sieu Nhan", "currency": "VND", "listedPrice": 100000.00, "durationDays": 30}}
e2d9d4ea-50d3-4acb-a2a1-6f491e44d147	127c899d-5a57-4db7-8581-5239a4f91e4c	997c12bb-2fdc-41fd-84bb-d60942d11e38	7206a9ab-1d4d-4e55-b935-4afa9bbc84ac	984d86ef-ce7e-4e59-bcea-6d5655172807	60356c3aee381f74098de4f89c0a49755ed359ff930c34e144202a473f790c87	DEMO-e06494da-01	DEMO-E06494DA-01	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:36.709575+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "7206a9ab-1d4d-4e55-b935-4afa9bbc84ac", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:36.709574800Z", "providerRef": "counter:7206a9ab-1d4d-4e55-b935-4afa9bbc84ac"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-01", "confirmedAt": "2026-12-01T13:03:36.709574800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "127c899d-5a57-4db7-8581-5239a4f91e4c", "requestId": "984d86ef-ce7e-4e59-bcea-6d5655172807", "membership": {"id": "997c12bb-2fdc-41fd-84bb-d60942d11e38", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "e2d9d4ea-50d3-4acb-a2a1-6f491e44d147", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
c09dbcb6-f75a-4e6b-bd87-a626f138c44d	a10253da-0c79-44ff-a466-caf27c5b15b0	7f146716-20aa-4dd6-a8a7-afd06efeaf06	cfc088ca-27be-41c8-b0cd-fb3609cbee6b	2a551985-8c04-43ae-ae68-385e9d82dc0b	a308ec1370fd97481da49273937c9686df7a06e2473fff0e5e4bba5a1f6e1cc0	DEMO-e06494da-02	DEMO-E06494DA-02	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:37.195478+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "cfc088ca-27be-41c8-b0cd-fb3609cbee6b", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:37.195478200Z", "providerRef": "counter:cfc088ca-27be-41c8-b0cd-fb3609cbee6b"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-02", "confirmedAt": "2026-12-01T13:03:37.195478200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "a10253da-0c79-44ff-a466-caf27c5b15b0", "requestId": "2a551985-8c04-43ae-ae68-385e9d82dc0b", "membership": {"id": "7f146716-20aa-4dd6-a8a7-afd06efeaf06", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "c09dbcb6-f75a-4e6b-bd87-a626f138c44d", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
c40ebe6b-177c-46b3-b681-5672d74c7791	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	c5ffac73-c23c-4a8c-a105-ed68f12240fa	ce848b98-ebce-4d0a-9196-8fc853a143d5	9eeec7eab551f5acc45ac58c0c672f5190809342c6b2296fe337169168292207	DEMO-e06494da-03	DEMO-E06494DA-03	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:37.710404+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "c5ffac73-c23c-4a8c-a105-ed68f12240fa", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:37.710404400Z", "providerRef": "counter:c5ffac73-c23c-4a8c-a105-ed68f12240fa"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-03", "confirmedAt": "2026-12-01T13:03:37.710404400Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "eeaa5eef-e271-4ad2-b567-b4adca458ef8", "requestId": "ce848b98-ebce-4d0a-9196-8fc853a143d5", "membership": {"id": "3af87dd2-a19d-445a-a168-5bcd4d256779", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "c40ebe6b-177c-46b3-b681-5672d74c7791", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
131c9605-e8b6-4f0f-a773-c529eca67d90	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	441c6611-2c98-4542-b7d3-fb6fb7b7c949	391210eb-a4d8-4abc-ad94-d4b2033bb7ac	c5049ce7-3380-4056-b5dd-46761c68a144	80df8dff7216f05b07cbc6a6526746a37b5b56658c8c492160309334d593e80c	DEMO-e06494da-04	DEMO-E06494DA-04	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:38.213008+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "391210eb-a4d8-4abc-ad94-d4b2033bb7ac", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:38.213008200Z", "providerRef": "counter:391210eb-a4d8-4abc-ad94-d4b2033bb7ac"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-04", "confirmedAt": "2026-12-01T13:03:38.213008200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "a58f8dad-05d1-4908-ac9f-6252ccdf2a1b", "requestId": "c5049ce7-3380-4056-b5dd-46761c68a144", "membership": {"id": "441c6611-2c98-4542-b7d3-fb6fb7b7c949", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "131c9605-e8b6-4f0f-a773-c529eca67d90", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
344ae410-7429-40c3-b902-f654c8fe17aa	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	049ef4a4-e35c-4bd1-affe-b588a46ad041	644ed06d-7ae3-4562-a355-4588d832eb8e	71386314-1e06-4cbd-93a1-b6ff49e4f330	70a54294039224bf2bfe653857e588de0a5cff0ad8108d0d08dfad8a3a510f02	DEMO-e06494da-05	DEMO-E06494DA-05	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:38.682846+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "644ed06d-7ae3-4562-a355-4588d832eb8e", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:38.682845800Z", "providerRef": "counter:644ed06d-7ae3-4562-a355-4588d832eb8e"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-05", "confirmedAt": "2026-12-01T13:03:38.682845800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "5c2b12cb-b6ab-4eb8-aef4-42d70927b53d", "requestId": "71386314-1e06-4cbd-93a1-b6ff49e4f330", "membership": {"id": "049ef4a4-e35c-4bd1-affe-b588a46ad041", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "344ae410-7429-40c3-b902-f654c8fe17aa", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
e3082cef-59ad-4dc7-8994-cc213df584a8	c00b29c4-0d27-458a-87cf-69ec5e098f0c	15e54c52-1215-4f5d-a3b7-8756d94684a9	2240c978-70c2-49f5-8b2e-51eca84a546a	0dff37f3-488e-4c70-ac3f-f958f96b7d28	254133f9952e7c146d6cd038e62e3357d5393611fe1c6f346ba7193eb69a148d	DEMO-e06494da-06	DEMO-E06494DA-06	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:39.214125+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2240c978-70c2-49f5-8b2e-51eca84a546a", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:39.214124600Z", "providerRef": "counter:2240c978-70c2-49f5-8b2e-51eca84a546a"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-06", "confirmedAt": "2026-12-01T13:03:39.214124600Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "c00b29c4-0d27-458a-87cf-69ec5e098f0c", "requestId": "0dff37f3-488e-4c70-ac3f-f958f96b7d28", "membership": {"id": "15e54c52-1215-4f5d-a3b7-8756d94684a9", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "e3082cef-59ad-4dc7-8994-cc213df584a8", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
80156950-82af-4fc3-97d6-369effbf50e0	ea2a75bd-a83a-4970-a44e-302a49b06f3c	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	526d0e85-040a-4929-91ee-12c95c6a5f50	ab735162-91b8-4d37-af31-ff7ab0f4351c	4f7119ad9a6ab35fe5054cbe3efdb4c6dc9d5553cfb1973cdeac2eb9838b6a2a	DEMO-e06494da-07	DEMO-E06494DA-07	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:39.686371+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "526d0e85-040a-4929-91ee-12c95c6a5f50", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:39.686371100Z", "providerRef": "counter:526d0e85-040a-4929-91ee-12c95c6a5f50"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-07", "confirmedAt": "2026-12-01T13:03:39.686371100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "ea2a75bd-a83a-4970-a44e-302a49b06f3c", "requestId": "ab735162-91b8-4d37-af31-ff7ab0f4351c", "membership": {"id": "7df5eb23-9aa6-4f3b-bcb6-904b73f38de1", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "80156950-82af-4fc3-97d6-369effbf50e0", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
cefde0d3-9808-45db-993c-54799f6bd4e2	35fbb3ad-0615-4b1b-9534-ba9e36269fce	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	ba7ea4e2-2508-4dde-a404-395a2b3255cb	21e52833-23ab-4b00-a1b6-7f82494a1337	2483cbafbe6588d1c326cb2a4362f4f23a903f441e7b364d334e5477253e7eb8	DEMO-e06494da-08	DEMO-E06494DA-08	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:40.243246+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "ba7ea4e2-2508-4dde-a404-395a2b3255cb", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:40.243245800Z", "providerRef": "counter:ba7ea4e2-2508-4dde-a404-395a2b3255cb"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-08", "confirmedAt": "2026-12-01T13:03:40.243245800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "35fbb3ad-0615-4b1b-9534-ba9e36269fce", "requestId": "21e52833-23ab-4b00-a1b6-7f82494a1337", "membership": {"id": "d5e2d9c8-bf58-473f-bc23-93bf84a4ce42", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "cefde0d3-9808-45db-993c-54799f6bd4e2", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
1be96b97-469d-45ff-8858-a09dfd9c47e0	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	559f8832-ae59-4290-9e94-212f6f46d3f8	0d5378ab-009c-4b30-b871-12da6fb1c6e5	6636848e-3a81-4b35-bac4-8adc26350dc9	7339a2553869f8ad5938b87f86ce33cfedd9caccce0fd927ae623bf8d22db698	DEMO-e06494da-09	DEMO-E06494DA-09	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:40.752594+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "0d5378ab-009c-4b30-b871-12da6fb1c6e5", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:40.752593500Z", "providerRef": "counter:0d5378ab-009c-4b30-b871-12da6fb1c6e5"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-09", "confirmedAt": "2026-12-01T13:03:40.752593500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "ef865d78-58f8-4643-979b-4d8e2a6fa3b3", "requestId": "6636848e-3a81-4b35-bac4-8adc26350dc9", "membership": {"id": "559f8832-ae59-4290-9e94-212f6f46d3f8", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "1be96b97-469d-45ff-8858-a09dfd9c47e0", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
dd4e3fc0-5254-4f9b-a029-2f13f3cdf1ce	d862bd65-1397-41dd-bed9-6ad9e6394fe1	57b92f9a-6ed6-4637-a949-490006c22168	4405d397-1716-425e-88d6-24538e10a1d5	baf5344a-6c79-413e-9def-e2e8a0bab68a	8cc852cade9bc5412a9710f56366b28b79129431b913b6ae44b3c348747bf47e	DEMO-e06494da-10	DEMO-E06494DA-10	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:41.239309+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "4405d397-1716-425e-88d6-24538e10a1d5", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:41.239308600Z", "providerRef": "counter:4405d397-1716-425e-88d6-24538e10a1d5"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-10", "confirmedAt": "2026-12-01T13:03:41.239308600Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "d862bd65-1397-41dd-bed9-6ad9e6394fe1", "requestId": "baf5344a-6c79-413e-9def-e2e8a0bab68a", "membership": {"id": "57b92f9a-6ed6-4637-a949-490006c22168", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "dd4e3fc0-5254-4f9b-a029-2f13f3cdf1ce", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
6128b810-16ca-4a7a-b511-4a56725a8363	4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5	2f3194dc-a045-4cad-a9c6-dc86cd031ca2	084bfcf8-0976-4dd7-9420-0259c2556f9b	2ce6ecf5c2690ba2971b7c4deae82fc19c6eb143ad292ec29d702b435b07c818	DEMO-e06494da-11	DEMO-E06494DA-11	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:41.765091+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2f3194dc-a045-4cad-a9c6-dc86cd031ca2", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:41.765091300Z", "providerRef": "counter:2f3194dc-a045-4cad-a9c6-dc86cd031ca2"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-11", "confirmedAt": "2026-12-01T13:03:41.765091300Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12", "requestId": "084bfcf8-0976-4dd7-9420-0259c2556f9b", "membership": {"id": "d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "6128b810-16ca-4a7a-b511-4a56725a8363", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
99a9fcc7-f4b7-49f7-997c-d056608fc21f	64e142b7-7f16-482b-b419-48e36cc2966c	bf7598b7-4248-4b01-bb15-af445cf3853b	954afe2a-4448-4c3c-9351-c4f1fe5124b0	83197962-9608-437e-8390-dd25976e4e63	2d22d8e0f847c48f0323ab020af9aee7b9ace841f4f26ab57aebc5ca1ea6e451	DEMO-e06494da-12	DEMO-E06494DA-12	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:42.253872+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "954afe2a-4448-4c3c-9351-c4f1fe5124b0", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:42.253871700Z", "providerRef": "counter:954afe2a-4448-4c3c-9351-c4f1fe5124b0"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-12", "confirmedAt": "2026-12-01T13:03:42.253871700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "64e142b7-7f16-482b-b419-48e36cc2966c", "requestId": "83197962-9608-437e-8390-dd25976e4e63", "membership": {"id": "bf7598b7-4248-4b01-bb15-af445cf3853b", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "99a9fcc7-f4b7-49f7-997c-d056608fc21f", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
cac076d8-cd03-4ffc-aa35-6fd076ab3778	59ee8c6e-1027-4cd1-8003-f0abe61f131f	99e1f992-8e43-4748-8df0-8c9f035f7b02	2bd73277-9407-4020-ab0f-a035e31ed187	eaa1ec0b-6b72-4555-aa9b-8030fa1d6d4c	3929f31ccf00ce509f85129b57be4f35ad35523e323ffaabd2f17448b438b494	DEMO-e06494da-13	DEMO-E06494DA-13	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:42.83324+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2bd73277-9407-4020-ab0f-a035e31ed187", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:42.833239500Z", "providerRef": "counter:2bd73277-9407-4020-ab0f-a035e31ed187"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-13", "confirmedAt": "2026-12-01T13:03:42.833239500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "59ee8c6e-1027-4cd1-8003-f0abe61f131f", "requestId": "eaa1ec0b-6b72-4555-aa9b-8030fa1d6d4c", "membership": {"id": "99e1f992-8e43-4748-8df0-8c9f035f7b02", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "cac076d8-cd03-4ffc-aa35-6fd076ab3778", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
41eb2f7f-c7d7-457e-ac7a-e4c3e06de0cb	2760171d-f3f0-4615-ba40-be2b94529060	37869c63-d554-49dc-8dfa-26464cb70e24	9586b93a-feb9-4c85-b03f-fa71da379ffe	892dfeb1-3d58-4a3d-a07d-8f9fcb1ab3fd	6426ef04fc3fc8e5d20675700946acd682562311e59973c2b0745af3d9ffa979	DEMO-e06494da-14	DEMO-E06494DA-14	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:43.370426+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "9586b93a-feb9-4c85-b03f-fa71da379ffe", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:43.370425500Z", "providerRef": "counter:9586b93a-feb9-4c85-b03f-fa71da379ffe"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-14", "confirmedAt": "2026-12-01T13:03:43.370425500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "2760171d-f3f0-4615-ba40-be2b94529060", "requestId": "892dfeb1-3d58-4a3d-a07d-8f9fcb1ab3fd", "membership": {"id": "37869c63-d554-49dc-8dfa-26464cb70e24", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "41eb2f7f-c7d7-457e-ac7a-e4c3e06de0cb", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
65e20e7f-a62a-4085-8888-b79939852a00	9d292d6c-ad64-485a-ba27-d341d41f075b	a0e2a9c6-85f5-48a1-a7c9-3034398b8de8	8ed982d3-eb3b-41f7-9c92-665803606e67	cb97f73e-c0e0-4802-8991-20cde846a45d	f43f8e7f1d9680fbea5c8c815b5d365a5ea8fb763054e5eac591758eb41415a5	DEMO-e06494da-15	DEMO-E06494DA-15	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:43.886391+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "8ed982d3-eb3b-41f7-9c92-665803606e67", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:43.886391200Z", "providerRef": "counter:8ed982d3-eb3b-41f7-9c92-665803606e67"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-15", "confirmedAt": "2026-12-01T13:03:43.886391200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "9d292d6c-ad64-485a-ba27-d341d41f075b", "requestId": "cb97f73e-c0e0-4802-8991-20cde846a45d", "membership": {"id": "a0e2a9c6-85f5-48a1-a7c9-3034398b8de8", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "65e20e7f-a62a-4085-8888-b79939852a00", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
6c284b76-792c-48fd-9d71-a7260c8b40d9	1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	f80ef847-2cb4-4cff-b286-199321fcad2e	2eb03589-e823-4c54-9fc8-42c8515ff237	03bc7b18-2593-4eec-bd94-70611f478921	e5760b5faa53b63e68ce51aca20d131362247c8d392675c8f97d3e671d2a4d2f	DEMO-e06494da-16	DEMO-E06494DA-16	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:44.407573+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2eb03589-e823-4c54-9fc8-42c8515ff237", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:44.407572700Z", "providerRef": "counter:2eb03589-e823-4c54-9fc8-42c8515ff237"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-16", "confirmedAt": "2026-12-01T13:03:44.407572700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3", "requestId": "03bc7b18-2593-4eec-bd94-70611f478921", "membership": {"id": "f80ef847-2cb4-4cff-b286-199321fcad2e", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "6c284b76-792c-48fd-9d71-a7260c8b40d9", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
6a7df802-528b-4a7e-82bd-ee469d8c4e5a	44bf9049-039f-46ed-86f1-5ef1f95d5698	fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9	a72deac8-0255-4076-b8a2-a423e7db322c	fe5bacd7-15e5-4728-8076-2879e1ab14f1	2ac98dab1c961ba062bc163b2126f76ae859c0d5adf076459eb88f4701d395ed	DEMO-e06494da-17	DEMO-E06494DA-17	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:44.909706+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "a72deac8-0255-4076-b8a2-a423e7db322c", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:44.909706100Z", "providerRef": "counter:a72deac8-0255-4076-b8a2-a423e7db322c"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-17", "confirmedAt": "2026-12-01T13:03:44.909706100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "44bf9049-039f-46ed-86f1-5ef1f95d5698", "requestId": "fe5bacd7-15e5-4728-8076-2879e1ab14f1", "membership": {"id": "fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "6a7df802-528b-4a7e-82bd-ee469d8c4e5a", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
39159546-3c22-4d06-b579-e0b93b372738	616c3412-96d3-4868-b58f-29f99b8990f5	b1052c48-09a4-4003-a4bd-caf7276d490a	e7f4e8af-1e04-4897-999c-9b3f65d70912	89095fdf-fbbe-4072-a30f-28b93c972cfc	2c9c53d8c89e9c5ee9e4be445f9c5ec66923555dbcbd0d43458b5c914211cfb3	DEMO-e06494da-18	DEMO-E06494DA-18	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:45.424762+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "e7f4e8af-1e04-4897-999c-9b3f65d70912", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:45.424762300Z", "providerRef": "counter:e7f4e8af-1e04-4897-999c-9b3f65d70912"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-18", "confirmedAt": "2026-12-01T13:03:45.424762300Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "616c3412-96d3-4868-b58f-29f99b8990f5", "requestId": "89095fdf-fbbe-4072-a30f-28b93c972cfc", "membership": {"id": "b1052c48-09a4-4003-a4bd-caf7276d490a", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "39159546-3c22-4d06-b579-e0b93b372738", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
750ae54d-d1ac-42e8-8251-5f1fcd65ebc5	ea186826-6288-4e26-a03c-1c1090ebe38c	89f5e329-3e3e-460b-90c6-8495afca660d	c626cebf-f1b2-46e8-a4ae-0655953a677d	036daed2-4814-43ff-b06a-1758809a03a3	e3b370bf4cfd650957bfa4f5ef35fa70587808a5e4a76ff4bd3e7bf328bb019d	DEMO-e06494da-19	DEMO-E06494DA-19	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:45.884942+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "c626cebf-f1b2-46e8-a4ae-0655953a677d", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:45.884942200Z", "providerRef": "counter:c626cebf-f1b2-46e8-a4ae-0655953a677d"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-19", "confirmedAt": "2026-12-01T13:03:45.884942200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "ea186826-6288-4e26-a03c-1c1090ebe38c", "requestId": "036daed2-4814-43ff-b06a-1758809a03a3", "membership": {"id": "89f5e329-3e3e-460b-90c6-8495afca660d", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "750ae54d-d1ac-42e8-8251-5f1fcd65ebc5", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
9d9b2726-3ac1-4049-b632-6c6dff37f1b7	8ac4387b-97eb-40a1-8929-ba35177dae57	3aecf5a0-2b94-448a-8741-f3a17f2745da	71a5b5e5-987f-4c92-a596-61f9c904abba	423953e7-f743-4685-8c66-90bb821e1976	b7a1519283b4b1eb29db31a8cf56f411b3f136a8d396152ee386d1f66936b22f	DEMO-e06494da-20	DEMO-E06494DA-20	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:46.399333+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "71a5b5e5-987f-4c92-a596-61f9c904abba", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:46.399333400Z", "providerRef": "counter:71a5b5e5-987f-4c92-a596-61f9c904abba"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-20", "confirmedAt": "2026-12-01T13:03:46.399333400Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "8ac4387b-97eb-40a1-8929-ba35177dae57", "requestId": "423953e7-f743-4685-8c66-90bb821e1976", "membership": {"id": "3aecf5a0-2b94-448a-8741-f3a17f2745da", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "9d9b2726-3ac1-4049-b632-6c6dff37f1b7", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
2565e781-b93e-4748-8e9b-e09b866b9269	34996f1e-09d6-4846-b8d9-0bf73e1b1396	28020665-bd1b-40a2-9c9a-1d3f6b54e4a3	574880a8-fecc-4643-a2d9-7577673181eb	675c17b4-d0d6-413b-9ef7-a189b6bd45cd	ca2ecd491be5fe4b574f7c4cdc0c755ab7619e66d7e95a8bddceb6e7e408d461	DEMO-e06494da-21	DEMO-E06494DA-21	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:46.874948+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "574880a8-fecc-4643-a2d9-7577673181eb", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:46.874947900Z", "providerRef": "counter:574880a8-fecc-4643-a2d9-7577673181eb"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-21", "confirmedAt": "2026-12-01T13:03:46.874947900Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "34996f1e-09d6-4846-b8d9-0bf73e1b1396", "requestId": "675c17b4-d0d6-413b-9ef7-a189b6bd45cd", "membership": {"id": "28020665-bd1b-40a2-9c9a-1d3f6b54e4a3", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "2565e781-b93e-4748-8e9b-e09b866b9269", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
43a50a8f-4a82-4ce2-87de-94ddb2542381	eb0fc457-2f80-44a4-9003-4c57a970cd7b	533f7b90-2d7b-41f7-8e7d-c554c44adc26	7b7f7e10-1aa6-4a08-805b-57b33a80dc59	79cf7069-a315-435e-a020-afa5f0b66bd0	e32900f4463a6e1d7794da4cf40680764935f640bc18410353e99ecddaa0543b	DEMO-e06494da-22	DEMO-E06494DA-22	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:47.351571+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "7b7f7e10-1aa6-4a08-805b-57b33a80dc59", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:47.351570600Z", "providerRef": "counter:7b7f7e10-1aa6-4a08-805b-57b33a80dc59"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-22", "confirmedAt": "2026-12-01T13:03:47.351570600Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "eb0fc457-2f80-44a4-9003-4c57a970cd7b", "requestId": "79cf7069-a315-435e-a020-afa5f0b66bd0", "membership": {"id": "533f7b90-2d7b-41f7-8e7d-c554c44adc26", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "43a50a8f-4a82-4ce2-87de-94ddb2542381", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
75c00bc5-85fe-4935-98ef-45484da51c5c	425e2b6f-e0a6-41f9-978a-b4c4253e9045	3de3d716-5a36-47ad-ba67-3ea341392c2c	955dd778-a05c-40d0-98f0-104954938e2f	4e8bfe98-89be-492c-ad14-82245d5edcab	d73e4ea0df57aecfde349c59951db4dfc3fdd992686acf7c013954a8b9e1f9e2	DEMO-e06494da-23	DEMO-E06494DA-23	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:47.877358+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "955dd778-a05c-40d0-98f0-104954938e2f", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:47.877357700Z", "providerRef": "counter:955dd778-a05c-40d0-98f0-104954938e2f"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-23", "confirmedAt": "2026-12-01T13:03:47.877357700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "425e2b6f-e0a6-41f9-978a-b4c4253e9045", "requestId": "4e8bfe98-89be-492c-ad14-82245d5edcab", "membership": {"id": "3de3d716-5a36-47ad-ba67-3ea341392c2c", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "75c00bc5-85fe-4935-98ef-45484da51c5c", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
f8b66481-c03e-4e4c-8aa6-079d5f787fbe	a34f8912-6c23-4be3-a3ea-08f05a9e0a86	31643e95-f4d7-4469-91d9-3f123c4686ef	2137b556-c457-4ab1-81b6-a925b0bdf794	7ac7dd4a-cb50-4c57-9d8e-483f614326c6	57ea7cc3651322cb313c8a3ac7bdb2f663801db26362f616ffc367ff1a1485e1	DEMO-e06494da-24	DEMO-E06494DA-24	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:48.389644+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2137b556-c457-4ab1-81b6-a925b0bdf794", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:48.389644100Z", "providerRef": "counter:2137b556-c457-4ab1-81b6-a925b0bdf794"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-24", "confirmedAt": "2026-12-01T13:03:48.389644100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "a34f8912-6c23-4be3-a3ea-08f05a9e0a86", "requestId": "7ac7dd4a-cb50-4c57-9d8e-483f614326c6", "membership": {"id": "31643e95-f4d7-4469-91d9-3f123c4686ef", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "f8b66481-c03e-4e4c-8aa6-079d5f787fbe", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
1af761ff-bf54-430a-8717-fc2837603924	3ab2482d-b000-4e3a-94a2-af7b324582c5	dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8	52f328e4-8770-44c2-b7c7-983e1e30390d	dc38b2f6-53c3-4bf1-9766-31ea80128d61	69232d29568501a178c726c9125820670c7c7658e86176dfee0f73af6f80a7b5	DEMO-e06494da-25	DEMO-E06494DA-25	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:48.909277+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "52f328e4-8770-44c2-b7c7-983e1e30390d", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:48.909276700Z", "providerRef": "counter:52f328e4-8770-44c2-b7c7-983e1e30390d"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-25", "confirmedAt": "2026-12-01T13:03:48.909276700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "3ab2482d-b000-4e3a-94a2-af7b324582c5", "requestId": "dc38b2f6-53c3-4bf1-9766-31ea80128d61", "membership": {"id": "dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "1af761ff-bf54-430a-8717-fc2837603924", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
3c67a5e9-7e35-4264-a5ef-3ec4fee755ac	7f3b48bd-df7b-461e-9bb0-85790c01009f	6be567d3-610d-4c89-a008-eda4bfa0c250	2be44ad0-30bc-4bc5-b670-a09f611b0064	f740c62a-fb82-4a02-a88b-c268961af8fe	76aec5428104a9cc9d288c009590e699d278dea9d17cc34c44d27feb78613d46	DEMO-e06494da-26	DEMO-E06494DA-26	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:49.397632+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "2be44ad0-30bc-4bc5-b670-a09f611b0064", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:49.397631800Z", "providerRef": "counter:2be44ad0-30bc-4bc5-b670-a09f611b0064"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-26", "confirmedAt": "2026-12-01T13:03:49.397631800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "7f3b48bd-df7b-461e-9bb0-85790c01009f", "requestId": "f740c62a-fb82-4a02-a88b-c268961af8fe", "membership": {"id": "6be567d3-610d-4c89-a008-eda4bfa0c250", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "3c67a5e9-7e35-4264-a5ef-3ec4fee755ac", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
a72fe540-b70a-4086-aa18-d0c518f53db4	37f9bca5-0fe4-48f2-b261-31a747fb5aac	dc3747cd-8bc4-4dfb-bfd4-a6beabc59078	9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a	7d7c6047-c6af-464f-b216-d728082a4128	7bd0da8442051509950d0c12e3a48d70bc40ca91ae3b0f9e6082eaa01e115b2b	DEMO-e06494da-28	DEMO-E06494DA-28	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:50.383149+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:50.383149300Z", "providerRef": "counter:9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-28", "confirmedAt": "2026-12-01T13:03:50.383149300Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "37f9bca5-0fe4-48f2-b261-31a747fb5aac", "requestId": "7d7c6047-c6af-464f-b216-d728082a4128", "membership": {"id": "dc3747cd-8bc4-4dfb-bfd4-a6beabc59078", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "a72fe540-b70a-4086-aa18-d0c518f53db4", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
d67c6f9b-d816-4251-8eb9-4db858aeb84c	14ed0d8e-99b1-4240-99f0-40baab316d5f	8e3d1156-4629-42fe-bcb5-c1d10a49ed65	252836fe-a58d-42c8-b252-cf77f9b12b14	89b9e084-ccc8-4bc6-a828-908287877f43	d4a79c076d753c66de1db80fcd82ea9f49e1fe66e09cab2f39c3e345aa817eb7	DEMO-e06494da-29	DEMO-E06494DA-29	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:50.848263+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "252836fe-a58d-42c8-b252-cf77f9b12b14", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:50.848262900Z", "providerRef": "counter:252836fe-a58d-42c8-b252-cf77f9b12b14"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-29", "confirmedAt": "2026-12-01T13:03:50.848262900Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "14ed0d8e-99b1-4240-99f0-40baab316d5f", "requestId": "89b9e084-ccc8-4bc6-a828-908287877f43", "membership": {"id": "8e3d1156-4629-42fe-bcb5-c1d10a49ed65", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "d67c6f9b-d816-4251-8eb9-4db858aeb84c", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
eeb8ede0-0af3-4b30-a958-b5c804398e10	c31b0e5a-da24-4cef-8aa8-2803747b269d	1d46eb0f-7477-43c5-b209-d4a0aefff069	6210dd21-a06b-4a1f-a17d-7c5b97cd192b	08ec7197-53b9-40dd-b452-0bf4342dff08	6b1ce307e7341f03f913f401a7f37e1e4959ebc842f2f037321bc2c7662da5d4	DEMO-e06494da-31	DEMO-E06494DA-31	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:51.836741+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "6210dd21-a06b-4a1f-a17d-7c5b97cd192b", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:51.836741100Z", "providerRef": "counter:6210dd21-a06b-4a1f-a17d-7c5b97cd192b"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-31", "confirmedAt": "2026-12-01T13:03:51.836741100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "c31b0e5a-da24-4cef-8aa8-2803747b269d", "requestId": "08ec7197-53b9-40dd-b452-0bf4342dff08", "membership": {"id": "1d46eb0f-7477-43c5-b209-d4a0aefff069", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "eeb8ede0-0af3-4b30-a958-b5c804398e10", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
8257428f-4217-4900-8916-0d31cee72164	2e052045-bddd-4d53-879b-28694fa7c5bb	00be3e6f-ecb8-4ae5-8600-61e42a5b15e3	fb2b305e-4e95-4f8f-b946-2d3f0a9501c0	2dd7379e-5b3a-4652-9b89-3b7dc7b4cb25	e0597ec7247f7d015b322acf0ff5379107c8d53f9296308c511c8993d7ef41e3	DEMO-e06494da-27	DEMO-E06494DA-27	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:49.871417+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "fb2b305e-4e95-4f8f-b946-2d3f0a9501c0", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:49.871417Z", "providerRef": "counter:fb2b305e-4e95-4f8f-b946-2d3f0a9501c0"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-27", "confirmedAt": "2026-12-01T13:03:49.871417Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "2e052045-bddd-4d53-879b-28694fa7c5bb", "requestId": "2dd7379e-5b3a-4652-9b89-3b7dc7b4cb25", "membership": {"id": "00be3e6f-ecb8-4ae5-8600-61e42a5b15e3", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "8257428f-4217-4900-8916-0d31cee72164", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
22e9abe3-ceb3-4d22-9ad6-d9b15b52d563	9d66cccf-4be6-4e92-80bd-814d98a2461d	adbb8e45-6318-487d-a0bb-20650251f5bc	fb3112ab-2956-4821-9965-51c797c565d9	9379ac04-8092-4fac-b49c-cd23b7dc5225	4ed563baf3e9dd9076ac25803dfbdb8ecab06294905031258c10428ca63eb0de	DEMO-e06494da-30	DEMO-E06494DA-30	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:51.361015+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "fb3112ab-2956-4821-9965-51c797c565d9", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:51.361015100Z", "providerRef": "counter:fb3112ab-2956-4821-9965-51c797c565d9"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-30", "confirmedAt": "2026-12-01T13:03:51.361015100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "9d66cccf-4be6-4e92-80bd-814d98a2461d", "requestId": "9379ac04-8092-4fac-b49c-cd23b7dc5225", "membership": {"id": "adbb8e45-6318-487d-a0bb-20650251f5bc", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "22e9abe3-ceb3-4d22-9ad6-d9b15b52d563", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
08ffe0df-00ae-468d-a186-e5c9cfe3dffb	fc436838-6844-4bd1-b2c8-47b8f4d8dd22	f5088d0d-4e9b-4969-815d-40022662aa3a	b2989191-2f1c-4bd0-96aa-a928e977da74	c27afa69-6ef2-4647-8af3-cc50a602ca56	2a175b4e8973c1837cdae6f1d07ae5353e0577afac7fc06b1ce343960ff6e080	DEMO-e06494da-35	DEMO-E06494DA-35	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:53.841845+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "b2989191-2f1c-4bd0-96aa-a928e977da74", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:53.841844700Z", "providerRef": "counter:b2989191-2f1c-4bd0-96aa-a928e977da74"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-35", "confirmedAt": "2026-12-01T13:03:53.841844700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "fc436838-6844-4bd1-b2c8-47b8f4d8dd22", "requestId": "c27afa69-6ef2-4647-8af3-cc50a602ca56", "membership": {"id": "f5088d0d-4e9b-4969-815d-40022662aa3a", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "08ffe0df-00ae-468d-a186-e5c9cfe3dffb", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
b9106e9b-5a23-4e16-91f1-ba688cb6eedb	676d6193-43a5-48d8-be86-da7630d060e0	79e0c96a-ec0a-4877-bb24-17db9117edc1	d2999df8-2818-4854-ad7e-93d81fe64ce5	d2b9b193-ffbf-4c78-88be-e2a926ded9ec	52cfeda5845ac1fb059f608ef839a595e8787081494dd50c8d0846845752d220	DEMO-e06494da-38	DEMO-E06494DA-38	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:55.307936+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "d2999df8-2818-4854-ad7e-93d81fe64ce5", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:55.307936400Z", "providerRef": "counter:d2999df8-2818-4854-ad7e-93d81fe64ce5"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-38", "confirmedAt": "2026-12-01T13:03:55.307936400Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "676d6193-43a5-48d8-be86-da7630d060e0", "requestId": "d2b9b193-ffbf-4c78-88be-e2a926ded9ec", "membership": {"id": "79e0c96a-ec0a-4877-bb24-17db9117edc1", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "b9106e9b-5a23-4e16-91f1-ba688cb6eedb", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
46672b6e-0173-45ee-b758-2b9eb98a48d1	f407984e-b6ea-4a51-9b79-86bcdc358609	7a9d6f88-fad0-4692-98e3-96e6900f05e6	836a559c-1d15-4170-b8b4-940306c1d3b5	aee99269-3705-4447-80de-73ff59249545	bcc8585a1b5dfc809c37c3af6842b38f272282700157a1350c4d81f6eeb0edac	DEMO-e06494da-41	DEMO-E06494DA-41	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:56.789668+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "836a559c-1d15-4170-b8b4-940306c1d3b5", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:56.789667500Z", "providerRef": "counter:836a559c-1d15-4170-b8b4-940306c1d3b5"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-41", "confirmedAt": "2026-12-01T13:03:56.789667500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "f407984e-b6ea-4a51-9b79-86bcdc358609", "requestId": "aee99269-3705-4447-80de-73ff59249545", "membership": {"id": "7a9d6f88-fad0-4692-98e3-96e6900f05e6", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "46672b6e-0173-45ee-b758-2b9eb98a48d1", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
33862582-f51d-4399-b519-1708a3c98a9d	d2067d48-016f-4362-89c4-672fc4f85349	e55e85eb-a449-44c1-af24-5fbc88e34487	71b2f9f8-ee17-4a8b-ba8c-a7f8030de704	1609edc0-7cf4-4865-9c85-d61824fb36ed	ff5ecbfe586e5473fe34958d0cefe269eda732dc7d99c7346b3d1db772832a5f	DEMO-e06494da-44	DEMO-E06494DA-44	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:58.271943+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "71b2f9f8-ee17-4a8b-ba8c-a7f8030de704", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:58.271943Z", "providerRef": "counter:71b2f9f8-ee17-4a8b-ba8c-a7f8030de704"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-44", "confirmedAt": "2026-12-01T13:03:58.271943Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "d2067d48-016f-4362-89c4-672fc4f85349", "requestId": "1609edc0-7cf4-4865-9c85-d61824fb36ed", "membership": {"id": "e55e85eb-a449-44c1-af24-5fbc88e34487", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "33862582-f51d-4399-b519-1708a3c98a9d", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
5ffef3a8-3022-4a21-beb0-0165f10bf1e9	0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	66abe0f8-28ce-40e4-be26-6057458691f8	58397d26-b2af-49c7-a765-8e455c2e4722	2ab25c56-879d-45e1-95ec-0794a44f444b	e4e2b5d2a5fc40d12051fcb799b40d70c40c460c3a861eb7092d20b9a015b2a6	DEMO-e06494da-32	DEMO-E06494DA-32	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:52.342104+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "58397d26-b2af-49c7-a765-8e455c2e4722", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:52.342103500Z", "providerRef": "counter:58397d26-b2af-49c7-a765-8e455c2e4722"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-32", "confirmedAt": "2026-12-01T13:03:52.342103500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "0bd5ce3e-faf9-4719-b9ed-905f3a5f5506", "requestId": "2ab25c56-879d-45e1-95ec-0794a44f444b", "membership": {"id": "66abe0f8-28ce-40e4-be26-6057458691f8", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "5ffef3a8-3022-4a21-beb0-0165f10bf1e9", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
aaa92db6-513f-4634-9692-fbde55e1629f	c1801c78-d611-449b-a094-eec398d2977d	20d51adf-2a21-4d58-ab8a-1873f5530242	834dcd16-30d1-4a0d-af5a-c68ab283b801	224021ad-da8f-421a-9e8a-9e69dbaa65b3	07c2f0720ff10de9f0455caefaf8b327a36d3a15035b72064a40368efbbb6947	DEMO-e06494da-33	DEMO-E06494DA-33	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:52.845716+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "834dcd16-30d1-4a0d-af5a-c68ab283b801", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:52.845715800Z", "providerRef": "counter:834dcd16-30d1-4a0d-af5a-c68ab283b801"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-33", "confirmedAt": "2026-12-01T13:03:52.845715800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "c1801c78-d611-449b-a094-eec398d2977d", "requestId": "224021ad-da8f-421a-9e8a-9e69dbaa65b3", "membership": {"id": "20d51adf-2a21-4d58-ab8a-1873f5530242", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "aaa92db6-513f-4634-9692-fbde55e1629f", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
ec3fa1bb-9446-4c0b-af59-037624d58504	561dd508-a7eb-40be-9aca-d6d6592745ff	ff778fb9-ba61-412c-a1d1-611c3693510e	e8be2975-ef72-43ff-994d-43d44306c0ad	1cf34b7a-1d47-432b-8c2a-52992e2f6482	c6068b07f400af23e1a83edd68e73f547e373238bb7c8aaca80713c172f1e50d	DEMO-e06494da-34	DEMO-E06494DA-34	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:53.326233+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "e8be2975-ef72-43ff-994d-43d44306c0ad", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:53.326232800Z", "providerRef": "counter:e8be2975-ef72-43ff-994d-43d44306c0ad"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-34", "confirmedAt": "2026-12-01T13:03:53.326232800Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "561dd508-a7eb-40be-9aca-d6d6592745ff", "requestId": "1cf34b7a-1d47-432b-8c2a-52992e2f6482", "membership": {"id": "ff778fb9-ba61-412c-a1d1-611c3693510e", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "ec3fa1bb-9446-4c0b-af59-037624d58504", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
98c02244-ef11-4f3a-b600-04f399f4a687	9799ee52-2482-4e2d-9f53-ec2496162451	d38e7006-1ff1-42c8-82e0-b8cca5ca9d61	8efd2f9e-6f02-40d7-8439-ffcb5b356c69	6ffa3ce3-9e0c-4467-a233-57de3a2350be	cc3fdc42c08e744762ea181cd8baaf95cd044fbb3be584377277412052a4bd76	DEMO-e06494da-36	DEMO-E06494DA-36	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:54.307443+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "8efd2f9e-6f02-40d7-8439-ffcb5b356c69", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:54.307443300Z", "providerRef": "counter:8efd2f9e-6f02-40d7-8439-ffcb5b356c69"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-36", "confirmedAt": "2026-12-01T13:03:54.307443300Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "9799ee52-2482-4e2d-9f53-ec2496162451", "requestId": "6ffa3ce3-9e0c-4467-a233-57de3a2350be", "membership": {"id": "d38e7006-1ff1-42c8-82e0-b8cca5ca9d61", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "98c02244-ef11-4f3a-b600-04f399f4a687", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
fdc3a7fa-5767-4f6c-835a-f79a29c90a18	d4729810-17a1-41e6-91d8-d588c5d31724	4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e	857c8b3a-077c-4133-8d26-ec927cedc3f3	95282900-25f9-4bcb-815c-a37c610c72b5	691723be99ca06cbb98d88f89729c23bb8c3e0e310ff7f9c5d97b7ee2e71162f	DEMO-e06494da-37	DEMO-E06494DA-37	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:54.800573+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "857c8b3a-077c-4133-8d26-ec927cedc3f3", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:54.800572600Z", "providerRef": "counter:857c8b3a-077c-4133-8d26-ec927cedc3f3"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-37", "confirmedAt": "2026-12-01T13:03:54.800572600Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "d4729810-17a1-41e6-91d8-d588c5d31724", "requestId": "95282900-25f9-4bcb-815c-a37c610c72b5", "membership": {"id": "4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "fdc3a7fa-5767-4f6c-835a-f79a29c90a18", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
cc195ba2-3949-4d17-8e42-c32f054ed924	6eab6a05-47f6-4726-9b2a-d9980314f568	4df2ac90-6f5e-46fc-8ab8-28f84b0bf409	d0fa741c-a677-460e-9d5e-e48b034733e1	2fc08fc3-cf94-486a-ae91-1b18fa0ffe5f	e785a56c9a3c918823bdd13084f69fd258e6814622d631900d7b8eef7d5ff1da	DEMO-e06494da-39	DEMO-E06494DA-39	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:55.772529+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "d0fa741c-a677-460e-9d5e-e48b034733e1", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:55.772529100Z", "providerRef": "counter:d0fa741c-a677-460e-9d5e-e48b034733e1"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-39", "confirmedAt": "2026-12-01T13:03:55.772529100Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "6eab6a05-47f6-4726-9b2a-d9980314f568", "requestId": "2fc08fc3-cf94-486a-ae91-1b18fa0ffe5f", "membership": {"id": "4df2ac90-6f5e-46fc-8ab8-28f84b0bf409", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "cc195ba2-3949-4d17-8e42-c32f054ed924", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
8936a0c0-aaeb-4c0f-851b-c6672aba1393	d5f8d070-e763-448d-b7aa-eac04103ab6c	9ba3f716-50ea-4eaf-a5a2-859eebc9684c	e1562c20-3331-4ead-863d-22e43d760eb1	155a8533-4987-4d9c-b36e-018096dc3a90	2d6aa5f46f5298f400ce6a3a8e69638b9a0f9d37cecbbd15f332f17c3f081a34	DEMO-e06494da-40	DEMO-E06494DA-40	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:56.327865+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "e1562c20-3331-4ead-863d-22e43d760eb1", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:56.327865200Z", "providerRef": "counter:e1562c20-3331-4ead-863d-22e43d760eb1"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-40", "confirmedAt": "2026-12-01T13:03:56.327865200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "d5f8d070-e763-448d-b7aa-eac04103ab6c", "requestId": "155a8533-4987-4d9c-b36e-018096dc3a90", "membership": {"id": "9ba3f716-50ea-4eaf-a5a2-859eebc9684c", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "8936a0c0-aaeb-4c0f-851b-c6672aba1393", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
6b21ec22-c4f1-4737-a41d-7ffb6a3f2d74	28cc16e2-a8e2-433d-b5de-4306c4c30fc8	074fdcac-c95b-4fb0-b060-404fcd2e5e58	8ca6f0a9-8881-45ea-86d7-f28294bf9715	40da3956-ac32-4bf4-b653-61674eb9b974	958fc4f03fd50ddf2ae4c26cee5d7dbbf18ec6f2eba0435b4454d59c7445428e	DEMO-e06494da-42	DEMO-E06494DA-42	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:57.275999+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "8ca6f0a9-8881-45ea-86d7-f28294bf9715", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:57.275999Z", "providerRef": "counter:8ca6f0a9-8881-45ea-86d7-f28294bf9715"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-42", "confirmedAt": "2026-12-01T13:03:57.275999Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "28cc16e2-a8e2-433d-b5de-4306c4c30fc8", "requestId": "40da3956-ac32-4bf4-b653-61674eb9b974", "membership": {"id": "074fdcac-c95b-4fb0-b060-404fcd2e5e58", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "6b21ec22-c4f1-4737-a41d-7ffb6a3f2d74", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
41b7e678-648b-4d8c-ab54-227064067934	ff1a0b85-117b-48d7-b94b-ad957a6950c3	64bbc25d-09c1-4a11-ad56-bfcb8bc4516b	515148ca-5104-4608-ba2a-7bfc87d3b825	e75066ed-63f6-461c-a5e6-c37869efc622	2c01d082114d92ca33ce80ee0d5de677950c7501e32b1805ed15b3b11ba66984	DEMO-e06494da-43	DEMO-E06494DA-43	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:57.786084+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "515148ca-5104-4608-ba2a-7bfc87d3b825", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:57.786084200Z", "providerRef": "counter:515148ca-5104-4608-ba2a-7bfc87d3b825"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-43", "confirmedAt": "2026-12-01T13:03:57.786084200Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "ff1a0b85-117b-48d7-b94b-ad957a6950c3", "requestId": "e75066ed-63f6-461c-a5e6-c37869efc622", "membership": {"id": "64bbc25d-09c1-4a11-ad56-bfcb8bc4516b", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "41b7e678-648b-4d8c-ab54-227064067934", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
3a7ac14f-3366-49e0-a1c8-2741c60f8c20	c3045313-9b6d-425c-aba6-962ff528ef63	7694fb91-9729-4505-8ea0-5e86be04c155	b9f8acb4-35a7-4d4b-bf6c-9987f34708eb	ab94ef42-07ea-4d8c-89a2-62277d49686e	138b3b73f8c71c391e21d3444f5f060c9fe352150261ed26622b7c6660aafca3	DEMO-e06494da-45	DEMO-E06494DA-45	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:58.785846+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "b9f8acb4-35a7-4d4b-bf6c-9987f34708eb", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:58.785845500Z", "providerRef": "counter:b9f8acb4-35a7-4d4b-bf6c-9987f34708eb"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-45", "confirmedAt": "2026-12-01T13:03:58.785845500Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "c3045313-9b6d-425c-aba6-962ff528ef63", "requestId": "ab94ef42-07ea-4d8c-89a2-62277d49686e", "membership": {"id": "7694fb91-9729-4505-8ea0-5e86be04c155", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "3a7ac14f-3366-49e0-a1c8-2741c60f8c20", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
ce49d57a-47a4-457e-a93f-5d4fee342b32	5beab232-3078-4f9b-b341-efedca1f9ce6	aebcb4e4-1003-4abb-abbe-097490991cc8	dc222f4e-da04-4c00-aaa9-c6973caed211	f60a86e9-dc13-4846-8242-d893f3f99958	c45bd41850cf7a4060e1a04d234efb55144158cb8db67a96abd8f9c2f951aa39	DEMO-e06494da-46	DEMO-E06494DA-46	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:59.286767+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "dc222f4e-da04-4c00-aaa9-c6973caed211", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:59.286767400Z", "providerRef": "counter:dc222f4e-da04-4c00-aaa9-c6973caed211"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-46", "confirmedAt": "2026-12-01T13:03:59.286767400Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "5beab232-3078-4f9b-b341-efedca1f9ce6", "requestId": "f60a86e9-dc13-4846-8242-d893f3f99958", "membership": {"id": "aebcb4e4-1003-4abb-abbe-097490991cc8", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "ce49d57a-47a4-457e-a93f-5d4fee342b32", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
ca287a9d-74c1-4a03-ba4b-9fac94fa0022	a496c42c-532a-47a3-aa9a-cf4ee4b73a1f	cbabc6be-df1b-42e0-a932-1d11a03ae6c0	9e483583-2a8c-4445-90f6-3fa4bb205ecc	a373da35-7c8e-4606-8d2d-2564ca748cac	50cd4a5166a98b84750c22147885ed10aca01bfee4a7ddad9191f88a33bdf6e7	DEMO-e06494da-47	DEMO-E06494DA-47	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:03:59.767251+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "9e483583-2a8c-4445-90f6-3fa4bb205ecc", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:03:59.767251Z", "providerRef": "counter:9e483583-2a8c-4445-90f6-3fa4bb205ecc"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-47", "confirmedAt": "2026-12-01T13:03:59.767251Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "a496c42c-532a-47a3-aa9a-cf4ee4b73a1f", "requestId": "a373da35-7c8e-4606-8d2d-2564ca748cac", "membership": {"id": "cbabc6be-df1b-42e0-a932-1d11a03ae6c0", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "ca287a9d-74c1-4a03-ba4b-9fac94fa0022", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
e5e3a060-5616-4e6e-bc00-bb2c280ea01c	648000c3-a050-4f2c-a95d-670eb0029eeb	aff98e1f-82c2-4aaa-a65f-fe4ef3a63130	802670d1-bae5-42d6-8a01-364e2da693f4	10fc3986-b1dc-49f1-8abf-ebbc95f64562	67eed6685bce7e6be77883b1fad7b7ec42ff7a98a7378cf4b907b86372ee57f9	DEMO-e06494da-48	DEMO-E06494DA-48	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:00.267539+00	1200000.00	180	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "802670d1-bae5-42d6-8a01-364e2da693f4", "amount": 1200000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:04:00.267539300Z", "providerRef": "counter:802670d1-bae5-42d6-8a01-364e2da693f4"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-48", "confirmedAt": "2026-12-01T13:04:00.267539300Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "648000c3-a050-4f2c-a95d-670eb0029eeb", "requestId": "10fc3986-b1dc-49f1-8abf-ebbc95f64562", "membership": {"id": "aff98e1f-82c2-4aaa-a65f-fe4ef3a63130", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "ACTIVE", "endDate": "2027-05-29", "planName": "Bền bỉ 180 ngày", "startDate": "2026-12-01"}, "activationId": "e5e3a060-5616-4e6e-bc00-bb2c280ea01c", "planSnapshot": {"name": "Bền bỉ 180 ngày", "currency": "VND", "listedPrice": 1200000.00, "durationDays": 180}}
054335e8-025c-4b0b-aa0d-023807d00927	2008c661-c027-4c75-a90c-d685aa80b719	098356a4-13f4-4256-9124-a3bf671b31bf	3e3244f8-35c4-4647-9237-0f0d6175eb24	f156cea3-f1d6-449b-b824-6fc141bdff54	ee7f1d2e36bad9eae7aa36d96465aeb3679fc1c0e38c705b2ee247cf2a059cc2	DEMO-e06494da-49	DEMO-E06494DA-49	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:00.72466+00	300000.00	30	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "3e3244f8-35c4-4647-9237-0f0d6175eb24", "amount": 300000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:04:00.724659600Z", "providerRef": "counter:3e3244f8-35c4-4647-9237-0f0d6175eb24"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-49", "confirmedAt": "2026-12-01T13:04:00.724659600Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "2008c661-c027-4c75-a90c-d685aa80b719", "requestId": "f156cea3-f1d6-449b-b824-6fc141bdff54", "membership": {"id": "098356a4-13f4-4256-9124-a3bf671b31bf", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "ACTIVE", "endDate": "2026-12-30", "planName": "Khởi động 30 ngày", "startDate": "2026-12-01"}, "activationId": "054335e8-025c-4b0b-aa0d-023807d00927", "planSnapshot": {"name": "Khởi động 30 ngày", "currency": "VND", "listedPrice": 300000.00, "durationDays": 30}}
b182e355-ed47-4402-acfa-3b23e0dd2e94	54b892d5-9dd9-4645-892f-ccd780005c3c	0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16	39fd01c6-5deb-4703-b290-caf125ff11f1	1538a8a6-9449-4519-9de5-b4d3843c366b	522cb11bcaecf1881291ddb9ded170bd9949f17dc2269aaf0199a7cd9a3cfeef	DEMO-e06494da-50	DEMO-E06494DA-50	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:01.253654+00	750000.00	90	VND	Dữ liệu tổng hợp phục vụ bảo vệ FitCenter	{"payment": {"id": "39fd01c6-5deb-4703-b290-caf125ff11f1", "amount": 750000.00, "status": "SUCCESS", "provider": "COUNTER", "processedAt": "2026-12-01T13:04:01.253653700Z", "providerRef": "counter:39fd01c6-5deb-4703-b290-caf125ff11f1"}, "receipt": {"note": "Dữ liệu tổng hợp phục vụ bảo vệ FitCenter", "receiptRef": "DEMO-e06494da-50", "confirmedAt": "2026-12-01T13:04:01.253653700Z", "confirmedByUserId": "c0eca0b0-ee16-49f9-b6fd-041b7e381d46"}, "memberId": "54b892d5-9dd9-4645-892f-ccd780005c3c", "requestId": "1538a8a6-9449-4519-9de5-b4d3843c366b", "membership": {"id": "0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "ACTIVE", "endDate": "2027-02-28", "planName": "Đồng hành 90 ngày", "startDate": "2026-12-01"}, "activationId": "b182e355-ed47-4402-acfa-3b23e0dd2e94", "planSnapshot": {"name": "Đồng hành 90 ngày", "currency": "VND", "listedPrice": 750000.00, "durationDays": 90}}
\.


--
-- Data for Name: membership_paid_periods; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.membership_paid_periods (id, member_id, membership_id, plan_id, plan_name_snapshot, source, start_date, end_date, amount_snapshot, duration_days_snapshot, currency, payment_transaction_id, created_at) FROM stdin;
28d6c49c-3be3-4bc5-bead-e2e7301ce6b3	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	Sieu Nhan	INITIAL_COUNTER	2026-11-27	2026-12-26	100000.00	30	VND	5a992f46-432f-497c-9cb4-74b4a42073ea	2026-11-27 16:21:20.539174+00
8c0b2c28-3723-4df7-90e3-9da19ef42781	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	Sieu Nhan	RENEWAL	2026-12-27	2027-01-25	100000.00	30	VND	c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	2026-11-27 22:31:45.379133+00
3bd68a68-d24b-4573-a4d5-b307eb3cdcf0	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	Sieu Nhan	RENEWAL	2027-01-26	2027-02-24	100000.00	30	VND	9d7b3efb-92c3-4146-b66d-9e5be3daef52	2026-11-27 22:31:48.031301+00
c5bbc096-3c67-4d7e-a675-f4532ef5777c	127c899d-5a57-4db7-8581-5239a4f91e4c	997c12bb-2fdc-41fd-84bb-d60942d11e38	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	7206a9ab-1d4d-4e55-b935-4afa9bbc84ac	2026-12-01 13:03:36.698372+00
9be0d383-d5ae-4f95-9da1-4ace8540ee8d	a10253da-0c79-44ff-a466-caf27c5b15b0	7f146716-20aa-4dd6-a8a7-afd06efeaf06	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	cfc088ca-27be-41c8-b0cd-fb3609cbee6b	2026-12-01 13:03:37.184368+00
1da753d9-0087-49d5-89be-9454fad8b671	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	c5ffac73-c23c-4a8c-a105-ed68f12240fa	2026-12-01 13:03:37.703443+00
342dc24f-a9cb-493b-a4c5-8f4b7181beec	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	441c6611-2c98-4542-b7d3-fb6fb7b7c949	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	391210eb-a4d8-4abc-ad94-d4b2033bb7ac	2026-12-01 13:03:38.205117+00
b995e95a-09f0-4b1b-a0fa-ae2181852e3b	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	049ef4a4-e35c-4bd1-affe-b588a46ad041	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	644ed06d-7ae3-4562-a355-4588d832eb8e	2026-12-01 13:03:38.673873+00
8d3525e8-1314-4c8a-afd9-0f37ef4a45ce	c00b29c4-0d27-458a-87cf-69ec5e098f0c	15e54c52-1215-4f5d-a3b7-8756d94684a9	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	2240c978-70c2-49f5-8b2e-51eca84a546a	2026-12-01 13:03:39.208829+00
5007499d-de20-4367-9add-c69355b4b649	ea2a75bd-a83a-4970-a44e-302a49b06f3c	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	526d0e85-040a-4929-91ee-12c95c6a5f50	2026-12-01 13:03:39.679291+00
96a98ce0-1337-4a2b-90a1-9aa6f9753d83	35fbb3ad-0615-4b1b-9534-ba9e36269fce	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	ba7ea4e2-2508-4dde-a404-395a2b3255cb	2026-12-01 13:03:40.233271+00
a000fc35-4b68-4ee3-b5a5-394b5a0c36e7	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	559f8832-ae59-4290-9e94-212f6f46d3f8	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	0d5378ab-009c-4b30-b871-12da6fb1c6e5	2026-12-01 13:03:40.746287+00
99c7b01f-1408-4303-935d-5626918d97b2	d862bd65-1397-41dd-bed9-6ad9e6394fe1	57b92f9a-6ed6-4637-a949-490006c22168	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	4405d397-1716-425e-88d6-24538e10a1d5	2026-12-01 13:03:41.231046+00
83312f8a-63ea-4b56-a1bd-96628bbc93be	4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	2f3194dc-a045-4cad-a9c6-dc86cd031ca2	2026-12-01 13:03:41.759381+00
e2e7607d-45a8-4e41-864a-2a124addc038	64e142b7-7f16-482b-b419-48e36cc2966c	bf7598b7-4248-4b01-bb15-af445cf3853b	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	954afe2a-4448-4c3c-9351-c4f1fe5124b0	2026-12-01 13:03:42.248127+00
e6e37d48-4fbd-4af5-8d41-eb2f5c3fc042	59ee8c6e-1027-4cd1-8003-f0abe61f131f	99e1f992-8e43-4748-8df0-8c9f035f7b02	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	2bd73277-9407-4020-ab0f-a035e31ed187	2026-12-01 13:03:42.826552+00
c461dac9-f6dc-4fe7-9f19-b8b87eaaa3ed	2760171d-f3f0-4615-ba40-be2b94529060	37869c63-d554-49dc-8dfa-26464cb70e24	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	9586b93a-feb9-4c85-b03f-fa71da379ffe	2026-12-01 13:03:43.36406+00
2d97f484-dba4-47a4-a745-bafdbdc409ba	9d292d6c-ad64-485a-ba27-d341d41f075b	a0e2a9c6-85f5-48a1-a7c9-3034398b8de8	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	8ed982d3-eb3b-41f7-9c92-665803606e67	2026-12-01 13:03:43.88019+00
bce49506-9c97-4834-9d59-f846ada6b25d	1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	f80ef847-2cb4-4cff-b286-199321fcad2e	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	2eb03589-e823-4c54-9fc8-42c8515ff237	2026-12-01 13:03:44.397166+00
9872c484-b6e8-4942-9e3a-b126dff42b00	44bf9049-039f-46ed-86f1-5ef1f95d5698	fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	a72deac8-0255-4076-b8a2-a423e7db322c	2026-12-01 13:03:44.902589+00
3504a5ee-f08d-40b4-a0cc-d4c87e53cedf	616c3412-96d3-4868-b58f-29f99b8990f5	b1052c48-09a4-4003-a4bd-caf7276d490a	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	e7f4e8af-1e04-4897-999c-9b3f65d70912	2026-12-01 13:03:45.41902+00
68dfa478-acff-4bf7-8b93-661dce4d1273	ea186826-6288-4e26-a03c-1c1090ebe38c	89f5e329-3e3e-460b-90c6-8495afca660d	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	c626cebf-f1b2-46e8-a4ae-0655953a677d	2026-12-01 13:03:45.878091+00
f6cefb2e-41b3-4403-a2b0-a77871f5860f	8ac4387b-97eb-40a1-8929-ba35177dae57	3aecf5a0-2b94-448a-8741-f3a17f2745da	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	71a5b5e5-987f-4c92-a596-61f9c904abba	2026-12-01 13:03:46.392579+00
14b2a685-80b4-448e-ab20-264aa8bd1dc0	34996f1e-09d6-4846-b8d9-0bf73e1b1396	28020665-bd1b-40a2-9c9a-1d3f6b54e4a3	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	574880a8-fecc-4643-a2d9-7577673181eb	2026-12-01 13:03:46.868049+00
5c0dbf73-34f4-4d72-86ba-8d299c572b33	eb0fc457-2f80-44a4-9003-4c57a970cd7b	533f7b90-2d7b-41f7-8e7d-c554c44adc26	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	7b7f7e10-1aa6-4a08-805b-57b33a80dc59	2026-12-01 13:03:47.342581+00
3be45334-7c85-4cfa-bedd-1345c6719fcc	425e2b6f-e0a6-41f9-978a-b4c4253e9045	3de3d716-5a36-47ad-ba67-3ea341392c2c	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	955dd778-a05c-40d0-98f0-104954938e2f	2026-12-01 13:03:47.867944+00
2d605fe4-677e-4ab0-abb1-8eb32af21516	a34f8912-6c23-4be3-a3ea-08f05a9e0a86	31643e95-f4d7-4469-91d9-3f123c4686ef	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	2137b556-c457-4ab1-81b6-a925b0bdf794	2026-12-01 13:03:48.382233+00
8cae2c7b-0652-43c7-9f92-55a27bf0863b	3ab2482d-b000-4e3a-94a2-af7b324582c5	dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	52f328e4-8770-44c2-b7c7-983e1e30390d	2026-12-01 13:03:48.904035+00
a3092a18-fb86-4189-b411-c64b41f59909	7f3b48bd-df7b-461e-9bb0-85790c01009f	6be567d3-610d-4c89-a008-eda4bfa0c250	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	2be44ad0-30bc-4bc5-b670-a09f611b0064	2026-12-01 13:03:49.391789+00
7e2f3afb-a5da-499a-9e94-c9552f1081b8	2e052045-bddd-4d53-879b-28694fa7c5bb	00be3e6f-ecb8-4ae5-8600-61e42a5b15e3	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	fb2b305e-4e95-4f8f-b946-2d3f0a9501c0	2026-12-01 13:03:49.863582+00
c90b86dc-6912-4c90-914f-e701a32e622a	37f9bca5-0fe4-48f2-b261-31a747fb5aac	dc3747cd-8bc4-4dfb-bfd4-a6beabc59078	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a	2026-12-01 13:03:50.377777+00
bd5fa2f4-da4e-44c1-871f-4a036153f5f7	14ed0d8e-99b1-4240-99f0-40baab316d5f	8e3d1156-4629-42fe-bcb5-c1d10a49ed65	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	252836fe-a58d-42c8-b252-cf77f9b12b14	2026-12-01 13:03:50.842937+00
b1325590-093d-4108-8f66-97e80f5268f6	9d66cccf-4be6-4e92-80bd-814d98a2461d	adbb8e45-6318-487d-a0bb-20650251f5bc	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	fb3112ab-2956-4821-9965-51c797c565d9	2026-12-01 13:03:51.353892+00
24238e3e-0a1d-4ef3-9682-19d76e82e347	c31b0e5a-da24-4cef-8aa8-2803747b269d	1d46eb0f-7477-43c5-b209-d4a0aefff069	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	6210dd21-a06b-4a1f-a17d-7c5b97cd192b	2026-12-01 13:03:51.829935+00
4ffcf6dc-d7ef-4204-aaac-1d03052e67f6	0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	66abe0f8-28ce-40e4-be26-6057458691f8	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	58397d26-b2af-49c7-a765-8e455c2e4722	2026-12-01 13:03:52.336485+00
eb7ec958-effb-4625-99e4-6b868e299a5e	c1801c78-d611-449b-a094-eec398d2977d	20d51adf-2a21-4d58-ab8a-1873f5530242	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	834dcd16-30d1-4a0d-af5a-c68ab283b801	2026-12-01 13:03:52.839621+00
1b7e68fd-12c4-4855-a0e2-5a542f60aca7	561dd508-a7eb-40be-9aca-d6d6592745ff	ff778fb9-ba61-412c-a1d1-611c3693510e	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	e8be2975-ef72-43ff-994d-43d44306c0ad	2026-12-01 13:03:53.321319+00
b48f912f-9f56-4792-a603-c791fe280d20	fc436838-6844-4bd1-b2c8-47b8f4d8dd22	f5088d0d-4e9b-4969-815d-40022662aa3a	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	b2989191-2f1c-4bd0-96aa-a928e977da74	2026-12-01 13:03:53.835962+00
95f47eb6-dcf9-4e76-b0fd-16c112f916dd	9799ee52-2482-4e2d-9f53-ec2496162451	d38e7006-1ff1-42c8-82e0-b8cca5ca9d61	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	8efd2f9e-6f02-40d7-8439-ffcb5b356c69	2026-12-01 13:03:54.301626+00
02e52c87-1aa7-46e1-9b69-5ddab515978d	d4729810-17a1-41e6-91d8-d588c5d31724	4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	857c8b3a-077c-4133-8d26-ec927cedc3f3	2026-12-01 13:03:54.795449+00
62558e8f-a35e-42e5-98d0-b373a1d64b05	676d6193-43a5-48d8-be86-da7630d060e0	79e0c96a-ec0a-4877-bb24-17db9117edc1	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	d2999df8-2818-4854-ad7e-93d81fe64ce5	2026-12-01 13:03:55.302889+00
88cd5cd1-fb14-4317-8aa5-d30af6609699	6eab6a05-47f6-4726-9b2a-d9980314f568	4df2ac90-6f5e-46fc-8ab8-28f84b0bf409	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	d0fa741c-a677-460e-9d5e-e48b034733e1	2026-12-01 13:03:55.766292+00
a90f8f8b-b6f9-453c-a340-dab3b75d2783	d5f8d070-e763-448d-b7aa-eac04103ab6c	9ba3f716-50ea-4eaf-a5a2-859eebc9684c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	e1562c20-3331-4ead-863d-22e43d760eb1	2026-12-01 13:03:56.322636+00
65281c4f-949e-46cb-8576-77c67c35435e	f407984e-b6ea-4a51-9b79-86bcdc358609	7a9d6f88-fad0-4692-98e3-96e6900f05e6	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	836a559c-1d15-4170-b8b4-940306c1d3b5	2026-12-01 13:03:56.783141+00
50e44fc9-b18d-48a0-881b-aa9da5efbce8	28cc16e2-a8e2-433d-b5de-4306c4c30fc8	074fdcac-c95b-4fb0-b060-404fcd2e5e58	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	8ca6f0a9-8881-45ea-86d7-f28294bf9715	2026-12-01 13:03:57.271111+00
afaed468-c927-44b1-946d-87fd02cb405c	ff1a0b85-117b-48d7-b94b-ad957a6950c3	64bbc25d-09c1-4a11-ad56-bfcb8bc4516b	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	515148ca-5104-4608-ba2a-7bfc87d3b825	2026-12-01 13:03:57.781049+00
8c19ad43-b76c-4703-a4dc-e30bfb892618	c3045313-9b6d-425c-aba6-962ff528ef63	7694fb91-9729-4505-8ea0-5e86be04c155	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	b9f8acb4-35a7-4d4b-bf6c-9987f34708eb	2026-12-01 13:03:58.780699+00
6770ed42-041d-4f2a-bbab-dc50894539d1	5beab232-3078-4f9b-b341-efedca1f9ce6	aebcb4e4-1003-4abb-abbe-097490991cc8	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	dc222f4e-da04-4c00-aaa9-c6973caed211	2026-12-01 13:03:59.280792+00
34af5c4c-28c2-4a58-90bd-42306dffdff3	a496c42c-532a-47a3-aa9a-cf4ee4b73a1f	cbabc6be-df1b-42e0-a932-1d11a03ae6c0	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	9e483583-2a8c-4445-90f6-3fa4bb205ecc	2026-12-01 13:03:59.761132+00
340a7f5e-0633-4899-a163-039a55146237	648000c3-a050-4f2c-a95d-670eb0029eeb	aff98e1f-82c2-4aaa-a65f-fe4ef3a63130	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	INITIAL_COUNTER	2026-12-01	2027-05-29	1200000.00	180	VND	802670d1-bae5-42d6-8a01-364e2da693f4	2026-12-01 13:04:00.262112+00
d2a0642a-cc5d-4096-8ecd-45b7569e0024	2008c661-c027-4c75-a90c-d685aa80b719	098356a4-13f4-4256-9124-a3bf671b31bf	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	INITIAL_COUNTER	2026-12-01	2026-12-30	300000.00	30	VND	3e3244f8-35c4-4647-9237-0f0d6175eb24	2026-12-01 13:04:00.720232+00
1749bd3c-8b3c-4ce0-ab74-8305c85e0385	54b892d5-9dd9-4645-892f-ccd780005c3c	0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	39fd01c6-5deb-4703-b290-caf125ff11f1	2026-12-01 13:04:01.24859+00
6475fc81-a18e-4cc8-be3f-3dfc6eb645ff	127c899d-5a57-4db7-8581-5239a4f91e4c	997c12bb-2fdc-41fd-84bb-d60942d11e38	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	RENEWAL	2026-12-31	2027-03-30	750000.00	90	VND	5e20f11a-3991-4b3a-aab6-a209e02e1d4b	2026-12-01 13:04:13.25693+00
ad71a62c-3d34-454b-b025-679883ec4481	a10253da-0c79-44ff-a466-caf27c5b15b0	7f146716-20aa-4dd6-a8a7-afd06efeaf06	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	RENEWAL	2027-03-01	2027-08-27	1200000.00	180	VND	665c3022-840e-4c9a-8223-8dd1ad1b88ff	2026-12-01 13:04:13.437654+00
dca575a3-8a92-45ab-ae37-93ef742b872c	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	441c6611-2c98-4542-b7d3-fb6fb7b7c949	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	RENEWAL	2026-12-31	2027-03-30	750000.00	90	VND	0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	2026-12-01 13:04:13.74671+00
42b994be-d1eb-43d7-9dd1-33000780de36	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	049ef4a4-e35c-4bd1-affe-b588a46ad041	db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	RENEWAL	2027-03-01	2027-08-27	1200000.00	180	VND	6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	2026-12-01 13:04:13.893988+00
eaa68f33-6835-44a4-a8bd-9765fcbd720d	d2067d48-016f-4362-89c4-672fc4f85349	e55e85eb-a449-44c1-af24-5fbc88e34487	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	INITIAL_COUNTER	2026-12-01	2027-02-28	750000.00	90	VND	71b2f9f8-ee17-4a8b-ba8c-a7f8030de704	2026-12-01 13:03:58.263949+00
4011bc3a-709f-4fda-ba8e-265036ad3346	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	RENEWAL	2027-05-30	2027-06-28	300000.00	30	VND	05ea796e-e356-487b-b692-76dd4bd55140	2026-12-01 13:04:13.590084+00
1e8edcdc-81e3-416c-9eec-bd73949cab77	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	RENEWAL	2027-06-29	2027-09-26	750000.00	90	VND	344629d6-18b3-448c-bd8e-2816fe135d52	2026-12-01 14:16:09.853363+00
\.


--
-- Data for Name: membership_plans; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.membership_plans (id, name, description, duration_days, price, status, created_at, updated_at) FROM stdin;
2893ce23-aa14-4c2b-99b1-356764b9b2ff	Khởi động 30 ngày	\N	30	300000.00	ACTIVE	2026-12-01 13:03:26.253339+00	2026-12-01 13:03:26.253339+00
a039029b-61b9-405d-b5a6-66db5f3e5a09	Đồng hành 90 ngày	\N	90	750000.00	ACTIVE	2026-12-01 13:03:26.363355+00	2026-12-01 13:03:26.363355+00
db73393e-5657-40d3-a474-22233e4ee0fe	Bền bỉ 180 ngày	\N	180	1200000.00	ACTIVE	2026-12-01 13:03:26.402773+00	2026-12-01 13:03:26.402773+00
82500f01-572f-4bff-938e-c4b19229e1fe	Sieu Nhan	\N	30	100000.00	INACTIVE	2026-11-26 18:23:59.745225+00	2026-12-01 13:22:27.34984+00
\.


--
-- Data for Name: memberships; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.memberships (id, member_id, plan_id, start_date, expiry_date, status, created_at, updated_at) FROM stdin;
06c51614-203a-443d-a4ec-80256fc77911	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	2026-11-27	2027-02-24	ACTIVE	2026-11-27 16:21:20.539174+00	2026-11-27 22:31:48.031301+00
15e54c52-1215-4f5d-a3b7-8756d94684a9	c00b29c4-0d27-458a-87cf-69ec5e098f0c	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:39.208829+00	2026-12-01 13:03:39.208829+00
7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	ea2a75bd-a83a-4970-a44e-302a49b06f3c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:39.679291+00	2026-12-01 13:03:39.679291+00
d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	35fbb3ad-0615-4b1b-9534-ba9e36269fce	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:40.233271+00	2026-12-01 13:03:40.233271+00
559f8832-ae59-4290-9e94-212f6f46d3f8	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:40.746287+00	2026-12-01 13:03:40.746287+00
57b92f9a-6ed6-4637-a949-490006c22168	d862bd65-1397-41dd-bed9-6ad9e6394fe1	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:41.231046+00	2026-12-01 13:03:41.231046+00
d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5	4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:41.759381+00	2026-12-01 13:03:41.759381+00
bf7598b7-4248-4b01-bb15-af445cf3853b	64e142b7-7f16-482b-b419-48e36cc2966c	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:42.248127+00	2026-12-01 13:03:42.248127+00
99e1f992-8e43-4748-8df0-8c9f035f7b02	59ee8c6e-1027-4cd1-8003-f0abe61f131f	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:42.826552+00	2026-12-01 13:03:42.826552+00
37869c63-d554-49dc-8dfa-26464cb70e24	2760171d-f3f0-4615-ba40-be2b94529060	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:43.36406+00	2026-12-01 13:03:43.36406+00
a0e2a9c6-85f5-48a1-a7c9-3034398b8de8	9d292d6c-ad64-485a-ba27-d341d41f075b	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:43.88019+00	2026-12-01 13:03:43.88019+00
f80ef847-2cb4-4cff-b286-199321fcad2e	1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:44.397166+00	2026-12-01 13:03:44.397166+00
fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9	44bf9049-039f-46ed-86f1-5ef1f95d5698	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:44.902589+00	2026-12-01 13:03:44.902589+00
b1052c48-09a4-4003-a4bd-caf7276d490a	616c3412-96d3-4868-b58f-29f99b8990f5	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:45.41902+00	2026-12-01 13:03:45.41902+00
89f5e329-3e3e-460b-90c6-8495afca660d	ea186826-6288-4e26-a03c-1c1090ebe38c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:45.878091+00	2026-12-01 13:03:45.878091+00
3aecf5a0-2b94-448a-8741-f3a17f2745da	8ac4387b-97eb-40a1-8929-ba35177dae57	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:46.392579+00	2026-12-01 13:03:46.392579+00
28020665-bd1b-40a2-9c9a-1d3f6b54e4a3	34996f1e-09d6-4846-b8d9-0bf73e1b1396	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:46.868049+00	2026-12-01 13:03:46.868049+00
533f7b90-2d7b-41f7-8e7d-c554c44adc26	eb0fc457-2f80-44a4-9003-4c57a970cd7b	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:47.342581+00	2026-12-01 13:03:47.342581+00
3de3d716-5a36-47ad-ba67-3ea341392c2c	425e2b6f-e0a6-41f9-978a-b4c4253e9045	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:47.867944+00	2026-12-01 13:03:47.867944+00
31643e95-f4d7-4469-91d9-3f123c4686ef	a34f8912-6c23-4be3-a3ea-08f05a9e0a86	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:48.382233+00	2026-12-01 13:03:48.382233+00
dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8	3ab2482d-b000-4e3a-94a2-af7b324582c5	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:48.904035+00	2026-12-01 13:03:48.904035+00
6be567d3-610d-4c89-a008-eda4bfa0c250	7f3b48bd-df7b-461e-9bb0-85790c01009f	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:49.391789+00	2026-12-01 13:03:49.391789+00
00be3e6f-ecb8-4ae5-8600-61e42a5b15e3	2e052045-bddd-4d53-879b-28694fa7c5bb	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:49.863582+00	2026-12-01 13:03:49.863582+00
dc3747cd-8bc4-4dfb-bfd4-a6beabc59078	37f9bca5-0fe4-48f2-b261-31a747fb5aac	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:50.377777+00	2026-12-01 13:03:50.377777+00
8e3d1156-4629-42fe-bcb5-c1d10a49ed65	14ed0d8e-99b1-4240-99f0-40baab316d5f	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:50.842937+00	2026-12-01 13:03:50.842937+00
adbb8e45-6318-487d-a0bb-20650251f5bc	9d66cccf-4be6-4e92-80bd-814d98a2461d	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:51.353892+00	2026-12-01 13:03:51.353892+00
1d46eb0f-7477-43c5-b209-d4a0aefff069	c31b0e5a-da24-4cef-8aa8-2803747b269d	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:51.829935+00	2026-12-01 13:03:51.829935+00
66abe0f8-28ce-40e4-be26-6057458691f8	0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:52.336485+00	2026-12-01 13:03:52.336485+00
20d51adf-2a21-4d58-ab8a-1873f5530242	c1801c78-d611-449b-a094-eec398d2977d	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:52.839621+00	2026-12-01 13:03:52.839621+00
ff778fb9-ba61-412c-a1d1-611c3693510e	561dd508-a7eb-40be-9aca-d6d6592745ff	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:53.321319+00	2026-12-01 13:03:53.321319+00
f5088d0d-4e9b-4969-815d-40022662aa3a	fc436838-6844-4bd1-b2c8-47b8f4d8dd22	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:53.835962+00	2026-12-01 13:03:53.835962+00
d38e7006-1ff1-42c8-82e0-b8cca5ca9d61	9799ee52-2482-4e2d-9f53-ec2496162451	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:54.301626+00	2026-12-01 13:03:54.301626+00
4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e	d4729810-17a1-41e6-91d8-d588c5d31724	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:54.795449+00	2026-12-01 13:03:54.795449+00
79e0c96a-ec0a-4877-bb24-17db9117edc1	676d6193-43a5-48d8-be86-da7630d060e0	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:55.302889+00	2026-12-01 13:03:55.302889+00
4df2ac90-6f5e-46fc-8ab8-28f84b0bf409	6eab6a05-47f6-4726-9b2a-d9980314f568	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:55.766292+00	2026-12-01 13:03:55.766292+00
9ba3f716-50ea-4eaf-a5a2-859eebc9684c	d5f8d070-e763-448d-b7aa-eac04103ab6c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:56.322636+00	2026-12-01 13:03:56.322636+00
7a9d6f88-fad0-4692-98e3-96e6900f05e6	f407984e-b6ea-4a51-9b79-86bcdc358609	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:56.783141+00	2026-12-01 13:03:56.783141+00
074fdcac-c95b-4fb0-b060-404fcd2e5e58	28cc16e2-a8e2-433d-b5de-4306c4c30fc8	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:57.271111+00	2026-12-01 13:03:57.271111+00
64bbc25d-09c1-4a11-ad56-bfcb8bc4516b	ff1a0b85-117b-48d7-b94b-ad957a6950c3	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:57.781049+00	2026-12-01 13:03:57.781049+00
e55e85eb-a449-44c1-af24-5fbc88e34487	d2067d48-016f-4362-89c4-672fc4f85349	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:58.263949+00	2026-12-01 13:03:58.263949+00
7694fb91-9729-4505-8ea0-5e86be04c155	c3045313-9b6d-425c-aba6-962ff528ef63	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:03:58.780699+00	2026-12-01 13:03:58.780699+00
aebcb4e4-1003-4abb-abbe-097490991cc8	5beab232-3078-4f9b-b341-efedca1f9ce6	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:03:59.280792+00	2026-12-01 13:03:59.280792+00
cbabc6be-df1b-42e0-a932-1d11a03ae6c0	a496c42c-532a-47a3-aa9a-cf4ee4b73a1f	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:03:59.761132+00	2026-12-01 13:03:59.761132+00
aff98e1f-82c2-4aaa-a65f-fe4ef3a63130	648000c3-a050-4f2c-a95d-670eb0029eeb	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-05-29	ACTIVE	2026-12-01 13:04:00.262112+00	2026-12-01 13:04:00.262112+00
098356a4-13f4-4256-9124-a3bf671b31bf	2008c661-c027-4c75-a90c-d685aa80b719	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2026-12-30	ACTIVE	2026-12-01 13:04:00.720232+00	2026-12-01 13:04:00.720232+00
0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16	54b892d5-9dd9-4645-892f-ccd780005c3c	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-02-28	ACTIVE	2026-12-01 13:04:01.24859+00	2026-12-01 13:04:01.24859+00
997c12bb-2fdc-41fd-84bb-d60942d11e38	127c899d-5a57-4db7-8581-5239a4f91e4c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2027-03-30	ACTIVE	2026-12-01 13:03:36.698372+00	2026-12-01 13:04:13.25693+00
7f146716-20aa-4dd6-a8a7-afd06efeaf06	a10253da-0c79-44ff-a466-caf27c5b15b0	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-08-27	ACTIVE	2026-12-01 13:03:37.184368+00	2026-12-01 13:04:13.437654+00
441c6611-2c98-4542-b7d3-fb6fb7b7c949	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	2893ce23-aa14-4c2b-99b1-356764b9b2ff	2026-12-01	2027-03-30	ACTIVE	2026-12-01 13:03:38.205117+00	2026-12-01 13:04:13.74671+00
049ef4a4-e35c-4bd1-affe-b588a46ad041	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	a039029b-61b9-405d-b5a6-66db5f3e5a09	2026-12-01	2027-08-27	ACTIVE	2026-12-01 13:03:38.673873+00	2026-12-01 13:04:13.893988+00
3af87dd2-a19d-445a-a168-5bcd4d256779	eeaa5eef-e271-4ad2-b567-b4adca458ef8	db73393e-5657-40d3-a474-22233e4ee0fe	2026-12-01	2027-09-26	ACTIVE	2026-12-01 13:03:37.703443+00	2026-12-01 14:16:09.853363+00
\.


--
-- Data for Name: notifications; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.notifications (id, user_id, type, title, body, read_at, created_at) FROM stdin;
\.


--
-- Data for Name: payment_transactions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.payment_transactions (id, member_id, plan_id, membership_id, provider, provider_ref, amount, status, processed_at, period_start, period_end, created_at, updated_at) FROM stdin;
71a5b5e5-987f-4c92-a596-61f9c904abba	8ac4387b-97eb-40a1-8929-ba35177dae57	a039029b-61b9-405d-b5a6-66db5f3e5a09	3aecf5a0-2b94-448a-8741-f3a17f2745da	COUNTER	counter:71a5b5e5-987f-4c92-a596-61f9c904abba	750000.00	SUCCESS	2026-12-01 13:03:46.399333+00	2026-12-01	2027-02-28	2026-12-01 13:03:46.392579+00	2026-12-01 13:03:46.392579+00
574880a8-fecc-4643-a2d9-7577673181eb	34996f1e-09d6-4846-b8d9-0bf73e1b1396	db73393e-5657-40d3-a474-22233e4ee0fe	28020665-bd1b-40a2-9c9a-1d3f6b54e4a3	COUNTER	counter:574880a8-fecc-4643-a2d9-7577673181eb	1200000.00	SUCCESS	2026-12-01 13:03:46.874948+00	2026-12-01	2027-05-29	2026-12-01 13:03:46.868049+00	2026-12-01 13:03:46.868049+00
7b7f7e10-1aa6-4a08-805b-57b33a80dc59	eb0fc457-2f80-44a4-9003-4c57a970cd7b	2893ce23-aa14-4c2b-99b1-356764b9b2ff	533f7b90-2d7b-41f7-8e7d-c554c44adc26	COUNTER	counter:7b7f7e10-1aa6-4a08-805b-57b33a80dc59	300000.00	SUCCESS	2026-12-01 13:03:47.351571+00	2026-12-01	2026-12-30	2026-12-01 13:03:47.342581+00	2026-12-01 13:03:47.342581+00
955dd778-a05c-40d0-98f0-104954938e2f	425e2b6f-e0a6-41f9-978a-b4c4253e9045	a039029b-61b9-405d-b5a6-66db5f3e5a09	3de3d716-5a36-47ad-ba67-3ea341392c2c	COUNTER	counter:955dd778-a05c-40d0-98f0-104954938e2f	750000.00	SUCCESS	2026-12-01 13:03:47.877358+00	2026-12-01	2027-02-28	2026-12-01 13:03:47.867944+00	2026-12-01 13:03:47.867944+00
2137b556-c457-4ab1-81b6-a925b0bdf794	a34f8912-6c23-4be3-a3ea-08f05a9e0a86	db73393e-5657-40d3-a474-22233e4ee0fe	31643e95-f4d7-4469-91d9-3f123c4686ef	COUNTER	counter:2137b556-c457-4ab1-81b6-a925b0bdf794	1200000.00	SUCCESS	2026-12-01 13:03:48.389644+00	2026-12-01	2027-05-29	2026-12-01 13:03:48.382233+00	2026-12-01 13:03:48.382233+00
5a992f46-432f-497c-9cb4-74b4a42073ea	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	06c51614-203a-443d-a4ec-80256fc77911	COUNTER	counter:5a992f46-432f-497c-9cb4-74b4a42073ea	100000.00	SUCCESS	2026-11-27 16:21:20.55421+00	2026-11-27	2026-12-26	2026-11-27 16:21:20.539174+00	2026-11-27 16:21:20.539174+00
52f328e4-8770-44c2-b7c7-983e1e30390d	3ab2482d-b000-4e3a-94a2-af7b324582c5	2893ce23-aa14-4c2b-99b1-356764b9b2ff	dd5d11ca-f2e7-4d73-8ecb-83f357b4ebb8	COUNTER	counter:52f328e4-8770-44c2-b7c7-983e1e30390d	300000.00	SUCCESS	2026-12-01 13:03:48.909277+00	2026-12-01	2026-12-30	2026-12-01 13:03:48.904035+00	2026-12-01 13:03:48.904035+00
c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	06c51614-203a-443d-a4ec-80256fc77911	SIMULATOR	sim:c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	100000.00	SUCCESS	2026-11-27 22:31:45.435919+00	2026-12-27	2027-01-25	2026-11-27 21:15:31.550837+00	2026-11-27 22:31:45.379133+00
2be44ad0-30bc-4bc5-b670-a09f611b0064	7f3b48bd-df7b-461e-9bb0-85790c01009f	a039029b-61b9-405d-b5a6-66db5f3e5a09	6be567d3-610d-4c89-a008-eda4bfa0c250	COUNTER	counter:2be44ad0-30bc-4bc5-b670-a09f611b0064	750000.00	SUCCESS	2026-12-01 13:03:49.397632+00	2026-12-01	2027-02-28	2026-12-01 13:03:49.391789+00	2026-12-01 13:03:49.391789+00
9d7b3efb-92c3-4146-b66d-9e5be3daef52	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	06c51614-203a-443d-a4ec-80256fc77911	SIMULATOR	sim:9d7b3efb-92c3-4146-b66d-9e5be3daef52	100000.00	SUCCESS	2026-11-27 22:31:48.08372+00	2027-01-26	2027-02-24	2026-11-27 21:09:46.86633+00	2026-11-27 22:31:48.031301+00
c66e8696-77c5-474b-9af8-a975e50c300d	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	06c51614-203a-443d-a4ec-80256fc77911	SIMULATOR	sim:c66e8696-77c5-474b-9af8-a975e50c300d	100000.00	CANCELLED	2026-11-30 11:32:33.057769+00	\N	\N	2026-11-27 23:21:13.495601+00	2026-11-30 11:32:33.029147+00
7206a9ab-1d4d-4e55-b935-4afa9bbc84ac	127c899d-5a57-4db7-8581-5239a4f91e4c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	997c12bb-2fdc-41fd-84bb-d60942d11e38	COUNTER	counter:7206a9ab-1d4d-4e55-b935-4afa9bbc84ac	300000.00	SUCCESS	2026-12-01 13:03:36.709575+00	2026-12-01	2026-12-30	2026-12-01 13:03:36.698372+00	2026-12-01 13:03:36.698372+00
cfc088ca-27be-41c8-b0cd-fb3609cbee6b	a10253da-0c79-44ff-a466-caf27c5b15b0	a039029b-61b9-405d-b5a6-66db5f3e5a09	7f146716-20aa-4dd6-a8a7-afd06efeaf06	COUNTER	counter:cfc088ca-27be-41c8-b0cd-fb3609cbee6b	750000.00	SUCCESS	2026-12-01 13:03:37.195478+00	2026-12-01	2027-02-28	2026-12-01 13:03:37.184368+00	2026-12-01 13:03:37.184368+00
c5ffac73-c23c-4a8c-a105-ed68f12240fa	eeaa5eef-e271-4ad2-b567-b4adca458ef8	db73393e-5657-40d3-a474-22233e4ee0fe	3af87dd2-a19d-445a-a168-5bcd4d256779	COUNTER	counter:c5ffac73-c23c-4a8c-a105-ed68f12240fa	1200000.00	SUCCESS	2026-12-01 13:03:37.710404+00	2026-12-01	2027-05-29	2026-12-01 13:03:37.703443+00	2026-12-01 13:03:37.703443+00
391210eb-a4d8-4abc-ad94-d4b2033bb7ac	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	2893ce23-aa14-4c2b-99b1-356764b9b2ff	441c6611-2c98-4542-b7d3-fb6fb7b7c949	COUNTER	counter:391210eb-a4d8-4abc-ad94-d4b2033bb7ac	300000.00	SUCCESS	2026-12-01 13:03:38.213008+00	2026-12-01	2026-12-30	2026-12-01 13:03:38.205117+00	2026-12-01 13:03:38.205117+00
644ed06d-7ae3-4562-a355-4588d832eb8e	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	a039029b-61b9-405d-b5a6-66db5f3e5a09	049ef4a4-e35c-4bd1-affe-b588a46ad041	COUNTER	counter:644ed06d-7ae3-4562-a355-4588d832eb8e	750000.00	SUCCESS	2026-12-01 13:03:38.682846+00	2026-12-01	2027-02-28	2026-12-01 13:03:38.673873+00	2026-12-01 13:03:38.673873+00
2240c978-70c2-49f5-8b2e-51eca84a546a	c00b29c4-0d27-458a-87cf-69ec5e098f0c	db73393e-5657-40d3-a474-22233e4ee0fe	15e54c52-1215-4f5d-a3b7-8756d94684a9	COUNTER	counter:2240c978-70c2-49f5-8b2e-51eca84a546a	1200000.00	SUCCESS	2026-12-01 13:03:39.214125+00	2026-12-01	2027-05-29	2026-12-01 13:03:39.208829+00	2026-12-01 13:03:39.208829+00
526d0e85-040a-4929-91ee-12c95c6a5f50	ea2a75bd-a83a-4970-a44e-302a49b06f3c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	COUNTER	counter:526d0e85-040a-4929-91ee-12c95c6a5f50	300000.00	SUCCESS	2026-12-01 13:03:39.686371+00	2026-12-01	2026-12-30	2026-12-01 13:03:39.679291+00	2026-12-01 13:03:39.679291+00
ba7ea4e2-2508-4dde-a404-395a2b3255cb	35fbb3ad-0615-4b1b-9534-ba9e36269fce	a039029b-61b9-405d-b5a6-66db5f3e5a09	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	COUNTER	counter:ba7ea4e2-2508-4dde-a404-395a2b3255cb	750000.00	SUCCESS	2026-12-01 13:03:40.243246+00	2026-12-01	2027-02-28	2026-12-01 13:03:40.233271+00	2026-12-01 13:03:40.233271+00
0d5378ab-009c-4b30-b871-12da6fb1c6e5	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	db73393e-5657-40d3-a474-22233e4ee0fe	559f8832-ae59-4290-9e94-212f6f46d3f8	COUNTER	counter:0d5378ab-009c-4b30-b871-12da6fb1c6e5	1200000.00	SUCCESS	2026-12-01 13:03:40.752594+00	2026-12-01	2027-05-29	2026-12-01 13:03:40.746287+00	2026-12-01 13:03:40.746287+00
4405d397-1716-425e-88d6-24538e10a1d5	d862bd65-1397-41dd-bed9-6ad9e6394fe1	2893ce23-aa14-4c2b-99b1-356764b9b2ff	57b92f9a-6ed6-4637-a949-490006c22168	COUNTER	counter:4405d397-1716-425e-88d6-24538e10a1d5	300000.00	SUCCESS	2026-12-01 13:03:41.239309+00	2026-12-01	2026-12-30	2026-12-01 13:03:41.231046+00	2026-12-01 13:03:41.231046+00
2f3194dc-a045-4cad-a9c6-dc86cd031ca2	4a9acfb4-b89b-42a5-b7ad-cef01f1d3e12	a039029b-61b9-405d-b5a6-66db5f3e5a09	d06e51b3-ca4c-45cc-b6c0-6c4963fd36a5	COUNTER	counter:2f3194dc-a045-4cad-a9c6-dc86cd031ca2	750000.00	SUCCESS	2026-12-01 13:03:41.765091+00	2026-12-01	2027-02-28	2026-12-01 13:03:41.759381+00	2026-12-01 13:03:41.759381+00
954afe2a-4448-4c3c-9351-c4f1fe5124b0	64e142b7-7f16-482b-b419-48e36cc2966c	db73393e-5657-40d3-a474-22233e4ee0fe	bf7598b7-4248-4b01-bb15-af445cf3853b	COUNTER	counter:954afe2a-4448-4c3c-9351-c4f1fe5124b0	1200000.00	SUCCESS	2026-12-01 13:03:42.253872+00	2026-12-01	2027-05-29	2026-12-01 13:03:42.248127+00	2026-12-01 13:03:42.248127+00
2bd73277-9407-4020-ab0f-a035e31ed187	59ee8c6e-1027-4cd1-8003-f0abe61f131f	2893ce23-aa14-4c2b-99b1-356764b9b2ff	99e1f992-8e43-4748-8df0-8c9f035f7b02	COUNTER	counter:2bd73277-9407-4020-ab0f-a035e31ed187	300000.00	SUCCESS	2026-12-01 13:03:42.83324+00	2026-12-01	2026-12-30	2026-12-01 13:03:42.826552+00	2026-12-01 13:03:42.826552+00
9586b93a-feb9-4c85-b03f-fa71da379ffe	2760171d-f3f0-4615-ba40-be2b94529060	a039029b-61b9-405d-b5a6-66db5f3e5a09	37869c63-d554-49dc-8dfa-26464cb70e24	COUNTER	counter:9586b93a-feb9-4c85-b03f-fa71da379ffe	750000.00	SUCCESS	2026-12-01 13:03:43.370426+00	2026-12-01	2027-02-28	2026-12-01 13:03:43.36406+00	2026-12-01 13:03:43.36406+00
8ed982d3-eb3b-41f7-9c92-665803606e67	9d292d6c-ad64-485a-ba27-d341d41f075b	db73393e-5657-40d3-a474-22233e4ee0fe	a0e2a9c6-85f5-48a1-a7c9-3034398b8de8	COUNTER	counter:8ed982d3-eb3b-41f7-9c92-665803606e67	1200000.00	SUCCESS	2026-12-01 13:03:43.886391+00	2026-12-01	2027-05-29	2026-12-01 13:03:43.88019+00	2026-12-01 13:03:43.88019+00
2eb03589-e823-4c54-9fc8-42c8515ff237	1994cbb5-3e8a-4a3e-b4ab-1d0fe6938da3	2893ce23-aa14-4c2b-99b1-356764b9b2ff	f80ef847-2cb4-4cff-b286-199321fcad2e	COUNTER	counter:2eb03589-e823-4c54-9fc8-42c8515ff237	300000.00	SUCCESS	2026-12-01 13:03:44.407573+00	2026-12-01	2026-12-30	2026-12-01 13:03:44.397166+00	2026-12-01 13:03:44.397166+00
a72deac8-0255-4076-b8a2-a423e7db322c	44bf9049-039f-46ed-86f1-5ef1f95d5698	a039029b-61b9-405d-b5a6-66db5f3e5a09	fd9ee17e-a2ad-4fe3-b2ab-b498506b22f9	COUNTER	counter:a72deac8-0255-4076-b8a2-a423e7db322c	750000.00	SUCCESS	2026-12-01 13:03:44.909706+00	2026-12-01	2027-02-28	2026-12-01 13:03:44.902589+00	2026-12-01 13:03:44.902589+00
e7f4e8af-1e04-4897-999c-9b3f65d70912	616c3412-96d3-4868-b58f-29f99b8990f5	db73393e-5657-40d3-a474-22233e4ee0fe	b1052c48-09a4-4003-a4bd-caf7276d490a	COUNTER	counter:e7f4e8af-1e04-4897-999c-9b3f65d70912	1200000.00	SUCCESS	2026-12-01 13:03:45.424762+00	2026-12-01	2027-05-29	2026-12-01 13:03:45.41902+00	2026-12-01 13:03:45.41902+00
c626cebf-f1b2-46e8-a4ae-0655953a677d	ea186826-6288-4e26-a03c-1c1090ebe38c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	89f5e329-3e3e-460b-90c6-8495afca660d	COUNTER	counter:c626cebf-f1b2-46e8-a4ae-0655953a677d	300000.00	SUCCESS	2026-12-01 13:03:45.884942+00	2026-12-01	2026-12-30	2026-12-01 13:03:45.878091+00	2026-12-01 13:03:45.878091+00
fb2b305e-4e95-4f8f-b946-2d3f0a9501c0	2e052045-bddd-4d53-879b-28694fa7c5bb	db73393e-5657-40d3-a474-22233e4ee0fe	00be3e6f-ecb8-4ae5-8600-61e42a5b15e3	COUNTER	counter:fb2b305e-4e95-4f8f-b946-2d3f0a9501c0	1200000.00	SUCCESS	2026-12-01 13:03:49.871417+00	2026-12-01	2027-05-29	2026-12-01 13:03:49.863582+00	2026-12-01 13:03:49.863582+00
9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a	37f9bca5-0fe4-48f2-b261-31a747fb5aac	2893ce23-aa14-4c2b-99b1-356764b9b2ff	dc3747cd-8bc4-4dfb-bfd4-a6beabc59078	COUNTER	counter:9fa4effa-5b7f-4b2d-bc59-5f2a603c6b0a	300000.00	SUCCESS	2026-12-01 13:03:50.383149+00	2026-12-01	2026-12-30	2026-12-01 13:03:50.377777+00	2026-12-01 13:03:50.377777+00
252836fe-a58d-42c8-b252-cf77f9b12b14	14ed0d8e-99b1-4240-99f0-40baab316d5f	a039029b-61b9-405d-b5a6-66db5f3e5a09	8e3d1156-4629-42fe-bcb5-c1d10a49ed65	COUNTER	counter:252836fe-a58d-42c8-b252-cf77f9b12b14	750000.00	SUCCESS	2026-12-01 13:03:50.848263+00	2026-12-01	2027-02-28	2026-12-01 13:03:50.842937+00	2026-12-01 13:03:50.842937+00
fb3112ab-2956-4821-9965-51c797c565d9	9d66cccf-4be6-4e92-80bd-814d98a2461d	db73393e-5657-40d3-a474-22233e4ee0fe	adbb8e45-6318-487d-a0bb-20650251f5bc	COUNTER	counter:fb3112ab-2956-4821-9965-51c797c565d9	1200000.00	SUCCESS	2026-12-01 13:03:51.361015+00	2026-12-01	2027-05-29	2026-12-01 13:03:51.353892+00	2026-12-01 13:03:51.353892+00
6210dd21-a06b-4a1f-a17d-7c5b97cd192b	c31b0e5a-da24-4cef-8aa8-2803747b269d	2893ce23-aa14-4c2b-99b1-356764b9b2ff	1d46eb0f-7477-43c5-b209-d4a0aefff069	COUNTER	counter:6210dd21-a06b-4a1f-a17d-7c5b97cd192b	300000.00	SUCCESS	2026-12-01 13:03:51.836741+00	2026-12-01	2026-12-30	2026-12-01 13:03:51.829935+00	2026-12-01 13:03:51.829935+00
58397d26-b2af-49c7-a765-8e455c2e4722	0bd5ce3e-faf9-4719-b9ed-905f3a5f5506	a039029b-61b9-405d-b5a6-66db5f3e5a09	66abe0f8-28ce-40e4-be26-6057458691f8	COUNTER	counter:58397d26-b2af-49c7-a765-8e455c2e4722	750000.00	SUCCESS	2026-12-01 13:03:52.342104+00	2026-12-01	2027-02-28	2026-12-01 13:03:52.336485+00	2026-12-01 13:03:52.336485+00
834dcd16-30d1-4a0d-af5a-c68ab283b801	c1801c78-d611-449b-a094-eec398d2977d	db73393e-5657-40d3-a474-22233e4ee0fe	20d51adf-2a21-4d58-ab8a-1873f5530242	COUNTER	counter:834dcd16-30d1-4a0d-af5a-c68ab283b801	1200000.00	SUCCESS	2026-12-01 13:03:52.845716+00	2026-12-01	2027-05-29	2026-12-01 13:03:52.839621+00	2026-12-01 13:03:52.839621+00
e8be2975-ef72-43ff-994d-43d44306c0ad	561dd508-a7eb-40be-9aca-d6d6592745ff	2893ce23-aa14-4c2b-99b1-356764b9b2ff	ff778fb9-ba61-412c-a1d1-611c3693510e	COUNTER	counter:e8be2975-ef72-43ff-994d-43d44306c0ad	300000.00	SUCCESS	2026-12-01 13:03:53.326233+00	2026-12-01	2026-12-30	2026-12-01 13:03:53.321319+00	2026-12-01 13:03:53.321319+00
b2989191-2f1c-4bd0-96aa-a928e977da74	fc436838-6844-4bd1-b2c8-47b8f4d8dd22	a039029b-61b9-405d-b5a6-66db5f3e5a09	f5088d0d-4e9b-4969-815d-40022662aa3a	COUNTER	counter:b2989191-2f1c-4bd0-96aa-a928e977da74	750000.00	SUCCESS	2026-12-01 13:03:53.841845+00	2026-12-01	2027-02-28	2026-12-01 13:03:53.835962+00	2026-12-01 13:03:53.835962+00
8efd2f9e-6f02-40d7-8439-ffcb5b356c69	9799ee52-2482-4e2d-9f53-ec2496162451	db73393e-5657-40d3-a474-22233e4ee0fe	d38e7006-1ff1-42c8-82e0-b8cca5ca9d61	COUNTER	counter:8efd2f9e-6f02-40d7-8439-ffcb5b356c69	1200000.00	SUCCESS	2026-12-01 13:03:54.307443+00	2026-12-01	2027-05-29	2026-12-01 13:03:54.301626+00	2026-12-01 13:03:54.301626+00
857c8b3a-077c-4133-8d26-ec927cedc3f3	d4729810-17a1-41e6-91d8-d588c5d31724	2893ce23-aa14-4c2b-99b1-356764b9b2ff	4fcf6d77-e0c7-44fc-86c1-c6b84ce0ca9e	COUNTER	counter:857c8b3a-077c-4133-8d26-ec927cedc3f3	300000.00	SUCCESS	2026-12-01 13:03:54.800573+00	2026-12-01	2026-12-30	2026-12-01 13:03:54.795449+00	2026-12-01 13:03:54.795449+00
d0fa741c-a677-460e-9d5e-e48b034733e1	6eab6a05-47f6-4726-9b2a-d9980314f568	db73393e-5657-40d3-a474-22233e4ee0fe	4df2ac90-6f5e-46fc-8ab8-28f84b0bf409	COUNTER	counter:d0fa741c-a677-460e-9d5e-e48b034733e1	1200000.00	SUCCESS	2026-12-01 13:03:55.772529+00	2026-12-01	2027-05-29	2026-12-01 13:03:55.766292+00	2026-12-01 13:03:55.766292+00
e1562c20-3331-4ead-863d-22e43d760eb1	d5f8d070-e763-448d-b7aa-eac04103ab6c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	9ba3f716-50ea-4eaf-a5a2-859eebc9684c	COUNTER	counter:e1562c20-3331-4ead-863d-22e43d760eb1	300000.00	SUCCESS	2026-12-01 13:03:56.327865+00	2026-12-01	2026-12-30	2026-12-01 13:03:56.322636+00	2026-12-01 13:03:56.322636+00
8ca6f0a9-8881-45ea-86d7-f28294bf9715	28cc16e2-a8e2-433d-b5de-4306c4c30fc8	db73393e-5657-40d3-a474-22233e4ee0fe	074fdcac-c95b-4fb0-b060-404fcd2e5e58	COUNTER	counter:8ca6f0a9-8881-45ea-86d7-f28294bf9715	1200000.00	SUCCESS	2026-12-01 13:03:57.275999+00	2026-12-01	2027-05-29	2026-12-01 13:03:57.271111+00	2026-12-01 13:03:57.271111+00
515148ca-5104-4608-ba2a-7bfc87d3b825	ff1a0b85-117b-48d7-b94b-ad957a6950c3	2893ce23-aa14-4c2b-99b1-356764b9b2ff	64bbc25d-09c1-4a11-ad56-bfcb8bc4516b	COUNTER	counter:515148ca-5104-4608-ba2a-7bfc87d3b825	300000.00	SUCCESS	2026-12-01 13:03:57.786084+00	2026-12-01	2026-12-30	2026-12-01 13:03:57.781049+00	2026-12-01 13:03:57.781049+00
b9f8acb4-35a7-4d4b-bf6c-9987f34708eb	c3045313-9b6d-425c-aba6-962ff528ef63	db73393e-5657-40d3-a474-22233e4ee0fe	7694fb91-9729-4505-8ea0-5e86be04c155	COUNTER	counter:b9f8acb4-35a7-4d4b-bf6c-9987f34708eb	1200000.00	SUCCESS	2026-12-01 13:03:58.785846+00	2026-12-01	2027-05-29	2026-12-01 13:03:58.780699+00	2026-12-01 13:03:58.780699+00
dc222f4e-da04-4c00-aaa9-c6973caed211	5beab232-3078-4f9b-b341-efedca1f9ce6	2893ce23-aa14-4c2b-99b1-356764b9b2ff	aebcb4e4-1003-4abb-abbe-097490991cc8	COUNTER	counter:dc222f4e-da04-4c00-aaa9-c6973caed211	300000.00	SUCCESS	2026-12-01 13:03:59.286767+00	2026-12-01	2026-12-30	2026-12-01 13:03:59.280792+00	2026-12-01 13:03:59.280792+00
9e483583-2a8c-4445-90f6-3fa4bb205ecc	a496c42c-532a-47a3-aa9a-cf4ee4b73a1f	a039029b-61b9-405d-b5a6-66db5f3e5a09	cbabc6be-df1b-42e0-a932-1d11a03ae6c0	COUNTER	counter:9e483583-2a8c-4445-90f6-3fa4bb205ecc	750000.00	SUCCESS	2026-12-01 13:03:59.767251+00	2026-12-01	2027-02-28	2026-12-01 13:03:59.761132+00	2026-12-01 13:03:59.761132+00
802670d1-bae5-42d6-8a01-364e2da693f4	648000c3-a050-4f2c-a95d-670eb0029eeb	db73393e-5657-40d3-a474-22233e4ee0fe	aff98e1f-82c2-4aaa-a65f-fe4ef3a63130	COUNTER	counter:802670d1-bae5-42d6-8a01-364e2da693f4	1200000.00	SUCCESS	2026-12-01 13:04:00.267539+00	2026-12-01	2027-05-29	2026-12-01 13:04:00.262112+00	2026-12-01 13:04:00.262112+00
3e3244f8-35c4-4647-9237-0f0d6175eb24	2008c661-c027-4c75-a90c-d685aa80b719	2893ce23-aa14-4c2b-99b1-356764b9b2ff	098356a4-13f4-4256-9124-a3bf671b31bf	COUNTER	counter:3e3244f8-35c4-4647-9237-0f0d6175eb24	300000.00	SUCCESS	2026-12-01 13:04:00.72466+00	2026-12-01	2026-12-30	2026-12-01 13:04:00.720232+00	2026-12-01 13:04:00.720232+00
39fd01c6-5deb-4703-b290-caf125ff11f1	54b892d5-9dd9-4645-892f-ccd780005c3c	a039029b-61b9-405d-b5a6-66db5f3e5a09	0d3a4027-40da-4bc1-b3d0-1c58fa0e4f16	COUNTER	counter:39fd01c6-5deb-4703-b290-caf125ff11f1	750000.00	SUCCESS	2026-12-01 13:04:01.253654+00	2026-12-01	2027-02-28	2026-12-01 13:04:01.24859+00	2026-12-01 13:04:01.24859+00
5e20f11a-3991-4b3a-aab6-a209e02e1d4b	127c899d-5a57-4db7-8581-5239a4f91e4c	a039029b-61b9-405d-b5a6-66db5f3e5a09	997c12bb-2fdc-41fd-84bb-d60942d11e38	SIMULATOR	sim:5e20f11a-3991-4b3a-aab6-a209e02e1d4b	750000.00	SUCCESS	2026-12-01 13:04:13.27025+00	2026-12-31	2027-03-30	2026-12-01 13:04:13.207025+00	2026-12-01 13:04:13.25693+00
665c3022-840e-4c9a-8223-8dd1ad1b88ff	a10253da-0c79-44ff-a466-caf27c5b15b0	db73393e-5657-40d3-a474-22233e4ee0fe	7f146716-20aa-4dd6-a8a7-afd06efeaf06	SIMULATOR	sim:665c3022-840e-4c9a-8223-8dd1ad1b88ff	1200000.00	SUCCESS	2026-12-01 13:04:13.447766+00	2027-03-01	2027-08-27	2026-12-01 13:04:13.398876+00	2026-12-01 13:04:13.437654+00
05ea796e-e356-487b-b692-76dd4bd55140	eeaa5eef-e271-4ad2-b567-b4adca458ef8	2893ce23-aa14-4c2b-99b1-356764b9b2ff	3af87dd2-a19d-445a-a168-5bcd4d256779	SIMULATOR	sim:05ea796e-e356-487b-b692-76dd4bd55140	300000.00	SUCCESS	2026-12-01 13:04:13.599852+00	2027-05-30	2027-06-28	2026-12-01 13:04:13.554165+00	2026-12-01 13:04:13.590084+00
0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	a039029b-61b9-405d-b5a6-66db5f3e5a09	441c6611-2c98-4542-b7d3-fb6fb7b7c949	SIMULATOR	sim:0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	750000.00	SUCCESS	2026-12-01 13:04:13.757703+00	2026-12-31	2027-03-30	2026-12-01 13:04:13.707871+00	2026-12-01 13:04:13.74671+00
6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	db73393e-5657-40d3-a474-22233e4ee0fe	049ef4a4-e35c-4bd1-affe-b588a46ad041	SIMULATOR	sim:6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	1200000.00	SUCCESS	2026-12-01 13:04:13.90471+00	2027-03-01	2027-08-27	2026-12-01 13:04:13.864557+00	2026-12-01 13:04:13.893988+00
b2d71def-3e56-469a-b73c-be18ba485da8	c00b29c4-0d27-458a-87cf-69ec5e098f0c	2893ce23-aa14-4c2b-99b1-356764b9b2ff	15e54c52-1215-4f5d-a3b7-8756d94684a9	SIMULATOR	sim:b2d71def-3e56-469a-b73c-be18ba485da8	300000.00	PENDING	\N	\N	\N	2026-12-01 13:04:14.009075+00	2026-12-01 13:04:14.009075+00
bfd67acd-93e9-40af-9a53-5ef0f88579ac	35fbb3ad-0615-4b1b-9534-ba9e36269fce	db73393e-5657-40d3-a474-22233e4ee0fe	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	SIMULATOR	sim:bfd67acd-93e9-40af-9a53-5ef0f88579ac	1200000.00	FAILED	2026-12-01 13:04:14.293064+00	\N	\N	2026-12-01 13:04:14.248827+00	2026-12-01 13:04:14.284108+00
c518f1b3-8a05-4bb5-8077-8fa226738bb4	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	2893ce23-aa14-4c2b-99b1-356764b9b2ff	559f8832-ae59-4290-9e94-212f6f46d3f8	SIMULATOR	sim:c518f1b3-8a05-4bb5-8077-8fa226738bb4	300000.00	CANCELLED	2026-12-01 13:04:14.458515+00	\N	\N	2026-12-01 13:04:14.4118+00	2026-12-01 13:04:14.448496+00
d2999df8-2818-4854-ad7e-93d81fe64ce5	676d6193-43a5-48d8-be86-da7630d060e0	a039029b-61b9-405d-b5a6-66db5f3e5a09	79e0c96a-ec0a-4877-bb24-17db9117edc1	COUNTER	counter:d2999df8-2818-4854-ad7e-93d81fe64ce5	750000.00	SUCCESS	2026-12-01 13:03:55.307936+00	2026-12-01	2027-02-28	2026-12-01 13:03:55.302889+00	2026-12-01 13:03:55.302889+00
836a559c-1d15-4170-b8b4-940306c1d3b5	f407984e-b6ea-4a51-9b79-86bcdc358609	a039029b-61b9-405d-b5a6-66db5f3e5a09	7a9d6f88-fad0-4692-98e3-96e6900f05e6	COUNTER	counter:836a559c-1d15-4170-b8b4-940306c1d3b5	750000.00	SUCCESS	2026-12-01 13:03:56.789668+00	2026-12-01	2027-02-28	2026-12-01 13:03:56.783141+00	2026-12-01 13:03:56.783141+00
71b2f9f8-ee17-4a8b-ba8c-a7f8030de704	d2067d48-016f-4362-89c4-672fc4f85349	a039029b-61b9-405d-b5a6-66db5f3e5a09	e55e85eb-a449-44c1-af24-5fbc88e34487	COUNTER	counter:71b2f9f8-ee17-4a8b-ba8c-a7f8030de704	750000.00	SUCCESS	2026-12-01 13:03:58.271943+00	2026-12-01	2027-02-28	2026-12-01 13:03:58.263949+00	2026-12-01 13:03:58.263949+00
08dca0f5-7232-45d0-84c5-fe2d28b90154	ea2a75bd-a83a-4970-a44e-302a49b06f3c	a039029b-61b9-405d-b5a6-66db5f3e5a09	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	SIMULATOR	sim:08dca0f5-7232-45d0-84c5-fe2d28b90154	750000.00	PENDING	\N	\N	\N	2026-12-01 13:04:14.124862+00	2026-12-01 13:04:14.124862+00
b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	61974572-9783-462e-ac1b-d98c75d61302	82500f01-572f-4bff-938e-c4b19229e1fe	06c51614-203a-443d-a4ec-80256fc77911	SIMULATOR	sim:b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	100000.00	CANCELLED	2026-12-01 13:22:42.215197+00	\N	\N	2026-11-27 21:06:26.904495+00	2026-12-01 13:22:42.191456+00
344629d6-18b3-448c-bd8e-2816fe135d52	eeaa5eef-e271-4ad2-b567-b4adca458ef8	a039029b-61b9-405d-b5a6-66db5f3e5a09	3af87dd2-a19d-445a-a168-5bcd4d256779	SIMULATOR	sim:344629d6-18b3-448c-bd8e-2816fe135d52	750000.00	SUCCESS	2026-12-01 14:16:09.872041+00	2027-06-29	2027-09-26	2026-12-01 14:15:42.641946+00	2026-12-01 14:16:09.853363+00
cee0989b-8f03-4858-bdce-f56ed6e975de	eeaa5eef-e271-4ad2-b567-b4adca458ef8	2893ce23-aa14-4c2b-99b1-356764b9b2ff	3af87dd2-a19d-445a-a168-5bcd4d256779	SIMULATOR	sim:cee0989b-8f03-4858-bdce-f56ed6e975de	300000.00	PENDING	\N	\N	\N	2026-12-01 14:35:08.76551+00	2026-12-01 14:35:08.76551+00
\.


--
-- Data for Name: personal_trainers; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.personal_trainers (id, user_id, user_role, full_name, bio, specialization, experience_summary, created_at, updated_at) FROM stdin;
596ddd06-7d98-4431-866d-39301d5243cf	3d4a21e6-2deb-478c-91fd-375bb88e320a	PT	Đặng Hải Đăng	Xin chào, mình là Đặng Hải Đăng, huấn luyện viên chuyên về tăng cơ và tăng sức mạnh. Buổi tập của mình ưu tiên đúng động tác, an toàn và đều đặn.	Tăng cơ và tăng sức mạnh	5 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 110 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:29.725419+00	2026-12-01 15:12:41.418571+00
e6ae3278-2076-4d49-b849-c08b9d153035	c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	PT	Bùi Anh Tuấn	Xin chào, mình là Bùi Anh Tuấn, huấn luyện viên chuyên về giảm mỡ và cải thiện vóc dáng. Mình luôn giữ không khí vui vẻ để bạn có động lực quay lại phòng tập.	Giảm mỡ và cải thiện vóc dáng	9 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 198 học viên; có chứng chỉ huấn luyện thể lực.	2026-12-01 13:03:30.190649+00	2026-12-01 15:12:41.418571+00
c988d008-6440-4fc1-a8b7-1420f4a4be60	3f23fd9c-52bb-4687-831a-44c005be1e32	PT	Đỗ Trung Kiên	Xin chào, mình là Đỗ Trung Kiên, huấn luyện viên chuyên về powerlifting. Mình luôn giữ không khí vui vẻ để bạn có động lực quay lại phòng tập.	Powerlifting	9 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 189 học viên; có chứng chỉ huấn luyện viên thể hình.	2026-12-01 13:03:30.687513+00	2026-12-01 15:12:41.418571+00
65471fc4-6257-4f91-ac84-7cdd7576a708	86ef1b58-df5d-4111-a052-2ae5acedb2e5	PT	Trần Đức Anh	Xin chào, mình là Trần Đức Anh, huấn luyện viên chuyên về tập cardio.	Cardio, CrossFit, SkipLegDay	11 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 3636 học viên, là tuyển thủ thể hình chuyên nghiệp.	2026-12-01 13:03:27.216119+00	2026-12-01 15:37:20.130849+00
8b3263b3-c795-4d95-9976-e08971ce20f4	66e79b6a-7331-419f-a527-305117d30767	PT	Nguyễn Quốc Hùng	Xin chào, mình là Nguyễn Quốc Hùng, huấn luyện viên chuyên về giảm mỡ và cải thiện vóc dáng. Mình thiết kế giáo án theo thể trạng và quỹ thời gian của từng học viên.	Giảm mỡ và cải thiện vóc dáng	2 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 48 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:26.475656+00	2026-12-01 15:12:41.418571+00
1ef4bf1b-d19d-49a2-b226-7bab4c87a4eb	ceb9cd66-15ce-423a-a02f-eab7c67fca84	PT	Lê Minh Quân	Xin chào, mình là Lê Minh Quân, huấn luyện viên chuyên về yoga và giãn cơ. Mình luôn giữ không khí vui vẻ để bạn có động lực quay lại phòng tập.	Yoga và giãn cơ	6 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 132 học viên; có chứng chỉ sơ cấp cứu.	2026-12-01 13:03:27.735818+00	2026-12-01 15:12:41.418571+00
c1098e65-ec21-4b98-8253-f72561942e4f	57c6cf44-4469-4a1e-bb26-817f100de1fe	PT	Phạm Tuấn Phong	Xin chào, mình là Phạm Tuấn Phong, huấn luyện viên chuyên về giảm mỡ và cải thiện vóc dáng. Mình đi từ kỹ thuật cơ bản rồi mới tăng dần mức tạ.	Giảm mỡ và cải thiện vóc dáng	6 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 78 học viên; có chứng chỉ huấn luyện viên thể hình.	2026-12-01 13:03:28.250282+00	2026-12-01 15:12:41.418571+00
fa807fd3-bccf-4a8c-8a17-9862e296ecc7	48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	PT	Hoàng Gia Huy	Xin chào, mình là Hoàng Gia Huy, huấn luyện viên chuyên về phục hồi tư thế và vận động. Mình thiết kế giáo án theo thể trạng và quỹ thời gian của từng học viên.	Phục hồi tư thế và vận động	5 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 105 học viên; có chứng chỉ huấn luyện thể lực.	2026-12-01 13:03:28.731071+00	2026-12-01 15:12:41.418571+00
b6155359-7517-4154-a086-a77f93fd6058	2b864803-4f86-44ef-8690-cb92a339357a	PT	Vũ Thành Đạt	Xin chào, mình là Vũ Thành Đạt, huấn luyện viên chuyên về yoga và giãn cơ. Mình thiết kế giáo án theo thể trạng và quỹ thời gian của từng học viên.	Yoga và giãn cơ	7 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 147 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:29.26351+00	2026-12-01 15:12:41.418571+00
896d6d52-1eeb-44cc-9419-155779738bba	c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	PT	Hồ Đức Duy	Xin chào, mình là Hồ Đức Duy, huấn luyện viên chuyên về boxing và thể lực. Mình đi từ kỹ thuật cơ bản rồi mới tăng dần mức tạ.	Boxing và thể lực	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 76 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:31.131092+00	2026-12-01 15:12:41.418571+00
e01f0cc7-45bf-4f29-be83-42291ec76cdf	fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	PT	Phan Nhật Minh	Xin chào, mình là Phan Nhật Minh, huấn luyện viên chuyên về phục hồi tư thế và vận động. Mình luôn giữ không khí vui vẻ để bạn có động lực quay lại phòng tập.	Phục hồi tư thế và vận động	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 100 học viên; có chứng chỉ sơ cấp cứu.	2026-12-01 13:03:31.632586+00	2026-12-01 15:12:41.418571+00
a50abce7-0459-4a4e-b712-c3b28a1b9787	144cdb83-f91e-4455-9651-b2300e8f3dd2	PT	Võ Hoàng Long	Xin chào, mình là Võ Hoàng Long, huấn luyện viên chuyên về yoga và giãn cơ. Buổi tập của mình ưu tiên đúng động tác, an toàn và đều đặn.	Yoga và giãn cơ	3 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 69 học viên; có chứng chỉ huấn luyện viên thể hình.	2026-12-01 13:03:32.136434+00	2026-12-01 15:12:41.418571+00
26e679cf-1b5e-4047-b8e9-d5647a7572be	ceec9e25-3475-4dad-86da-56904465b24c	PT	Ngô Hữu Phước	Xin chào, mình là Ngô Hữu Phước, huấn luyện viên chuyên về thể hình thi đấu. Mình luôn giữ không khí vui vẻ để bạn có động lực quay lại phòng tập.	Thể hình thi đấu	5 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 95 học viên; có chứng chỉ huấn luyện thể lực.	2026-12-01 13:03:32.599511+00	2026-12-01 15:12:41.418571+00
1e2b9e37-ec08-4a5b-bdaa-e5a00c77534d	82a27e41-b83f-4bce-9fca-ac7226b27bff	PT	Dương Mạnh Hùng	Xin chào, mình là Dương Mạnh Hùng, huấn luyện viên chuyên về yoga và giãn cơ. Buổi tập của mình ưu tiên đúng động tác, an toàn và đều đặn.	Yoga và giãn cơ	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 100 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:33.069009+00	2026-12-01 15:12:41.418571+00
d62c16b9-96da-433f-b704-54e1d317b06b	7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	PT	Lý Quang Vinh	Xin chào, mình là Lý Quang Vinh, huấn luyện viên chuyên về hướng dẫn người mới bắt đầu. Mình thiết kế giáo án theo thể trạng và quỹ thời gian của từng học viên.	Hướng dẫn người mới bắt đầu	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 52 học viên; có chứng chỉ dinh dưỡng thể thao căn bản.	2026-12-01 13:03:33.491542+00	2026-12-01 15:12:41.418571+00
551fa04a-c20d-4036-9ca3-6364e096aa74	25202b97-433a-4831-be66-71518d4ff3cf	PT	Mai Quốc Bảo	Xin chào, mình là Mai Quốc Bảo, huấn luyện viên chuyên về yoga và giãn cơ. Buổi tập của mình ưu tiên đúng động tác, an toàn và đều đặn.	Yoga và giãn cơ	2 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 46 học viên; có chứng chỉ sơ cấp cứu.	2026-12-01 13:03:33.947951+00	2026-12-01 15:12:41.418571+00
416bcd62-b602-428f-b000-3e1d5ef3f61c	07011457-729b-4a17-ad7a-49054116a8ab	PT	Đinh Tiến Dũng	Xin chào, mình là Đinh Tiến Dũng, huấn luyện viên chuyên về yoga và giãn cơ. Buổi tập của mình ưu tiên đúng động tác, an toàn và đều đặn.	Yoga và giãn cơ	9 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 117 học viên; có chứng chỉ huấn luyện thể lực.	2026-12-01 13:03:34.413808+00	2026-12-01 15:12:41.418571+00
61d1eb2f-7bc5-4669-9cac-b3968af346b0	789df510-832e-403c-9f81-afb81be18ac4	PT	Cao Minh Khang	Xin chào, mình là Cao Minh Khang, huấn luyện viên chuyên về tập luyện chức năng (Functional Training). Mình thiết kế giáo án theo thể trạng và quỹ thời gian của từng học viên.	Tập luyện chức năng (Functional Training)	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 96 học viên; có chứng chỉ sơ cấp cứu.	2026-12-01 13:03:34.830544+00	2026-12-01 15:12:41.418571+00
0ba21ab6-3957-41b6-b91e-610cc1d5cb30	37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	PT	Lâm Tuấn Anh	Xin chào, mình là Lâm Tuấn Anh, huấn luyện viên chuyên về phục hồi tư thế và vận động. Mình thích theo dõi tiến độ từng tuần để học viên thấy rõ thay đổi.	Phục hồi tư thế và vận động	4 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 76 học viên; có chứng chỉ huấn luyện viên thể hình.	2026-12-01 13:03:35.316864+00	2026-12-01 15:12:41.418571+00
2eb64069-f185-4daa-bf8b-c61b14cbd2cd	6bc3e565-7f9b-400f-95be-d6a5a321f6ec	PT	Tạ Đức Thành	Xin chào, mình là Tạ Đức Thành, huấn luyện viên chuyên về hướng dẫn người mới bắt đầu. Mình thích theo dõi tiến độ từng tuần để học viên thấy rõ thay đổi.	Hướng dẫn người mới bắt đầu	10 năm kinh nghiệm huấn luyện, đã đồng hành cùng hơn 250 học viên; có chứng chỉ huấn luyện viên thể hình.	2026-12-01 13:03:35.76083+00	2026-12-01 15:12:41.418571+00
\.


--
-- Data for Name: pt_account_activation; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.pt_account_activation (user_id, user_role, otp_digest, otp_expires_at, attempts, send_window_started_at, send_count, last_sent_at, grant_digest, grant_expires_at, completed_at) FROM stdin;
66e79b6a-7331-419f-a527-305117d30767	PT	\N	\N	0	2026-12-01 13:03:26.649847+00	1	2026-12-01 13:03:26.649847+00	\N	\N	2026-12-01 13:03:27.02624+00
86ef1b58-df5d-4111-a052-2ae5acedb2e5	PT	\N	\N	0	2026-12-01 13:03:27.321671+00	1	2026-12-01 13:03:27.321671+00	\N	\N	2026-12-01 13:03:27.522893+00
ceb9cd66-15ce-423a-a02f-eab7c67fca84	PT	\N	\N	0	2026-12-01 13:03:27.849852+00	1	2026-12-01 13:03:27.849852+00	\N	\N	2026-12-01 13:03:28.069735+00
57c6cf44-4469-4a1e-bb26-817f100de1fe	PT	\N	\N	0	2026-12-01 13:03:28.350522+00	1	2026-12-01 13:03:28.350522+00	\N	\N	2026-12-01 13:03:28.551813+00
48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	PT	\N	\N	0	2026-12-01 13:03:28.858402+00	1	2026-12-01 13:03:28.858402+00	\N	\N	2026-12-01 13:03:29.071395+00
2b864803-4f86-44ef-8690-cb92a339357a	PT	\N	\N	0	2026-12-01 13:03:29.363363+00	1	2026-12-01 13:03:29.363363+00	\N	\N	2026-12-01 13:03:29.551922+00
3d4a21e6-2deb-478c-91fd-375bb88e320a	PT	\N	\N	0	2026-12-01 13:03:29.82124+00	1	2026-12-01 13:03:29.82124+00	\N	\N	2026-12-01 13:03:29.99956+00
c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	PT	\N	\N	0	2026-12-01 13:03:30.297388+00	1	2026-12-01 13:03:30.297388+00	\N	\N	2026-12-01 13:03:30.512139+00
3f23fd9c-52bb-4687-831a-44c005be1e32	PT	\N	\N	0	2026-12-01 13:03:30.77814+00	1	2026-12-01 13:03:30.77814+00	\N	\N	2026-12-01 13:03:30.960527+00
c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	PT	\N	\N	0	2026-12-01 13:03:31.23641+00	1	2026-12-01 13:03:31.23641+00	\N	\N	2026-12-01 13:03:31.442189+00
fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	PT	\N	\N	0	2026-12-01 13:03:31.744359+00	1	2026-12-01 13:03:31.744359+00	\N	\N	2026-12-01 13:03:31.941393+00
144cdb83-f91e-4455-9651-b2300e8f3dd2	PT	\N	\N	0	2026-12-01 13:03:32.237439+00	1	2026-12-01 13:03:32.237439+00	\N	\N	2026-12-01 13:03:32.423003+00
ceec9e25-3475-4dad-86da-56904465b24c	PT	\N	\N	0	2026-12-01 13:03:32.700739+00	1	2026-12-01 13:03:32.700739+00	\N	\N	2026-12-01 13:03:32.904458+00
82a27e41-b83f-4bce-9fca-ac7226b27bff	PT	\N	\N	0	2026-12-01 13:03:33.16194+00	1	2026-12-01 13:03:33.16194+00	\N	\N	2026-12-01 13:03:33.334248+00
7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	PT	\N	\N	0	2026-12-01 13:03:33.582525+00	1	2026-12-01 13:03:33.582525+00	\N	\N	2026-12-01 13:03:33.767334+00
25202b97-433a-4831-be66-71518d4ff3cf	PT	\N	\N	0	2026-12-01 13:03:34.057623+00	1	2026-12-01 13:03:34.057623+00	\N	\N	2026-12-01 13:03:34.258812+00
07011457-729b-4a17-ad7a-49054116a8ab	PT	\N	\N	0	2026-12-01 13:03:34.504722+00	1	2026-12-01 13:03:34.504722+00	\N	\N	2026-12-01 13:03:34.675423+00
789df510-832e-403c-9f81-afb81be18ac4	PT	\N	\N	0	2026-12-01 13:03:34.926389+00	1	2026-12-01 13:03:34.926389+00	\N	\N	2026-12-01 13:03:35.136525+00
37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	PT	\N	\N	0	2026-12-01 13:03:35.426773+00	1	2026-12-01 13:03:35.426773+00	\N	\N	2026-12-01 13:03:35.604121+00
6bc3e565-7f9b-400f-95be-d6a5a321f6ec	PT	\N	\N	0	2026-12-01 13:03:35.85036+00	1	2026-12-01 13:03:35.85036+00	\N	\N	2026-12-01 13:03:36.026908+00
\.


--
-- Data for Name: renewal_payment_events; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.renewal_payment_events (id, event_key, payment_id, request_fingerprint, reported_status, supplied_provider_ref, supplied_amount, supplied_currency, outcome, error_code, http_status, actor_user_id, checked_at, response_snapshot) FROM stdin;
a9731599-e986-4efb-8a1d-8911f21a08c0	b4fd45d8-a03d-4f20-8d87-93e66f8b11c7	c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	582539ff031d80ab7a9ae706b8ffb0c361b3349fd7132c0818dd71625233ffc1	SUCCESS	sim:c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	100000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-11-27 22:31:45.435919+00	{"id": "c3d62da8-90e6-4ac0-82e6-bc4c6b65540b", "amount": "100000.00", "planId": "82500f01-572f-4bff-938e-c4b19229e1fe", "status": "SUCCESS", "eventId": "b4fd45d8-a03d-4f20-8d87-93e66f8b11c7", "currency": "VND", "memberId": "61974572-9783-462e-ac1b-d98c75d61302", "periodId": "8c0b2c28-3723-4df7-90e3-9da19ef42781", "planName": "Sieu Nhan", "provider": "SIMULATOR", "createdAt": "2026-11-27T21:15:31.562870Z", "periodEnd": "2027-01-25", "requestId": "43ec28fe-4865-4e24-a36c-3bd39a906b63", "periodStart": "2026-12-27", "processedAt": "2026-11-27T22:31:45.435919Z", "providerRef": "sim:c3d62da8-90e6-4ac0-82e6-bc4c6b65540b", "durationDays": 30, "eventOutcome": "APPLIED", "membershipId": "06c51614-203a-443d-a4ec-80256fc77911", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
09d17fd8-0d59-4ee6-89f5-a3829516c83a	77c2684c-7bd4-4a66-a7bd-8b69d02847fa	9d7b3efb-92c3-4146-b66d-9e5be3daef52	1be9a500972873bf25d86fcb622cefa234baf85db6f4425a5fb87de0ed8a3322	SUCCESS	sim:9d7b3efb-92c3-4146-b66d-9e5be3daef52	100000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-11-27 22:31:48.08372+00	{"id": "9d7b3efb-92c3-4146-b66d-9e5be3daef52", "amount": "100000.00", "planId": "82500f01-572f-4bff-938e-c4b19229e1fe", "status": "SUCCESS", "eventId": "77c2684c-7bd4-4a66-a7bd-8b69d02847fa", "currency": "VND", "memberId": "61974572-9783-462e-ac1b-d98c75d61302", "periodId": "3bd68a68-d24b-4573-a4d5-b307eb3cdcf0", "planName": "Sieu Nhan", "provider": "SIMULATOR", "createdAt": "2026-11-27T21:09:46.877349Z", "periodEnd": "2027-02-24", "requestId": "6759b66c-2d9a-41f0-a40d-5863549549fa", "periodStart": "2027-01-26", "processedAt": "2026-11-27T22:31:48.083720Z", "providerRef": "sim:9d7b3efb-92c3-4146-b66d-9e5be3daef52", "durationDays": 30, "eventOutcome": "APPLIED", "membershipId": "06c51614-203a-443d-a4ec-80256fc77911", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
6624c1ae-ae7a-4578-8cfd-d53451895f32	20b39132-f7c5-435e-a5a7-d428f7a865a7	c66e8696-77c5-474b-9af8-a975e50c300d	95c1468a06ab2eea396cf900f917611a86bdc8a410ada06bfb7b223cd55979c8	CANCELLED	sim:c66e8696-77c5-474b-9af8-a975e50c300d	100000.00	VND	CANCELLED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-11-30 11:32:33.057769+00	{"id": "c66e8696-77c5-474b-9af8-a975e50c300d", "amount": "100000.00", "planId": "82500f01-572f-4bff-938e-c4b19229e1fe", "status": "CANCELLED", "eventId": "20b39132-f7c5-435e-a5a7-d428f7a865a7", "currency": "VND", "memberId": "61974572-9783-462e-ac1b-d98c75d61302", "periodId": null, "planName": "Sieu Nhan", "provider": "SIMULATOR", "createdAt": "2026-11-27T23:21:13.506369Z", "periodEnd": null, "requestId": "def6a541-7b8e-4c28-bedc-71737095aea4", "periodStart": null, "processedAt": "2026-11-30T11:32:33.057769Z", "providerRef": "sim:c66e8696-77c5-474b-9af8-a975e50c300d", "durationDays": 30, "eventOutcome": "CANCELLED", "membershipId": "06c51614-203a-443d-a4ec-80256fc77911", "fulfillmentStatus": "NOT_APPLIED", "reconciliationReason": null}
048c8208-276c-4cc2-8def-3a31b80737b4	dc758e19-0e8b-4f3f-9cb0-37689cc4ff1c	5e20f11a-3991-4b3a-aab6-a209e02e1d4b	999d6022df6b17ae9e9a897c9bb8f03cfb9259779da7675434320947cf230369	SUCCESS	sim:5e20f11a-3991-4b3a-aab6-a209e02e1d4b	750000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:13.27025+00	{"id": "5e20f11a-3991-4b3a-aab6-a209e02e1d4b", "amount": "750000.00", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "SUCCESS", "eventId": "dc758e19-0e8b-4f3f-9cb0-37689cc4ff1c", "currency": "VND", "memberId": "127c899d-5a57-4db7-8581-5239a4f91e4c", "periodId": "6475fc81-a18e-4cc8-be3f-3dfc6eb645ff", "planName": "Đồng hành 90 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:13.216159Z", "periodEnd": "2027-03-30", "requestId": "6a40b0ec-ee1e-4a85-ada8-49c82902165e", "periodStart": "2026-12-31", "processedAt": "2026-12-01T13:04:13.270250Z", "providerRef": "sim:5e20f11a-3991-4b3a-aab6-a209e02e1d4b", "durationDays": 90, "eventOutcome": "APPLIED", "membershipId": "997c12bb-2fdc-41fd-84bb-d60942d11e38", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
4aa3eb16-cc2b-44c6-b4b2-a19e980b489a	12b98e48-71a1-4a0d-b429-5dff851326aa	665c3022-840e-4c9a-8223-8dd1ad1b88ff	37a4f07313d10c7af7e8f08af931a84ab3a63aad8d96016e674de1cb67231e98	SUCCESS	sim:665c3022-840e-4c9a-8223-8dd1ad1b88ff	1200000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:13.447766+00	{"id": "665c3022-840e-4c9a-8223-8dd1ad1b88ff", "amount": "1200000.00", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "SUCCESS", "eventId": "12b98e48-71a1-4a0d-b429-5dff851326aa", "currency": "VND", "memberId": "a10253da-0c79-44ff-a466-caf27c5b15b0", "periodId": "ad71a62c-3d34-454b-b025-679883ec4481", "planName": "Bền bỉ 180 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:13.406719Z", "periodEnd": "2027-08-27", "requestId": "695cd02d-744e-4859-a7cc-4dd2e38d60f2", "periodStart": "2027-03-01", "processedAt": "2026-12-01T13:04:13.447766Z", "providerRef": "sim:665c3022-840e-4c9a-8223-8dd1ad1b88ff", "durationDays": 180, "eventOutcome": "APPLIED", "membershipId": "7f146716-20aa-4dd6-a8a7-afd06efeaf06", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
0ab905d9-9c3e-4ad9-b9e2-28838b20a95f	c1d58098-101b-4da5-96f3-588835cd390f	05ea796e-e356-487b-b692-76dd4bd55140	cd68b8019f2173e4f3b67ed9bbc59944bd25b42ca0d3aef9484f52d0fb0345af	SUCCESS	sim:05ea796e-e356-487b-b692-76dd4bd55140	300000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:13.599852+00	{"id": "05ea796e-e356-487b-b692-76dd4bd55140", "amount": "300000.00", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "SUCCESS", "eventId": "c1d58098-101b-4da5-96f3-588835cd390f", "currency": "VND", "memberId": "eeaa5eef-e271-4ad2-b567-b4adca458ef8", "periodId": "4011bc3a-709f-4fda-ba8e-265036ad3346", "planName": "Khởi động 30 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:13.559722Z", "periodEnd": "2027-06-28", "requestId": "fbd46333-bc1e-4a64-86fa-37ec20fb2e9c", "periodStart": "2027-05-30", "processedAt": "2026-12-01T13:04:13.599852Z", "providerRef": "sim:05ea796e-e356-487b-b692-76dd4bd55140", "durationDays": 30, "eventOutcome": "APPLIED", "membershipId": "3af87dd2-a19d-445a-a168-5bcd4d256779", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
50328628-4048-4d05-8f52-0841d5eb78b6	26d2a61d-c334-4476-bed5-1cb918486d45	0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	7b0652e3cb15b43ab4417f4a462cb03b54cb77662eb6ebe2e1cbf0e584795d80	SUCCESS	sim:0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	750000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:13.757703+00	{"id": "0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c", "amount": "750000.00", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "SUCCESS", "eventId": "26d2a61d-c334-4476-bed5-1cb918486d45", "currency": "VND", "memberId": "a58f8dad-05d1-4908-ac9f-6252ccdf2a1b", "periodId": "dca575a3-8a92-45ab-ae37-93ef742b872c", "planName": "Đồng hành 90 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:13.716786Z", "periodEnd": "2027-03-30", "requestId": "4cdedf1c-1847-40c2-b053-9e0b3dfd71d6", "periodStart": "2026-12-31", "processedAt": "2026-12-01T13:04:13.757703Z", "providerRef": "sim:0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c", "durationDays": 90, "eventOutcome": "APPLIED", "membershipId": "441c6611-2c98-4542-b7d3-fb6fb7b7c949", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
2e4cc843-455f-4a02-ba65-f028af37504f	0b6757ce-db4c-48ff-a526-61c9523840cb	6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	de9dd99f69123d0d6c705b298932590b48762c618d2c4cb1669805f17c16f923	SUCCESS	sim:6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	1200000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:13.90471+00	{"id": "6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5", "amount": "1200000.00", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "SUCCESS", "eventId": "0b6757ce-db4c-48ff-a526-61c9523840cb", "currency": "VND", "memberId": "5c2b12cb-b6ab-4eb8-aef4-42d70927b53d", "periodId": "42b994be-d1eb-43d7-9dd1-33000780de36", "planName": "Bền bỉ 180 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:13.870661Z", "periodEnd": "2027-08-27", "requestId": "5f1b1e7d-aab9-4897-8f5e-a90364bcd40b", "periodStart": "2027-03-01", "processedAt": "2026-12-01T13:04:13.904710Z", "providerRef": "sim:6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5", "durationDays": 180, "eventOutcome": "APPLIED", "membershipId": "049ef4a4-e35c-4bd1-affe-b588a46ad041", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
e4a84808-ee43-4f28-9d7b-30a1fd605fac	7e55950e-c91f-42a2-9eb6-a92daf480cd5	bfd67acd-93e9-40af-9a53-5ef0f88579ac	8a724b9fdc230a8886d515607c01583887bc644260c2c3a4854ef930d95abe86	FAILED	sim:bfd67acd-93e9-40af-9a53-5ef0f88579ac	1200000.00	VND	FAILED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:14.293064+00	{"id": "bfd67acd-93e9-40af-9a53-5ef0f88579ac", "amount": "1200000.00", "planId": "db73393e-5657-40d3-a474-22233e4ee0fe", "status": "FAILED", "eventId": "7e55950e-c91f-42a2-9eb6-a92daf480cd5", "currency": "VND", "memberId": "35fbb3ad-0615-4b1b-9534-ba9e36269fce", "periodId": null, "planName": "Bền bỉ 180 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:14.255563Z", "periodEnd": null, "requestId": "02d1d709-8b16-43af-bf2e-af33f8a97c84", "periodStart": null, "processedAt": "2026-12-01T13:04:14.293064Z", "providerRef": "sim:bfd67acd-93e9-40af-9a53-5ef0f88579ac", "durationDays": 180, "eventOutcome": "FAILED", "membershipId": "d5e2d9c8-bf58-473f-bc23-93bf84a4ce42", "fulfillmentStatus": "NOT_APPLIED", "reconciliationReason": null}
4292e346-2def-4e26-a46c-64adc8befb05	24dc5b80-7e3f-4c9a-b252-6dac3009423a	c518f1b3-8a05-4bb5-8077-8fa226738bb4	54f0817d56c6eb7786846cb7f4ee07a65762517b28230b8fb8efee7a71be0c9d	CANCELLED	sim:c518f1b3-8a05-4bb5-8077-8fa226738bb4	300000.00	VND	CANCELLED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:04:14.458515+00	{"id": "c518f1b3-8a05-4bb5-8077-8fa226738bb4", "amount": "300000.00", "planId": "2893ce23-aa14-4c2b-99b1-356764b9b2ff", "status": "CANCELLED", "eventId": "24dc5b80-7e3f-4c9a-b252-6dac3009423a", "currency": "VND", "memberId": "ef865d78-58f8-4643-979b-4d8e2a6fa3b3", "periodId": null, "planName": "Khởi động 30 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T13:04:14.419365Z", "periodEnd": null, "requestId": "87a00c61-cc9a-46ef-b87d-c9f0393f2807", "periodStart": null, "processedAt": "2026-12-01T13:04:14.458515Z", "providerRef": "sim:c518f1b3-8a05-4bb5-8077-8fa226738bb4", "durationDays": 30, "eventOutcome": "CANCELLED", "membershipId": "559f8832-ae59-4290-9e94-212f6f46d3f8", "fulfillmentStatus": "NOT_APPLIED", "reconciliationReason": null}
f55d615e-943b-49ff-995e-8332170c247a	2699a7c5-c5f9-4ea7-9304-9b5435de9aef	b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	b0fd8dd27cbd30d48e6baafa15e49ed364cfd39fbda166fea5a8e533d59ee314	CANCELLED	sim:b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	100000.00	VND	CANCELLED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 13:22:42.215197+00	{"id": "b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e", "amount": "100000.00", "planId": "82500f01-572f-4bff-938e-c4b19229e1fe", "status": "CANCELLED", "eventId": "2699a7c5-c5f9-4ea7-9304-9b5435de9aef", "currency": "VND", "memberId": "61974572-9783-462e-ac1b-d98c75d61302", "periodId": null, "planName": "Sieu Nhan", "provider": "SIMULATOR", "createdAt": "2026-11-27T21:06:26.921728Z", "periodEnd": null, "requestId": "0ac92b4d-3cb7-4c26-9de9-1cdf2dab9621", "periodStart": null, "processedAt": "2026-12-01T13:22:42.215197Z", "providerRef": "sim:b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e", "durationDays": 30, "eventOutcome": "CANCELLED", "membershipId": "06c51614-203a-443d-a4ec-80256fc77911", "fulfillmentStatus": "NOT_APPLIED", "reconciliationReason": null}
a67a99d8-4a23-4056-a03d-5ae4ff80b014	9007cd25-bba6-4b14-ad9d-fd68892bf84c	344629d6-18b3-448c-bd8e-2816fe135d52	80d891558bf1a6a0f387b4bd3b9cba80eca0a06af799ea3b47b6e4ce6fe75fd7	SUCCESS	sim:344629d6-18b3-448c-bd8e-2816fe135d52	750000.00	VND	APPLIED	\N	200	c0eca0b0-ee16-49f9-b6fd-041b7e381d46	2026-12-01 14:16:09.872041+00	{"id": "344629d6-18b3-448c-bd8e-2816fe135d52", "amount": "750000.00", "planId": "a039029b-61b9-405d-b5a6-66db5f3e5a09", "status": "SUCCESS", "eventId": "9007cd25-bba6-4b14-ad9d-fd68892bf84c", "currency": "VND", "memberId": "eeaa5eef-e271-4ad2-b567-b4adca458ef8", "periodId": "1e8edcdc-81e3-416c-9eec-bd73949cab77", "planName": "Đồng hành 90 ngày", "provider": "SIMULATOR", "createdAt": "2026-12-01T14:15:42.653253Z", "periodEnd": "2027-09-26", "requestId": "6084826f-d160-4761-aa8a-5fdef949cb10", "periodStart": "2027-06-29", "processedAt": "2026-12-01T14:16:09.872041Z", "providerRef": "sim:344629d6-18b3-448c-bd8e-2816fe135d52", "durationDays": 90, "eventOutcome": "APPLIED", "membershipId": "3af87dd2-a19d-445a-a168-5bcd4d256779", "fulfillmentStatus": "APPLIED", "reconciliationReason": null}
\.


--
-- Data for Name: renewal_payment_quotes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.renewal_payment_quotes (payment_id, member_id, membership_id, plan_id, idempotency_key, request_fingerprint, plan_name_snapshot, amount_snapshot, duration_days_snapshot, currency, fulfillment_status, reconciliation_reason, applied_period_id, created_at) FROM stdin;
b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	0ac92b4d-3cb7-4c26-9de9-1cdf2dab9621	1dbd429adf36a68a6060a7b0b4d89ff78d7227f61c9e5f9f87c0f33c57f35e97	Sieu Nhan	100000.00	30	VND	NOT_APPLIED	\N	\N	2026-11-27 21:06:26.921728+00
c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	43ec28fe-4865-4e24-a36c-3bd39a906b63	1dbd429adf36a68a6060a7b0b4d89ff78d7227f61c9e5f9f87c0f33c57f35e97	Sieu Nhan	100000.00	30	VND	APPLIED	\N	8c0b2c28-3723-4df7-90e3-9da19ef42781	2026-11-27 21:15:31.56287+00
9d7b3efb-92c3-4146-b66d-9e5be3daef52	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	6759b66c-2d9a-41f0-a40d-5863549549fa	1dbd429adf36a68a6060a7b0b4d89ff78d7227f61c9e5f9f87c0f33c57f35e97	Sieu Nhan	100000.00	30	VND	APPLIED	\N	3bd68a68-d24b-4573-a4d5-b307eb3cdcf0	2026-11-27 21:09:46.877349+00
c66e8696-77c5-474b-9af8-a975e50c300d	61974572-9783-462e-ac1b-d98c75d61302	06c51614-203a-443d-a4ec-80256fc77911	82500f01-572f-4bff-938e-c4b19229e1fe	def6a541-7b8e-4c28-bedc-71737095aea4	1dbd429adf36a68a6060a7b0b4d89ff78d7227f61c9e5f9f87c0f33c57f35e97	Sieu Nhan	100000.00	30	VND	NOT_APPLIED	\N	\N	2026-11-27 23:21:13.506369+00
5e20f11a-3991-4b3a-aab6-a209e02e1d4b	127c899d-5a57-4db7-8581-5239a4f91e4c	997c12bb-2fdc-41fd-84bb-d60942d11e38	a039029b-61b9-405d-b5a6-66db5f3e5a09	6a40b0ec-ee1e-4a85-ada8-49c82902165e	708cae6657c0270c2f81d4b7eb2d78a76dc2977038c43f0161fea11b0954e173	Đồng hành 90 ngày	750000.00	90	VND	APPLIED	\N	6475fc81-a18e-4cc8-be3f-3dfc6eb645ff	2026-12-01 13:04:13.216159+00
665c3022-840e-4c9a-8223-8dd1ad1b88ff	a10253da-0c79-44ff-a466-caf27c5b15b0	7f146716-20aa-4dd6-a8a7-afd06efeaf06	db73393e-5657-40d3-a474-22233e4ee0fe	695cd02d-744e-4859-a7cc-4dd2e38d60f2	ba403274d49eedea02d8b26d00935b81b84aebe2371fca013d037f7d95f86877	Bền bỉ 180 ngày	1200000.00	180	VND	APPLIED	\N	ad71a62c-3d34-454b-b025-679883ec4481	2026-12-01 13:04:13.406719+00
05ea796e-e356-487b-b692-76dd4bd55140	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	2893ce23-aa14-4c2b-99b1-356764b9b2ff	fbd46333-bc1e-4a64-86fa-37ec20fb2e9c	e870688629e4f42914995f9f53e19ace3f5b42f79ae6297c7ebfe0a6719a5741	Khởi động 30 ngày	300000.00	30	VND	APPLIED	\N	4011bc3a-709f-4fda-ba8e-265036ad3346	2026-12-01 13:04:13.559722+00
0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	a58f8dad-05d1-4908-ac9f-6252ccdf2a1b	441c6611-2c98-4542-b7d3-fb6fb7b7c949	a039029b-61b9-405d-b5a6-66db5f3e5a09	4cdedf1c-1847-40c2-b053-9e0b3dfd71d6	83f9afd6d944f0967195b9a73300421a455c5ceffeda0e46eb74b9d2dafd4ae4	Đồng hành 90 ngày	750000.00	90	VND	APPLIED	\N	dca575a3-8a92-45ab-ae37-93ef742b872c	2026-12-01 13:04:13.716786+00
6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	5c2b12cb-b6ab-4eb8-aef4-42d70927b53d	049ef4a4-e35c-4bd1-affe-b588a46ad041	db73393e-5657-40d3-a474-22233e4ee0fe	5f1b1e7d-aab9-4897-8f5e-a90364bcd40b	7f01c502e53f6dad5f70adc5cb5f1ef5551080ad6d1ab9f1f3c2432dcc170419	Bền bỉ 180 ngày	1200000.00	180	VND	APPLIED	\N	42b994be-d1eb-43d7-9dd1-33000780de36	2026-12-01 13:04:13.870661+00
b2d71def-3e56-469a-b73c-be18ba485da8	c00b29c4-0d27-458a-87cf-69ec5e098f0c	15e54c52-1215-4f5d-a3b7-8756d94684a9	2893ce23-aa14-4c2b-99b1-356764b9b2ff	8bce68c6-a0f2-4ebd-b2ee-c95e7e133943	a3b91f78917e2a178c020b6761ed6a34f5753f4bdef68b92cded16e791a54fe4	Khởi động 30 ngày	300000.00	30	VND	NOT_APPLIED	\N	\N	2026-12-01 13:04:14.016149+00
08dca0f5-7232-45d0-84c5-fe2d28b90154	ea2a75bd-a83a-4970-a44e-302a49b06f3c	7df5eb23-9aa6-4f3b-bcb6-904b73f38de1	a039029b-61b9-405d-b5a6-66db5f3e5a09	574e6ad5-9f55-417f-bb0a-6a8c407d44b7	452a17c3b0fb1e26bdc46da2c202a706302a097cc5c1c61820227833fbb0a3d9	Đồng hành 90 ngày	750000.00	90	VND	NOT_APPLIED	\N	\N	2026-12-01 13:04:14.132472+00
bfd67acd-93e9-40af-9a53-5ef0f88579ac	35fbb3ad-0615-4b1b-9534-ba9e36269fce	d5e2d9c8-bf58-473f-bc23-93bf84a4ce42	db73393e-5657-40d3-a474-22233e4ee0fe	02d1d709-8b16-43af-bf2e-af33f8a97c84	5d30546b0b2938f4f2beecacf8b76c4e546c345ef868362eebeba6509652da32	Bền bỉ 180 ngày	1200000.00	180	VND	NOT_APPLIED	\N	\N	2026-12-01 13:04:14.255563+00
c518f1b3-8a05-4bb5-8077-8fa226738bb4	ef865d78-58f8-4643-979b-4d8e2a6fa3b3	559f8832-ae59-4290-9e94-212f6f46d3f8	2893ce23-aa14-4c2b-99b1-356764b9b2ff	87a00c61-cc9a-46ef-b87d-c9f0393f2807	733fa5403dba658e619a01ad369c0e79372303f790e1c54a304ed5941bd8a651	Khởi động 30 ngày	300000.00	30	VND	NOT_APPLIED	\N	\N	2026-12-01 13:04:14.419365+00
344629d6-18b3-448c-bd8e-2816fe135d52	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	a039029b-61b9-405d-b5a6-66db5f3e5a09	6084826f-d160-4761-aa8a-5fdef949cb10	d357b9485c4fd6475a78f07dba6633b4a8e610e5a7f4424fde077953fc2217b3	Đồng hành 90 ngày	750000.00	90	VND	APPLIED	\N	1e8edcdc-81e3-416c-9eec-bd73949cab77	2026-12-01 14:15:42.653253+00
cee0989b-8f03-4858-bdce-f56ed6e975de	eeaa5eef-e271-4ad2-b567-b4adca458ef8	3af87dd2-a19d-445a-a168-5bcd4d256779	2893ce23-aa14-4c2b-99b1-356764b9b2ff	3124aa49-e5da-444d-9620-f686e4cb7271	e870688629e4f42914995f9f53e19ace3f5b42f79ae6297c7ebfe0a6719a5741	Khởi động 30 ngày	300000.00	30	VND	NOT_APPLIED	\N	\N	2026-12-01 14:35:08.781466+00
\.


--
-- Data for Name: renewal_result_keys; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.renewal_result_keys (event_key, payment_id, first_fingerprint, created_at) FROM stdin;
b4fd45d8-a03d-4f20-8d87-93e66f8b11c7	c3d62da8-90e6-4ac0-82e6-bc4c6b65540b	582539ff031d80ab7a9ae706b8ffb0c361b3349fd7132c0818dd71625233ffc1	2026-11-27 22:31:45.407272+00
77c2684c-7bd4-4a66-a7bd-8b69d02847fa	9d7b3efb-92c3-4146-b66d-9e5be3daef52	1be9a500972873bf25d86fcb622cefa234baf85db6f4425a5fb87de0ed8a3322	2026-11-27 22:31:48.066125+00
20b39132-f7c5-435e-a5a7-d428f7a865a7	c66e8696-77c5-474b-9af8-a975e50c300d	95c1468a06ab2eea396cf900f917611a86bdc8a410ada06bfb7b223cd55979c8	2026-11-30 11:32:33.044304+00
dc758e19-0e8b-4f3f-9cb0-37689cc4ff1c	5e20f11a-3991-4b3a-aab6-a209e02e1d4b	999d6022df6b17ae9e9a897c9bb8f03cfb9259779da7675434320947cf230369	2026-12-01 13:04:13.265443+00
12b98e48-71a1-4a0d-b429-5dff851326aa	665c3022-840e-4c9a-8223-8dd1ad1b88ff	37a4f07313d10c7af7e8f08af931a84ab3a63aad8d96016e674de1cb67231e98	2026-12-01 13:04:13.444682+00
c1d58098-101b-4da5-96f3-588835cd390f	05ea796e-e356-487b-b692-76dd4bd55140	cd68b8019f2173e4f3b67ed9bbc59944bd25b42ca0d3aef9484f52d0fb0345af	2026-12-01 13:04:13.596259+00
26d2a61d-c334-4476-bed5-1cb918486d45	0ed8ba00-0eba-4e25-a5fc-3b293b5ea67c	7b0652e3cb15b43ab4417f4a462cb03b54cb77662eb6ebe2e1cbf0e584795d80	2026-12-01 13:04:13.754424+00
0b6757ce-db4c-48ff-a526-61c9523840cb	6b2b02a2-6a55-4a2e-a1d6-469e3fb892d5	de9dd99f69123d0d6c705b298932590b48762c618d2c4cb1669805f17c16f923	2026-12-01 13:04:13.900934+00
7e55950e-c91f-42a2-9eb6-a92daf480cd5	bfd67acd-93e9-40af-9a53-5ef0f88579ac	8a724b9fdc230a8886d515607c01583887bc644260c2c3a4854ef930d95abe86	2026-12-01 13:04:14.28986+00
24dc5b80-7e3f-4c9a-b252-6dac3009423a	c518f1b3-8a05-4bb5-8077-8fa226738bb4	54f0817d56c6eb7786846cb7f4ee07a65762517b28230b8fb8efee7a71be0c9d	2026-12-01 13:04:14.455687+00
2699a7c5-c5f9-4ea7-9304-9b5435de9aef	b9c9a40b-4270-4b6b-a3e8-2460f6f29f2e	b0fd8dd27cbd30d48e6baafa15e49ed364cfd39fbda166fea5a8e533d59ee314	2026-12-01 13:22:42.205764+00
9007cd25-bba6-4b14-ad9d-fd68892bf84c	344629d6-18b3-448c-bd8e-2816fe135d52	80d891558bf1a6a0f387b4bd3b9cba80eca0a06af799ea3b47b6e4ce6fe75fd7	2026-12-01 14:16:09.863758+00
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (id, email, password_hash, role, status, created_at, updated_at) FROM stdin;
c0eca0b0-ee16-49f9-b6fd-041b7e381d46	core-admin-c0eca0b0-ee16-49f9-b6fd-041b7e381d46@example.invalid	$2a$10$C3w9Cgjs9LccIrnGHTdgqu6YgsmAexkv10ty4jxQgT2b9.c28Xa7i	ADMIN	ACTIVE	2026-11-26 13:01:30.113476+00	2026-11-26 13:01:30.113476+00
dd1314a6-f95d-4193-a55b-c9468cfb6aa4	levanvu974@gmail.com	$2a$10$kTaNXPhLEy7mf2o4auyHAuhdtvXEWfLUjGLeCscofI1OXvP7hJj1a	MEMBER	ACTIVE	2026-11-27 16:21:20.293455+00	2026-11-27 21:53:33.052248+00
66e79b6a-7331-419f-a527-305117d30767	pt01.e06494da@example.invalid	$2a$10$rIMfnHMfP49EZZAFTCPJCOqxO31wmAb1.4CMeaJgdn6B8prUvye4K	PT	ACTIVE	2026-12-01 13:03:26.475656+00	2026-12-01 13:03:27.016994+00
86ef1b58-df5d-4111-a052-2ae5acedb2e5	pt02.e06494da@example.invalid	$2a$10$Bik.2tsQYyDcmc7mz4QNxe5uViDb4f146zwnPoaFdgEw8VOoQawA6	PT	ACTIVE	2026-12-01 13:03:27.216119+00	2026-12-01 13:03:27.516556+00
ceb9cd66-15ce-423a-a02f-eab7c67fca84	pt03.e06494da@example.invalid	$2a$10$B0eiqyXNtEObxDi.mRVqbu6/p6Dh7dffepf2b9i6EYhag2oR6ShpS	PT	ACTIVE	2026-12-01 13:03:27.735818+00	2026-12-01 13:03:28.065772+00
57c6cf44-4469-4a1e-bb26-817f100de1fe	pt04.e06494da@example.invalid	$2a$10$RKcquOjrciP6nxft0G5At.ji9cHV.NZk0uK02bnVbOa7qBhDns3u6	PT	ACTIVE	2026-12-01 13:03:28.250282+00	2026-12-01 13:03:28.54793+00
48af708c-3e38-42cd-bdb3-b5a48dd8bc0e	pt05.e06494da@example.invalid	$2a$10$Qs3U2Tis8aR/WdPA0Dv7w.tcnrSZtp6j6HZOPDyWPh/LPF/IHkFHi	PT	ACTIVE	2026-12-01 13:03:28.731071+00	2026-12-01 13:03:29.067464+00
2b864803-4f86-44ef-8690-cb92a339357a	pt06.e06494da@example.invalid	$2a$10$QCAvMeXUwYrOhv3FbleMWOGtKkq58du1Uq/W84sd6E1MQH1wgFSKa	PT	ACTIVE	2026-12-01 13:03:29.26351+00	2026-12-01 13:03:29.547741+00
3d4a21e6-2deb-478c-91fd-375bb88e320a	pt07.e06494da@example.invalid	$2a$10$NYk2O1uQQVcJzSeOeCEdAu7CsoN6I9WnqqCli82m3LuNDVCs0Msiy	PT	ACTIVE	2026-12-01 13:03:29.725419+00	2026-12-01 13:03:29.995912+00
c3fc750a-ad36-4bff-8bdd-28ad0a7300c7	pt08.e06494da@example.invalid	$2a$10$HWyVl8BQKmZcO1xhXmYxjeRU4iNgriT3KDzp2PJ0xZS5.SO.xEvsG	PT	ACTIVE	2026-12-01 13:03:30.190649+00	2026-12-01 13:03:30.503954+00
3f23fd9c-52bb-4687-831a-44c005be1e32	pt09.e06494da@example.invalid	$2a$10$N87OlEEcZfEb2hRtoIdeLONkLGuPMYGHIJDK0r3Aq9uTm54H.Bo9e	PT	ACTIVE	2026-12-01 13:03:30.687513+00	2026-12-01 13:03:30.956626+00
c356644b-ffe5-4bbf-a301-a2cebf7c1b4e	pt10.e06494da@example.invalid	$2a$10$jBTKy8oSJicdMPESN6Orpex98HqR6T4gy8TYfjgBR4nvnWz7bn5nS	PT	ACTIVE	2026-12-01 13:03:31.131092+00	2026-12-01 13:03:31.437617+00
fcfb1b8b-8a6e-4011-aa06-87f1738dc88d	pt11.e06494da@example.invalid	$2a$10$oy3G8JffOyWURC3WplqqzOJUq9p1JOna/JPIIl.SxEsH2HgEd1bx2	PT	ACTIVE	2026-12-01 13:03:31.632586+00	2026-12-01 13:03:31.937351+00
144cdb83-f91e-4455-9651-b2300e8f3dd2	pt12.e06494da@example.invalid	$2a$10$yoMX6EqRgBhaH1y20B8CU.WGiWXAxz/pKiR/47GC9qv6GVoVUu/GS	PT	ACTIVE	2026-12-01 13:03:32.136434+00	2026-12-01 13:03:32.418663+00
ceec9e25-3475-4dad-86da-56904465b24c	pt13.e06494da@example.invalid	$2a$10$CipWr8CGkklFFIsqHnh8i.FBE6XUjli..lvaGnXcCxagL9xusRIWS	PT	ACTIVE	2026-12-01 13:03:32.599511+00	2026-12-01 13:03:32.90149+00
82a27e41-b83f-4bce-9fca-ac7226b27bff	pt14.e06494da@example.invalid	$2a$10$rSAep3QDjghH46theuwrbuj9wfkzyiyrQdagsyCW3//hW1Q.KYWSm	PT	ACTIVE	2026-12-01 13:03:33.069009+00	2026-12-01 13:03:33.330578+00
7d0d0089-9b5a-4d89-9e1e-846d4d2c3cf9	pt15.e06494da@example.invalid	$2a$10$1PgTi6M8ZXXpW1MD0VHzGuxCOsooXck3FVTeWnbtYmB4I29JMlyT2	PT	ACTIVE	2026-12-01 13:03:33.491542+00	2026-12-01 13:03:33.763865+00
25202b97-433a-4831-be66-71518d4ff3cf	pt16.e06494da@example.invalid	$2a$10$jIOqrvvUo7aSx6PFgPAPl.CZFA/eKOLnVb3a/6bPLWA7CoZU7Hyv.	PT	ACTIVE	2026-12-01 13:03:33.947951+00	2026-12-01 13:03:34.255106+00
07011457-729b-4a17-ad7a-49054116a8ab	pt17.e06494da@example.invalid	$2a$10$ALgtzxA3dP2XMZ9VtFMMLupig/Sr5Pkaa0s.VUPVhMZvHBzy7HWTS	PT	ACTIVE	2026-12-01 13:03:34.413808+00	2026-12-01 13:03:34.67163+00
789df510-832e-403c-9f81-afb81be18ac4	pt18.e06494da@example.invalid	$2a$10$YYCCodlnra4iVJVL2jT.gu8Yt5vSU13wzqXT1PBn3tUxBXf8Iuo9.	PT	ACTIVE	2026-12-01 13:03:34.830544+00	2026-12-01 13:03:35.133556+00
37ffc111-5d08-40b8-8a7c-b5bd16cfbd0b	pt19.e06494da@example.invalid	$2a$10$LtAwWGl43YvjDqLXKWIYGeuvJY/HhJI6gw08AOVpcm2NRKUa841Ne	PT	ACTIVE	2026-12-01 13:03:35.316864+00	2026-12-01 13:03:35.60077+00
6bc3e565-7f9b-400f-95be-d6a5a321f6ec	pt20.e06494da@example.invalid	$2a$10$RJfuDKlqe5oXzs.r9Iu8N.QZTKy/If5UZZu64spuNnwp9O4hC7Pmm	PT	ACTIVE	2026-12-01 13:03:35.76083+00	2026-12-01 13:03:36.022334+00
a39263e0-afaf-4bed-b147-c28c9707bc3f	member01.e06494da@example.invalid	$2a$10$.Szs9rGPTO9aDcZMHqjp4e73P6T9I8pR/dLfHmpqjArEmWqcebOiW	MEMBER	ACTIVE	2026-12-01 13:03:36.18669+00	2026-12-01 13:03:36.496418+00
c1668192-eb1c-4081-910f-c886f55c4323	member02.e06494da@example.invalid	$2a$10$Fsuh0jcOmFQc3xeU.sO1YOm7XxZ8FoC2ymldzxWT6JiLJeOW/f4ke	MEMBER	ACTIVE	2026-12-01 13:03:36.750451+00	2026-12-01 13:03:37.007374+00
106f36a1-7df3-4178-9932-ec066ce3572b	member03.e06494da@example.invalid	$2a$10$rp0i0wPkjhRs6owIZhXNiuaHx1MO7cGxoIyrm3KyA/o5donL9pH12	MEMBER	ACTIVE	2026-12-01 13:03:37.242451+00	2026-12-01 13:03:37.516883+00
4eee7ca0-9ca2-42a5-b4f4-3cd71c42bdde	member04.e06494da@example.invalid	$2a$10$a6OOkaEKGO0ZAGe5Wrrbgu51.A6XXql9a18wu2aSH4LGefunosvSq	MEMBER	ACTIVE	2026-12-01 13:03:37.74306+00	2026-12-01 13:03:38.035943+00
80e5c8b7-701c-48d0-8f59-ecbf596779cc	member05.e06494da@example.invalid	$2a$10$eAYBYx/.YMA6zLvyM6amV..FsuFtRHKsn0W26c/AD70I0CYhImzzq	MEMBER	ACTIVE	2026-12-01 13:03:38.243359+00	2026-12-01 13:03:38.504838+00
c1fe9f7c-0128-49c1-b32d-3d76383ec99b	member06.e06494da@example.invalid	$2a$10$yGxvqebfl61MjDlEsEZnV.3qLniebphMwjSTvrfg/jrwd3Lwj2WOm	MEMBER	ACTIVE	2026-12-01 13:03:38.720473+00	2026-12-01 13:03:39.026591+00
1591c5f3-b2ef-4aa4-8e55-8f6f1fcf2a78	member07.e06494da@example.invalid	$2a$10$s7Qs6G9L9L5NVm453CbijePd11V1mpvmvbaJI.X1XdMYj3lPTZnm2	MEMBER	ACTIVE	2026-12-01 13:03:39.251172+00	2026-12-01 13:03:39.5145+00
d895cf6a-d016-4fa6-8ff3-5c5e0d4536be	member08.e06494da@example.invalid	$2a$10$ekDIFQ5sm8eZumQnKZxtae8xayOYMWfqPumi9BNTiF/mhNyEpJYQu	MEMBER	ACTIVE	2026-12-01 13:03:39.719279+00	2026-12-01 13:03:40.000971+00
4c6d356a-fdba-457b-83e3-764eb32b5935	member09.e06494da@example.invalid	$2a$10$ou1Gtwtm4J547DdtRzQ.X.wUxYd9F6naSXzZPldioSXcen3TyPAzW	MEMBER	ACTIVE	2026-12-01 13:03:40.285355+00	2026-12-01 13:03:40.580853+00
fdf1e543-1b64-4cb7-a0ba-14cf7b2ad8d3	member10.e06494da@example.invalid	$2a$10$GxeSKcrZJJwOhqkvfqlcBOjab.ttGFcmUIB9l4Oq8n7gUuxc7Jlbq	MEMBER	ACTIVE	2026-12-01 13:03:40.782991+00	2026-12-01 13:03:41.043644+00
6c3bd18e-d850-4df3-9ecd-f4a534bfbb22	member11.e06494da@example.invalid	$2a$10$L0SGtiIefuj3pE9EP9BtuuoeL9M6Q4zm2TwtxVuVx7jmA8IFczRR6	MEMBER	ACTIVE	2026-12-01 13:03:41.278717+00	2026-12-01 13:03:41.590455+00
d2eb8778-a214-4a76-9c1f-199cbdef030e	member12.e06494da@example.invalid	$2a$10$z8oquusWdnoftFiu3Mk6DOkwtc9hW5gn3ZcDhjqfCWAxtXGiyJ6..	MEMBER	ACTIVE	2026-12-01 13:03:41.796031+00	2026-12-01 13:03:42.069549+00
7e62f07a-337b-4da2-a0b2-fe8f43bb3bcc	member13.e06494da@example.invalid	$2a$10$ZW7u1oWY3RcAo8wgHXONNOkzgBxREO/E4rv8NKggtKosUozI2/9OC	MEMBER	ACTIVE	2026-12-01 13:03:42.282128+00	2026-12-01 13:03:42.634524+00
130d560b-cadf-4edc-ab61-595f0aac7968	member14.e06494da@example.invalid	$2a$10$TSmnBAdv1OcyHFVYkZd5mOMNxjjtkllhbHOy6owkWl2h.ttRK1D9y	MEMBER	ACTIVE	2026-12-01 13:03:42.872274+00	2026-12-01 13:03:43.199942+00
3fe1625b-b7c3-45e7-b741-91c659f25c93	member15.e06494da@example.invalid	$2a$10$XTJ3YOdK.Tmwzx27AG1XJ.Z8v7pExQrJI6lTixhrVxSI8jFTsAuPG	MEMBER	ACTIVE	2026-12-01 13:03:43.399767+00	2026-12-01 13:03:43.687644+00
00aedcf2-a3ec-47df-bc5f-80cbd9df0ad1	member16.e06494da@example.invalid	$2a$10$5jySWHhm1N.FNIa0t2q2j./j1EZ.LetOVvf61oNPad9YIcX6HOyT.	MEMBER	ACTIVE	2026-12-01 13:03:43.922067+00	2026-12-01 13:03:44.219798+00
7d3344e1-f105-4118-af7c-5cb7bb2bc026	member17.e06494da@example.invalid	$2a$10$gVI3fX.EdaggSFIK6pKuUeyRsSoiPp9uBy32EJhQBH5mdSrBZndZW	MEMBER	ACTIVE	2026-12-01 13:03:44.446944+00	2026-12-01 13:03:44.722334+00
5678a885-c9fe-4a7d-8e08-3d0a69536d57	member18.e06494da@example.invalid	$2a$10$OemEgL1AVH5PnSH1aDlf/ee2eIsQCgVlpkzb/Xr36yEJabjfDpvfW	MEMBER	ACTIVE	2026-12-01 13:03:44.942421+00	2026-12-01 13:03:45.243072+00
f0fa5232-755e-4bd1-b921-3ae98b21d23f	member19.e06494da@example.invalid	$2a$10$SScXPg//qaQCk7geMZF7L.BlgrK2Jowlu7e00X.dR7F1JJ.IFHncy	MEMBER	ACTIVE	2026-12-01 13:03:45.458924+00	2026-12-01 13:03:45.720285+00
c5d72af9-2edd-4488-b4a8-f16e1eac7b10	member20.e06494da@example.invalid	$2a$10$dg.0OqBgPNmAm7/5hBE0f.H0oNHi2.rgp/TqyusZ8Z87Ayzaabz16	MEMBER	ACTIVE	2026-12-01 13:03:45.914913+00	2026-12-01 13:03:46.197165+00
81d39f09-00de-47bc-b75e-aa0587fdfa89	member21.e06494da@example.invalid	$2a$10$SZ7.KuRxjNlzLKjcAqOnAecUfbSDChdiTYSCZYByZIKlYSxpp.m5C	MEMBER	ACTIVE	2026-12-01 13:03:46.432322+00	2026-12-01 13:03:46.704753+00
adf7bfb1-fd68-47fa-8a93-29398ba13a39	member22.e06494da@example.invalid	$2a$10$6/bAvuVe1EscO5yTzHLvBevvzxI1Z8HYH0Z/jYlqJFK/lVMsZ8pLy	MEMBER	ACTIVE	2026-12-01 13:03:46.911247+00	2026-12-01 13:03:47.165782+00
eced0e3b-0524-4907-b8fc-1133c8ed3cb4	member23.e06494da@example.invalid	$2a$10$GbuyOFf8GfM/gjBxhFHqHemeY7oaaI70ob/8VVFAVL.ajorxXFTau	MEMBER	ACTIVE	2026-12-01 13:03:47.387173+00	2026-12-01 13:03:47.695438+00
4d32d400-3214-475c-b104-924952dfbde2	member24.e06494da@example.invalid	$2a$10$jDqCOkPICsxA3pSNf9uD/uL8BvLpriaAurfQSxtXu3DxYl/lGRi2u	MEMBER	ACTIVE	2026-12-01 13:03:47.907522+00	2026-12-01 13:03:48.21934+00
b5c4d43d-c700-44bf-9621-7403863ce0f0	member25.e06494da@example.invalid	$2a$10$num3bPxuMWrfCABUGsE05OaZIiMOUmK/LVUTkNmIdh8XN7SiiBhGi	MEMBER	ACTIVE	2026-12-01 13:03:48.422537+00	2026-12-01 13:03:48.718159+00
871c3b76-a257-4628-b760-4a2c3a37e106	member26.e06494da@example.invalid	$2a$10$QWu9sXqf8O0xQZE3wdSTY.LwkDPRgNrP.MDIAkfyHf19k/dUFlrDG	MEMBER	ACTIVE	2026-12-01 13:03:48.942966+00	2026-12-01 13:03:49.228432+00
df1c21c4-a955-445f-a178-e92f3265b8d3	member27.e06494da@example.invalid	$2a$10$zG8MRPYFkE4fv5JhM/4Rce73wFDnez9z2OuMjdqX2QCSOFJ9uqdsO	MEMBER	ACTIVE	2026-12-01 13:03:49.431666+00	2026-12-01 13:03:49.68912+00
ac1b7d0b-099d-485e-895c-894ef25deda4	member28.e06494da@example.invalid	$2a$10$Z/Xhj3C99dalcWXJfbIGUO8xftPJis2dozxWg38o3ZnrfzetmqJCO	MEMBER	ACTIVE	2026-12-01 13:03:49.907566+00	2026-12-01 13:03:50.202786+00
27388da6-7684-4fee-946a-c5f1a31ba4ae	member29.e06494da@example.invalid	$2a$10$gToaehbOj34.0d3Lx8pqIO7NUwZR7eBrupbiyx/GlbpE3azkHDzqO	MEMBER	ACTIVE	2026-12-01 13:03:50.417849+00	2026-12-01 13:03:50.678735+00
d40d58ac-ed7f-4acd-bb90-9af46edca7a2	member30.e06494da@example.invalid	$2a$10$QwxohTaxJn/LF3y3TueOp.x9d3GaJMnVjKIM/9X1navnmDN3dq6Pa	MEMBER	ACTIVE	2026-12-01 13:03:50.879482+00	2026-12-01 13:03:51.16819+00
433a1132-e188-4a54-9891-4dd2b87c4af0	member31.e06494da@example.invalid	$2a$10$8tB3aKt8olZt89ry8aHkEO0KdjoDy7/xCbr46VcPY6ecV8LezQdLC	MEMBER	ACTIVE	2026-12-01 13:03:51.395462+00	2026-12-01 13:03:51.675083+00
3ab09ed0-9116-43da-9e3a-be690d64acd2	member32.e06494da@example.invalid	$2a$10$rU284cMwJoBr21Pj.0M1L.whUlIyIlw7vj/7DoHkuoy1CbiQtbe/a	MEMBER	ACTIVE	2026-12-01 13:03:51.868084+00	2026-12-01 13:03:52.150388+00
15ed2b17-6c00-4581-a6f8-fdf5d5d44cdc	member33.e06494da@example.invalid	$2a$10$34zobWuwd0Ka9/M.Qrg5IegZacBry/7LKV0jOvrBx3DfPhw/ESmSm	MEMBER	ACTIVE	2026-12-01 13:03:52.374806+00	2026-12-01 13:03:52.671856+00
b02eed28-5c9a-4cd9-be6b-d55b5a6b09e1	member34.e06494da@example.invalid	$2a$10$ohmYor6BVwg0Yed5lOS13ec16XCj3Z9Qj/p9MIlFRC0oG2A971xii	MEMBER	ACTIVE	2026-12-01 13:03:52.879956+00	2026-12-01 13:03:53.154777+00
e403dd36-845a-43fb-9eca-e11ac316f7b1	member35.e06494da@example.invalid	$2a$10$l4RdCoAORtxzoP1C0gO3GetymVKoftLR9w87B0ajcUBOlij1SSUfq	MEMBER	ACTIVE	2026-12-01 13:03:53.353395+00	2026-12-01 13:03:53.645006+00
078a758b-2d82-498c-a1f0-0059ad06591b	member36.e06494da@example.invalid	$2a$10$I09HnMjHGHD1PHbGHte7T.KKv2ArHd0kguSRXNZTgieVpQDgfHy46	MEMBER	ACTIVE	2026-12-01 13:03:53.876409+00	2026-12-01 13:03:54.140126+00
2e80e201-a97d-4ff0-96b7-8569407e81cd	member37.e06494da@example.invalid	$2a$10$tU4NMOr6aEcer6yjOQPxgevDfv2klwdlIA8s6zPcqFzT7oe8eykkG	MEMBER	ACTIVE	2026-12-01 13:03:54.339372+00	2026-12-01 13:03:54.602158+00
0045dd40-af1c-4b8d-9e56-af124cd85894	member38.e06494da@example.invalid	$2a$10$dE5RuC2f6otG5csl5SsWHu6i06.oYBB6BSc4qT5wr7sazZIPrU2oq	MEMBER	ACTIVE	2026-12-01 13:03:54.831406+00	2026-12-01 13:03:55.132771+00
ec35fca8-1815-42a8-adfd-fbd84f3c16ef	member39.e06494da@example.invalid	$2a$10$UeMF/nk5M.SF/VMi1vCFDuGVjNp3QWpZJ/j8BIp3o/TGVY.EGmCO2	MEMBER	ACTIVE	2026-12-01 13:03:55.341398+00	2026-12-01 13:03:55.602616+00
f13bb975-613f-4bfb-ad6b-ea7eb905fdb9	member40.e06494da@example.invalid	$2a$10$deH2kCiowqgeKtCvmlHqYOvn.hTb8toHnBf9y2K72JKB1WG0kkyXC	MEMBER	ACTIVE	2026-12-01 13:03:55.818307+00	2026-12-01 13:03:56.128138+00
82a9da4e-0a9b-4afc-8c64-7fe6e20f0222	member41.e06494da@example.invalid	$2a$10$SyJXJZLcAxfKKZR0rz8q2.YTgKoXIPn4.UFINavItSL6jYm4MMcCa	MEMBER	ACTIVE	2026-12-01 13:03:56.357822+00	2026-12-01 13:03:56.618895+00
26a3343d-feff-418c-93be-f406ad27bad3	member42.e06494da@example.invalid	$2a$10$jzRYClswPq6eZbRlcQYfZuRXozCQtcDJXlVTIWa7frwBH3Q3osdia	MEMBER	ACTIVE	2026-12-01 13:03:56.819912+00	2026-12-01 13:03:57.08092+00
19786b5d-a774-487d-bce4-955ecb0a427c	member43.e06494da@example.invalid	$2a$10$YRanSY4x/1mJrgF..6zx4.MjJdza0d4BJF23n5OOBhg4Yl/sabPzO	MEMBER	ACTIVE	2026-12-01 13:03:57.310272+00	2026-12-01 13:03:57.610766+00
88b5aa1e-21e7-49a1-81c1-72129ca06914	member44.e06494da@example.invalid	$2a$10$pUWN8/1/fCiXJBsOhpFPvue5S2fISXAcoLE2wY4Bz7xCu6t4.HU9u	MEMBER	ACTIVE	2026-12-01 13:03:57.818352+00	2026-12-01 13:03:58.09225+00
c67e22a2-69b8-45ee-b987-af0bf3f7cc5c	member45.e06494da@example.invalid	$2a$10$QU4JI4Y/LYIvmgKmGMI5cObDH047nk7c3GEEZ.WJjvKrcks4xZ/eG	MEMBER	ACTIVE	2026-12-01 13:03:58.30229+00	2026-12-01 13:03:58.597352+00
4ab4c007-d3e2-4266-a462-ea4c99b19df8	member46.e06494da@example.invalid	$2a$10$zzPp9ezyOlRJE9bMdxDrIu/2HIRLdBmuYqf8V0rwSoI.QJcFaMVrK	MEMBER	ACTIVE	2026-12-01 13:03:58.856744+00	2026-12-01 13:03:59.122965+00
85c8b844-5bef-49f7-b5fd-322ea70ffbef	member47.e06494da@example.invalid	$2a$10$3/NI1p/NBjD9xuatOV8KXeBpl3PfujIka5SB7o0d8K5rwBKkeq5Z6	MEMBER	ACTIVE	2026-12-01 13:03:59.317388+00	2026-12-01 13:03:59.579333+00
10308e23-dc8d-4362-b4a3-9eeb50a77751	member48.e06494da@example.invalid	$2a$10$GHE6COwbcYDvDiNJgEQlR.wa9.33ozjUoZc4p532bwV2n5wqLgihG	MEMBER	ACTIVE	2026-12-01 13:03:59.803758+00	2026-12-01 13:04:00.106589+00
89d006ac-7539-409a-ade3-0cbab45de065	member49.e06494da@example.invalid	$2a$10$EccJ.wNTPkpqIeh2y11FNOJ.PaN1SHpyGuT15LQCiPbW33ocSJOfi	MEMBER	ACTIVE	2026-12-01 13:04:00.302505+00	2026-12-01 13:04:00.564314+00
83aed336-9799-46de-b948-1b0f8ad48367	member50.e06494da@example.invalid	$2a$10$Gox4lAAOMsJ6uQKaQD3wvOwDXhTxkpHInrkTHHGDWoELz3nCTDTAC	MEMBER	ACTIVE	2026-12-01 13:04:00.757451+00	2026-12-01 13:04:01.057944+00
\.


--
-- Data for Name: workout_completions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.workout_completions (id, item_id, member_id, status, completed_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: workout_plan_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.workout_plan_items (id, workout_plan_id, exercise_name, instructions, sort_order) FROM stdin;
\.


--
-- Data for Name: workout_plans; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.workout_plans (id, pt_id, member_id, title, status, created_at, updated_at) FROM stdin;
\.


--
-- Name: attendance_records attendance_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_pkey PRIMARY KEY (id);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: availability_slots availability_slots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT availability_slots_pkey PRIMARY KEY (id);


--
-- Name: booking_policy booking_policy_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_policy
    ADD CONSTRAINT booking_policy_pkey PRIMARY KEY (id);


--
-- Name: bookings bookings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_pkey PRIMARY KEY (id);


--
-- Name: checkin_requests checkin_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_requests
    ADD CONSTRAINT checkin_requests_pkey PRIMARY KEY (request_id);


--
-- Name: bookings ex_booking_member_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT ex_booking_member_no_overlap EXCLUDE USING gist (member_id WITH =, tstzrange(start_at, end_at) WITH &&) WHERE (((status)::text = 'CONFIRMED'::text));


--
-- Name: bookings ex_booking_pt_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT ex_booking_pt_no_overlap EXCLUDE USING gist (pt_id WITH =, tstzrange(start_at, end_at) WITH &&) WHERE (((status)::text = 'CONFIRMED'::text));


--
-- Name: availability_slots ex_slot_pt_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT ex_slot_pt_no_overlap EXCLUDE USING gist (pt_id WITH =, tstzrange(start_at, end_at) WITH &&) WHERE (((status)::text <> 'DISABLED'::text));


--
-- Name: face_enrollments face_enrollments_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: face_enrollments face_enrollments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_pkey PRIMARY KEY (id);


--
-- Name: face_enrollments face_enrollments_proposed_profile_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_proposed_profile_id_key UNIQUE (proposed_profile_id);


--
-- Name: face_enrollments face_enrollments_template_ref_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_template_ref_key UNIQUE (template_ref);


--
-- Name: face_gallery_cleanup face_gallery_cleanup_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_gallery_cleanup
    ADD CONSTRAINT face_gallery_cleanup_pkey PRIMARY KEY (id);


--
-- Name: face_gallery_cleanup face_gallery_cleanup_template_ref_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_gallery_cleanup
    ADD CONSTRAINT face_gallery_cleanup_template_ref_key UNIQUE (template_ref);


--
-- Name: face_revocations face_revocations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_revocations
    ADD CONSTRAINT face_revocations_pkey PRIMARY KEY (idempotency_key);


--
-- Name: facial_profiles facial_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facial_profiles
    ADD CONSTRAINT facial_profiles_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: member_account_activation member_account_activation_grant_digest_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_account_activation
    ADD CONSTRAINT member_account_activation_grant_digest_key UNIQUE (grant_digest);


--
-- Name: member_account_activation member_account_activation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_account_activation
    ADD CONSTRAINT member_account_activation_pkey PRIMARY KEY (user_id);


--
-- Name: members members_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_pkey PRIMARY KEY (id);


--
-- Name: membership_initial_activations membership_initial_activations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT membership_initial_activations_pkey PRIMARY KEY (id);


--
-- Name: membership_paid_periods membership_paid_periods_membership_id_daterange_excl; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_membership_id_daterange_excl EXCLUDE USING gist (membership_id WITH =, daterange(start_date, end_date, '[]'::text) WITH &&);


--
-- Name: membership_paid_periods membership_paid_periods_payment_transaction_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_payment_transaction_id_key UNIQUE (payment_transaction_id);


--
-- Name: membership_paid_periods membership_paid_periods_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_pkey PRIMARY KEY (id);


--
-- Name: membership_plans membership_plans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_plans
    ADD CONSTRAINT membership_plans_pkey PRIMARY KEY (id);


--
-- Name: memberships memberships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.memberships
    ADD CONSTRAINT memberships_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: payment_transactions payment_transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT payment_transactions_pkey PRIMARY KEY (id);


--
-- Name: personal_trainers personal_trainers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.personal_trainers
    ADD CONSTRAINT personal_trainers_pkey PRIMARY KEY (id);


--
-- Name: pt_account_activation pt_account_activation_grant_digest_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pt_account_activation
    ADD CONSTRAINT pt_account_activation_grant_digest_key UNIQUE (grant_digest);


--
-- Name: pt_account_activation pt_account_activation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pt_account_activation
    ADD CONSTRAINT pt_account_activation_pkey PRIMARY KEY (user_id);


--
-- Name: renewal_payment_events renewal_payment_events_event_key_request_fingerprint_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_events
    ADD CONSTRAINT renewal_payment_events_event_key_request_fingerprint_key UNIQUE (event_key, request_fingerprint);


--
-- Name: renewal_payment_events renewal_payment_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_events
    ADD CONSTRAINT renewal_payment_events_pkey PRIMARY KEY (id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_applied_period_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_applied_period_id_key UNIQUE (applied_period_id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_pkey PRIMARY KEY (payment_id);


--
-- Name: renewal_result_keys renewal_result_keys_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_result_keys
    ADD CONSTRAINT renewal_result_keys_pkey PRIMARY KEY (event_key);


--
-- Name: attendance_records uq_attendance_dedupe; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT uq_attendance_dedupe UNIQUE (dedupe_key);


--
-- Name: workout_completions uq_completion_item_member; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_completions
    ADD CONSTRAINT uq_completion_item_member UNIQUE (item_id, member_id);


--
-- Name: membership_initial_activations uq_m03_idempotency; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT uq_m03_idempotency UNIQUE (idempotency_key);


--
-- Name: membership_initial_activations uq_m03_initial_member; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT uq_m03_initial_member UNIQUE (member_id);


--
-- Name: membership_initial_activations uq_m03_initial_membership; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT uq_m03_initial_membership UNIQUE (membership_id);


--
-- Name: membership_initial_activations uq_m03_initial_payment; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT uq_m03_initial_payment UNIQUE (payment_transaction_id);


--
-- Name: memberships uq_m03_membership_identity; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.memberships
    ADD CONSTRAINT uq_m03_membership_identity UNIQUE (id, member_id);


--
-- Name: payment_transactions uq_m03_payment_identity; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT uq_m03_payment_identity UNIQUE (id, member_id, membership_id);


--
-- Name: membership_initial_activations uq_m03_receipt_ref; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT uq_m03_receipt_ref UNIQUE (receipt_key);


--
-- Name: members uq_members_user; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT uq_members_user UNIQUE (user_id);


--
-- Name: payment_transactions uq_payment_provider_ref; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT uq_payment_provider_ref UNIQUE (provider_ref);


--
-- Name: personal_trainers uq_pt_user; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.personal_trainers
    ADD CONSTRAINT uq_pt_user UNIQUE (user_id);


--
-- Name: availability_slots uq_slot_identity; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT uq_slot_identity UNIQUE (id, pt_id, start_at, end_at);


--
-- Name: users uq_users_id_role; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT uq_users_id_role UNIQUE (id, role);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: workout_completions workout_completions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_completions
    ADD CONSTRAINT workout_completions_pkey PRIMARY KEY (id);


--
-- Name: workout_plan_items workout_plan_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_plan_items
    ADD CONSTRAINT workout_plan_items_pkey PRIMARY KEY (id);


--
-- Name: workout_plans workout_plans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_plans
    ADD CONSTRAINT workout_plans_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_attendance_member_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_attendance_member_time ON public.attendance_records USING btree (member_id, checked_in_at DESC);


--
-- Name: idx_audit_actor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_actor ON public.audit_logs USING btree (actor_user_id, created_at);


--
-- Name: idx_audit_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_created ON public.audit_logs USING btree (created_at);


--
-- Name: idx_audit_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_entity ON public.audit_logs USING btree (entity_type, entity_id);


--
-- Name: idx_booking_member_start; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_booking_member_start ON public.bookings USING btree (member_id, start_at, status);


--
-- Name: idx_booking_pt_start; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_booking_pt_start ON public.bookings USING btree (pt_id, start_at, status);


--
-- Name: idx_booking_slot; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_booking_slot ON public.bookings USING btree (slot_id);


--
-- Name: idx_checkin_member_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_checkin_member_time ON public.checkin_requests USING btree (member_id, checked_at);


--
-- Name: idx_completion_member; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_completion_member ON public.workout_completions USING btree (member_id);


--
-- Name: idx_facial_member; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_facial_member ON public.facial_profiles USING btree (member_id);


--
-- Name: idx_m03_confirming_admin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_m03_confirming_admin ON public.membership_initial_activations USING btree (confirmed_by_user_id, confirmed_at);


--
-- Name: idx_members_phone; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_members_phone ON public.members USING btree (phone);


--
-- Name: idx_memberships_member_status_expiry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_memberships_member_status_expiry ON public.memberships USING btree (member_id, status, expiry_date);


--
-- Name: idx_memberships_plan; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_memberships_plan ON public.memberships USING btree (plan_id);


--
-- Name: idx_notifications_user_read_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_user_read_created ON public.notifications USING btree (user_id, read_at, created_at);


--
-- Name: idx_paid_periods_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_paid_periods_owner ON public.membership_paid_periods USING btree (member_id, membership_id, start_date);


--
-- Name: idx_payment_member_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_member_created ON public.payment_transactions USING btree (member_id, created_at);


--
-- Name: idx_payment_membership; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_membership ON public.payment_transactions USING btree (membership_id);


--
-- Name: idx_payment_plan; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_plan ON public.payment_transactions USING btree (plan_id);


--
-- Name: idx_renewal_events_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_renewal_events_payment ON public.renewal_payment_events USING btree (payment_id, checked_at, id);


--
-- Name: idx_renewal_quote_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_renewal_quote_owner ON public.renewal_payment_quotes USING btree (member_id, created_at, payment_id);


--
-- Name: idx_slot_pt_start_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_slot_pt_start_status ON public.availability_slots USING btree (pt_id, start_at, status);


--
-- Name: idx_users_role_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_role_status ON public.users USING btree (role, status);


--
-- Name: idx_workout_items_plan_sort; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workout_items_plan_sort ON public.workout_plan_items USING btree (workout_plan_id, sort_order);


--
-- Name: idx_workout_plans_member_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workout_plans_member_status ON public.workout_plans USING btree (member_id, status);


--
-- Name: idx_workout_plans_pt_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_workout_plans_pt_created ON public.workout_plans USING btree (pt_id, created_at);


--
-- Name: uq_attendance_id_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_attendance_id_owner ON public.attendance_records USING btree (id, member_id);


--
-- Name: uq_booking_policy_single_active; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_booking_policy_single_active ON public.booking_policy USING btree (active) WHERE active;


--
-- Name: uq_booking_slot_confirmed; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_booking_slot_confirmed ON public.bookings USING btree (slot_id) WHERE ((status)::text = 'CONFIRMED'::text);


--
-- Name: uq_checkin_created_attendance; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_checkin_created_attendance ON public.checkin_requests USING btree (attendance_id) WHERE attendance_created;


--
-- Name: uq_face_pending_member; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_face_pending_member ON public.face_enrollments USING btree (member_id) WHERE ((status)::text = 'PENDING'::text);


--
-- Name: uq_facial_active_per_member; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_facial_active_per_member ON public.facial_profiles USING btree (member_id) WHERE ((status)::text = 'ACTIVE'::text);


--
-- Name: uq_facial_id_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_facial_id_owner ON public.facial_profiles USING btree (id, member_id);


--
-- Name: uq_membership_one_current_per_member; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_membership_one_current_per_member ON public.memberships USING btree (member_id) WHERE ((status)::text <> 'CANCELLED'::text);


--
-- Name: uq_users_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_users_email ON public.users USING btree (lower((email)::text));


--
-- Name: bookings trg_booking_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_booking_updated_at BEFORE UPDATE ON public.bookings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: workout_completions trg_completions_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_completions_updated_at BEFORE UPDATE ON public.workout_completions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: members trg_members_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_members_updated_at BEFORE UPDATE ON public.members FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: memberships trg_memberships_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_memberships_updated_at BEFORE UPDATE ON public.memberships FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: payment_transactions trg_payment_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_payment_updated_at BEFORE UPDATE ON public.payment_transactions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: membership_plans trg_plans_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_plans_updated_at BEFORE UPDATE ON public.membership_plans FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: booking_policy trg_policy_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_policy_updated_at BEFORE UPDATE ON public.booking_policy FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: personal_trainers trg_pt_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_pt_updated_at BEFORE UPDATE ON public.personal_trainers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: availability_slots trg_slot_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_slot_updated_at BEFORE UPDATE ON public.availability_slots FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: users trg_users_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: workout_plans trg_workout_plans_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_workout_plans_updated_at BEFORE UPDATE ON public.workout_plans FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: attendance_records attendance_records_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: audit_logs audit_logs_actor_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_actor_user_id_fkey FOREIGN KEY (actor_user_id) REFERENCES public.users(id);


--
-- Name: availability_slots availability_slots_pt_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.availability_slots
    ADD CONSTRAINT availability_slots_pt_id_fkey FOREIGN KEY (pt_id) REFERENCES public.personal_trainers(id);


--
-- Name: booking_policy booking_policy_updated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.booking_policy
    ADD CONSTRAINT booking_policy_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES public.users(id);


--
-- Name: bookings bookings_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: bookings bookings_pt_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT bookings_pt_id_fkey FOREIGN KEY (pt_id) REFERENCES public.personal_trainers(id);


--
-- Name: checkin_requests checkin_requests_attendance_id_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_requests
    ADD CONSTRAINT checkin_requests_attendance_id_member_id_fkey FOREIGN KEY (attendance_id, member_id) REFERENCES public.attendance_records(id, member_id);


--
-- Name: checkin_requests checkin_requests_facial_profile_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_requests
    ADD CONSTRAINT checkin_requests_facial_profile_id_fkey FOREIGN KEY (facial_profile_id) REFERENCES public.facial_profiles(id);


--
-- Name: checkin_requests checkin_requests_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_requests
    ADD CONSTRAINT checkin_requests_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: face_enrollments face_enrollments_activated_profile_id_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_activated_profile_id_member_id_fkey FOREIGN KEY (activated_profile_id, member_id) REFERENCES public.facial_profiles(id, member_id);


--
-- Name: face_enrollments face_enrollments_finalized_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_finalized_by_fkey FOREIGN KEY (finalized_by) REFERENCES public.users(id);


--
-- Name: face_enrollments face_enrollments_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: face_enrollments face_enrollments_previous_profile_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_previous_profile_id_fkey FOREIGN KEY (previous_profile_id) REFERENCES public.facial_profiles(id);


--
-- Name: face_enrollments face_enrollments_started_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_enrollments
    ADD CONSTRAINT face_enrollments_started_by_fkey FOREIGN KEY (started_by) REFERENCES public.users(id);


--
-- Name: face_gallery_cleanup face_gallery_cleanup_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_gallery_cleanup
    ADD CONSTRAINT face_gallery_cleanup_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: face_revocations face_revocations_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_revocations
    ADD CONSTRAINT face_revocations_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: face_revocations face_revocations_profile_id_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_revocations
    ADD CONSTRAINT face_revocations_profile_id_member_id_fkey FOREIGN KEY (profile_id, member_id) REFERENCES public.facial_profiles(id, member_id);


--
-- Name: face_revocations face_revocations_revoked_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.face_revocations
    ADD CONSTRAINT face_revocations_revoked_by_fkey FOREIGN KEY (revoked_by) REFERENCES public.users(id);


--
-- Name: facial_profiles facial_profiles_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facial_profiles
    ADD CONSTRAINT facial_profiles_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: bookings fk_booking_slot; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bookings
    ADD CONSTRAINT fk_booking_slot FOREIGN KEY (slot_id, pt_id, start_at, end_at) REFERENCES public.availability_slots(id, pt_id, start_at, end_at);


--
-- Name: membership_initial_activations fk_m03_membership_owner; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT fk_m03_membership_owner FOREIGN KEY (membership_id, member_id) REFERENCES public.memberships(id, member_id);


--
-- Name: membership_initial_activations fk_m03_payment_owner; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT fk_m03_payment_owner FOREIGN KEY (payment_transaction_id, member_id, membership_id) REFERENCES public.payment_transactions(id, member_id, membership_id);


--
-- Name: member_account_activation fk_member_activation_role; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_account_activation
    ADD CONSTRAINT fk_member_activation_role FOREIGN KEY (user_id, user_role) REFERENCES public.users(id, role);


--
-- Name: members fk_members_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT fk_members_user FOREIGN KEY (user_id, user_role) REFERENCES public.users(id, role);


--
-- Name: pt_account_activation fk_pt_activation_role; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pt_account_activation
    ADD CONSTRAINT fk_pt_activation_role FOREIGN KEY (user_id, user_role) REFERENCES public.users(id, role);


--
-- Name: personal_trainers fk_pt_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.personal_trainers
    ADD CONSTRAINT fk_pt_user FOREIGN KEY (user_id, user_role) REFERENCES public.users(id, role);


--
-- Name: membership_initial_activations membership_initial_activations_confirmed_by_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT membership_initial_activations_confirmed_by_user_id_fkey FOREIGN KEY (confirmed_by_user_id) REFERENCES public.users(id);


--
-- Name: membership_initial_activations membership_initial_activations_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_initial_activations
    ADD CONSTRAINT membership_initial_activations_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: membership_paid_periods membership_paid_periods_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: membership_paid_periods membership_paid_periods_membership_id_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_membership_id_member_id_fkey FOREIGN KEY (membership_id, member_id) REFERENCES public.memberships(id, member_id);


--
-- Name: membership_paid_periods membership_paid_periods_payment_transaction_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_payment_transaction_id_fkey FOREIGN KEY (payment_transaction_id) REFERENCES public.payment_transactions(id);


--
-- Name: membership_paid_periods membership_paid_periods_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.membership_paid_periods
    ADD CONSTRAINT membership_paid_periods_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.membership_plans(id);


--
-- Name: memberships memberships_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.memberships
    ADD CONSTRAINT memberships_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: memberships memberships_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.memberships
    ADD CONSTRAINT memberships_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.membership_plans(id);


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: payment_transactions payment_transactions_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT payment_transactions_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: payment_transactions payment_transactions_membership_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT payment_transactions_membership_id_fkey FOREIGN KEY (membership_id) REFERENCES public.memberships(id);


--
-- Name: payment_transactions payment_transactions_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_transactions
    ADD CONSTRAINT payment_transactions_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.membership_plans(id);


--
-- Name: renewal_payment_events renewal_payment_events_actor_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_events
    ADD CONSTRAINT renewal_payment_events_actor_user_id_fkey FOREIGN KEY (actor_user_id) REFERENCES public.users(id);


--
-- Name: renewal_payment_events renewal_payment_events_event_key_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_events
    ADD CONSTRAINT renewal_payment_events_event_key_fkey FOREIGN KEY (event_key) REFERENCES public.renewal_result_keys(event_key);


--
-- Name: renewal_payment_events renewal_payment_events_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_events
    ADD CONSTRAINT renewal_payment_events_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.renewal_payment_quotes(payment_id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_applied_period_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_applied_period_id_fkey FOREIGN KEY (applied_period_id) REFERENCES public.membership_paid_periods(id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_membership_id_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_membership_id_member_id_fkey FOREIGN KEY (membership_id, member_id) REFERENCES public.memberships(id, member_id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.payment_transactions(id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_payment_id_member_id_membership_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_payment_id_member_id_membership_id_fkey FOREIGN KEY (payment_id, member_id, membership_id) REFERENCES public.payment_transactions(id, member_id, membership_id);


--
-- Name: renewal_payment_quotes renewal_payment_quotes_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_payment_quotes
    ADD CONSTRAINT renewal_payment_quotes_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES public.membership_plans(id);


--
-- Name: renewal_result_keys renewal_result_keys_payment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.renewal_result_keys
    ADD CONSTRAINT renewal_result_keys_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES public.renewal_payment_quotes(payment_id);


--
-- Name: workout_completions workout_completions_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_completions
    ADD CONSTRAINT workout_completions_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.workout_plan_items(id) ON DELETE CASCADE;


--
-- Name: workout_completions workout_completions_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_completions
    ADD CONSTRAINT workout_completions_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: workout_plan_items workout_plan_items_workout_plan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_plan_items
    ADD CONSTRAINT workout_plan_items_workout_plan_id_fkey FOREIGN KEY (workout_plan_id) REFERENCES public.workout_plans(id) ON DELETE CASCADE;


--
-- Name: workout_plans workout_plans_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_plans
    ADD CONSTRAINT workout_plans_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id);


--
-- Name: workout_plans workout_plans_pt_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workout_plans
    ADD CONSTRAINT workout_plans_pt_id_fkey FOREIGN KEY (pt_id) REFERENCES public.personal_trainers(id);


--
-- PostgreSQL database dump complete
--

\unrestrict ZaUdKf29zGZVUi4gVTZ2Oz68al5xeayTWTMZDWi661XIrEi8kuACZVNZ4sDLgAo

