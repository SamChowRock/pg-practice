# 第七篇　并发、一致性与异步任务

<a id="part-05"></a>

第 35 章中，一次请求独占一个事务。把两个请求按时间排开。A 判断“还有一件”，B 也判断“还有一件”，它们接下来会写什么？以下实验分别改变可见版本、写入条件和业务身份。手动实验需要两个独立的 psql 窗口。在两个终端分别从项目根目录执行下列命令。数据库名显示为 `pg_course_test` 后再开始。

```bash
source scripts/env.sh
psql -X -d pg_course_test
```

在 DBeaver 26.2.4 中，可按第 20 章的方式配置两条独立连接，都指向 `pg_course_test`，分别命名为“测试 A”“测试 B”。从每条连接各打开一个 SQL Editor，保持自动提交，在两个编辑器分别运行 `SELECT current_database(), pg_backend_pid();`。检查 Results 网格，库名应相同，PID 应不同。只在同一连接上打开两个标签页有可能复用会话。若 PID 相同，改用两个独立的 psql 进程。每次只选中当前步骤的 SQL 运行，在下方结果区观察计数或 SQL 错误。B 等锁时切回 A，不必取消 B。在 psql 中想同时看见错误文本与五位 SQLSTATE，可在每个提示符单独输入一行 `\set VERBOSITY verbose`。下文以反斜线开头的指令由 psql 解释。

## 本篇章节

- [第 37 章　两个会话看到的订单为什么不同](37-snapshots/README.md)
- [第 38 章　最后一件库存、锁等待与死锁](38-stock-locks/README.md)
- [第 39 章　请求重试、支付回调与对账](39-payment-retries/README.md)
- [第 40 章　事务发件箱与后台任务](40-outbox/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
