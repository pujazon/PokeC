/**
 * @file sandbox_gba_render.c
 * @brief Sandbox rendering implementation for GBA sprite and backdrop testing.
 */

#include "sandbox_gba_render.h"

#include <gba_video.h>
#include <gba_sprites.h>
#include <gba_dma.h>

/**
 * @brief 4bpp 8x8 tile pattern filled with color palette index 1.
 *
 * Each row of 8 pixels occupies 4 bytes (2 pixels per byte: low nibble is
 * even pixel, high nibble is odd pixel). Value 0x11U sets two pixels to index 1.
 */
static const u32 gBlueTileData[8U] = {
    0x11111111U,
    0x11111111U,
    0x11111111U,
    0x11111111U,
    0x11111111U,
    0x11111111U,
    0x11111111U,
    0x11111111U
};

/**
 * @brief Definition of the Shadow OAM buffer in RAM.
 */
OBJATTR gObjBuffer[128];

/**
 * @brief Resets all Shadow OAM entries to a disabled off-screen state.
 */
static void oamInitBuffer(void) {
    u32 i;

    for (i = 0U; i < 128U; i++) {
        /* Hide sprites off-screen (y = 160) */
        gObjBuffer[i].attr0 = (u16)(ATTR0_DISABLED | (160U & 0xFFU));
        gObjBuffer[i].attr1 = 0U;
        gObjBuffer[i].attr2 = 0U;
    }
}

/**
 * @brief Configures video mode, backdrop, sprite palette, VRAM tiles, and initial OAM entries.
 */
void SandboxGbaRender_InitMainSprite(void) {
    /* Mode 0 + enable OBJ (sprites) + 1D sprite tile mapping */
    SetMode(MODE_0 | OBJ_ENABLE | OBJ_1D_MAP);

    /* 1. Blue backdrop: palette index 0 of background palette */
    BG_PALETTE[0] = RGB5(0, 4, 24);

    /* 2. Sprite palette: index 0 is transparent, index 1 is red */
    OBJ_COLORS[0] = RGB5(0, 0, 0);
    OBJ_COLORS[1] = RGB5(31, 4, 4);

    /* 3. Load 2 tiles (tile 0 and tile 1) into sprite VRAM (4bpp -> 32 bytes / 8 u32 per tile) */
    dmaCopy(gBlueTileData, &SPRITE_GFX[0], sizeof(gBlueTileData));
    dmaCopy(gBlueTileData, &SPRITE_GFX[8], sizeof(gBlueTileData));

    /* 4. Initialize Shadow OAM and place two stacked 8x8 tiles (8x16 total) centered on 240x160:
     *    X = (240 - 8) / 2 = 116
     *    Y = (160 - 16) / 2 = 72 (top) and 80 (bottom)
     */
    oamInitBuffer();

    gObjBuffer[0].attr0 = (u16)(ATTR0_SQUARE | (72U & 0xFFU));
    gObjBuffer[0].attr1 = (u16)(ATTR1_SIZE_8 | (116U & 0x1FFU));
    gObjBuffer[0].attr2 = (u16)(ATTR2_PALETTE(0) | 0U); /* Top tile (tile 0) */

    gObjBuffer[1].attr0 = (u16)(ATTR0_SQUARE | (80U & 0xFFU));
    gObjBuffer[1].attr1 = (u16)(ATTR1_SIZE_8 | (116U & 0x1FFU));
    gObjBuffer[1].attr2 = (u16)(ATTR2_PALETTE(0) | 1U); /* Bottom tile (tile 1) */
}