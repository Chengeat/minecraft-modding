---
name: minecraft-modding
description: 当用户创建、修改、调试或迁移 Minecraft Java 版模组时使用本 Skill。覆盖 NeoForge、Fabric 与 Forge，版本包括 26.x、1.21.x，以及低版本线 1.20.x、1.19.x / 1.18.x、1.16.5、1.12.2；任务类型包括方块/物品注册、事件与网络同步、DataGen 资源生成、崩溃日志排查、跨版本与跨代移植。典型触发语句："帮我加一个自定义方块""这个 NeoForge 模组启动就崩溃""把 Forge 1.20.1 的模组迁到 NeoForge 1.21.x""用 Fabric 做一个客户端 HUD""给物品加网络同步""跑一下 DataGen 生成模型""这个 payload 解码失败怎么查""修一下这个 1.16.5 的 Forge 模组""把 1.19.2 的 Fabric 模组升到 1.20.1""1.12.2 模组怎么迁到 1.16.5"。只要任务涉及 Java/Kotlin 模组源码、加载器 API、注册表、mixin 或 gradle 构建配置，就应触发；纯数据包、Bukkit/Paper 插件、命令脚本、仅修改 JSON 而不涉及 Java 代码的任务不触发。Use this skill when creating, modifying, debugging, or porting Minecraft Java mods on NeoForge, Fabric, or Forge across 26.x, 1.21.x, 1.20.x, 1.19.x / 1.18.x, 1.16.5, and 1.12.2, including block/item registration, event and network sync, DataGen, crash triage, and version migration. 英文触发场景：add a custom block、my NeoForge mod crashes on startup、port my Forge 1.20.1 mod to NeoForge 1.21.x、make a Fabric client HUD、add network sync to an item、run DataGen to generate models、payload decode failed、fix my 1.16.5 Forge mod、port my 1.19.2 Fabric mod、update my 1.12.2 mod to 1.16.5。Skip for pure data packs, Bukkit/Paper plugins, shell scripts, or JSON-only edits with no Java code.
agent_created: true
---

# Minecraft 模组开发 Skill

## 1. Overview 与平台矩阵

本 Skill 把"识别平台与版本 → 按需加载对应 reference → 实现最小垂直切片 → 构建验证"固化为固定流程。核心目标是阻止凭记忆混用 API：NeoForge、Fabric、Forge 在同一代内类名、事件总线、网络栈和映射空间高度相似，但跨加载器、跨版本代的差异会直接导致 `ClassNotFoundException`、`NoSuchFieldError` 或启动崩溃。

| 平台 | MC 版本 | Java | 构建系统 | 映射 | 元数据文件（相对 `src/main/resources`） | 状态 |
|---|---|---|---|---|---|---|
| NeoForge（当前） | 26.1 / 26.2（日历版本号） | Java 21 | NeoForge MDK + Gradle（Groovy / Kotlin DSL） | Mojang official | `META-INF/neoforge.mods.toml` | 当前主线 |
| NeoForge（1.21.x） | 1.21.1 / 1.21.4 / 1.21.8 | Java 21 | NeoForge MDK + Gradle | Mojang official | `META-INF/neoforge.mods.toml` | 上一代，生态最广 |
| NeoForge（1.20.5–1.20.6） | 1.20.5 / 1.20.6 | Java 21 | NeoForge MDK（20.5.x / 20.6.x） | Mojang official | `META-INF/neoforge.mods.toml` | 通向 1.21 API 的过渡代 |
| NeoForge（1.20.2–1.20.4） | 1.20.2 / 1.20.4 | Java 17 | NeoForge MDK（20.2.x / 20.4.x） | Mojang official | `META-INF/mods.toml` | 早期 legacy；1.20.4 仍常见 |
| Fabric（当前） | 26.1 / 26.2 | Java 21 | Fabric Template + Loom | Yarn（可切 Mojang layered） | `fabric.mod.json` | 当前主线 |
| Fabric（1.21.x） | 1.21.1 / 1.21.4 / 1.21.8 | Java 21 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | 上一代，生态最广 |
| Fabric（1.20.5–1.20.6） | 1.20.5 / 1.20.6 | Java 21 | Fabric Template + Loom 1.7+ | Yarn 优先 | `fabric.mod.json` | 低版本桥接 |
| Fabric（1.20.1–1.20.4） | 1.20.1 / 1.20.4 | Java 17 | Fabric Template + Loom 1.4–1.6 | Yarn 优先 | `fabric.mod.json` | 稳定 legacy |
| Fabric（1.18.2–1.19.4） | 1.18.2 / 1.19.2 / 1.19.3 / 1.19.4 | Java 17 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | 常见旧版本目标 |
| Fabric（1.16.5） | 1.16.5 | Java 8 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | Java 8 线 |
| Forge（legacy 主线） | 1.20.1 | Java 17 | Forge MDK + ForgeGradle 6 | Mojang official | `META-INF/mods.toml` | Forge 生态最大 |
| Forge（1.20.2–1.20.6） | 1.20.2 / 1.20.4 / 1.20.6 | Java 17 / 17 / 21 | Forge MDK（48.x / 49.x / 50.x） | Mojang official | `META-INF/mods.toml` | 官方有构建，生态极小；新项目不要选 |
| Forge（1.18.2–1.19.4） | 1.18.2 / 1.19.2 / 1.19.4 | Java 17 | Forge MDK（40.x–45.x） | Mojang official | `META-INF/mods.toml` | 旧版本目标 |
| Forge（1.16.5） | 1.16.5 | Java 8 | Forge MDK（36.2.x，ForgeGradle 4/5） | Mojang official 或 MCP snapshot | `META-INF/mods.toml` | Java 8 线 |
| Forge（1.12.2） | 1.12.2 | Java 8 | ForgeGradle 2.3 / 3.x（Forge 14.23.5.2859） | MCP（`stable_39` / snapshot） | `mcmod.info` | 远古 legacy，1.13+ 规则不适用 |
| Forge（1.21–1.21.5） | 1.21 – 1.21.5 | Java 21 | Forge MDK（51.x–55.x） | Mojang official | `META-INF/mods.toml` | 官方有构建，生态小；本 Skill 未逐版本验证其 API |

