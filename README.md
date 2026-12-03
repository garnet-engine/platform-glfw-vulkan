# Garnet GLFW Vulkan host

`require "garnet-platform-glfw-vulkan"` provides `Garnet::Platform::VulkanGLFWHost.open`. It creates a no-API GLFW window, obtains required instance extensions, creates its Vulkan surface and owns a compatible Garnet renderer. The scoped host exposes `renderer`, `poll_events`, `framebuffer_size`, and `present`.

Window operations run on the process main thread. The renderer owns swapchain creation/recreation and presentation; teardown closes it before destroying the window. Do not nest independently managed GLFW sessions. See the [complete example](examples/primitives.cr); build it with `scripts/check-vulkan build` from the workspace.

GLFW is one desktop host implementation. The standalone Vulkan API and offscreen renderer do not depend on it; mobile and console hosts remain separate future packages.

The host uses the independent `glfw` shard's typed window and session API. To run directly from this directory, install dependencies with `shards install` and run `crystal run examples/primitives.cr`. On macOS the Vulkan loader also needs a runtime search path. For a loader installed in `/usr/local/lib`, use:

```sh
crystal run examples/primitives.cr --link-flags="-L/usr/local/lib -Wl,-rpath,/usr/local/lib"
```

Use your SDK's `lib` directory instead if installed elsewhere. The workspace build script supplies these search paths automatically.

On Windows, build with the MSVC toolchain and set two things:

- **`VULKAN_SDK`:** point it at the [LunarG Vulkan SDK](https://vulkan.lunarg.com/sdk/home#windows); the SDK installer sets it. The Vulkan shard then links `%VULKAN_SDK%\Lib\vulkan-1.lib` with no extra flags.
- **GLFW:** add the prebuilt GLFW 3.4 `lib-vc2022` directory to `CRYSTAL_LIBRARY_PATH` (the shard links `glfw3dll.lib`). Put that directory on `PATH` too, or copy `glfw3.dll` next to the executable.

```powershell
$env:VULKAN_SDK = "C:\VulkanSDK\1.4.321.1"
$env:CRYSTAL_LIBRARY_PATH = "$(crystal env CRYSTAL_LIBRARY_PATH);C:\glfw-3.4.bin.WIN64\lib-vc2022"
$env:PATH += ";C:\glfw-3.4.bin.WIN64\lib-vc2022"
crystal run examples/primitives.cr
```

`glfwCreateWindowSurface` loads `vulkan-1.dll` from the GPU driver or the Vulkan runtime, and GLFW reports `VK_KHR_surface` and `VK_KHR_win32_surface` as the required instance extensions. Windows CI builds the example and presents ten frames through a window surface on Mesa's lavapipe software driver.

The host also reports `logical_size`, `focused?`, `iconified?` and `closed?`,
and offers `wait_events`, matching `Platform::GLFWHost`. Feed input with
`Garnet::Platform::GLFWInput` from `garnet-platform-glfw/input`, which works
with any GLFW window.
