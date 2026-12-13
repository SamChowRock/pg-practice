# 在 Studio 运行第一条订单查询

<a id="supabase-1"></a>

**使用托管项目。** 在 Supabase Dashboard 创建或打开一个专用的空白练习项目。进入左侧的 **SQL Editor**，新建查询。做下面这条查询只需要浏览器。后面的登录实验还需要这个项目启用 Email 登录和 Data API，Data API 的 Exposed schemas 中包含 `public`。[Supabase Dashboard](https://supabase.com/dashboard) · [Data API 入门](https://supabase.com/docs/guides/api/quickstart)

**使用本地项目。** 有 Node.js 24 和正在运行的 Docker 时，可以从本书根目录执行下面两行。仓库已带 CLI 配置与建表迁移，使用的端口与本机课程库的 55432 分开。命令启动本节所需的数据库、Auth、Data API、网关和 Studio。首次初始化还会下载 Realtime、Storage 的系统迁移镜像。等终端给出 Studio URL，打开它并进入 **SQL Editor**。[Supabase 本地开发](https://supabase.com/docs/guides/local-development/cli/getting-started)

```sh
npx --yes supabase@3.6.0 start -x realtime,storage-api,imgproxy,mailpit,edge-runtime,logflare,vector,supavisor
npx --yes supabase@3.6.0 status
```

在 SQL Editor 粘贴以下 SQL 并点击 **Run**。`VALUES` 给本次查询提供三行输入，即使库里还没有订单表也能运行。要核对版本，可以单独运行 `SHOW server_version;`。本地 Supabase 配置选用 PostgreSQL 17，主课程库使用 18，其他章节涉及 PostgreSQL 18 专属语法时请使用主课程库。

```sql
SELECT id, total_cents
FROM (VALUES (1001, 'paid', 10000),
             (1002, 'pending_payment', 3500),
             (1003, 'cancelled', 4000)) AS orders(id, status, total_cents)
WHERE status = 'paid';
```

下方结果只有 `1001 | 10000`，即林舟支付的 100 元。把条件改为 `'cancelled'` 再运行，订单号应变成 1003，金额为 4000 分。这三行只在本次查询中存在。下一步让它们出现在 Table Editor 和买家页面里。

---

[Supabase 实战　买家打开“我的订单”](README.md) · [下一节　给三张收据绑定两个登录账号](02-给三张收据绑定两个登录账号.md)
