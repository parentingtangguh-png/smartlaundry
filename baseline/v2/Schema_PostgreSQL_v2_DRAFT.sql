-- Laundry Manager v2.0 — DDL CANDIDATE only. NOT EXECUTED.

-- Target PostgreSQL/Supabase staging; requires role and auth integration review.

-- Does NOT implement aggregate guards, posted-ledger immutability, command procedures or operational RLS grants.

-- Default deny intentionally prevents application use. Never apply to production as-is.

BEGIN;

CREATE SCHEMA app_private;

REVOKE ALL ON SCHEMA app_private FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA app_private REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA app_private REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE app_private.businesses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  address text NOT NULL,
  timezone text NOT NULL,
  currency text NOT NULL,
  status text NOT NULL,
  bootstrap_client_id uuid NOT NULL,
  bootstrap_actor_id uuid NOT NULL,
  UNIQUE (bootstrap_actor_id,bootstrap_client_id),
  CHECK (currency='IDR'),
  CHECK (status IN ('ACTIVE','SUSPENDED','CLOSED'))
);

ALTER TABLE app_private.businesses ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.businesses FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.businesses IS 'currency IDR immutable; status ACTIVE/SUSPENDED/CLOSED';

CREATE TABLE app_private.profiles (
  id uuid PRIMARY KEY,
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  phone text,
  verified_at timestamptz
);

ALTER TABLE app_private.profiles ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.profiles FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.profiles IS 'id references auth.users in deployment';

CREATE TABLE app_private.platform_admins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  status text NOT NULL,
  mfa_required boolean NOT NULL,
  UNIQUE (user_id)
);

ALTER TABLE app_private.platform_admins ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.platform_admins FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.platform_admins IS 'separate platform principal';

CREATE TABLE app_private.policy_consents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  policy_version text NOT NULL,
  purpose text NOT NULL,
  granted boolean NOT NULL,
  accepted_at timestamptz NOT NULL,
  UNIQUE (user_id,policy_version,purpose)
);

ALTER TABLE app_private.policy_consents ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.policy_consents FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.policy_consents IS 'append only';

CREATE TABLE app_private.session_registry (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  auth_session_id uuid NOT NULL,
  aal text NOT NULL,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  device_label text NOT NULL,
  UNIQUE (auth_session_id)
);

ALTER TABLE app_private.session_registry ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.session_registry FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.session_registry IS 'check live every request';

CREATE TABLE app_private.mfa_recovery_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  code_hash text NOT NULL,
  used_at timestamptz,
  expires_at timestamptz NOT NULL,
  UNIQUE (code_hash)
);

ALTER TABLE app_private.mfa_recovery_codes ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.mfa_recovery_codes FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.mfa_recovery_codes IS 'one-time';

CREATE TABLE app_private.plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  active boolean NOT NULL,
  monthly_price bigint NOT NULL CHECK (monthly_price>=0 AND monthly_price<=1000000000000),
  UNIQUE (name)
);

ALTER TABLE app_private.plans ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.plans FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.plans IS 'global catalogue';

CREATE TABLE app_private.plan_entitlements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  plan_id uuid NOT NULL,
  feature text NOT NULL,
  limit_value bigint NOT NULL,
  UNIQUE (plan_id,feature)
);

ALTER TABLE app_private.plan_entitlements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.plan_entitlements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.plan_entitlements IS 'server gate';

CREATE TABLE app_private.help_articles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  slug text NOT NULL,
  locale text NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  published boolean NOT NULL,
  UNIQUE (slug,locale)
);

ALTER TABLE app_private.help_articles ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.help_articles FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.help_articles IS 'global read only published';

CREATE TABLE app_private.business_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  status text NOT NULL,
  joined_at timestamptz NOT NULL,
  UNIQUE (business_id,user_id)
);

ALTER TABLE app_private.business_members ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.business_members FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.business_members IS 'last owner invariant';

CREATE TABLE app_private.roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  scope text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.roles ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.roles FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.roles IS 'OWNER cannot delegate platform';

CREATE TABLE app_private.member_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  member_id uuid NOT NULL,
  role_id uuid NOT NULL,
  UNIQUE (business_id,member_id,role_id)
);

ALTER TABLE app_private.member_roles ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.member_roles FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.member_roles IS 'tenant composite FK';

CREATE TABLE app_private.member_outlets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  member_id uuid NOT NULL,
  outlet_id uuid NOT NULL,
  UNIQUE (business_id,member_id,outlet_id)
);

ALTER TABLE app_private.member_outlets ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.member_outlets FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.member_outlets IS 'tenant composite FK';

CREATE TABLE app_private.permissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  code text NOT NULL,
  description text NOT NULL,
  UNIQUE (code)
);

ALTER TABLE app_private.permissions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.permissions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.permissions IS 'global action registry';

CREATE TABLE app_private.role_permissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  role_id uuid NOT NULL,
  permission_id uuid NOT NULL,
  UNIQUE (business_id,role_id,permission_id)
);

ALTER TABLE app_private.role_permissions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.role_permissions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.role_permissions IS 'only delegated subset';

CREATE TABLE app_private.invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  email text NOT NULL,
  role_id uuid NOT NULL,
  outlet_ids jsonb NOT NULL,
  token_hash text NOT NULL,
  status text NOT NULL,
  expires_at timestamptz NOT NULL,
  accepted_by uuid,
  UNIQUE (business_id,token_hash)
);

ALTER TABLE app_private.invitations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.invitations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.invitations IS 'token rotation; verify matching email';

CREATE TABLE app_private.business_setting_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  key text NOT NULL,
  value jsonb NOT NULL,
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,key,effective_at)
);

ALTER TABLE app_private.business_setting_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.business_setting_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.business_setting_versions IS 'typed version and history';

CREATE TABLE app_private.outlets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  code text NOT NULL,
  name text NOT NULL,
  type text NOT NULL,
  address text NOT NULL,
  workshop_id uuid,
  status text NOT NULL,
  UNIQUE (business_id,code)
);

ALTER TABLE app_private.outlets ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.outlets FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.outlets IS 'workshop only; no chain';

CREATE TABLE app_private.outlet_calendars (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  effective_at timestamptz NOT NULL,
  weekly_hours jsonb NOT NULL,
  UNIQUE (business_id,outlet_id,effective_at)
);

ALTER TABLE app_private.outlet_calendars ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.outlet_calendars FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.outlet_calendars IS 'versioned calendar';

CREATE TABLE app_private.outlet_calendar_exceptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  calendar_id uuid NOT NULL,
  date date NOT NULL,
  closed boolean NOT NULL,
  hours jsonb,
  UNIQUE (business_id,calendar_id,date)
);

ALTER TABLE app_private.outlet_calendar_exceptions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.outlet_calendar_exceptions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.outlet_calendar_exceptions IS 'valid hours';

CREATE TABLE app_private.service_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.service_categories ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.service_categories FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.service_categories IS 'archive';

CREATE TABLE app_private.services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  category_id uuid NOT NULL,
  name text NOT NULL,
  unit text NOT NULL,
  duration_min bigint NOT NULL,
  min_qty numeric(12,3) NOT NULL CHECK (min_qty>=0),
  active boolean NOT NULL,
  UNIQUE (business_id,category_id,name),
  CHECK (duration_min>0),
  CHECK (min_qty>0),
  CHECK (unit IN ('KG','PCS','PAIR'))
);

ALTER TABLE app_private.services ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.services FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.services IS 'KG/PCS/PAIR; positive duration/min';

CREATE TABLE app_private.service_stage_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  service_id uuid NOT NULL,
  effective_at timestamptz NOT NULL,
  qc_checklist jsonb NOT NULL,
  UNIQUE (business_id,service_id,effective_at)
);

ALTER TABLE app_private.service_stage_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.service_stage_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.service_stage_versions IS 'immutable version';

CREATE TABLE app_private.service_stages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  stage_version_id uuid NOT NULL,
  stage text NOT NULL,
  seq bigint NOT NULL,
  UNIQUE (business_id,stage_version_id,seq)
);

ALTER TABLE app_private.service_stages ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.service_stages FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.service_stages IS 'positive seq; no cyclic transition';

CREATE TABLE app_private.service_prices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  service_id uuid NOT NULL,
  outlet_id uuid,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  effective_from timestamptz NOT NULL,
  effective_to timestamptz,
  rounding_step numeric(12,3) CHECK (rounding_step>=0),
  CHECK (effective_to IS NULL OR effective_to>effective_from),
  CHECK (rounding_step IS NULL OR rounding_step>0)
);

ALTER TABLE app_private.service_prices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.service_prices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.service_prices IS 'exclude interval overlap (including null outlet)';

CREATE TABLE app_private.perfumes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.perfumes ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.perfumes FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.perfumes IS 'archive';

CREATE TABLE app_private.racks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  code text NOT NULL,
  capacity bigint NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,outlet_id,code),
  CHECK (capacity>0)
);

ALTER TABLE app_private.racks ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.racks FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.racks IS 'positive capacity; occupancy guard';

CREATE TABLE app_private.customers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  phone text,
  address text,
  status text NOT NULL
);

ALTER TABLE app_private.customers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customers IS 'phone indexed; shared allowed explicit reason';

CREATE TABLE app_private.customer_tags (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.customer_tags ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customer_tags FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customer_tags IS 'unique tenant tag';

CREATE TABLE app_private.customer_tag_links (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  tag_id uuid NOT NULL,
  UNIQUE (business_id,customer_id,tag_id)
);

ALTER TABLE app_private.customer_tag_links ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customer_tag_links FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customer_tag_links IS 'junction';

CREATE TABLE app_private.customer_preferences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  preferences jsonb NOT NULL,
  UNIQUE (business_id,customer_id)
);

ALTER TABLE app_private.customer_preferences ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customer_preferences FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customer_preferences IS 'allowlisted keys';

CREATE TABLE app_private.consent_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  channel text NOT NULL,
  purpose text NOT NULL,
  policy_version text NOT NULL,
  granted boolean NOT NULL,
  event_at timestamptz NOT NULL,
  evidence_file_id uuid
);

ALTER TABLE app_private.consent_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.consent_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.consent_events IS 'append only; current latest event';

CREATE TABLE app_private.customer_aliases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  source_id uuid NOT NULL,
  target_id uuid NOT NULL,
  reason text NOT NULL,
  UNIQUE (business_id,source_id),
  CHECK (source_id<>target_id)
);

ALTER TABLE app_private.customer_aliases ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customer_aliases FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customer_aliases IS 'no cycles, no financial merge active';

CREATE TABLE app_private.quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  customer_id uuid,
  items_snapshot jsonb NOT NULL,
  rule_snapshot jsonb NOT NULL,
  total bigint NOT NULL CHECK (total>=0 AND total<=1000000000000),
  expires_at timestamptz NOT NULL,
  consumed_at timestamptz,
  payload_hash text NOT NULL,
  price_version_hash text NOT NULL,
  CHECK (expires_at>created_at)
);

ALTER TABLE app_private.quotes ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.quotes FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.quotes IS 'immutable pricing; consume once';

CREATE TABLE app_private.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  release_outlet_id uuid NOT NULL,
  customer_id uuid,
  quote_id uuid NOT NULL,
  client_order_id uuid NOT NULL,
  payload_hash text NOT NULL,
  number text NOT NULL,
  status text NOT NULL,
  subtotal bigint NOT NULL CHECK (subtotal>=0 AND subtotal<=1000000000000),
  discount bigint NOT NULL CHECK (discount>=0 AND discount<=1000000000000),
  tax bigint NOT NULL CHECK (tax>=0 AND tax<=1000000000000),
  delivery_fee bigint NOT NULL CHECK (delivery_fee>=0 AND delivery_fee<=1000000000000),
  total bigint NOT NULL CHECK (total>=0 AND total<=1000000000000),
  notes text,
  due_at timestamptz NOT NULL,
  original_due_at timestamptz NOT NULL,
  business_date date NOT NULL,
  timezone text NOT NULL,
  rule_snapshot jsonb NOT NULL,
  ready_at timestamptz,
  handed_at timestamptz,
  recognized_at timestamptz,
  UNIQUE (business_id,client_order_id),
  UNIQUE (business_id,outlet_id,number),
  UNIQUE (business_id,quote_id),
  CHECK (total=subtotal-discount+tax+delivery_fee),
  CHECK (discount<=subtotal),
  CHECK (status IN ('RECEIVED','QUEUED','IN_PROGRESS','PRODUCTION_COMPLETE','WAIT_RETURN','READY','HANDED_OVER','CANCELLED'))
);

ALTER TABLE app_private.orders ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.orders FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.orders IS 'total=subtotal-discount+tax+delivery_fee; no hard delete';

CREATE TABLE app_private.order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  line_no bigint NOT NULL,
  kind text NOT NULL,
  service_id uuid,
  product_id uuid,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  billable_qty numeric(12,3) NOT NULL CHECK (billable_qty>=0),
  unit_price bigint NOT NULL CHECK (unit_price>=0 AND unit_price<=1000000000000),
  discount bigint NOT NULL CHECK (discount>=0 AND discount<=1000000000000),
  tax bigint NOT NULL CHECK (tax>=0 AND tax<=1000000000000),
  line_total bigint NOT NULL CHECK (line_total>=0 AND line_total<=1000000000000),
  service_snapshot jsonb NOT NULL,
  stage_version_id uuid,
  perfume_id uuid,
  UNIQUE (business_id,order_id,line_no),
  CHECK (qty>0),
  CHECK (billable_qty>0),
  CHECK (((service_id IS NOT NULL)::int+(product_id IS NOT NULL)::int)=1),
  CHECK ((kind='SERVICE' AND service_id IS NOT NULL) OR (kind='RETAIL' AND product_id IS NOT NULL))
);

ALTER TABLE app_private.order_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.order_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.order_items IS 'exactly one service/product; qty>0, snapshot immutable';

CREATE TABLE app_private.order_counters (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  counter_date date NOT NULL,
  last_number bigint NOT NULL,
  UNIQUE (business_id,outlet_id,counter_date)
);

ALTER TABLE app_private.order_counters ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.order_counters FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.order_counters IS 'lock sequence';

CREATE TABLE app_private.order_status_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  from_status text,
  to_status text NOT NULL,
  actor_id uuid,
  reason text,
  event_at timestamptz NOT NULL
);

ALTER TABLE app_private.order_status_history ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.order_status_history FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.order_status_history IS 'append only';

