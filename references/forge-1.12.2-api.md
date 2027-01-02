# Forge 1.12.2 API 路径

这个文件用于 `minecraft_version = 1.12.2` 的 Forge 项目。1.12.2 与 1.13+ 是完全不同的体系：扁平化之后的命名注册表、`data/` 数据包布局、JSON 语言文件、DataGen 在这里都不存在。1.16.5 见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md)。

## 1. 版本、Java 与工具链

| 项 | 值 |
|---|---|
| 最终 Forge 版本 | 14.23.5.2859（1.12.2 线的终点版本；不要用更早的旧构建） |
| Java | 8（class file 52）。没有 `record`、`var`、文本块、`List.of` |
| 构建 | ForgeGradle 2.3 或 3.x，Gradle 4.x–5.x；任务仍是 `runClient` / `runServer` / `build` |
| 映射 | MCP snapshot 或 `stable_39` 等，**没有** Mojang official；方法名随 snapshot 不同（例如 `setTranslationKey` 在旧 snapshot 叫 `setUnlocalizedName`） |
| 元数据 | `src/main/resources/mcmod.info`（JSON 数组），**不是** `mods.toml` |
| 入口 | `@Mod` 主类 + `@Mod.EventHandler` 生命周期方法；`@Mod.Instance` 注入实例 |
| 侧别注解 | `@SideOnly(Side.CLIENT)`（`net.minecraftforge.fml.relauncher`），**不是** `Dist` / `@OnlyIn` |
| mixin | 标准 Forge 1.12.2 不带 Mixin；项目已有 MixinBootstrap / SpongeForge 配置才继续用，新代码不要引入 |

`build.gradle` 指纹：

```groovy
minecraft {
    version = "1.12.2-14.23.5.2859"
    runDir = "run"
    mappings = "stable_39"
}
```

## 2. 入口与 `mcmod.info`

```java
package com.example.examplemod;

import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.common.event.FMLInitializationEvent;
import net.minecraftforge.fml.common.event.FMLPreInitializationEvent;
import net.minecraftforge.fml.common.event.FMLServerStartingEvent;

@Mod(modid = MyMod.MODID, name = MyMod.NAME, version = MyMod.VERSION,
     acceptedMinecraftVersions = "[1.12,1.13)")
public class MyMod {
    public static final String MODID = "example_mod";
    public static final String NAME = "Example Mod";
    public static final String VERSION = "1.0.0";

    @Mod.Instance(MyMod.MODID)
    public static MyMod instance;

    @Mod.EventHandler
    public void preInit(FMLPreInitializationEvent event) {
        // 读配置、创建 Configuration、初始化网络通道
    }

    @Mod.EventHandler
    public void init(FMLInitializationEvent event) {
        // 配方、世界生成、OreDictionary 注册
    }

    @Mod.EventHandler
    public void serverStarting(FMLServerStartingEvent event) {
        // event.registerServerCommand(...)
    }
}
```

```json
[
  {
    "modid": "example_mod",
    "name": "Example Mod",
    "description": "An example Forge 1.12.2 mod.",
    "version": "1.0.0",
    "mcversion": "1.12.2",
    "authorList": ["Example Author"],
    "credits": "",
    "logoFile": "",
    "screenshots": [],
    "dependencies": []
  }
]
```

`@Mod` 的注解键是 `modid`（全小写），不是 `modId`；`mcmod.info` 里的键也是 `modid`、`mcversion`。Gradle 的 `processResources` 若用 `expand` 替换版本号，确保 `mcmod.info` 中的 `${version}` 这类占位符在构建时被替换，否则模组列表显示原始占位符。

## 3. 注册：`RegistryEvent.Register` + `setRegistryName`

1.12.2 没有 `DeferredRegister`，`GameRegistry.register` 已废弃；标准写法是 `RegistryEvent.Register`：

