\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE repair_target (id bigint PRIMARY KEY,cents bigint NOT NULL);
CREATE TEMP TABLE repair_ticket (id bigint PRIMARY KEY,old_cents bigint,new_cents bigint);
CREATE TEMP TABLE repair_audit (ticket text,id bigint,before_cents bigint,after_cents bigint,
    PRIMARY KEY(ticket,id));
INSERT INTO repair_target VALUES(1,4000),(2,700);
INSERT INTO repair_ticket VALUES(1,4000,4500),(2,600,800);
SELECT t.*,o.cents AS current_cents,o.cents=t.old_cents AS matches FROM repair_ticket t
 JOIN repair_target o USING(id) ORDER BY id;
WITH changed AS (
 UPDATE repair_target o SET cents=t.new_cents FROM repair_ticket t
 WHERE o.id=t.id AND o.cents=t.old_cents
 RETURNING o.id,t.old_cents,o.cents
) INSERT INTO repair_audit SELECT 'CASE-28',id,old_cents,cents FROM changed;
COMMIT;
TABLE repair_audit;
-- Simulate an independent legitimate later change; a compensation must preserve it.
UPDATE repair_target SET cents=4600 WHERE id=1;
UPDATE repair_target o SET cents=a.before_cents FROM repair_audit a
WHERE a.ticket='CASE-28' AND o.id=a.id AND o.cents=a.after_cents RETURNING o.*;
TABLE repair_target;
