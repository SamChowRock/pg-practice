# PostgreSQL 工业化实践教程

订单 1001 买了两袋咖啡豆和一份滤纸。收据是 100 元，为什么同一份明细连上支付记录，报表就算出了 300 元？

这本教程从一格金额开始，带你查明这笔错账，再把同一套交易数据接进 Node.js 接口，最后演练并发下单、发布和恢复。

**[从第一节开始，算出两件商品的小计](book/sql-statements/01-select/01-先让一行查询返回一个格子.md)。** 你需要会用终端进入项目目录。第一次写 SQL 可以从这里起步，写服务时再用到 JavaScript。做完一个小节就可以停下，收藏它的地址，下次从节末的链接继续。

[在线阅读教程](https://samchowrock.github.io/pg-practice/) · [打开离线图文版](index.html) · [按问题查找全部 52 章](OUTLINE.md)

## 第一次跟做

- **用本机做全书实验。** 课程以 macOS、Postgres.app 的 PostgreSQL 18 和 DBeaver 为例。启动脚本会准备三张固定订单。能看到订单 1001 的状态为 `paid`、金额为 `10000` 分，就连到了实验要用的数据。
- **手边只有浏览器。** 有 Supabase 练习项目时，可以在 Studio 运行同一条算式，也可以接着查买家的订单。本地 Supabase 配置使用 PostgreSQL 17，全书实验使用独立的 PostgreSQL 18 课程库。[在 Studio 查买家的订单](book/appendices/supabase/README.md)
- **先读再动手。** 离线图文版收录正文、截图和可切换的 JOIN 配对表。打开一节先预测结果，再用表格、截图或该章的数据库回显核对。[动手给拣货票配货位](index.html#join-lab)

## 接着上次的问题读

| 我想做的事 | 从哪里进入 |
| --- | --- |
| 查明两张表怎样配对，再查报表为什么多算两百元 | [用十六个候选格读 JOIN](book/sql-statements/03-joins/README.md) · [给 1001 对账](book/sql-statements/08-join-grain/README.md) |
| 把分两次到仓的一张退货单设计成表 | [一行该记什么](book/table-design/14-grain/README.md) |
| 用练习库的三张订单做列表、报表和翻页 | [第三篇　在交易库检验连接、约束与事务](book/foundations/README.md) · [第四篇　用 SQL 回答业务问题](book/queries/README.md) |
| 保留成交价，把下单与付款接进接口 | [第五篇　交易系统设计](book/order-model/README.md) · [第六篇　用 Node.js 交付订单接口](book/node/README.md) |
| 两个请求同时抢库存，或者接口突然变慢 | [第七篇　并发、一致性与异步任务](book/concurrency/README.md) · [第八篇　慢 SQL 与性能优化](book/performance/README.md) |
| 在持续写入时改表，从误操作中恢复 | [第九篇　团队发布与生产排障](book/operations/README.md) · [恢复金额与后续新单](book/reliability/50-recovery/README.md) · [上线评审](book/reliability/52-launch-review/README.md) |

临时表和未提交的事务属于创建它们的连接。关掉编辑器后再回来，如果本节用到上一节创建的表，先从本章的建表步骤恢复。在项目根目录运行 `bash scripts/stop.sh` 可以停掉主课程实例，已提交的练习数据保存在 `.lab`。下次运行 `bash scripts/start.sh` 继续使用。[核对连接和样本](book/foundations/20-connection/README.md)

[按交易表查字段](book/appendices/dictionary/README.md) · [选读专题与实验](book/appendices/README.md)

## 重建离线版

修改 `book/` 下的 Markdown 后，从项目根目录运行 `npm --prefix scripts ci` 和 `npm --prefix scripts run build`。构建会同时生成前 19 章的整章 SQL。保留项目目录即可从阅读页打开配套脚本和原始回显。
