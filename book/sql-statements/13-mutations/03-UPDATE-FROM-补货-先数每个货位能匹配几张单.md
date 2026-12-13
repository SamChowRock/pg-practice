# UPDATE … FROM 补货，先数每个货位能匹配几张单

<a id="lesson-13-s3"></a><a id="chapter-09-s3"></a>

一号收到补货单行 11 和 12，分别送来 2 件和 3 件。二号收到单行 13 的 4 件。本节的起点是上一张盘点单已经提交，一号 7 件、二号 0 件。若换了连接，先重建货位并完成“一张盘点单，怎样保留写对的第一步”。补货后期望的余额是一号 12、二号 4。先把连接写成查询，观察如果每个配对只读一张补货单，会算出什么候选值。

<details>
<summary>换过连接？恢复本节的实验数据</summary>

本节接着使用临时表 `pick_bin`。打开[整章 SQL](../../../labs/sql-statements/13-mutations.sql)，从文件开头执行到“UPDATE … FROM 补货，先数每个货位能匹配几张单”这行注释之前，再在同一连接继续。

</details>

```sql
BEGIN;
CREATE TEMP TABLE lesson09_restock_line (
    line_no integer PRIMARY KEY,
    bin_id integer NOT NULL REFERENCES pick_bin (bin_id),
    units integer NOT NULL CHECK (units > 0)
) ON COMMIT DROP;

INSERT INTO lesson09_restock_line (line_no, bin_id, units)
VALUES (11, 1, 2), (12, 1, 3), (13, 2, 4);

SELECT b.bin_id, r.line_no, b.remaining, r.units,
       b.remaining + r.units AS one_match_would_give
FROM pick_bin AS b
JOIN lesson09_restock_line AS r ON r.bin_id = b.bin_id
ORDER BY b.bin_id, r.line_no;
```

| 货位 | 单行号 | 当前余量 | 送来件数 | 只取这个匹配会得到 |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 11 | 7 | 2 | 9 |
| 1 | 12 | 7 | 3 | 10 |
| 2 | 13 | 0 | 4 | 4 |

若把这份来源直接写成 `UPDATE ... FROM`，同一目标行匹配多条来源时，PostgreSQL 只选其中一个匹配用于更新，选到哪个不能作为业务保证。一号可能得到 9 或 10，少记了一张补货单，在三行查询结果里根本找不到期望的 12。要先决定多张来源之间的业务关系。此处每张单都确实到货，先按货位把件数相加，让每个目标只有一条来源。[PostgreSQL 18 的 UPDATE](https://www.postgresql.org/docs/18/sql-update.html)

```sql
WITH delivered AS (
    SELECT bin_id, sum(units) AS total_units
    FROM lesson09_restock_line
    GROUP BY bin_id
)
UPDATE pick_bin AS b
SET remaining = b.remaining + d.total_units
FROM delivered AS d
WHERE b.bin_id = d.bin_id
RETURNING b.bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

COMMIT;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;
```

分组先给出一号共 5 件、二号共 4 件，两条更新回执分别是 `1 / 7 / 12`、`2 / 0 / 4`。提交后按货位查询得到 12 和 4。分组只解决同一批里的多张单怎样相加。若在提交前把整条加法更新再执行一次，余额会变成 17 和 8。共享仓库若可能重收整批数据，还需记录哪些业务单行已经入账，让该记录与对应的库存变动一起提交。

---

[上一节　一张盘点单，怎样保留写对的第一步](02-一张盘点单-怎样保留写对的第一步.md) · [第 13 章　UPDATE 与 DELETE 修改货位和配货单](README.md) · [下一节　DELETE 删除哪一张草稿](04-DELETE-删除哪一张草稿.md)