```java
package com.example.examplemod;

import net.minecraft.block.Block;
import net.minecraft.block.material.Material;
import net.minecraft.creativetab.CreativeTabs;
import net.minecraft.item.Item;
import net.minecraft.item.ItemBlock;
import net.minecraftforge.event.RegistryEvent;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.common.eventhandler.SubscribeEvent;
import net.minecraftforge.registries.IForgeRegistry;

@Mod.EventBusSubscriber(modid = MyMod.MODID)
public final class ModBlocks {
    public static final Block EXAMPLE_BLOCK = new Block(Material.ROCK)
        .setRegistryName(MyMod.MODID, "example_block")
        .setTranslationKey(MyMod.MODID + ".example_block")   // 旧 snapshot 为 setUnlocalizedName
        .setCreativeTab(CreativeTabs.BUILDING_BLOCKS)
        .setHardness(2.0F)
        .setResistance(3.0F)
        .setHarvestLevel("pickaxe", 1);

    @SubscribeEvent
    public static void registerBlocks(RegistryEvent.Register<Block> event) {
        event.getRegistry().register(EXAMPLE_BLOCK);
    }

    @SubscribeEvent
    public static void registerItems(RegistryEvent.Register<Item> event) {
        event.getRegistry().register(
            new ItemBlock(EXAMPLE_BLOCK).setRegistryName(EXAMPLE_BLOCK.getRegistryName()));
    }
}
```

普通物品：

```java
public static final Item EXAMPLE_ITEM = new Item()
    .setRegistryName(MyMod.MODID, "example_item")
    .setTranslationKey(MyMod.MODID + ".example_item")
    .setCreativeTab(CreativeTabs.MISC);
```

- `@SubscribeEvent` 在 1.12.2 来自 `net.minecraftforge.fml.common.eventhandler.SubscribeEvent`（1.13+ 才是 `net.minecraftforge.eventbus.api.SubscribeEvent`）。
- `RegistryEvent.Register<Block>` 总在 `RegistryEvent.Register<Item>` 之前触发，所以方块物品可以直接引用已构造的方块实例。
- 也可以用 `@ObjectHolder(MyMod.MODID)` 静态字段自动注入已注册对象，但字段类型必须与注册表类型匹配、字段名必须等于注册路径。
- 自定义注册表用 `RegistryEvent.NewRegistry` + `RegistryBuilder`，值类型实现 `IForgeRegistryEntry.Impl`；实际项目中很少需要。
- `Item` / `Block` 的注册名只能设置一次，重复 `setRegistryName` 会抛异常。

## 4. 事件与命令

- 游戏事件总线是 `MinecraftForge.EVENT_BUS`，在 `preInit` 中 `MinecraftForge.EVENT_BUS.register(new MyEventHandler())` 或用 `@Mod.EventBusSubscriber(modid = MODID)` 标注静态处理器类。
- 常用事件：`PlayerInteractEvent.RightClickBlock`、`BlockEvent.BreakEvent`、`TickEvent.PlayerTickEvent`；用 `@SubscribeEvent` 订阅。
- 命令：实现 `ICommand`（通常继承 `CommandBase`），在 `FMLServerStartingEvent` 里 `event.registerServerCommand(new MyCommand())`。
- 配置：`new Configuration(event.getSuggestedConfigurationFile())` + `@Config` 类，或手写 `Configuration` 读写；文件在 `config/<modid>.cfg`。

## 5. 网络：`SimpleNetworkWrapper` + `IMessage`

```java
package com.example.examplemod.network;

import net.minecraftforge.fml.common.network.NetworkRegistry;
import net.minecraftforge.fml.common.network.simpleimpl.SimpleNetworkWrapper;
import net.minecraftforge.fml.relauncher.Side;

public final class MyModNetwork {
    public static final SimpleNetworkWrapper CHANNEL =
        NetworkRegistry.INSTANCE.newSimpleChannel(MyMod.MODID);

    private MyModNetwork() {}

    public static void registerMessages() {
        CHANNEL.registerMessage(PacketExample.Handler.class, PacketExample.class, 0, Side.SERVER);
    }
}
```

