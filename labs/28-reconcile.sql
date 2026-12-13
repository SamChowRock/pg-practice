\set ON_ERROR_STOP on
BEGIN;
-- Temporary tables are private to this psql session.
CREATE TEMP TABLE received (file_id text, row_no int, ref text, cents bigint);
COPY received FROM STDIN WITH (FORMAT csv);
dec01,1,A,10000
dec01,2,B,4000
dec01,3,B,4000
dec01,4,C,800
dec01,5,X,40
dec01,6,X,41
\.
CREATE TEMP TABLE local_applied(ref text PRIMARY KEY, cents bigint NOT NULL);
INSERT INTO local_applied VALUES ('A',10000),('B',4500),('D',700);
CREATE TEMP TABLE ledger(ref text PRIMARY KEY, cents bigint NOT NULL);
CREATE TEMP TABLE inbox(file_id text,row_no int,ref text NOT NULL,cents bigint NOT NULL,
  PRIMARY KEY(file_id,row_no));
INSERT INTO inbox SELECT * FROM received ON CONFLICT DO NOTHING;
INSERT INTO inbox SELECT * FROM received ON CONFLICT DO NOTHING;
SELECT ref,count(*) AS copies,min(cents) AS low,max(cents) AS high
FROM inbox GROUP BY ref HAVING count(*)>1 ORDER BY ref;
INSERT INTO ledger
SELECT ref,min(cents) FROM inbox GROUP BY ref HAVING min(cents)=max(cents)
ON CONFLICT(ref) DO NOTHING;
-- A different amount on a new file cannot silently replace the official ledger.
SELECT DISTINCT i.ref,i.cents AS incoming,l.cents AS recorded
FROM inbox i JOIN ledger l USING(ref) WHERE i.cents<>l.cents;
SELECT coalesce(l.ref,a.ref) AS ref,l.cents AS channel,a.cents AS local,
 CASE WHEN l.ref IS NULL THEN 'local_only' WHEN a.ref IS NULL THEN 'channel_only'
 ELSE 'amount_mismatch' END AS issue
FROM ledger l FULL JOIN local_applied a USING(ref)
WHERE l.ref IS NULL OR a.ref IS NULL OR l.cents<>a.cents ORDER BY ref;
ROLLBACK;
