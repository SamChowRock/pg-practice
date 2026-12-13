# 选读与查表

可以从正在解决的问题进入。做买家页面时，可以先在 Supabase 试两次登录。要给现有交易表加需求，下面有四个专题可选。想确认某个字段是谁写的，直接查交易表字典。

## 浏览器里的买家订单

- [Supabase 实战　买家打开“我的订单”](supabase/README.md)

<a id="extensions"></a>

## 四个延伸专题

四道题可以独立选读。先启动本机课程库，在项目根目录运行 `source scripts/env.sh`，再用 `psql -X -f labs/extensions.sql` 重放四组入门样本。实验 A 用课程管理员身份建练习角色和模式，B 使用 Postgres.app 随附的 `pg_trgm`。原样运行到每组的 `ROLLBACK` 会撤销该组建立的对象。

用 DBeaver 跟做时，打开这份 SQL 文件，找到对应的 A、B、C 或 D。在同一编辑器中从该组的 `BEGIN` 开始选取 SQL，停在想观察的查询，再执行最后的 `ROLLBACK`。以反斜线开头的行交给终端的 `psql`。A、B、D 的第二组样本可用 `psql -X -f labs/extensions-details.sql` 回放。C 的发布订阅脚本另建两台独立实例。

- [A　两家店都有客户 1，该把订单交给谁](a-tenants/README.md)
- [B　一个 SKU 的三个搜索框，为什么用了三种索引](b-indexes/README.md)
- [C　日报晚到一笔 5 元退款，重放时怎样只扣一次](c-replication/README.md)
- [D　余量不能为负，为什么还要记录谁扣了它](d-rules/README.md)

## 交易表速查

- [交易系统数据字典](dictionary/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