CREATE TABLE app_private.order_adjustments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  amount_delta bigint NOT NULL,
  reason text NOT NULL,
  approval_id uuid,
  snapshot jsonb NOT NULL
);

ALTER TABLE app_private.order_adjustments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.order_adjustments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.order_adjustments IS 'append only';

CREATE TABLE app_private.adjustment_lines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  adjustment_id uuid NOT NULL,
  item_id uuid NOT NULL,
  before_value jsonb NOT NULL,
  after_value jsonb NOT NULL,
  amount_delta bigint NOT NULL,
  UNIQUE (business_id,adjustment_id,item_id)
);

ALTER TABLE app_private.adjustment_lines ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.adjustment_lines FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.adjustment_lines IS 'same parent order';

CREATE TABLE app_private.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid,
  machine_session_id uuid,
  customer_id uuid,
  gross bigint NOT NULL CHECK (gross>=0 AND gross<=1000000000000),
  recognized_at timestamptz,
  due_date date,
  status text NOT NULL,
  debit_adjustment_total bigint NOT NULL CHECK (debit_adjustment_total>=0 AND debit_adjustment_total<=1000000000000),
  UNIQUE (business_id,order_id),
  UNIQUE (business_id,machine_session_id),
  CHECK (((order_id IS NOT NULL)::int+(machine_session_id IS NOT NULL)::int)=1)
);

ALTER TABLE app_private.invoices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.invoices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.invoices IS 'one invoice source; credits separate';

CREATE TABLE app_private.credit_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  reason text NOT NULL,
  approval_id uuid,
  event_key uuid NOT NULL,
  issued_at timestamptz NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (amount>0)
);

ALTER TABLE app_private.credit_notes ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.credit_notes FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.credit_notes IS 'credit cap and posting lock';

CREATE TABLE app_private.debit_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  reason text NOT NULL,
  approval_id uuid NOT NULL,
  event_key uuid NOT NULL,
  issued_at timestamptz NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (amount>0)
);

ALTER TABLE app_private.debit_notes ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.debit_notes FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.debit_notes IS 'positive adjustment event, no overwrite gross';

CREATE TABLE app_private.write_offs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  reason text NOT NULL,
  approval_id uuid NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (amount>0)
);

ALTER TABLE app_private.write_offs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.write_offs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.write_offs IS 'not cash refund';

CREATE TABLE app_private.receivables (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid NOT NULL,
  due_date date NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,invoice_id)
);

ALTER TABLE app_private.receivables ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.receivables FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.receivables IS 'derived view/cache; no independent balance';

CREATE TABLE app_private.billing_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  number text NOT NULL,
  due_date date NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,number)
);

ALTER TABLE app_private.billing_batches ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.billing_batches FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.billing_batches IS 'presentation only';

CREATE TABLE app_private.billing_batch_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  batch_id uuid NOT NULL,
  invoice_id uuid NOT NULL,
  UNIQUE (business_id,batch_id,invoice_id)
);

ALTER TABLE app_private.billing_batch_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.billing_batch_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.billing_batch_items IS 'same customer';

CREATE TABLE app_private.payment_methods (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  type text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.payment_methods ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payment_methods FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payment_methods IS 'type CASH/BANK/QRIS/EDC/WALLET/COD';

CREATE TABLE app_private.payment_method_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  method_id uuid NOT NULL,
  account_id uuid NOT NULL,
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,method_id,effective_at)
);

ALTER TABLE app_private.payment_method_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payment_method_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payment_method_versions IS 'account type whitelist';

CREATE TABLE app_private.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  method_version_id uuid NOT NULL,
  client_payment_id uuid NOT NULL,
  merchant_id uuid,
  provider_ref text,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  tendered bigint CHECK (tendered>=0 AND tendered<=1000000000000),
  change bigint CHECK (change>=0 AND change<=1000000000000),
  status text NOT NULL,
  cash_session_id uuid,
  captured_at timestamptz,
  event_key uuid NOT NULL,
  UNIQUE (business_id,client_payment_id),
  UNIQUE (business_id,merchant_id,provider_ref),
  UNIQUE (business_id,event_key),
  CHECK (amount>0),
  CHECK (tendered IS NULL OR tendered>=amount),
  CHECK (change IS NULL OR (tendered IS NOT NULL AND change=tendered-amount))
);

ALTER TABLE app_private.payments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payments IS 'cash applied and change exact; captured immutable';

CREATE TABLE app_private.payment_allocations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  payment_id uuid NOT NULL,
  invoice_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  event_key uuid NOT NULL,
  customer_id uuid,
  UNIQUE (business_id,event_key),
  CHECK (amount>0)
);

ALTER TABLE app_private.payment_allocations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payment_allocations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payment_allocations IS 'positive; lock payment+invoice; reversal events';

CREATE TABLE app_private.payment_allocation_reversals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  allocation_id uuid NOT NULL,
  refund_id uuid,
  credit_note_id uuid,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (amount>0),
  CHECK (((refund_id IS NOT NULL)::int+(credit_note_id IS NOT NULL)::int)=1)
);

ALTER TABLE app_private.payment_allocation_reversals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payment_allocation_reversals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payment_allocation_reversals IS 'exactly one reason; cap original allocation; credit reversal moves excess to liability before refund';

CREATE TABLE app_private.payment_intents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid NOT NULL,
  method_id uuid NOT NULL,
  merchant_id uuid NOT NULL,
  external_id text,
  client_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  expires_at timestamptz NOT NULL,
  UNIQUE (business_id,client_id),
  UNIQUE (business_id,merchant_id,external_id)
);

ALTER TABLE app_private.payment_intents ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payment_intents FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payment_intents IS 'late verified capture allowed; do not trust client';

CREATE TABLE app_private.refund_obligations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  invoice_id uuid,
  payment_id uuid NOT NULL,
  credit_note_id uuid,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  reason text NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.refund_obligations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.refund_obligations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.refund_obligations IS 'unallocated overpay/credit liability';

CREATE TABLE app_private.refunds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  payment_id uuid NOT NULL,
  obligation_id uuid,
  credit_note_id uuid,
  client_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  kind text NOT NULL,
  status text NOT NULL,
  reason text NOT NULL,
  approval_id uuid NOT NULL,
  provider_ref text,
  cash_session_id uuid,
  UNIQUE (business_id,client_id),
  CHECK (amount>0),
  CHECK (status IN ('REQUESTED','RESERVED','PROCESSING','CONFIRMED','FAILED_FINAL','UNKNOWN','CANCELLED'))
);

ALTER TABLE app_private.refunds ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.refunds FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.refunds IS 'reserved cap includes processing and confirmed';

CREATE TABLE app_private.memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.memberships ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.memberships FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.memberships IS 'master';

CREATE TABLE app_private.membership_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  membership_id uuid NOT NULL,
  price bigint NOT NULL CHECK (price>=0 AND price<=1000000000000),
  duration_days bigint NOT NULL,
  discount_bp bigint NOT NULL CHECK (discount_bp BETWEEN 0 AND 10000),
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,membership_id,effective_at)
);

ALTER TABLE app_private.membership_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.membership_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.membership_versions IS 'immutable';

CREATE TABLE app_private.customer_memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  membership_version_id uuid NOT NULL,
  payment_id uuid NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,payment_id)
);

ALTER TABLE app_private.customer_memberships ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.customer_memberships FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.customer_memberships IS 'no effective overlap for same package';

CREATE TABLE app_private.wallets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,customer_id)
);

ALTER TABLE app_private.wallets ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.wallets FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.wallets IS 'lock on spend';

CREATE TABLE app_private.wallet_lots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  wallet_id uuid NOT NULL,
  source_payment_id uuid,
  kind text NOT NULL,
  original_amount bigint NOT NULL CHECK (original_amount>=0 AND original_amount<=1000000000000),
  expires_at timestamptz,
  source_event_key uuid NOT NULL,
  UNIQUE (business_id,source_event_key)
);

ALTER TABLE app_private.wallet_lots ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.wallet_lots FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.wallet_lots IS 'PAID/BONUS; paid nonexpiring default';

CREATE TABLE app_private.wallet_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  wallet_id uuid NOT NULL,
  delta bigint NOT NULL,
  type text NOT NULL,
  event_key uuid NOT NULL,
  source_payment_id uuid,
  order_id uuid,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.wallet_transactions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.wallet_transactions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.wallet_transactions IS 'append ledger';

CREATE TABLE app_private.wallet_allocations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  lot_id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  UNIQUE (business_id,lot_id,transaction_id),
  CHECK (amount>0)
);

ALTER TABLE app_private.wallet_allocations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.wallet_allocations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.wallet_allocations IS 'sum cap';

CREATE TABLE app_private.wallet_reservations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  wallet_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  client_id uuid NOT NULL,
  approval_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.wallet_reservations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.wallet_reservations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.wallet_reservations IS 'reserve withdrawal';

CREATE TABLE app_private.deposit_packages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  paid_amount bigint NOT NULL CHECK (paid_amount>=0 AND paid_amount<=1000000000000),
  bonus_amount bigint NOT NULL CHECK (bonus_amount>=0 AND bonus_amount<=1000000000000),
  bonus_expiry_days bigint NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.deposit_packages ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.deposit_packages FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.deposit_packages IS 'paid liability; bonus nonwithdrawable';

CREATE TABLE app_private.production_tasks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_item_id uuid NOT NULL,
  workshop_id uuid NOT NULL,
  stage text NOT NULL,
  seq bigint NOT NULL,
  attempt bigint NOT NULL,
  assigned_employee_id uuid,
  status text NOT NULL,
  priority bigint NOT NULL,
  started_at timestamptz,
  completed_at timestamptz,
  UNIQUE (business_id,order_item_id,seq,attempt)
);

ALTER TABLE app_private.production_tasks ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.production_tasks FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.production_tasks IS 'atomic claim; predecessor gate';

CREATE TABLE app_private.production_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  task_id uuid NOT NULL,
  event text NOT NULL,
  actor_id uuid NOT NULL,
  detail jsonb NOT NULL,
  event_at timestamptz NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.production_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.production_logs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.production_logs IS 'append only';

CREATE TABLE app_private.task_intervals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  task_id uuid NOT NULL,
  started_at timestamptz NOT NULL,
  ended_at timestamptz,
  CHECK (ended_at IS NULL OR ended_at>=started_at)
);

ALTER TABLE app_private.task_intervals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.task_intervals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.task_intervals IS 'one running interval per task';

CREATE TABLE app_private.production_measurements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  task_id uuid NOT NULL,
  measured_qty numeric(12,3) NOT NULL CHECK (measured_qty>=0),
  unit text NOT NULL,
  event_at timestamptz NOT NULL
);

ALTER TABLE app_private.production_measurements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.production_measurements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.production_measurements IS 'no bill price mutation';

CREATE TABLE app_private.qc_results (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  task_id uuid NOT NULL,
  result text NOT NULL,
  reason text,
  checklist_snapshot jsonb NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.qc_results ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.qc_results FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.qc_results IS 'PASS mandatory checks';

CREATE TABLE app_private.qc_check_results (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  qc_id uuid NOT NULL,
  check_code text NOT NULL,
  passed boolean NOT NULL,
  notes text,
  file_id uuid,
  UNIQUE (business_id,qc_id,check_code)
);

ALTER TABLE app_private.qc_check_results ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.qc_check_results FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.qc_check_results IS 'snapshot criteria';

CREATE TABLE app_private.packages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  code text NOT NULL,
  kind text NOT NULL,
  current_outlet_id uuid,
  current_courier_id uuid,
  rack_id uuid,
  status text NOT NULL,
  UNIQUE (business_id,code),
  CHECK (kind IN ('INTAKE','FINAL')),
  CHECK (status<>'IN_TRANSIT' OR (current_outlet_id IS NULL AND rack_id IS NULL)),
  CHECK (current_outlet_id IS NULL OR current_courier_id IS NULL)
);

ALTER TABLE app_private.packages ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.packages FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.packages IS 'kind INTAKE/FINAL; transit location null';

CREATE TABLE app_private.package_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  package_id uuid NOT NULL,
  order_item_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  UNIQUE (business_id,package_id,order_item_id),
  CHECK (qty>0)
);

ALTER TABLE app_private.package_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.package_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.package_items IS 'same order; sum by active kind equals qty';

CREATE TABLE app_private.package_lineage (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  parent_package_id uuid NOT NULL,
  child_package_id uuid NOT NULL,
  UNIQUE (business_id,parent_package_id,child_package_id),
  CHECK (parent_package_id<>child_package_id)
);

ALTER TABLE app_private.package_lineage ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.package_lineage FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.package_lineage IS 'no cycle';

CREATE TABLE app_private.custody_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  package_id uuid NOT NULL,
  from_outlet_id uuid,
  to_outlet_id uuid,
  from_courier_id uuid,
  to_courier_id uuid,
  event text NOT NULL,
  event_key uuid NOT NULL,
  event_at timestamptz NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.custody_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.custody_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.custody_events IS 'append; physical truth';

CREATE TABLE app_private.handovers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  recipient_name text NOT NULL,
  proof_file_id uuid,
  approval_id uuid,
  handover_at timestamptz NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,order_id),
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.handovers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.handovers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.handovers IS 'full handover once MVP';

CREATE TABLE app_private.handover_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  handover_id uuid NOT NULL,
  package_id uuid NOT NULL,
  UNIQUE (business_id,package_id)
);

ALTER TABLE app_private.handover_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.handover_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.handover_items IS 'only final release packages';

CREATE TABLE app_private.incidents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  package_id uuid,
  type text NOT NULL,
  description text NOT NULL,
  status text NOT NULL,
  evidence_file_id uuid
);

ALTER TABLE app_private.incidents ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.incidents FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.incidents IS 'blocking custody incident';

CREATE TABLE app_private.incident_resolutions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  incident_id uuid NOT NULL,
  credit_note_id uuid,
  refund_obligation_id uuid,
  expense_id uuid,
  approval_id uuid NOT NULL,
  disposition text NOT NULL
);

ALTER TABLE app_private.incident_resolutions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.incident_resolutions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.incident_resolutions IS 'financial references';

CREATE TABLE app_private.shipments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  origin_id uuid NOT NULL,
  destination_id uuid NOT NULL,
  courier_id uuid,
  status text NOT NULL,
  CHECK (origin_id<>destination_id)
);

ALTER TABLE app_private.shipments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.shipments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.shipments IS 'origin != destination';

CREATE TABLE app_private.shipment_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  shipment_id uuid NOT NULL,
  package_id uuid NOT NULL,
  status text NOT NULL,
  received_at timestamptz,
  UNIQUE (business_id,shipment_id,package_id)
);

