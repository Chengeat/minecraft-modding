# 项目上下文审计

这个文件用于在第一次接触一个模组项目时系统化审计上下文，产出一张可信的"项目事实表"，让后续所有 API 选择都有依据。

## 1. 必读文件清单

按以下顺序打开，先读配置再读源码：

| 顺序 | 文件 | 目的 |
|---|---|---|
| 1 | `gradle.properties` | MC 版本、加载器版本、mappings、Java toolchain、模组 ID |
| 2 | `settings.gradle` / `settings.gradle.kts` | 项目名、子项目列表、Architectury 多平台结构 |
| 3 | `build.gradle` / `build.gradle.kts` | 构建插件、依赖坐标、源码集、DataGen 任务 |
| 4 | `src/main/resources/neoforge.mods.toml` | NeoForge 元数据与依赖声明 |
| 5 | `src/main/resources/fabric.mod.json` | Fabric 元数据、entrypoint、mixin 声明 |
| 6 | `src/main/resources/META-INF/mods.toml` | Forge 1.20.1 元数据 |
| 7 | `src/main/java/...` 主类 | 实际入口、注册风格、事件订阅方式 |
| 8 | `src/client/java/...` 或 `src/main/java/.../client/...` | 侧别隔离方式 |
| 9 | `logs/latest.log`、`crash-reports/` | 项目当前是否处于崩溃状态 |

## 2. 需要提取的信息

| 信息 | 从哪里读 | 为什么重要 |
|---|---|---|
| MC 版本 | `gradle.properties` 的 `minecraft_version` | 决定注册 API、网络 API、DataGen API |
| 加载器版本 | `loader_version` / `neoforge_version` / `fabric_loader_version` | 决定可用 API 表面 |
| 映射空间 | `mappings` 键或 Loom 配置 | 决定用 `Identifier` 还是 `ResourceLocation`，方法名全部受影响 |
| Java toolchain | `java_version` / `java_toolchain` / `sourceCompatibility` | MC 1.21+ 为 Java 21，Forge 1.20.1 为 Java 17 |
| 模组 ID | `mod_id` / 元数据文件的 `modId` / `id` | 所有注册名、资源命名空间、配置键的前缀 |
| 模块结构 | `settings.gradle` 与 `src/` 目录 | 确认 common/client/server 分离方式 |
| 注册风格 | 主类与注册类 | 是 DeferredRegister、静态 Registry.register，还是 Architectury 封装 |
| 事件风格 | 注解订阅还是 `addListener` | 决定新增事件如何接入 |
| 已有 mixin | `*.mixins.json` 与 mixin 类 | 避免重复注入，确认 compatibilityLevel |
| DataGen 状态 | 是否存在 datagen 类与 `runData` 任务 | 决定新增资源用生成还是手写 |
| 依赖模组 | 元数据中的 `dependencies` / `depends` | 判断是否需要软依赖处理 |

## 3. 审计流程

### 3.1 定位平台

先运行 [detect-platform.sh](../scripts/detect-platform.sh)，再用 SKILL.md 第 3 节的 grep 命令交叉验证。多加载器工程逐个子项目确认，不要只给一个平台结论。

### 3.2 读取版本事实

把上表中的版本、映射、Java、模组 ID 抄成清单。任何缺失项都要向用户确认，不要用默认值填充。

### 3.3 识别源码集结构

观察 `src/` 目录：

- `src/main/java` 单源码集：常见简单工程，客户端代码靠 `@Environment(EnvType.CLIENT)` 或运行时判断隔离。
- `src/main/java` + `src/client/java`：NeoForge / Forge 常见分层。
- `src/client/java` + `src/server/java` + `src/main/java`：Fabric 模板常见三层。
- Architectury 的 `common/` + 平台子项目：公共代码受限，平台代码独立。

### 3.4 识别注册风格

搜索关键字判断：

```bash
grep -rn "DeferredRegister\|RegistryObject\|DeferredBlock\|DeferredItem" src/main/java
grep -rn "Registry.register\|Registries\.\|BuiltInRegistries" src/main/java
grep -rn "EventBusSubscriber\|addListener\|SubscribeEvent" src/main/java
```

- 命中 `DeferredRegister.createBlocks(...)` / `createItems(...)` → NeoForge 1.21+。
- 命中 `DeferredRegister.create(ForgeRegistries...)` → Forge 1.20.1。
- 命中 `Registry.register(Registries..., ...)` → Fabric（Yarn）或 Mojang 映射下的 `BuiltInRegistries`。
- 同时命中多种风格 → 多加载器工程或有历史遗留代码，逐个文件确认。

### 3.5 找到 vanilla reference

写代码前必须找到一个具体的原版实现作为依据：

1. **NeoForge**：从 Gradle 缓存中的 `neoforge-*-sources.jar` 查找对应类；或读 NeoForge 官方 MDK 与文档。
2. **Fabric**：Loom 生成的反编译源码在 `.gradle/loom-cache/` 与 IDE 依赖中；用 IDE 的"跳转到定义"查看原版类。
3. **Forge 1.20.1**：Forge MDK 的 sources jar 或 MCP 反编译输出。
4. **仓库内**：优先找同类实现（已有方块、已有物品、已有 payload），复用其命名与结构。

记录格式为"类名 + 方法名 + 来源路径"，例如 `BlockBehaviour.Properties.of` / NeoForge sources jar / `net.minecraft.world.level.block.state.properties`。

### 3.6 产出项目事实表

审计结束后写一段简短结论，至少包含：

```text
平台：NeoForge
MC 版本：1.21.4
加载器版本：21.4.x
映射：Mojang official
Java：21
模组 ID：example_mod
源码集：main + client
注册风格：DeferredRegister.createBlocks / createItems
事件风格：@EventBusSubscriber + @SubscribeEvent
DataGen：GatherDataEvent（单一事件，includeClient/includeServer）
参考实现：ModBlocks / ModItems / net.minecraft.world.level.block.Block
```

## 4. 常见陷阱

- 只看 `build.gradle` 的依赖名就下结论，忽略 `gradle.properties` 中被覆盖的版本变量。
- 把 Fabric 的 Yarn 名称（`World`、`PlayerEntity`、`Identifier`）写进 Mojang 映射项目（应为 `Level`、`Player`、`ResourceLocation`）。
- 在单源码集项目中随意使用客户端类，导致 dedicated server 启动时 `NoClassDefFoundError`。
- 忽略已有 mixin 配置，新增注入时重复注入同一方法导致 `InjectionPoint` 冲突。
- 项目已有 DataGen 却手写 JSON，造成下次运行 DataGen 时覆盖冲突。

## 5. 完成标准

只有同时满足以下条件才算审计完成：

- 能准确说出平台、MC 版本、加载器版本、映射、Java 版本五项。
- 能指出至少一个本项目的同类实现作为参考。
- 能说明新增代码应该放进哪个源码集、由哪个初始化入口接线。
- 能说明新增资源应该由 DataGen 生成还是手写，以及输出目录。
