\set ON_ERROR_STOP on
BEGIN;
CREATE ROLE course29_owner NOLOGIN;
CREATE ROLE course29_migrator NOLOGIN;
CREATE ROLE course29_writer NOLOGIN;
CREATE ROLE course29_support NOLOGIN;
CREATE ROLE course29_analyst NOLOGIN;
GRANT course29_owner TO course29_migrator WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA course29 AUTHORIZATION course29_owner;
SET LOCAL ROLE course29_owner;
CREATE TABLE course29.orders(id bigint PRIMARY KEY,total_cents bigint NOT NULL,buyer_email text);
CREATE VIEW course29.support_orders AS SELECT id,total_cents FROM course29.orders;
CREATE VIEW course29.sales_totals AS SELECT count(*) AS orders,sum(total_cents) AS cents FROM course29.orders;
GRANT USAGE ON SCHEMA course29 TO course29_writer,course29_support,course29_analyst;
GRANT SELECT ON course29.sales_totals TO course29_analyst;
GRANT SELECT,INSERT ON course29.orders TO course29_writer;
GRANT UPDATE(total_cents) ON course29.orders TO course29_writer;
GRANT SELECT ON course29.support_orders TO course29_support;
SET LOCAL ROLE course29_writer;
INSERT INTO course29.orders VALUES(1,800,'person@example.invalid');
SET LOCAL ROLE course29_support;
SELECT * FROM course29.support_orders;
SELECT current_user,
 has_table_privilege(current_user,'course29.orders','SELECT') AS base_read,
 has_column_privilege(current_user,'course29.orders','buyer_email','SELECT') AS email_read,
 has_column_privilege(current_user,'course29.orders','total_cents','UPDATE') AS can_change;
SET LOCAL ROLE course29_analyst;
SELECT * FROM course29.sales_totals;
ROLLBACK;