补充约定：

- 自 26.1（2026-03）起 Minecraft Java 版改用日历版本号。26.x 仍沿用 1.21.x 后期确立的注册/网络/DataGen 形态，但映射与部分包名可能变化；**不要假设 1.21.x 代码可原样编译到 26.x**。
- **低于 1.21 的版本属于另一代，有独立 reference。** 按 [platform-matrix.md](./references/platform-matrix.md) 第 1 节的路由表选择：1.20.x → [legacy-1.20-api.md](./references/legacy-1.20-api.md)；1.18.2–1.19.4 → [legacy-1.19-1.18-api.md](./references/legacy-1.19-1.18-api.md)；1.16.5 → [legacy-1.16.5-api.md](./references/legacy-1.16.5-api.md)；1.12.2 → [forge-1.12.2-api.md](./references/forge-1.12.2-api.md)。禁止用"把 1.21 片段删一删"的方式推断低版本代码。
- Forge 在 1.20.1 之后仍有构建（1.20.2–1.21.5），但生态很小；本 Skill 只对 1.20.1、1.16.5、1.12.2 与（部分）1.18.2–1.20.6 的 Forge API 做了核对。Forge 1.20.2+ 的网络细节与 Forge 1.21.x 以 Forge 官方文档与源码为准。
- Architectury 等多加载器工程同时具备多套元数据文件，平台识别时以 `gradle.properties` 的 `platform` / `enabled_platforms` 和子项目结构为准，详见 [platform-matrix.md](./references/platform-matrix.md)。

**硬性前置条件：写任何一行代码之前，必须先通过 `gradle.properties` 或 `build.gradle` 确认平台和版本。** 没有读到这两个文件时不得开始实现，不得用"看起来像 Fabric"作为依据。

## 2. 路由边界

### 什么时候用本 Skill

- 编写或修改 Java / Kotlin 模组源码：`@Mod`、`ModInitializer`、`DeferredRegister`、`Registry.register`、mixin 类。
- 注册方块、物品、方块实体、创造模式标签页、标签、配方、战利品表。
- 处理事件订阅：游戏总线 vs mod 总线、Fabric API 回调、Forge `EVENT_BUS`。
- 实现客户端/服务端网络同步：payload 定义、编解码、发送、接收、线程调度。
- 配置或使用 DataGen：语言文件、模型、配方、战利品表、标签的生成。
- 排查崩溃与日志：mixin 注入失败、注册表缺失、网络解码异常、侧别混用、版本不匹配。
- 跨版本移植：1.20.1 → 1.21.x、1.21.x → 26.x、Forge → NeoForge、Yarn → Mojang。
- 调整模组构建配置中与加载器相关的部分：`gradle.properties`、`build.gradle`、依赖版本、entrypoint 声明。

