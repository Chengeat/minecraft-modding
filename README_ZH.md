# Minecraft 模组开发 Skill

一套可直接投入使用的 Agent Skill，用于创建、修改、调试和迁移 Minecraft Java 版模组。支持 NeoForge、Fabric 与 Forge 1.20.1，覆盖方块/物品注册、事件与网络同步、DataGen、崩溃排查和版本迁移。

English overview: [README.md](./README.md)。

## 支持的平台

| 平台 | MC 版本 | Java | 构建系统 | 元数据文件 |
|---|---|---|---|---|
| NeoForge | 26.1 / 26.2、1.21.1 / 1.21.4 / 1.21.8 | 21 | NeoForge MDK + Gradle | `neoforge.mods.toml` |
| Fabric | 26.1 / 26.2、1.21.1 / 1.21.4 / 1.21.8 | 21 | Fabric Template + Loom | `fabric.mod.json` |
| Forge | 1.20.1 | 17 | Forge MDK + Gradle | `META-INF/mods.toml` |

Minecraft 自 26.1（2026-03）起改用日历版本号。1.21.x 视为上一代；不要假设 1.21.x 代码能在 26.x 上原样编译。

## 快速开始

把整个文件夹复制到 skills 目录，Agent 即可发现：

```bash
# 用户级 Skill（所有项目可用）
cp -r ./minecraft-modding ~/.workbuddy/skills/minecraft-modding

# 或项目级 Skill（仅当前仓库可用）
cp -r ./minecraft-modding ./.workbuddy/skills/minecraft-modding
```

然后用下面任意说法开始任务：

- "帮我加一个自定义方块，带模型和掉落物"
- "这个 NeoForge 模组启动就崩，帮我看日志"
- "把 Forge 1.20.1 的模组迁到 NeoForge 1.21.x"
- "给物品加个网络同步"
- "跑一下 DataGen 生成模型"

英文说法同样有效："add a custom block"、"my NeoForge mod crashes on startup"、"port my Forge 1.20.1 mod to NeoForge 1.21.x"。

本 Skill 不适用于纯数据包、Bukkit/Paper 插件、独立脚本，以及不涉及 Java 代码的纯 JSON 修改。

## 目录结构

```text
minecraft-modding/
├── SKILL.md                          # 英文版 Skill 主文件
├── SKILL_ZH.md                       # 中文版 Skill 主文件
├── README.md                         # 英文项目说明
├── README_ZH.md                      # 本文件
├── LICENSE                           # MIT 许可证
├── .gitignore
├── references/
│   ├── platform-matrix.md            # 平台 / 版本 / Java / 构建矩阵
│   ├── project-context.md            # 项目上下文审计方法
│   ├── neoforge-api.md               # NeoForge 专属 API
│   ├── fabric-api.md                 # Fabric 专属 API
│   ├── forge-1.20.1-api.md           # Forge 遗留路径
│   ├── registration-patterns.md      # 跨加载器注册对比
│   ├── networking-and-events.md      # 跨加载器网络与事件
│   ├── datagen-and-assets.md         # DataGen 与资源生成
│   ├── debugging-and-crash-triage.md # 崩溃日志分类
│   ├── version-migration.md          # 版本迁移清单
│   └── templates/
│       ├── neoforge-block-registration.md
│       ├── fabric-item-registration.md
│       └── networking-payload-neoforge.md
└── scripts/
    └── detect-platform.sh            # 平台与版本检测脚本
```

## 工作原理

Skill 采用渐进式加载：Agent 平时只读 `SKILL.md`；遇到具体主题时，按 Core References 索引表读取对应文件。这样既控制上下文开销，又保证 API 细节与版本核对一致。

强制工作流：

1. 审计项目上下文（平台、MC 版本、加载器、映射、Java、源码集）。
2. 找最接近的原版或仓库内实现。
3. 定义可观察行为、服务端权威性、持久化需求、验收标准。
4. 实现最小垂直切片：注册 → 类 → 资源引用 → 初始化接线。
5. 只添加适用的 assets/data，优先 DataGen 而非手写 JSON。
6. 构建 → 运行 DataGen → 启动 → 读日志。

Guardrails 禁止凭记忆写 API、混用 MC 版本 API、把 NeoForge 代码用到 Forge 1.20.1、在 common/server 路径放客户端代码、信任客户端 payload。

## 平台检测脚本

```bash
./scripts/detect-platform.sh /path/to/project
```

输出 `platform`、`minecraft_version`、`loader_version`、`java_version`、`mappings`、`mod_id`、元数据文件及判断依据。脚本先判 `net.neoforged` 再判 `net.minecraftforge`，因为 NeoForge 字符串含 `forge`。退出码：`0` 成功识别，`2` 未找到构建文件，`3` 平台未知。

## 维护

每次 Minecraft 大版本发布后，更新 `platform-matrix.md`、`version-migration.md`、平台 API 文件、模板和检测脚本。`SKILL.md` 与 `SKILL_ZH.md` 必须同步更新。所有版本相关语句都要带版本范围标注，并保持引用闭环（每个链接都有文件、每个文件都被链接）。

## 许可证

MIT — 见 [LICENSE](./LICENSE)。