```java
package com.example.examplemod.network;

import io.netty.buffer.ByteBuf;
import net.minecraftforge.fml.common.network.simpleimpl.IMessage;
import net.minecraftforge.fml.common.network.simpleimpl.IMessageHandler;
import net.minecraftforge.fml.common.network.simpleimpl.MessageContext;

public class PacketExample implements IMessage {
    private int value;

    public PacketExample() {}                 // 反序列化必须有无参构造

    public PacketExample(int value) {
        this.value = value;
    }

    @Override
    public void fromBytes(ByteBuf buf) {
        value = buf.readInt();
    }

    @Override
    public void toBytes(ByteBuf buf) {
        buf.writeInt(value);
    }

    public static class Handler implements IMessageHandler<PacketExample, IMessage> {
        @Override
        public IMessage onMessage(PacketExample message, MessageContext ctx) {
            // 1.12.2 的回调同样不在主线程，必须调度回主线程
            ctx.getServerHandler().player.getServer().addScheduledTask(() -> {
                // 服务端主线程：校验 message.value 后再修改世界
            });
            return null;
        }
    }
}
```

- 发送：`MyModNetwork.CHANNEL.sendToServer(new PacketExample(1))`、`sendToAll(...)`、`sendTo(...)`。
- 每个包注册一个唯一的 `discriminator`（上例的 `0`），并声明处理侧 `Side.SERVER` / `Side.CLIENT`；处理客户端包时用 `Minecraft.getMinecraft().addScheduledTask(...)` 回客户端主线程。
- 1.12.2 **没有** `SimpleChannel`、没有 payload 注册、没有 `PacketBuffer` 之外的缓冲类型意识（直接就是 Netty `ByteBuf`）。不要复制 1.16.5 的 `SimpleChannel` 写法。

## 6. 资源布局（与 1.13+ 不同）

| 资源 | 1.12.2 路径（相对 `src/main/resources`） | 备注 |
|---|---|---|
| 方块状态 | `assets/<modid>/blockstates/<name>.json` | 内容 `{ "variants": { "normal": { "model": "<modid>:block/<name>" } } }` |
| 方块模型 | `assets/<modid>/models/block/<name>.json` | `{ "parent": "block/cube_all", "textures": { "all": "<modid>:blocks/<name>" } }` |
| 物品模型 | `assets/<modid>/models/item/<name>.json` | `{ "parent": "<modid>:block/<name>" }`，或 `item/generated` + `layer0` |
| 方块纹理 | `assets/<modid>/textures/blocks/<name>.png` | 目录是复数 `blocks`（1.13+ 改为 `block`） |
| 物品纹理 | `assets/<modid>/textures/items/<name>.png` | 目录是复数 `items`（1.13+ 改为 `item`） |
| 语言 | `assets/<modid>/lang/en_us.lang` | `tile.<modid>.<name>.name=Example Block`、`item.<modid>.<name>.name=Example Item`；不是 JSON |
| 配方 | `assets/<modid>/recipes/<name>.json` | 在 `assets/` 下，**不是** `data/<modid>/recipes/` |
| 战利品表 | `assets/<modid>/loot_tables/blocks/<name>.json` | 在 `assets/` 下，**不是** `data/` |
| 标签 | 无 | 没有 tags 系统；用 `OreDictionary.registerOre(...)` 表达矿辞 |
| `pack.mcmeta` | 非必需 | 模组元数据靠 `mcmod.info`；资源包/数据包才用 `pack.mcmeta` |

- 语言键由 `setTranslationKey(...)` 决定：方块是 `tile.<key>.name`，物品是 `item.<key>.name`。`en_us.lang` 中不要写 `block.` / `item.` 前缀（那是 1.13+ 的 JSON 语言键）。
- 物品模型通常按 `models/item/<registryPath>.json` 自动找到；需要变体或非默认名时，在客户端订阅 `ModelRegistryEvent` 调用 `ModelLoader.setCustomModelResourceLocation(item, 0, new ModelResourceLocation(item.getRegistryName(), "inventory"))`，该事件处理器必须只加载在客户端（`@SideOnly(Side.CLIENT)` 或 `@Mod.EventBusSubscriber(value = Side.CLIENT)` 配合现有模板）。
- 资源路径与注册名必须全小写、下划线分隔；Forge 1.12.2 会拒绝大写路径。

