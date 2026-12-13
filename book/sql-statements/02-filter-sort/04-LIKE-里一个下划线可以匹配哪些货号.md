# LIKE 里一个下划线可以匹配哪些货号

<a id="lesson-02-s4"></a><a id="chapter-02-s4"></a>

仓库要找以字面文本 `KIT_` 开头的货号。`LIKE` 用模式匹配整段文本，`%` 能接住零个或多个字符，`_` 能接住恰好一个字符。先对同一批货号各跑两个模式，观察哪些行会被误认为属于这个系列。

```sql
SELECT t.code, t.code LIKE 'KIT_%' AS loose_match,
       t.code LIKE 'KIT!_%' ESCAPE '!' AS literal_prefix
FROM (VALUES (1, 'KIT_A'), (2, 'KIT1A'), (3, 'KIT_AB'),
             (4, 'KIT'), (5, 'PRE_KIT_A'), (6, 'KIT_')) AS t(n, code)
ORDER BY t.n;
```

| code | loose_match | literal_prefix |
| --- | --- | --- |
| KIT_A | true | true |
| KIT1A | true | false |
| KIT_AB | true | true |
| KIT | false | false |
| PRE_KIT_A | false | false |
| KIT_ | true | true |

第一个模式让 `1` 也能占据下划线的位置。第二个模式声明 `!` 为转义字符，于是 `!_` 匹配普通下划线，余下的 `%` 继续允许任意后缀，包括空后缀。要匹配字面百分号可写 `!%`，要匹配 `!` 本身可写 `!!`。若需求只要完整货号 `KIT_A`，用 `= 'KIT_A'` 就能逐字比较。若要求在任意位置包含 `KIT_`，才应在转义后的前缀之前再放一个 `%`，此时 `PRE_KIT_A` 也会命中。[PostgreSQL 18 模式匹配](https://www.postgresql.org/docs/18/functions-matching.html)

---

[上一节　一个 OR 放在哪里，会让 35 元的订单越过门槛](03-一个-OR-放在哪里-会让-35-元的订单越过门槛.md) · [第 02 章　WHERE 筛选记录，ORDER BY 和 LIMIT 选出前几行](README.md) · [下一节　自然日从哪个瞬间开始，到哪个瞬间交给次日](05-自然日从哪个瞬间开始-到哪个瞬间交给次日.md)