ALTER TABLE app_private.shipment_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.shipment_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.shipment_items IS 'one active per package';

CREATE TABLE app_private.deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid,
  customer_id uuid NOT NULL,
  courier_id uuid,
  type text NOT NULL,
  fee bigint NOT NULL CHECK (fee>=0 AND fee<=1000000000000),
  status text NOT NULL
);

ALTER TABLE app_private.deliveries ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.deliveries FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.deliveries IS 'assignment scope';

CREATE TABLE app_private.delivery_slots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  capacity bigint NOT NULL,
  UNIQUE (business_id,outlet_id,starts_at)
);

ALTER TABLE app_private.delivery_slots ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.delivery_slots FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.delivery_slots IS 'lock reservation';

CREATE TABLE app_private.delivery_legs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  delivery_id uuid NOT NULL,
  slot_id uuid NOT NULL,
  type text NOT NULL,
  address_snapshot text NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,delivery_id,type)
);

ALTER TABLE app_private.delivery_legs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.delivery_legs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.delivery_legs IS 'pickup/dropoff';

CREATE TABLE app_private.delivery_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  delivery_id uuid NOT NULL,
  event text NOT NULL,
  actor_id uuid NOT NULL,
  event_at timestamptz NOT NULL,
  proof_file_id uuid,
  reason text,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.delivery_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.delivery_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.delivery_events IS 'append';

CREATE TABLE app_private.cod_collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  delivery_id uuid NOT NULL,
  payment_id uuid NOT NULL,
  courier_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  client_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.cod_collections ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cod_collections FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cod_collections IS 'driver cash asset';

CREATE TABLE app_private.cod_remittances (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  courier_id uuid NOT NULL,
  receive_account_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  client_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.cod_remittances ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cod_remittances FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cod_remittances IS 'verify receiver';

CREATE TABLE app_private.cod_remittance_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  remittance_id uuid NOT NULL,
  collection_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  UNIQUE (business_id,remittance_id,collection_id)
);

ALTER TABLE app_private.cod_remittance_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cod_remittance_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cod_remittance_items IS 'cumulative cap';

CREATE TABLE app_private.accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  code text NOT NULL,
  name text NOT NULL,
  type text NOT NULL,
  outlet_id uuid,
  active boolean NOT NULL,
  subtype text NOT NULL,
  UNIQUE (business_id,code)
);

ALTER TABLE app_private.accounts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.accounts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.accounts IS 'type ASSET/LIABILITY/EQUITY/REVENUE/EXPENSE with subtype metadata';

CREATE TABLE app_private.accounting_periods (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  start_date date NOT NULL,
  end_date date NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,start_date),
  CHECK (end_date>start_date)
);

ALTER TABLE app_private.accounting_periods ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.accounting_periods FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.accounting_periods IS 'nonoverlap; CLOSED immutable except authorized reopen';

CREATE TABLE app_private.period_closures (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  period_id uuid NOT NULL,
  revision bigint NOT NULL,
  snapshot_hash text NOT NULL,
  approval_id uuid NOT NULL,
  closed_at timestamptz NOT NULL,
  UNIQUE (business_id,period_id,revision)
);

ALTER TABLE app_private.period_closures ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.period_closures FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.period_closures IS 'append';

CREATE TABLE app_private.journal_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  period_id uuid NOT NULL,
  entry_no text NOT NULL,
  posting_date date NOT NULL,
  event_at timestamptz NOT NULL,
  source_event_key uuid NOT NULL,
  status text NOT NULL,
  reversal_of uuid,
  memo text NOT NULL,
  currency text NOT NULL,
  UNIQUE (business_id,entry_no),
  UNIQUE (business_id,source_event_key),
  UNIQUE (business_id,reversal_of),
  CHECK (currency='IDR'),
  CHECK (status IN ('DRAFT','POSTED'))
);

ALTER TABLE app_private.journal_entries ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.journal_entries FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.journal_entries IS 'posted immutable and balanced';

CREATE TABLE app_private.journal_lines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  entry_id uuid NOT NULL,
  account_id uuid NOT NULL,
  outlet_id uuid,
  debit bigint NOT NULL CHECK (debit>=0 AND debit<=1000000000000),
  credit bigint NOT NULL CHECK (credit>=0 AND credit<=1000000000000),
  CHECK ((debit>0 AND credit=0) OR (credit>0 AND debit=0))
);

ALTER TABLE app_private.journal_lines ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.journal_lines FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.journal_lines IS 'exactly one >0';

CREATE TABLE app_private.cash_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  cashier_id uuid NOT NULL,
  drawer_code text NOT NULL,
  source_account_id uuid NOT NULL,
  opening bigint NOT NULL CHECK (opening>=0 AND opening<=1000000000000),
  counted bigint CHECK (counted>=0 AND counted<=1000000000000),
  status text NOT NULL,
  opened_at timestamptz NOT NULL,
  closed_at timestamptz,
  CHECK (status IN ('OPEN','CLOSING','CLOSED'))
);

ALTER TABLE app_private.cash_sessions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cash_sessions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cash_sessions IS 'one OPEN per drawer';

CREATE TABLE app_private.cash_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  session_id uuid NOT NULL,
  direction text NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  event_key uuid NOT NULL,
  entry_id uuid NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (amount>0),
  CHECK (direction IN ('IN','OUT'))
);

ALTER TABLE app_private.cash_movements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cash_movements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cash_movements IS 'lock open shift';

CREATE TABLE app_private.shift_closures (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  session_id uuid NOT NULL,
  expected bigint NOT NULL CHECK (expected>=0 AND expected<=1000000000000),
  counted bigint NOT NULL CHECK (counted>=0 AND counted<=1000000000000),
  variance bigint NOT NULL,
  approval_id uuid,
  closed_at timestamptz NOT NULL,
  UNIQUE (business_id,session_id),
  CHECK (variance=counted-expected)
);

ALTER TABLE app_private.shift_closures ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.shift_closures FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.shift_closures IS 'frozen close snapshot';

CREATE TABLE app_private.cash_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  from_account_id uuid NOT NULL,
  to_account_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  approval_id uuid,
  reason text NOT NULL
);

ALTER TABLE app_private.cash_transfers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.cash_transfers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.cash_transfers IS 'in-transit ledger';

CREATE TABLE app_private.equity_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  type text NOT NULL,
  account_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  approval_id uuid NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.equity_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.equity_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.equity_events IS 'capital/prive';

CREATE TABLE app_private.expenses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  account_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  payee text NOT NULL,
  expense_date date NOT NULL,
  description text NOT NULL,
  proof_file_id uuid,
  status text NOT NULL,
  approval_id uuid
);

ALTER TABLE app_private.expenses ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.expenses FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.expenses IS 'positive; policy';

CREATE TABLE app_private.expense_payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  expense_id uuid NOT NULL,
  method_id uuid NOT NULL,
  cash_session_id uuid,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  client_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.expense_payments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.expense_payments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.expense_payments IS 'cumulative cap';

CREATE TABLE app_private.merchant_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  provider text NOT NULL,
  merchant_ref text NOT NULL,
  status text NOT NULL,
  currency text NOT NULL,
  UNIQUE (business_id,provider,merchant_ref)
);

ALTER TABLE app_private.merchant_accounts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.merchant_accounts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.merchant_accounts IS 'globally unique provider merchant reference enforced';

CREATE TABLE app_private.settlements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  merchant_id uuid NOT NULL,
  external_id text NOT NULL,
  gross bigint NOT NULL CHECK (gross>=0 AND gross<=1000000000000),
  fee bigint NOT NULL CHECK (fee>=0 AND fee<=1000000000000),
  net bigint NOT NULL CHECK (net>=0 AND net<=1000000000000),
  settled_at timestamptz NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,merchant_id,external_id),
  CHECK (gross-fee=net)
);

ALTER TABLE app_private.settlements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.settlements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.settlements IS 'gross-fee=net or signed adjustment separate';

CREATE TABLE app_private.settlement_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  settlement_id uuid NOT NULL,
  payment_id uuid,
  refund_id uuid,
  gross bigint NOT NULL,
  fee bigint NOT NULL CHECK (fee>=0 AND fee<=1000000000000),
  net bigint NOT NULL,
  external_line_id text NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,settlement_id,external_line_id),
  CHECK (gross-fee=net)
);

ALTER TABLE app_private.settlement_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.settlement_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.settlement_items IS 'exactly one link or exception status';

CREATE TABLE app_private.reconciliations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  settlement_id uuid NOT NULL,
  journal_entry_id uuid,
  status text NOT NULL,
  detail jsonb NOT NULL,
  UNIQUE (business_id,settlement_id)
);

ALTER TABLE app_private.reconciliations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.reconciliations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.reconciliations IS 'no blind match';

CREATE TABLE app_private.edc_terminals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  merchant_id uuid NOT NULL,
  terminal_ref text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,merchant_id,terminal_ref)
);

ALTER TABLE app_private.edc_terminals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.edc_terminals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.edc_terminals IS 'merchant binding';

CREATE TABLE app_private.edc_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  terminal_id uuid NOT NULL,
  invoice_id uuid NOT NULL,
  payment_id uuid,
  reference text NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  file_id uuid NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,terminal_id,reference)
);

ALTER TABLE app_private.edc_transactions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.edc_transactions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.edc_transactions IS 'verified before capture';

CREATE TABLE app_private.merchant_withdrawals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  merchant_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  client_id uuid NOT NULL,
  approval_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.merchant_withdrawals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.merchant_withdrawals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.merchant_withdrawals IS 'vendor dependent';

CREATE TABLE app_private.products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  sku text NOT NULL,
  name text NOT NULL,
  base_unit text NOT NULL,
  type text NOT NULL,
  min_qty numeric(12,3) NOT NULL CHECK (min_qty>=0),
  active boolean NOT NULL,
  UNIQUE (business_id,sku)
);

ALTER TABLE app_private.products ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.products FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.products IS 'base unit immutable after use';

CREATE TABLE app_private.suppliers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  contact text,
  active boolean NOT NULL
);

ALTER TABLE app_private.suppliers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.suppliers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.suppliers IS 'restricted contacts';

CREATE TABLE app_private.uom_conversions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  product_id uuid NOT NULL,
  unit text NOT NULL,
  numerator bigint NOT NULL,
  denominator bigint NOT NULL,
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,product_id,unit,effective_at),
  CHECK (numerator>0),
  CHECK (denominator>0)
);

ALTER TABLE app_private.uom_conversions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.uom_conversions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.uom_conversions IS 'positive rational';

CREATE TABLE app_private.supplier_products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  supplier_id uuid NOT NULL,
  product_id uuid NOT NULL,
  supplier_sku text NOT NULL,
  UNIQUE (business_id,supplier_id,product_id)
);

ALTER TABLE app_private.supplier_products ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.supplier_products FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.supplier_products IS 'link';

CREATE TABLE app_private.stock_locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid,
  transfer_id uuid,
  type text NOT NULL
);

ALTER TABLE app_private.stock_locations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_locations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_locations IS 'physical or transit';

CREATE TABLE app_private.stock_balances (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  product_id uuid NOT NULL,
  location_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  value bigint NOT NULL CHECK (value>=0 AND value<=1000000000000),
  last_seq bigint NOT NULL,
  UNIQUE (business_id,product_id,location_id)
);

ALTER TABLE app_private.stock_balances ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_balances FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_balances IS 'nonnegative; cache derived';

CREATE TABLE app_private.stock_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  product_id uuid NOT NULL,
  location_id uuid NOT NULL,
  qty_delta numeric(12,3) NOT NULL,
  value_delta bigint NOT NULL,
  source_event_key uuid NOT NULL,
  ledger_seq bigint NOT NULL,
  type text NOT NULL,
  UNIQUE (business_id,source_event_key),
  UNIQUE (business_id,product_id,location_id,ledger_seq),
  CHECK (qty_delta<>0 OR value_delta<>0)
);

ALTER TABLE app_private.stock_movements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_movements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_movements IS 'append only';

CREATE TABLE app_private.stock_return_allocations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  original_movement_id uuid NOT NULL,
  return_movement_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  value bigint NOT NULL CHECK (value>=0 AND value<=1000000000000),
  UNIQUE (business_id,return_movement_id)
);

ALTER TABLE app_private.stock_return_allocations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_return_allocations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_return_allocations IS 'return cap';

CREATE TABLE app_private.purchase_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  supplier_id uuid NOT NULL,
  outlet_id uuid NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.purchase_orders ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.purchase_orders FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.purchase_orders IS 'lifecycle';

CREATE TABLE app_private.purchase_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  purchase_id uuid NOT NULL,
  product_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  unit_cost bigint NOT NULL CHECK (unit_cost>=0 AND unit_cost<=1000000000000),
  tax bigint NOT NULL CHECK (tax>=0 AND tax<=1000000000000),
  CHECK (qty>0)
);

ALTER TABLE app_private.purchase_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.purchase_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.purchase_items IS 'positive qty';

CREATE TABLE app_private.purchase_receipts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  purchase_item_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  cost bigint NOT NULL CHECK (cost>=0 AND cost<=1000000000000),
  received_at timestamptz NOT NULL,
  client_line_id uuid NOT NULL,
  UNIQUE (business_id,client_line_id),
  CHECK (qty>0)
);

ALTER TABLE app_private.purchase_receipts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.purchase_receipts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.purchase_receipts IS 'sum<=ordered';

CREATE TABLE app_private.supplier_invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  purchase_id uuid NOT NULL,
  reference text NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  due_date date NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,purchase_id,reference)
);

ALTER TABLE app_private.supplier_invoices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.supplier_invoices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.supplier_invoices IS 'payable reconcile';

CREATE TABLE app_private.stock_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  origin_id uuid NOT NULL,
  destination_id uuid NOT NULL,
  status text NOT NULL,
  CHECK (origin_id<>destination_id)
);

ALTER TABLE app_private.stock_transfers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_transfers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_transfers IS 'distinct locations';

CREATE TABLE app_private.stock_transfer_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  transfer_id uuid NOT NULL,
  product_id uuid NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  UNIQUE (business_id,transfer_id,product_id),
  CHECK (qty>0)
);

ALTER TABLE app_private.stock_transfer_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_transfer_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_transfer_items IS 'positive';

CREATE TABLE app_private.stock_transfer_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  transfer_item_id uuid NOT NULL,
  event text NOT NULL,
  qty numeric(12,3) NOT NULL CHECK (qty>=0),
  value bigint NOT NULL CHECK (value>=0 AND value<=1000000000000),
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key),
  CHECK (qty>0)
);

