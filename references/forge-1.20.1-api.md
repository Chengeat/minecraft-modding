# Forge 1.20.1 API 路径

这个文件用于维护 Forge 1.20.1 模组，并说明它与 NeoForge 的关键差异，避免把 NeoForge 1.21+ 代码误用到 Forge 1.20.1。本文件只覆盖 1.20.1；其他 Forge 版本见 [legacy-1.20-api.md](./legacy-1.20-api.md)（1.20.2–1.20.6）、[legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)、[legacy-1.16.5-api.md](./legacy-1.16.5-api.md)、[forge-1.12.2-api.md](./forge-1.12.2-api.md)。

## 1. 与 NeoForge 的关键差异

| 项 | Forge 1.20.1 | NeoForge 1.21+ |
|---|---|---|
| 元数据文件 | `META-INF/mods.toml` | `neoforge.mods.toml` |
| 加载器版本 | `[47,)` | `[4,)`（加载器） + `[21,)`（依赖） |
| 游戏总线 | `MinecraftForge.EVENT_BUS` | `NeoForge.EVENT_BUS` |
| mod 总线 | `FMLJavaModLoadingContext.get().getModEventBus()` | 主类构造器注入 `IEventBus` |
| 方块注册 | `DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` | `DeferredRegister.createBlocks(MODID)` |
| 物品注册 | `DeferredRegister.create(ForgeRegistries.ITEMS, MODID)` | `DeferredRegister.createItems(MODID)` |
| 返回类型 | `RegistryObject<T>` | `DeferredBlock<T>` / `DeferredItem<T>` |
| 资源定位 | `new ResourceLocation(MODID, path)` | `ResourceLocation.fromNamespaceAndPath(MODID, path)` |
| 网络 | `SimpleChannel` + `FriendlyByteBuf` | payload 注册制 + `StreamCodec` |
| Java | 17 | 21 |
| 注解 | `@Mod.EventBusSubscriber` | `@EventBusSubscriber` |

**最高频错误**：把 NeoForge 的 `DeferredRegister.createBlocks(...)` 或 `ResourceLocation.fromNamespaceAndPath(...)` 复制进 Forge 1.20.1 工程，编译期直接报错。

## 2. 模组入口

```java
package com.example.mymod;

import com.example.mymod.blocks.ModBlocks;
import com.example.mymod.items.ModItems;
import net.minecraftforge.common.MinecraftForge;
import net.minecraftforge.eventbus.api.IEventBus;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.javafmlmod.FMLJavaModLoadingContext;

@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod() {
        IEventBus modEventBus = FMLJavaModLoadingContext.get().getModEventBus();
        ModBlocks.BLOCKS.register(modEventBus);
        ModItems.ITEMS.register(modEventBus);
        MinecraftForge.EVENT_BUS.register(GameEvents.class);
    }
}
```

## 3. 注册

```java
package com.example.mymod.blocks;

import com.example.mymod.MyMod;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockBehaviour;
import net.minecraftforge.registries.DeferredRegister;
import net.minecraftforge.registries.ForgeRegistries;
import net.minecraftforge.registries.RegistryObject;

public final class ModBlocks {
    private ModBlocks() {}

    public static final DeferredRegister<Block> BLOCKS =
        DeferredRegister.create(ForgeRegistries.BLOCKS, MyMod.MODID);

    public static final RegistryObject<Block> EXAMPLE_BLOCK = BLOCKS.register(
        "example_block",
        () -> new Block(BlockBehaviour.Properties.of()
            .strength(2.0F)
            .requiresCorrectToolForDrops())
    );
}
```

物品注册同理：`DeferredRegister<Item> ITEMS = DeferredRegister.create(ForgeRegistries.ITEMS, MODID)`，返回 `RegistryObject<BlockItem>`，用 `new BlockItem(ModBlocks.EXAMPLE_BLOCK.get(), new Item.Properties())` 构造。

注意 `DeferredRegister<Block>` 的泛型写法与 NeoForge 的 `DeferredRegister.Blocks` 不同；Forge 1.20.1 的 `DeferredRegister.Blocks` 虽存在，但返回类型仍是 `RegistryObject<Block>`。

