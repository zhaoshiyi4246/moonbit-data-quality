# 生态核查与许可说明

## 重叠有多大

**基础规则重叠明显。** 如果目标只是检查缺列、空值、范围和重复，现有工具已覆盖相当一部分需求。单凭字符串输入或返回错误位置，也不足以证明有新的能力。这里保留一个可单独评估的组合，便于判断是否值得继续做独立库。

以下依据为只读查阅的指定版本 Mooncakes 文档。比较的是公开签名、说明与本项目的实现，未运行对方包，也未用相同样本做对照实验。

| 核查项 | 公开文档可确认的能力 | 本原型的选择 |
| --- | --- | --- |
| 输入和用途 | [moon-missingness 0.3.1 README](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1) 主模型为 `Array[Array[Double?]]`，用 `None` 表达缺失，覆盖诊断、修复、CSV 准备和评估 | 接受表头与 `Array[Array[String]]`，保留单元格文本，区分短行和空串。没有填补和统计估计 |
| 表头和规则 | [quality](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/quality) 的 `check_columns` 检查请求的列，`check_schema` 比对表头，`check_range` 接收列号及两个 Double 界限，`check_unique` 接收列号和 Double 容差。前两者返回元组数组，后两者分别返回单个元组 | 按名称绑定指定列，允许重排和额外列。整数闭区间与逐字唯一性都输出 `Diagnostic` 数组，用原始列号和首次出现行定位 |
| 错误坐标 | [frame](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/frame) 的 `Frame` 含表头与可空数值矩阵。已有 `out_of_range_coordinates`、`missing_coordinates_in_column`、`duplicate_key_rows` 等定位接口 | 在同一结构中报告原文、行列、代码、原因及可选的首次重复来源。坐标定位本身有重叠 |
| 字符串表格 | [csv](https://mooncakes.io/docs/liuminyuan/moon-missingness@0.3.1/csv) 也接收 `Array[Array[String]]`。`required_field_failures` 返回缺少必填字段的行，另有 `unique_value_count`、`deduplicate_rows` 等 | 逐列声明整数或精确枚举，逐单元区分格式、溢出和范围错误，保留有错误的输入行 |
| 解析与类型 | [moonbitstack/mooncsv 0.3.0](https://mooncakes.io/docs/moonbitstack/mooncsv@0.3.0) 提供 CSV 记录、`StringRecord::fields`、`infer_column` 和 `infer_schema` | 由调用者交付字符串数组或指定格式的 JSON 文本，另行声明约束。没有 CSV 解析、类型推断或已验证的 mooncsv 适配器 |

**可复核的切入点**　在[订单样本](cmd/demo/main.mbt)中，`01`、`1`、`01` 仅第三个与第一个原文相同。若事先把编号都转成数值 1，就无法从数值本身恢复拼写。数量 `2.5` 与 `2147483648` 分别得到整数语法和溢出诊断，状态 `NEW` 与 `new` 区分。用户反馈的[浏览器结果](VERIFICATION.md)覆盖了这个组合。

**未核实**　未逐一确认对方所有子包、版本及可组合的接口，尤其没有实测空白处理、重复表头、容差算法、序号起点或诊断顺序。无法据此断言对方缺少等价的字符串规则、枚举、首次重复来源或组合诊断。也没有完成全生态查重、性能比较或赛事资格审查。若独立项目的价值取决于这些差异，宜先用同一份合成表做对照，再决定单独维护还是与现有库协作。

## 尚未独立核验的同类工作

以下来自用户提供的文档摘要。本轮全程离线，未重新查阅原文、安装相关项目或运行对照实验。

| 线索 | 用户转述的范围 | 不能据此推出 |
| --- | --- | --- |
| MoonVerity | CSV、JSONL 数据合约和 CLI | 其他工具没有合约校验 |
| MoonFriction | Frictionless Schema、约束和跨表检查 | 增加更多普通规则足以体现差异 |
| CSV Workbench | 浏览器本地离线校验 | 浏览器离线校验是空白，或 Node.js 测试已经证明浏览器可用 |
| ArnIO issue #858 | CSV 版本结构与统计漂移，问题已关闭并关联实现 | 仍有一个未解决的需求，或已经验证了当前方向的市场需求 |
| MoonBit ExportDrift 0.8.0 | README 声明表头契约、兼容性差异、批处理和标准化 | 标准化、版本比较或转换前后分析无人实现 |

本项目实测的增量只相对于本地已有的逐字唯一性检查。给定一个字符串键列，模拟转为有符号 32 位整数，区分新写法带来的合并与已出现的相同原文，同时保留两类首行。见[实现](integer_key.mbt)与[对照测试](integer_key_test.mbt)。没有比较两个文件版本，没有统计漂移模型，未证明上述项目缺少等价功能。仍需用同样的输入和输出判据实测同类工具，并在获得授权后确认真实工作流是否需要这两种来源。

## 实现来源

- 快速开始和回归测试沿用本项目 README 原有的两行字符串样本。文档组织借鉴用户概述的 MoonFrame 和 posoco 做法，具体包括列出可复现的输入与输出、把示例纳入测试、说明离线运行条件和能力边界。本轮未联网核查这两个项目的版本或获奖情况。
- 项目按本次需求在空目录内编写，使用 AI 编程辅助。订单和边界数据均为合成样本。未复制上述包的实现、测试或示例，未下载或引入其依赖。
- 语法与包布局参照官方[语言基础](https://docs.moonbitlang.com/en/stable/language/fundamentals.html)、[包与可见性](https://docs.moonbitlang.com/en/stable/language/packages.html)、[模块配置](https://docs.moonbitlang.com/en/stable/toolchain/moon/module.html)、[包配置](https://docs.moonbitlang.com/en/stable/toolchain/moon/package.html)、[测试文档](https://docs.moonbitlang.com/en/stable/language/tests.html)和[内置 API](https://mooncakes.io/docs/moonbitlang/core/builtin)。
- 本地验证使用[官网 Windows 工具链](https://www.moonbitlang.com/download/)及 [moonbitlang/core 0.1.20261223+59b6157b9](https://mooncakes.io/docs/moonbitlang/core@0.1.20261223+59b6157b9)。这两项仅置于被忽略的 `.tools/`，项目清单未添加第三方依赖。版本、下载来源和校验值见[验证记录](VERIFICATION.md)。
- [JSON 表格入口](json_table.mbt)使用该本地标准库的 `moonbitlang/core/json`。离线查阅了 `.tools/moon/lib/core/json/` 下的 `pkg.generated.mbti`、`parse.mbt`、`types.mbt` 等文件，确认 `@json.parse` 的重复键选项、转义和错误行为。标准库负责 JSON 解析，本项目定义表格结构、类型检查和错误路径。[样本及测试](json_table_test.mbt)为合成数据，编写时使用 AI 辅助。没有引入第三方解析器，也未做 JSONL 或同类工具的对照实验。
- [官方语言之旅](https://tour.moonbitlang.com/)说明交互示例在浏览器内编译到 JavaScript 并执行。这里记录的是用户手动运行的结果，未由助手向该页面提交项目或数据。

## 许可状态

moon-missingness 0.3.1 和 mooncsv 0.3.0 在上述 Mooncakes 模块页均标注 Apache-2.0。它们只作为调研来源，本项目未采用其代码或声明沿用其许可。项目自身的权利人署名和开源许可尚待维护者确认，当前没有授予对外使用的开源许可。公开前应确认署名、许可文本、模块元数据以及比赛对来源和 AI 辅助披露的要求。
