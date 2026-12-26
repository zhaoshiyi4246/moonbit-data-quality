# 验证记录

## 本地项目结果

2026-12-26，Windows x64，已有本地工具链，调试构建。Wasm 和 JS（Node.js）各运行主模块 50 项、独立消费者 3 项，全部通过。按测试文件、行号和名称核对 `--verbose` 输出，两端主模块的 50 条 `ok` 记录完全相同。主模块的四个文本示例与各自测试中的字符串逐行比对，报告示例按解析后的 JSON 值比对。复验使用 `--frozen` 禁止依赖同步，全程离线。

| 工具 | 实际版本 |
| --- | --- |
| `moon version` | `moon 0.1.20261218 (6ec65ea 2026-12-18)` |
| `moonc -v` | `v1.0.0-rc3+59b6157b9 (2026-12-22)` |
| `node --version` | `v24.24.0` |
| PowerShell 与 .NET | `7.7.0` 与 `11.0.0`，使用运行时自带的 `System.Text.Json` |
| 官方标准库 | `moonbitlang/core 0.1.20261223+59b6157b9` |

在已准备好 `.tools/` 的项目根目录，以下两次完整运行均退出 0。脚本会校验本地工具摘要，并在退出时恢复进程环境。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1 -Target wasm
pwsh -NoProfile -File .\scripts\check-local.ps1 -Target js
```

如使用已在 PATH 中的完整工具链，可直接按下面两列复现。两列的命令本轮均退出 0。主模块的常规检查、测试、构建与五个示例由[脚本](scripts/check-local.ps1)运行，另行执行详细测试和示例输出比对。

| Wasm 命令 | JS 命令 | 两个后端各自的结果 |
| --- | --- | --- |
| `moon check --frozen --target wasm --deny-warn --no-mbti` | `moon check --frozen --target js --deny-warn --no-mbti` | 严格检查通过 |
| `moon test --frozen --target wasm` | `moon test --frozen --target js` | `Total tests: 50, passed: 50, failed: 0.` |
| `moon test --frozen --target wasm --verbose` | `moon test --frozen --target js --verbose` | 45 个库黑盒测试、5 个示例白盒测试逐项显示 `ok` |
| `moon build --frozen --target wasm` | `moon build --frozen --target js` | 五个示例均生成对应后端产物 |
| `moon run --frozen --target wasm cmd/quickstart` | `moon run --frozen --target js cmd/quickstart` | [2 行](cmd/quickstart/quickstart_wbtest.mbt)全部匹配 |
| `moon run --frozen --target wasm cmd/key_audit` | `moon run --frozen --target js cmd/key_audit` | [7 行](cmd/key_audit/key_audit_wbtest.mbt)全部匹配 |
| `moon run --frozen --target wasm cmd/json_table` | `moon run --frozen --target js cmd/json_table` | [3 行](cmd/json_table/json_table_wbtest.mbt)全部匹配 |
| `moon run --frozen --target wasm cmd/json_report` | `moon run --frozen --target js cmd/json_report` | [1 个 JSON 对象](cmd/json_report/json_report_wbtest.mbt)，与 README 报告一致 |
| `moon run --frozen --target wasm cmd/demo` | `moon run --frozen --target js cmd/demo` | [8 行](cmd/demo/demo_wbtest.mbt)全部匹配 |

### 共享扫描与零条预览明细

核对 `606baa3` 时，README 已说明审计数组始终保留、JSON 截断不脱敏和缺少大表基准。本轮在预览入口旁明确 `limit=0` 的含义，并给[往返测试](integer_roundtrip_test.mbt)增加一个独立的混合样本。直接审计和往返预览都使用 `scan_integer_key`，单看两者是否相等会漏掉共同的错误。

- 11 行合成数据中，键位于第 2 列。手工列出列名和物理列号、错误行 2、4、6、8 的全部诊断字段，以及冲突行 3、7、9、10 的全部字段和 `is_new()`。其中第 7 行与第 3 行原文相同，整数最早出现在第 1 行。预期值不调用审计、预览、解析器或报告编码器生成。
- 对直接审计和差异上限 0、2、5 的三次预览分别做相同的逐字段检查。差异行是 1、3、5、7、10。上限为 0 时 `differences=[]`、`difference_count=5`、`differences_truncated=true`。仍能读取诊断的 `actual` 和冲突的 `raw`、`first_raw`。
- 最初测试辅助函数只声明 `raise Failure`，严格的错误类型检查报 4118。改为与 `assert_eq` 兼容的 `raise` 后，以下命令各通过 9/9，已计入主模块 50 项。

```sh
moon test --frozen --target wasm --package local/cellcheck --file integer_roundtrip_test.mbt --verbose
moon test --frozen --target js --package local/cellcheck --file integer_roundtrip_test.mbt --verbose
```

这些测试只核对内容和条数。即使不保留差异明细，仍会扫描全列、为每个有效整数生成规范文本并维护索引和完整审计。没有测量大表吞吐量、延迟或峰值内存，不能从短样本的测试结果推断容量。

### 当前源码的跨模块调用

主模块内的五个示例无法检验另一个模块的依赖解析。`1232b05` 早于往返预览，旧实验不计入本次证据。单独建立的[本地工作区](examples/moon.work)只在示例目录生效，包含仓库根模块和[消费者](examples/consumer/moon.mod)。试验时本地工具拒绝旧式 `moon.mod.json` 和带内联路径的错误声明。最终用 `moon.mod` 声明 `local/cellcheck@0.1.0`，以工作区成员解析当前源码。仓库根目录没有新增 `moon.work`。

从仓库根目录运行以下命令。末尾的 `.` 指消费者包。完整检查脚本也运行检查、测试、构建和示例。详细测试列表和编译计划另行核对。

```powershell
foreach ($target in 'wasm','js') {
    moon -C examples/consumer check --frozen --target $target --deny-warn --no-mbti .
    moon -C examples/consumer test --frozen --target $target --verbose .
    moon -C examples/consumer build --frozen --target $target .
    moon -C examples/consumer run --frozen --target $target .
    moon -C examples/consumer run --frozen --target $target --dry-run .
}
```

- 两份编译计划均显示当前根目录的 `integer_roundtrip.mbt` 编入 `local/cellcheck`，`local/id_review` 导入该库的 `cellcheck.mi`。两个后端严格检查、构建和实际运行均通过。[消费者白盒测试](examples/consumer/consumer_wbtest.mbt)各 3/3，文件、行号和名称一致，单独计数。
- [示例](examples/consumer/main.mbt)首行均为 `review | changed=1`。第二行按 JSON 值核对为固定的 `id` 列、第 1 列、0 条错误、0 条冲突、两个空数组及 `truncated=false`。脚本要求恰好两行。混合样本测试另确认错误、冲突各 1 条时只有摘要，`truncated=true`。还覆盖了空表、规范编号、非法整数、重复、缺列、重名列和无效表格。
- 该验证使用本机两个模块和现有工具链，不检验注册表发布、下载安装、跨版本兼容性或生产数据隐私。固定示例主动限制输出，预览对象本身仍包含原值。

### JSON 样例检查漏检与修复

`1232b05` 到 `f32e048` 的 `scripts/check-local.ps1` 和 `report.mbt` 没有变化。改动前，在 `f32e048` 把 [README](README.md) 样例压成一行后，重放原脚本第 72–76 行。正常样例通过，但下列前八项变异也都得到 `rejected=False`，仅最后两项得到 `True`。原检查将结果转成 PowerShell 对象，比较时会发生类型转换或数组展开，且没有检查计数及明细。这个失败发生在检查脚本，未观察到两端示例自身输出错误。

下面的命令复用 `606baa3` 的[测试数据](scripts/test-report-example.ps1)，对同一批单行输入重放旧判断。首行测试摘要来自新检查，后续 `rejected` 来自旧判断。无需切换提交。

```powershell
& {
    . .\scripts\test-report-example.ps1
    foreach ($name in 'string version','boolean version','array version','root array',
                      'issue count','conflict count','truncated','number as raw',
                      'wrong version','wrong kind') {
        $report = ConvertFrom-Json -InputObject $invalid[$name]
        $rejected = $report.kind -cne 'integer_key' -or $report.version -ne 1
        "$name rejected=$rejected"
    }
}
```

完整运行现在调用[样例检查](scripts/report-example.ps1)，用 `System.Text.Json.JsonDocument` 读取唯一标记的 README 对象和实际单行输出。按 JSON 类型逐层比较，键名和解码字符串按序数比较，数组保持顺序。数字限定为本样例使用的 32 位整数字面量，拒绝 `1.0`。检查同名键重复、字段增删以及所有值，包括 `reason`。另在[示例白盒测试](cmd/json_report/json_report_wbtest.mbt)中独立列出完整预期对象。该严格比较只用于固定案例，版本 1 的普通读取方仍可容忍新增字段。

单独复验脚本与 MoonBit 报告测试的命令如下。PowerShell 脚本可从项目根目录独立运行。其余命令使用上表中的本地工具环境。

```powershell
pwsh -NoProfile -File .\scripts\test-report-example.ps1
moon test --frozen --target wasm --package local/cellcheck --file report_test.mbt --verbose
moon test --frozen --target js --package local/cellcheck --file report_test.mbt --verbose
moon test --frozen --target wasm cmd/json_report --verbose
moon test --frozen --target js cmd/json_report --verbose
```

- 脚本接受 2 个正例，含对象键重排、等价转义和行内空白。30 个负例全部被拒绝，另覆盖数组替代对象、空值变字符串、缺项、额外字段、转义后重复的键、数组缩短或换序、非单行输出和无效 JSON。这些用例直接调用与实际输出相同的比较函数，未逐个替换编译产物。另在独立 `pwsh -NoProfile` 进程调用该函数，正常样例退出 0，字符串版本、布尔版本、根数组、两种错误计数和重复键这 6 项各退出 1。脚本只在本机的 PowerShell 版本上复验。
- Wasm 和 JS 各通过 10 个报告库测试和 1 个报告示例测试，已计入 `606baa3` 当时的 49 项。该次新增的库测试让错误或冲突分别先用完唯一的额度。两个总数均为 1，另一类明细为空，`truncated=true`。额度为 0 时两类都为空，仍有列名。额度为 1 时可读到错误原值 `actual`，或冲突的 `raw` 和第 1 行的 `first_raw`。限制条数不能用于脱敏。
- 另用临时用例在两个后端实测合并顺序。在 `report_test.mbt` 中对同一列依次审计 `"01"`、`"bad"`、`"1"`、`"?"`、`"+1"`，按上面两条针对该文件的命令运行。每次导出均取 `limit=2`。原序得到错误行 `[2]` 和冲突行 `[3]`。交换两条错误后得到 `[4]` 和 `[3]`。继续交换两条冲突后得到 `[4,2]` 和 `[]`。合并按两个数组的当前位置比较，依赖原始行序。重排后的具体结果仅为观察，未固化为回归要求。临时用例未保留，也未计入总数。
- 与 `f32e048` 比对，`report.mbt` 只增加注释，公开接口和示例入口未变。原有按行合并、共享额度和版本 1 的输出语义保持不变。

### 整数键往返文本差异

先在 `1232b05` 的原实现上用 Wasm 和 JS 跑单值用例。只有一行 `"06073"` 时，整数键审计有 0 条错误、0 条冲突，版本 1 报告在 `limit=0` 下仍为 `truncated=false`。新增的[只读预览](integer_roundtrip.mbt)对同一输入记录 1 条差异，规范文本为 `"6073"`。这个用例说明了两种检查的区别，未验证真实用户需求。

在 `f32e048` 开发期间，以下命令更新[公开接口清单](pkg.generated.mbti)并单独复跑当时的[往返测试](integer_roundtrip_test.mbt)，两个后端各 8/8。README 中的单值示例与该文件中的测试代码一致。

```sh
moon check --frozen --target wasm --deny-warn
moon test --frozen --target wasm --package local/cellcheck --file integer_roundtrip_test.mbt --verbose
moon test --frozen --target js --package local/cellcheck --file integer_roundtrip_test.mbt --verbose
```

- 用明确给出的规范文本核对正负号、前导零、负零、256 个前导零和有符号 32 位整数两端。短行、空串、含空白的文本、非 ASCII 数字、无效符号、溢出及溢出后带非法字符的输入只产生原有诊断。
- 覆盖空表、绑定失败、物理列号、输入保持原样，以及同一整数下的首次出现、新拼写和原文重复。逐行核对差异位置、整数首次出现的行和原文首次出现的行。
- 101 个 `"+1"` 产生 101 条差异，默认仅保留前 100 条，完整审计仍含第 101 行的冲突。交叉检查 7 个预览上限和 5 个报告上限，将预览附带的审计与直接审计分别导出为 JSON，解析后的值逐组相等。版本 1 的 `truncated` 只反映报告省略的错误和冲突。未测大表内存占用。
- 与 `1232b05` 的公开接口清单比对，除新增的 `preview_integer_roundtrip`、`IntegerRoundtripPreview` 和 `IntegerTextDifference` 外，其余声明保持一致。

### 版本 1 的 JSON 报告

先检查了[原有诊断](api.mbt)和[整数键示例](cmd/key_audit/main.mbt)。MoonBit 调用方可以直接读结构体，但 `describe()` 会省略原值，按分隔符拆分显示文本也无法可靠还原包含换行或竖线的字段。[报告入口](report.mbt)直接使用结构体中的字段，无需重新校验或解析说明文字。

开发 JSON 报告时，在脚本使用的同一本地环境中运行以下命令，生成接口并单独复验当时新增的 [9 个库测试](report_test.mbt)和 [1 个示例测试](cmd/json_report/json_report_wbtest.mbt)。两个后端均为 9/9 和 1/1，已计入上表。

```sh
moon check --frozen --target wasm --deny-warn
moon test --frozen --target wasm --package local/cellcheck --file report_test.mbt --verbose
moon test --frozen --target js --package local/cellcheck --file report_test.mbt --verbose
moon test --frozen --target wasm cmd/json_report --verbose
moon test --frozen --target js cmd/json_report --verbose
```

- 用标准库重新解析报告并拒绝重复对象键。核对表级问题、物理列号、首次重复行、短行的 `null`、空串与文本 `"null"`。列名、候选值和原值覆盖引号、反斜杠、控制字符、中文、组合字符及表情。另测全部六种输入错误的代码、路径和字段名。
- 原文不同但整数相同、原文重复、非法值被排除、无数据、重名表头、负零和 32 位整数两端均有断言。对错误和冲突交错出现的两组样本，逐个核对不同上限下的行号、总数和截断标志，检查导出后原数组仍保持顺序。
- 101 条诊断默认只导出前 100 条，末条独有的原值未进入输出。另测负值、零、恰好容纳全部记录和 32 位最大上限。测试验证明细条数，未测超长字符串、输出字节上限或大表内存消耗。原值和错误说明未做脱敏。

两个快捷命令各输出一份单行报告，退出码均为 0。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonReport -Target wasm
pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonReport -Target js
```