用户说"给模组加个方块""这个模组一进世界就崩""帮我同步一下数据""把 mapping 换掉""mixin 报 injection point 找不到"时，都应触发。

### 什么时候不要用本 Skill

- 纯数据包（只写 `data/<namespace>/` 下的 JSON，不含 Java 源码）。
- Paper / Bukkit / Spigot 插件，或任何服务端插件生态任务。
- 独立的命令脚本、启动器脚本、服务器运维配置。
- 仅修改 JSON 资源（模型、配方、语言文件）而不涉及 Java 代码、DataGen 或注册表的任务。
- 基岩版（Bedrock）附加包、行为包、资源包。
- 与非模组相关的通用 Java 问题、通用 Gradle 问题。

边界模糊时先做平台识别：如果项目里不存在 `gradle.properties` / `build.gradle` 且没有模组源码，直接退出本 Skill 的流程。

### 2.1 路由判定示例

| 用户说法 | 判定 | 依据 |
|---|---|---|
| "帮我加一个自定义方块，带模型" | 用 | 涉及 Java 注册与配套资源 |
| "给这个物品加个右键功能" | 用 | 涉及事件与交互 Java 代码 |
| "把数据包里的配方改成 3 个木板" | 不用 | 纯 JSON，不涉及 Java |
| "写一个服务器插件的命令" | 不用 | Bukkit / Paper 生态 |
| "模组启动就崩，帮我看日志" | 用 | 崩溃排查属于本 Skill |
| "把 Forge 1.20.1 移植到 NeoForge" | 用 | 跨加载器迁移 |
| "给这个 1.16.5 的 Forge 模组加个方块" | 用 | 低版本代：`AbstractBlock.Properties` + `DeferredRegister` + Java 8 |
| "1.19.2 的 Fabric 模组编译不过" | 用 | 低版本 Fabric：1.19.3 是 `Registry.BLOCK` / `Registries.BLOCK` 的分界 |
| "把 1.12.2 模组迁到 1.16.5" | 用 | 跨代迁移，接近重写，见 version-migration 第 7.1 节 |
| "帮我写个自动重启服务器的脚本" | 不用 | 运维脚本 |
| "生成一组战利品表 JSON" | 视情况 | 由 DataGen 产出则用；纯手写 JSON 则不用 |

判定顺序固定：先确认是否存在模组源码与构建文件，再确认任务是否涉及 Java/Kotlin 代码、加载器 API 或 DataGen。两项都满足才进入第 5 节的主流程。

## 3. 平台识别工作流

在执行任何任务前按顺序执行。先用脚本快速得到结论，再用 grep 交叉验证；两者不一致时以源码与构建文件为准。

### 3.1 快速检测

```bash
./scripts/detect-platform.sh /path/to/project
```

脚本输出 `platform`、`minecraft_version`、`loader_version`、`mappings`、元数据文件和判断依据。若输出 `UNKNOWN`，进入 3.2 手动确认。

### 3.2 手动 grep（必须在写代码前执行）

```bash
grep -r "net.neoforged" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
grep -r "net.minecraftforge" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
grep -r "fabric" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
```

判定优先级（不可颠倒）：

1. 命中 `net.neoforged` 或 `neoforge` → NeoForge。注意 NeoForge 的字符串中包含 `forge`，必须先判它，否则会误判为 Forge。
2. 命中 `net.minecraftforge` 且没有 `net.neoforged` → Forge。
3. 命中 `fabric` 或 `fabric-loader` → Fabric。
4. 多加载器工程（Architectury）会同时命中多项，读 `settings.gradle` 的 `include` 与 `gradle.properties` 的平台开关，逐个确认子项目。

### 3.3 关键文件对照

| 平台 | 构建指纹 | 必须存在的元数据文件 | 常见入口类 |
|---|---|---|---|
| NeoForge | `net.neoforged.gradle.userdev` / `neoforge` 插件 | `src/main/resources/META-INF/neoforge.mods.toml`（20.5+）；20.2–20.4 为 `META-INF/mods.toml` | `@Mod` 标注的主类 |
| Fabric | `fabric-loom` 插件 | `src/main/resources/fabric.mod.json` | `fabric.mod.json` 的 `entrypoints.main` / `client` |
| Forge 1.13–1.20.6 | `net.minecraftforge.gradle` 插件 | `src/main/resources/META-INF/mods.toml` | `@Mod` 标注的主类 |
| Forge 1.12.2 | ForgeGradle 2.3 / 3.x，`version = "1.12.2-14.23.5.2859"` | `src/main/resources/mcmod.info`（没有 `mods.toml`） | `@Mod(modid = ..., acceptedMinecraftVersions = "[1.12,1.13)")` |
| Architectury | `architectury-plugin` + 多子项目 | 各子项目各有一套上述文件 | 各子项目独立入口 |

