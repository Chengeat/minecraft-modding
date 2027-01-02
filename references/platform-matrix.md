# 平台与版本矩阵

这个文件用于在写代码前确定平台、MC 版本、Java 版本、映射与构建系统的组合，避免把某一加载器或某一版本的 API 误用到另一套环境。所有任务开始前都要先读它。

## 1. 完整对照表

| 平台 | MC 版本 | Java | 构建系统 / 插件 | 映射 | 元数据文件（相对 `src/main/resources`） | 状态 |
|---|---|---|---|---|---|---|
| NeoForge | 26.1 / 26.2 | 21 | NeoForge MDK, `net.neoforged.gradle.userdev` / ModDevGradle | Mojang official | `META-INF/neoforge.mods.toml` | 当前版本 |
| NeoForge | 1.21.8 | 21 | NeoForge MDK | Mojang official | `META-INF/neoforge.mods.toml` | 上一代末期 |
| NeoForge | 1.21.4 | 21 | NeoForge MDK | Mojang official | `META-INF/neoforge.mods.toml` | 稳定 legacy |
| NeoForge | 1.21.1 | 21 | NeoForge MDK | Mojang official | `META-INF/neoforge.mods.toml` | 生态最广 |
| NeoForge | 1.20.5 – 1.20.6 | 21 | NeoForge MDK | Mojang official | `META-INF/neoforge.mods.toml` | 1.21 API 的前夜 |
| NeoForge | 1.20.2 – 1.20.4 | 17 | NeoForge MDK（20.2.x / 20.4.x） | Mojang official | `META-INF/mods.toml` | 早期 legacy；1.20.4 生态较大 |
| Fabric | 26.1 / 26.2 | 21 | Fabric Template + Loom, `fabric-loom` | Yarn 或 Mojang layered | `fabric.mod.json` | 当前版本 |
| Fabric | 1.21.8 / 1.21.4 / 1.21.1 | 21 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | 上一代，生态最广 |
| Fabric | 1.20.5 – 1.20.6 | 21 | Fabric Template + Loom 1.7+ | Yarn 优先 | `fabric.mod.json` | 低版本桥接 |
| Fabric | 1.20.1 – 1.20.4 | 17 | Fabric Template + Loom 1.4–1.6 | Yarn 优先 | `fabric.mod.json` | 稳定 legacy |
| Fabric | 1.18.2 – 1.19.4 | 17 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | 常见旧版本目标 |
| Fabric | 1.16.5 | 8 | Fabric Template + Loom | Yarn 优先 | `fabric.mod.json` | Java 8 线 |
| Forge | 1.20.1 | 17 | Forge MDK, `net.minecraftforge.gradle` | Mojang official (PFG) | `META-INF/mods.toml` | Legacy 主线，生态最大 |
| Forge | 1.20.2 / 1.20.4 / 1.20.6 | 17 / 17 / 21 | Forge MDK（48.x / 49.x / 50.x） | Mojang official | `META-INF/mods.toml` | 官方有构建，生态极小；新项目不要选 |
| Forge | 1.21 – 1.21.5 | 21 | Forge MDK（51.x–55.x） | Mojang official | `META-INF/mods.toml` | 存在但生态小；本 Skill 未提供 Forge 1.21.x 逐版本 API |
| Forge | 1.18.2 – 1.19.4 | 17 | Forge MDK（40.x–45.x） | Mojang official | `META-INF/mods.toml` | 旧版本目标 |
| Forge | 1.16.5 | 8 | Forge MDK（36.2.x，ForgeGradle 4/5） | Mojang official 或 MCP snapshot | `META-INF/mods.toml` | Java 8 线 |
| Forge | 1.12.2 | 8 | ForgeGradle 2.3 / 3.x（Forge 14.23.5.2859） | MCP（`stable_39` / snapshot） | `mcmod.info` | 远古 legacy，与 1.13+ 完全不同 |

按 MC 版本选参考文件：

| MC 版本 | 参考文件 |
|---|---|
| 26.x / 1.21.x | [neoforge-api.md](./neoforge-api.md)、[fabric-api.md](./fabric-api.md)；Forge 1.21.x 项目另查 Forge 官方文档，本 Skill 只有 [forge-1.20.1-api.md](./forge-1.20.1-api.md) 作为 Forge 路线的对照 |
| 1.20.1 – 1.20.6 | [legacy-1.20-api.md](./legacy-1.20-api.md)（Forge 1.20.1 另见 [forge-1.20.1-api.md](./forge-1.20.1-api.md)） |
| 1.18.2 – 1.19.4 | [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md) |
| 1.16.5 | [legacy-1.16.5-api.md](./legacy-1.16.5-api.md) |
| 1.12.2 | [forge-1.12.2-api.md](./forge-1.12.2-api.md) |

## 2. 版本命名约定

