# 在 DBeaver 里找到刚才那份数据

<a id="order-lab-dbeaver"></a>

保持当前 psql 窗口打开，下一节要用它和 DBeaver 对照。如果课程连接已保存，在 DBeaver 直接打开它的 SQL 编辑器。首次建立连接时按下面三步操作。

1. 另开一个终端窗口，进入相同的项目根目录。如果第一窗口用了自选的课程数据目录或端口，先在新窗口设置相同的值。执行 `source scripts/env.sh` 后，再执行 `printf '%s' "$PGPASSWORD" | pbcopy`。这条 shell 命令把本机练习库的密码复制到剪贴板。
2. 在 DBeaver 26.2.4 打开“新建数据库连接”，选择 PostgreSQL。主机填 `127.0.0.1`，端口填启动脚本显示的值（默认 `55432`），数据库填 `pg_course`，用户名填 `course`，把剪贴板内容粘到密码框。点“测试连接”，首次使用时按提示下载 PostgreSQL JDBC 驱动。
3. 完成后展开课程连接下的数据库、Schemas、public、Tables。选中课程连接，打开 SQL 编辑器，粘贴前面的 `SELECT current_database() …` 完整语句，点“执行 SQL 语句”。将网格里的数据库名、登录名、模式和端口与 psql 中的四格逐项对照。

```sql
SET TIME ZONE 'Asia/Shanghai';
SELECT id, display_name FROM public.customers ORDER BY id;
```

按顺序应看到 `1 林舟`、`2 陈禾`、`3 周宁`。浏览表结构只读出了元数据。看到这三行才表明课程样本已经装载。遇到“连接被拒绝”，先核对启动脚本的输出以及主机和端口。若查询能执行却提示关系不存在，先运行上面的身份查询，再查 `public` 下的表。macOS 上另一个已经运行的默认实例可能在 5432，两边表名即使相同，也各自持有自己的数据。

![DBeaver 显示 pg_course、course、Postgres.app 18.6 及三张样本订单](../../../assets/screenshots/02-connection.png)

图中运行了同一个连接上的第二条检查。上方是实际执行的 SQL，下方四列分别确认数据库、登录角色、服务端版本和订单行数。截图中的服务端是 Postgres.app 18.6。安装其他 PostgreSQL 18 小版本，这一格会随之变化。用初始样本练习时，核实数据库是 pg_course、角色是 course、订单是 3 张。

在编辑器另起一行，把图里的检查完整重跑一次。只选中从 SELECT 到分号的部分，然后执行选中的 SQL。结果网格左侧的行号 1 是客户端给这一行结果的编号。最右列的 3 是数据库把三张样本订单数过一遍得到的值。两处数字计量的对象不同。上方工具栏的 Auto 表示当前编辑器的提交模式，第 23 章手动写一串事务时还会回到这里。

```sql
SELECT current_database() AS database_name, current_user AS login_role,
       current_setting('server_version') AS postgres_version,
       (SELECT count(*) FROM public.orders) AS sample_orders;
```

如果这是第一次在编辑器里写 SQL，可以先把刚才的查表语句缩到 `SELECT display_name FROM public.customers WHERE id = 1;`，只会得到“林舟”一格。接着在 `display_name` 前补上 `id,`，会多出一列，仍然只有一行。去掉 `WHERE id = 1` 则会看到三个人。这样一次只动一处，能分辨自己改的是列还是行。报价与筛选的完整例题见[第 01 章](../../sql-statements/01-select/README.md)和[第 02 章](../../sql-statements/02-filter-sort/README.md)。

---

[上一节　已经装好两个应用，从哪里开始](01-已经装好两个应用-从哪里开始.md) · [第 20 章　连接 PostgreSQL，核对会话与练习库](README.md) · [下一节　同一张表，两个连接各自记住什么](03-同一张表-两个连接各自记住什么.md)
