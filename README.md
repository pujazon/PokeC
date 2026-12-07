# PokeC

An educational and experimental project focused on embedded development, firmware, and baremetal code using Nintendo consoles (Game Boy Advance, Nintendo DS, and other compatible platforms) as the target environment, with particular emphasis on video games and direct hardware interaction.

The project is designed around a **100% portable, self-contained environment inside the `PokeC` directory**, avoiding global system installations or Windows Registry dependencies.

## Toolchain and Libraries

- **Cross-Compiler (`arm-none-eabi`):** xPack GNU Arm Embedded GCC (`tools\arm-none-eabi`), used to build code for handheld console ARM cores (`armv4t` / `arm7tdmi`, etc.).
- **Build Tools and Portable MSYS2 (`build-tools`):** xPack Windows Build Tools (`tools\build-tools\bin\make.exe`, `sh.exe`), local companion utilities (such as `sed.exe`), and a portable MSYS2 installation (`tools\build-tools\msys64`) with `pacman` configured with the `dkp-libs` and `dkp-windows` repositories.
- **devkitPro Components and Libraries (`devkitpro`):** precompiled devkitPro packages installed via Pacman from the `gba-dev` group (including `devkitarm-rules`, `devkitarm-crtls`, `devkitarm-newlib`, `devkitARM`, `libgba`, `libtonc`, `libfat-gba`, `maxmod-gba`, `grit`, `mmutil`, and `gba-tools`), currently located under `tools\build-tools\msys64\opt\devkitpro\`.
- **Console Libraries:** precompiled libraries such as `libgba` (`tools\build-tools\msys64\opt\devkitpro\libgba\lib\libgba.a`), `devkitarm-newlib` (`libc.a`, `libm.a`, etc.), `libtonc`, `libfat-gba`, and `maxmod-gba` ready for linking against the target toolchain.
- **GBA Emulator (`mgba`):** portable mGBA release extracted into `tools\mgba` (providing `mGBA.exe` and `mgba-sdl.exe`, Lua scripting support, and debugging options such as `-g` for GDB).

## Workflow and Environment Setup (`setup`)

All tooling is provisioned from the project root via `setup.bat` and component-specific PowerShell scripts (`*.ps1`) under `tools\`:

1. **Provision base build utilities (`setup common` / `build-tools`):** downloads and extracts compilation tools (`make`, `sh`, `sed`, etc.) into `tools\build-tools` and sets up portable MSYS2 (`tools\build-tools\msys64`) with `pacman` and the devkitPro repositories without modifying the global system `PATH`.
2. **Provision the ARM toolchain (`arm-none-eabi`):** sets up GNU Arm Embedded GCC inside `tools\arm-none-eabi`.
3. **Provision devkitPro components and target packages (`setup devkitpro` / `setup gba`):** configures the devkitPro keyring and package databases in MSYS2 and installs precompiled target packages via `pacman` (such as `gba-dev` for GBA) into `tools\build-tools\msys64\opt\devkitpro\`.
4. **Provision GBA emulator (`setup mgba` / `setup gba-emu` / `setup gba`):** downloads and extracts portable mGBA into `tools\mgba` (automatically invoked during `setup gba` after installing `gba-dev`).
5. **Build and test programs (`projects`):** compiled and linked using the local toolchain and precompiled libraries/rules for the target console (GBA/NDS), and launched with `tools\mgba\mGBA.exe` or `tools\mgba\mgba-sdl.exe`.

> Note: Because the environment is portable, everything stays contained under `PokeC`; cleaning or regenerating a folder under `tools\` can be reproduced by re-running the corresponding `setup` step.

## Building and Running (`src` and `build.bat`)

- **Project sources (`src`):** holds the C source file (`main.c`), `Makefile`, intermediate build output (`build`), and generated artifacts (`src.elf` and `src.gba`).
- **Build entry point (`build.bat`):** invoked from the project root passing the target name as the first parameter (starting with `build dummy`), setting up the required paths and running `make` on `src` to produce `src\src.gba`.
- **Running the ROM:** launch the built ROM from the project root with mGBA, for example:
  ```cmd
  .\tools\mgba\mgba-sdl.exe src\src.gba