- **26.x**：自 26.1（2026-03，Tiny Takeover drop）起启用的日历版本号。26.2 于 2026-06 发布。把它当作"当前版本"处理。
- **1.21.x**：旧编号体系的最终大版本族，1.21.1、1.21.4、1.21.8 是常见的模组目标版本。
- **1.20.x 低版本段**：1.20.1 与 1.20.2–1.20.4 是两条不同的 NeoForge 线；1.20.5 / 1.20.6 是 Java 21 + 数据组件 + `StreamCodec` 的起点，插件生态小。1.20.2–1.20.4 只有 NeoForge/Fabric 有可用生态（Forge 官方虽有 48/49/50 构建，但几乎无人使用）。
- **1.18.x / 1.19.x**：Java 17 起点，Forge 与 Fabric 并存，常见目标是 1.18.2、1.19.2、1.19.4。
- **1.16.5**：最后一个 Java 8 版本；1.17 需要 Java 16，1.18 起需要 Java 17。
- **1.12.2**：Forge 14.23.5.2859 是终点；没有 Mojang 映射，没有 DataGen，资源与 1.13+ 布局不同。
- 判断"当前"与"legacy"时以项目的 `minecraft_version` 为准，不要以模组页面或教程发布时间为准。

## 3. 各代关键 API 边界（写代码前先对号）

### 3.1 1.21.x → 26.x

- 注册主流程保持 `DeferredRegister` + `DeferredBlock` / `DeferredItem`，但 MDK 模板与依赖坐标变化。
- DataGen 在 1.21.8 附近拆为 `GatherDataEvent.Client` 与 `GatherDataEvent.Server` 两个子事件；更早版本使用单一 `GatherDataEvent`，配合 `event.includeClient()` / `event.includeServer()` 判断。写代码前必须确认事件类是否存在。
- 网络：`CustomPacketPayload` + `Type<T>` + `StreamCodec`，事件 `RegisterPayloadHandlersEvent`（复数 Handlers）+ `PayloadRegistrar`；这套 API 自 NeoForge 20.5（1.20.5）起稳定，1.21.1 / 1.21.4 / 1.21.8 一致。不要与 20.4 的 `RegisterPayloadHandlerEvent`（单数）+ `IPayloadRegistrar` + `IPayload` 混用。
- 资源定位统一为 `ResourceLocation.fromNamespaceAndPath(namespace, path)`；1.20.4 及更早用 `new ResourceLocation(namespace, path)`。

### 3.2 Fabric：1.21.x → 26.x 与 1.20.5 边界

- 入口点仍是 `ModInitializer` / `ClientModInitializer` / `ServerModInitializer`，`fabric.mod.json` 的 `entrypoints` 结构不变。
- 网络自 1.20.5 起完全重写：`CustomPayload` + `PayloadTypeRegistry` + `StreamCodec<RegistryByteBuf, T>`。1.20.4 及更早的 `PacketByteBuf` + `Identifier` 写法不可移植。
- 1.19.3 起注册表容器是 `Registries`（1.19.2 及更早是 `Registry`），创造模式标签页走 `ItemGroupEvents` + `FabricItemGroup.builder`（1.19.2 及更早是 `FabricItemGroupBuilder.build`）。
- 映射从 Yarn 迁往 Mojang 官方映射是项目级选择。26.x 的默认模板可能偏向 Mojang；Loom 的 `mappings loom.layered { ... }` 可组合两者。切换映射会改变所有类名与方法名，属于全局变更，不要局部混用。
- DataGen 入口 `DataGeneratorEntrypoint` 与 `fabric-datagen` entrypoint 保持稳定。

### 3.3 Forge 1.20.1 → NeoForge 1.21.x / 1.20.2–1.20.4

- 元数据文件从 `META-INF/mods.toml` 变为 `META-INF/neoforge.mods.toml`（NeoForge 20.5 起；20.2–20.4 仍是 `META-INF/mods.toml`），依赖推荐版本从 `[47,)` 变为 `[21,)` 区间（20.4 为 `[20.4,)`）。
- 事件总线：`MinecraftForge.EVENT_BUS` 变为 `NeoForge.EVENT_BUS`；mod 总线获取方式从 `FMLJavaModLoadingContext.get().getModEventBus()` 变为构造器注入 `IEventBus`。
- 注册：`DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` + `RegistryObject<T>` 从 NeoForge 20.2 起变为 `DeferredRegister.createBlocks(MODID)` + `DeferredBlock<T>`（`DeferredHolder` 取代 `RegistryObject`）；1.20.1–1.20.4 仍是 `RegistryObject`。
- 网络：Forge 1.20.1 的 `SimpleChannel` + `FriendlyByteBuf` 变为 NeoForge payload 注册制；NeoForge 20.4 是 `RegisterPayloadHandlerEvent` + `IPayloadRegistrar`，20.5（1.20.5）起是 `RegisterPayloadHandlersEvent` + `PayloadRegistrar` + `StreamCodec`。
- 1.20.5 起 `ItemStack` 不再有 `CompoundTag`，改用数据组件；Java 从 17 升到 21。详见 [legacy-1.20-api.md](./legacy-1.20-api.md) 与 [forge-1.20.1-api.md](./forge-1.20.1-api.md)。

