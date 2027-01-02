# 版本迁移检查清单

这个文件用于在跨 MC 大版本或跨加载器移植模组时，按固定顺序检查断裂点，避免逐个编译错误地"试错式迁移"。先读 [platform-matrix.md](./platform-matrix.md) 确认源版本与目标版本分别属于哪一代，再按对应小节执行。

## 1. 迁移前准备

1. 在分支上操作，保留原版本可构建状态。
2. 记录源版本与目标版本：MC 版本、加载器版本、映射空间、Java 版本。
3. 读 [platform-matrix.md](./platform-matrix.md) 确认目标平台的构建系统要求。
4. 用新版本 MDK / 模板生成一个空工程，对比 `gradle.properties` 与 `build.gradle` 的差异。
5. 列出模组全部 Java 文件与资源文件，逐项标记"可复用 / 需修改 / 需重写"。
6. 读目标版本的平台文件：[legacy-1.20-api.md](./legacy-1.20-api.md)、[legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)、[legacy-1.16.5-api.md](./legacy-1.16.5-api.md)、[forge-1.12.2-api.md](./forge-1.12.2-api.md)。

## 2. 1.21.x → 26.x 检查清单

26.x 自 26.1 起使用日历版本号，Java 21。多数 1.21.8 后期的 API 形态延续，但以下项目必须逐项确认：

| 项 | 检查内容 | 处理方式 |
|---|---|---|
| 构建插件 | NeoForge MDK / Loom 版本 | 用官方最新模板替换，不要手动升级单个依赖 |
| Java toolchain | 是否为 Java 21 | 更新 `gradle.properties` 的 `java_version` |
| 映射 | 是否从 Yarn 切到 Mojang | 见第 3 节，属于全局变更 |
| 注册 API | `DeferredRegister` 工厂方法是否改名 | 对照新 MDK 的注册示例 |
| 网络 API | payload 注册签名是否变化 | 对照新版本 `RegisterPayloadHandlersEvent` 文档 |
| DataGen | `GatherDataEvent` 子事件、provider 构造函数 | 对照新版本 provider 签名 |
| 资源定位 | `ResourceLocation.fromNamespaceAndPath` | 1.21+ 通用，确认无残留的 `new ResourceLocation` |
| 元数据 | `META-INF/neoforge.mods.toml` / `fabric.mod.json` 字段 | 对比模板增量修改，不要照搬旧文件 |
| 依赖模组 | 每个依赖是否有目标版本构建 | 无目标版本时改为软依赖或条件加载 |

## 3. 映射迁移：Yarn → Mojang

这是最容易产生海量编译错误的迁移，必须一次性全局完成。

| Yarn（Fabric 常用） | Mojang official | 说明 |
|---|---|---|
| `net.minecraft.util.Identifier` | `net.minecraft.resources.ResourceLocation` | 资源定位 |
| `net.minecraft.registry.Registries`（1.19.3+） | `net.minecraft.core.registries.BuiltInRegistries` | 注册表；1.19.2 及更早 Yarn 是 `net.minecraft.util.registry.Registry.BLOCK` |
| `net.minecraft.registry.Registry`（1.19.3+） | `net.minecraft.core.Registry` | 注册动作 |
| `net.minecraft.world.World` | `net.minecraft.world.level.Level` | 世界 |
| `net.minecraft.server.world.ServerWorld` | `net.minecraft.server.level.ServerLevel` | 服务端世界 |
| `net.minecraft.entity.player.PlayerEntity` | `net.minecraft.world.entity.player.Player` | 玩家 |
| `net.minecraft.server.network.ServerPlayerEntity` | `net.minecraft.server.level.ServerPlayer` | 服务端玩家 |
| `net.minecraft.item.ItemStack` | `net.minecraft.world.item.ItemStack` | 物品栈 |
| `net.minecraft.item.Item.Settings` | `net.minecraft.world.item.Item.Properties` | 物品属性 |
| `net.minecraft.item.ItemGroup` / `ItemGroups` | `net.minecraft.world.item.CreativeModeTab` / `CreativeModeTabs` | 创造模式（1.19.3 起） |
| `world.isClient()` | `level.isClientSide()` | 侧别判断 |
| `getStackInHand(hand)` | `getItemInHand(hand)` | 手持物品 |

迁移步骤：

1. 在 Loom 中切换 mappings（使用 `loom.layered` 可组合 Yarn 与 Mojang 补丁）。
2. 先全局替换类名，再处理方法名，最后处理字段名。
3. 每完成一类替换就编译一次，不要混着改。
4. 重新生成所有 DataGen 资源，因为 ID 与类名可能变化。
5. 重新检查 mixin 目标方法名，mixin 不受映射自动迁移保护。

## 4. 注册 API 变更

