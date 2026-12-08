/**
 * @file main.c
 * @brief Application entry point and VBlank synchronization loop for the GBA sandbox.
 */

#include <gba_video.h>
#include <gba_interrupt.h>
#include <gba_systemcalls.h>
#include <gba_sprites.h>
#include <gba_dma.h>

#include "sandbox_gba_render.h"

/**
 * @brief Copies the Shadow OAM buffer from RAM to hardware OAM memory.
 */
static void oamCopyToHardware(void) {
    dmaCopy(gObjBuffer, OAM, sizeof(gObjBuffer));
}

/**
 * @brief Program entry point for the GBA application.
 *
 * Initializes interrupts and VBlank wait support, sets up the sandbox scene,
 * and continuously synchronizes Shadow OAM updates on each VBlank interval.
 *
 * @return Never returns in normal embedded execution.
 */
int main(void) {
    /* VBlank interrupt must be enabled for VBlankIntrWait() to unblock */
    irqInit();
    irqEnable(IRQ_VBLANK);

    SandboxGbaRender_InitMainSprite();

    while (1U != 0U) {
        VBlankIntrWait();
        oamCopyToHardware();
    }
}