### 3.4 提取版本信息

从 `gradle.properties` 读取 `minecraft_version`、`loader_version`、`mappings`、`java_version`（或 `java_toolchain`）。从 `build.gradle` 读取依赖坐标中的版本号，例如 `net.neoforged:neoforge:21.4.x` 或 `net.fabricmc:fabric-loader:0.16.x`。

把这些值写进后续所有判断：代码片段必须与这些版本一致。缺少任一关键值时，先向用户确认，不要猜测。

### 3.5 识别结果记录模板

把识别结论写成固定格式，后续每一步都引用它，避免中途遗忘：

```text
平台：NeoForge / Fabric / Forge / Architectury（多平台）
版本代：1.12.2 / 1.16.5 / 1.18-1.19 / 1.20.x / 1.21.x / 26.x
MC 版本：<从 minecraft_version / mc_version / build.gradle / mcmod.info 读取>
加载器版本：<从 loader_version / neoforge_version / neo_version / forge_version / fabric_loader_version 读取>
映射：<Yarn / Mojang official / MCP snapshot 或 stable_39>
Java：<8 / 17 / 21>
模组 ID：<从 mod_id 或元数据文件读取>
元数据文件：<实际存在的文件路径>
源码集：<main / main+client / common+平台子项目>
参考文件：<legacy-1.20-api.md / legacy-1.19-1.18-api.md / legacy-1.16.5-api.md / forge-1.12.2-api.md / neoforge-api.md / fabric-api.md>
判断依据：<命中的 grep 关键字或构建插件坐标>
```

两个平台的痕迹同时存在时不要合并成一句"多平台"，而是列出每个子项目的结论；每个子项目分别走一遍第 5 节的工作流。

## 4. Core References 索引表

这张表是 SKILL.md 与 references/ 之间的唯一桥梁。平时只读 SKILL.md；遇到具体主题时，按下表按需读取对应文件，读完再动手。

| 主题 | 什么时候读 | 文件 |
|---|---|---|
| 平台与版本矩阵 | 任何任务开始前 | [platform-matrix.md](./references/platform-matrix.md) |
| 项目上下文审计 | 第一次接触项目时 | [project-context.md](./references/project-context.md) |
| NeoForge 专属 API | 平台为 NeoForge，需要入口/注册/事件/DataGen/网络细节 | [neoforge-api.md](./references/neoforge-api.md) |
| Fabric 专属 API | 平台为 Fabric，需要入口/注册/事件/DataGen/网络/mixin 细节 | [fabric-api.md](./references/fabric-api.md) |
| Forge 1.20.1 路径 | 平台为 Forge 1.20.1，或需要区分它与 NeoForge | [forge-1.20.1-api.md](./references/forge-1.20.1-api.md) |
| 1.20.x 低版本（Fabric 1.20.x / NeoForge 1.20.2–1.20.6 / Forge 1.20.2–1.20.6） | 项目在 MC 1.20.1–1.20.6 且不是 Forge 1.20.1 | [legacy-1.20-api.md](./references/legacy-1.20-api.md) |
| 1.19.x / 1.18.x 低版本（Forge + Fabric） | 项目在 MC 1.18.2–1.19.4 | [legacy-1.19-1.18-api.md](./references/legacy-1.19-1.18-api.md) |
| 1.16.5 低版本（Forge + Fabric） | 项目在 MC 1.16.5（Java 8 线） | [legacy-1.16.5-api.md](./references/legacy-1.16.5-api.md) |
| Forge 1.12.2 | 项目在 MC 1.12.2（扁平化前、MCP、`mcmod.info`） | [forge-1.12.2-api.md](./references/forge-1.12.2-api.md) |
| 注册模式对比 | 注册方块/物品及配套资源时 | [registration-patterns.md](./references/registration-patterns.md) |
| 网络与事件对比 | 实现网络同步或事件订阅时 | [networking-and-events.md](./references/networking-and-events.md) |
| DataGen 与资源 | 生成语言/模型/配方/战利品表/标签时 | [datagen-and-assets.md](./references/datagen-and-assets.md) |
| 崩溃排查 | 遇到异常堆栈、启动失败、运行时崩溃时 | [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) |
| 版本迁移 | 跨 MC 大版本或跨加载器移植时 | [version-migration.md](./references/version-migration.md) |
| NeoForge 方块注册模板 | 需要最小可运行方块注册骨架时 | [neoforge-block-registration.md](./references/templates/neoforge-block-registration.md) |
| Fabric 物品注册模板 | 需要最小可运行物品注册骨架时 | [fabric-item-registration.md](./references/templates/fabric-item-registration.md) |
| NeoForge payload 模板 | 需要最小可运行双向网络包时 | [networking-payload-neoforge.md](./references/templates/networking-payload-neoforge.md) |

