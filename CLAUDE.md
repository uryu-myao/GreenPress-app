# GreenPress 项目约定

iPhone app：测量室内光照（DLI），给植物摆放、匹配和养护建议。作者 Uryu 用中文沟通，回复默认用中文。

## 结构

- `App/`：SwiftUI + SwiftData，iOS 17 起。
- `Packages/LightKit/`：所有光照计算都放这里，纯 Swift、只依赖 Foundation，每个公开函数都要有单元测试。
- `data/plants_seed_v0.1.json`：植物库，打包进 app，只读。由 `data/build_seed.py` 生成，不要手改 JSON。
- `project.yml`：XcodeGen 配置。`.xcodeproj` 不进 git。

## 规则

- **数据来源**：植物光照数值必须有出处（见 `data/README.md`）。状态为 `needs_source` 的植物不进 app。
- **测光**：用前置摄像头 + 漫射材料（白纸）。没有漫射材料时只给估算档位，不给数字。结果一律显示为区间。
- **档位边界**（mol/m²/d）：0.6 / 1.7 / 4.3 / 8.6，来自 UGA B1318 换算，改动要同步报告。
- **SwiftData 模型要兼容 CloudKit**：每个属性给默认值或设为可选；关系设为可选；不用 `@Attribute(.unique)`。
- **枚举存成原始字符串**（`xxxRaw`），通过计算属性读写。
- **密钥不进 app**：Pl@ntNet 等第三方 key 走中转服务，不写进代码或仓库。
- **UI 文案**：开发语言 zh-Hans，直接写中文字面量，日文、英文在 String Catalog 里补。
- **暂不做**：AR、Pl@ntNet 识别中转、付费墙、小组件。

## 常用命令

```bash
xcodegen generate
cd Packages/LightKit && swift test
python3 data/build_seed.py <HC365 xlsx> data/   # 重新生成植物库
```
