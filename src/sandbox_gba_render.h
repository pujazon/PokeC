/**
 * @file sandbox_gba_render.h
 * @brief Sandbox rendering module interface for GBA sprite and backdrop testing.
 */

#ifndef SANDBOX_GBA_RENDER_H
#define SANDBOX_GBA_RENDER_H

#include <gba_sprites.h>

/**
 * @brief RAM buffer (Shadow OAM) copied to hardware OAM during VBlank.
 */
extern OBJATTR gObjBuffer[128];

/**
 * @brief Initializes video mode, palettes, sprite tiles, and two stacked 8x8 sprites.
 */
void SandboxGbaRender_InitMainSprite(void);

#endif /* SANDBOX_GBA_RENDER_H */