ALTER TABLE app_private.stock_transfer_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_transfer_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_transfer_events IS 'receive<=ship';

CREATE TABLE app_private.stock_counts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  status text NOT NULL,
  snapshot_at timestamptz NOT NULL
);

ALTER TABLE app_private.stock_counts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_counts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_counts IS 'lock or stale count';

CREATE TABLE app_private.stock_count_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  count_id uuid NOT NULL,
  product_id uuid NOT NULL,
  expected numeric(12,3) NOT NULL CHECK (expected>=0),
  counted numeric(12,3) CHECK (counted>=0),
  cutoff_seq bigint NOT NULL,
  UNIQUE (business_id,count_id,product_id)
);

ALTER TABLE app_private.stock_count_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.stock_count_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.stock_count_items IS 'blind count';

CREATE TABLE app_private.employees (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid,
  name text NOT NULL,
  phone text,
  role_label text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,user_id)
);

ALTER TABLE app_private.employees ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.employees FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.employees IS 'nullable login';

CREATE TABLE app_private.employee_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  employee_id uuid NOT NULL,
  outlet_id uuid NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz,
  UNIQUE (business_id,employee_id,outlet_id,starts_at)
);

ALTER TABLE app_private.employee_assignments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.employee_assignments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.employee_assignments IS 'effective scope';

CREATE TABLE app_private.work_shifts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  CHECK (ends_at>starts_at)
);

ALTER TABLE app_private.work_shifts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.work_shifts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.work_shifts IS 'end>start';

CREATE TABLE app_private.attendances (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  employee_id uuid NOT NULL,
  shift_id uuid NOT NULL,
  check_in timestamptz NOT NULL,
  check_out timestamptz,
  status text NOT NULL,
  UNIQUE (business_id,employee_id,shift_id),
  CHECK (check_out IS NULL OR check_out>=check_in)
);

ALTER TABLE app_private.attendances ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.attendances FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.attendances IS 'out>=in';

CREATE TABLE app_private.attendance_corrections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  attendance_id uuid NOT NULL,
  check_in timestamptz NOT NULL,
  check_out timestamptz,
  reason text NOT NULL,
  approval_id uuid NOT NULL
);

ALTER TABLE app_private.attendance_corrections ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.attendance_corrections FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.attendance_corrections IS 'append adjustment';

CREATE TABLE app_private.pay_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  employee_id uuid,
  outlet_id uuid,
  role_label text,
  scope text NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz,
  base bigint NOT NULL CHECK (base>=0 AND base<=1000000000000),
  sales_bp bigint NOT NULL CHECK (sales_bp BETWEEN 0 AND 10000),
  piece_rate bigint NOT NULL CHECK (piece_rate>=0 AND piece_rate<=1000000000000)
);

ALTER TABLE app_private.pay_rules ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.pay_rules FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.pay_rules IS 'precedence no overlap same scope';

CREATE TABLE app_private.commission_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  employee_id uuid NOT NULL,
  pay_rule_id uuid NOT NULL,
  invoice_id uuid,
  task_id uuid,
  basis bigint NOT NULL CHECK (basis>=0 AND basis<=1000000000000),
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  event_key uuid NOT NULL,
  eligibility_key text NOT NULL,
  UNIQUE (business_id,event_key),
  UNIQUE (business_id,eligibility_key)
);

ALTER TABLE app_private.commission_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.commission_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.commission_events IS 'unique logical eligibility; reversal';

CREATE TABLE app_private.employee_loans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  employee_id uuid NOT NULL,
  principal bigint NOT NULL CHECK (principal>=0 AND principal<=1000000000000),
  status text NOT NULL,
  approval_id uuid
);

ALTER TABLE app_private.employee_loans ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.employee_loans FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.employee_loans IS 'legal review';

CREATE TABLE app_private.employee_loan_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  loan_id uuid NOT NULL,
  installment_no bigint NOT NULL,
  due_date date NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  UNIQUE (business_id,loan_id,installment_no)
);

ALTER TABLE app_private.employee_loan_schedules ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.employee_loan_schedules FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.employee_loan_schedules IS 'sum principal';

CREATE TABLE app_private.employee_loan_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  loan_id uuid NOT NULL,
  delta bigint NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.employee_loan_movements ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.employee_loan_movements FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.employee_loan_movements IS 'cap outstanding';

CREATE TABLE app_private.payrolls (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  period_start date NOT NULL,
  period_end date NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,period_start,period_end),
  CHECK (period_end>period_start)
);

ALTER TABLE app_private.payrolls ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payrolls FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payrolls IS 'non-overlap final';

CREATE TABLE app_private.payroll_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  payroll_id uuid NOT NULL,
  employee_id uuid NOT NULL,
  gross bigint NOT NULL CHECK (gross>=0 AND gross<=1000000000000),
  deductions bigint NOT NULL CHECK (deductions>=0 AND deductions<=1000000000000),
  net bigint NOT NULL CHECK (net>=0 AND net<=1000000000000),
  UNIQUE (business_id,payroll_id,employee_id),
  CHECK (deductions<=gross),
  CHECK (net=gross-deductions)
);

ALTER TABLE app_private.payroll_items ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payroll_items FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payroll_items IS 'net=gross-deductions';

CREATE TABLE app_private.payroll_components (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  payroll_item_id uuid NOT NULL,
  type text NOT NULL,
  amount bigint NOT NULL,
  commission_event_id uuid,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key),
  UNIQUE (business_id,commission_event_id)
);

ALTER TABLE app_private.payroll_components ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payroll_components FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payroll_components IS 'one commission consumed';

CREATE TABLE app_private.payroll_payouts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  payroll_item_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  client_line_id uuid NOT NULL,
  UNIQUE (business_id,client_line_id)
);

ALTER TABLE app_private.payroll_payouts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.payroll_payouts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.payroll_payouts IS 'cap net';

CREATE TABLE app_private.promotions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.promotions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.promotions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.promotions IS 'master';

CREATE TABLE app_private.promotion_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  promotion_id uuid NOT NULL,
  rule jsonb NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  UNIQUE (business_id,promotion_id,starts_at),
  CHECK (ends_at>starts_at)
);

ALTER TABLE app_private.promotion_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.promotion_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.promotion_versions IS 'typed rule';

CREATE TABLE app_private.promo_accruals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  promotion_version_id uuid NOT NULL,
  customer_id uuid NOT NULL,
  invoice_id uuid NOT NULL,
  delta bigint NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.promo_accruals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.promo_accruals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.promo_accruals IS 'reversible window';

CREATE TABLE app_private.vouchers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  code text NOT NULL,
  promotion_id uuid NOT NULL,
  quota bigint NOT NULL,
  per_customer_cap bigint NOT NULL,
  ends_at timestamptz NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,code)
);

ALTER TABLE app_private.vouchers ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.vouchers FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.vouchers IS 'atomic quota';

CREATE TABLE app_private.voucher_redemptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  voucher_id uuid NOT NULL,
  customer_id uuid NOT NULL,
  order_id uuid NOT NULL,
  status text NOT NULL,
  expires_at timestamptz,
  UNIQUE (business_id,voucher_id,order_id)
);

ALTER TABLE app_private.voucher_redemptions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.voucher_redemptions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.voucher_redemptions IS 'release once';

CREATE TABLE app_private.referrals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  referrer_id uuid NOT NULL,
  token_hash text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,token_hash)
);

ALTER TABLE app_private.referrals ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.referrals FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.referrals IS 'non-self';

CREATE TABLE app_private.referral_attributions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  referral_id uuid NOT NULL,
  customer_id uuid NOT NULL,
  invoice_id uuid,
  status text NOT NULL,
  UNIQUE (business_id,customer_id)
);

ALTER TABLE app_private.referral_attributions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.referral_attributions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.referral_attributions IS 'first conversion';

CREATE TABLE app_private.loyalty_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  version_no bigint NOT NULL,
  rule jsonb NOT NULL,
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,version_no)
);

ALTER TABLE app_private.loyalty_rules ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.loyalty_rules FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.loyalty_rules IS 'typed policy';

CREATE TABLE app_private.loyalty_lots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  original_points bigint NOT NULL,
  expires_at timestamptz NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.loyalty_lots ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.loyalty_lots FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.loyalty_lots IS 'expiry allocation';

CREATE TABLE app_private.loyalty_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  customer_id uuid NOT NULL,
  delta bigint NOT NULL,
  type text NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.loyalty_transactions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.loyalty_transactions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.loyalty_transactions IS 'append; debt separate derived';

CREATE TABLE app_private.loyalty_allocations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  lot_id uuid NOT NULL,
  transaction_id uuid NOT NULL,
  points bigint NOT NULL,
  UNIQUE (business_id,lot_id,transaction_id)
);

ALTER TABLE app_private.loyalty_allocations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.loyalty_allocations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.loyalty_allocations IS 'cap lot';

CREATE TABLE app_private.segments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  name text NOT NULL,
  filters jsonb NOT NULL,
  UNIQUE (business_id,name)
);

ALTER TABLE app_private.segments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.segments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.segments IS 'typed allowlist';

CREATE TABLE app_private.campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  segment_id uuid NOT NULL,
  template_id uuid NOT NULL,
  schedule_at timestamptz NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.campaigns ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.campaigns FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.campaigns IS 'lifecycle';

CREATE TABLE app_private.campaign_recipients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  campaign_id uuid NOT NULL,
  customer_id uuid NOT NULL,
  status text NOT NULL,
  event_key uuid NOT NULL,
  UNIQUE (business_id,campaign_id,customer_id),
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.campaign_recipients ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.campaign_recipients FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.campaign_recipients IS 'check consent at send';

CREATE TABLE app_private.notification_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  event text NOT NULL,
  language text NOT NULL,
  active boolean NOT NULL,
  UNIQUE (business_id,event,language)
);

ALTER TABLE app_private.notification_templates ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.notification_templates FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.notification_templates IS 'master';

CREATE TABLE app_private.notification_template_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  template_id uuid NOT NULL,
  body text NOT NULL,
  variables jsonb NOT NULL,
  provider_template_id text,
  status text NOT NULL
);

ALTER TABLE app_private.notification_template_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.notification_template_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.notification_template_versions IS 'version immutable';

CREATE TABLE app_private.notification_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  event_id uuid NOT NULL,
  channel text NOT NULL,
  recipient_ref text NOT NULL,
  template_version_id uuid,
  status text NOT NULL,
  provider_message_id text,
  attempts bigint NOT NULL,
  UNIQUE (business_id,event_id,channel,recipient_ref,template_version_id)
);

ALTER TABLE app_private.notification_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.notification_logs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.notification_logs IS 'null-safe dedup required';

CREATE TABLE app_private.provider_delivery_attempts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  notification_id uuid NOT NULL,
  attempt_no bigint NOT NULL,
  status text NOT NULL,
  provider_ref text,
  started_at timestamptz NOT NULL,
  UNIQUE (business_id,notification_id,attempt_no)
);

ALTER TABLE app_private.provider_delivery_attempts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.provider_delivery_attempts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.provider_delivery_attempts IS 'UNKNOWN after crash';

CREATE TABLE app_private.integrations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  merchant_id uuid,
  provider text NOT NULL,
  type text NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.integrations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.integrations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.integrations IS 'no raw secret';

CREATE TABLE app_private.integration_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  integration_id uuid NOT NULL,
  secret_ref text NOT NULL,
  active_from timestamptz NOT NULL,
  revoked_at timestamptz,
  UNIQUE (business_id,integration_id,active_from)
);

ALTER TABLE app_private.integration_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.integration_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.integration_versions IS 'vault only';

CREATE TABLE app_private.outbox_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  event_key uuid NOT NULL,
  event_type text NOT NULL,
  entity_id uuid NOT NULL,
  payload jsonb NOT NULL,
  status text NOT NULL,
  attempts bigint NOT NULL,
  lease_until timestamptz,
  next_attempt_at timestamptz NOT NULL,
  lease_owner text,
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.outbox_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.outbox_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.outbox_events IS 'lease worker; payload redacted';

CREATE TABLE app_private.webhook_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  merchant_id uuid,
  provider text NOT NULL,
  event_id text NOT NULL,
  payload_hash text NOT NULL,
  payload jsonb NOT NULL,
  status text NOT NULL,
  received_at timestamptz NOT NULL,
  UNIQUE (business_id,provider,merchant_id,event_id)
);

ALTER TABLE app_private.webhook_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.webhook_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.webhook_events IS 'null-safe dedup; verified first';

CREATE TABLE app_private.devices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  user_id uuid NOT NULL,
  type text NOT NULL,
  profile jsonb NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.devices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.devices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.devices IS 'local capability';

CREATE TABLE app_private.print_jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid,
  package_id uuid,
  shipment_id uuid,
  revision bigint,
  device_id uuid,
  format text NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.print_jobs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.print_jobs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.print_jobs IS 'one source; no financial mutation';

CREATE TABLE app_private.print_attempts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  job_id uuid NOT NULL,
  attempt_no bigint NOT NULL,
  status text NOT NULL,
  started_at timestamptz NOT NULL,
  UNIQUE (business_id,job_id,attempt_no)
);

ALTER TABLE app_private.print_attempts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.print_attempts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.print_attempts IS 'unknown allowed';

CREATE TABLE app_private.receipt_revisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  revision bigint NOT NULL,
  snapshot jsonb NOT NULL,
  UNIQUE (business_id,order_id,revision)
);

ALTER TABLE app_private.receipt_revisions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.receipt_revisions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.receipt_revisions IS 'immutable';

CREATE TABLE app_private.machines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  code text NOT NULL,
  type text NOT NULL,
  device_id text NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,code),
  UNIQUE (business_id,device_id)
);

ALTER TABLE app_private.machines ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machines FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machines IS 'globally unique device id in vendor namespace';

CREATE TABLE app_private.machine_programs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  machine_id uuid NOT NULL,
  name text NOT NULL,
  duration_min bigint NOT NULL,
  price bigint NOT NULL CHECK (price>=0 AND price<=1000000000000),
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,machine_id,name,effective_at),
  CHECK (duration_min>0)
);

ALTER TABLE app_private.machine_programs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machine_programs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machine_programs IS 'snapshot price';

CREATE TABLE app_private.machine_device_epochs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  machine_id uuid NOT NULL,
  epoch uuid NOT NULL,
  credential_ref text NOT NULL,
  revoked_at timestamptz,
  UNIQUE (business_id,machine_id,epoch)
);

