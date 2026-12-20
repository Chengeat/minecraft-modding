# 版本迁移检查清单

这个文件用于在跨 MC 大版本或跨加载器移植模组时，按固定顺序检查断裂点，避免逐个编译错误地"试错式迁移"。

## 1. 迁移前准备

1. 在分支上操作，保留原版本可构建状态。
2. 记录源版本与目标版本：MC 版本、加载器版本、映射空间、Java 版本。
3. 读 [platform-matrix.md](./platform-matrix.md) 确认目标平台的构建系统要求。
4. 用新版本 MDK / 模板生成一个空工程，对比 `gradle.properties` 与 `build.gradle` 的差异。
5. 列出模组全部 Java 文件与资源文件，逐项标记"可复用 / 需修改 / 需重写"。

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
| 元数据 | `neoforge.mods.toml` / `fabric.mod.json` 字段 | 对比模板增量修改，不要照搬旧文件 |
| 依赖模组 | 每个依赖是否有目标版本构建 | 无目标版本时改为软依赖或条件加载 |

## 3. 映射迁移：Yarn → Mojang

这是最容易产生海量编译错误的迁移，必须一次性全局完成。

| Yarn（Fabric 常用） | Mojang official | 说明 |
|---|---|---|
| `net.minecraft.util.Identifier` | `net.minecraft.resources.ResourceLocation` | 资源定位 |
| `net.minecraft.registry.Registries` | `net.minecraft.core.registries.BuiltInRegistries` | 注册表 |
| `net.minecraft.registry.Registry` | `net.minecraft.core.Registry` | 注册动作 |
| `net.minecraft.world.World` | `net.minecraft.world.level.Level` | 世界 |
| `net.minecraft.server.world.ServerWorld` | `net.minecraft.server.level.ServerLevel` | 服务端世界 |
| `net.minecraft.entity.player.PlayerEntity` | `net.minecraft.world.entity.player.Player` | 玩家 |
| `net.minecraft.server.network.ServerPlayerEntity` | `net.minecraft.server.level.ServerPlayer` | 服务端玩家 |
| `net.minecraft.item.ItemStack` | `net.minecraft.world.item.ItemStack` | 物品栈 |
| `net.minecraft.item.Item.Settings` | `net.minecraft.world.item.Item.Properties` | 物品属性 |
| `net.minecraft.item.ItemGroup` / `ItemGroups` | `net.minecraft.world.item.CreativeModeTab` / `CreativeModeTabs` | 创造模式 |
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
| NeoForge 方块注册 | `DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` | `DeferredRegister.createBlocks(MODID)` | 1.20.x → 1.21+ |
| NeoForge 返回类型 | `RegistryObject<Block>` | `DeferredBlock<Block>` | 1.21+ |
| NeoForge 物品返回类型 | `RegistryObject<Item>` | `DeferredItem<Item>` | 1.21+ |
| 资源定位 | `new ResourceLocation(MODID, path)` | `ResourceLocation.fromNamespaceAndPath(MODID, path)` | 1.20.x → 1.21+ |
| Fabric 注册 | `Registry.register(Registry.BLOCK, ...)` | `Registry.register(Registries.BLOCK, ...)`（Yarn） | 1.19 → 1.21+ |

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

### 5.2 NeoForge 1.21.0 → 1.21.4+

| 旧 API | 新 API |
|---|---|
| `RegisterPayloadHandlerEvent`（单数） | `RegisterPayloadHandlersEvent`（复数） |
| `IPayloadRegistrar` | `PayloadRegistrar` |
| `IPayload` | `CustomPacketPayload` |
| `Payload.create(...)` | `record` + `Type<T>` + `StreamCodec` |

迁移后必须重新验证注册方向（`playToServer` / `playToClient`）与线程调度（`context.enqueueWork`）。

## 6. DataGen API 变更

| 项 | 旧写法 | 新写法 | 版本边界 |
|---|---|---|---|
| NeoForge 事件 | 单一 `GatherDataEvent` | `GatherDataEvent.Client` / `GatherDataEvent.Server` | 1.21.8 附近 |
| 范围判断 | `event.includeClient()` / `includeServer()` | 按子事件区分 | 同上 |
| 配方 provider | `RecipeProvider` + `Consumer<RecipeOutput>` | `RecipeProvider` + `RecipeProvider.Runner` | 1.21+ |
| 配方方法签名 | `buildRecipes(Consumer<...>)` | `buildRecipes(RecipeOutput)` | 1.21.x 内部有变化 |
| Fabric 入口 | `DataGeneratorEntrypoint` | 保持不变 | 1.21+ |
| Gradle 任务 | `runData` | Fabric 为 `runDatagen` | 平台差异 |

迁移后删除旧生成目录，重新运行 DataGen，避免残留文件覆盖新结果。

## 7. Forge 1.20.1 → NeoForge 1.21.x 专项

| 项 | Forge 1.20.1 | NeoForge 1.21.x |
|---|---|---|
| 元数据 | `META-INF/mods.toml` | `neoforge.mods.toml` |
| 依赖版本 | `[47,)` | 对应 NeoForge 版本区间 |
| 游戏总线 | `MinecraftForge.EVENT_BUS` | `NeoForge.EVENT_BUS` |
| mod 总线 | `FMLJavaModLoadingContext.get().getModEventBus()` | 主类构造器注入 `IEventBus` |
| 注册容器 | `DeferredRegister.create(ForgeRegistries.X, MODID)` | `DeferredRegister.createX(MODID)` |
| 返回类型 | `RegistryObject<T>` | `DeferredBlock<T>` / `DeferredItem<T>` |
| 网络 | `SimpleChannel` + `FriendlyByteBuf` | payload 注册制 + `StreamCodec` |
| Java | 17 | 21 |

不要直接复制 Forge 的 `mods.toml` 到 NeoForge 工程；两者字段与依赖声明不同。

## 8. 迁移验收清单

- [ ] `./gradlew clean build` 通过。
- [ ] `./gradlew runData` / `runDatagen` 无报错，生成资源已更新。
- [ ] `./gradlew runClient` 启动到主菜单，无本模组相关 ERROR。
- [ ] `./gradlew runServer` 启动到"完成"，证明无客户端类泄漏。
- [ ] 每个网络包在两端都完成注册与收发测试。
- [ ] 语言键、模型路径、战利品表路径与注册 ID 一致。
- [ ] mixin 目标方法在新映射下重新确认。
- [ ] 元数据依赖版本区间覆盖目标加载器版本。
