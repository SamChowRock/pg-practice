# 从双卖的时序推导一条 UPDATE

<a id="lesson-32-s1"></a><a id="chapter-28-s1"></a><a id="ch-20-s1"></a>

SKU 103 只剩一件。若两次结账分别 SELECT 出 1，在应用里各自算成 0，再执行 `UPDATE inventory SET available_qty=0 WHERE sku_id=103`，两张订单都可能被接受，而余额最终看起来仍然合理。余额上的 `CHECK (available_qty>=0)` 抓不到这个问题。把“足量”写进更新条件，数据库才能在执行写入时重新判断。

**亲手制造等待。** 真实下单还要写明细和占用流水，单独扣业务库存会留下账差。下面的两次结账只操作专用表 `lab20_stock`。让两个编辑器各执行 `SELECT current_database(),pg_backend_pid();`，确认同为 `pg_course_test`、PID 不同。先结束两边上一轮实验的事务，再由 A 在自动提交下建表、装入或恢复三个样本。普通表可由 B 读取。

```sql
CREATE TABLE IF NOT EXISTS lab20_stock (
  sku_id bigint PRIMARY KEY,
  available_qty integer NOT NULL CHECK (available_qty >= 0)
);
INSERT INTO lab20_stock VALUES (101,2),(102,2),(103,1)
ON CONFLICT (sku_id) DO UPDATE SET available_qty=excluded.available_qty;
```

在 B 的自动提交状态先执行 `SET application_name='course20_waiter';`，以便稍后找出它。接着在 A 执行 `BEGIN;` 和下列扣减，等到返回一行、余量 0 时停住。转到 B，执行 `BEGIN;` 和同一条扣减。默认读已提交级别下，B 还没有得到结果。此时 A 仍可接受指令。

```sql
UPDATE lab20_stock SET available_qty=available_qty-1
WHERE sku_id=103 AND available_qty>=1
RETURNING sku_id, available_qty;
```

若想看见 B 在等谁，在测试库第三个独立连接执行下面的只读查询。`blockers` 应含 A 的 PID，`wait_event_type` 应为 Lock。若 B 已报告超时，先回滚 B，再回滚 A，从三行样本重做。

```sql
SELECT pid AS waiting_pid, wait_event_type, wait_event, pg_blocking_pids(pid) AS blockers
FROM pg_stat_activity
WHERE datname=current_database() AND application_name='course20_waiter';
```

现在让 A 执行 `COMMIT;`。B 得到写入机会后，在 A 刚提交的行上重新判断 `available_qty>=1`。余量已是 0，B 收到 `UPDATE 0`，没有 RETURNING 行。最后在 B 执行 `ROLLBACK;`。HTTP 测试把同一条件放回真实的下单事务里，让 20 个不同结账键争一件，同时查订单和流水。

留意两种“零”。A 的结果里有一行，列 `available_qty` 的值为零，这是成功占用后刚好售罄。B 的结果里一行也没有，命令报告影响零行，这次没有占到。若在 Node 写成 `if (!row.available_qty)`，成功售出最后一件也会被误判为失败。课程检查 `held.rowCount`，并且 SQL 只返回 SKU 号，避免把新余额拿来充当成功标记。零行还可能来自规格根本没有库存行，示例把两者都解释为当前无法供货。若业务要给仓库区分缺货和资料未建立，还要单独核对 SKU 与库存行。

重新开始相同实验前，在 A 的自动提交状态执行 `UPDATE lab20_stock SET available_qty=1 WHERE sku_id=103;`。在 A 再次 BEGIN 并运行上面的扣减，返回余量 0 后停住。B 也 BEGIN 并执行同一扣减，等它停在 UPDATE，这次让 **A 回滚**。A 当初返回的余额 0 还未提交，回滚之后，B 取得这一件并返回一行、余额 0。最后让 B 也回滚，第三次在任一编辑器读 SKU 103 都应为 1。与上一轮相比只改了持锁者的结局，因此可以推断 B 能否买到取决于解锁后哪个已提交版本生效。观察到等待本身并不表示这次下单一定失败。

需要先检查多个状态再决定写哪些列时，可以 `SELECT ... FOR UPDATE` 锁住一行，在同一事务中判断并修改。取消与支付就共用一把订单行锁。对单行库存门槛，一条条件 UPDATE 已经把检查和修改合在一起。第 35 章的 `create` 用 `rowCount` 解释是否成功。多 SKU 订单如有任一项返回零行，就抛错并回滚整单，之前的成功扣减和流水也撤销。

两轮结束后，在 B 执行 `RESET application_name;`。如果只能腾出一个终端，可直接运行第 36 章的 `rollback across items` 用例，在独立测试数据上检查最后一件的归属。

现在再回看开头的错误方案。假设 A、B 各自早已把数字 0 算在内存里。两边用 `SET available_qty=0 WHERE sku_id=103` 写回时，后到的那条在等待之后只重新检查 SKU 号。这一号仍存在，更新同样能影响一行。数据库看不到应用先前的“余量足够”这个前提，余额的非负检查也会通过。换成相对扣减并同时检查当前余量后，等待结束时重检的条件就带上了业务含义。

---

[第 38 章　最后一件库存、锁等待与死锁](README.md) · [下一节　两把锁形成的环](02-两把锁形成的环.md)