平台检测脚本位于 [detect-platform.sh](./scripts/detect-platform.sh)，在 3.1 步骤调用，不需要读入上下文。

### 4.1 常见任务的读取顺序

| 任务 | 读取顺序 |
|---|---|
| 新增方块 | platform-matrix → project-context → registration-patterns → 平台 API → 对应模板 → datagen-and-assets |
| 新增物品 | project-context → registration-patterns → 平台 API → 对应模板 |
| 新增网络包 | project-context → networking-and-events → 平台 API → payload 模板 |
| 启动崩溃 | project-context → debugging-and-crash-triage → 平台 API |
| 跨版本移植 | platform-matrix → version-migration → project-context → 平台 API |
| 低版本项目（MC < 1.21） | platform-matrix → 对应版本代文件（legacy-1.20 / legacy-1.19-1.18 / legacy-1.16.5 / forge-1.12.2）→ project-context → registration-patterns / networking-and-events（只取跨加载器模式） |
| 跨代移植（如 1.12.2 → 1.16.5 → 1.20.1） | platform-matrix → version-migration 第 7 节 → project-context → 目标版本代文件 |
| DataGen 生成 | project-context → datagen-and-assets → 平台 API |
| 多加载器工程 | platform-matrix → project-context → 各平台 API 与跨加载器主题文件 |

顺序不可颠倒：先定平台与版本，再读平台专属 API，最后读模板。跨加载器主题文件（registration-patterns、networking-and-events、datagen-and-assets）优先于平台专属文件，因为它们先给出模式对比，避免直接跳进某一个平台的细节。

## 5. 标准工作流（Loader-Agnostic）

按顺序执行，不跳步。每一步都有可观察的完成条件。

### 步骤 1：审计项目上下文

读取 [project-context.md](./references/project-context.md)，打开 `gradle.properties`、`build.gradle`、`settings.gradle` 和模组元数据文件。产出一张"项目事实表"：MC 版本、加载器版本、映射空间、Java toolchain、源码集结构（common/client/server）、注册风格、已有依赖。

完成条件：能准确回答"这个项目在哪个平台、哪个 MC 版本、用哪套映射"。

### 步骤 2：找最接近的参考实现

在同一个 reference 文件的 vanilla reference 小节里，确定去哪里找原版或仓库内实现：

- 原版反编译源码：NeoForge 用 `net.neoforged:neoforge` 的 sources，Fabric 用 Loom 生成的 `fernflower` 输出，Forge 用 MDK 的 sources jar。
- 仓库内已有实现：优先复用项目里同类方块/物品/包的写法，保持风格一致。
- 平台官方示例：NeoForge MDK、Fabric example mod、Forge MDK。

完成条件：能指出一个具体的类名或文件路径作为实现依据，而不是"凭印象大概是这样"。

### 步骤 3：定义可观察行为

在写代码前用文字写清四件事：

1. **可观察行为**：玩家做什么、看到什么、服务端状态如何变化。
2. **服务端权威性**：状态由谁持有？客户端是否只做展示？所有写入操作是否都在服务端校验？
3. **持久化需求**：是否需要保存？用组件（DataComponent / NBT）、方块实体、还是世界存档数据？
4. **验收标准**：怎样算完成（例如"右键方块后客户端弹出 GUI，服务端背包扣除一个物品，重启后状态保留"）。

示例（新增一个可放置的方块）：

