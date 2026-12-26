# Cellcheck · 表格单元格校验

Cellcheck 是一个 MoonBit 本地原型，按列名校验已解析的字符串表格。给定表头、数据行和列规则，返回包含位置、原值、规则和原因的诊断。例如订单号 `01` 和 `1` 都能读作整数，按原文检查唯一性时它们仍是两个不同的编号。

## 离线快速开始

在项目根目录运行以下命令。当前 Windows x64 工作区已经有 PowerShell 7 和 `.tools/moon` 内的 MoonBit 工具及标准库。脚本只在当前进程内配置工具路径，退出时恢复环境。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1 -Quickstart
```

如果 `moon` 已在 PATH 中且标准库可用，直接执行 `moon run --frozen cmd/quickstart` 即可。两种方式都使用本地合成数据，无需联网、输入文件或第三方包。`.tools/` 受 [忽略规则](.gitignore) 排除，仅复制项目源码时需要另备完整工具链。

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

## 复现测试和两个示例

在这份 Windows 工作区，省略 `-Quickstart` 即可完整复验。[脚本](scripts/check-local.ps1)核对工具摘要，执行严格检查、测试和构建，再运行两个示例。它还会将快速开始的源码和实际标准输出与上面的两个代码块比对。编辑示例后，请同步更新相应的[回归测试](cmd/quickstart/quickstart_wbtest.mbt)和文档。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1
```

在已配置 MoonBit 的环境中，以下命令可单独检查、测试、构建并运行两个包。只复验最小示例的回归测试可运行 `moon test --frozen cmd/quickstart`。

```sh
moon version
moon check --frozen --deny-warn
moon test --frozen
moon build --frozen
moon run --frozen cmd/quickstart
moon run --frozen cmd/demo
```

[订单示例](cmd/demo/main.mbt)使用 5 行合成数据，另覆盖缺列、短行、必填、溢出、范围和重复来源。[订单测试](cmd/demo/demo_wbtest.mbt)固定了全部 8 行输出。项目测试包括 [12 个库用例](cellcheck_test.mbt)和每个示例各 1 个用例。工具版本、后端、运行结果与早期单文件验证的区别见[验证记录](VERIFICATION.md)。

## 公开接口

[api.mbt](api.mbt) 定义两个入口和只读结果，编译器生成的[公开接口清单](pkg.generated.mbti)便于审阅。这里的“原文”指解析器交付的单元格字符串，无法还原文件中的引号、转义或物理行号。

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

- **输入** 仅支持已解析的字符串数组。没有 CSV 读写、通用文件命令行入口或数据库 NULL 类型。示例中的行号不能直接当作源文件行号。
- **规则** 仅检查已声明的列，不能用来保证整张表列数一致。没有类型推断、浮点或日期校验、跨列关系、自动修复和缺失值填补。
- **规模** 所有输入行、诊断和去重键驻留内存，未实现流式处理或错误条数上限。[整数解析](decimal.mbt)逐字符扫描，枚举逐项查找。没有大表性能基准。
- **验证范围** 已在 Windows x64 的默认 Wasm 调试后端验证。未验证其他系统、原生后端、JavaScript 项目构建或发布构建。

## 参赛前的判断

通用列检查、范围、唯一性和缺值定位与已有库重叠明显。可评审的重点是如何把原字符串的整数语法、溢出、枚举和重复来源合并成一致的诊断。详见[生态核查与许可说明](SOURCES.md)。保留独立库还是收窄为现有工具的补充，仍需判断。

当前模块名 `local/cellcheck` 是本地占位。尚未选定开源许可、建立公开仓库或形成可追溯提交。若决定继续参赛，应先核对当期要求、确认名称与许可，再决定如何公开并保留真实提交历史。这里没有报名、初审结论或奖励承诺。