`-JsonReport` 只运行示例，完整脚本的逐字段检查见上文。另行用 Node.js 的 `JSON.parse` 和 `assert.deepStrictEqual` 将两份报告与 [README](README.md) 中的 JSON 示例比较，字段、类型和数组顺序一致。合成输入产生 2 条错误、2 条冲突，额度为 3 时只导出第 2、3、4 行的明细。该检查允许对象键顺序和排版变化。

### JSON 表格输入

开发 JSON 输入时，另行运行以下命令。第一条更新[公开接口清单](pkg.generated.mbti)，后两条分别运行 [8 个 JSON 输入库测试](json_table_test.mbt)，各 8 项通过，0 项失败。单独复跑不重复计数。

```sh
moon check --frozen --target wasm --deny-warn
moon test --frozen --target wasm --package local/cellcheck --file json_table_test.mbt --verbose
moon test --frozen --target js --package local/cellcheck --file json_table_test.mbt --verbose
```

- 开发时第一次用 `assert_eq` 比较错误值，严格检查报 4018，提示 `JsonTableError` 缺少 `Debug`。为错误类型派生 `Eq` 和 `Debug` 后检查通过。
- 成功路径覆盖零列、零行、空行、短行、额外单元格、重名表头、空白、引号、反斜杠、换行、Unicode 转义和代理对。对同一张表调用原文唯一性检查和整数键审查，确认 `"01"` 与 `"1"` 在两种检查下的结果不同。
- 失败路径覆盖损坏或尾随 JSON、无效转义、重复键、错误根类型、缺字段、多字段、非数组字段和非数组行。整数、小数、指数、大整数、布尔值、`null`、数组和对象分别放入表头、普通单元格和超宽行的额外位置，核对错误类型与从 0 开始的路径。
- [JSON 示例测试](cmd/json_table/json_table_wbtest.mbt)另有 1 项，验证解析成功时的三条诊断，以及第二行第二格为 JSON 数字时仅返回 `input | $.rows[1][1]: expected a string`。第一行即使有业务错误，也没有部分校验结果。

