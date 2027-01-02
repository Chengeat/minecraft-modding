# 1.16.5 API 路径（Forge 36.2.x 与 Fabric）

这个文件用于 `minecraft_version = 1.16.5` 的项目。1.12.2 见 [forge-1.12.2-api.md](./forge-1.12.2-api.md)；1.18+ 见 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)；1.20+ 见 [legacy-1.20-api.md](./legacy-1.20-api.md)。

## 1. 版本、Java 与元数据

| 加载器 | MC 版本 | 加载器版本 | Java | 构建 / 映射 | 元数据文件（相对 `src/main/resources`） |
|---|---|---|---|---|---|
| Forge | 1.16.5 | 36.2.x（推荐 36.2.34 / 最新 36.2.42） | 8 | ForgeGradle 4 或 5；Mojang official（1.16.5 起支持）或 MCP snapshot | `META-INF/mods.toml` |
| Fabric | 1.16.5 | loader 0.12–0.14 + Loom 0.10–0.12 | 8 | Fabric Loom，Yarn | `fabric.mod.json` |

1.16.5 是最后一个 Java 8 版本：1.17 需要 Java 16，1.18 起需要 Java 17。Java 8 没有 `record`、`var`（局部变量类型推断）、文本块、`List.of` / `Map.of` / `Set.of`，这些都会编译失败。

Forge 1.16.5 工程要特别先看 `build.gradle` 的 `mappings`：用官方映射时是 `AbstractBlock.Properties` / `CompoundTag`，用 MCP snapshot 时同名类可能叫 `Block.Properties` 风格或 `CompoundNBT`。先确认映射，再决定类名。

## 2. 与 1.17+ 的名称差异（最容易踩）

| 项 | 1.16.5 | 1.17+ |
|---|---|---|
| 方块属性 | `AbstractBlock.Properties.of(Material.X)` | `BlockBehaviour.Properties.of(...)` |
| 方块类所在包 | `net.minecraft.block.*` | `net.minecraft.world.level.block.*` |
| 材质 / 物品 / 世界所在包 | `net.minecraft.block.material.*`、`net.minecraft.item.*`、`net.minecraft.world.World` | `net.minecraft.world.level.material.*`、`net.minecraft.world.item.*`、`net.minecraft.world.level.Level` |
| 网络缓冲区 | `PacketBuffer` | `FriendlyByteBuf` |
| 物品组 | `ItemGroup.TAB_*` | 1.19.2 及以前仍是 `ItemGroup.TAB_*`；1.19.3 起是注册表 + `CreativeModeTab` |
| NBT 类 | 按映射：official 为 `CompoundTag`，MCP snapshot 为 `CompoundNBT` / `ListNBT` | official 固定为 `CompoundTag` |
| Java | 8 | 1.17 = 16，1.18+ = 17 |

`net.minecraft.block`、`net.minecraft.item` 等包在 1.17 整体搬到 `net.minecraft.world.level.*` / `net.minecraft.world.item.*`，类名也有重命名（`PaneBlock` → `IronBarsBlock`、`MatrixStack` → `PoseStack`、`IVertexBuilder` → `VertexConsumer` 等）。迁移时逐类查，不要批量字符串替换。

## 3. Forge 1.16.5

### 3.1 入口

```java
@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod() {
        IEventBus modBus = FMLJavaModLoadingContext.get().getModEventBus();
        ModBlocks.BLOCKS.register(modBus);
        ModItems.ITEMS.register(modBus);
    }
}
```

### 3.2 元数据 `META-INF/mods.toml`

```toml
modLoader = "javafml"
loaderVersion = "[36,)"
license = "All Rights Reserved"

[[mods]]
modId = "example_mod"
version = "1.0.0"
displayName = "Example Mod"
description = '''Example Forge 1.16.5 mod.'''

[[dependencies.example_mod]]
modId = "forge"
mandatory = true
versionRange = "[36,)"
ordering = "NONE"
side = "BOTH"

[[dependencies.example_mod]]
modId = "minecraft"
mandatory = true
versionRange = "[1.16.5,1.17)"
ordering = "NONE"
side = "BOTH"
```

