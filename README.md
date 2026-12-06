# PokeC

An educational and experimental project focused on embedded development, firmware, and baremetal code using Nintendo consoles (Game Boy Advance, Nintendo DS, and other compatible platforms) as the target environment, with particular emphasis on video games and direct hardware interaction.

The project is designed around a **100% portable, self-contained environment inside the `PokeC` directory**, avoiding global system installations or Windows Registry dependencies.

## Toolchain and Libraries

* **Cross-Compiler (`arm-none-eabi`):** xPack GNU Arm Embedded GCC (`tools\arm-none-eabi`), used to build code for handheld console ARM cores (`armv4t` / `arm7tdmi`, etc.).
* **Build Tools (`build-tools`):** xPack Windows Build Tools (`tools\build-tools\bin\make.exe`, `sh.exe`) along with local companion utilities (such as `sed.exe` for `configure` scripts).
* **devkitPro Components and Rules (`devkitpro`):** local integration of `devkitarm-rules`, `devkitarm-crtls`, and `devkitPro/newlib` sources/support (such as `<sys/iosupport.h>` and its associated layer) for compiling and linking libraries like `libgba`.
* **Console Libraries:** `libgba` (and platform-specific libraries per target) built against the local toolchain and rules.

## Workflow and Environment Setup (`setup`)

All tooling is provisioned from the project root via `setup.bat` and component-specific PowerShell scripts (`*.ps1`) under `tools\`:

1. **Provision base build utilities (`setup common` / `build-tools`):** downloads and extracts compilation tools (`make`, `sh`, `sed`, etc.) into `tools\build-tools` without modifying the global system `PATH`.
2. **Provision the ARM toolchain (`arm-none-eabi`):** sets up GNU Arm Embedded GCC inside `tools\arm-none-eabi`.
3. **Provision devkitPro components (`setup devkitpro`):** downloads `devkitarm-rules`, `devkitarm-crtls`, and `devkitPro/newlib` into `tools\devkitpro\`, configuring local `TMPDIR` and target environment variables for cross-compilation.
4. **Build libraries and programs (`libgba` / projects):** compiled using local paths from `tools\` and the rules matching the target console (GBA/NDS).

> Note: Because the environment is portable, everything stays contained under `PokeC`; cleaning or regenerating a folder under `tools\` can be reproduced by re-running the corresponding `setup` step.

## Technical Documentation

* **GBA / NDS Technical Specifications (GBATEK):** https://problemkaputt.de/gbatek.htm#dstechnicaldata