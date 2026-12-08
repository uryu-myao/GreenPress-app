# 植物库数据

`plants_seed_v0.1.json`：85 种植物（75 种可用、5 种缺浇水数据、5 种缺来源）。app 直接读取这个文件。
`plants_seed_v0.1.csv`：同一份数据的表格版，方便审校中日英名称。

## 来源

| ID | 来源 | 用于 | 等级 |
|---|---|---|---|
| uga_b1318 | Pennisi, *Growing Indoor Plants with Success*, UGA Extension Bulletin 1318（2022 复审） | 光照、温度、湿度、浇水等级 | A |
| uf_rh917 | Conover, Poole, Henley, *Light and Fertilizer Recommendations for the Interior Maintenance of Acclimatized Foliage Plants*, UF IFAS RH-91-7 | 单个品种的室内最低照度 | A |
| ncsu_toolbox | NC State Extension Gardener Plant Toolbox | UGA 表没有的品种的光照类别 | A |
| msu_dli_2019 | Runkle, *DLI "Requirements"*, MSU 2019 | 香草 DLI 12 以上 | A |
| msu_sensor_2012 | Runkle, *Which Light Sensor Should I Use?*, MSU 2012 | 日光换算 1 µmol/m²/s = 54 lux | A |
| hc365 | 125 Houseplant Care Sheet（Houseplant Care 365） | 最低温度、施肥频率、生长形态 | B，使用许可待确认 |

每条植物记录里的 `*_source` 字段写明了每个数值来自哪里。完整 URL 在 JSON 顶层的 `sources` 里。

## 重新生成

```bash
python3 data/build_seed.py <125_Houseplant_Care_Sheet.xlsx> data/
```

HC365 表格因为许可未确认，没有放进仓库。需要重新生成时把文件放在仓库外，路径作为参数传入。

## 待办

- 中文、日文名称母语审校
- 5 种待补来源：フィカス・ウンベラータ、フィカス・ベンガレンシス、エバーフレッシュ、平安树、铜钱草
- 用测光 demo 的实测数据校准档位换算
