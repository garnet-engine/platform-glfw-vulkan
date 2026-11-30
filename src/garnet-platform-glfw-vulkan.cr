require "glfw"
require "garnet-renderer-vulkan"

module Garnet::Platform
  # Owns a GLFW window and Vulkan presentation renderer for a single session.
  class VulkanGLFWHost
    getter window : ::GLFW::Window
    @renderer : Vulkan::Renderer? = nil
    @closed = false

    # Yields a host whose surface belongs to its renderer.
    #
    # Both the renderer and the window are closed on block exit.
    #
    # With *renderer* false, no renderer is created: call `#create_renderer`
    # on the thread that will own it (for example a render pipeline's
    # thread) and `#close_renderer` on that thread before the block exits.
    # GLFW allows `glfwCreateWindowSurface` from any thread; event polling and
    # other window calls stay on the main thread.
    def self.open(width : Int32, height : Int32, title : String, visible = true, *, renderer : Bool = true, &)
      ::GLFW.run do
        ::GLFW.default_window_hints
        ::GLFW.window_hint(::GLFW::WindowHint::ClientAPI, ::GLFW::ClientAPI::None)
        ::GLFW.window_hint(::GLFW::WindowHint::Visible, visible)
        window = ::GLFW::Window.new(width, height, title)
        host = nil
        begin
          host = new(window)
          host.create_renderer if renderer
          yield host
        ensure
          host.try &.close_renderer
          host.try &.mark_closed
          window.close
        end
      end
    end

    # Captured on the main thread so `#create_renderer` can run elsewhere.
    @extensions : Array(String)
    @native_window : Pointer(LibGLFW::Window)

    private def initialize(@window)
      @extensions = ::GLFW.required_instance_extensions
      @native_window = @window.to_unsafe
    end

    @vsync = true

    # Whether presentation waits for vertical blank. Applies to the current
    # renderer and to one created later (for example on a render thread);
    # the swapchain switches present mode at its next present.
    def vsync? : Bool
      @vsync
    end

    # :ditto:
    def vsync=(value : Bool) : Bool
      @vsync = value
      @renderer.try &.vsync = value
      value
    end

    # Returns the renderer. Raises `Graphics::Error` before `#create_renderer`.
    def renderer : Vulkan::Renderer
      @renderer || raise Graphics::Error.new("Vulkan GLFW host has no renderer yet; call create_renderer on its owner thread")
    end

    # Reports whether a renderer exists.
    def renderer? : Vulkan::Renderer?
      @renderer
    end

    # Creates the renderer and its window surface on the calling thread,
    # which becomes the renderer's owner. Raises if one already exists.
    def create_renderer : Vulkan::Renderer
      raise Graphics::Error.new("Vulkan GLFW host already has a renderer") if @renderer
      native_window = @native_window
      created = Vulkan::Renderer.for_surface(@extensions) do |instance|
        # This adapter is the only place GLFW and Vulkan FFI representations meet.
        result = LibGLFW.create_window_surface(instance.to_unsafe, native_window, nil, out surface)
        raise ::Vulkan::Error.new(::Vulkan::Result.new(result), "glfwCreateWindowSurface") unless result == 0
        ::Vulkan::SurfaceKHR.new(surface, owner: instance, owned: true)
      end
      created.vsync = @vsync
      @renderer = created
    end

    # Closes the renderer on its owner thread. Repeated calls have no effect.
    def close_renderer : Nil
      if renderer = @renderer
        @renderer = nil
        renderer.close
      end
    end

    protected def mark_closed
      @closed = true
    end

    # Framebuffer size in pixels.
    def framebuffer_size : Tuple(Int32, Int32)
      check
      window.framebuffer_size
    end

    # Window size in screen points (logical units).
    def logical_size : Tuple(Int32, Int32)
      check
      window.size
    end

    # Reports whether the window has input focus.
    def focused? : Bool
      check
      window.attribute(::GLFW::WindowHint::Focused) != 0
    end

    # Reports whether the window is minimised.
    def iconified? : Bool
      check
      window.attribute(::GLFW::WindowHint::Iconified) != 0
    end

    # Reports whether the host closed or the window was asked to close.
    def closed? : Bool
      @closed || window.closed? || window.should_close?
    end

    # Blocks for up to *timeout* waiting for events.
    def wait_events(timeout : Time::Span) : Nil
      check
      ::GLFW.wait_events(timeout.total_seconds)
    end

    # Processes pending events and returns `true` while the window stays open.
    def poll_events : Bool
      check
      ::GLFW.poll_events
      !window.should_close?
    end

    # Presents *texture* stretched over the framebuffer.
    def present(texture : Graphics::Texture)
      check
      renderer.present(texture, *framebuffer_size)
    end

    private def check
      raise Graphics::ClosedError.new("Vulkan GLFW host is closed") if @closed
      window.session.check
    end
  end
end
