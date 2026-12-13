\set ON_ERROR_STOP on
DROP TABLE IF EXISTS course_release.bad_input;
CREATE TABLE course_release.bad_input(id int PRIMARY KEY, label text NOT NULL);
INSERT INTO course_release.bad_input VALUES (1,'A'),(2,'A');
-- The duplicate-key error is the observation requested in this exercise.
\set ON_ERROR_STOP off
CREATE UNIQUE INDEX CONCURRENTLY demo_bad_label ON course_release.bad_input(label);
\set build_state :SQLSTATE
\set ON_ERROR_STOP on
SELECT :'build_state'='23505' AS saw_expected_error \gset
\if :saw_expected_error
SELECT indexrelid::regclass,indisready,indisvalid FROM pg_index
WHERE indexrelid='course_release.demo_bad_label'::regclass;
\else
\echo 'Expected unique violation SQLSTATE 23505'
DO $$ BEGIN RAISE EXCEPTION 'Expected unique violation SQLSTATE 23505'; END $$;
\endif
DROP INDEX CONCURRENTLY course_release.demo_bad_label;
UPDATE course_release.bad_input SET label='B' WHERE id=2;
CREATE UNIQUE INDEX CONCURRENTLY demo_bad_label ON course_release.bad_input(label);
SELECT indisvalid FROM pg_index WHERE indexrelid='course_release.demo_bad_label'::regclass;
DROP TABLE course_release.bad_input;
