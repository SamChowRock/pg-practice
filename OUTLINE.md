# PostgreSQL 工业化实践教程目录

第一篇系统学 SQL，第二篇用退货单练习表设计。两篇都能单独读。准备接手已有系统时，从[第三篇的交易库](book/foundations/README.md)开始。下面每一章都有一项可以自己核对的结果。[开始第一节](book/sql-statements/01-select/01-先让一行查询返回一个格子.md) · [回到导读](README.md)

## [第一篇　SQL 语句详解](book/sql-statements/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 01 章　SELECT 从一个算式写到一份收据明细](book/sql-statements/01-select/README.md) | 两件商品每件 3075 分。先算出 6150，再把一笔订单的每行成交额列出来。 |
| [第 02 章　WHERE 筛选记录，ORDER BY 和 LIMIT 选出前几行](book/sql-statements/02-filter-sort/README.md) | 把“今天优先复核哪一单”写成条件。用同一时间创建的两张单检查排序和截取。 |
| [第 03 章　JOIN 怎样配对，从键到结果行](book/sql-statements/03-joins/README.md) | 四张拣货票遇到四个货位。画出十六个候选配对，只留下能对上规格的行。 |
| [第 04 章　外连接与存在性，留下谁、排除谁](book/sql-statements/04-join-outer/README.md) | 一款搪瓷杯没有订单。移动一个筛选条件，看看采购表里它的那一行还在不在。 |
| [第 05 章　GROUP BY 与聚合函数，给仓库写一张盘点表](book/sql-statements/05-aggregate/README.md) | 沿三种规格的库存流水算出 7、4、1 件。再决定零订单的规格是否进入比率的分母。 |
| [第 06 章　子查询、WITH 与集合运算，把一个问题拆成几次查询](book/sql-statements/06-subqueries/README.md) | 用 WITH 分两步查出已付订单里每种规格的最低价，再用差集查找占用后没释放的商品。 |
| [第 07 章　窗口函数，给每行加上名次、前值与累计数](book/sql-statements/07-windows/README.md) | 两张小票都是 300 分。第一张该显示累计 300 还是 600？把并列规则写进窗口。 |
| [第 08 章　多张明细表怎样连出可信的金额](book/sql-statements/08-join-grain/README.md) | 1001 有两行商品、三次试付。先解释错账的 30000 分，再让商品额和入账额都回到 10000 分。 |
| [第 09 章　后端列表、逐组取最新与历史匹配](book/sql-statements/09-join-queries/README.md) | 一页应有两张订单。保住主单数量、空明细数组和成交时唯一适用的价格。 |
| [第 10 章　读 JOIN 执行计划，解释数据库怎样找到配对](book/sql-statements/10-join-plans/README.md) | 三条线路只交回 24 件包裹。读扫描行数和循环次数，比较加索引前后实际做了多少工作。 |
| [第 11 章　CREATE TABLE 与 ALTER TABLE 为门店价签定规则](book/sql-statements/11-ddl/README.md) | 给门店价签建表，让数据库拦下重复编号、缺失的父记录和超出范围的价格。 |
| [第 12 章　INSERT 登记收货，处理重复输入](book/sql-statements/12-insert/README.md) | 同一批收货单导入两次。用 RETURNING 看第二次到底写了哪一行。 |
| [第 13 章　UPDATE 与 DELETE 修改货位和配货单](book/sql-statements/13-mutations/README.md) | 一次更正涉及两行。故意让后半步失败，再查询前半步，检验哪些变化留下来了。 |

## [第二篇　数据库表设计原则](book/table-design/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 14 章　一张售后单分两次到仓，一行该记什么](book/table-design/14-grain/README.md) | 两袋咖啡分两次入仓，从点收记录还原实收数量，再找出尚未收到的滤纸。 |
| [第 15 章　同一款商品再次上架，哪个编号该沿用](book/table-design/15-keys/README.md) | 两家店可以使用同一货号。同一家店再次上架时，决定沿用哪个身份、重新发哪个号。 |
| [第 16 章　退货怎样分箱，外键怎样防止串单](book/table-design/16-relationships/README.md) | 一款商品分两箱，一箱也装多款。试塞另一张退货单的明细，观察哪条外键拒绝写入。 |
| [第 17 章　给运费、称重和交接时间选列](book/table-design/17-domains/README.md) | 区分待报价、包邮和自提，再用一笔跨午夜的交接记录检查单位、舍入和时间口径。 |
| [第 18 章　从第一范式到第四范式，拆表并保留成交快照](book/table-design/18-normalization/README.md) | 把今天的货价改掉，再复算原收据。用门店的两份名单检验拆表后有没有凭空多出配对。 |
| [第 19 章　验收一套退货表，再给两个仓库上线质检](book/table-design/19-evolution/README.md) | 东西两仓都用扫描号 501。检查收货凭据、质检结论和仍在等待质检的那一件。 |