```text
可观察行为：玩家手持 example_block 右键地面可放置；破坏后掉落自身；创造模式标签页可见。
服务端权威性：放置与破坏由服务端处理；客户端只表达交互意图，不直接修改方块状态。
持久化需求：方块状态随世界存档保存，方块本身即可，不需要额外 NBT。
验收标准：runClient 中可放置、可破坏、获得掉落；runServer 中同一流程可完成；重启后方块仍在。
```

完成条件：四项都写成可验证的句子，没有"大概""应该"。

### 步骤 4：实现最小垂直切片

按注册 → 类/行为 → 资源引用 → 初始化接线的顺序，做一条端到端能跑通的最小链路：

1. **注册**：用平台对应的 DeferredRegister 或 `Registry.register`，只注册本次必需的对象。
2. **类/行为**：实现核心逻辑，先不做边界情况。
3. **资源引用**：如果引用模型、纹理、语言键，先确认资源路径或 DataGen 产出路径。
4. **初始化接线**：在 mod 构造器、`onInitialize` 或事件订阅中完成注册调用，确保不遗漏总线。

完成条件：编译通过，且该切片在最小测试环境中可被触发。

### 步骤 5：只添加适用的 assets/data

- 优先用 DataGen 生成 JSON，而不是手写。读 [datagen-and-assets.md](./references/datagen-and-assets.md)。
- 只生成切片真正需要的资源：方块状态、模型、语言条目、战利品表、标签。
- 不提前为"将来可能加的功能"生成资源。

完成条件：生成目录中的文件数量与切片需求一一对应，没有孤立资源。

### 步骤 6：构建 → DataGen → 启动 → 读日志

```bash
./gradlew build
./gradlew runData        # NeoForge / Forge 1.13+（1.12.2 没有）
./gradlew runDatagen     # Fabric
./gradlew runClient
./gradlew runServer      # 需要验证 dedicated server 时
```

启动后读 `logs/latest.log`、`logs/debug.log` 和 `crash-reports/`。任何异常先按 [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) 分类，再回到对应步骤修复；不要在没读日志的情况下反复修改代码。

完成条件：构建成功、DataGen 无报错、客户端和服务端（如适用）都能启动到可交互状态，日志无本模组相关的 ERROR。

### 5.1 回退规则

工作流允许回退，但只能回退到明确的上一步：

- 步骤 3 的定义写不成可验证句子 → 回到步骤 1，说明需求信息不足，向用户确认。
- 步骤 4 编译失败且错误指向 API 签名 → 回到步骤 2，重新核对 vanilla reference 与映射空间。
- 步骤 5 生成资源与注册 ID 不一致 → 回到步骤 4，先修正注册名再重跑 DataGen。
- 步骤 6 出现异常 → 按 [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) 分类后回到对应步骤，不要跨步骤乱改。
- 任何一步发现平台判断错误 → 立即停止，从步骤 1 重新开始。已写的平台专属代码视为作废。

## 6. 关键约束（Guardrails）

以下条目绝对不能违反：

