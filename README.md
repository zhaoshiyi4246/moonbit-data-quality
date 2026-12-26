# Cellcheck · 表格单元格校验

Cellcheck 是一个 MoonBit 表格校验库原型。它从[约定格式的 JSON 文本](json_table.mbt)或已有字符串数组取得表格，按列名校验并返回位置、原值、规则和原因。对准备转成整数的标识符列，可以检查[键冲突](integer_key.mbt)和[往返文本差异](integer_roundtrip.mbt)。例如 `01` 和 `1` 转成整数后都等于 1。即使只有一个 `06073`，写回十进制文本时也会变成 `6073`。

调用方可以直接读取 MoonBit 结构体，或把校验结果、整数键审计结果和输入错误导出为[限制明细条数的 JSON 报告](report.mbt)。项目采用 [MIT 许可证](LICENSE)。示例使用合成数据，开发中使用了 AI 辅助。依赖、参考资料和验证边界见[来源说明](SOURCES.md)。

## 离线快速开始

在已有 MoonBit 工具链及标准库的环境中，进入项目根目录运行 `moon run --frozen cmd/quickstart`。示例内置数据，无需下载第三方包。[模块名](moon.mod) `local/cellcheck` 用于本地构建，`cmd/` 下的五个示例都属于该模块。另有一个[独立消费者模块](examples/consumer/main.mbt)展示跨模块调用。JSON 入口要求标准库的 `@json.parse` 支持 `reject_duplicate_keys`，已测试的版本见[验证记录](VERIFICATION.md)。

本地 Windows x64 工作区还可使用下面的 PowerShell 7 命令。它需要预先准备在 `.tools/moon` 的工具链、标准库和 `.tools/` 下的官方校验清单。脚本只在当前进程内配置工具路径，退出时恢复环境。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1 -Quickstart
```

`.tools/` 受[忽略规则](.gitignore)排除。源码副本不含工具链，请在已有环境中直接使用 `moon` 命令。

### 输入与规则

这是[最小示例](cmd/quickstart/main.mbt)的全部源码。[包配置](cmd/quickstart/moon.pkg)导入同一模块的 `local/cellcheck`。第一行数据符合规则。第二行的 `NEW` 大小写不符，`2.5` 也不符合整数语法。

```moonbit
///|
fn quickstart_lines() -> Array[String] {
  let headers = ["state", "qty"]
  let rows = [["new", "1"], ["NEW", "2.5"]]
  let schema = [
    @cellcheck.column("qty", IntRange(1, 10), required=true),
    @cellcheck.column("state", OneOf(["new", "paid"])),
  ]
  let issues = @cellcheck.validate(headers, rows, schema)
  issues.map(issue => issue.describe())
}