| 场景 | 旧写法 | 新写法 | 版本边界 |
|---|---|---|---|
| Forge 平面注册 → 命名注册表 | `RegistryEvent.Register` + `setRegistryName` | `DeferredRegister.create(ForgeRegistries.X, MODID)` | 1.12.2 → 1.13+ |
| Forge 方块属性 | `AbstractBlock.Properties.of(Material.X)` | `BlockBehaviour.Properties.of(Material.X)` | 1.16.5 → 1.17+ |
| NeoForge 方块注册 | `DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` | `DeferredRegister.createBlocks(MODID)` | NeoForge 1.20.1 → 1.20.2（20.2 注册表重写） |
| NeoForge 返回类型 | `RegistryObject<Block>` | `DeferredBlock<Block>` / `DeferredItem<Item>` | NeoForge 1.20.2+ |
| NeoForge 自定义对象容器 | `RegistryObject<T>` | `DeferredHolder<R, T>`；原版注册表用 `BuiltInRegistries` | NeoForge 1.20.2+ |
| Fabric 注册容器 | `Registry.BLOCK` | `Registries.BLOCK`（Yarn），包路径同步迁移到 `net.minecraft.registry` | 1.19.2 → 1.19.3+ |
| Fabric 创造模式标签页 | `Item.Settings().group(ItemGroup.X)` + `FabricItemGroupBuilder.build` | `ItemGroupEvents.modifyEntriesEvent(ItemGroups.X)` + `FabricItemGroup.builder` | 1.19.2 → 1.19.3+ |
| 资源定位 | `new ResourceLocation(MODID, path)` | `ResourceLocation.fromNamespaceAndPath(MODID, path)` | 1.20.5 起构造器不再公开；1.21+ 必须用工厂方法 |
| 生物群系/世界生成相关注册表 | 静态字段 | 数据驱动 JSON + 动态注册表 | 1.18.2 → 1.19+，属大改，单独评估 |

迁移顺序：先改注册容器与返回类型，再改所有 `get()` 调用，最后改资源路径字符串。

## 5. 网络 API 变更

### 5.1 Fabric 1.20.4 → 1.20.5+（完全重写）

| 旧 API | 新 API |
|---|---|
| `PacketByteBuf` | `RegistryByteBuf` |
| `Identifier` 作为包 ID | `CustomPayload.Type<T>` |
| `PacketCodec` | `StreamCodec` |
| `ServerPlayNetworking.registerGlobalReceiver(Identifier, ...)` | `registerGlobalReceiver(Type<T>, ...)` |
| `ClientPlayNetworking.send(Identifier, buf)` | `ClientPlayNetworking.send(payload)` |

迁移步骤：把每个包改写成 `record ... implements CustomPayload`，定义 `TYPE` 与 `CODEC`，用 `PayloadTypeRegistry.playC2S()/playS2C()` 注册，再改收发调用。

### 5.2 NeoForge 1.20.4 → 1.20.5+（payload 第二版，含 1.21.x）

| 旧 API（20.2–20.4） | 新 API（20.5+） |
|---|---|
| `RegisterPayloadHandlerEvent`（单数） | `RegisterPayloadHandlersEvent`（复数 Handlers） |
| `IPayloadRegistrar` | `PayloadRegistrar` |
| payload 接口 `write(FriendlyByteBuf)` + `id()` | `CustomPacketPayload` + `Type<T>` + `StreamCodec` |
| 回调里 `context.workHandler().submitAsync(...)` | 回调默认在主线程；`context.enqueueWork(...)` |
| `@Mod.EventBusSubscriber` + `Bus.FORGE` | `@EventBusSubscriber` + `Bus.GAME`（20.5 起顶层化） |

迁移后必须重新验证注册方向（`playToServer` / `playToClient`）与线程调度。1.20.5 之后（含 1.21.x）这套 API 保持稳定，不要再用"1.21.4 才改名"的说法。

### 5.3 Forge 1.20.x 及更早的 `SimpleChannel`（1.13–1.20.6 不变）

Forge 路线的 `SimpleChannel` + 消息类 + `messageBuilder(...).encoder(...).decoder(...).consumer(...)` 从 1.13 到 1.20.6 形态一致；变化的是缓冲区类名与回主线程的方法：

| 版本 | 缓冲区 | 回主线程 |
|---|---|---|
| 1.16.5 | `PacketBuffer` | `ctx.get().enqueueWork(...)` + `setPacketHandled(true)` |
| 1.17 – 1.20.1 | `FriendlyByteBuf` | `consumerMainThread(...)` 或 `consumer(...)` + `enqueueWork` |

Forge 1.21.x 的网络实现本 Skill 未逐版本验证，以 Forge 官方文档为准。

### 5.4 Forge 1.12.2