1. **不要凭记忆写 API。** 每个类名、方法签名、包名都必须从 pinned 版本和 mappings 推导，或从本 Skill 的 reference 中核对。参考代码若与项目版本不符，以项目版本为准。
2. **不要混用不同 MC 版本的注册 API。** 会直接编译失败的边界：`new ResourceLocation(...)` 在 1.20.4 及以前可用、1.20.5 起构造器不再公开（1.21+ 用 `ResourceLocation.fromNamespaceAndPath(...)`）；`DeferredBlock` / `DeferredItem` / `createBlocks` 仅 NeoForge 1.20.2+ 有（Forge 永远没有）；`Registry.BLOCK`（1.19.2 及以前）对 `Registries.BLOCK`（1.19.3+ Yarn）；`AbstractBlock.Properties`（1.16.5）对 `BlockBehaviour.Properties`（1.17+）；`PacketBuffer`（1.16.5）对 `FriendlyByteBuf`（1.17+）；`Item.Properties().tab(...)` 在 1.19.3 被移除。
3. **不要把 NeoForge 代码用到 Forge，也不要把 Forge 代码用到 NeoForge。** 两者元数据文件、事件总线、网络栈、DeferredRegister 工厂方法都不同。Forge 1.20.1 先读 [forge-1.20.1-api.md](./references/forge-1.20.1-api.md)；Forge 1.16.5 / 1.12.2 读对应版本代文件。
4. **客户端专属代码不得出现在 common/server 初始化路径。** 禁止在 common 或 server 源码集引用 `MinecraftClient` / `Minecraft` 实例、渲染类、GUI 类。用 `@Environment(EnvType.CLIENT)`、`Dist.CLIENT` 或源码集隔离。
5. **不要假设映射空间一致。** Yarn 与 Mojang 的类名/方法名不同；读 `gradle.properties` 的 `mappings` 后再决定用 `Identifier` 还是 `ResourceLocation`、`getWorld()` 还是 `level()`。1.12.2 或 MCP snapshot 项目的方法名还随 snapshot 变化（`setTranslationKey` 对 `setUnlocalizedName`）。
6. **服务端保持权威。** 客户端发来的 payload 一律视为不可信数据，先校验范围、权限和状态，再修改世界。不要相信客户端传来的坐标、数量或玩家身份。
7. **不要在 Netty 网络线程上直接操作世界或渲染。** NeoForge 20.4 及以前：`context.workHandler().submitAsync(...)`；NeoForge 20.5+：`context.enqueueWork(...)`（默认已在主线程）；Forge：`ctx.get().enqueueWork(...)` 并 `setPacketHandled(true)`；Forge 1.12.2：`MinecraftServer.addScheduledTask(...)` / `Minecraft.getMinecraft().addScheduledTask(...)`；Fabric 1.20.5+：`context.server().execute(...)` / `context.client().execute(...)`。
8. **不要跳过 DataGen 直接手写大量 JSON。** 手写资源容易与注册表 ID 脱节；DataGen 保证 ID 一致并可复现。例外：1.12.2 根本没有 DataGen，1.16.5 的 Fabric 项目也常未接入，这两处允许手写，但路径必须按版本代文件核对。
9. **不要在没有观察日志的情况下"试一下改改"。** 每次修改都要有明确的错误特征作为依据。
10. **不要使用被弃用的旧 API 而不标注版本。** 例如 1.20.5 之前的 Fabric 网络 API（`PacketByteBuf` + `Identifier`）与 1.20.5+ 的 `CustomPayload` + `StreamCodec`；NeoForge 20.4 的 `RegisterPayloadHandlerEvent` + `IPayloadRegistrar` 与 20.5+ 的 `RegisterPayloadHandlersEvent` + `PayloadRegistrar`；Forge `SimpleChannel`（1.13–1.20.6）与 1.12.2 的 `SimpleNetworkWrapper`。引用旧写法必须显式标注版本范围。
11. **不要修改本 Skill 的 reference 文件来适配某个项目。** 项目特有结论写进项目记忆，reference 保持平台通用性。
12. **不要覆盖用户已有的同类实现。** 先读现有代码，增量修改；除非用户明确要求重写。
13. **不要用相邻版本估算低版本 API。** 真正的断点是 1.12.2 → 1.13、1.16.5 → 1.17、1.19.2 → 1.19.3、1.20.1 → 1.20.2（NeoForge 注册表重写）、1.20.4 → 1.20.5（Java 21、数据组件、`StreamCodec`、`neoforge.mods.toml`）、1.21.x → 26.x。复制任何片段前先确认项目落在断点哪一侧。
14. **不要给 1.12.2 或 1.16.5 套现代 Java 与现代资源布局。** 1.12.2 / 1.16.5 是 Java 8（没有 `record`、`var`、`List.of`）；1.12.2 的配方与战利品表在 `assets/<modid>/recipes/`、`assets/<modid>/loot_tables/`，语言是 `lang/en_us.lang`，纹理目录是复数 `textures/blocks/` 与 `textures/items/`，元数据是 `mcmod.info`，侧别注解是 `@SideOnly(Side.CLIENT)`。1.16.5 用现代 `data/` 布局，但类名是 1.16 那一套。

### 6.1 违反约束的典型后果

| 违反的约束 | 典型后果 |
|---|---|
| 凭记忆写 API | 编译期找不到符号，或运行期 `NoSuchMethodError` |
| 混用 MC 版本 API | `NoSuchFieldError`、注册失败 |
| NeoForge 代码用到 Forge 1.20.1 | 元数据解析失败、启动被拒绝 |
| 客户端代码进入 common 路径 | 专用服务端 `NoClassDefFoundError` |
| 混用映射空间 | 全局编译错误，逐个改会引入新错误 |
| 用 1.21 片段拼凑低版本 | 缺类（`DeferredBlock`、`CustomPayload`、`DataComponentType`）或包名错误，几十个编译错误 |
| 在 1.12.2 / 1.16.5 用 Java 17/21 语法 | 构建期 `invalid source release` / 运行期 `UnsupportedClassVersionError` |
| 客户端 payload 直接改世界 | 作弊漏洞、世界状态损坏 |
| 网络线程操作世界 | 并发修改异常、随机崩溃 |
| 跳过 DataGen 手写大量 JSON | ID 漂移、资源缺失 |
| 未读日志反复修改 | 引入新问题，掩盖原始错误 |

