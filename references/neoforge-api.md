# NeoForge API 要点

这个文件用于平台为 NeoForge 时，提供入口、注册、双事件总线、元数据、DataGen 与网络 payload 的可运行骨架；适用版本为 1.20.5+（含 1.21.1–1.21.8）与 26.x。1.20.2–1.20.4 的旧形态（`META-INF/mods.toml`、`RegisterPayloadHandlerEvent`）见 [legacy-1.20-api.md](./legacy-1.20-api.md)；1.20.1 及更早见 platform-matrix 的路由表。

## 1. 模组入口 `@Mod`

```java
package com.example.mymod;

import com.example.mymod.blocks.ModBlocks;
import com.example.mymod.items.ModItems;
import net.neoforged.bus.api.IEventBus;
import net.neoforged.fml.common.Mod;

@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod(IEventBus modEventBus) {
        ModBlocks.BLOCKS.register(modEventBus);
        ModItems.ITEMS.register(modEventBus);
    }
}
```

构造器注入 `IEventBus` 自 NeoForge 20.2 起成为推荐写法（含 1.21.x）。旧教程中的 `FMLJavaModLoadingContext.get().getModEventBus()` 是 Forge 与 NeoForge 20.1 的写法，不要照搬。

## 2. `DeferredRegister` 注册

```java
package com.example.mymod.blocks;

import com.example.mymod.MyMod;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockBehaviour;
import net.neoforged.neoforge.registries.DeferredBlock;
import net.neoforged.neoforge.registries.DeferredRegister;

public final class ModBlocks {
    private ModBlocks() {}

    public static final DeferredRegister.Blocks BLOCKS =
        DeferredRegister.createBlocks(MyMod.MODID);

    public static final DeferredBlock<Block> EXAMPLE_BLOCK = BLOCKS.register(
        "example_block",
        () -> new Block(BlockBehaviour.Properties.of()
            .strength(2.0F)
            .requiresCorrectToolForDrops())
    );
}
```

```java
package com.example.mymod.items;

import com.example.mymod.MyMod;
import com.example.mymod.blocks.ModBlocks;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.Item;
import net.neoforged.neoforge.registries.DeferredItem;
import net.neoforged.neoforge.registries.DeferredRegister;

public final class ModItems {
    private ModItems() {}

    public static final DeferredRegister.Items ITEMS =
        DeferredRegister.createItems(MyMod.MODID);

    public static final DeferredItem<BlockItem> EXAMPLE_BLOCK_ITEM = ITEMS.register(
        "example_block",
        () -> new BlockItem(ModBlocks.EXAMPLE_BLOCK.get(), new Item.Properties())
    );
}
```

## 3. 两条事件总线

| 总线 | 获取方式 | 典型事件 |
|---|---|---|
| mod 总线 | 主类构造器的 `IEventBus` 参数 | `RegisterPayloadHandlersEvent`、`GatherDataEvent`、`BuildCreativeModeTabContentsEvent`、`EntityRenderersEvent` |
| 游戏总线 | `NeoForge.EVENT_BUS` | `BlockEvent.BreakEvent`、`PlayerEvent`、`LivingEvent`、`TickEvent`、`RenderGameOverlayEvent` |

```java
@EventBusSubscriber(modid = MyMod.MODID, bus = EventBusSubscriber.Bus.MOD)
public final class ModBusEvents {
    @SubscribeEvent
    public static void registerPayloads(RegisterPayloadHandlersEvent event) {
        // payload 注册
    }
}

@EventBusSubscriber(modid = MyMod.MODID, bus = EventBusSubscriber.Bus.GAME)
public final class GameEvents {
    @SubscribeEvent
    public static void onBlockBreak(BlockEvent.BreakEvent event) {
        // 服务端世界事件
    }
}
```

客户端专属订阅类加 `value = Dist.CLIENT`；不要在 common 源码集中引用 `RenderGameOverlayEvent` 或 `Minecraft` 实例，细节见 [networking-and-events.md](./networking-and-events.md)。

## 4. `neoforge.mods.toml`

路径：`src/main/resources/META-INF/neoforge.mods.toml`（NeoForge 20.5 起，仍在 `META-INF` 目录下；NeoForge 20.2–20.4 使用 `src/main/resources/META-INF/mods.toml`）。下方 `versionRange` 以 1.21.4 为例，按项目版本替换：1.20.5/1.20.6 对应 `[20.5,)` / `[20.6,)`，1.21.1 对应 `[21.1,)`。