### 3.4 1.16.5 → 1.18 / 1.19

- Java 8 → 17；包结构整体搬到 `net.minecraft.world.level.*` / `net.minecraft.world.item.*`；`AbstractBlock.Properties` → `BlockBehaviour.Properties`；`PacketBuffer` → `FriendlyByteBuf`；`World` → `Level`。
- 1.19.3 起注册表容器 `Registry` → `Registries`（Yarn）且创造模式标签页改为注册表对象，`Item.Properties.tab(...)` 被移除。
- 详见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md) 与 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)。

### 3.5 1.12.2 → 1.16.5

跨 1.13 的扁平化：元数据 `mcmod.info` → `mods.toml`，注册 `RegistryEvent.Register` → `DeferredRegister`，网络 `SimpleNetworkWrapper` → `SimpleChannel`，资源 `assets/.../recipes` → `data/.../recipes`、`lang/en_us.lang` → `lang/en_us.json`，无 DataGen → 有 DataGen。详见 [forge-1.12.2-api.md](./forge-1.12.2-api.md)。

## 4. Architectury 多加载器场景

Architectury 工程把公共代码放在 `common` 源码集，平台差异放在 `fabric` / `neoforge` / `forge` 子项目。识别与实现规则：

| 项 | 规则 |
|---|---|
| 平台判定 | 读 `settings.gradle` 的 `include` 列表与 `gradle.properties` 的 `enabled_platforms` / `platform` |
| 元数据 | 每个子项目各有一套 `fabric.mod.json` / `neoforge.mods.toml` / `mods.toml` |
| 注册 | 公共代码用 Architectury 的 `DeferredRegister` 封装或平台期望钩子，具体注册调用放在平台子项目 |
| 网络 | payload 定义可放公共源码集，但注册 API 必须放在各平台子项目 |
| 资源 | DataGen 与生成资源按平台分别产出，避免共用输出目录 |
| 侧别 | 公共源码集不得引用任何平台专属或客户端专属类 |

## 5. 识别要点与常见误判

1. **NeoForge 包含 `forge` 字符串。** grep 时先判 `net.neoforged`，再判 `net.minecraftforge`，否则必然误判。
2. **Forge 1.20.1 与 NeoForge 1.20.1 同时存在过。** 以元数据文件名和构建插件坐标为准，不要只看 MC 版本。
3. **1.12.2 项目没有 `gradle.properties` 版本键也能识别。** 它靠 `mcmod.info`、`@Mod(modid=...)`、`assets/<modid>/recipes/` 判断；版本从 `build.gradle` 的 `version = "1.12.2-14.23.5.2859"` 或 `@Mod(acceptedMinecraftVersions=...)` 读。检测脚本的 `mc_version` 回退逻辑与 `mcmod.info` 见 [detect-platform.sh](../scripts/detect-platform.sh)。
4. **Fabric 不等于 Yarn。** 检查 `gradle.properties` 的 `mappings` 键；使用 Mojang 映射时类名与文档中的 Yarn 示例不同。
5. **Java 版本必须匹配。** 1.12.2 / 1.16.5 为 Java 8，1.18–1.20.4 为 Java 17，1.20.5+ 为 Java 21。toolchain 不匹配会产生编译期或运行期类文件版本错误。
6. **依赖版本从构建文件读，不从教程读。** `gradle.properties` 中的 `neoforge_version` / `neo_version` / `fabric_loader_version` / `forge_version` 等键是唯一可信来源；MCP snapshot 项目的 `mappings` 决定方法名（`setTranslationKey` vs `setUnlocalizedName`）。

## 6. 使用该矩阵的固定动作

- 每次任务开始，先用 [detect-platform.sh](../scripts/detect-platform.sh) 得到平台与版本。
- 再回到本表确认 Java、映射、元数据文件三项。
- 任何一项与本表不一致时，以项目实际配置为准，并在实现说明中标注差异。
- 版本低于 1.21 时，必须先去第 1 节第二张表找到对应的版本文件；不要用 1.21+ 的示例片段去"就近推断"。

## 7. 版本信息速查命令

```bash
grep -E "minecraft_version|mc_version|loader_version|neoforge_version|neo_version|forge_version|mappings|java_version|mod_id" gradle.properties
grep -E "net.neoforged|net.minecraftforge|fabric-loom|architectury|version = \"1\.12\.2" build.gradle settings.gradle
ls src/main/resources/mcmod.info src/main/resources/META-INF/mods.toml src/main/resources/META-INF/neoforge.mods.toml src/main/resources/fabric.mod.json 2>/dev/null
```

把输出与第 1 节表格逐列核对。若 `minecraft_version` 不在表格中，先按最接近的版本族处理，并在实现说明中标注"未验证版本"；不要默认套用 26.x 的 API。