## 7. 没有 DataGen

1.12.2 **没有** `GatherDataEvent`、`DataGenerator`、`runData`。blockstate、模型、语言、配方、战利品表都手写 JSON/.lang，并按上表路径放置。手写时逐项核对注册名与路径一致；发现路径错误先改路径，不要靠反复重启试。

## 8. 1.12.2 → 1.16.5 的主要断裂点

| 项 | 1.12.2 | 1.16.5 |
|---|---|---|
| Java | 8 | 8（1.17 起 16，1.18 起 17） |
| 元数据 | `mcmod.info` + `@Mod(modid=...)` | `META-INF/mods.toml` + `@Mod(MODID)` |
| 注册 | `RegistryEvent.Register` + `setRegistryName` | `DeferredRegister.create(...)` + `RegistryObject` |
| 生命周期 | `@Mod.EventHandler` 的 `preInit` / `init` / `serverStarting` | `FMLCommonSetupEvent`、`FMLClientSetupEvent`、`FMLServerStartingEvent` 等事件 |
| 网络 | `SimpleNetworkWrapper` + `IMessage` + `ByteBuf` | `SimpleChannel` + `PacketBuffer`（1.16.5 口径） |
| 订阅注解包 | `net.minecraftforge.fml.common.eventhandler.SubscribeEvent` | `net.minecraftforge.eventbus.api.SubscribeEvent` |
| 侧别 | `@SideOnly(Side.CLIENT)` + `@SidedProxy` | `Dist` / `@OnlyIn(Dist.CLIENT)`（`@SideOnly` 已移除） |
| 语言 | `lang/en_us.lang`（`key=value`） | `lang/en_us.json` |
| 配方 / 战利品表 | `assets/<modid>/recipes`、`assets/<modid>/loot_tables` | `data/<modid>/recipes`、`data/<modid>/loot_tables` |
| 纹理目录 | `textures/blocks`、`textures/items` | `textures/block`、`textures/item` |
| 矿辞 | `OreDictionary` | 标签（`data/minecraft/tags/...`） |
| DataGen | 无 | 有（`GatherDataEvent`） |

完整迁移顺序见 [version-migration.md](./version-migration.md) 第 7.1 节。

## 9. 常见错误

| 写法 | 出错原因 | 修复 |
|---|---|---|
| `META-INF/mods.toml` | 1.12.2 不识别 | 改 `mcmod.info` + `@Mod` |
| `DeferredRegister` / `RegistryObject` / `@SubscribeEvent`（eventbus 包） | 1.13+ 才有 | 改 `RegistryEvent.Register` + `net.minecraftforge.fml.common.eventhandler.SubscribeEvent` |
| `new Item.Properties()` / `BlockBehaviour.Properties` | 1.13+ 才有 | 1.12.2 用 `new Block(Material.X)` 的链式 setter |
| `SetRegistryName` 写成大写或传 `ResourceLocation` 以外的对象 | 注册失败 | `setRegistryName(MODID, path)`，路径全小写 |
| `lang/en_us.json` 或 `block.example_mod.x` 键 | 1.13+ 格式 | 改 `en_us.lang` + `tile.example_mod.example_block.name` |
| 配方/战利品表放在 `data/` 下 | 1.12.2 不读取 | 移到 `assets/<modid>/` 下 |
| 纹理放在 `textures/block/`（单数） | 1.12.2 只找 `textures/blocks/` | 改复数目录 |
| `@SideOnly` 换成 `@OnlyIn` / `Dist` | 1.12.2 没有 | 保留 `@SideOnly(Side.CLIENT)`，客户端逻辑放代理或 `@Mod.EventBusSubscriber(value = Side.CLIENT)` |
| 在 1.12.2 写 `record`、`var`、`List.of` | Java 8 不支持 | 改普通类、显式类型、`Arrays.asList` |
| 直接套 1.16.5 的 `SimpleChannel` / `PacketBuffer` | 1.13+ 才有 | 改 `SimpleNetworkWrapper` / `IMessage` / `ByteBuf` |
