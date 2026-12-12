#include "Context.h"
#include "ImGuiLayer.h"
#include "CanvasRenderer.h"
#include "Textures.h"
#include "common.h"
#include <imgui.h>

using namespace godot;

namespace ImGui::Godot {

namespace {
std::unique_ptr<Context> ctx;

const char* PlatformName = "godot4";

void SetImeData(ImGuiContext* ctx, ImGuiViewport* vp, ImGuiPlatformImeData* data)
{
    DisplayServer* DS = DisplayServer::get_singleton();
    const int32_t windowID = (int32_t)(intptr_t)vp->PlatformHandle;

    DS->window_set_ime_active(data->WantVisible, windowID);
    if (data->WantVisible)
    {
        Vector2 pos{data->InputPos.x - vp->Pos.x, data->InputPos.y - vp->Pos.y + data->InputLineHeight};
        if (vp == ImGui::GetMainViewport() && GetContext()->layer)
            pos = GetContext()->layer->ImGuiToWindow(pos); // black bars / stretch mode `viewport`
        DS->window_set_ime_position(Vector2i(pos.round()), windowID);
    }
}

void SetClipboardText(ImGuiContext* c, const char* text)
{
    DisplayServer::get_singleton()->clipboard_set(String::utf8(text));
}

const char* GetClipboardText(ImGuiContext* c)
{
    static std::vector<char> clipbuf;

    CharString cbtext = DisplayServer::get_singleton()->clipboard_get().utf8();
    const std::string_view sv(cbtext.get_data(), cbtext.length());

    clipbuf.resize(sv.size() + 1);
    std::copy(sv.begin(), sv.end(), clipbuf.begin());
    clipbuf[sv.size()] = '\0';

    return clipbuf.data();
}
} // namespace

// Backend-side teardown required before ImGui::DestroyContext() (asserted since ImGui 1.92).
static void DestroyImGuiContext()
{
    if (!ImGui::GetCurrentContext())
        return;
    DestroyAllTextures();
    ImGui::DestroyPlatformWindows();
    ImGui::DestroyContext();
}

Context* GetContext()
{
    return ctx.get();
}

Context::Context(std::unique_ptr<Renderer> r)
{
    renderer = std::move(r);
    input = std::make_unique<Input>();
    fonts = std::make_unique<Fonts>();

    ImGuiIO& io = ImGui::GetIO();
    io.BackendFlags = ImGuiBackendFlags_HasGamepad | ImGuiBackendFlags_HasSetMousePos |
                      ImGuiBackendFlags_HasMouseCursors | ImGuiBackendFlags_RendererHasVtxOffset |
                      ImGuiBackendFlags_RendererHasViewports | ImGuiBackendFlags_RendererHasTextures;
    // All renderers and shaders expect RGBA textures.
    io.Fonts->TexDesiredFormat = ImTextureFormat_RGBA32;

    io.BackendPlatformName = PlatformName;
    io.BackendRendererName = renderer->Name();

    ImGuiPlatformIO& pio = ImGui::GetPlatformIO();
    // Godot's own limit for 2D textures
    pio.Renderer_TextureMaxWidth = pio.Renderer_TextureMaxHeight = 16384;
    pio.Platform_SetImeDataFn = SetImeData;
    pio.Platform_SetClipboardTextFn = SetClipboardText;
    pio.Platform_GetClipboardTextFn = GetClipboardText;

    viewports = std::make_unique<Viewports>();
}

Context::~Context()
{
    DestroyImGuiContext();
}

// Starts ImGui with defaults. Everything else (fonts, scale, ini file, layer) is configured from
// script through the ImGuiGD singleton.
void Init()
{
    // re-init not allowed
    ERR_FAIL_COND(ctx);

    DisplayServer* DS = DisplayServer::get_singleton();
    RenderingServer* RS = RenderingServer::get_singleton();
    ProjectSettings* PS = ProjectSettings::get_singleton();

    // RenderingDevice renderer by default; Canvas with the Compatibility (OpenGL) renderer; none when
    // running headless.
    RendererType rendererType = RendererType::RenderingDevice;

    if (DS->get_name() == "headless")
        rendererType = RendererType::Dummy;

    // fall back to Canvas in OpenGL compatibility mode
    if (rendererType == RendererType::RenderingDevice && !RS->get_rendering_device())
        rendererType = RendererType::Canvas;

    // there's no way to get the actual current thread model, eg if --render-thread is used
    const int threadModel = PS->get_setting("rendering/driver/threads/thread_model");

    std::unique_ptr<Renderer> renderer;
    switch (rendererType)
    {
    case RendererType::Dummy:
        renderer = std::make_unique<DummyRenderer>();
        break;
    case RendererType::Canvas:
        renderer = std::make_unique<CanvasRenderer>();
        break;
    case RendererType::RenderingDevice:
        renderer = threadModel == 2 ? std::make_unique<RdRendererThreadSafe>() : std::make_unique<RdRenderer>();
        break;
    }

    if (!renderer->Init())
    {
        if (rendererType == RendererType::RenderingDevice)
        {
            UtilityFunctions::push_warning("imgui-godot: falling back to Canvas renderer");
            renderer = std::make_unique<CanvasRenderer>();
        }
        else
        {
            UtilityFunctions::push_error("imgui-godot: failed to init renderer");
            renderer = std::make_unique<DummyRenderer>();
        }
        renderer->Init();
    }

    ctx = std::make_unique<Context>(std::move(renderer));
    ctx->scale = 1.0f;
    SetIniFilename("user://imgui.ini");
    AddFontDefault();
    RebuildFontAtlas();
}

void Context::Update(double delta, Vector2 displaySize)
{
    ImGuiIO& io = ImGui::GetIO();
    io.DisplaySize = displaySize;
    io.DeltaTime = static_cast<float>(delta);

    input->Update();

    gdscache->OnNewFrame();
    ImGui::NewFrame();
}

void Context::Render()
{
    ImGui::Render();
    UpdateTextures();
    ImGui::UpdatePlatformWindows();
    renderer->Render();
}

void Shutdown()
{
    DestroyImGuiContext();
    ctx.reset();
}

void Connect(const godot::Callable& callable)
{
    Object* igc = Engine::get_singleton()->get_singleton("ImGuiController");
    ERR_FAIL_COND(!igc);
    igc->connect("imgui_layout", callable);
}

void ResetFonts()
{
    ERR_FAIL_COND(!ctx);
    ctx->fonts->Reset();
}

void AddFont(const Ref<FontFile>& fontFile, int fontSize, bool merge, const ImVector<ImWchar>& glyphRanges)
{
    ERR_FAIL_COND(!ctx);
    ctx->fonts->Add(fontFile, fontSize, merge, glyphRanges);
}

void AddFontDefault()
{
    ERR_FAIL_COND(!ctx);
    ctx->fonts->Add(nullptr, 13, false);
}

void RebuildFontAtlas()
{
    ERR_FAIL_COND(!ctx);
    ERR_FAIL_COND(ctx->inProcessFrame);

    const bool scaleToDpi = ProjectSettings::get_singleton()->get_setting("display/window/dpi/allow_hidpi");
    const int dpiFactor = std::max(1, DisplayServer::get_singleton()->screen_get_dpi() / 96);
    ctx->fonts->RebuildFontAtlas(scaleToDpi ? dpiFactor * ctx->scale : ctx->scale);
}

void SetIniFilename(const String& fn)
{
    ImGuiIO& io = ImGui::GetIO();
    if (fn.length() > 0)
    {
        std::string globalfn = ProjectSettings::get_singleton()->globalize_path(fn).utf8().get_data();
        ctx->iniFilename.resize(globalfn.length() + 1);
        std::copy(globalfn.begin(), globalfn.end(), ctx->iniFilename.begin());
        ctx->iniFilename.back() = '\0';
        io.IniFilename = ctx->iniFilename.data();
    }
    else
        io.IniFilename = nullptr;
}

bool SubViewportWidget(SubViewport* svp)
{
    const ImVec2 vpSize = svp->get_size();
    const ImVec2 pos = ImGui::GetCursorScreenPos();
    const ImVec2 pos_max = {pos.x + vpSize.x, pos.y + vpSize.y};
    ImGui::GetWindowDrawList()->AddImage((ImTextureID)svp->get_texture()->get_rid().get_id(), pos, pos_max);

    ImGui::PushID(svp->get_instance_id());
    ImGui::InvisibleButton("godot_subviewport", vpSize);
    ImGui::PopID();

    if (ImGui::IsItemHovered())
    {
        ctx->input->SetActiveSubViewport(svp, pos);
        return true;
    }
    return false;
}

} // namespace ImGui::Godot
