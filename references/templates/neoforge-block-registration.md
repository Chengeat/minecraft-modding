# NeoForge 方块注册模板

这个模板提供 NeoForge 下方块 + 方块物品 + 创造模式标签页的最小可运行骨架，可直接复制后替换 `example_mod` 与 `example_block`。

**适用平台**：NeoForge
**适用 MC 版本**：1.20.5 – 1.21.8 与 26.x（1.20.5–1.20.6 与 1.21.x 同形，只需把元数据路径与 `ResourceLocation` 写法按 [legacy-1.20-api.md](../legacy-1.20-api.md) 核对；1.20.2–1.20.4 的旧形态见同一文件）

## 1. 主类

```java
package com.example.mymod;

import com.example.mymod.blocks.ModBlocks;
import com.example.mymod.items.ModItems;
import com.example.mymod.tabs.ModTabs;
import net.neoforged.bus.api.IEventBus;
import net.neoforged.fml.common.Mod;

@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod(IEventBus modEventBus) {
        ModBlocks.BLOCKS.register(modEventBus);
        ModItems.ITEMS.register(modEventBus);
        ModTabs.TABS.register(modEventBus);
    }
}
```

## 2. 方块注册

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
            .strength(2.0F, 3.0F)
            .requiresCorrectToolForDrops()
            .sound(net.minecraft.world.level.block.SoundType.STONE))
    );
}
```

## 3. 方块物品注册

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

方块与方块物品共用同一个注册名 `example_block`：方块在 `block` 注册表，物品在 `item` 注册表，互不冲突。

## 4. 创造模式标签页

```java
package com.example.mymod.tabs;

import com.example.mymod.MyMod;
import com.example.mymod.items.ModItems;
import net.minecraft.core.registries.Registries;
import net.minecraft.network.chat.Component;
import net.minecraft.world.item.CreativeModeTab;
import net.minecraft.world.item.ItemStack;
import net.neoforged.bus.api.IEventBus;
import net.neoforged.neoforge.registries.DeferredRegister;
import net.neoforged.neoforge.registries.RegistryObject;

public final class ModTabs {
    private ModTabs() {}

    public static final DeferredRegister<CreativeModeTab> TABS =
        DeferredRegister.create(Registries.CREATIVE_MODE_TAB, MyMod.MODID);

    public static final RegistryObject<CreativeModeTab> EXAMPLE_TAB = TABS.register(
        "example_tab",
        () -> CreativeModeTab.builder()
            .title(Component.translatable("itemGroup." + MyMod.MODID))
            .icon(() -> new ItemStack(ModItems.EXAMPLE_BLOCK_ITEM.get()))
            .displayItems((parameters, output) -> {
                output.accept(ModItems.EXAMPLE_BLOCK_ITEM.get());
            })
            .build()
    );
}
```

## 5. DataGen 配套资源（推荐）

```java
package com.example.mymod.datagen;

import com.example.mymod.MyMod;
import com.example.mymod.blocks.ModBlocks;
import net.minecraft.data.PackOutput;
import net.minecraft.world.level.block.Block;
import net.neoforged.neoforge.client.model.generators.BlockStateProvider;
import net.neoforged.neoforge.client.model.generators.ModelFile;
import net.neoforged.neoforge.common.data.ExistingFileHelper;

public final class ModBlockStateProvider extends BlockStateProvider {
    public ModBlockStateProvider(PackOutput output, ExistingFileHelper helper) {
        super(output, MyMod.MODID, helper);
    }

    @Override
    protected void registerStatesAndModels() {
        simpleBlock(ModBlocks.EXAMPLE_BLOCK.get(),
            cubeAll(ModBlocks.EXAMPLE_BLOCK.get(),
                modLoc("block/example_block")));
    }
}
```

语言文件 provider：

```java
public final class ModLanguageProvider extends LanguageProvider {
    public ModLanguageProvider(PackOutput output) {
        super(output, MyMod.MODID, "en_us");
    }

    @Override
    protected void addTranslations() {
        add(ModBlocks.EXAMPLE_BLOCK.get(), "Example Block");
        add("itemGroup." + MyMod.MODID, "Example Mod");
    }
}
```

在 `GatherDataEvent` 中注册这两个 provider，运行 `./gradlew runData`。

## 6. 手写资源时的最小文件集

| 文件 | 内容要点 |
|---|---|
| `assets/example_mod/blockstates/example_block.json` | `"variants": { "": { "model": "example_mod:block/example_block" } }` |
| `assets/example_mod/models/block/example_block.json` | `cube` 类型，四面纹理指向 `example_mod:block/example_block` |
| `assets/example_mod/models/item/example_block.json` | `"parent": "example_mod:block/example_block"` |
| `assets/example_mod/textures/block/example_block.png` | 16×16 或 32×32 纹理 |
| `assets/example_mod/lang/en_us.json` | `block.example_mod.example_block` 与 `itemGroup.example_mod` |
| `data/example_mod/loot_tables/blocks/example_block.json` | 掉落自身 |

## 7. 使用检查清单

- [ ] 三个 DeferredRegister 都接到了 mod 总线。
- [ ] 方块与物品使用同一个注册名。
- [ ] `get()` 只在注册阶段之后调用。
- [ ] 语言键与 `Component.translatable` 的参数一致。
- [ ] 战利品表路径与方块注册名一致。
- [ ] `runClient` 中创造模式标签页可见且物品可放置。
