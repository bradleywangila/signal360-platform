-- SIGNAL360 Sprint 10: Building Interest & Enquiry
-- Public users may submit an enquiry for a published building.
-- Contact details and enquiry content are visible to administrators only.

CREATE TABLE IF NOT EXISTS public.building_interest_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  building_id uuid NOT NULL REFERENCES public.buildings(id) ON DELETE RESTRICT,
  contact_name text NOT NULL CHECK (char_length(btrim(contact_name)) BETWEEN 2 AND 120),
  organisation text CHECK (organisation IS NULL OR char_length(organisation) <= 160),
  interest_type text NOT NULL CHECK (interest_type IN ('property_owner','isp_provider','business','other')),
  contact_email text CHECK (contact_email IS NULL OR (char_length(contact_email) <= 254 AND contact_email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$')),
  contact_phone text CHECK (contact_phone IS NULL OR char_length(contact_phone) BETWEEN 7 AND 32),
  message text CHECK (message IS NULL OR char_length(message) <= 2000),
  status text NOT NULL DEFAULT 'new' CHECK (status IN ('new','contacted','qualified','closed')),
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT building_interest_contact_required CHECK (
    NULLIF(btrim(contact_email), '') IS NOT NULL
    OR NULLIF(btrim(contact_phone), '') IS NOT NULL
  )
);

CREATE INDEX IF NOT EXISTS building_interest_submissions_building_created_idx
  ON public.building_interest_submissions (building_id, created_at DESC);
CREATE INDEX IF NOT EXISTS building_interest_submissions_status_created_idx
  ON public.building_interest_submissions (status, created_at DESC);

ALTER TABLE public.building_interest_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can submit interest for published buildings" ON public.building_interest_submissions;
CREATE POLICY "Public can submit interest for published buildings"
ON public.building_interest_submissions
FOR INSERT
TO anon, authenticated
WITH CHECK (
  status = 'new'
  AND created_by IS NOT DISTINCT FROM auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.buildings b
    WHERE b.id = building_id AND b.publication_status = 'published' AND b.name !~* '^DEMO[[:space:]]*[—-]'
  )
);

DROP POLICY IF EXISTS "Admins can view building interest submissions" ON public.building_interest_submissions;
CREATE POLICY "Admins can view building interest submissions"
ON public.building_interest_submissions
FOR SELECT
TO authenticated
USING (public.has_any_role(ARRAY['admin']::public.app_role[]));

DROP POLICY IF EXISTS "Admins can update building interest status" ON public.building_interest_submissions;
CREATE POLICY "Admins can update building interest status"
ON public.building_interest_submissions
FOR UPDATE
TO authenticated
USING (public.has_any_role(ARRAY['admin']::public.app_role[]))
WITH CHECK (public.has_any_role(ARRAY['admin']::public.app_role[]));

REVOKE ALL ON public.building_interest_submissions FROM PUBLIC, anon, authenticated;
GRANT INSERT (building_id, contact_name, organisation, interest_type, contact_email, contact_phone, message)
  ON public.building_interest_submissions TO anon, authenticated;
GRANT SELECT ON public.building_interest_submissions TO authenticated;
GRANT UPDATE (status) ON public.building_interest_submissions TO authenticated;

COMMENT ON TABLE public.building_interest_submissions IS
'Public enquiries about published buildings. Enquiries are not infrastructure evidence or verification submissions.';
