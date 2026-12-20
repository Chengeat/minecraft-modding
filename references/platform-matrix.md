# 平台与版本矩阵

这个文件用于在写代码前确定平台、MC 版本、Java 版本、映射与构建系统的组合，避免把某一加载器或某一版本的 API 误用到另一套环境。

## 1. 完整对照表

| 平台 | MC 版本范围 | Java | 构建系统 / 插件 | 映射 | 元数据文件 | 状态 |
|---|---|---|---|---|---|---|
| NeoForge | 26.1 / 26.2 | 21 | NeoForge MDK, `net.neoforged.gradle.userdev` | Mojang official | `src/main/resources/neoforge.mods.toml` | 当前版本 |
| NeoForge | 1.21.8 | 21 | NeoForge MDK, `net.neoforged.gradle.userdev` | Mojang official | `src/main/resources/neoforge.mods.toml` | 上一代末期 |
| NeoForge | 1.21.4 | 21 | NeoForge MDK | Mojang official | `src/main/resources/neoforge.mods.toml` | 稳定 legacy |
| NeoForge | 1.21.1 | 21 | NeoForge MDK | Mojang official | `src/main/resources/neoforge.mods.toml` | 生态最广 |
| NeoForge | 1.20.2 – 1.20.4 | 17 | NeoForge MDK | Mojang official | `src/main/resources/neoforge.mods.toml` | 早期 legacy |
| Fabric | 26.1 / 26.2 | 21 | Fabric Template + Loom, `fabric-loom` | Yarn 或 Mojang layered | `src/main/resources/fabric.mod.json` | 当前版本 |
| Fabric | 1.21.8 | 21 | Fabric Template + Loom | Yarn 优先 | `src/main/resources/fabric.mod.json` | 上一代末期 |
| Fabric | 1.21.4 | 21 | Fabric Template + Loom | Yarn 优先 | `src/main/resources/fabric.mod.json` | 稳定 legacy |
| Fabric | 1.21.1 | 21 | Fabric Template + Loom | Yarn 优先 | `src/main/resources/fabric.mod.json` | 生态最广 |
| Forge | 1.20.1 | 17 | Forge MDK, `net.minecraftforge.gradle` | Mojang official (PFG) | `src/main/resources/META-INF/mods.toml` | Legacy，本 Skill 唯一覆盖的 Forge 版本 |

## 2. 版本命名约定

- **26.x**：自 26.1（2026-03-24，Tiny Takeover drop）起启用的日历版本号。26.2 于 2026-06 发布。把它当作"当前版本"处理。
- **1.21.x**：旧编号体系的最终大版本族，1.21.1、1.21.4、1.21.8 是常见的模组目标版本。
- 判断"当前"与"legacy"时以项目的 `minecraft_version` 为准，不要以模组页面或教程发布时间为准。

## 3. 当前版本与 legacy 的 API 差异提示

### 3.1 NeoForge：1.21.x → 26.x

- 注册主流程保持 `DeferredRegister` + `DeferredBlock` / `DeferredItem`，但 MDK 模板与依赖坐标变化。
- DataGen 在 1.21.8 附近拆为 `GatherDataEvent.Client` 与 `GatherDataEvent.Server` 两个子事件；更早版本使用单一 `GatherDataEvent`，配合 `event.includeClient()` / `event.includeServer()` 判断。写代码前必须确认事件类是否存在。
- 网络在 1.21.4+ 使用 `RegisterPayloadHandlersEvent` + `PayloadRegistrar` + `CustomPacketPayload` + `StreamCodec`。早期 1.21.x 教程中的 `RegisterPayloadHandlerEvent`（单数）+ `IPayloadRegistrar` + `IPayload` 已被替换，不要混用。
- 资源定位统一为 `ResourceLocation.fromNamespaceAndPath(namespace, path)`；1.20.x 的 `new ResourceLocation(namespace, path)` 不再可用。

### 3.2 Fabric：1.21.x → 26.x

- 入口点仍是 `ModInitializer` / `ClientModInitializer` / `ServerModInitializer`，`fabric.mod.json` 的 `entrypoints` 结构不变。
- 网络自 1.20.5 起完全重写：`CustomPayload` + `PayloadTypeRegistry` + `StreamCodec<RegistryByteBuf, T>`。1.20.4 及更早的 `PacketByteBuf` + `Identifier` 写法不可移植。
- 映射从 Yarn 迁往 Mojang 官方映射是项目级选择。26.x 的默认模板可能偏向 Mojang；Loom 的 `mappings loom.layered { ... }` 可组合两者。切换映射会改变所有类名与方法名，属于全局变更，不要局部混用。
- DataGen 入口 `DataGeneratorEntrypoint` 与 `fabric-datagen` entrypoint 保持稳定。

### 3.3 Forge 1.20.1 → NeoForge 1.21.x

- 元数据文件从 `META-INF/mods.toml` 变为 `neoforge.mods.toml`，依赖推荐版本从 `[47,)` 变为 `[21,)` 区间。
- 事件总线：`MinecraftForge.EVENT_BUS` 变为 `NeoForge.EVENT_BUS`；mod 总线获取方式从 `FMLJavaModLoadingContext.get().getModEventBus()` 变为构造器注入 `IEventBus`。
- DeferredRegister 工厂：`DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` 变为 `DeferredRegister.createBlocks(MODID)`；返回类型从 `RegistryObject<T>` 变为 `DeferredBlock<T>` / `DeferredItem<T>`。
- 网络从 `SimpleChannel` + `FriendlyByteBuf` 变为 payload 注册制。详见 [forge-1.20.1-api.md](./forge-1.20.1-api.md) 与 [version-migration.md](./version-migration.md)。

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
3. **Fabric 不等于 Yarn。** 检查 `gradle.properties` 的 `mappings` 键；使用 Mojang 映射时类名与本文档的 Yarn 示例不同。
4. **Java 版本必须匹配。** MC 1.21+ 要求 Java 21，Forge 1.20.1 使用 Java 17。toolchain 不匹配会产生编译期或运行期类文件版本错误。
5. **依赖版本从构建文件读，不从教程读。** `gradle.properties` 中的 `neoforge_version` / `fabric_loader_version` 等键是唯一可信来源。

## 6. 使用该矩阵的固定动作

- 每次任务开始，先用 [detect-platform.sh](../scripts/detect-platform.sh) 得到平台与版本。
- 再回到本表确认 Java、映射、元数据文件三项。
- 任何一项与本表不一致时，以项目实际配置为准，并在实现说明中标注差异。

## 7. 版本信息速查命令

```bash
grep -E "minecraft_version|loader_version|mappings|java_version|mod_id" gradle.properties
grep -E "net.neoforged|net.minecraftforge|fabric-loom|architectury" build.gradle settings.gradle
```

把输出与第 1 节表格逐列核对。若 `minecraft_version` 不在表格中，先按最接近的版本族处理，并在实现说明中标注"未验证版本"；不要默认套用 26.x 的 API。
