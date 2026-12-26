# Cellcheck 的来源、依赖与许可

## 项目内容

Cellcheck 使用 AI 辅助编写 MoonBit 代码、测试、示例、PowerShell 脚本和文档。表格、订单、编号及边界用例均为合成数据。快速开始与回归测试共用本项目的两行字符串样本。

- [列规则和诊断](api.mbt)、[表头绑定与逐格校验](validate.mbt)、[十进制整数解析](decimal.mbt)和[整数键审查](integer_key.mbt)在项目内实现。
- [往返预览](integer_roundtrip.mbt)复用整数键审查的解析结果，调用标准库的 `value.to_string(radix=10)` 得到规范文本，未引入新依赖。`06073` 来自本次讨论的合成示例，仅用于说明即使整数键唯一，原文也可能改变。尚无真实用户需求证据。
- [JSON 表格入口](json_table.mbt)调用标准库解析 JSON，启用 `reject_duplicate_keys=true`。Cellcheck 检查字段、数组和字符串类型，提供错误路径，保留解码后的字符串与各行宽度。
- [JSON 报告](report.mbt)复用标准库的 `Json` 和 `stringify()` 处理编码和转义。离线查阅了标准库的 `json/to_json.mbt` 和 `json/json.mbt`。该版本默认将 `Some(x)` 编为单元素数组，报告自行将可选字段映射为标量或 `null`。版本、字段、分类和截断规则由本项目定义。
- 主模块各包的 `pkg.generated.mbti` 由 MoonBit 工具生成，列出公开接口。[单文件生成脚本](scripts/tour.ps1)从本项目源码和测试生成 [tour](smoke/tour.mbt.txt) 和 [boundaries](smoke/boundaries.mbt.txt)。这两份文本仅覆盖基础规则和订单示例。

## 构建依赖与许可范围

[模块清单](moon.mod)没有声明第三方包依赖。主模块 `cmd/` 下五个示例的运行代码仅导入本地模块 `local/cellcheck`。[报告示例包](cmd/json_report/moon.pkg)的白盒测试另使用项目已有的标准库 `moonbitlang/core/json` 解析输出。

[消费者模块](examples/consumer/moon.mod)单独声明对 `local/cellcheck@0.1.0` 的依赖。[局部工作区](examples/moon.work)将其解析到本仓库根目录。[消费者包](examples/consumer/moon.pkg)仅在白盒测试中额外导入标准库 JSON 包。示例策略、合成编号和测试由本项目编写。没有向主模块添加依赖。

以下信息来自项目清单、源码、生成接口和本地验证环境。