单独运行示例的两个命令均退出 0。核对过 README 中的 JSON 输入和函数与[示例源码](cmd/json_table/main.mbt)一致。

```powershell
pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonTable -Target wasm
pwsh -NoProfile -File .\scripts\check-local.ps1 -JsonTable -Target js
```

两个后端的实际标准输出相同。

```text
row 2 | qty (#2) | integer | expected [+-]?[0-9]+
row 3 | id (#1) | unique | first seen at row 1
row 3 | qty (#2) | missing_cell | row ends before this column
```

本次从完整的 MoonBit 字符串开始，只测了[指定对象格式](README.md)。解析器会构造整个 JSON 值，遇到输入错误只报告一个。未验证字节编码转换、文件或标准输入、JSONL、流式处理、大输入的时间和内存上限。示例使用内置合成数据。

### 整数转换的对照与实际输出

- [基础测试](cellcheck_test.mbt) 12 项。原有 `unique=true` 按原文比较，`01` 与 `1` 互异。
- [整数键库测试](integer_key_test.mbt) 6 项。首个用例把原订单的同一组编号分别交给原文校验和整数键预览。原文检查只在第 3 行发现重复，第 4 行为空。转换预览保留上述信息并指出第 2 行将与第 1 行合并。另测两种首行不同、符号与前导零、32 位边界、空串、短行、类型错误、溢出、列绑定和调用隔离。
- 其中一个测试穷举 8 个手工标注字符串的 512 个有序三元组。对照逻辑直接在更早的行中找首个相同整数和首个相同原文，不使用被测的整数解析或映射来生成预期值。这是一个有限集合下的测试，不是 512 个独立项目测试，也不是任意输入的正确性证明。
- 五个示例各 1 项输出回归。[整数键示例](cmd/key_audit/main.mbt)的 9 行数据中有 2 行新增冲突、2 行已有重复、3 行被拒绝，其余 2 行各自首次出现。示例先输出冲突再输出拒绝原因，两个数组分别按行排序。

