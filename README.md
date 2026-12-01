# OpenRTS Game (`openrts-game`)

基于 **Godot 4.7** 与 C++ GDExtension（`aoe_sim`）构建的开源陆地即时战略（RTS）引擎与联机对局服务。本项目专注于确定性定点模拟、战争迷雾、四时代科技树、超低带宽 v10 静默锁步联机，以及面向外部大模型 AI（配套独立仓库 [`openrts-ai`](../openrts-ai)）的标准化对局网关。

> **版权与素材说明**：为遵守版权合规要求，本仓库**不包含任何原版商业游戏美术、贴图、精灵图集、音效或实机截图**，仅保留离线素材转换脚本。源码基于 **MIT License** 开源（随附中文字体 `assets/fonts/NotoSansSC-Regular.ttf` 采用 SIL Open Font License 1.1）。

---

## 核心特性

- **确定性核心模拟**：定点整数坐标与物理步进、整数 A* 网格寻路、局部避障、城墙城门连通性、抛射物与攻城溅射（关键计算内核支持 C++ `native/aoe_sim` 加速，并在 Web / 缺省平台自动回退至等位精度的 GDScript 实现）。
- **四时代与双文明体系**：内置黑暗 / 封建 / 城堡 / 帝王四时代演进，包含 `chinese` 与 `teutons` 文明数值目录与地图编辑器。
- **开箱即用（无原版素材可运行）**：在未导入原版素材时，单位、建筑、资源点与地形会自动使用 Godot 几何占位渲染与静默音频安全运行；同时保留完整转换工具链，供拥有正版安装包的开发者在本地生成可视化图集与音效。
- **独立 AI 与人机共驾**：内建 GDScript 规则 AI，支持在单机或联机模式连接外部 [`openrts-ai`](../openrts-ai) 服务（自动探测环境变量 `OPENRTS_AI_DIR`、相邻目录 `../openrts-ai`，或通过 HTTP URL 接入远程/Docker 服务）。
- **低带宽联机与排行榜**：`multiplayer_service_python/` 提供 WebSocket 中继、v10 静默锁步协议与基于 SQLite 的排行榜网页。

---

## 快速开始

### 1. 直接运行（使用内置几何占位图形）
1. 使用 **Godot 4.7+** 打开仓库根目录的 `project.godot`（如在桌面平台运行且需要重新编译 C++ 扩展，可参考 `tools/build_native.py`）。
2. 启动主场景 `scenes/civ_select.tscn` 即可体验单机对局、地图编辑器或局域网/中继联机。

### 2. 导入本地原版素材（可选，仅供个人学习与本地渲染）
如果您本机拥有正版《帝国时代 II HD》资源目录，可使用仓库自带转换脚本生成图像与音效（生成产物已加入 `.gitignore`，不会误提交）：

```powershell
# 1. 导出精灵图集、文明目录、地形、树木与防御工事（需 Pillow / openage 读取器）
python -m pip install -r tools/slp_export/requirements.txt
python tools/slp_export/regenerate_all.py --resources "<AoE2 HD>/resources"
python tools/slp_export/import_terrain.py --resources "<AoE2 HD>/resources"
python tools/slp_export/import_trees.py --resources "<AoE2 HD>/resources"

# 2. 导出原版审计音效与 manifest.json（仅依赖 Python 标准库）
python tools/audio_export/export_audio.py --resources "<AoE2 HD>/resources"
```

更多细节参见 [tools/slp_export/README.md](tools/slp_export/README.md) 与 [tools/audio_export/README.md](tools/audio_export/README.md)。

### 3. 连接 `openrts-ai`
- 启动 [`openrts-ai`](../openrts-ai) 服务（默认监听 `http://127.0.0.1:8765`），在游戏内「外部 AI 服务」或 `data/game_settings.cfg` 中填入地址即可接入 LLM 内阁托管与语音/字幕播报。
- 若将 `openrts-ai` 克隆在同级目录 `../openrts-ai` 或配置环境变量 `OPENRTS_AI_DIR`，单机内置 Python 规则模式也可直接启动它。

### 4. 启动联机中继与排行榜服务
```bash
cd multiplayer_service_python
pip install -r requirements.txt
uvicorn multiplayer_service_python.main:app --host 0.0.0.0 --port 8001
```

---

## 目录结构

| 路径 | 说明 |
| --- | --- |
| `scripts/`, `scenes/`, `shaders/` | Godot 4 游戏逻辑、UI、寻路、战斗、战争迷雾与 AI 网关 |
| `native/aoe_sim/`, `addons/aoe_sim/` | C++20 GDExtension 定点模拟内核 |
| `data/` | 文明、兵种、建筑、科技、地图与 AI 国策配置 |
| `tools/slp_export/`, `tools/audio_export/` | 本地离线素材与音效转换工具链 |
| `multiplayer_service_python/` | FastAPI 联机匹配中继、WebSocket 广播与排行榜前端 |
| `protocol/` | 与 `openrts-ai` 约定的 HTTP JSON 协议规范与 Schema |
| `tests/` | Godot 无界面回归测试与性能基准脚本 |

---

## 开源协议

本项目源代码采用 **MIT License** 开源，详见 [LICENSE](LICENSE)。
- `assets/fonts/NotoSansSC-Regular.ttf` 遵循 **SIL Open Font License 1.1**（见 [assets/fonts/README.md](assets/fonts/README.md)）。
- 仓库不包含任何原版商业素材；使用转换工具导入的本地第三方素材版权仍归原权利人所有，请勿将其再分发。