## 7. 维护说明

Minecraft 每次大版本发布后，按以下清单更新本 Skill，避免整个 Skill 随版本漂移失效：

| 文件 | 需要更新的内容 | 触发时机 |
|---|---|---|
| [platform-matrix.md](./references/platform-matrix.md) | 新增版本行、Java 版本要求、构建插件坐标、当前/legacy 标记 | 每个 MC 大版本 |
| [project-context.md](./references/project-context.md) | `gradle.properties` 新键、新元数据字段、源码集结构变化 | 构建模板变化时 |
| [neoforge-api.md](./references/neoforge-api.md) | 注册工厂、事件总线、DataGen、payload 注册签名 | NeoForge 更新 API 时 |
| [fabric-api.md](./references/fabric-api.md) | entrypoint、Loom 配置、网络与 DataGen API | Fabric API 大版本时 |
| [forge-1.20.1-api.md](./references/forge-1.20.1-api.md) | 仅在新增 Forge 版本分支时扩展，1.20.1 内容保持不变 | 新增 Forge 支持版本时 |
| [legacy-1.20-api.md](./references/legacy-1.20-api.md) | Fabric 1.20.x、NeoForge 20.2/20.4/20.6、Forge 48–50 的边界与 Java 21 切换 | 1.20.x API 或 NeoForge 20.x 行为变化时 |
| [legacy-1.19-1.18-api.md](./references/legacy-1.19-1.18-api.md) | Forge 40.x–45.x、Fabric 1.18.2–1.19.4、1.19.3 注册表/标签页断点 | 新增 1.18/1.19 分支时 |
| [legacy-1.16.5-api.md](./references/legacy-1.16.5-api.md) | Forge 36.2.x、Fabric 1.16.5、Java 8 限制、1.16→1.17 重命名 | 新增 1.16.5 分支时 |
| [forge-1.12.2-api.md](./references/forge-1.12.2-api.md) | ForgeGradle 2.3/3.x、MCP 名称、`mcmod.info`、1.13 前资源布局 | 新增 1.12.2 分支时 |
| [version-migration.md](./references/version-migration.md) | 新增一段源版本 → 目标版本的断裂点清单 | 每个 MC 大版本 |
| [registration-patterns.md](./references/registration-patterns.md) | 新注册对象类型、新配套资源要求 | 新增注册类型时 |
| [networking-and-events.md](./references/networking-and-events.md) | payload 大小限制、线程模型、事件类变化 | 网络栈变化时 |
| [datagen-and-assets.md](./references/datagen-and-assets.md) | provider 构造函数、Gradle 任务名、输出目录 | DataGen 变化时 |
| [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) | 新增错误特征与日志路径 | 出现新型崩溃时 |
| [templates/](./references/templates/) | 三个模板的源码骨架、适用版本范围标注 | 对应平台 API 变化时 |
| [detect-platform.sh](./scripts/detect-platform.sh) | 新增构建插件关键字、属性键名 | 平台识别出现漏判时 |

更新原则：改动前先确认新版本的官方 MDK / 文档，不要从旧版本推断；每个版本相关的句子都必须带版本范围标注。更新后重新跑一遍"引用闭环"检查，确保 SKILL.md 的索引表与实际文件一一对应。

本文件只保留流程与约束，不记录平台专属 API 细节；所有细节留在 references/ 中按需加载。

## 8. 仓库文件

| 文件 | 用途 |
|---|---|
| [SKILL.md](./SKILL.md) | 英文版 Skill 主文件 |
| [SKILL_ZH.md](./SKILL_ZH.md) | 中文版 Skill 主文件 |
| [README.md](./README.md) | 英文项目说明 |
| [README_ZH.md](./README_ZH.md) | 中文项目说明 |
| [.gitignore](./.gitignore) | Git 忽略规则 |
| [LICENSE](./LICENSE) | MIT 许可证 |

两份 SKILL 文件的流程与约束一致；references/ 与 templates/ 为两种语言共用。维护时保持两份主文件同步。
