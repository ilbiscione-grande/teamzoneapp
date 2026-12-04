-- Removes the synthetic test event tool (meta-conversions-e2e.md, A4b) once
-- the end-to-end verification is done, and before anything reaches
-- production. Kept out of supabase/migrations on purpose: run it in the TEST
-- project when the owner says the verification is finished, together with the
-- code removal listed in meta-conversions-e2e.md ("Ta bort testverktyget").
-- Becomes a migration only if the function ever reaches another project.
drop function if exists internal.invoke_meta_test_event();
notify pgrst, 'reload schema';