`SimpleNetworkWrapper` + `IMessage` + Netty `ByteBuf`；与 1.13+ 的 `SimpleChannel` 无兼容层，必须按 [forge-1.12.2-api.md](./forge-1.12.2-api.md) 第 5 节重写。

## 6. DataGen API 变更

| 项 | 旧写法 | 新写法 | 版本边界 |
|---|---|---|---|
| DataGen 入口 | 无（手写全部 JSON） | `GatherDataEvent` | 1.12.2 → 1.13+（Forge） |
| 输出对象 | `DataGenerator` + `addProvider(boolean, provider)` | `PackOutput` + `generator.addProvider(boolean, provider)` | 1.20.2+ 改用 `PackOutput`；1.16.5–1.20.1 用 `DataGenerator` |
| 范围判断 | `GatherDataEvent` + `event.includeClient()` / `includeServer()` | `GatherDataEvent.Client` / `GatherDataEvent.Server` | 1.21.8 附近（NeoForge） |
| 配方 provider | `RecipeProvider(DataGenerator)` | `RecipeProvider` + `RecipeProvider.Runner` | 1.21+ |
| 配方方法签名 | `buildRecipes(Consumer<...>)` | `buildRecipes(RecipeOutput)` | 1.20.2+ 内部有变化，按小版本核对 |
| Fabric 入口 | `DataGeneratorEntrypoint` | 保持不变 | 1.16.5+ 已存在（旧版本模板未必启用） |
| Gradle 任务 | `runData` | Fabric 为 `runDatagen` | 平台差异 |

迁移后删除旧生成目录，重新运行 DataGen，避免残留文件覆盖新结果。

## 7. 低版本专项清单

### 7.1 Forge 1.12.2 → 1.16.5

| 项 | 1.12.2 | 1.16.5 |
|---|---|---|
| Java | 8 | 8（与 1.12.2 同为 Java 8） |
| 构建 | ForgeGradle 2.3/3.x，MCP 映射 | ForgeGradle 4/5，Mojang official 或 MCP snapshot |
| 元数据 | `mcmod.info` + `@Mod(modid=...)` | `META-INF/mods.toml` + `@Mod(MODID)` |
| 生命周期 | `@Mod.EventHandler`：`preInit` / `init` / `serverStarting` | `FMLCommonSetupEvent` / `FMLClientSetupEvent` / `FMLServerStartingEvent` |
| 注册 | `RegistryEvent.Register` + `setRegistryName` + `setTranslationKey` | `DeferredRegister.create(...)` + `RegistryObject` |
| 订阅注解包 | `net.minecraftforge.fml.common.eventhandler.SubscribeEvent` | `net.minecraftforge.eventbus.api.SubscribeEvent` |
| 网络 | `SimpleNetworkWrapper` + `IMessage` + `ByteBuf` | `SimpleChannel` + `PacketBuffer` |
| 侧别 | `@SideOnly(Side.CLIENT)` + `@SidedProxy` | `Dist` / `@OnlyIn(Dist.CLIENT)` + 代理/事件分流 |
| 语言 | `lang/en_us.lang`，`tile.<key>.name=...` | `lang/en_us.json`，`block.<modid>.<name>` |
| 配方 / 战利品表 | `assets/<modid>/recipes`、`assets/<modid>/loot_tables` | `data/<modid>/recipes`、`data/<modid>/loot_tables` |
| 纹理目录 | `textures/blocks`、`textures/items` | `textures/block`、`textures/item` |
| 矿辞 | `OreDictionary` | 物品/方块标签（`data/minecraft/tags/...`） |
| DataGen | 无 | 有（`GatherDataEvent`） |

迁移顺序：① 换构建骨架与 `mods.toml`，先让空模组能启动；② 注册骨架重写；③ 生命周期事件化；④ 网络重写；⑤ 资源路径与语言格式整体搬迁；⑥ 引入 DataGen 重新生成模型/战利品表。不要试图在 1.12.2 文件上逐行改，跨 1.13 的改动量接近重写。

### 7.2 Forge 1.16.5 → 1.18.2

| 项 | 1.16.5 | 1.18.2 |
|---|---|---|
| Java | 8 | 17（1.17 为 16） |
| 构建 / 映射 | ForgeGradle 4/5，可能仍是 MCP snapshot | ForgeGradle 5，`official` 映射 |
| 包结构 | `net.minecraft.block.*`、`net.minecraft.item.*` | `net.minecraft.world.level.block.*`、`net.minecraft.world.item.*` |
| 方块属性 | `AbstractBlock.Properties.of(Material.X)` | `BlockBehaviour.Properties.of(Material.X)` |
| 世界类 | `World` | `Level` |
| 网络缓冲区 | `PacketBuffer` | `FriendlyByteBuf` |
| 渲染 | `MatrixStack`、`IVertexBuilder` | `PoseStack`、`VertexConsumer` |