| 组件 | 用途与依据 |
| --- | --- |
| MoonBit 标准库 | [根包配置](moon.pkg)显式导入 `moonbitlang/core/json`。[公开接口](pkg.generated.mbti)中 `JsonTableError` 派生的 `Debug` 引用 `moonbitlang/core/debug`。其他基础类型和常用操作使用标准库预置接口 |
| 验证使用的标准库版本 | [moonbitlang/core 0.1.20261223+59b6157b9](https://mooncakes.io/docs/moonbitlang/core@0.1.20261223+59b6157b9)。标准库归档中的 `moon.mod` 标注 Apache-2.0，归档另含 `LICENSE` 和 `NOTICE`。开发时查阅了 `json/pkg.generated.mbti`、`json/parse.mbt`、`json/types.mbt` 等文件，核对重复键、转义和解析错误行为 |
| 构建与运行工具 | 使用 [MoonBit Windows 工具链](https://www.moonbitlang.com/download/)。[本地检查脚本](scripts/check-local.ps1)使用 PowerShell 7，[JSON 样例检查](scripts/report-example.ps1)使用运行时已有的 `System.Text.Json`，JS 运行需要 Node.js。工具版本、归档来源和校验值见[验证记录](VERIFICATION.md) |

贡献者有权授权的项目内容采用 [MIT 许可证](LICENSE)，署名为 `Copyright (c) 2026 Cellcheck contributors`。本仓库不随附工具链、标准库源码、第三方包、编译后的程序或构建缓存。项目许可不改变外部软件、参考文档和其他作者作品的权利归属或许可。若另行分发包含标准库或其他组件的构建产物，需单独核对所含组件的许可和声明。

## 开发参考

早期开发记录列出的官方资料包括[语言基础](https://docs.moonbitlang.com/en/stable/language/fundamentals.html)、[包与可见性](https://docs.moonbitlang.com/en/stable/language/packages.html)、[模块配置](https://docs.moonbitlang.com/en/stable/toolchain/moon/module.html)、[包配置](https://docs.moonbitlang.com/en/stable/toolchain/moon/package.html)、[测试文档](https://docs.moonbitlang.com/en/stable/language/tests.html)和[内置 API](https://mooncakes.io/docs/moonbitlang/core/builtin)。外部链接保留供查阅，本次发布前审查全程离线，未重新核验页面内容或可用性。

文档组织参考了项目发起人对 MoonFrame 和 posoco 的概述，包括给出可复现的输入输出、把示例纳入回归测试、说明离线运行条件和能力边界。未独立核实这两个项目的版本或获奖情况。

## 同类项目的文档线索

下表整理早期查阅指定版本 Mooncakes 文档时的记录。两个模块页当时均标注 Apache-2.0。项目记录未显示引入这些项目的代码、示例或测试。未运行对方包或用相同样本做对照，无法据此判断它们是否具备等价能力。

| 参考资料 | 当时记录的接口或范围 |
| --- | --- |
| [liuminyuan/moon-missingness 0.3.1](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1) | 主模型为 `Array[Array[Double?]]`，用 `None` 表达缺失，涉及诊断、修复、CSV 准备和评估 |
| 该版本的 [quality](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/quality) 和 [frame](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/frame) | 列与表头检查、范围和唯一性检查，以及越界、缺值和重复键的定位 |
| 该版本的 [csv](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/csv) | 也接受字符串表格，列出 `required_field_failures`、`unique_value_count` 和 `deduplicate_rows` 等接口 |
| [moonbitstack/mooncsv 0.3.0](https://mooncakes.io/docs/moonbitstack/mooncsv@0.3.0) | CSV 记录、`StringRecord::fields`、`infer_column` 和 `infer_schema` |

另有以下线索仅来自项目发起人提供的摘要，未独立查阅原文或实测。

| 线索 | 摘要提到的内容 |
| --- | --- |
| MoonVerity | CSV、JSONL 数据合约和 CLI |
| MoonFriction | Frictionless Schema、约束和跨表检查 |
| CSV Workbench | 浏览器本地离线校验 |
| ArnIO issue #858 | CSV 版本结构与统计漂移，摘要称该问题已关闭并关联实现 |
| MoonBit ExportDrift 0.8.0 | 表头契约、兼容性差异、批处理和标准化 |

## 验证能说明什么

[整数键测试](integer_key_test.mbt)在同一组编号上对比 Cellcheck 自身的两种检查。`"01"`、`"1"`、`"01"` 按原文只有第 3 行重复，转为有符号 32 位整数后第 2 行也与第 1 行冲突。[JSON 测试](json_table_test.mbt)还核对了输入中的类型和转义处理。没有做跨文件漂移分析、竞品性能比较或独创性鉴定。

[本地验证记录](VERIFICATION.md)覆盖 Windows x64 下的 Wasm 与 JS（Node.js）调试构建，各运行同一套主模块 50 项测试和独立消费者 3 项测试。另有[脚本正反例](scripts/test-report-example.ps1)，单独检查报告示例与文档的一致性。[往返测试](integer_roundtrip_test.mbt)分别核对文本差异和键冲突，以及预览上限与 JSON 报告上限的独立性。[报告测试](report_test.mbt)将输出解析为 JSON 值，检查类型、位置、转义、冲突来源和截断边界。早期在[官方语言之旅](https://tour.moonbitlang.com/)运行单文件的结果由使用者手动反馈，未独立观察，不计入项目测试总数。没有验证浏览器集成、原生或发布构建、大表性能及真实业务数据。