### 3.3 注册

```java
public final class ModBlocks {
    public static final DeferredRegister<Block> BLOCKS =
        DeferredRegister.create(ForgeRegistries.BLOCKS, MyMod.MODID);

    public static final RegistryObject<Block> EXAMPLE_BLOCK = BLOCKS.register(
        "example_block",
        () -> new Block(AbstractBlock.Properties.of(Material.STONE)
            .strength(2.0F)
            .requiresCorrectToolForDrops())
    );
}

public final class ModItems {
    public static final DeferredRegister<Item> ITEMS =
        DeferredRegister.create(ForgeRegistries.ITEMS, MyMod.MODID);

    public static final RegistryObject<BlockItem> EXAMPLE_BLOCK_ITEM = ITEMS.register(
        "example_block",
        () -> new BlockItem(ModBlocks.EXAMPLE_BLOCK.get(),
            new Item.Properties().tab(ItemGroup.TAB_MISC))
    );
}
```

`DeferredRegister.create(ForgeRegistries.X, MODID)` + `RegistryObject<T>` 是 1.13–1.20.6 Forge 的统一写法；`createBlocks` / `createItems` / `DeferredBlock` 是 NeoForge 1.20.2+ 才有的，1.16.5 不存在。

### 3.4 事件

```java
@Mod.EventBusSubscriber(modid = MyMod.MODID)
public final class GameEvents {
    @SubscribeEvent
    public static void onBlockBreak(BlockEvent.BreakEvent event) {
        // 游戏总线事件：MinecraftForge.EVENT_BUS
    }
}
```

mod 总线事件用 `@Mod.EventBusSubscriber(modid = MyMod.MODID, bus = Mod.EventBusSubscriber.Bus.MOD)`（如 `FMLCommonSetupEvent`、`GatherDataEvent`）。`net.minecraftforge.fml.common.Mod.EventBusSubscriber` 与 `net.minecraftforge.eventbus.api.SubscribeEvent` 是这一代的包路径。

### 3.5 网络（`SimpleChannel` + `PacketBuffer`）

```java
public final class MyModNetwork {
    private static final String PROTOCOL = "1";

    public static final SimpleChannel CHANNEL = NetworkRegistry.newSimpleChannel(
        new ResourceLocation(MyMod.MODID, "main_channel"),
        () -> PROTOCOL, PROTOCOL::equals, PROTOCOL::equals
    );

    private static int messageId = 0;

    private MyModNetwork() {}

    public static void register() {
        CHANNEL.messageBuilder(MyMessage.class, messageId++)
            .encoder(MyMessage::encode)
            .decoder(MyMessage::decode)
            .consumer(MyMessage::handle)
            .add();
    }
}
```

```java
public final class MyMessage {
    private final int value;

    public MyMessage(int value) {
        this.value = value;
    }

    public int value() {
        return value;
    }

    // 网络线程：只读缓冲区，不碰世界
    public static void encode(MyMessage message, PacketBuffer buffer) {
        buffer.writeInt(message.value);
    }

    public static MyMessage decode(PacketBuffer buffer) {
        return new MyMessage(buffer.readInt());
    }

    // 回调默认在网络线程，必须 enqueueWork 回主线程并标记已处理
    public static void handle(MyMessage message, Supplier<NetworkEvent.Context> supplier) {
        NetworkEvent.Context context = supplier.get();
        context.enqueueWork(() -> {
            // 主线程：校验 message.value() 后再修改世界
        });
        context.setPacketHandled(true);
    }
}
```

要点：消息类必须是 Java 8 普通类（不能写 `record`）；缓冲区类型是 `net.minecraft.network.PacketBuffer`；接收回调在网络线程执行，必须用 `context.enqueueWork(...)` 回到主线程，并调用 `context.setPacketHandled(true)`；在 `FMLCommonSetupEvent` 中调用 `MyModNetwork.register()`。`FriendlyByteBuf` 是 1.17 才改的名字。