```text
row 2 | '1' -> 1 | new | first integer at row 1 '01'
row 3 | '01' -> 1 | existing (same text as row 1) | first integer at row 1 '01'
row 6 | '+1' -> 1 | new | first integer at row 1 '01'
row 7 | '+1' -> 1 | existing (same text as row 6) | first integer at row 1 '01'
row 4 | id (#1) | required | empty string
row 8 | id (#1) | integer | expected [+-]?[0-9]+
row 9 | id (#1) | overflow | outside signed 32-bit range
```

### 最小示例的实际标准输出

输入与规则见 [cmd/quickstart/main.mbt](cmd/quickstart/main.mbt)。第一行没有问题，第二行产生两条诊断。

```text
row 2 | qty (#2) | integer | expected [+-]?[0-9]+
row 2 | state (#1) | enum | expected one of [new, paid]
```

### 订单示例的实际标准输出

```text
table | region | missing_column | header not found
row 2 | qty (#3) | integer | expected [+-]?[0-9]+ | '2.5'
row 2 | state (#2) | enum | expected one of [new, paid] | 'NEW'
row 3 | id (#1) | unique | first seen at row 1 | '01'
row 3 | qty (#3) | range | expected 1 <= value <= 10 | '11'
row 4 | id (#1) | required | empty string | ''
row 4 | qty (#3) | overflow | outside signed 32-bit range | '2147483648'
row 5 | qty (#3) | missing_cell | row ends before this column
```