这四步按顺序做：先切映射到 `official` 并修包名/类名（机械但量大），再升 Java 17，再改方块属性与世界类，最后改网络缓冲区。每步都编译一次。

### 7.3 1.18.2 → 1.19.x，及 1.19.2 → 1.19.3

| 项 | 旧 | 新 | 边界 |
|---|---|---|---|
| Yarn 注册表 | `Registry.BLOCK` / `Registry.ITEM` | `Registries.BLOCK` / `Registries.ITEM` | 1.19.3 |
| Yarn 包路径 | `net.minecraft.util.registry.Registry` | `net.minecraft.registry.Registries` / `Registry` | 1.19.3 |
| Mojang 注册表 | `Registry.BLOCK` | `BuiltInRegistries.BLOCK` | 1.19.3 |
| 创造模式标签页 | `Item.Properties().tab(...)` / `Item.Settings().group(...)` | 注册表 `Registries.CREATIVE_MODE_TAB` + 事件添加条目 | 1.19.3 |
| Fabric 物品组 API | `fabric-item-groups-v0`、`FabricItemGroupBuilder.build` | `fabric-item-group-api-v1`、`FabricItemGroup.builder` | 1.19.3 |
| Forge 物品组事件 | 无 | `CreativeModeTabEvent.Register` / `CreativeModeTabEvent.BuildContents` | 1.19.3 |

1.18.2 → 1.19.2 之间注册/网络骨架不变，按编译错误处理内容类差异即可。1.19.3 的断点是本代最大的一次，先改注册容器，再改标签页。

### 7.4 1.19.4 → 1.20.x

| 项 | 1.19.4 | 1.20.x |
|---|---|---|
| Fabric 方块属性 | `FabricBlockSettings.of(Material.X)` | `FabricBlockSettings.create()`（1.20 起 `Material` 退出属性） |
| Forge / NeoForge | `BlockBehaviour.Properties.of(Material.X)` | Forge 1.20.1 仍可用 `Material`；NeoForge 1.20.2+ 的 MDK 示例改用 `BlockBehaviour.Properties.of().mapColor(...)`，以该版本 MDK 为准 |
| NeoForge 注册 | `RegistryObject` + `create(ForgeRegistries...)` | 1.20.2 起 `DeferredHolder` + `createBlocks`/`createItems` |
| NeoForge 网络 | 1.20.2 起 `CustomPacketPayload` 第一版 | 1.20.4 为 `RegisterPayloadHandlerEvent` + `IPayloadRegistrar` |

1.20.4 → 1.20.5 见第 4、6 节与 [legacy-1.20-api.md](./legacy-1.20-api.md) 第 2 节；主要断点是 Java 21、数据组件、`StreamCodec`、`neoforge.mods.toml`。

### 7.5 1.20.x → 1.21.x

| 项 | 1.20.x | 1.21.x |
|---|---|---|
| 资源定位 | `new ResourceLocation(...)`（1.20.5 起构造器不再公开） | `ResourceLocation.fromNamespaceAndPath(...)` |
| 物品持久化 | 1.20.5 前为 NBT；1.20.5 起为数据组件 | 数据组件 |
| NeoForge 网络 | 1.20.4 之前为旧 API；1.20.5 起为 `RegisterPayloadHandlersEvent` | 同 1.20.5+ |
| Fabric 方块属性 | `FabricBlockSettings.create()` | 1.20.5 起 Yarn 模板出现 `Block.Settings.create()`；按 1.21.x 小版本与模板核对，不要跨小版本混用 |
| Fabric 网络 | 1.20.4 及以前 `PacketByteBuf` | 1.20.5+ `CustomPayload` + `StreamCodec`，1.21 不变 |
| 依赖坐标 | NeoForge 20.x / Fabric loader 0.15 左右 | NeoForge 21.x / 与 1.21.x 匹配的 Fabric API |

`Identifier.of(...)` 是 1.21 起 Yarn 的推荐写法，1.20.x 仍用 `new Identifier(...)`。

## 8. 迁移验收清单

- [ ] `./gradlew clean build` 通过。
- [ ] `./gradlew runData` / `runDatagen` 无报错，生成资源已更新（1.12.2 无此步，手写资源逐项核对路径）。
- [ ] `./gradlew runClient` 启动到主菜单，无本模组相关 ERROR。
- [ ] `./gradlew runServer` 启动到"完成"，证明无客户端类泄漏。
- [ ] 每个网络包在两端都完成注册与收发测试。
- [ ] 语言键、模型路径、战利品表路径与注册 ID 一致。
- [ ] mixin 目标方法在新映射下重新确认。
- [ ] 元数据依赖版本区间覆盖目标加载器版本。