## [第三篇　在交易库检验连接、约束与事务](book/foundations/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 20 章　连接 PostgreSQL，核对会话与练习库](book/foundations/20-connection/README.md) | 两个编辑器都能查到订单。用库名、端口、进程号和时区确认它们各自连到了哪里。 |
| [第 21 章　建表，用类型和约束表达规则](book/foundations/21-constraints/README.md) | 给提货单写约束。分别试填零件、空值、重复单号和不存在的父单，观察哪一步报错。 |
| [第 22 章　单表查询、空值与排序](book/foundations/22-null-and-order/README.md) | 核对催款按钮，再给林舟增加取消单筛选。让陈禾的 1003 证明客户条件没有被绕过。 |
| [第 23 章　增删改，提交与回滚](book/foundations/23-rollback/README.md) | 两次更新都没报错，合计却从七件变成九件。核对回执，决定何时能说盘点已保存。 |

## [第四篇　用 SQL 回答业务问题](book/queries/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 24 章　多表连接与一条订单变成多行的原因](book/queries/24-customer-orders/README.md) | 给客服列出每位客户的全部订单数和已付单数。陈禾只有取消单，周宁从未下单，表里要有两人。 |
| [第 25 章　聚合与报表口径](book/queries/25-report-totals/README.md) | 3 月 2 日新开两单，为什么入账为零？交一份两天的日报，说明跨午夜付款归到哪天。 |
| [第 26 章　子查询、集合与分步查询](book/queries/26-reconciliation/README.md) | 三行报表共入账 10000 分，单号却一重一漏。按出现次数比对两份清单，再复算六列。 |
| [第 27 章　窗口函数与时间序列](book/queries/27-time-series/README.md) | 选每位客户的最近一单，遇到并列时明确谁排第一，再检查累计值经过空白日怎样变化。 |
| [第 28 章　列表、详情与稳定翻页](book/queries/28-pagination/README.md) | 翻到第二页之前插入一张新单。用时间和唯一单号定位边界，区分浏览列表与完整导出。 |

## [第五篇　交易系统设计](book/order-model/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 29 章　从五条业务流程推导访问模式](book/order-model/29-access-patterns/README.md) | 买家说下单时看到 35 元，待付款的单子怎么写着 37 元？查清哪些记录能证明成交价，哪些能证明当时的报价。 |
| [第 30 章　从实体关系图读出业务规则](book/order-model/30-relationships/README.md) | 沿 ER 图从订单追到成交价、库存和支付尝试，指出每条关系允许有几条。 |
| [第 31 章　从 ER 图落到 PostgreSQL DDL](book/order-model/31-schema/README.md) | 把关系落成 DDL。查字段、组合唯一键和外键，解释哪条业务规则还要由写入事务保证。 |
| [第 32 章　在事务边界上验收模型](book/order-model/32-checkout/README.md) | 重复释放一笔库存。即使库存余额仍等于流水合计，也要能查出哪个订单多释放了一次。 |

## [第六篇　用 Node.js 交付订单接口](book/node/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 33 章　从 JavaScript 向 PostgreSQL 发出查询](book/node/33-parameters/README.md) | 用同一单号查询 HTTP 和 PostgreSQL。跟踪金额与时间从数据库到 JavaScript、JSON 的表示。 |
| [第 34 章　事务连接、连接池与超时](book/node/34-pool/README.md) | 跟一次缺货请求，数清七条 SQL。再用两个进程号找出哪一次查询借走了另一条连接。 |
| [第 35 章　订单接口、批量查询与 N+1](book/node/35-order-api/README.md) | 一页订单带多行明细。数清从一条列表请求到数据库往返了几次。 |
| [第 36 章　给数据库行为写集成测试](book/node/36-integration-tests/README.md) | 两种下单实现都能报缺货，查库存才能发现哪种多扣了货。再给少付一分的订单写一条断言。 |