### 与上一轮的差别

历史上先有 12 个库测试和 1 个订单测试，加入快速开始后为 14 项。整数键预览新增 6 个库测试和 1 个示例回归，到 `954f79d` 为 21 项。JSON 输入再增加 8 个库测试和 1 个示例回归，到 `273db9d` 为 30 项。JSON 报告增加 9 个库测试和 1 个示例回归，到 `1232b05` 为 40 项。整数键往返预览增加 8 个库测试，到 `f32e048` 为 48 项。在 `606baa3` 新增 1 个共享额度和原值可见性的库测试，共 49 项。本轮新增 1 个混合审计库测试，主模块共 50 项。独立消费者测试和脚本正反例另计。浏览器单文件只覆盖最早的 13 项。

整数键开发期间，选择单个测试文件时最初只指定 `--file` 缺少包名，CLI 返回 2，未运行用例。改用 `moon test --frozen --package local/cellcheck --file integer_key_test.mbt --verbose` 后，6 个整数键库测试均通过。

## 工具来源与校验

依据 [MoonBit 下载页](https://www.moonbitlang.com/download/) 的 Windows x86-64 条目，以 `Invoke-WebRequest` 保存文件到 `.tools/`。先用 `Get-FileHash -Algorithm SHA256` 核对压缩包，匹配后解压。只提取所需的 `moon.exe`、`moonc.exe`、`moonrun.exe` 和 `mooninfo.exe`，各自在首次运行前与[官方逐文件清单](https://cli.moonbitlang.com/binaries/latest/moonbit-windows-x86_64.sha256)核对成功。以下摘要标识这次取得的文件，`latest` 链接将来可能变化。

| 本地归档与来源 | 对照依据 |
| --- | --- |
| [moonbit-windows-x86_64.zip](https://cli.moonbitlang.com/binaries/latest/moonbit-windows-x86_64.zip) | [官方 ZIP 校验文件](https://cli.moonbitlang.com/binaries/latest/moonbit-windows-x86_64.zip.sha256)，本地同名保存 |
| [core-0.1.20261223+59b6157b9.zip](https://download.mooncakes.io/user/moonbitlang/core/0.1.20261223%2B59b6157b9.zip) | [Mooncakes 官方版本清单](https://mooncakes.io/api/v0/manifest/moonbitlang/core@0.1.20261223+59b6157b9) 的 `metadata.checksum`，保存元数据至 `.tools/core.metadata.json` |

```text
185E2D51D0E8F64FBD08B78927F5F3EF10C88B7207ADCB3771ECD3222EDAE1B2  moonbit-windows-x86_64.zip
B071701B61C1BA604A2494309FDFFD381AD6BF24D85A42F72887CC82E254C768  core-0.1.20261223+59b6157b9.zip
```

Windows 压缩包未内置标准库。只读查看[官方安装脚本](https://cli.moonbitlang.com/install/powershell.ps1)确认标准库单独分发，未执行脚本。CLI 的 `core-latest.zip.sha256` 请求返回 HTTP 403，`core-latest.zip` 也无法与 Mooncakes **另一份归档**的摘要匹配。该副本没有解压或使用，已删除。这不能证明 CLI 归档损坏。实际使用的是上表中与编译器版本后缀一致、通过对应清单校验的官方标准库，解压到 `.tools/moon/lib/core`。

仅为运行命令的进程指定 `MOON_HOME` 和 `MOON_TOOLCHAIN_ROOT` 为 `.tools/moon` 的绝对路径，临时将其 `bin` 加在 PATH 前，临时目录放在 `.tools/tmp`。没有更改执行策略、永久 PATH 或系统配置。工具、归档和构建缓存由 [.gitignore](.gitignore) 排除。

### 故障和修正经过

1. 初始系统 PATH 中找不到 MoonBit，原先尝试的 `moon version`、`moon check`、`moon test` 和 `moon run cmd/demo` 均由 PowerShell 返回 1。后来获准使用项目本地工具链，才完成上面的项目验证。
2. 仅有二进制文件时，`moon check --frozen` 因缺少 `moonbitlang/core` 返回 −1。准备好官方标准库后运行 `moon -C .tools/moon/lib/core bundle --frozen --warn-list -a --target wasm-gc`，成功执行 155 个任务。这是额外的标准库准备步骤，项目本身实际使用默认 `wasm` 后端。
3. 下一次检查发现缺少自动生成接口所需的 `mooninfo.exe`，退出 101。从已核验的 Windows 归档补取并校验该文件后，项目检查得到 42 条警告、0 个错误。
4. 40 条警告来自黑盒测试的隐式包引用，改为 `@cellcheck.validate` 和 `@cellcheck.column`。另两条来自有歧义的空花括号，三个空映射统一采用 `Map([])`。同步调整单文件生成器，使测试和示例能去除包限定符。保留原有测试数据和预期值，严格检查、测试与构建均已复验。

## 用户在浏览器中执行的两次验证（修正前）

用户反馈在 [MoonBit 官方语言之旅](https://tour.moonbitlang.com/) 中分别粘贴并运行以下文件。结果按用户原话记录，助手没有代为上传、执行或独立观察浏览器输出。

| 文件 | 用户实际观察 | 能支持的结论 |
| --- | --- | --- |
| [smoke/tour.mbt.txt](smoke/tour.mbt.txt) | 输出预期的 8 条诊断，末行 `SMOKE MATCH` | 单文件中的合成订单示例与内置预期相符 |
| [smoke/boundaries.mbt.txt](smoke/boundaries.mbt.txt) | 逐项显示 `PASS`，末行 `TOTAL 13/13 passed` | 浏览器中的 12 个库用例和 1 个示例用例均符合改编后的断言 |

第 13 项复用了烟测的订单样本。两次结果有重叠，均不计入上面的项目测试数。以下为用户反馈时本地副本的 SHA-256。浏览器粘贴内容未独立取证。

```text
41E17510FB3856E5FE2A7D2BF30028A1914B747633823C2BE931BCD115206ECD  smoke/tour.mbt.txt
9663FE1E895CE411D03B1AA89E77B58A36BD8EE2594BA7BBA62E012D95D6067B  smoke/boundaries.mbt.txt
```

### 当前单文件的本地复验

整数键开发期间，因共享的单元格检查函数改为返回已解析整数，在根目录执行 `pwsh -NoProfile -File .\scripts\tour.ps1 -Write` 及 `pwsh -NoProfile -File .\scripts\tour.ps1`，均退出 0。开发 JSON 输入、报告、往返预览及本次复核时只复跑了不带 `-Write` 的一致性检查，退出 0，13 项、68 处断言同步。生成器只针对基础校验与订单演示，不包含快速开始、整数键审计、往返预览、JSON 输入、报告或独立消费者。以下为当前单文件摘要。

```text
DDF6A79E04402230369B818501BF1E3C394DD22B72A14266244B9029869B565E  smoke/tour.mbt.txt
4895E1F8FF8A753B371869A918EE948EFAD557B8F69BC0AAAB3326A5CE5D67C8  smoke/boundaries.mbt.txt
```

此前将两份当前文件原样复制为临时 `.mbt`，本地执行 `moon run --frozen .tools/tmp/tour.mbt` 和 `moon run --frozen .tools/tmp/boundaries.mbt`。两者均退出 0，分别得到 `SMOKE MATCH` 和 `TOTAL 13/13 passed`，临时源文件已移除。CLI 对独立 `.mbt` 文件提示已弃用，建议使用 `.mbtx`。该提示只出现在额外的单文件验证中。更新后的单文件未重新在浏览器中运行。

### 逐项测试如何生成

[scripts/tour.ps1](scripts/tour.ps1) 将 [API](api.mbt)、[整数解析](decimal.mbt)、[校验实现](validate.mbt) 按顺序拼入两个独立文件。它移除[示例](cmd/demo/main.mbt)和黑盒测试中的 `@cellcheck.` 包限定符，取用相同的示例函数与预期数组，为两份文件各写一个 `fn main`。文件扩展名为 `.mbt.txt`，避免被项目当作额外源码编译。复验时一次只粘贴一份完整文件，无需同时粘贴库或另一份测试。

| 编号 | 来源与覆盖 |
| --- | --- |
| 01–04 | [库测试](cellcheck_test.mbt)中的空输入、缺列与重名、短行与空串、空白及可选值 |
| 05–08 | 闭区间和正负号、非法整数、32 位边界与溢出、大小写和非 ASCII 枚举 |
| 09–12 | 重复来源、跨列和跨调用隔离、无效值参与去重、模式错误、忽略多余列和保持输入不变 |
| 13 | [示例测试](cmd/demo/demo_wbtest.mbt)中的整组诊断及顺序 |

**转换限制**

- 生成器按照本项目的行格式找具名 `test` 块，把每个块改成普通函数。仅适用当前单行 `assert_eq(实际值, 预期值)` 写法，保留两个表达式、测试数据、循环和顺序。它没有解析 MoonBit 语法。引入多行断言、其他断言、辅助声明、特殊测试或更改排版时需先检查生成逻辑。
- 每个比较通过泛型 `tour_equal` 使用 `==`。当前共 **68 处断言代码**，循环会重复求值。13 是用例数，68 是源代码位置数，均不可当作覆盖率。每项在第一个不相等处返回原测试行号，打印 `FAIL` 和来源后继续下一项。它缺少标准测试器的失败值差异、异常隔离和测试发现，运行时中止可能阻断余下项目。
- 两份单文件在同一作用域执行，无法验证包导入、可见性、项目清单、白盒和黑盒测试装配或其他后端。浏览器的 JavaScript 结果仅适用于该环境和输入。

## 范围

本轮仅在一台 Windows x64 环境运行 Wasm 和 Node.js 下的 JS 调试构建。未验证原生、浏览器集成、发布构建、大表性能、真实业务数据或其他产品的等价能力。工具来源一节记录的是早前准备工具链的过程。本次只使用已有本地文件。