```toml
modLoader = "javafml"
loaderVersion = "[4,)"
license = "All Rights Reserved"
issueTrackerURL = "https://example.com/issues"

[[mods]]
modId = "example_mod"
version = "1.0.0"
displayName = "Example Mod"
authors = "Example Author"
description = '''An example NeoForge mod.'''

[[dependencies.example_mod]]
modId = "neoforge"
mandatory = true
versionRange = "[21.4,)"
ordering = "NONE"
side = "BOTH"

[[dependencies.example_mod]]
modId = "minecraft"
mandatory = true
versionRange = "[1.21.4,)"
ordering = "NONE"
side = "BOTH"
```

字段说明：`modLoader` 固定为 `javafml`；`loaderVersion` 是加载器版本区间而非 MC 版本；`[[dependencies.<modid>]]` 的键名必须与 `modId` 一致；`side` 取 `BOTH` / `CLIENT` / `SERVER`；`versionRange` 必须覆盖实际加载器版本，否则启动器拒绝加载。

## 5. DataGen：`GatherDataEvent`（1.21.8+ / 26.x）

```java
@EventBusSubscriber(modid = MyMod.MODID, bus = EventBusSubscriber.Bus.MOD)
public final class ModDataGenerators {
    private ModDataGenerators() {}

    @SubscribeEvent
    public static void gatherClient(GatherDataEvent.Client event) {
        PackOutput output = event.getGenerator().getPackOutput();
        event.getGenerator().addProvider(true, new ModLanguageProvider(output));
    }

    @SubscribeEvent
    public static void gatherServer(GatherDataEvent.Server event) {
        PackOutput output = event.getGenerator().getPackOutput();
        CompletableFuture<HolderLookup.Provider> lookup = event.getLookupProvider();
        event.getGenerator().addProvider(true, new ModRecipeProvider.Runner(output, lookup));
    }
}
```

1.21.1 / 1.21.4 使用单一 `GatherDataEvent`，通过 `event.includeClient()` / `event.includeServer()` 判断范围；两种写法与 provider 清单见 [datagen-and-assets.md](./datagen-and-assets.md)。运行任务：`./gradlew runData`。

## 6. 网络 payload 注册（20.5+ / 1.20.5+，含 1.21.x）

```java
@SubscribeEvent
public static void registerPayloads(final RegisterPayloadHandlersEvent event) {
    PayloadRegistrar registrar = event.registrar("1");

    registrar.playToServer(
        MyData.TYPE, MyData.STREAM_CODEC,
        (payload, context) -> context.enqueueWork(() -> {
            // 服务端主线程处理
        }).exceptionally(e -> {
            context.disconnect(Component.translatable("example_mod.networking.failed", e.getMessage()));
            return null;
        })
    );

    registrar.playToClient(
        MyData.TYPE, MyData.STREAM_CODEC,
        (payload, context) -> context.enqueueWork(() -> {
            // 客户端主线程处理
        })
    );
}
```

发送用 `PacketDistributor.sendToServer(...)` / `sendToPlayer(...)` / `sendToAllPlayers(...)`。

要点：

- 注册事件名是 `RegisterPayloadHandlersEvent`（复数 Handlers），mod 总线。
- `event.registrar("1")` 的字符串是协议版本，两端必须一致。
- 回调默认在主线程；切到网络线程后须用 `context.enqueueWork` 回主线程。发往客户端 ≤ 1 MiB，发往服务端 < 32 KiB。
- payload 定义、双向注册与完整检查清单见 [networking-payload-neoforge.md](./templates/networking-payload-neoforge.md)。

## 7. 版本核对清单

1.20.2–1.20.4（NeoForge 20.2/20.4）已有 `createBlocks` / `DeferredBlock` / `DeferredHolder`，但元数据仍是 `META-INF/mods.toml`，网络是 `RegisterPayloadHandlerEvent`（单数）+ `IPayloadRegistrar` + `write`/`id` 的第一版 payload API；1.20.5（20.5）起才是本文件的 `RegisterPayloadHandlersEvent`（复数）+ `PayloadRegistrar` + `StreamCodec`，1.21.1 / 1.21.4 / 1.21.8 沿用；1.20.5/1.20.6 的 `ResourceLocation` 仍可写 `new ResourceLocation(...)`，1.21 起只用 `fromNamespaceAndPath(...)`；1.21.8+ DataGen 拆为两个子事件；26.x 沿用本文件主干但依赖坐标以新 MDK 为准。写代码前把 `minecraft_version` 与本节对照后再选片段。