ALTER TABLE app_private.machine_device_epochs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machine_device_epochs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machine_device_epochs IS 'authenticated boot';

CREATE TABLE app_private.machine_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  machine_id uuid NOT NULL,
  program_id uuid NOT NULL,
  client_id uuid NOT NULL,
  status text NOT NULL,
  price bigint NOT NULL CHECK (price>=0 AND price<=1000000000000),
  expires_at timestamptz NOT NULL,
  started_at timestamptz,
  ended_at timestamptz,
  invoice_id uuid,
  UNIQUE (business_id,client_id),
  CHECK (expires_at>created_at)
);

ALTER TABLE app_private.machine_sessions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machine_sessions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machine_sessions IS 'one active slot incl UNKNOWN';

CREATE TABLE app_private.machine_commands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  session_id uuid NOT NULL,
  device_epoch_id uuid NOT NULL,
  command_id uuid NOT NULL,
  type text NOT NULL,
  status text NOT NULL,
  deadline_at timestamptz NOT NULL,
  UNIQUE (business_id,command_id)
);

ALTER TABLE app_private.machine_commands ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machine_commands FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machine_commands IS 'ack binding';

CREATE TABLE app_private.machine_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  session_id uuid NOT NULL,
  device_epoch_id uuid NOT NULL,
  seq bigint NOT NULL,
  event text NOT NULL,
  event_at timestamptz NOT NULL,
  UNIQUE (business_id,device_epoch_id,seq)
);

ALTER TABLE app_private.machine_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.machine_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.machine_events IS 'no rewind';

CREATE TABLE app_private.investors (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid,
  name text NOT NULL,
  active boolean NOT NULL
);

ALTER TABLE app_private.investors ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.investors FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.investors IS 'projection only';

CREATE TABLE app_private.investment_pools (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  outlet_id uuid NOT NULL,
  name text NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,outlet_id,name)
);

ALTER TABLE app_private.investment_pools ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.investment_pools FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.investment_pools IS 'lock shares';

CREATE TABLE app_private.investments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  investor_id uuid NOT NULL,
  pool_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL
);

ALTER TABLE app_private.investments ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.investments FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.investments IS 'contract';

CREATE TABLE app_private.investment_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  investment_id uuid NOT NULL,
  share_bp bigint NOT NULL CHECK (share_bp BETWEEN 0 AND 10000),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz,
  UNIQUE (business_id,investment_id,starts_at),
  CHECK (share_bp BETWEEN 0 AND 10000),
  CHECK (ends_at IS NULL OR ends_at>starts_at)
);

ALTER TABLE app_private.investment_versions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.investment_versions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.investment_versions IS 'sum effective shares<=10000';

CREATE TABLE app_private.profit_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  investment_id uuid NOT NULL,
  period_id uuid NOT NULL,
  base bigint NOT NULL CHECK (base>=0 AND base<=1000000000000),
  share_bp bigint NOT NULL CHECK (share_bp BETWEEN 0 AND 10000),
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  UNIQUE (business_id,investment_id,period_id)
);

ALTER TABLE app_private.profit_shares ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.profit_shares FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.profit_shares IS 'loss carry-forward model';

CREATE TABLE app_private.profit_share_payouts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  share_id uuid NOT NULL,
  account_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  client_id uuid NOT NULL,
  UNIQUE (business_id,client_id)
);

ALTER TABLE app_private.profit_share_payouts ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.profit_share_payouts FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.profit_share_payouts IS 'cap';

CREATE TABLE app_private.subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  plan_id uuid NOT NULL,
  outlet_count bigint NOT NULL,
  status text NOT NULL,
  starts_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  grace_until timestamptz
);

ALTER TABLE app_private.subscriptions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.subscriptions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.subscriptions IS 'one active lifecycle';

CREATE TABLE app_private.billing_invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  subscription_id uuid NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  provider_ref text,
  UNIQUE (business_id,provider_ref)
);

ALTER TABLE app_private.billing_invoices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.billing_invoices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.billing_invoices IS 'platform billing separate';

CREATE TABLE app_private.billing_payment_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  billing_invoice_id uuid NOT NULL,
  external_event_id text NOT NULL,
  amount bigint NOT NULL CHECK (amount>=0 AND amount<=1000000000000),
  status text NOT NULL,
  UNIQUE (business_id,external_event_id)
);

ALTER TABLE app_private.billing_payment_events ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.billing_payment_events FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.billing_payment_events IS 'separate provider ledger';

CREATE TABLE app_private.platform_support_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  actor_id uuid NOT NULL,
  scopes jsonb NOT NULL,
  reason text NOT NULL,
  expires_at timestamptz NOT NULL,
  approved_by uuid NOT NULL,
  revoked_at timestamptz
);

ALTER TABLE app_private.platform_support_grants ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.platform_support_grants FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.platform_support_grants IS 'tenant owner consent';

CREATE TABLE app_private.insight_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  actor_id uuid NOT NULL,
  query_type text NOT NULL,
  scope jsonb NOT NULL,
  metrics_version text NOT NULL,
  status text NOT NULL,
  token_count bigint NOT NULL
);

ALTER TABLE app_private.insight_runs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.insight_runs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.insight_runs IS 'metadata only';

CREATE TABLE app_private.approval_policies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  action text NOT NULL,
  rule jsonb NOT NULL,
  effective_at timestamptz NOT NULL,
  UNIQUE (business_id,action,effective_at)
);

ALTER TABLE app_private.approval_policies ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.approval_policies FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.approval_policies IS 'typed, threshold; dual exceptions forbidden';

CREATE TABLE app_private.approval_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  entity_version bigint NOT NULL,
  action text NOT NULL,
  outlet_id uuid,
  payload jsonb NOT NULL,
  payload_hash text NOT NULL,
  requester_id uuid NOT NULL,
  approver_id uuid,
  status text NOT NULL,
  expires_at timestamptz NOT NULL,
  reason text NOT NULL,
  CHECK (entity_version>0)
);

ALTER TABLE app_private.approval_requests ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.approval_requests FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.approval_requests IS 'bind exact command';

CREATE TABLE app_private.approval_consumptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  approval_id uuid NOT NULL,
  event_key uuid NOT NULL,
  consumed_at timestamptz NOT NULL,
  UNIQUE (business_id,approval_id),
  UNIQUE (business_id,event_key)
);

ALTER TABLE app_private.approval_consumptions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.approval_consumptions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.approval_consumptions IS 'atomic once';

CREATE TABLE app_private.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  actor_id uuid,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  request_id text NOT NULL,
  reason text,
  before_redacted jsonb,
  after_redacted jsonb,
  event_at timestamptz NOT NULL
);

ALTER TABLE app_private.audit_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.audit_logs FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.audit_logs IS 'append';

CREATE TABLE app_private.audit_archive_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  from_at timestamptz NOT NULL,
  to_at timestamptz NOT NULL,
  hash text NOT NULL,
  archive_file_id uuid NOT NULL,
  UNIQUE (business_id,hash)
);

ALTER TABLE app_private.audit_archive_batches ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.audit_archive_batches FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.audit_archive_batches IS 'tamper evidence';

CREATE TABLE app_private.command_keys (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  operation text NOT NULL,
  client_id uuid NOT NULL,
  payload_hash text NOT NULL,
  result_ref uuid,
  response jsonb NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,operation,client_id)
);

ALTER TABLE app_private.command_keys ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.command_keys FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.command_keys IS 'durable; scope recheck';

CREATE TABLE app_private.idempotency_keys (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  actor_id uuid NOT NULL,
  operation text NOT NULL,
  key uuid NOT NULL,
  payload_hash text NOT NULL,
  response jsonb NOT NULL,
  expires_at timestamptz NOT NULL,
  UNIQUE (business_id,actor_id,operation,key)
);

ALTER TABLE app_private.idempotency_keys ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.idempotency_keys FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.idempotency_keys IS 'short retry cache only';

CREATE TABLE app_private.tracking_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  order_id uuid NOT NULL,
  token_hash text NOT NULL,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  UNIQUE (business_id,token_hash)
);

ALTER TABLE app_private.tracking_tokens ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.tracking_tokens FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.tracking_tokens IS 'hash not raw';

CREATE TABLE app_private.tracking_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  token_id uuid NOT NULL,
  session_hash text NOT NULL,
  expires_at timestamptz NOT NULL,
  verified_at timestamptz,
  UNIQUE (business_id,session_hash)
);

ALTER TABLE app_private.tracking_sessions ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.tracking_sessions FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.tracking_sessions IS 'short-lived';

CREATE TABLE app_private.files (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  owner_id uuid NOT NULL,
  object_key text NOT NULL,
  mime text NOT NULL,
  size bigint NOT NULL,
  status text NOT NULL,
  expires_at timestamptz,
  UNIQUE (business_id,object_key),
  CHECK (size BETWEEN 1 AND 5242880)
);

ALTER TABLE app_private.files ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.files FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.files IS 'private staged scan';

CREATE TABLE app_private.imports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  type text NOT NULL,
  file_id uuid NOT NULL,
  status text NOT NULL,
  result jsonb NOT NULL,
  owner_id uuid NOT NULL
);

ALTER TABLE app_private.imports ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.imports FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.imports IS 'versioned template';

CREATE TABLE app_private.import_rows (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  import_id uuid NOT NULL,
  row_no bigint NOT NULL,
  data jsonb NOT NULL,
  error text,
  UNIQUE (business_id,import_id,row_no)
);

ALTER TABLE app_private.import_rows ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.import_rows FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.import_rows IS 'preview';

CREATE TABLE app_private.exports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  type text NOT NULL,
  filters jsonb NOT NULL,
  status text NOT NULL,
  file_id uuid,
  owner_id uuid NOT NULL,
  expires_at timestamptz
);

ALTER TABLE app_private.exports ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.exports FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.exports IS 'permission recheck';

CREATE TABLE app_private.privacy_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  subject_type text NOT NULL,
  subject_id uuid NOT NULL,
  type text NOT NULL,
  verification_status text NOT NULL,
  status text NOT NULL,
  resolution text,
  file_id uuid,
  resolved_at timestamptz
);

ALTER TABLE app_private.privacy_requests ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.privacy_requests FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.privacy_requests IS 'typed subject check; legal hold';

CREATE TABLE app_private.privacy_tombstones (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  subject_type text NOT NULL,
  subject_id uuid NOT NULL,
  request_id uuid NOT NULL,
  event_at timestamptz NOT NULL,
  UNIQUE (business_id,request_id)
);

ALTER TABLE app_private.privacy_tombstones ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.privacy_tombstones FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.privacy_tombstones IS 'replay before restore online';

CREATE TABLE app_private.legal_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  subject_type text NOT NULL,
  subject_id uuid NOT NULL,
  reason text NOT NULL,
  expires_at timestamptz
);

ALTER TABLE app_private.legal_holds ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.legal_holds FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.legal_holds IS 'restricted';

CREATE TABLE app_private.sync_devices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  device_id uuid NOT NULL,
  status text NOT NULL,
  last_seen_at timestamptz NOT NULL,
  UNIQUE (business_id,user_id,device_id)
);

ALTER TABLE app_private.sync_devices ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.sync_devices FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.sync_devices IS 'revocation';

CREATE TABLE app_private.sync_operations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  device_id uuid NOT NULL,
  client_op_id uuid NOT NULL,
  payload_hash text NOT NULL,
  payload jsonb NOT NULL,
  status text NOT NULL,
  UNIQUE (business_id,device_id,client_op_id)
);

ALTER TABLE app_private.sync_operations ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.sync_operations FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.sync_operations IS 'draft only';

CREATE TABLE app_private.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  requester_id uuid NOT NULL,
  subject text NOT NULL,
  status text NOT NULL
);

ALTER TABLE app_private.support_tickets ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.support_tickets FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.support_tickets IS 'tenant';

CREATE TABLE app_private.support_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  ticket_id uuid NOT NULL,
  actor_id uuid NOT NULL,
  message text NOT NULL,
  file_ids jsonb NOT NULL
);

ALTER TABLE app_private.support_messages ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.support_messages FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.support_messages IS 'scoped';

CREATE TABLE app_private.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL,
  UNIQUE (business_id,id),
  created_at timestamptz NOT NULL DEFAULT now(),
  version bigint NOT NULL DEFAULT 1 CHECK (version>0),
  user_id uuid NOT NULL,
  event_id uuid NOT NULL,
  read_at timestamptz,
  link text NOT NULL,
  UNIQUE (business_id,user_id,event_id)
);

ALTER TABLE app_private.notifications ENABLE ROW LEVEL SECURITY;

ALTER TABLE app_private.notifications FORCE ROW LEVEL SECURITY;

COMMENT ON TABLE app_private.notifications IS 'link allowlist';