## 4. 事件

```java
@Mod.EventBusSubscriber(modid = MyMod.MODID)
public final class GameEvents {
    @SubscribeEvent
    public static void onBlockBreak(BlockEvent.BreakEvent event) {
        // 游戏总线事件
    }
}

@Mod.EventBusSubscriber(modid = MyMod.MODID, bus = Mod.EventBusSubscriber.Bus.MOD)
public final class ModBusEvents {
    @SubscribeEvent
    public static void onCommonSetup(FMLCommonSetupEvent event) {
        // mod 总线事件
    }
}
```

客户端订阅必须加 `value = Dist.CLIENT`。

## 5. `mods.toml`

路径：`src/main/resources/META-INF/mods.toml`

```toml
modLoader = "javafml"
loaderVersion = "[47,)"
license = "All Rights Reserved"
issueTrackerURL = "https://example.com/issues"

[[mods]]
modId = "example_mod"
version = "1.0.0"
displayName = "Example Mod"
authors = "Example Author"
description = '''An example Forge 1.20.1 mod.'''

[[dependencies.example_mod]]
modId = "forge"
mandatory = true
versionRange = "[47,)"
ordering = "NONE"
side = "BOTH"

[[dependencies.example_mod]]
modId = "minecraft"
mandatory = true
versionRange = "[1.20.1,1.21)"
ordering = "NONE"
side = "BOTH"
```

`[[dependencies.example_mod]]` 的键必须与 `modId` 完全一致；依赖 `forge` 而不是 `neoforge`。

## 6. 网络：`SimpleChannel`

```java
package com.example.mymod.networking;

// imports: net.minecraftforge.network.*, net.minecraft.network.FriendlyByteBuf,
//          net.minecraft.resources.ResourceLocation, java.util.function.Supplier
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
            .consumerMainThread(MyMessage::handle)
            .add();
    }

    public record MyMessage(int value) {
        public static void encode(MyMessage message, FriendlyByteBuf buffer) {
            buffer.writeInt(message.value);
        }

        public static MyMessage decode(FriendlyByteBuf buffer) {
            return new MyMessage(buffer.readInt());
        }

        public static void handle(MyMessage message, Supplier<NetworkEvent.Context> supplier) {
            NetworkEvent.Context context = supplier.get();
            context.enqueueWork(() -> {
                // 主线程：校验 message.value() 后处理
            });
            context.setPacketHandled(true);
        }
    }
}
```

在 `FMLCommonSetupEvent` 中调用 `MyModNetwork.register()`。发送用 `CHANNEL.sendToServer(msg)` 或 `CHANNEL.send(PacketDistributor.PLAYER.with(() -> player), msg)`。使用 `FriendlyByteBuf`、唯一消息 ID、`new ResourceLocation(...)`；不要复制 1.21 的 `StreamCodec` 写法。

## 7. DataGen

使用 `GatherDataEvent`（mod 总线），用 `@Mod.EventBusSubscriber(bus = MOD)` 订阅，在 `gatherData(GatherDataEvent event)` 中调用 `generator.addProvider(event.includeClient(), ...)` 与 `event.includeServer(), ...`。运行任务 `./gradlew runData`。`RecipeProvider` 签名与 1.21+ 不同，不要复制 1.21 代码；provider 清单见 [datagen-and-assets.md](./datagen-and-assets.md)。

## 8. 迁移到 NeoForge 的最小改动顺序

① Java 升到 21 并替换构建插件；② `META-INF/mods.toml` → `neoforge.mods.toml`；③ `DeferredRegister.create(...)` → `createBlocks` / `createItems`，`RegistryObject<T>` → `DeferredBlock<T>` / `DeferredItem<T>`；④ 入口构造器注入 `IEventBus`；⑤ `@Mod.EventBusSubscriber` → `@EventBusSubscriber`；⑥ `SimpleChannel` → payload 注册制；⑦ `new ResourceLocation(...)` → `fromNamespaceAndPath(...)`；⑧ 重跑 DataGen 验证资源。

完整清单见 [version-migration.md](./version-migration.md)。