## 4. Fabric 1.16.5（Yarn）

```java
public final class ModBlocks {
    public static final Block EXAMPLE_BLOCK = Registry.register(
        Registry.BLOCK,
        new Identifier(MyMod.MODID, "example_block"),
        new Block(FabricBlockSettings.of(Material.STONE).strength(2.0F))
    );

    public static void initialize() {}
}

public final class ModItems {
    public static final Item EXAMPLE_BLOCK_ITEM = Registry.register(
        Registry.ITEM,
        new Identifier(MyMod.MODID, "example_block"),
        new BlockItem(ModBlocks.EXAMPLE_BLOCK, new Item.Settings().group(ItemGroup.MISC))
    );

    public static final ItemGroup EXAMPLE_GROUP = FabricItemGroupBuilder.build(
        new Identifier(MyMod.MODID, "example"),
        () -> new ItemStack(EXAMPLE_BLOCK_ITEM)
    );

    public static void initialize() {}
}
```

网络与 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md) 第 4 节同形：`ServerPlayNetworking.registerGlobalReceiver(new Identifier(...), (server, player, handler, buf, responseSender) -> ...)`、`PacketByteBuf`、`ClientPlayNetworking.send(identifier, buf)`。区别只是这一代 Yarn 的名字（`World`、`PlayerEntity`、`Item.Settings`）与 1.18/1.19 相同，API 细节按 1.16.5 的 Yarn 映射核对。

## 5. 资源与 DataGen

- 资源目录已经是 1.13+ 布局：`assets/<modid>/...` 与 `data/<modid>/recipes/`、`data/<modid>/loot_tables/`、`data/minecraft/tags/...`；语言是 JSON（`assets/<modid>/lang/en_us.json`）。与 1.12.2 的 `assets/.../recipes/`、`lang/en_us.lang` 不同。
- Forge 1.16.5 有 DataGen：`GatherDataEvent`（mod 总线）、`DataGenerator`、`generator.addProvider(true, provider)`、`./gradlew runData`。Provider 构造器吃 `DataGenerator`：`LanguageProvider(DataGenerator, modid, "en_us")`、`BlockStateProvider(DataGenerator, modid, ExistingFileHelper)`、`ItemModelProvider(DataGenerator, modid, ExistingFileHelper)`、`RecipeProvider(DataGenerator)`。`PackOutput` / `RecipeProvider.Runner` 是更晚的 API，不要复制。
- Fabric 1.16.5 多数项目手写 JSON；项目若在 `fabric.mod.json` 声明了 `fabric-datagen` entrypoint 再按该版本 `DataGeneratorEntrypoint` 签名使用，不要照搬 1.21 模板。

## 6. 常见错误

| 写法 | 出错原因 | 修复 |
|---|---|---|
| `BlockBehaviour.Properties` / `net.minecraft.world.level.block.*` | 1.17+ 才有 | 改 `AbstractBlock.Properties` / `net.minecraft.block.*` |
| `FriendlyByteBuf` | 1.17+ 才有 | 改 `PacketBuffer` |
| `DeferredRegister.createBlocks` / `DeferredBlock` / `DeferredHolder` | NeoForge 1.20.2+ 才有 | 改 `DeferredRegister.create(ForgeRegistries.X, MODID)` + `RegistryObject<T>` |
| `Item.Properties().tab(ItemGroup.TAB_MISC)` | 在 1.16.5 正确 | 不要把这个写法带进 1.19.3+（已移除） |
| `@SideOnly(Side.CLIENT)` | 1.12.2 的写法 | 1.16.5 用 `Dist` / `@OnlyIn(Dist.CLIENT)` / `@Environment(EnvType.CLIENT)` |
| `RegistryEvent.Register` / `@ObjectHolder` / `mcmod.info` | 1.12.2 的写法 | 1.16.5 用 `DeferredRegister` + `mods.toml` |
| `record` / `var` / `List.of(...)` | Java 8 不支持 | 改普通类、显式类型、`Arrays.asList` / `Collections.unmodifiableList` |
