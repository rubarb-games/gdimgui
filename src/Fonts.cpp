#include "Fonts.h"

#include <imgui.h>

#include <filesystem>
#include <vector>

using namespace godot;
using namespace std::literals;
namespace fs = std::filesystem;

namespace ImGui::Godot {

struct Fonts::Impl
{
    struct FontParams
    {
        Ref<FontFile> font;
        int fontSize;
        bool merge;
        ImVector<ImWchar> ranges;
    };
    std::vector<FontParams> fontConfig;

    void AddFontToAtlas(const FontParams& fp);

    static void ResetStyle()
    {
        const ImGuiStyle defaultStyle;
        ImGuiStyle& style = ImGui::GetStyle();

        style._MainScale = defaultStyle._MainScale; // accumulated by ScaleAllSizes()
        style.WindowPadding = defaultStyle.WindowPadding;
        style.WindowRounding = defaultStyle.WindowRounding;
        style.WindowMinSize = defaultStyle.WindowMinSize;
        style.ChildRounding = defaultStyle.ChildRounding;
        style.PopupRounding = defaultStyle.PopupRounding;
        style.FramePadding = defaultStyle.FramePadding;
        style.FrameRounding = defaultStyle.FrameRounding;
        style.ItemSpacing = defaultStyle.ItemSpacing;
        style.ItemInnerSpacing = defaultStyle.ItemInnerSpacing;
        style.CellPadding = defaultStyle.CellPadding;
        style.TouchExtraPadding = defaultStyle.TouchExtraPadding;
        style.IndentSpacing = defaultStyle.IndentSpacing;
        style.ColumnsMinSpacing = defaultStyle.ColumnsMinSpacing;
        style.ScrollbarSize = defaultStyle.ScrollbarSize;
        style.ScrollbarRounding = defaultStyle.ScrollbarRounding;
        style.GrabMinSize = defaultStyle.GrabMinSize;
        style.GrabRounding = defaultStyle.GrabRounding;
        style.LogSliderDeadzone = defaultStyle.LogSliderDeadzone;
        style.TabRounding = defaultStyle.TabRounding;
        style.TabCloseButtonMinWidthSelected = defaultStyle.TabCloseButtonMinWidthSelected;
        style.TabCloseButtonMinWidthUnselected = defaultStyle.TabCloseButtonMinWidthUnselected;
        style.SeparatorTextPadding = defaultStyle.SeparatorTextPadding;
#if IMGUI_VERSION_NUM >= 18980
        style.DockingSeparatorSize = defaultStyle.DockingSeparatorSize;
#endif
        style.DisplayWindowPadding = defaultStyle.DisplayWindowPadding;
        style.DisplaySafeAreaPadding = defaultStyle.DisplaySafeAreaPadding;
        style.MouseCursorScale = defaultStyle.MouseCursorScale;
    }
};

void Fonts::Impl::AddFontToAtlas(const FontParams& fp)
{
    auto& io = ImGui::GetIO();
    ImFontConfig fc;
    fc.MergeMode = fp.merge;

    // Since Dear ImGui 1.92 fonts are scalable: glyphs are rasterized on demand at whatever size is
    // in use, so fonts are added once at their base size. The global scale is applied through
    // style.FontScaleMain in RebuildFontAtlas().
    if (fp.font.is_null())
    {
        fc.SizePixels = static_cast<float>(fp.fontSize);
        io.Fonts->AddFontDefault(&fc);
        return;
    }

    fs::path fontpath = (fp.font->get_path().utf8().get_data());

    // no std::format in Clang 14
    std::string fontdesc = fontpath.filename().string() + ", "s + std::to_string(fp.fontSize) + "px";
    if (fontdesc.length() > sizeof(fc.Name) - 1)
        fontdesc.resize(sizeof(fc.Name) - 1);
    std::copy(fontdesc.begin(), fontdesc.end(), fc.Name);
    fc.Name[fontdesc.length()] = '\0';

    const int64_t len = fp.font->get_data().size();
    // let ImGui manage this memory
    void* p = ImGui::MemAlloc(len);
    memcpy(p, fp.font->get_data().ptr(), len);
    // Glyph ranges are optional now: without them every glyph in the font is available. When given,
    // they still restrict which glyphs this font provides (useful when merging fonts).
    io.Fonts->AddFontFromMemoryTTF(
        p, static_cast<int>(len), static_cast<float>(fp.fontSize), &fc, fp.ranges.empty() ? nullptr : fp.ranges.Data);
}

Fonts::Fonts() : impl(std::make_unique<Impl>())
{
}

Fonts::~Fonts()
{
}

void Fonts::Reset()
{
    // Only forget the font list. The atlas itself is replaced by the next RebuildFontAtlas(), so
    // this is safe to call at any time (including mid-frame).
    ImGui::GetIO().FontDefault = nullptr;
    impl->fontConfig.clear();
}

void Fonts::Add(Ref<FontFile> fontData, int fontSize, bool merge, const ImVector<ImWchar>& glyphRanges)
{
    Impl::FontParams fp{fontData, fontSize, merge, glyphRanges};
    // ImGui keeps a pointer to the ranges, so they must be zero-terminated and outlive the font.
    if (!fp.ranges.empty() && fp.ranges.back() != 0)
        fp.ranges.push_back(0);
    impl->fontConfig.push_back(std::move(fp));
}

void Fonts::RebuildFontAtlas(float scale)
{
    ImGuiIO& io = ImGui::GetIO();
    int fontIndex = -1;
    if (io.FontDefault != nullptr)
    {
        for (int i = 0; i < io.Fonts->Fonts.Size; ++i)
        {
            if (io.Fonts->Fonts[i] == io.FontDefault)
            {
                fontIndex = i;
                break;
            }
        }
        io.FontDefault = nullptr;
    }
    io.Fonts->Clear();

    // The backend uploads the atlas on demand (see Textures.cpp); no explicit build step is needed.
    for (const auto& fp : impl->fontConfig)
    {
        impl->AddFontToAtlas(fp);
    }

    if (fontIndex != -1 && fontIndex < io.Fonts->Fonts.Size)
    {
        io.FontDefault = io.Fonts->Fonts[fontIndex];
    }

    Impl::ResetStyle();
    ImGuiStyle& style = ImGui::GetStyle();
    style.ScaleAllSizes(scale);
    style.FontScaleMain = scale;
}

} // namespace ImGui::Godot