ALTER TABLE app_private.businesses ADD CONSTRAINT fk_0001 FOREIGN KEY (bootstrap_actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.platform_admins ADD CONSTRAINT fk_0002 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.policy_consents ADD CONSTRAINT fk_0003 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.session_registry ADD CONSTRAINT fk_0004 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.mfa_recovery_codes ADD CONSTRAINT fk_0005 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.plan_entitlements ADD CONSTRAINT fk_0006 FOREIGN KEY (plan_id) REFERENCES app_private.plans (id) ON DELETE RESTRICT;

ALTER TABLE app_private.business_members ADD CONSTRAINT fk_0007 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.business_members ADD CONSTRAINT fk_0008 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.roles ADD CONSTRAINT fk_0009 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_roles ADD CONSTRAINT fk_0010 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_roles ADD CONSTRAINT fk_0011 FOREIGN KEY (business_id,member_id) REFERENCES app_private.business_members (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_roles ADD CONSTRAINT fk_0012 FOREIGN KEY (business_id,role_id) REFERENCES app_private.roles (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_outlets ADD CONSTRAINT fk_0013 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_outlets ADD CONSTRAINT fk_0014 FOREIGN KEY (business_id,member_id) REFERENCES app_private.business_members (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.member_outlets ADD CONSTRAINT fk_0015 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.role_permissions ADD CONSTRAINT fk_0016 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.role_permissions ADD CONSTRAINT fk_0017 FOREIGN KEY (business_id,role_id) REFERENCES app_private.roles (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.role_permissions ADD CONSTRAINT fk_0018 FOREIGN KEY (permission_id) REFERENCES app_private.permissions (id) ON DELETE RESTRICT;

ALTER TABLE app_private.invitations ADD CONSTRAINT fk_0019 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.invitations ADD CONSTRAINT fk_0020 FOREIGN KEY (business_id,role_id) REFERENCES app_private.roles (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.invitations ADD CONSTRAINT fk_0021 FOREIGN KEY (accepted_by) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.business_setting_versions ADD CONSTRAINT fk_0022 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlets ADD CONSTRAINT fk_0023 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlets ADD CONSTRAINT fk_0024 FOREIGN KEY (business_id,workshop_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlet_calendars ADD CONSTRAINT fk_0025 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlet_calendars ADD CONSTRAINT fk_0026 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlet_calendar_exceptions ADD CONSTRAINT fk_0027 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.outlet_calendar_exceptions ADD CONSTRAINT fk_0028 FOREIGN KEY (business_id,calendar_id) REFERENCES app_private.outlet_calendars (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_categories ADD CONSTRAINT fk_0029 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.services ADD CONSTRAINT fk_0030 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.services ADD CONSTRAINT fk_0031 FOREIGN KEY (business_id,category_id) REFERENCES app_private.service_categories (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_stage_versions ADD CONSTRAINT fk_0032 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_stage_versions ADD CONSTRAINT fk_0033 FOREIGN KEY (business_id,service_id) REFERENCES app_private.services (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_stages ADD CONSTRAINT fk_0034 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_stages ADD CONSTRAINT fk_0035 FOREIGN KEY (business_id,stage_version_id) REFERENCES app_private.service_stage_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_prices ADD CONSTRAINT fk_0036 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_prices ADD CONSTRAINT fk_0037 FOREIGN KEY (business_id,service_id) REFERENCES app_private.services (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.service_prices ADD CONSTRAINT fk_0038 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.perfumes ADD CONSTRAINT fk_0039 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.racks ADD CONSTRAINT fk_0040 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.racks ADD CONSTRAINT fk_0041 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customers ADD CONSTRAINT fk_0042 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_tags ADD CONSTRAINT fk_0043 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_tag_links ADD CONSTRAINT fk_0044 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_tag_links ADD CONSTRAINT fk_0045 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_tag_links ADD CONSTRAINT fk_0046 FOREIGN KEY (business_id,tag_id) REFERENCES app_private.customer_tags (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_preferences ADD CONSTRAINT fk_0047 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_preferences ADD CONSTRAINT fk_0048 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.consent_events ADD CONSTRAINT fk_0049 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.consent_events ADD CONSTRAINT fk_0050 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.consent_events ADD CONSTRAINT fk_0051 FOREIGN KEY (business_id,evidence_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_aliases ADD CONSTRAINT fk_0052 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_aliases ADD CONSTRAINT fk_0053 FOREIGN KEY (business_id,source_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_aliases ADD CONSTRAINT fk_0054 FOREIGN KEY (business_id,target_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.quotes ADD CONSTRAINT fk_0055 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.quotes ADD CONSTRAINT fk_0056 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.quotes ADD CONSTRAINT fk_0057 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.orders ADD CONSTRAINT fk_0058 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.orders ADD CONSTRAINT fk_0059 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.orders ADD CONSTRAINT fk_0060 FOREIGN KEY (business_id,release_outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.orders ADD CONSTRAINT fk_0061 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.orders ADD CONSTRAINT fk_0062 FOREIGN KEY (business_id,quote_id) REFERENCES app_private.quotes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0063 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0064 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0065 FOREIGN KEY (business_id,service_id) REFERENCES app_private.services (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0066 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0067 FOREIGN KEY (business_id,stage_version_id) REFERENCES app_private.service_stage_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_items ADD CONSTRAINT fk_0068 FOREIGN KEY (business_id,perfume_id) REFERENCES app_private.perfumes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_counters ADD CONSTRAINT fk_0069 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_counters ADD CONSTRAINT fk_0070 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_status_history ADD CONSTRAINT fk_0071 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_status_history ADD CONSTRAINT fk_0072 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_status_history ADD CONSTRAINT fk_0073 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_adjustments ADD CONSTRAINT fk_0074 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_adjustments ADD CONSTRAINT fk_0075 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.order_adjustments ADD CONSTRAINT fk_0076 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.adjustment_lines ADD CONSTRAINT fk_0077 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.adjustment_lines ADD CONSTRAINT fk_0078 FOREIGN KEY (business_id,adjustment_id) REFERENCES app_private.order_adjustments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.adjustment_lines ADD CONSTRAINT fk_0079 FOREIGN KEY (business_id,item_id) REFERENCES app_private.order_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.invoices ADD CONSTRAINT fk_0080 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.invoices ADD CONSTRAINT fk_0081 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.invoices ADD CONSTRAINT fk_0082 FOREIGN KEY (business_id,machine_session_id) REFERENCES app_private.machine_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.invoices ADD CONSTRAINT fk_0083 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.credit_notes ADD CONSTRAINT fk_0084 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.credit_notes ADD CONSTRAINT fk_0085 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.credit_notes ADD CONSTRAINT fk_0086 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.debit_notes ADD CONSTRAINT fk_0087 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.debit_notes ADD CONSTRAINT fk_0088 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.debit_notes ADD CONSTRAINT fk_0089 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.write_offs ADD CONSTRAINT fk_0090 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.write_offs ADD CONSTRAINT fk_0091 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.write_offs ADD CONSTRAINT fk_0092 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.receivables ADD CONSTRAINT fk_0093 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.receivables ADD CONSTRAINT fk_0094 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_batches ADD CONSTRAINT fk_0095 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_batches ADD CONSTRAINT fk_0096 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_batch_items ADD CONSTRAINT fk_0097 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_batch_items ADD CONSTRAINT fk_0098 FOREIGN KEY (business_id,batch_id) REFERENCES app_private.billing_batches (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_batch_items ADD CONSTRAINT fk_0099 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_methods ADD CONSTRAINT fk_0100 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_method_versions ADD CONSTRAINT fk_0101 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_method_versions ADD CONSTRAINT fk_0102 FOREIGN KEY (business_id,method_id) REFERENCES app_private.payment_methods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_method_versions ADD CONSTRAINT fk_0103 FOREIGN KEY (business_id,account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payments ADD CONSTRAINT fk_0104 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payments ADD CONSTRAINT fk_0105 FOREIGN KEY (business_id,method_version_id) REFERENCES app_private.payment_method_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payments ADD CONSTRAINT fk_0106 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payments ADD CONSTRAINT fk_0107 FOREIGN KEY (business_id,cash_session_id) REFERENCES app_private.cash_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocations ADD CONSTRAINT fk_0108 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocations ADD CONSTRAINT fk_0109 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocations ADD CONSTRAINT fk_0110 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocations ADD CONSTRAINT fk_0111 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocation_reversals ADD CONSTRAINT fk_0112 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocation_reversals ADD CONSTRAINT fk_0113 FOREIGN KEY (business_id,allocation_id) REFERENCES app_private.payment_allocations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocation_reversals ADD CONSTRAINT fk_0114 FOREIGN KEY (business_id,refund_id) REFERENCES app_private.refunds (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_allocation_reversals ADD CONSTRAINT fk_0115 FOREIGN KEY (business_id,credit_note_id) REFERENCES app_private.credit_notes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_intents ADD CONSTRAINT fk_0116 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_intents ADD CONSTRAINT fk_0117 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_intents ADD CONSTRAINT fk_0118 FOREIGN KEY (business_id,method_id) REFERENCES app_private.payment_methods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payment_intents ADD CONSTRAINT fk_0119 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refund_obligations ADD CONSTRAINT fk_0120 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.refund_obligations ADD CONSTRAINT fk_0121 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refund_obligations ADD CONSTRAINT fk_0122 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refund_obligations ADD CONSTRAINT fk_0123 FOREIGN KEY (business_id,credit_note_id) REFERENCES app_private.credit_notes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0124 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0125 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0126 FOREIGN KEY (business_id,obligation_id) REFERENCES app_private.refund_obligations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0127 FOREIGN KEY (business_id,credit_note_id) REFERENCES app_private.credit_notes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0128 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.refunds ADD CONSTRAINT fk_0129 FOREIGN KEY (business_id,cash_session_id) REFERENCES app_private.cash_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.memberships ADD CONSTRAINT fk_0130 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.membership_versions ADD CONSTRAINT fk_0131 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.membership_versions ADD CONSTRAINT fk_0132 FOREIGN KEY (business_id,membership_id) REFERENCES app_private.memberships (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_memberships ADD CONSTRAINT fk_0133 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_memberships ADD CONSTRAINT fk_0134 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_memberships ADD CONSTRAINT fk_0135 FOREIGN KEY (business_id,membership_version_id) REFERENCES app_private.membership_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.customer_memberships ADD CONSTRAINT fk_0136 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallets ADD CONSTRAINT fk_0137 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallets ADD CONSTRAINT fk_0138 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_lots ADD CONSTRAINT fk_0139 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_lots ADD CONSTRAINT fk_0140 FOREIGN KEY (business_id,wallet_id) REFERENCES app_private.wallets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_lots ADD CONSTRAINT fk_0141 FOREIGN KEY (business_id,source_payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_transactions ADD CONSTRAINT fk_0142 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_transactions ADD CONSTRAINT fk_0143 FOREIGN KEY (business_id,wallet_id) REFERENCES app_private.wallets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_transactions ADD CONSTRAINT fk_0144 FOREIGN KEY (business_id,source_payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_transactions ADD CONSTRAINT fk_0145 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_allocations ADD CONSTRAINT fk_0146 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_allocations ADD CONSTRAINT fk_0147 FOREIGN KEY (business_id,lot_id) REFERENCES app_private.wallet_lots (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_allocations ADD CONSTRAINT fk_0148 FOREIGN KEY (business_id,transaction_id) REFERENCES app_private.wallet_transactions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_reservations ADD CONSTRAINT fk_0149 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_reservations ADD CONSTRAINT fk_0150 FOREIGN KEY (business_id,wallet_id) REFERENCES app_private.wallets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.wallet_reservations ADD CONSTRAINT fk_0151 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.deposit_packages ADD CONSTRAINT fk_0152 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_tasks ADD CONSTRAINT fk_0153 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_tasks ADD CONSTRAINT fk_0154 FOREIGN KEY (business_id,order_item_id) REFERENCES app_private.order_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_tasks ADD CONSTRAINT fk_0155 FOREIGN KEY (business_id,workshop_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_tasks ADD CONSTRAINT fk_0156 FOREIGN KEY (business_id,assigned_employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_logs ADD CONSTRAINT fk_0157 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_logs ADD CONSTRAINT fk_0158 FOREIGN KEY (business_id,task_id) REFERENCES app_private.production_tasks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_logs ADD CONSTRAINT fk_0159 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.task_intervals ADD CONSTRAINT fk_0160 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.task_intervals ADD CONSTRAINT fk_0161 FOREIGN KEY (business_id,task_id) REFERENCES app_private.production_tasks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_measurements ADD CONSTRAINT fk_0162 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.production_measurements ADD CONSTRAINT fk_0163 FOREIGN KEY (business_id,task_id) REFERENCES app_private.production_tasks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.qc_results ADD CONSTRAINT fk_0164 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.qc_results ADD CONSTRAINT fk_0165 FOREIGN KEY (business_id,task_id) REFERENCES app_private.production_tasks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.qc_check_results ADD CONSTRAINT fk_0166 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.qc_check_results ADD CONSTRAINT fk_0167 FOREIGN KEY (business_id,qc_id) REFERENCES app_private.qc_results (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.qc_check_results ADD CONSTRAINT fk_0168 FOREIGN KEY (business_id,file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.packages ADD CONSTRAINT fk_0169 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.packages ADD CONSTRAINT fk_0170 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.packages ADD CONSTRAINT fk_0171 FOREIGN KEY (business_id,current_outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.packages ADD CONSTRAINT fk_0172 FOREIGN KEY (business_id,current_courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.packages ADD CONSTRAINT fk_0173 FOREIGN KEY (business_id,rack_id) REFERENCES app_private.racks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_items ADD CONSTRAINT fk_0174 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_items ADD CONSTRAINT fk_0175 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_items ADD CONSTRAINT fk_0176 FOREIGN KEY (business_id,order_item_id) REFERENCES app_private.order_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_lineage ADD CONSTRAINT fk_0177 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_lineage ADD CONSTRAINT fk_0178 FOREIGN KEY (business_id,parent_package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.package_lineage ADD CONSTRAINT fk_0179 FOREIGN KEY (business_id,child_package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0180 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0181 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0182 FOREIGN KEY (business_id,from_outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0183 FOREIGN KEY (business_id,to_outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0184 FOREIGN KEY (business_id,from_courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.custody_events ADD CONSTRAINT fk_0185 FOREIGN KEY (business_id,to_courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.handovers ADD CONSTRAINT fk_0186 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.handovers ADD CONSTRAINT fk_0187 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.handovers ADD CONSTRAINT fk_0188 FOREIGN KEY (business_id,proof_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.handovers ADD CONSTRAINT fk_0189 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.handover_items ADD CONSTRAINT fk_0190 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.handover_items ADD CONSTRAINT fk_0191 FOREIGN KEY (business_id,handover_id) REFERENCES app_private.handovers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.handover_items ADD CONSTRAINT fk_0192 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incidents ADD CONSTRAINT fk_0193 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.incidents ADD CONSTRAINT fk_0194 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incidents ADD CONSTRAINT fk_0195 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incidents ADD CONSTRAINT fk_0196 FOREIGN KEY (business_id,evidence_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0197 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0198 FOREIGN KEY (business_id,incident_id) REFERENCES app_private.incidents (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0199 FOREIGN KEY (business_id,credit_note_id) REFERENCES app_private.credit_notes (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0200 FOREIGN KEY (business_id,refund_obligation_id) REFERENCES app_private.refund_obligations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0201 FOREIGN KEY (business_id,expense_id) REFERENCES app_private.expenses (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.incident_resolutions ADD CONSTRAINT fk_0202 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipments ADD CONSTRAINT fk_0203 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipments ADD CONSTRAINT fk_0204 FOREIGN KEY (business_id,origin_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipments ADD CONSTRAINT fk_0205 FOREIGN KEY (business_id,destination_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipments ADD CONSTRAINT fk_0206 FOREIGN KEY (business_id,courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipment_items ADD CONSTRAINT fk_0207 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipment_items ADD CONSTRAINT fk_0208 FOREIGN KEY (business_id,shipment_id) REFERENCES app_private.shipments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shipment_items ADD CONSTRAINT fk_0209 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.deliveries ADD CONSTRAINT fk_0210 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.deliveries ADD CONSTRAINT fk_0211 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.deliveries ADD CONSTRAINT fk_0212 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.deliveries ADD CONSTRAINT fk_0213 FOREIGN KEY (business_id,courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_slots ADD CONSTRAINT fk_0214 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_slots ADD CONSTRAINT fk_0215 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_legs ADD CONSTRAINT fk_0216 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_legs ADD CONSTRAINT fk_0217 FOREIGN KEY (business_id,delivery_id) REFERENCES app_private.deliveries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_legs ADD CONSTRAINT fk_0218 FOREIGN KEY (business_id,slot_id) REFERENCES app_private.delivery_slots (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_events ADD CONSTRAINT fk_0219 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_events ADD CONSTRAINT fk_0220 FOREIGN KEY (business_id,delivery_id) REFERENCES app_private.deliveries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_events ADD CONSTRAINT fk_0221 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.delivery_events ADD CONSTRAINT fk_0222 FOREIGN KEY (business_id,proof_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_collections ADD CONSTRAINT fk_0223 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_collections ADD CONSTRAINT fk_0224 FOREIGN KEY (business_id,delivery_id) REFERENCES app_private.deliveries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_collections ADD CONSTRAINT fk_0225 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_collections ADD CONSTRAINT fk_0226 FOREIGN KEY (business_id,courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittances ADD CONSTRAINT fk_0227 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittances ADD CONSTRAINT fk_0228 FOREIGN KEY (business_id,courier_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittances ADD CONSTRAINT fk_0229 FOREIGN KEY (business_id,receive_account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittance_items ADD CONSTRAINT fk_0230 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittance_items ADD CONSTRAINT fk_0231 FOREIGN KEY (business_id,remittance_id) REFERENCES app_private.cod_remittances (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cod_remittance_items ADD CONSTRAINT fk_0232 FOREIGN KEY (business_id,collection_id) REFERENCES app_private.cod_collections (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.accounts ADD CONSTRAINT fk_0233 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.accounts ADD CONSTRAINT fk_0234 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.accounting_periods ADD CONSTRAINT fk_0235 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.period_closures ADD CONSTRAINT fk_0236 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.period_closures ADD CONSTRAINT fk_0237 FOREIGN KEY (business_id,period_id) REFERENCES app_private.accounting_periods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.period_closures ADD CONSTRAINT fk_0238 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_entries ADD CONSTRAINT fk_0239 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_entries ADD CONSTRAINT fk_0240 FOREIGN KEY (business_id,period_id) REFERENCES app_private.accounting_periods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_entries ADD CONSTRAINT fk_0241 FOREIGN KEY (business_id,reversal_of) REFERENCES app_private.journal_entries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_lines ADD CONSTRAINT fk_0242 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_lines ADD CONSTRAINT fk_0243 FOREIGN KEY (business_id,entry_id) REFERENCES app_private.journal_entries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_lines ADD CONSTRAINT fk_0244 FOREIGN KEY (business_id,account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.journal_lines ADD CONSTRAINT fk_0245 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_sessions ADD CONSTRAINT fk_0246 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_sessions ADD CONSTRAINT fk_0247 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_sessions ADD CONSTRAINT fk_0248 FOREIGN KEY (cashier_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_sessions ADD CONSTRAINT fk_0249 FOREIGN KEY (business_id,source_account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_movements ADD CONSTRAINT fk_0250 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_movements ADD CONSTRAINT fk_0251 FOREIGN KEY (business_id,session_id) REFERENCES app_private.cash_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_movements ADD CONSTRAINT fk_0252 FOREIGN KEY (business_id,entry_id) REFERENCES app_private.journal_entries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shift_closures ADD CONSTRAINT fk_0253 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.shift_closures ADD CONSTRAINT fk_0254 FOREIGN KEY (business_id,session_id) REFERENCES app_private.cash_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.shift_closures ADD CONSTRAINT fk_0255 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_transfers ADD CONSTRAINT fk_0256 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_transfers ADD CONSTRAINT fk_0257 FOREIGN KEY (business_id,from_account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_transfers ADD CONSTRAINT fk_0258 FOREIGN KEY (business_id,to_account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.cash_transfers ADD CONSTRAINT fk_0259 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.equity_events ADD CONSTRAINT fk_0260 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.equity_events ADD CONSTRAINT fk_0261 FOREIGN KEY (business_id,account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.equity_events ADD CONSTRAINT fk_0262 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expenses ADD CONSTRAINT fk_0263 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.expenses ADD CONSTRAINT fk_0264 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expenses ADD CONSTRAINT fk_0265 FOREIGN KEY (business_id,account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expenses ADD CONSTRAINT fk_0266 FOREIGN KEY (business_id,proof_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expenses ADD CONSTRAINT fk_0267 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expense_payments ADD CONSTRAINT fk_0268 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.expense_payments ADD CONSTRAINT fk_0269 FOREIGN KEY (business_id,expense_id) REFERENCES app_private.expenses (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expense_payments ADD CONSTRAINT fk_0270 FOREIGN KEY (business_id,method_id) REFERENCES app_private.payment_methods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.expense_payments ADD CONSTRAINT fk_0271 FOREIGN KEY (business_id,cash_session_id) REFERENCES app_private.cash_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.merchant_accounts ADD CONSTRAINT fk_0272 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlements ADD CONSTRAINT fk_0273 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlements ADD CONSTRAINT fk_0274 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlement_items ADD CONSTRAINT fk_0275 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlement_items ADD CONSTRAINT fk_0276 FOREIGN KEY (business_id,settlement_id) REFERENCES app_private.settlements (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlement_items ADD CONSTRAINT fk_0277 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.settlement_items ADD CONSTRAINT fk_0278 FOREIGN KEY (business_id,refund_id) REFERENCES app_private.refunds (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.reconciliations ADD CONSTRAINT fk_0279 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.reconciliations ADD CONSTRAINT fk_0280 FOREIGN KEY (business_id,settlement_id) REFERENCES app_private.settlements (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.reconciliations ADD CONSTRAINT fk_0281 FOREIGN KEY (business_id,journal_entry_id) REFERENCES app_private.journal_entries (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_terminals ADD CONSTRAINT fk_0282 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_terminals ADD CONSTRAINT fk_0283 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_terminals ADD CONSTRAINT fk_0284 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_transactions ADD CONSTRAINT fk_0285 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_transactions ADD CONSTRAINT fk_0286 FOREIGN KEY (business_id,terminal_id) REFERENCES app_private.edc_terminals (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_transactions ADD CONSTRAINT fk_0287 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_transactions ADD CONSTRAINT fk_0288 FOREIGN KEY (business_id,payment_id) REFERENCES app_private.payments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.edc_transactions ADD CONSTRAINT fk_0289 FOREIGN KEY (business_id,file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.merchant_withdrawals ADD CONSTRAINT fk_0290 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.merchant_withdrawals ADD CONSTRAINT fk_0291 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.merchant_withdrawals ADD CONSTRAINT fk_0292 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.products ADD CONSTRAINT fk_0293 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.suppliers ADD CONSTRAINT fk_0294 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.uom_conversions ADD CONSTRAINT fk_0295 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.uom_conversions ADD CONSTRAINT fk_0296 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.supplier_products ADD CONSTRAINT fk_0297 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.supplier_products ADD CONSTRAINT fk_0298 FOREIGN KEY (business_id,supplier_id) REFERENCES app_private.suppliers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.supplier_products ADD CONSTRAINT fk_0299 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_locations ADD CONSTRAINT fk_0300 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_locations ADD CONSTRAINT fk_0301 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_locations ADD CONSTRAINT fk_0302 FOREIGN KEY (business_id,transfer_id) REFERENCES app_private.stock_transfers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_balances ADD CONSTRAINT fk_0303 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_balances ADD CONSTRAINT fk_0304 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_balances ADD CONSTRAINT fk_0305 FOREIGN KEY (business_id,location_id) REFERENCES app_private.stock_locations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_movements ADD CONSTRAINT fk_0306 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_movements ADD CONSTRAINT fk_0307 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_movements ADD CONSTRAINT fk_0308 FOREIGN KEY (business_id,location_id) REFERENCES app_private.stock_locations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_return_allocations ADD CONSTRAINT fk_0309 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_return_allocations ADD CONSTRAINT fk_0310 FOREIGN KEY (business_id,original_movement_id) REFERENCES app_private.stock_movements (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_return_allocations ADD CONSTRAINT fk_0311 FOREIGN KEY (business_id,return_movement_id) REFERENCES app_private.stock_movements (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_orders ADD CONSTRAINT fk_0312 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_orders ADD CONSTRAINT fk_0313 FOREIGN KEY (business_id,supplier_id) REFERENCES app_private.suppliers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_orders ADD CONSTRAINT fk_0314 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_items ADD CONSTRAINT fk_0315 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_items ADD CONSTRAINT fk_0316 FOREIGN KEY (business_id,purchase_id) REFERENCES app_private.purchase_orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_items ADD CONSTRAINT fk_0317 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_receipts ADD CONSTRAINT fk_0318 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.purchase_receipts ADD CONSTRAINT fk_0319 FOREIGN KEY (business_id,purchase_item_id) REFERENCES app_private.purchase_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.supplier_invoices ADD CONSTRAINT fk_0320 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.supplier_invoices ADD CONSTRAINT fk_0321 FOREIGN KEY (business_id,purchase_id) REFERENCES app_private.purchase_orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfers ADD CONSTRAINT fk_0322 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfers ADD CONSTRAINT fk_0323 FOREIGN KEY (business_id,origin_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfers ADD CONSTRAINT fk_0324 FOREIGN KEY (business_id,destination_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfer_items ADD CONSTRAINT fk_0325 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfer_items ADD CONSTRAINT fk_0326 FOREIGN KEY (business_id,transfer_id) REFERENCES app_private.stock_transfers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfer_items ADD CONSTRAINT fk_0327 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfer_events ADD CONSTRAINT fk_0328 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_transfer_events ADD CONSTRAINT fk_0329 FOREIGN KEY (business_id,transfer_item_id) REFERENCES app_private.stock_transfer_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_counts ADD CONSTRAINT fk_0330 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_counts ADD CONSTRAINT fk_0331 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_count_items ADD CONSTRAINT fk_0332 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_count_items ADD CONSTRAINT fk_0333 FOREIGN KEY (business_id,count_id) REFERENCES app_private.stock_counts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.stock_count_items ADD CONSTRAINT fk_0334 FOREIGN KEY (business_id,product_id) REFERENCES app_private.products (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employees ADD CONSTRAINT fk_0335 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employees ADD CONSTRAINT fk_0336 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_assignments ADD CONSTRAINT fk_0337 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_assignments ADD CONSTRAINT fk_0338 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_assignments ADD CONSTRAINT fk_0339 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.work_shifts ADD CONSTRAINT fk_0340 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.work_shifts ADD CONSTRAINT fk_0341 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendances ADD CONSTRAINT fk_0342 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendances ADD CONSTRAINT fk_0343 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendances ADD CONSTRAINT fk_0344 FOREIGN KEY (business_id,shift_id) REFERENCES app_private.work_shifts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendance_corrections ADD CONSTRAINT fk_0345 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendance_corrections ADD CONSTRAINT fk_0346 FOREIGN KEY (business_id,attendance_id) REFERENCES app_private.attendances (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.attendance_corrections ADD CONSTRAINT fk_0347 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.pay_rules ADD CONSTRAINT fk_0348 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.pay_rules ADD CONSTRAINT fk_0349 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.pay_rules ADD CONSTRAINT fk_0350 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.commission_events ADD CONSTRAINT fk_0351 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.commission_events ADD CONSTRAINT fk_0352 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.commission_events ADD CONSTRAINT fk_0353 FOREIGN KEY (business_id,pay_rule_id) REFERENCES app_private.pay_rules (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.commission_events ADD CONSTRAINT fk_0354 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.commission_events ADD CONSTRAINT fk_0355 FOREIGN KEY (business_id,task_id) REFERENCES app_private.production_tasks (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loans ADD CONSTRAINT fk_0356 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loans ADD CONSTRAINT fk_0357 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loans ADD CONSTRAINT fk_0358 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loan_schedules ADD CONSTRAINT fk_0359 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loan_schedules ADD CONSTRAINT fk_0360 FOREIGN KEY (business_id,loan_id) REFERENCES app_private.employee_loans (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loan_movements ADD CONSTRAINT fk_0361 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.employee_loan_movements ADD CONSTRAINT fk_0362 FOREIGN KEY (business_id,loan_id) REFERENCES app_private.employee_loans (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payrolls ADD CONSTRAINT fk_0363 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_items ADD CONSTRAINT fk_0364 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_items ADD CONSTRAINT fk_0365 FOREIGN KEY (business_id,payroll_id) REFERENCES app_private.payrolls (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_items ADD CONSTRAINT fk_0366 FOREIGN KEY (business_id,employee_id) REFERENCES app_private.employees (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_components ADD CONSTRAINT fk_0367 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_components ADD CONSTRAINT fk_0368 FOREIGN KEY (business_id,payroll_item_id) REFERENCES app_private.payroll_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_components ADD CONSTRAINT fk_0369 FOREIGN KEY (business_id,commission_event_id) REFERENCES app_private.commission_events (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_payouts ADD CONSTRAINT fk_0370 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.payroll_payouts ADD CONSTRAINT fk_0371 FOREIGN KEY (business_id,payroll_item_id) REFERENCES app_private.payroll_items (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.promotions ADD CONSTRAINT fk_0372 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.promotion_versions ADD CONSTRAINT fk_0373 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.promotion_versions ADD CONSTRAINT fk_0374 FOREIGN KEY (business_id,promotion_id) REFERENCES app_private.promotions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.promo_accruals ADD CONSTRAINT fk_0375 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.promo_accruals ADD CONSTRAINT fk_0376 FOREIGN KEY (business_id,promotion_version_id) REFERENCES app_private.promotion_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.promo_accruals ADD CONSTRAINT fk_0377 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.promo_accruals ADD CONSTRAINT fk_0378 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.vouchers ADD CONSTRAINT fk_0379 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.vouchers ADD CONSTRAINT fk_0380 FOREIGN KEY (business_id,promotion_id) REFERENCES app_private.promotions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.voucher_redemptions ADD CONSTRAINT fk_0381 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.voucher_redemptions ADD CONSTRAINT fk_0382 FOREIGN KEY (business_id,voucher_id) REFERENCES app_private.vouchers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.voucher_redemptions ADD CONSTRAINT fk_0383 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.voucher_redemptions ADD CONSTRAINT fk_0384 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.referrals ADD CONSTRAINT fk_0385 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.referrals ADD CONSTRAINT fk_0386 FOREIGN KEY (business_id,referrer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.referral_attributions ADD CONSTRAINT fk_0387 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.referral_attributions ADD CONSTRAINT fk_0388 FOREIGN KEY (business_id,referral_id) REFERENCES app_private.referrals (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.referral_attributions ADD CONSTRAINT fk_0389 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.referral_attributions ADD CONSTRAINT fk_0390 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_rules ADD CONSTRAINT fk_0391 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_lots ADD CONSTRAINT fk_0392 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_lots ADD CONSTRAINT fk_0393 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_transactions ADD CONSTRAINT fk_0394 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_transactions ADD CONSTRAINT fk_0395 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_allocations ADD CONSTRAINT fk_0396 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_allocations ADD CONSTRAINT fk_0397 FOREIGN KEY (business_id,lot_id) REFERENCES app_private.loyalty_lots (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.loyalty_allocations ADD CONSTRAINT fk_0398 FOREIGN KEY (business_id,transaction_id) REFERENCES app_private.loyalty_transactions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.segments ADD CONSTRAINT fk_0399 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaigns ADD CONSTRAINT fk_0400 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaigns ADD CONSTRAINT fk_0401 FOREIGN KEY (business_id,segment_id) REFERENCES app_private.segments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaigns ADD CONSTRAINT fk_0402 FOREIGN KEY (business_id,template_id) REFERENCES app_private.notification_templates (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaign_recipients ADD CONSTRAINT fk_0403 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaign_recipients ADD CONSTRAINT fk_0404 FOREIGN KEY (business_id,campaign_id) REFERENCES app_private.campaigns (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.campaign_recipients ADD CONSTRAINT fk_0405 FOREIGN KEY (business_id,customer_id) REFERENCES app_private.customers (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.notification_templates ADD CONSTRAINT fk_0406 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.notification_template_versions ADD CONSTRAINT fk_0407 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.notification_template_versions ADD CONSTRAINT fk_0408 FOREIGN KEY (business_id,template_id) REFERENCES app_private.notification_templates (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.notification_logs ADD CONSTRAINT fk_0409 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.notification_logs ADD CONSTRAINT fk_0410 FOREIGN KEY (business_id,template_version_id) REFERENCES app_private.notification_template_versions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.provider_delivery_attempts ADD CONSTRAINT fk_0411 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.provider_delivery_attempts ADD CONSTRAINT fk_0412 FOREIGN KEY (business_id,notification_id) REFERENCES app_private.notification_logs (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.integrations ADD CONSTRAINT fk_0413 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.integrations ADD CONSTRAINT fk_0414 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.integration_versions ADD CONSTRAINT fk_0415 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.integration_versions ADD CONSTRAINT fk_0416 FOREIGN KEY (business_id,integration_id) REFERENCES app_private.integrations (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.outbox_events ADD CONSTRAINT fk_0417 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.webhook_events ADD CONSTRAINT fk_0418 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.webhook_events ADD CONSTRAINT fk_0419 FOREIGN KEY (business_id,merchant_id) REFERENCES app_private.merchant_accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.devices ADD CONSTRAINT fk_0420 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.devices ADD CONSTRAINT fk_0421 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.devices ADD CONSTRAINT fk_0422 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_jobs ADD CONSTRAINT fk_0423 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_jobs ADD CONSTRAINT fk_0424 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_jobs ADD CONSTRAINT fk_0425 FOREIGN KEY (business_id,package_id) REFERENCES app_private.packages (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_jobs ADD CONSTRAINT fk_0426 FOREIGN KEY (business_id,shipment_id) REFERENCES app_private.shipments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_jobs ADD CONSTRAINT fk_0427 FOREIGN KEY (business_id,device_id) REFERENCES app_private.devices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_attempts ADD CONSTRAINT fk_0428 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.print_attempts ADD CONSTRAINT fk_0429 FOREIGN KEY (business_id,job_id) REFERENCES app_private.print_jobs (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.receipt_revisions ADD CONSTRAINT fk_0430 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.receipt_revisions ADD CONSTRAINT fk_0431 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machines ADD CONSTRAINT fk_0432 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machines ADD CONSTRAINT fk_0433 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_programs ADD CONSTRAINT fk_0434 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_programs ADD CONSTRAINT fk_0435 FOREIGN KEY (business_id,machine_id) REFERENCES app_private.machines (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_device_epochs ADD CONSTRAINT fk_0436 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_device_epochs ADD CONSTRAINT fk_0437 FOREIGN KEY (business_id,machine_id) REFERENCES app_private.machines (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_sessions ADD CONSTRAINT fk_0438 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_sessions ADD CONSTRAINT fk_0439 FOREIGN KEY (business_id,machine_id) REFERENCES app_private.machines (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_sessions ADD CONSTRAINT fk_0440 FOREIGN KEY (business_id,program_id) REFERENCES app_private.machine_programs (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_sessions ADD CONSTRAINT fk_0441 FOREIGN KEY (business_id,invoice_id) REFERENCES app_private.invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_commands ADD CONSTRAINT fk_0442 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_commands ADD CONSTRAINT fk_0443 FOREIGN KEY (business_id,session_id) REFERENCES app_private.machine_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_commands ADD CONSTRAINT fk_0444 FOREIGN KEY (business_id,device_epoch_id) REFERENCES app_private.machine_device_epochs (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_events ADD CONSTRAINT fk_0445 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_events ADD CONSTRAINT fk_0446 FOREIGN KEY (business_id,session_id) REFERENCES app_private.machine_sessions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.machine_events ADD CONSTRAINT fk_0447 FOREIGN KEY (business_id,device_epoch_id) REFERENCES app_private.machine_device_epochs (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.investors ADD CONSTRAINT fk_0448 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.investors ADD CONSTRAINT fk_0449 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.investment_pools ADD CONSTRAINT fk_0450 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.investment_pools ADD CONSTRAINT fk_0451 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.investments ADD CONSTRAINT fk_0452 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.investments ADD CONSTRAINT fk_0453 FOREIGN KEY (business_id,investor_id) REFERENCES app_private.investors (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.investments ADD CONSTRAINT fk_0454 FOREIGN KEY (business_id,pool_id) REFERENCES app_private.investment_pools (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.investment_versions ADD CONSTRAINT fk_0455 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.investment_versions ADD CONSTRAINT fk_0456 FOREIGN KEY (business_id,investment_id) REFERENCES app_private.investments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_shares ADD CONSTRAINT fk_0457 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_shares ADD CONSTRAINT fk_0458 FOREIGN KEY (business_id,investment_id) REFERENCES app_private.investments (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_shares ADD CONSTRAINT fk_0459 FOREIGN KEY (business_id,period_id) REFERENCES app_private.accounting_periods (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_share_payouts ADD CONSTRAINT fk_0460 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_share_payouts ADD CONSTRAINT fk_0461 FOREIGN KEY (business_id,share_id) REFERENCES app_private.profit_shares (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.profit_share_payouts ADD CONSTRAINT fk_0462 FOREIGN KEY (business_id,account_id) REFERENCES app_private.accounts (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.subscriptions ADD CONSTRAINT fk_0463 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.subscriptions ADD CONSTRAINT fk_0464 FOREIGN KEY (plan_id) REFERENCES app_private.plans (id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_invoices ADD CONSTRAINT fk_0465 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_invoices ADD CONSTRAINT fk_0466 FOREIGN KEY (business_id,subscription_id) REFERENCES app_private.subscriptions (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_payment_events ADD CONSTRAINT fk_0467 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.billing_payment_events ADD CONSTRAINT fk_0468 FOREIGN KEY (business_id,billing_invoice_id) REFERENCES app_private.billing_invoices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.platform_support_grants ADD CONSTRAINT fk_0469 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.platform_support_grants ADD CONSTRAINT fk_0470 FOREIGN KEY (actor_id) REFERENCES app_private.platform_admins (id) ON DELETE RESTRICT;

ALTER TABLE app_private.platform_support_grants ADD CONSTRAINT fk_0471 FOREIGN KEY (approved_by) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.insight_runs ADD CONSTRAINT fk_0472 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.insight_runs ADD CONSTRAINT fk_0473 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_policies ADD CONSTRAINT fk_0474 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_requests ADD CONSTRAINT fk_0475 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_requests ADD CONSTRAINT fk_0476 FOREIGN KEY (business_id,outlet_id) REFERENCES app_private.outlets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_requests ADD CONSTRAINT fk_0477 FOREIGN KEY (requester_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_requests ADD CONSTRAINT fk_0478 FOREIGN KEY (approver_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_consumptions ADD CONSTRAINT fk_0479 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.approval_consumptions ADD CONSTRAINT fk_0480 FOREIGN KEY (business_id,approval_id) REFERENCES app_private.approval_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.audit_logs ADD CONSTRAINT fk_0481 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.audit_logs ADD CONSTRAINT fk_0482 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.audit_archive_batches ADD CONSTRAINT fk_0483 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.audit_archive_batches ADD CONSTRAINT fk_0484 FOREIGN KEY (business_id,archive_file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.command_keys ADD CONSTRAINT fk_0485 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.idempotency_keys ADD CONSTRAINT fk_0486 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.idempotency_keys ADD CONSTRAINT fk_0487 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.tracking_tokens ADD CONSTRAINT fk_0488 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.tracking_tokens ADD CONSTRAINT fk_0489 FOREIGN KEY (business_id,order_id) REFERENCES app_private.orders (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.tracking_sessions ADD CONSTRAINT fk_0490 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.tracking_sessions ADD CONSTRAINT fk_0491 FOREIGN KEY (business_id,token_id) REFERENCES app_private.tracking_tokens (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.files ADD CONSTRAINT fk_0492 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.files ADD CONSTRAINT fk_0493 FOREIGN KEY (owner_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.imports ADD CONSTRAINT fk_0494 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.imports ADD CONSTRAINT fk_0495 FOREIGN KEY (business_id,file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.imports ADD CONSTRAINT fk_0496 FOREIGN KEY (owner_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.import_rows ADD CONSTRAINT fk_0497 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.import_rows ADD CONSTRAINT fk_0498 FOREIGN KEY (business_id,import_id) REFERENCES app_private.imports (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.exports ADD CONSTRAINT fk_0499 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.exports ADD CONSTRAINT fk_0500 FOREIGN KEY (business_id,file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.exports ADD CONSTRAINT fk_0501 FOREIGN KEY (owner_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.privacy_requests ADD CONSTRAINT fk_0502 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.privacy_requests ADD CONSTRAINT fk_0503 FOREIGN KEY (business_id,file_id) REFERENCES app_private.files (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.privacy_tombstones ADD CONSTRAINT fk_0504 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.privacy_tombstones ADD CONSTRAINT fk_0505 FOREIGN KEY (business_id,request_id) REFERENCES app_private.privacy_requests (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.legal_holds ADD CONSTRAINT fk_0506 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.sync_devices ADD CONSTRAINT fk_0507 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.sync_devices ADD CONSTRAINT fk_0508 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.sync_operations ADD CONSTRAINT fk_0509 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.sync_operations ADD CONSTRAINT fk_0510 FOREIGN KEY (business_id,device_id) REFERENCES app_private.sync_devices (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.support_tickets ADD CONSTRAINT fk_0511 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.support_tickets ADD CONSTRAINT fk_0512 FOREIGN KEY (requester_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.support_messages ADD CONSTRAINT fk_0513 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.support_messages ADD CONSTRAINT fk_0514 FOREIGN KEY (business_id,ticket_id) REFERENCES app_private.support_tickets (business_id,id) ON DELETE RESTRICT;

ALTER TABLE app_private.support_messages ADD CONSTRAINT fk_0515 FOREIGN KEY (actor_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

ALTER TABLE app_private.notifications ADD CONSTRAINT fk_0516 FOREIGN KEY (business_id) REFERENCES app_private.businesses (id) ON DELETE RESTRICT;

ALTER TABLE app_private.notifications ADD CONSTRAINT fk_0517 FOREIGN KEY (user_id) REFERENCES app_private.profiles (id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX ux_merchant_global ON app_private.merchant_accounts(provider,merchant_ref);

CREATE UNIQUE INDEX ux_machine_device_global ON app_private.machines(device_id);

CREATE UNIQUE INDEX ux_open_drawer ON app_private.cash_sessions(business_id,outlet_id,drawer_code) WHERE status IN ('OPEN','CLOSING');

CREATE UNIQUE INDEX ux_active_machine ON app_private.machine_sessions(business_id,machine_id) WHERE status IN ('RESERVED','PAYMENT_PENDING','PAID','START_PENDING','RUNNING','STOP_PENDING','UNKNOWN');

CREATE UNIQUE INDEX ux_shipment_active_package ON app_private.shipment_items(business_id,package_id) WHERE status IN ('RESERVED','IN_TRANSIT');

CREATE UNIQUE INDEX ux_open_task_interval ON app_private.task_intervals(business_id,task_id) WHERE ended_at IS NULL;

CREATE UNIQUE INDEX ux_notification_dedup_nullsafe ON app_private.notification_logs(business_id,event_id,channel,recipient_ref,template_version_id) NULLS NOT DISTINCT;

CREATE UNIQUE INDEX ux_webhook_dedup_nullsafe ON app_private.webhook_events(business_id,provider,merchant_id,event_id) NULLS NOT DISTINCT;

CREATE INDEX ix_order_cursor ON app_private.orders(business_id,outlet_id,created_at,id);

CREATE INDEX ix_customer_phone ON app_private.customers(business_id,phone);

CREATE INDEX ix_task_queue ON app_private.production_tasks(business_id,workshop_id,status,priority,id);

CREATE INDEX ix_inbox_state ON app_private.webhook_events(business_id,status,received_at);

CREATE INDEX ix_outbox_ready ON app_private.outbox_events(business_id,status,next_attempt_at);

CREATE INDEX ix_ledger_date ON app_private.journal_entries(business_id,posting_date,status);

-- REQUIRED BEFORE IMPLEMENTATION: exclusion constraints for effective price/period overlap;

-- aggregate caps under row locks; balance checks and immutable posted journals; order/custody reducer;

-- auth.users FK for profiles; command transaction functions; least-privilege BFF/worker roles and RLS policies.

REVOKE ALL ON ALL TABLES IN SCHEMA app_private FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA app_private FROM PUBLIC, anon, authenticated, service_role;

COMMIT;