///|
fn main {
  for line in quickstart_lines() {
    println(line)
  }
}
```

### 预期标准输出

```text
row 2 | qty (#2) | integer | expected [+-]?[0-9]+
row 2 | state (#1) | enum | expected one of [new, paid]
```

第 2 列 `qty` 的规则先声明，所以先输出。整数解析失败会跳过范围检查。把第二行改成 `["paid", "10"]` 后，预期没有诊断。示例只打印结果，发现数据问题也正常退出。集成时应检查返回数组，不能用示例的退出码判断数据是否合格。

## 从 JSON 文本读入表格

调用 `@cellcheck.parse_json_table(text)`，传入一个 MoonBit `String`。下例的 `id` 要求原文唯一，`qty` 要求为 1 到 10 的整数。规则由调用方提供，JSON 只传数据。

```json
{"headers":["id","qty"],"rows":[["01","3"],["1","2.5"],["01"]]}
```

- 根对象必须恰好有 `headers` 和 `rows` 两个字段，名称区分大小写，顺序不限。拒绝重复对象键，包括转义解码后重名的键。
- `headers` 是字符串数组，`rows` 是数组，每一行也是字符串数组。两者都可为空。保留重名表头、空行、短行和多余单元格，交给下游规则处理。
- 每个表头和单元格都必须是 JSON 字符串，即使位于未声明的列或超出表头宽度。`"01"`、`"1"`、`""`、`"null"` 都是文本。数字、布尔值、`null`、对象和数组均不能充当单元格。
- 原文指 JSON 解码后的字符串。保留空白、前导零和大小写，不做 Unicode 归一化。`"\\n"` 解码为反斜杠和字母 n，`"\n"` 解码为换行。不同的转义写法可能得到相同的字符串。

[可运行示例](cmd/json_table/main.mbt)用下面的函数接收文本。解析成功后也可以把 `table.headers`、`table.rows` 和列名传给 `@cellcheck.audit_integer_key`。

```moonbit
fn check_orders(text : String) -> Array[String] {
  let table = @cellcheck.parse_json_table(text) catch {
    err => return ["input | \{err.describe()}"]
  }
  let issues = @cellcheck.validate(table.headers, table.rows, [
    @cellcheck.column("id", Text, required=true, unique=true),
    @cellcheck.column("qty", IntRange(1, 10), required=true),
  ])
  issues.map(issue => issue.describe())
}
```

运行 `moon run --frozen cmd/json_table`。在已备好 `.tools/` 的 Windows 工作区可用 `pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonTable`。示例使用上面的内置文本，输出如下。

```text
row 2 | qty (#2) | integer | expected [+-]?[0-9]+
row 3 | id (#1) | unique | first seen at row 1
row 3 | qty (#2) | missing_cell | row ends before this column
```

### 解析错误

签名为 `parse_json_table(String) -> JsonTable raise JsonTableError`。先解析整个文档，再检查必需字段、额外字段、表头及各行。遇到首个错误就抛出异常，不返回部分表格。调用方可匹配以下错误，或用 `err.describe()` 显示说明。

| 错误 | 含义 |
| --- | --- |
| `InvalidJson(reason)` | 标准库拒绝输入，如语法错误、尾随内容、非法转义或重复键。说明文字由标准库提供，可能含输入片段 |
| `ExpectedObject` | 根值必须是一个对象 |
| `MissingField(name)`、`UnexpectedField(name)` | 缺少必需字段或存在额外字段，附解码后的字段名 |
| `ExpectedArray(path)` | `headers`、`rows` 或某一行不是数组 |
| `ExpectedString(path)` | 某个表头或单元格不是字符串 |

结构错误路径中的数组下标从 **0** 开始。把示例中第二行的 `"2.5"` 改为数字 `2.5`，会得到 `ExpectedString("$.rows[1][1]")`，不会进入整数校验。解析成功后的表格诊断仍从 **1** 开始计行、计列。

## 整数键转换预览

运行 `moon run --frozen cmd/key_audit`，或在有本地工具目录的工作区运行 `pwsh -NoProfile -File .\scripts\check-local.ps1 -KeyAudit`。[示例](cmd/key_audit/main.mbt)传入一列 `id`，依次是 `"01"`、`"1"`、`"01"`、`""`、`"02"`、`"+1"`、`"+1"`、`"?"`、`"2147483648"`。

```text
row 2 | '1' -> 1 | new | first integer at row 1 '01'
row 3 | '01' -> 1 | existing (same text as row 1) | first integer at row 1 '01'
row 6 | '+1' -> 1 | new | first integer at row 1 '01'
row 7 | '+1' -> 1 | existing (same text as row 6) | first integer at row 1 '01'
row 4 | id (#1) | required | empty string
row 8 | id (#1) | integer | expected [+-]?[0-9]+
row 9 | id (#1) | overflow | outside signed 32-bit range
```

第 6 行的 `+1` 第一次出现，转换后会与第 1 行的 `01` 合并。第 7 行的 `+1` 在第 6 行已经出现，只计为原有重复。两种原文各自的首行和整数键的首行可以不同。示例先打印冲突，再打印无法参与转换的单元格。

调用 `@cellcheck.audit_integer_key(headers, rows, "id")` 可得到 `IntegerKeyAudit`。审计只读取输入，不替调用者决定是否合并记录。返回结构中的两个数组可以被调用方修改，导出报告前请保留原序。

| 返回字段 | 判定与边界 |
| --- | --- |
| `column`、`column_index` | 只检查一个按列名精确绑定的必填键。列号从 1 开始。无法绑定时列号为 `None`，只记录一次表级诊断 |
| `issues` | 短行、空串、非法整数和溢出分别报告。它们没有合法整数键，不进入任何冲突组。即使两次输入同一个非法值也只分别报告转换错误。查看所有非空原文重复请用原有 `validate` 的 `unique=true` |
| `conflicts` | 按行序返回每个有效整数键首行之后的记录。每行最多一条，不枚举所有行对。冲突保留当前 `row`、`raw`、转换值 `value` 及该整数最早的 `first_row` 和 `first_raw` |
| `first_exact_row`、`is_new()` | 若有更早的相同原文，给出其首行，归为原有重复。否则 `is_new()` 为真，表示转换使一种新写法第一次加入已有整数键 |

只模拟 ASCII 有符号十进制到 32 位整数的转换，`-0`、`+0` 和 `0` 得到同一整数。需要同时查看 `issues` 和 `conflicts`。遇到冲突不代表业务上应当合并，更不能只数不同整数就推断丢失了多少条业务记录。

### 单个编号写回文本后会变吗

`audit_integer_key` 只对某个整数键首次出现之后的有效行记录冲突。如果还关心原文能否保留，直接调用 `preview_integer_roundtrip(headers, rows, name, limit=100)`。返回的 `IntegerRoundtripPreview` 包含完整的原审计结果 `audit`，无需再跑一次审计。下面的例子来自[可运行测试](integer_roundtrip_test.mbt)。

```moonbit
test "one unique key can change spelling without a collision" {
  let headers = ["tag", "id"]
  let rows = [["a", "06073"]]
  let preview = @cellcheck.preview_integer_roundtrip(headers, rows, "id")
  assert_eq(preview.audit.issues.length(), 0)
  assert_eq(preview.audit.conflicts.length(), 0)
  assert_eq(preview.difference_count, 1)
  assert_eq(preview.differences_truncated, false)
  let d = preview.differences[0]
  assert_eq((d.row, d.column, d.column_index), (1, "id", 2))
  assert_eq((d.raw, d.value, d.canonical), ("06073", 6073, "6073"))
  assert_eq(headers, ["tag", "id"])
  assert_eq(rows, [["a", "06073"]])
}
```

每个通过原有整数解析的单元格都与该整数的规范十进制文本比较。规范形式使用 ASCII 数字，只有负数带 `-`，没有前导零。零统一为 `"0"`，包括 `"-0"` 和 `"+000"`。不去除首尾空白，`" 01"` 与 `"01 "` 均报 `integer`。空串、短行、格式错误和溢出只产生原有诊断，无法绑定列时只返回表级诊断。

以下各行在同一列中依次出现，说明两种判断可以独立发生。

| 行 | 原文 | 规范文本 | 有往返差异 | 整数键冲突 |
| --- | --- | --- | --- | --- |
| 1 | `06073` | `6073` | 有 | 无，首次出现 |
| 2 | `6073` | `6073` | 无 | 新冲突，整数首行为 1 |
| 3 | `06073` | `6073` | 有 | 原有重复，原文首行为 1 |
| 4 | `+6073` | `6073` | 有 | 新冲突，整数首行为 1 |
| 5 | `+6073` | `6073` | 有 | 原有重复，原文首行为 4 |
| 6 | `8` | `8` | 无 | 无，首次出现 |

- **差异明细**　`differences` 按行序记录原文与规范文本不同的每一次出现。每条包含从 1 开始的 `row` 和物理列号 `column_index`、列名 `column`、原文 `raw`、整数 `value` 与规范文本 `canonical`。差异本身不属于错误，预览不会修改或修复输入。
- **独立上限**　`difference_count` 为全部差异行数。默认最多保留前 100 条明细，`limit` 为非正数时只统计差异。只要有差异明细被省略，`differences_truncated` 就为真。完整的 `audit.issues` 和 `audit.conflicts` 始终保留。预览仍扫描整列，上限不约束总内存或原文长度。
- **预览不脱敏**　`preview_integer_roundtrip(..., limit=0)` 只清空返回的差异明细。`preview.audit.issues` 中的 `actual`、`preview.audit.conflicts` 中的 `raw` 和 `first_raw` 仍可能保留原文。只需要计数时请单独读取计数，不要直接记录整个预览。
- **JSON 版本 1 保持不变**　`@cellcheck.report_json(IntegerKey(preview.audit), limit=3)` 仍只在错误和冲突间共享 3 条额度。差异明细及其计数不进入 JSON，也不影响报告的 `truncated`。需要差异的 MoonBit 调用方直接读取预览结果。

这里模拟的是已解码字符串经有符号 32 位整数再写回十进制文本的过程，不涉及 CSV 读取、类型推断或自动修复。示例使用合成数据，尚无真实用户需求证据。

## 把诊断交给其他程序

`Diagnostic::describe()` 为人阅读而省略了原值，列名和说明也可能含竖线或换行。需要把结果交给其他程序时，调用 `@cellcheck.report_json(report, limit=100)` 得到一个 JSON 对象的紧凑文本。它只编码已有结果，不重新解析表格或运行规则。

| 传入的 `Report` | 输出的 `kind` | 内容 |
| --- | --- | --- |
| `Validation(issues)` | `validation` | 传入 `validate` 的返回数组。输出 `issue_count`、`issues` 和 `truncated` |
| `IntegerKey(audit)` | `integer_key` | 传入 `audit_integer_key` 的结果。除以上字段外还有 `column`、`column_index`、`conflict_count` 和 `conflicts` |
| `InputError(err)` | `input_error` | 传入捕获的 `JsonTableError`。输出 `code`、`path`、`field` 和 `reason`。这是一次解析失败，无明细数组，始终返回该错误 |

例如，对快速开始中的 `issues` 调用 `@cellcheck.report_json(Validation(issues), limit=1)`，会保留首条 `qty` 诊断，`issue_count` 仍为 2，`truncated` 为 `true`。

### 从输入到报告的示例

运行 `moon run --frozen cmd/json_report`，或在有本地工具目录的 Windows 工作区运行 `pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonReport`。[示例](cmd/json_report/main.mbt)的内置输入为 `{"headers":["id"],"rows":[["01"],["+1"],[""],["+1"],["?"]]}`。

```moonbit
fn id_report(text : String) -> String {
  let table = @cellcheck.parse_json_table(text) catch {
    err => return @cellcheck.report_json(InputError(err))
  }
  let audit = @cellcheck.audit_integer_key(table.headers, table.rows, "id")
  @cellcheck.report_json(IntegerKey(audit), limit=3)
}
```

实际输出为单行，下面为便于阅读加了缩进。

<!-- cmd/json_report -->
```json
{
  "version": 1,
  "kind": "integer_key",
  "column": "id",
  "column_index": 1,
  "issue_count": 2,
  "conflict_count": 2,
  "truncated": true,
  "issues": [
    {"row": 3, "column": "id", "column_index": 1, "rule": "required",
     "reason": "empty string", "actual": "", "first_row": null}
  ],
  "conflicts": [
    {"row": 2, "raw": "+1", "value": 1, "first_row": 1, "first_raw": "01",
     "first_exact_row": null, "is_new": true},
    {"row": 4, "raw": "+1", "value": 1, "first_row": 1, "first_raw": "01",
     "first_exact_row": 2, "is_new": false}
  ]
}
```

两个数组共用 3 条明细的额度，所以选中第 2、3、4 行，第 5 行的非法整数仅计入总数。第 4 行与第 2 行原文相同，整数键最早出现在第 1 行。若改用 `limit=1`，唯一的明细是第 2 行冲突。此时 `issues=[]`，但 `issue_count=2`、`conflict_count=2`，且 `truncated=true`。错误先出现时也可能只剩错误明细。请读取两个总数和 `truncated`，不能根据空数组判断某类问题不存在。

### 版本 1 的读取约定

- **条数**　`limit` 默认 100，非正数只返回校验或审计的元数据和空数组。计数为截断前的完整条数，有任意明细被省略时 `truncated` 为真。校验按原诊断顺序取前若干条，同一行的多条诊断分别计数。整数键审计的错误与冲突共享额度。上限不限制字符串长度、输出字节数或上游校验的内存占用。
- **审计顺序**　请直接传入审计结果或往返预览的 `audit`。[导出函数](report.mbt)依次比较 `issues` 和 `conflicts` 中下一条的行号，取原序中最早的若干条，仍分两个数组输出。它不检查顺序或重新排序。若调用方已重排数组，截断时就不保证保留全局最早的记录。需要不同显示顺序时请对副本排序。
- **位置和空值**　每条 `issues` 明细包含下文列出的全部 7 个诊断字段。数据行号和物理列号从 1 开始。无对应值的可选字段保留键并写成 JSON `null`，包括表级错误的行号和短行缺失的原值。空串 `""` 与文本 `"null"` 都保留为字符串。
- **冲突**　每条 `conflicts` 明细保留 `IntegerConflict` 的全部 6 个字段。转换值 `value` 是 JSON 整数，`raw` 和 `first_raw` 是字符串。布尔值 `is_new` 来自 `is_new()`，仅在 `first_exact_row` 为 `null` 时为真。无效键仅进入 `issues`。
- **输入错误**　`code` 分别为 `invalid_json`、`expected_object`、`missing_field`、`unexpected_field`、`expected_array`、`expected_string`。语法或重复键错误的 `path` 为 `null`，根类型和字段错误为 `$`，数组和字符串错误保留从 0 开始的路径。仅缺字段和多字段错误在 `field` 中提供字段名，其他情况为 `null`。
- **转义和隐私**　标准库处理双引号、反斜杠和控制字符。用 JSON 解析器解码一次即可取得原字符串。截断不提供脱敏。`actual`、`raw` 和 `first_raw` 都可能泄露原文。上例第 1 行没有独立明细，原值 `"01"` 仍出现在第 2 行冲突的 `first_raw` 中。即使 `limit=0`，审计仍保留列名，输入错误仍会包含字段名或说明。枚举候选也可能出现在诊断说明中。记录日志或转发前请检查敏感内容。
- **稳定性**　先识别数字 `version` 和字符串 `kind`。版本 1 约定上述字段的名称、类型、空值语义、分类代码和数组顺序。调用方应容忍新增字段，遇到未知版本应显式处理。请按 `rule`、`code` 或 `is_new` 分支，避免依赖 `reason` 的措辞、对象键顺序、空白或转义拼写。

## 从另一个模块决定是否接收编号

[调用方示例](examples/consumer/main.mbt)在独立模块 `local/id_review` 中读取合成 JSON 表格。它用 `preview_integer_roundtrip(..., limit=0)` 检查固定的 `id` 列，再用 `report_json(IntegerKey(preview.audit), limit=0)` 输出审计摘要。两个上限各管一处，调用方只输出决定、差异计数和固定列名的摘要。

在已配置好本地 MoonBit 和标准库的环境中，从仓库根目录运行以下命令。

```sh
moon -C examples/consumer run --frozen --target wasm .
moon -C examples/consumer run --frozen --target js .
```

内置编号为 `"06073"` 和 `"8"`。第一行输出 `review | changed=1`，第二行是版本 1 的 JSON 审计摘要。错误和冲突总数均为 0，`truncated=false`，因为此报告不包含往返差异。

| 示例决定 | 条件 |
| --- | --- |
| `blocked` | JSON 表格无效、无法绑定唯一的 `id` 列、存在整数错误或键冲突。输入解析失败时只输出固定提示，不转发错误原文 |
| `review` | 审计没有错误和冲突，但至少一个编号写回后文本改变 |
| `pass` | 审计没有错误和冲突，且编号写回后文本不变。只要表头有效，零行也会通过 |

这些是示例调用方的选择，库不会自动接受、拒绝或修复数据。[消费者模块](examples/consumer/moon.mod)通过[局部工作区](examples/moon.work)使用当前检出的库源代码。这里验证本地模块间的导入和调用，不涉及注册表发布或安装。

## 复现测试和示例

在有本地工具目录的 Windows 工作区，[脚本](scripts/check-local.ps1)核对工具摘要，对主模块和消费者分别执行严格检查、测试、构建并运行示例。脚本比对快速开始源码及三个文本示例的文档输出，另用 [JSON 样例检查](scripts/report-example.ps1)将单行报告与上面的完整对象逐项比对，再运行[正反例测试](scripts/test-report-example.ps1)。最后核对消费者的两行输出，包括完整的 JSON 摘要。JS 运行另需 PATH 中已有 Node.js。

固定样例检查要求字段集合、JSON 类型、值、数组长度和顺序一致，拒绝重复键。样例中的数字均按 32 位整数字面量检查，`1.0` 不通过。对象键顺序、行内空白和等价字符串转义可变化。这项回归检查会比对 `reason` 等具体文本，只适用于固定示例。`-JsonReport` 快捷命令只运行示例并输出原始报告，完整检查请使用下面的命令。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1
pwsh -NoProfile -File .\scripts\check-local.ps1 -Target js
```

在已配置 MoonBit 的环境中，以下命令验证主模块的 Wasm 后端。验证 JS 时，将各行的 `--target wasm` 换为 `--target js`。

```sh
moon version
moon check --frozen --target wasm --deny-warn --no-mbti
moon test --frozen --target wasm
moon build --frozen --target wasm
moon run --frozen --target wasm cmd/quickstart
moon run --frozen --target wasm cmd/key_audit
moon run --frozen --target wasm cmd/json_table
moon run --frozen --target wasm cmd/json_report
moon run --frozen --target wasm cmd/demo
```

[订单示例](cmd/demo/main.mbt)使用 5 行合成数据，另覆盖缺列、短行、必填、溢出、范围和重复来源。库测试覆盖[基础校验](cellcheck_test.mbt)、[整数键审查](integer_key_test.mbt)、[整数往返差异](integer_roundtrip_test.mbt)、[JSON 输入](json_table_test.mbt)和[报告输出](report_test.mbt)。[快速开始](cmd/quickstart/quickstart_wbtest.mbt)、[转换示例](cmd/key_audit/key_audit_wbtest.mbt)、[JSON 输入示例](cmd/json_table/json_table_wbtest.mbt)、[报告示例](cmd/json_report/json_report_wbtest.mbt)和[订单示例](cmd/demo/demo_wbtest.mbt)各有一项回归测试。工具版本、后端、运行结果与单文件验证的区别见[验证记录](VERIFICATION.md)。

## 公开接口

[api.mbt](api.mbt) 定义基础校验，[json_table.mbt](json_table.mbt) 定义 JSON 表格输入，[integer_key.mbt](integer_key.mbt) 定义整数键审计，[integer_roundtrip.mbt](integer_roundtrip.mbt) 定义往返预览，[report.mbt](report.mbt) 定义 JSON 报告。完整签名见编译器生成的[公开接口清单](pkg.generated.mbti)。这里的“原文”指解析器交付的单元格字符串，无法还原文件中的引号、转义或物理行号。

- `column(name, kind, required=false, unique=false) -> Column` 为一个列名指定一种 `Kind`，另可要求非空和唯一。
- `validate(headers, rows, schema) -> Array[Diagnostic]` 接收 `Array[String]`、`Array[Array[String]]` 和 `Array[Column]`。空结果表示所声明的检查没有发现问题。调用不修改输入。

| 诊断字段 | 含义 |
| --- | --- |
| `row : Int?` | 从 1 开始的数据行号，不含表头。表头或配置问题为 `None` |
| `column : String`、`column_index : Int?` | 声明的列名和从 1 开始的物理列号。配置错误、缺列或同名表头无法绑定时列号为 `None` |
| `rule : String`、`reason : String` | 供程序分组的规则代码和供人阅读的具体原因。请按代码判断，说明文本可以变化 |
| `actual : String?` | `Some("")` 表示存在的空串，`None` 表示缺少单元格或没有对应数据行 |
| `first_row : Int?` | 仅 `unique` 提供首次出现的行号，后续重复均指向同一行 |

`Diagnostic::describe()` 输出位置、规则和原因，省略 `actual`。订单示例为便于审阅另行打印了合成原值。接入真实数据时要留意原值、列名和枚举候选可能包含敏感信息或换行，显示文本也不适合反向解析。

## 边界约定

[validate.mbt](validate.mbt) 先绑定表头，再逐行检查。表级诊断按声明次序先输出，其后按数据行、声明次序输出。一次调用内每个已绑定列独立记录首次出现的值。

| 情况 | 规则和处理 |
| --- | --- |
| 配置错误 | `schema` 标记空列名、倒置区间、空候选集或含空串的候选集。该声明跳过。重名声明只处理第一条，后续逐条报错，即使第一条无效也不替换 |
| 缺列、同名表头 | 精确匹配列名，区分大小写。每个有效声明都需要唯一匹配的表头，缺失报 `missing_column`，歧义报 `ambiguous_column`。每列只报一次，跳过该列所有单元格，有零行数据时也检查表头 |
| 短行和多余列 | 已绑定的位置不存在时报 `missing_cell`，即使该列允许空串。忽略未声明的列和超出表头宽度的值，空模式不检查行宽 |
| 空值 | 只有 `""` 为空。必填时报 `required`，空串始终跳过其他检查。空白、`NA`、`null` 都是普通文本。没有独立的数据库 NULL 类型 |
| `Text`、`Integer` | `Text` 接受任意非空串。整数须完整匹配 ASCII `[+-]?[0-9]+`，允许前导零。语法错报 `integer`，超出 −2147483648 至 2147483647 报 `overflow`。两者并存时优先报语法错 |
| `IntRange(lo, hi)` | 沿用整数检查，只在解析成功后检查闭区间，越界报 `range`。上下限可以相等 |
| `OneOf(values)` | 原文精确匹配，未命中报 `enum` 并列出候选。不去空白、不折叠大小写、不做 Unicode 归一化 |
| `unique=true` | 按非空原文比较，`01`、`+1`、`1` 互异。无效非空串也参与，重复时在值错误之后追加 `unique`。每次调用重新计数 |

## 能力限制

- **输入** 仅支持已有字符串数组和上述 JSON 文本格式。没有 JSONL、对象行、JSON 规则配置、CSV 读写、文件或标准输入命令行入口。示例中的行号不能直接当作源文件行号。
- **规则** 仅检查已声明的列，不能用来保证整张表列数一致。没有类型推断、浮点或日期校验、跨列关系、自动修复和缺失值填补。
- **规模** JSON 入口先把整段文本解析为内存中的 JSON 值，再构造表格。所有输入行、诊断和去重键驻留内存，往返预览和 JSON 报告的 `limit` 分别限制预览保留的差异条数和报告导出的错误与冲突总条数。未实现流式处理，也未设置输入大小或校验错误条数上限。[整数解析](decimal.mbt)逐字符扫描，枚举逐项查找。没有大表性能基准。
- **验证范围** Windows x64 上的 Wasm 和 JS（Node.js）调试构建均通过主模块同一套 50 项测试，包括 45 项库测试和 5 项示例回归。独立消费者的 [3 项测试](examples/consumer/consumer_wbtest.mbt)也分别通过。脚本的 2 个正例、30 个负例另计。早期浏览器单文件结果仅覆盖基础规则和订单示例。未验证浏览器集成、原生后端、发布构建或真实业务数据。

## 来源与许可

代码、测试、示例和文档的编写使用了 AI 辅助。实现参考 MoonBit 官方文档和本地标准库。对 `moon-missingness` 与 `mooncsv` 的了解来自文档，其他同类工作线索及其出处见 [SOURCES.md](SOURCES.md)。未运行这些项目做对照，现有测试只说明 Cellcheck 在给定样本上的行为。

项目贡献者有权授权的内容采用 [MIT 许可证](LICENSE)，署名为 `Copyright (c) 2026 Cellcheck contributors`。MoonBit 工具链、标准库、参考项目及其文档保留各自的权利和许可。