## [第七篇　并发、一致性与异步任务](book/concurrency/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 37 章　两个会话看到的订单为什么不同](book/concurrency/37-snapshots/README.md) | 两件商品一起涨价，为什么一张订单能同时用到新旧价格？让两个会话按相同顺序再试一次。 |
| [第 38 章　最后一件库存、锁等待与死锁](book/concurrency/38-stock-locks/README.md) | 两个人同时要最后一件商品。用更新行数判断谁买到，再观察反向取锁造成的等待。 |
| [第 39 章　请求重试、支付回调与对账](book/concurrency/39-payment-retries/README.md) | 订单取消后才收到成功扣款，或渠道少收了一分。核对应留下哪些凭据，哪些钱还不能入账。 |
| [第 40 章　事务发件箱与后台任务](book/concurrency/40-outbox/README.md) | 工作进程投递后失联。让另一进程重领，用收件记录和租约确认最终可见的通知份数。 |

## [第八篇　慢 SQL 与性能优化](book/performance/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 41 章　从一个慢接口定位到一类 SQL](book/performance/41-request-latency/README.md) | 每次都只返回 20 单，页面却很慢。分别量取连接、数据库执行与 HTTP 请求的耗时。 |
| [第 42 章　读懂执行计划](book/performance/42-plans/README.md) | 比较普通买家和热门买家的计划，找到估算行数与实际行数最早分开的地方。 |
| [第 43 章　从访问模式设计索引](book/performance/43-indexes/README.md) | 为“某客户最新 20 单”设计索引。一起记录少读了多少数据、写入增加了多少工作。 |
| [第 44 章　深分页、导出和在线报表](book/performance/44-export/README.md) | 在十万张订单中翻深页，再导出客户 42 的清单。读回三份 CSV，查出漏单和两笔金额互换。 |

## [第九篇　团队发布与生产排障](book/operations/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 45 章　持续有写入时怎样改表](book/operations/45-online-migration/README.md) | 给旧订单补单号。锁住 601 号单，核对失败后断点停在 500，释放锁再补下一批。 |
| [第 46 章　批量导入、历史回填和数据修复](book/operations/46-data-repair/README.md) | 同一份渠道文件再次送达。先识别重复、漏单和金额差，再决定修哪一行。 |
| [第 47 章　数据库权限与团队 SQL 评审](book/operations/47-roles/README.md) | 以客服角色去读订单。实际检查允许展示的列以及被拒绝的修改。 |
| [第 48 章　值班排障与日常维护](book/operations/48-lock-waits/README.md) | 接口一直等。沿应用连接池、数据库等待和持锁进程找到该查的会话。 |

## [第十篇　恢复、扩容与上线评审](book/reliability/README.md)

| 章节 | 用什么结果检查自己 |
| --- | --- |
| [第 49 章　WAL、复制延迟和主备切换](book/reliability/49-failover/README.md) | 刚提交的订单在备库还查不到。分别读取重放位置和订单行，再演练切换。 |
| [第 50 章　备份、时间点恢复与业务验收](book/reliability/50-recovery/README.md) | 恢复到误改金额之前，核对 1001，再从独立的请求记录找出后来那笔合法新单。 |
| [第 51 章　分区、归档与分片的决策](book/reliability/51-partitioning/README.md) | 归档二月流水后，从期初和三月变动重建 7、4、1 三个余额，再讨论何时需要分片。 |
| [第 52 章　用查询结果做一次上线决定](book/reliability/52-launch-review/README.md) | 用服务实际的排序和字段复查列表索引。结合付款、库存、回填和恢复证据，决定能否放量。 |

## [选读与查表](book/appendices/README.md)

- [Supabase 实战　买家打开“我的订单”](book/appendices/supabase/README.md)
- [A　两家店都有客户 1，该把订单交给谁](book/appendices/a-tenants/README.md)
- [B　一个 SKU 的三个搜索框，为什么用了三种索引](book/appendices/b-indexes/README.md)
- [C　日报晚到一笔 5 元退款，重放时怎样只扣一次](book/appendices/c-replication/README.md)
- [D　余量不能为负，为什么还要记录谁扣了它](book/appendices/d-rules/README.md)
- [交易系统数据字典](book/appendices/dictionary/README.md)
