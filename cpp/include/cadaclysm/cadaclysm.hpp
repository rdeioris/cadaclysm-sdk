// cadaclysm.hpp -- the reader's C ABI (cadaclysm.h) as C++17, on the object model
// cadaclysm.py has: Scene, Node, Placement and the values they hand back. Every call
// that can fail returns a Result; nothing throws. Strings are copies; arrays borrow
// from their Scene and die with it (README.md, "Lifetimes").
//
// FemMesh is the one borrowed view whose owner is not the Scene: it is a handle of your
// own (Node::fem_mesh), and its spans belong to that handle, so closing the scene neither
// frees nor stales one, and only FemMesh::free() -- or its destructor -- does.
#ifndef CADACLYSM_HPP
#define CADACLYSM_HPP

#include <cadaclysm.h>
#ifndef CADACLYSM_SEPARATE
#include <cadaclysm_flavour.h>
#endif

#include "result.hpp"

#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <system_error>
#include <tuple>
#include <utility>
#include <variant>
#include <vector>

namespace cadaclysm {
inline namespace CADACLYSM_ABI {

// ---- constants and enums ----------------------------------------------------------

// Returned where a part has no parent, and by any lookup that found nothing.
inline constexpr std::uint32_t NONE = CADACLYSM_NONE;
// OR into a convention: keep the preset's axes but the file's own units.
inline constexpr std::uint32_t FILE_UNITS = 0x100;
// OR into a convention: ask for Mesh::uvs, one world unit per unit of u.
inline constexpr std::uint32_t UV_WORLD = 0x200;

using Vec3 = std::array<double, 3>;
// A 4x4 matrix as rows: m[row][column].
using Matrix4 = std::array<std::array<double, 4>, 4>;

// The coordinate space to open a file into (CadaclysmConvention).
enum class Convention : std::uint32_t { native = 0, unreal = 1, unity = 2, y_up = 3, blender = 4 };

constexpr std::uint32_t operator|(Convention convention, std::uint32_t flags) noexcept {
    return static_cast<std::uint32_t>(convention) | flags;
}

// Which field of an attribute holds its value; one-based, none meaning "not there".
enum class ValueKind : std::uint32_t { none = 0, text = 1, integer = 2, real = 3, boolean = 4, list = 5, reference = 6 };

class Node;
class Placement;
class Link;
class Joint;
class Scene;

namespace detail {

inline std::string text(const char* raw) { return raw ? std::string(raw) : std::string(); }

// The library's reason for the last failure on this thread, or `fallback`.
inline Error reader_error(const char* fallback) {
    std::string message = text(::cadaclysm_last_error());
    if (message.empty()) message = fallback;
    return Error{std::move(message), Origin::reader};
}

// "<name>: <the library's reason>", as open() and query() word it.
inline Error named_error(const std::string& name) {
    return Error{name + ": " + text(::cadaclysm_last_error()), Origin::reader};
}

inline std::string file_name(const std::string& path) {
    std::size_t cut = path.find_last_of("/\\");
    return cut == std::string::npos ? path : path.substr(cut + 1);
}

// The library takes and gives UTF-8 paths on every platform.
inline std::filesystem::path fs_path(const std::string& utf8_text) {
#if defined(__cpp_char8_t)
    return std::filesystem::path(
        std::u8string(reinterpret_cast<const char8_t*>(utf8_text.data()), utf8_text.size()));
#else
    return std::filesystem::u8path(utf8_text);
#endif
}

inline std::string utf8(const std::filesystem::path& path) {
#if defined(__cpp_char8_t)
    std::u8string s = path.u8string();
    return std::string(s.begin(), s.end());
#else
    return path.u8string();
#endif
}

// A double as Rust's Display writes it (the library's own rendering, and what
// cadaclysm.py's Attribute.text reproduces): the fewest digits that read back
// exactly, never an exponent.
inline std::string real_text(double value) {
    if (std::isnan(value)) return "NaN";
    if (std::isinf(value)) return value < 0 ? "-inf" : "inf";
    if (value == 0.0) return std::signbit(value) ? "-0" : "0";
    char buffer[64];
    for (int precision = 0; precision <= 16; ++precision) {
        std::snprintf(buffer, sizeof buffer, "%.*e", precision, value);
        if (std::strtod(buffer, nullptr) == value) break;
    }
    const char* p = buffer;
    bool negative = *p == '-';
    if (negative) ++p;
    std::string digits;
    for (; *p && *p != 'e' && *p != 'E'; ++p) {
        if (std::isdigit(static_cast<unsigned char>(*p))) digits += *p;
    }
    int exponent = *p ? std::atoi(p + 1) : 0;
    while (digits.size() > 1 && digits.back() == '0') digits.pop_back();
    int point = exponent + 1;  // how many digits stand before the decimal point
    std::string out;
    if (point <= 0) {
        out = "0." + std::string(static_cast<std::size_t>(-point), '0') + digits;
    } else if (static_cast<std::size_t>(point) >= digits.size()) {
        out = digits + std::string(static_cast<std::size_t>(point) - digits.size(), '0');
    } else {
        out = digits.substr(0, static_cast<std::size_t>(point)) + "." + digits.substr(static_cast<std::size_t>(point));
    }
    return negative ? "-" + out : out;
}

// Set by cadaclysm/view.hpp: before a scene's handle is freed, the items of this thread's
// views that show it are removed (a view whose window the user closed is destroyed), as
// Python's Scene.close() does -- a view reads a shown scene in place. False when a view of
// another thread still shows it: the scene then stays open (Python's refusal: it leaks
// rather than crashes; close it again once that thread has closed its view).
inline bool (*release_shown)(const void* state) = nullptr;

// What a Scene owns; its borrowers reach it through Ref. Closing bumps the
// generation, so a borrower made before a close can tell.
struct SceneState {
    CadaclysmScene* handle = nullptr;
    std::uint64_t generation = 0;
    // How many times Scene::forget_meshes has run. Only Mesh64 stamps itself with
    // this: it lends the document's own mesh, which a forget frees, where the float
    // mesh and the line views are the library's own caches and outlive one. A Node is
    // an index and outlives one too, so this is not the generation above.
    std::uint64_t forgets = 0;
    std::string path;
    std::optional<std::string> schema_path;
    std::uint32_t convention = 0;

    bool live() const noexcept { return handle != nullptr; }
    void close() noexcept {
        if (handle) {
            if (release_shown && !release_shown(this)) return;
            ::cadaclysm_close(handle);
            handle = nullptr;
            ++generation;
        }
    }
    SceneState() = default;
    SceneState(const SceneState&) = delete;
    SceneState& operator=(const SceneState&) = delete;
    ~SceneState() { close(); }
};

// A borrower's way back to its owner's state. Checked: a weak reference plus the
// generation it was made at, verified on every read. Unchecked: a bare pointer.
template <class State>
class Ref {
public:
    Ref() = default;
#if CADACLYSM_CHECKED
    explicit Ref(const std::shared_ptr<State>& state) noexcept : weak_(state), generation_(state->generation) {}
#else
    explicit Ref(const std::shared_ptr<State>& state) noexcept : state_(state.get()) {}
#endif

    // The owner's state, or a bad access naming `what`. The shared_ptr is gone before
    // any report, so a longjmp hook skips no destructor.
    State& get(const char* what) const {
#if CADACLYSM_CHECKED
        State* state = nullptr;
        {
            std::shared_ptr<State> held = weak_.lock();
            state = held.get();
        }
        if (!state) bad_access(what, "its owner has been destroyed");
        if (!state->live()) bad_access(what, "its owner has been closed");
        if (state->generation != generation_) {
            bad_access(what, "stale view: the memory it read has been replaced since (meshed again at another tolerance)");
        }
        return *state;
#else
        (void)what;
        return *state_;
#endif
    }

    // Which owner this borrows from, for equality.
    const void* identity() const noexcept {
#if CADACLYSM_CHECKED
        std::shared_ptr<State> held = weak_.lock();
        return held.get();
#else
        return state_;
#endif
    }

private:
#if CADACLYSM_CHECKED
    std::weak_ptr<State> weak_;
    std::uint64_t generation_ = 0;
#else
    State* state_ = nullptr;
#endif
};

// Lets cadaclysm_blacksmith.hpp read what a Node knows of its scene.
struct Access;
struct ViewAccess;  // cadaclysm/view.hpp

}  // namespace detail

// cadaclysm/view.hpp's: named here so show()/view() below can default to them.
class View;
struct ShowOptions;

// ---- the library ------------------------------------------------------------------

// The version of the library actually loaded.
inline std::string version() { return detail::text(::cadaclysm_version()); }

// When the loaded library was built, YYYY-MM-DD.
inline std::string build_date() { return detail::text(::cadaclysm_build_date()); }

// Which flavour of the library is linked: "full", "kernel" or "formats" (CADACLYSM_FLAVOUR), and
// "reader" for the separate cadaclysm_capi of earlier releases.
inline std::string flavour() {
#ifdef CADACLYSM_SEPARATE
    return "reader";
#else
    return detail::text(::cadaclysm_flavour());
#endif
}

// The linked library's features, comma-separated ("nodes" for the formats flavour);
// empty for the separate cadaclysm_capi.
inline std::string features() {
#ifdef CADACLYSM_SEPARATE
    return {};
#else
    return detail::text(::cadaclysm_features());
#endif
}

// Load a license: the certificate text, or the path of a file holding it.
inline Result<void> license(const std::string& text_or_path) {
    if (!::cadaclysm_license_set(text_or_path.c_str())) return detail::reader_error("license refused");
    return {};
}

// One line about the license in use; never empty ("unlicensed" without one).
inline std::string license_info() { return detail::text(::cadaclysm_license_info()); }

// How many unlicensed notices this library has printed to stderr in this process.
inline std::uint64_t license_notice_count() { return ::cadaclysm_license_notice_count(); }

// How many coarser levels Node::mesh_lod offers above the mesh itself (level 0).
inline std::uint32_t lod_levels() { return ::cadaclysm_lod_levels(); }

// A format Node::save_mesh writes, the extension it writes it with (not derivable:
// "stl-ascii" writes a .stl), and a label for a save menu ("STL (binary)").
struct MeshFormat {
    std::string name;
    std::string extension;
    std::string label;
};

inline std::vector<MeshFormat> mesh_formats() {
    std::uint32_t count = ::cadaclysm_mesh_format_count();
    std::vector<MeshFormat> out;
    out.reserve(count);
    for (std::uint32_t i = 0; i < count; ++i) {
        out.push_back({detail::text(::cadaclysm_mesh_format(i)), detail::text(::cadaclysm_mesh_format_extension(i)),
                       detail::text(::cadaclysm_mesh_format_label(i))});
    }
    return out;
}

// A format this build reads, and the extensions its files take -- what an open
// dialog's filter is built from. The library hands the extensions over
// semicolon-separated; they are split here.
struct Format {
    std::string name;
    std::vector<std::string> extensions;
};

inline std::vector<Format> formats() {
    std::uint32_t count = ::cadaclysm_format_count();
    std::vector<Format> out;
    out.reserve(count);
    for (std::uint32_t i = 0; i < count; ++i) {
        Format f{detail::text(::cadaclysm_format_name(i)), {}};
        std::string joined = detail::text(::cadaclysm_format_extensions(i));
        std::size_t start = 0;
        while (start <= joined.size()) {
            std::size_t end = joined.find(';', start);
            if (end == std::string::npos) end = joined.size();
            if (end > start) f.extensions.push_back(joined.substr(start, end - start));
            start = end + 1;
        }
        out.push_back(std::move(f));
    }
    return out;
}

// Ask the user for a file through the library's own dialog. Nothing if they
// cancelled or no dialog was available. Blocks; on macOS call it from the main thread.
inline std::optional<std::string> pick_file() {
    const char* raw = ::cadaclysm_pick_file(nullptr);
    if (!raw) return std::nullopt;
    return std::string(raw);  // borrowed only until the next picker call: copied now
}

// Ask the user where to save, through the library's own dialog, with the suggested
// name prefilled. Nothing if they cancelled or no dialog was available. Blocks; on
// macOS call it from the main thread.
inline std::optional<std::string> pick_save(std::optional<std::string_view> suggested_name = std::nullopt) {
    std::string name;
    if (suggested_name) name.assign(suggested_name->data(), suggested_name->size());
    const char* raw = ::cadaclysm_pick_save(nullptr, suggested_name ? name.c_str() : nullptr);
    if (!raw) return std::nullopt;
    return std::string(raw);  // borrowed only until the next picker call: copied now
}

// A packed convention from a name a user typed: "unreal", or "unreal+file-units".
inline Result<std::uint32_t> parse_convention(std::string_view text) {
    std::string lowered;
    for (char c : text) lowered += static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    const char* space = " \t\r\n\f\v";
    std::size_t first = lowered.find_first_not_of(space);
    lowered = first == std::string::npos ? std::string()
                                         : lowered.substr(first, lowered.find_last_not_of(space) - first + 1);
    std::size_t plus = lowered.find('+');
    std::string preset = lowered.substr(0, plus);
    std::string rest = plus == std::string::npos ? std::string() : lowered.substr(plus + 1);
    std::uint32_t packed = 0;
    if (preset == "native") packed = 0;
    else if (preset == "unreal") packed = 1;
    else if (preset == "unity") packed = 2;
    else if (preset == "y-up") packed = 3;
    else if (preset == "blender") packed = 4;
    else return Error{"no convention called '" + preset + "': native, unreal, unity, y-up or blender"};
    std::size_t start = 0;
    while (start <= rest.size()) {
        std::size_t end = rest.find('+', start);
        if (end == std::string::npos) end = rest.size();
        std::string flag = rest.substr(start, end - start);
        if (!flag.empty()) {
            if (flag != "file-units") return Error{"no convention flag called '" + flag + "': file-units"};
            packed |= FILE_UNITS;
        }
        start = end + 1;
    }
    return packed;
}

// A colour as the ABI's packed 0xRRGGBB, from "#rgb", "#rrggbb" or a CSS colour name --
// for a host that wants the number itself (SvgOptions::stroke / background take the
// text directly). Read by the library's own parser, so every wrapper takes the same
// forms. Takes no numeric triple of its own, so its refusal lists only the text forms.
inline Result<std::uint32_t> packed(std::string_view colour) {
    std::string text(colour);
    Vec3 out{};
    if (!::cadaclysm_parse_colour(text.c_str(), out.data()))
        return Error{"colour: a colour is \"#rgb\", \"#rrggbb\" or a CSS colour name, not '" + text + "'"};
    auto byte = [](double v) { return static_cast<std::uint32_t>(std::lround(v * 255.0)); };
    return (byte(out[0]) << 16) | (byte(out[1]) << 8) | byte(out[2]);
}

// A colour SvgOptions::stroke / background take (here and in the kernel's own
// SvgOptions): colour text -- "#rgb", "#rrggbb" or a CSS colour name, any case -- or a
// packed 0xRRGGBB number, each converted implicitly, so `stroke = "navy"` and
// `stroke = 0x000080` both compile. Text is read by the library's own parser when the
// drawing is made (the kernel's parser for a kernel drawing); text it refuses, or a
// number past 0xFFFFFF, is an Error naming the field.
class SvgColour {
public:
    SvgColour(std::uint32_t packed) : number_(packed) {}
    SvgColour(int packed) : number_(packed) {}
    SvgColour(const char* text) : text_(text ? text : ""), is_text_(true) {}
    SvgColour(std::string text) : text_(std::move(text)), is_text_(true) {}
    SvgColour(std::string_view text) : text_(text), is_text_(true) {}

    // True when this colour was given as text.
    bool is_text() const { return is_text_; }
    // The colour text given; empty for a number.
    const std::string& text() const { return text_; }
    // The packed number given; meaningless for text.
    std::int64_t number() const { return number_; }

    bool operator==(const SvgColour& other) const {
        return is_text_ == other.is_text_ && (is_text_ ? text_ == other.text_ : number_ == other.number_);
    }
    bool operator!=(const SvgColour& other) const { return !(*this == other); }

private:
    std::string text_;
    std::int64_t number_ = 0;
    bool is_text_ = false;
};

namespace detail {
// `colour` as 0xRRGGBB: a number range-checked, text through `parse` (the reader's or
// the kernel's own parser). `what` names the field in a refusal; `origin` says whose.
template <typename Parse>
inline Result<std::uint32_t> svg_colour_packed(const SvgColour& colour, const char* what, Parse parse, Origin origin) {
    if (!colour.is_text()) {
        if (colour.number() < 0 || colour.number() > 0xFFFFFF) {
            char hex[32];
            std::snprintf(hex, sizeof hex, "%llX", static_cast<unsigned long long>(colour.number()));
            return Error{std::string(what) + ": a packed colour is 0x000000..0xFFFFFF, not 0x" + hex, origin};
        }
        return static_cast<std::uint32_t>(colour.number());
    }
    Vec3 out{};
    if (!parse(colour.text().c_str(), out.data()))
        return Error{std::string(what) + ": a colour is \"#rgb\", \"#rrggbb\", a CSS colour name or 0xRRGGBB, not '" +
                         colour.text() + "'",
                     origin};
    std::uint32_t r = static_cast<std::uint32_t>(std::lround(out[0] * 255.0));
    std::uint32_t g = static_cast<std::uint32_t>(std::lround(out[1] * 255.0));
    std::uint32_t b = static_cast<std::uint32_t>(std::lround(out[2] * 255.0));
    return (r << 16) | (g << 8) | b;
}
}  // namespace detail

// ---- values -----------------------------------------------------------------------

// What a file (Scene::tolerances) or a kernel solid (blacksmith::Solid::tolerances) declares
// about its own precision: `absolute`, a length in the model's own units, and `angular`, in
// radians -- each nullopt where the source said nothing.
struct Tolerances {
    std::optional<double> absolute;
    std::optional<double> angular;
};
inline bool operator==(const Tolerances& l, const Tolerances& r) { return l.absolute == r.absolute && l.angular == r.angular; }
inline bool operator!=(const Tolerances& l, const Tolerances& r) { return !(l == r); }

// One structured diagnostic: `level` ("info", "warning" or "error"), `code` (a stable short
// snake_case name to match on), `message` (for people), and the `faces`, `edges` and document
// `nodes` it is about. A reader scene's (Scene::diagnostic_entries) and the kernel's
// (blacksmith::Solid::check_diagnostics, blacksmith::Document::diagnostics) are this one type.
struct Diagnostic {
    std::string level;
    std::string code;
    std::string message;
    std::vector<std::uint32_t> faces;
    std::vector<std::uint32_t> edges;
    std::vector<std::string> nodes;
};
inline bool operator==(const Diagnostic& l, const Diagnostic& r) {
    return l.level == r.level && l.code == r.code && l.message == r.message && l.faces == r.faces && l.edges == r.edges &&
           l.nodes == r.nodes;
}
inline bool operator!=(const Diagnostic& l, const Diagnostic& r) { return !(l == r); }

namespace detail {

// The libraries' diagnostics JSON, `[{"level", "code", "message", "faces", "edges", "nodes"}]`,
// read into Diagnostic values; a key it does not know is skipped.
struct DiagnosticsJson {
    std::string_view s;
    std::size_t i = 0;
    std::string why;

    bool bad(const char* what) {
        if (why.empty()) why = std::string(what) + " at byte " + std::to_string(i);
        return false;
    }
    void ws() {
        while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) ++i;
    }
    bool eat(char c) {
        ws();
        if (i < s.size() && s[i] == c) {
            ++i;
            return true;
        }
        return false;
    }
    static void utf8(std::string& out, std::uint32_t cp) {
        if (cp < 0x80) {
            out += static_cast<char>(cp);
        } else if (cp < 0x800) {
            out += static_cast<char>(0xC0 | (cp >> 6));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        } else if (cp < 0x10000) {
            out += static_cast<char>(0xE0 | (cp >> 12));
            out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        } else {
            out += static_cast<char>(0xF0 | (cp >> 18));
            out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
            out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        }
    }
    bool hex4(std::uint32_t& cp) {
        if (i + 4 > s.size()) return bad("a short \\u escape");
        cp = 0;
        for (int k = 0; k < 4; ++k) {
            char c = s[i++];
            cp <<= 4;
            if (c >= '0' && c <= '9') cp |= static_cast<std::uint32_t>(c - '0');
            else if (c >= 'a' && c <= 'f') cp |= static_cast<std::uint32_t>(c - 'a' + 10);
            else if (c >= 'A' && c <= 'F') cp |= static_cast<std::uint32_t>(c - 'A' + 10);
            else return bad("a bad \\u escape");
        }
        return true;
    }
    bool string(std::string& out) {
        if (!eat('"')) return bad("expected text");
        out.clear();
        while (i < s.size()) {
            char c = s[i++];
            if (c == '"') return true;
            if (c != '\\') {
                out += c;
                continue;
            }
            if (i >= s.size()) break;
            char e = s[i++];
            switch (e) {
                case '"': out += '"'; break;
                case '\\': out += '\\'; break;
                case '/': out += '/'; break;
                case 'b': out += '\b'; break;
                case 'f': out += '\f'; break;
                case 'n': out += '\n'; break;
                case 'r': out += '\r'; break;
                case 't': out += '\t'; break;
                case 'u': {
                    std::uint32_t cp = 0;
                    if (!hex4(cp)) return false;
                    if (cp >= 0xD800 && cp < 0xDC00 && i + 1 < s.size() && s[i] == '\\' && s[i + 1] == 'u') {
                        std::size_t back = i;
                        i += 2;
                        std::uint32_t lo = 0;
                        if (!hex4(lo)) return false;
                        if (lo >= 0xDC00 && lo < 0xE000) cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                        else i = back;
                    }
                    utf8(out, cp);
                    break;
                }
                default: return bad("a bad escape");
            }
        }
        return bad("unterminated text");
    }
    bool index(std::uint32_t& out) {
        ws();
        std::size_t start = i;
        std::uint64_t v = 0;
        while (i < s.size() && s[i] >= '0' && s[i] <= '9') {
            v = v * 10 + static_cast<std::uint64_t>(s[i++] - '0');
            if (v > 0xFFFFFFFFull) return bad("an index past 32 bits");
        }
        if (i == start) return bad("expected an index");
        out = static_cast<std::uint32_t>(v);
        return true;
    }
    template <class F>
    bool list(F&& item) {
        if (!eat('[')) return bad("expected `[`");
        if (eat(']')) return true;
        do {
            if (!item()) return false;
        } while (eat(','));
        return eat(']') || bad("expected `,` or `]`");
    }
    bool skip(int depth) {
        if (depth > 64) return bad("nested too deep");
        ws();
        if (i >= s.size()) return bad("the text ends");
        char c = s[i];
        std::string ignored;
        if (c == '"') return string(ignored);
        if (c == '[') return list([&] { return skip(depth + 1); });
        if (c == '{') {
            ++i;
            if (eat('}')) return true;
            do {
                if (!string(ignored) || !eat(':') || !skip(depth + 1)) return bad("a bad object");
            } while (eat(','));
            return eat('}') || bad("expected `,` or `}`");
        }
        std::size_t start = i;
        while (i < s.size() && s[i] != '\0' && std::strchr("+-.0123456789eEtruefalsn", s[i]) != nullptr) ++i;
        return i > start || bad("an unexpected character");
    }
    bool entry(Diagnostic& d) {
        if (!eat('{')) return bad("expected `{`");
        if (eat('}')) return true;
        do {
            std::string key;
            if (!string(key) || !eat(':')) return bad("expected a key");
            bool ok;
            if (key == "level") ok = string(d.level);
            else if (key == "code") ok = string(d.code);
            else if (key == "message") ok = string(d.message);
            else if (key == "faces") ok = list([&] { std::uint32_t v = 0; return index(v) && (d.faces.push_back(v), true); });
            else if (key == "edges") ok = list([&] { std::uint32_t v = 0; return index(v) && (d.edges.push_back(v), true); });
            else if (key == "nodes") ok = list([&] { std::string v; return string(v) && (d.nodes.push_back(std::move(v)), true); });
            else ok = skip(0);
            if (!ok) return false;
        } while (eat(','));
        return eat('}') || bad("expected `,` or `}`");
    }
};

}  // namespace detail

// The entries of the libraries' diagnostics JSON (Scene::diagnostics_json,
// blacksmith::Diagnostics::json), `[{"level", "code", "message", "faces", "edges", "nodes"}]`.
// Refused, naming the byte, for text that is not that.
inline Result<std::vector<Diagnostic>> parse_diagnostics(std::string_view json) {
    detail::DiagnosticsJson p{json};
    std::vector<Diagnostic> out;
    bool ok = p.list([&] {
        Diagnostic d;
        if (!p.entry(d)) return false;
        out.push_back(std::move(d));
        return true;
    });
    p.ws();
    if (ok && p.i != json.size()) ok = p.bad("trailing text");
    if (!ok) return Error{"diagnostics: not valid JSON (" + p.why + ")", Origin::reader};
    return out;
}

// An axis-aligned box, or all zeros where there was nothing to bound.
struct Bounds {
    std::array<float, 3> min{};
    std::array<float, 3> max{};

    // Whether this is the all-zero box the ABI uses for "nothing here".
    bool is_empty() const noexcept {
        return min == std::array<float, 3>{} && max == std::array<float, 3>{};
    }
    std::array<float, 3> size() const noexcept { return {max[0] - min[0], max[1] - min[1], max[2] - min[2]}; }
    std::array<float, 3> centre() const noexcept {
        return {(min[0] + max[0]) / 2, (min[1] + max[1]) / 2, (min[2] + max[2]) / 2};
    }
    bool operator==(const Bounds& other) const noexcept { return min == other.min && max == other.max; }
    bool operator!=(const Bounds& other) const noexcept { return !(*this == other); }
};

// Bounds in `double`: the same box, unnarrowed. All zeros where there was nothing to
// bound.
struct Bounds64 {
    std::array<double, 3> min{};
    std::array<double, 3> max{};

    bool is_empty() const noexcept {
        return min == std::array<double, 3>{} && max == std::array<double, 3>{};
    }
    std::array<double, 3> size() const noexcept { return {max[0] - min[0], max[1] - min[1], max[2] - min[2]}; }
    std::array<double, 3> centre() const noexcept {
        return {(min[0] + max[0]) / 2, (min[1] + max[1]) / 2, (min[2] + max[2]) / 2};
    }
    bool operator==(const Bounds64& other) const noexcept { return min == other.min && max == other.max; }
    bool operator!=(const Bounds64& other) const noexcept { return !(*this == other); }
};

// One thing the file said about a node. `value` holds the alternative `kind` names:
// a string for text, list and reference; int64 for integer; double for real; bool
// for boolean; monostate for none.
struct Attribute {
    std::string name;
    ValueKind kind = ValueKind::none;
    std::variant<std::monostate, std::string, std::int64_t, double, bool> value;

    // The value rendered for display, as the library's own Rust Display does.
    std::string text() const {
        if (const auto* s = std::get_if<std::string>(&value)) return *s;
        if (const auto* i = std::get_if<std::int64_t>(&value)) return std::to_string(*i);
        if (const auto* d = std::get_if<double>(&value)) return detail::real_text(*d);
        if (const auto* b = std::get_if<bool>(&value)) return *b ? "true" : "false";
        return "";
    }
};

// How open() and open_memory() read a file. `convention` is a Convention, optionally
// OR'd with FILE_UNITS and UV_WORLD. `schema` names an EXPRESS schema (.exp file or a
// directory of them) beyond the built-in ones. `name` is what open_memory calls the
// scene (Scene::path).
struct OpenOptions {
    std::optional<std::string> schema;
    std::uint32_t convention = 0;
    bool colors = false;
    double source_metres_per_unit = 0.0;
    std::string name = "<memory>";
    // A lightmap atlas that many texels on a side, read back as `Node::lightmap_uvs`; 0 for none.
    std::uint32_t lightmap_resolution = 0;
    // Recognize every B-rep body the scene hands out (`Node::brep`) at this tolerance, as
    // `Brep::recognize` would: NURBS planes, cylinders, cones, spheres and tori, and line, circle
    // and ellipse edge curves, come back exact. 0 (the default) is off; 1e-6 is the usual ask.
    // Meshes are unchanged. A negative, NaN or infinite tolerance makes open() fail.
    double recognize_tolerance = 0.0;
    // Heal every B-rep body the scene hands out (`Node::brep`) through this pipeline (OCCT's
    // DE_ShapeFixParameters): JSON, a list of steps or {"name": ..., "steps": [...]}, each
    // {"op": ..., parameters} with `op` one of sew, heal, recognize, convert_to_nurbs,
    // convert_to_revolution and restrict_bsplines -- the same records as the kernel's
    // Solid::process. Done for every body on first ask and kept, after recognize_tolerance's
    // recognition where both are set; meshes are unchanged. A body a step refuses is handed out
    // as read. nullopt (the default) or empty is off; text that does not parse, an unknown
    // operator or parameter makes open() fail.
    std::optional<std::string> heal;
};

inline Result<Scene> open(const std::string& path, const OpenOptions& options = OpenOptions());
inline Result<Scene> open_memory(const void* data, std::size_t size, const std::string& format,
                                 const OpenOptions& options = OpenOptions());

// ---- borrowed views -----------------------------------------------------------------

// Triangles in memory of our own: what Mesh::copy() returns, safe to outlive anything.
struct MeshData {
    std::vector<float> positions;  // 3 a vertex
    std::vector<float> normals;    // 3 a vertex, or empty
    std::vector<float> uvs;        // 2 a vertex, or empty
    std::vector<float> colors;     // 4 a vertex (RGBA 0..1), or empty
    std::vector<std::uint32_t> indices;

    std::size_t vertex_count() const noexcept { return positions.size() / 3; }
    std::size_t triangle_count() const noexcept { return indices.size() / 3; }
};

// A node's triangles, in its own frame, borrowed from the scene: valid until the
// scene closes. copy() for arrays that must outlive it.
class Mesh {
public:
    Span<const float> positions() const { return floats(raw().positions, 3); }
    Span<const float> normals() const { return floats(raw().normals, 3); }
    // Only with UV_WORLD in the convention, and only where the reader made some.
    Span<const float> uvs() const { return floats(raw().uvs, 2); }
    // Only with OpenOptions::colors, on a body painted in more than one colour.
    Span<const float> colors() const { return floats(raw().colors, 4); }
    Span<const std::uint32_t> indices() const {
        const CadaclysmMesh& r = raw();
        return r.indices ? Span<const std::uint32_t>(r.indices, r.index_count) : Span<const std::uint32_t>();
    }
    std::uint32_t vertex_count() const { return raw().vertex_count; }
    std::uint32_t index_count() const { return raw().index_count; }
    std::uint32_t triangle_count() const { return raw().index_count / 3; }
    bool empty() const { return raw().index_count == 0; }

    MeshData copy() const {
        MeshData out;
        auto take = [](std::vector<float>& to, Span<const float> from) { to.assign(from.begin(), from.end()); };
        take(out.positions, positions());
        take(out.normals, normals());
        take(out.uvs, uvs());
        take(out.colors, colors());
        Span<const std::uint32_t> i = indices();
        out.indices.assign(i.begin(), i.end());
        return out;
    }

private:
    friend class Node;
    Mesh(detail::Ref<detail::SceneState> scene, const CadaclysmMesh& data) : scene_(std::move(scene)), raw_(data) {}
    const CadaclysmMesh& raw() const {
        scene_.get("Mesh");
        return raw_;
    }
    Span<const float> floats(const float* p, std::size_t per_vertex) const {
        return p ? Span<const float>(p, static_cast<std::size_t>(raw_.vertex_count) * per_vertex) : Span<const float>();
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmMesh raw_;
};

// Triangles in `double`, in memory of our own: what Mesh64::copy() returns, safe to
// outlive anything. Colours stay `float` (RGBA in 0..1 needs no more).
struct MeshData64 {
    std::vector<double> positions;  // 3 a vertex
    std::vector<double> normals;    // 3 a vertex, or empty
    std::vector<double> uvs;        // 2 a vertex, or empty
    std::vector<float> colors;      // 4 a vertex (RGBA 0..1), or empty
    std::vector<std::uint32_t> indices;

    std::size_t vertex_count() const noexcept { return positions.size() / 3; }
    std::size_t triangle_count() const noexcept { return indices.size() / 3; }
};

// Mesh in `double`: the node's own mesh, **lent as it is** rather than narrowed the
// way Mesh is -- the same triangles and indices, Mesh's `float` positions being
// exactly these narrowed. For a caller that uses the mesh as geometry (an exporter, a
// measurement, a solver) and wants the file's own coordinates, which `float` cannot
// hold far from the origin. Colours stay `float`.
//
// **A forget drops it.** Scene::forget_meshes frees the document's own mesh these
// pointers borrow: read none of them after a forget; ask again and the mesh is built
// again. Mesh's pointers survive a forget, its `float` copy being kept separately.
// raw() checks the scene is still open, the same check Mesh makes, and a checked build
// also counts the forgets: a Mesh64 read after one reports a stale view instead of
// reading freed memory. An unchecked build does not, so it is undefined behaviour
// there, exactly as the C ABI documents.
class Mesh64 {
public:
    Span<const double> positions() const { return doubles(raw().positions, 3); }
    Span<const double> normals() const { return doubles(raw().normals, 3); }
    Span<const double> uvs() const { return doubles(raw().uvs, 2); }
    // Four floats a vertex, RGBA -- still `float`: CadaclysmMesh64::colors says RGBA
    // in 0..1 needs no more precision.
    Span<const float> colors() const {
        const CadaclysmMesh64& r = raw();
        return r.colors ? Span<const float>(r.colors, static_cast<std::size_t>(r.vertex_count) * 4) : Span<const float>();
    }
    Span<const std::uint32_t> indices() const {
        const CadaclysmMesh64& r = raw();
        return r.indices ? Span<const std::uint32_t>(r.indices, r.index_count) : Span<const std::uint32_t>();
    }
    std::uint32_t vertex_count() const { return raw().vertex_count; }
    std::uint32_t index_count() const { return raw().index_count; }
    std::uint32_t triangle_count() const { return raw().index_count / 3; }
    bool empty() const { return raw().index_count == 0; }

    MeshData64 copy() const {
        MeshData64 out;
        auto take_d = [](std::vector<double>& to, Span<const double> from) { to.assign(from.begin(), from.end()); };
        take_d(out.positions, positions());
        take_d(out.normals, normals());
        take_d(out.uvs, uvs());
        Span<const float> c = colors();
        out.colors.assign(c.begin(), c.end());
        Span<const std::uint32_t> i = indices();
        out.indices.assign(i.begin(), i.end());
        return out;
    }

private:
    friend class Node;
    Mesh64(detail::Ref<detail::SceneState> scene, const CadaclysmMesh64& data, std::uint64_t forgets)
        : scene_(std::move(scene)), raw_(data) {
#if CADACLYSM_CHECKED
        forgets_ = forgets;
#else
        (void)forgets;
#endif
    }
    const CadaclysmMesh64& raw() const {
#if CADACLYSM_CHECKED
        const detail::SceneState& state = scene_.get("Mesh64");
        if (state.forgets != forgets_) {
            detail::bad_access("Mesh64",
                               "stale view: the scene has forgotten its meshes since, freeing the document's own "
                               "mesh this lends (ask the node again)");
        }
#else
        scene_.get("Mesh64");
#endif
        return raw_;
    }
    Span<const double> doubles(const double* p, std::size_t per_vertex) const {
        return p ? Span<const double>(p, static_cast<std::size_t>(raw_.vertex_count) * per_vertex) : Span<const double>();
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmMesh64 raw_;
#if CADACLYSM_CHECKED
    // The scene's forget count when this was made; see SceneState::forgets.
    std::uint64_t forgets_ = 0;
#endif
};

// A node's feature edges or free curves as runs of points, borrowed from the scene.
class Polylines {
public:
    Span<const float> positions() const {  // 3 a point
        const CadaclysmPolylines& r = raw();
        return r.positions ? Span<const float>(r.positions, static_cast<std::size_t>(r.vertex_count) * 3)
                           : Span<const float>();
    }
    Span<const std::uint32_t> counts() const {  // points in each run
        const CadaclysmPolylines& r = raw();
        return r.counts ? Span<const std::uint32_t>(r.counts, r.polyline_count) : Span<const std::uint32_t>();
    }
    std::uint32_t polyline_count() const { return raw().polyline_count; }
    std::uint32_t vertex_count() const { return raw().vertex_count; }
    bool empty() const { return raw().polyline_count == 0; }

    // Indices into positions() making line-segment endpoint pairs: a run of n points
    // is n - 1 segments; a one-point run is a point and gives none.
    std::vector<std::uint32_t> segment_indices() const {
        std::vector<std::uint32_t> out;
        std::uint32_t start = 0;
        for (std::uint32_t n : counts()) {
            for (std::uint32_t k = 1; k < n; ++k) {
                out.push_back(start + k - 1);
                out.push_back(start + k);
            }
            start += n;
        }
        return out;
    }

    // The endpoint pairs themselves, 3 floats a point.
    std::vector<float> segments() const {
        Span<const float> p = positions();
        std::vector<float> out;
        for (std::uint32_t i : segment_indices()) out.insert(out.end(), p.begin() + 3 * i, p.begin() + 3 * i + 3);
        return out;
    }

private:
    friend class Node;
    Polylines(detail::Ref<detail::SceneState> scene, const CadaclysmPolylines& data) : scene_(std::move(scene)), raw_(data) {}
    const CadaclysmPolylines& raw() const {
        scene_.get("Polylines");
        return raw_;
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmPolylines raw_;
};

// A Beziers in memory of your own, safe to outlive the scene: what Beziers::copy() returns.
struct BeziersData {
    std::vector<float> points;   // 3 a control point, 4 a curve
    std::vector<float> weights;  // 1 a control point, 4 a curve

    std::uint32_t count() const noexcept { return static_cast<std::uint32_t>(weights.size() / 4); }
};

// Edges, curves or isocurves as cubic Bézier curves, exact where the file's curves
// were, where Polylines are their chords: points() is four control points a curve,
// three floats each (count * 12); weights() one a control point (count * 4), all ones
// for a polynomial curve and the weights that make a circular arc exact for a rational
// one. Views into the scene, like Polylines.
class Beziers {
public:
    Span<const float> points() const {
        const CadaclysmBeziers& r = raw();
        return r.points ? Span<const float>(r.points, static_cast<std::size_t>(r.count) * 12) : Span<const float>();
    }
    Span<const float> weights() const {
        const CadaclysmBeziers& r = raw();
        return r.weights ? Span<const float>(r.weights, static_cast<std::size_t>(r.count) * 4) : Span<const float>();
    }
    std::uint32_t count() const { return raw().count; }
    bool empty() const { return raw().count == 0; }

    // The same arrays in memory of your own, safe to keep after the scene closes.
    BeziersData copy() const {
        BeziersData out;
        Span<const float> p = points();
        Span<const float> w = weights();
        out.points.assign(p.begin(), p.end());
        out.weights.assign(w.begin(), w.end());
        return out;
    }

private:
    friend class Node;
    Beziers(detail::Ref<detail::SceneState> scene, const CadaclysmBeziers& data) : scene_(std::move(scene)), raw_(data) {}
    const CadaclysmBeziers& raw() const {
        scene_.get("Beziers");
        return raw_;
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmBeziers raw_;
};

// A Beziers64 in memory of your own, safe to outlive the scene: what Beziers64::copy()
// returns.
struct BeziersData64 {
    std::vector<double> points;   // 3 a control point, 4 a curve
    std::vector<double> weights;  // 1 a control point, 4 a curve

    std::uint32_t count() const noexcept { return static_cast<std::uint32_t>(weights.size() / 4); }
};

// Beziers in `double`: the same segments, in the same order -- Beziers' `float`
// points and weights being exactly these narrowed. Borrowed from the scene until it
// closes, like Beziers; unlike Mesh64, unaffected by a forget (the beziers are not
// part of the document's mesh cache).
class Beziers64 {
public:
    Span<const double> points() const {
        const CadaclysmBeziers64& r = raw();
        return r.points ? Span<const double>(r.points, static_cast<std::size_t>(r.count) * 12) : Span<const double>();
    }
    Span<const double> weights() const {
        const CadaclysmBeziers64& r = raw();
        return r.weights ? Span<const double>(r.weights, static_cast<std::size_t>(r.count) * 4) : Span<const double>();
    }
    std::uint32_t count() const { return raw().count; }
    bool empty() const { return raw().count == 0; }

    // The same arrays in memory of your own, safe to keep after the scene closes.
    BeziersData64 copy() const {
        BeziersData64 out;
        Span<const double> p = points();
        Span<const double> w = weights();
        out.points.assign(p.begin(), p.end());
        out.weights.assign(w.begin(), w.end());
        return out;
    }

private:
    friend class Node;
    Beziers64(detail::Ref<detail::SceneState> scene, const CadaclysmBeziers64& data) : scene_(std::move(scene)), raw_(data) {}
    const CadaclysmBeziers64& raw() const {
        scene_.get("Beziers64");
        return raw_;
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmBeziers64 raw_;
};

// What a node turned out to be for a physics engine: a box, sphere, capsule or
// cylinder where one fits within error, else a convex hull. frame (column-major)
// and half_extent are always the true oriented box. Plain data, copied out.
struct Collision {
    std::uint32_t shape = 0;  // 0 none, 1 box, 2 sphere, 3 capsule, 4 cylinder, 5 hull
    std::uint32_t confidence = 0;
    std::uint32_t axis = 0;
    std::array<double, 16> frame{};
    std::array<double, 3> half_extent{};
    double radius = 0;
    double height = 0;
    double error = 0;
    std::uint32_t hull_vertex_count = 0;
    std::uint32_t hull_index_count = 0;

    // "none", "box", "sphere", "capsule", "cylinder" or "hull".
    std::string_view shape_name() const noexcept {
        static constexpr std::string_view names[] = {"none", "box", "sphere", "capsule", "cylinder", "hull"};
        return shape < 6 ? names[shape] : std::string_view("?");
    }
};

// A part's PBR metallic-roughness material, as glTF 2.0 defines one (Node::material), as
// Python's Material. Plain data, copied out.
//
// `base_color` is the base colour factor, RGBA in linear light (glTF's own space; the node's
// colour() is the same factor in display space). `base_color_image` is the Scene::image index
// the base colour texture reads, or nothing for an untextured material (and for a texture
// whose image the library does not read, such as WebP). The texture reads texture coordinates
// set `base_color_uv_set` (0 the mesh's uvs) through KHR_texture_transform: `uv_offset`,
// `uv_rotation` (radians) and `uv_scale`. The alpha mode, wraps and filters are the library's
// numbers (CADACLYSM_ALPHA_*, CADACLYSM_WRAP_*, CADACLYSM_FILTER_*); their *_name() is
// Python's word: alpha "opaque", "mask" (cut below `alpha_cutoff`) or "blend"; wraps
// "repeat", "mirrored_repeat" or "clamp_to_edge"; filters "linear" or "nearest" -- a number
// past those as its digits, as Python gives it.
struct Material {
    std::string name;
    std::array<float, 4> base_color{};
    float metallic = 0;
    float roughness = 0;
    std::uint32_t alpha_mode = CADACLYSM_ALPHA_OPAQUE;
    float alpha_cutoff = 0.5f;
    bool double_sided = false;
    std::optional<std::uint32_t> base_color_image;
    std::uint32_t base_color_uv_set = 0;
    std::array<float, 2> uv_offset{};
    float uv_rotation = 0;
    std::array<float, 2> uv_scale{1.0f, 1.0f};
    std::uint32_t wrap_u = CADACLYSM_WRAP_REPEAT;
    std::uint32_t wrap_v = CADACLYSM_WRAP_REPEAT;
    std::uint32_t mag_filter = CADACLYSM_FILTER_LINEAR;
    std::uint32_t min_filter = CADACLYSM_FILTER_LINEAR;

    std::string alpha_mode_name() const { return word(alpha_mode, {"opaque", "mask", "blend"}); }
    std::string wrap_u_name() const { return word(wrap_u, {"repeat", "mirrored_repeat", "clamp_to_edge"}); }
    std::string wrap_v_name() const { return word(wrap_v, {"repeat", "mirrored_repeat", "clamp_to_edge"}); }
    std::string mag_filter_name() const { return word(mag_filter, {"linear", "nearest", ""}); }
    std::string min_filter_name() const { return word(min_filter, {"linear", "nearest", ""}); }

private:
    static std::string word(std::uint32_t value, const std::array<const char*, 3>& words) {
        if (value < words.size() && words[value][0] != '\0') return words[value];
        return std::to_string(value);
    }
};

// An image a material names (Scene::image), encoded as the file held it, as Python's
// Image: `data` the PNG, JPEG, WebP or KTX2 bytes (copied out), `mime` "image/png", "image/jpeg", "image/webp" or "image/ktx2" (for
// an image the library does not read, what the file declared), `name` its name in the file.
struct Image {
    std::vector<std::uint8_t> data;
    std::string mime;
    std::string name;
};

// A node's convex hull for a physics engine, as triangles. A view into the scene,
// like Polylines.
class CollisionHull {
public:
    Span<const float> positions() const {  // 3 a vertex
        const CadaclysmCollisionHull& r = raw();
        return r.positions ? Span<const float>(r.positions, static_cast<std::size_t>(r.vertex_count) * 3) : Span<const float>();
    }
    Span<const std::uint32_t> indices() const {  // 3 a triangle
        const CadaclysmCollisionHull& r = raw();
        return r.indices ? Span<const std::uint32_t>(r.indices, r.index_count) : Span<const std::uint32_t>();
    }
    std::uint32_t vertex_count() const { return raw().vertex_count; }
    std::uint32_t index_count() const { return raw().index_count; }
    bool empty() const { return raw().vertex_count == 0; }

private:
    friend class Node;
    CollisionHull(detail::Ref<detail::SceneState> scene, const CadaclysmCollisionHull& data) : scene_(std::move(scene)), raw_(data) {}
    const CadaclysmCollisionHull& raw() const {
        scene_.get("CollisionHull");
        return raw_;
    }

    detail::Ref<detail::SceneState> scene_;
    CadaclysmCollisionHull raw_;
};

// One trimmed face: its surface (kind, frame, domain, kind-dependent scalars) and the
// loops that cut it. The spans borrow from the scene, as Surfaces does.
struct Face {
    std::uint32_t kind = 0;  // see CadaclysmFace in cadaclysm.h
    bool reversed = false;
    bool transposed = false;
    std::array<float, 3> origin{}, ax{}, ay{}, az{};
    std::array<float, 4> domain{}, scalars{};
    std::vector<Span<const float>> loops;  // each ring: 2 floats (u, v) a point
    Span<const float> profile;             // 4 floats a row
    Span<const float> profile2;            // 4 floats a row
    Span<const float> nurbs;
};

// A part's faces as surfaces and trims, borrowed from the scene.
class Surfaces {
public:
    const std::vector<Face>& faces() const {
        scene_.get("Surfaces");
        return faces_;
    }
    std::size_t size() const { return faces().size(); }
    bool empty() const { return faces().empty(); }

private:
    friend class Node;
    Surfaces(detail::Ref<detail::SceneState> scene, std::vector<Face> built)
        : scene_(std::move(scene)), faces_(std::move(built)) {}

    detail::Ref<detail::SceneState> scene_;
    std::vector<Face> faces_;
};

// Whether a B-rep's faces make a manifold, and whether it is closed.
struct Manifold {
    std::uint32_t faces = 0;
    std::uint32_t edges = 0;
    std::uint32_t vertices = 0;
    std::uint32_t boundary_edges = 0;
    std::uint32_t non_manifold_edges = 0;
    std::uint32_t non_manifold_vertices = 0;
    bool is_manifold = false;
    bool is_closed = false;
};

namespace detail {
inline Manifold manifold_of(const std::uint32_t (&row)[8]) {
    Manifold m;
    m.faces = row[0];
    m.edges = row[1];
    m.vertices = row[2];
    m.boundary_edges = row[3];
    m.non_manifold_edges = row[4];
    m.non_manifold_vertices = row[5];
    m.is_manifold = row[6] != 0;
    m.is_closed = row[7] != 0;
    return m;
}
}  // namespace detail

// What Brep::sewed did, as plain data: the edges it joined (pairs), the free
// edges before and after, how many groups of free edges between the same two
// vertices it left free (refused: too far apart for the tolerance, or more than
// two), the widest gap it sewed, and the two tolerances it used.
struct SewReport {
    std::uint32_t pairs = 0;
    std::uint32_t free_before = 0;
    std::uint32_t free_after = 0;
    std::uint32_t refused = 0;
    double worst_gap = 0.0;
    double tolerance = 0.0;
    double vertex = 0.0;
};

// One free edge (a side only one face bounds), a row of HealthReport::free_edges: its
// `trim` (the face's side), the `edge` it lies on (nullopt for a side with no edge), the
// `face` and free `wire` it is on, its nearest `partner` -- a row of free_edges, nullopt if
// there is none -- how many of its two ends it `shared_ends` with that partner (2 is what
// Brep::sewed joins), its `length` and the `gap` to the partner (infinite without one).
struct FreeEdge {
    std::uint32_t trim = 0;
    std::optional<std::uint32_t> edge;
    std::uint32_t face = 0;
    std::uint32_t wire = 0;
    std::optional<std::uint32_t> partner;
    std::uint32_t shared_ends = 0;
    double length = 0.0;
    double gap = 0.0;
};

// A chain of free edges end to end: the rows `first` to `first + count` of
// HealthReport::free_edges, whether it `closed` on itself, its total `length` and the
// `widest_gap` from any of its edges to a partner.
struct FreeWire {
    std::uint32_t first = 0;
    std::uint32_t count = 0;
    bool closed = false;
    double length = 0.0;
    double widest_gap = 0.0;
};

// Something below the tolerance: `kind` is "short_edge", "collapsed_edge", "sliver_face",
// "tiny_face", "tiny_body" or "small_hole"; `index` its edge, face, body or loop number;
// `size` how small.
struct SmallFeature {
    std::string kind;
    std::uint32_t index = 0;
    double size = 0.0;
};

// What a mesh of the body shows (Brep::health with `mesh`): whether it is `watertight`,
// how many mesh edges are `open` or `folded`, how many `crossings`, and the brep `edges`
// it cracks along. Only a closed body is counted: an open one's census is empty by design.
struct Cracks {
    bool watertight = false;
    std::uint32_t open = 0;
    std::uint32_t folded = 0;
    std::uint32_t crossings = 0;
    std::vector<std::uint32_t> edges;
};

// What is wrong with a body, as plain data (Brep::health): the `tolerance` and `rounding`
// it judged at and the body's `extent`; the free edges, their wires, the features below
// the tolerance; the loose edges (`worst_loose` the widest gap); what sewing would do
// (`sew_pairs` joined, `sew_refused`, `sew_worst_gap`); and, if asked for with `mesh`, the
// mesh's `cracks` (nullopt otherwise). `worst_gap` is the widest gap between a free edge
// and its partner.
struct HealthReport {
    double tolerance = 0.0;
    double rounding = 0.0;
    double extent = 0.0;
    std::vector<FreeEdge> free_edges;
    std::vector<FreeWire> wires;
    std::vector<SmallFeature> small;
    std::uint32_t loose_edges = 0;
    double worst_loose = 0.0;
    std::uint32_t sew_pairs = 0;
    std::uint32_t sew_refused = 0;
    double sew_worst_gap = 0.0;
    std::optional<Cracks> cracks;
    double worst_gap = 0.0;

    // The free edges of wire number `wire`, in order; refused for a wire there is not.
    Result<std::vector<FreeEdge>> wire_edges(std::uint32_t wire) const {
        if (wire >= wires.size()) {
            return Error{"wire_edges: wire " + std::to_string(wire) + " is not one of the " + std::to_string(wires.size()),
                         Origin::reader};
        }
        const FreeWire& w = wires[wire];
        std::size_t first = std::min<std::size_t>(w.first, free_edges.size());
        std::size_t last = std::min<std::size_t>(first + w.count, free_edges.size());
        return std::vector<FreeEdge>(free_edges.begin() + static_cast<std::ptrdiff_t>(first),
                                     free_edges.begin() + static_cast<std::ptrdiff_t>(last));
    }
};

// One small feature Brep::healed removed: its `kind` (as SmallFeature::kind), its `index`
// in the input (the edge, face or loop number health() gave it), its `size`, and how far
// the vertices it merged `moved`.
struct HealFix {
    std::string kind;
    std::uint32_t index = 0;
    double size = 0.0;
    double moved = 0.0;
};

// One small feature Brep::healed left, and why: `kind` and `index` as in HealFix; `why` is
// "would_empty_loop", "closed", "seam", "chain", "neighbours_part", "uneven",
// "non_manifold", "has_holes", "body_guard", "toggled" or "unsupported"; `figure` the
// chain's width or the neighbours' gap, else 0.
struct HealRefusal {
    std::string kind;
    std::uint32_t index = 0;
    std::string why;
    double figure = 0.0;
};

// What Brep::healed did, as plain data: the `tolerance` it healed at, the furthest any
// trim `moved`, whether the body guard refused fixes (`guarded`), the `fixes` made and
// the features `refused`; and the body's health before and after at that tolerance -- its
// small features, free edges, whether it is closed, and its non-manifold edges.
struct HealReport {
    double tolerance = 0.0;
    double moved = 0.0;
    bool guarded = false;
    std::vector<HealFix> fixes;
    std::vector<HealRefusal> refused;
    std::uint32_t small_before = 0;
    std::uint32_t small_after = 0;
    std::uint32_t free_before = 0;
    std::uint32_t free_after = 0;
    bool closed_before = false;
    bool closed_after = false;
    std::uint32_t nonmanifold_before = 0;
    std::uint32_t nonmanifold_after = 0;
};

namespace detail {
// The kinds a SmallFeature, HealFix or HealRefusal names, by the C ABI's number; the
// reasons a HealRefusal gives, likewise.
inline constexpr const char* HEALTH_KINDS[6] = {"short_edge", "collapsed_edge", "sliver_face", "tiny_face", "tiny_body", "small_hole"};
inline constexpr const char* HEAL_WHYS[11] = {"would_empty_loop", "closed",       "seam",       "chain",   "neighbours_part", "uneven",
                                              "non_manifold",     "has_holes",    "body_guard", "toggled", "unsupported"};

// Brep::healed's switches as the C ABI's flag bits: 1 edges, 2 faces, 4 holes.
inline std::uint32_t heal_flags(bool edges, bool faces, bool holes) {
    return (edges ? 1u : 0u) | (faces ? 2u : 0u) | (holes ? 4u : 0u);
}

inline Result<std::string> health_kind(std::uint32_t kind, const char* call) {
    if (kind >= 6) return Error{std::string(call) + ": kind " + std::to_string(kind) + " is not one of the six", Origin::reader};
    return std::string(HEALTH_KINDS[kind]);
}

// The flat rows of cadaclysm_brep_health_summary and the row readers, in their order:
// counts (18) and sizes (8); free edges 6 ids and 2 sizes a row; wires 3 and 2; small
// features 2 and 1; the crack edges. cracks is read only where counts[12] says meshed.
inline Result<HealthReport> health_report(const std::uint32_t (&counts)[18], const double (&sizes)[8],
                                          const std::vector<std::uint32_t>& free_ids, const std::vector<double>& free_sizes,
                                          const std::vector<std::uint32_t>& wire_runs, const std::vector<double>& wire_sizes,
                                          const std::vector<std::uint32_t>& small_items, const std::vector<double>& small_sizes,
                                          const std::vector<std::uint32_t>& crack_edges) {
    HealthReport r;
    r.tolerance = sizes[0];
    r.rounding = sizes[1];
    r.extent = sizes[2];
    r.worst_gap = sizes[3];
    r.worst_loose = sizes[4];
    r.sew_worst_gap = sizes[5];
    r.loose_edges = counts[9];
    r.sew_pairs = counts[10];
    r.sew_refused = counts[11];
    std::size_t free_count = std::min(free_ids.size() / 6, free_sizes.size() / 2);
    r.free_edges.reserve(free_count);
    for (std::size_t i = 0; i < free_count; ++i) {
        FreeEdge e;
        e.trim = free_ids[6 * i];
        if (free_ids[6 * i + 1] != NONE) e.edge = free_ids[6 * i + 1];
        e.face = free_ids[6 * i + 2];
        e.wire = free_ids[6 * i + 3];
        if (free_ids[6 * i + 4] != NONE) e.partner = free_ids[6 * i + 4];
        e.shared_ends = free_ids[6 * i + 5];
        e.length = free_sizes[2 * i];
        e.gap = free_sizes[2 * i + 1];
        r.free_edges.push_back(e);
    }
    std::size_t wire_count = std::min(wire_runs.size() / 3, wire_sizes.size() / 2);
    r.wires.reserve(wire_count);
    for (std::size_t i = 0; i < wire_count; ++i) {
        FreeWire w;
        w.first = wire_runs[3 * i];
        w.count = wire_runs[3 * i + 1];
        w.closed = wire_runs[3 * i + 2] != 0;
        w.length = wire_sizes[2 * i];
        w.widest_gap = wire_sizes[2 * i + 1];
        r.wires.push_back(w);
    }
    std::size_t small_count = std::min(small_items.size() / 2, small_sizes.size());
    r.small.reserve(small_count);
    for (std::size_t i = 0; i < small_count; ++i) {
        Result<std::string> kind = health_kind(small_items[2 * i], "health");
        if (!kind) return kind.error();
        SmallFeature s;
        s.kind = std::move(kind).value();
        s.index = small_items[2 * i + 1];
        s.size = small_sizes[i];
        r.small.push_back(std::move(s));
    }
    if (counts[12] == 1) {
        Cracks c;
        c.watertight = counts[13] != 0;
        c.open = counts[14];
        c.folded = counts[15];
        c.crossings = counts[16];
        c.edges = crack_edges;
        r.cracks = std::move(c);
    }
    return r;
}

// The flat rows of cadaclysm_brep_heal_summary and the row readers, in their order:
// counts (11) and sizes (2); fixes 2 items and 2 sizes a row; refusals 3 items and 1 size.
inline Result<HealReport> heal_report(const std::uint32_t (&counts)[11], const double (&sizes)[2],
                                      const std::vector<std::uint32_t>& fix_items, const std::vector<double>& fix_sizes,
                                      const std::vector<std::uint32_t>& refused_items, const std::vector<double>& refused_sizes) {
    HealReport r;
    r.tolerance = sizes[0];
    r.moved = sizes[1];
    r.guarded = counts[2] != 0;
    r.small_before = counts[3];
    r.small_after = counts[4];
    r.free_before = counts[5];
    r.free_after = counts[6];
    r.closed_before = counts[7] != 0;
    r.closed_after = counts[8] != 0;
    r.nonmanifold_before = counts[9];
    r.nonmanifold_after = counts[10];
    std::size_t fix_count = std::min(fix_items.size() / 2, fix_sizes.size() / 2);
    r.fixes.reserve(fix_count);
    for (std::size_t i = 0; i < fix_count; ++i) {
        Result<std::string> kind = health_kind(fix_items[2 * i], "healed");
        if (!kind) return kind.error();
        HealFix f;
        f.kind = std::move(kind).value();
        f.index = fix_items[2 * i + 1];
        f.size = fix_sizes[2 * i];
        f.moved = fix_sizes[2 * i + 1];
        r.fixes.push_back(std::move(f));
    }
    std::size_t refused_count = std::min(refused_items.size() / 3, refused_sizes.size());
    r.refused.reserve(refused_count);
    for (std::size_t i = 0; i < refused_count; ++i) {
        Result<std::string> kind = health_kind(refused_items[3 * i], "healed");
        if (!kind) return kind.error();
        std::uint32_t why = refused_items[3 * i + 2];
        if (why >= 11) return Error{"healed: why " + std::to_string(why) + " is not one of the eleven", Origin::reader};
        HealRefusal f;
        f.kind = std::move(kind).value();
        f.index = refused_items[3 * i + 1];
        f.why = HEAL_WHYS[why];
        f.figure = refused_sizes[i];
        r.refused.push_back(std::move(f));
    }
    return r;
}

// One two-call row reader's rows: the count with null buffers, then `ids_per` ids and
// `sizes_per` sizes a row. A second count that differs is refused.
template <class Handle, class Reader>
inline Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> health_rows(Reader reader, const Handle* h,
                                                                                    std::size_t ids_per, std::size_t sizes_per,
                                                                                    const char* call) {
    std::uint32_t n = reader(h, nullptr, nullptr);
    std::vector<std::uint32_t> ids(ids_per * n);
    std::vector<double> sizes(sizes_per * n);
    if (n) {
        std::uint32_t written = reader(h, ids.data(), sizes.data());
        if (written != n) {
            return Error{std::string(call) + ": a row reader wrote " + std::to_string(written) + " rows, not " + std::to_string(n),
                         Origin::reader};
        }
    }
    return std::pair<std::vector<std::uint32_t>, std::vector<double>>(std::move(ids), std::move(sizes));
}
}  // namespace detail

// ---- recognition: Brep::recognize's report, plain data.
// One face Brep::recognize gave an analytic kind: its `face` number (the same before and
// after), its `kind` ("plane", "cylinder", "cone", "sphere" or "torus"), and how far any
// sample of it or point of its edges lies from the analytic surface (`deviation`).
struct RecognizedFace {
    std::uint32_t face = 0;
    std::string kind;
    double deviation = 0.0;
};

// One face Brep::recognize left free-form, and why: "no_kind" (no kind fits within the
// tolerance; `closest` the deviation of the kind that came closest), "mixed_normals" (its
// normals point both ways), "parameter_trims" (a trim in its surface's parameters could not
// be lifted to space) or "too_few_samples"; `closest` is nullopt for all but "no_kind".
struct RecognizeRefusal {
    std::uint32_t face = 0;
    std::string why;
    std::optional<double> closest;
};

// One edge whose curve Brep::recognize gave an analytic kind: its brep `edge` id (as
// edge_tolerance() takes one), its `kind` ("line", "circle" or "ellipse"), and how far any
// point of the curve or the edge lies from the analytic curve (`deviation`).
struct RecognizedEdge {
    std::uint32_t edge = 0;
    std::string kind;
    double deviation = 0.0;
};

// What Brep::recognize did, as plain data: the `tolerance` it fitted to, the `faces`
// given an analytic kind and those `refused`, the `edges` given one (in edge order), how
// many edges were left free-form (`edges_left`), and the furthest any face and any edge
// taken lies from its analytic form (`worst_face`, `worst_edge`; 0 when none was taken).
struct RecognizeReport {
    double tolerance = 0.0;
    std::vector<RecognizedFace> faces;
    std::vector<RecognizeRefusal> refused;
    std::vector<RecognizedEdge> edges;
    std::uint32_t edges_left = 0;
    double worst_face = 0.0;
    double worst_edge = 0.0;
};

namespace detail {
// The kinds a RecognizedFace and a RecognizedEdge name, and the reasons a RecognizeRefusal
// gives, by the C ABI's number.
inline constexpr const char* RECOGNIZE_FACE_KINDS[5] = {"plane", "cylinder", "cone", "sphere", "torus"};
inline constexpr const char* RECOGNIZE_EDGE_KINDS[3] = {"line", "circle", "ellipse"};
inline constexpr const char* RECOGNIZE_WHYS[4] = {"no_kind", "mixed_normals", "parameter_trims", "too_few_samples"};

// The flat rows of cadaclysm_brep_recognize_summary and the row readers, in their order: counts (10: faces per
// kind, faces left, edges per kind, edges left) and sizes (3: tolerance, worst face, worst
// edge); faces, refusals and edges two items and one size a row. A number outside its table
// is refused.
inline Result<RecognizeReport> recognize_report(const std::uint32_t (&counts)[10], const double (&sizes)[3],
                                                const std::vector<std::uint32_t>& face_items, const std::vector<double>& face_sizes,
                                                const std::vector<std::uint32_t>& refused_items, const std::vector<double>& refused_sizes,
                                                const std::vector<std::uint32_t>& edge_items, const std::vector<double>& edge_sizes) {
    RecognizeReport r;
    r.tolerance = sizes[0];
    r.worst_face = sizes[1];
    r.worst_edge = sizes[2];
    r.edges_left = counts[9];
    std::size_t face_count = std::min(face_items.size() / 2, face_sizes.size());
    r.faces.reserve(face_count);
    for (std::size_t i = 0; i < face_count; ++i) {
        std::uint32_t kind = face_items[2 * i + 1];
        if (kind >= 5) return Error{"recognized: face kind " + std::to_string(kind) + " is not one of the five", Origin::reader};
        RecognizedFace f;
        f.face = face_items[2 * i];
        f.kind = RECOGNIZE_FACE_KINDS[kind];
        f.deviation = face_sizes[i];
        r.faces.push_back(std::move(f));
    }
    std::size_t refused_count = std::min(refused_items.size() / 2, refused_sizes.size());
    r.refused.reserve(refused_count);
    for (std::size_t i = 0; i < refused_count; ++i) {
        std::uint32_t why = refused_items[2 * i + 1];
        if (why >= 4) return Error{"recognized: why " + std::to_string(why) + " is not one of the four", Origin::reader};
        RecognizeRefusal f;
        f.face = refused_items[2 * i];
        f.why = RECOGNIZE_WHYS[why];
        if (!std::isnan(refused_sizes[i])) f.closest = refused_sizes[i];
        r.refused.push_back(std::move(f));
    }
    std::size_t edge_count = std::min(edge_items.size() / 2, edge_sizes.size());
    r.edges.reserve(edge_count);
    for (std::size_t i = 0; i < edge_count; ++i) {
        std::uint32_t kind = edge_items[2 * i + 1];
        if (kind >= 3) return Error{"recognized: edge kind " + std::to_string(kind) + " is not one of the three", Origin::reader};
        RecognizedEdge e;
        e.edge = edge_items[2 * i];
        e.kind = RECOGNIZE_EDGE_KINDS[kind];
        e.deviation = edge_sizes[i];
        r.edges.push_back(std::move(e));
    }
    return r;
}
}  // namespace detail

// A node's exact B-rep, shared with the scene (not copied), for
// blacksmith::Solid::from_node. Holds a reference of its own, so it outlives the
// scene; released when destroyed or on release().
class Brep {
public:
    Brep(Brep&&) noexcept = default;
    Brep& operator=(Brep&&) noexcept = default;

    const CadaclysmBrep* pointer() const noexcept { return ptr_.get(); }

    // Which layout this library's breps have; the kernel shares only with its own.
    static std::string layout_id() { return detail::text(::cadaclysm_brep_layout_id()); }

    Result<Manifold> manifold() const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        std::uint32_t row[8] = {};
        if (!::cadaclysm_brep_manifold(ptr_.get(), row)) return detail::reader_error("manifold");
        return detail::manifold_of(row);
    }

    // This brep with its free edges sewn, and what was sewn, as a new Brep and a
    // SewReport; this one is left as it was. Two free edges become one shared edge
    // where both their ends coincide within `vertex` -- by default the rounding
    // manifold() merges vertices at -- and their curves lie within `tolerance` of
    // each other, by default `vertex` too, so only edges that are one curve written
    // twice are joined. A larger `tolerance` also joins two curves between the same
    // two vertices that part by up to it; `vertex` is what decides which edges are
    // candidates at all, and raising it is what could close a slot. Nothing moves.
    Result<std::pair<Brep, SewReport>> sew(std::optional<double> tolerance = std::nullopt,
                                            std::optional<double> vertex = std::nullopt) const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        std::uint32_t counts[4] = {};
        double gaps[3] = {};
        const CadaclysmBrep* sewn = ::cadaclysm_brep_sew(
            ptr_.get(), tolerance.value_or(std::nan("")), vertex.value_or(std::nan("")), counts, gaps);
        if (sewn == nullptr) return detail::reader_error("sew");
        SewReport report;
        report.pairs = counts[0];
        report.free_before = counts[1];
        report.free_after = counts[2];
        report.refused = counts[3];
        report.worst_gap = gaps[0];
        report.tolerance = gaps[1];
        report.vertex = gaps[2];
        return std::pair<Brep, SewReport>(Brep(sewn), report);
    }

    // What is wrong with this brep, as a HealthReport: the free edges (the sides one face
    // bounds) and the wires they chain into, with each edge's nearest partner and the gap
    // to it; the features below `tolerance`; the loose edges; and what sew() would join
    // and leave. `tolerance` is the length below which a feature is small and a gap closes
    // -- nullopt, or a value that is not finite and positive, takes the default, 1e-4 times
    // the diagonal (the report shows what was used). `mesh` also meshes the brep and reports
    // where the mesh cracks (`cracks`); without it `cracks` is nullopt. Nothing moves.
    Result<HealthReport> health(std::optional<double> tolerance = std::nullopt, bool mesh = false) const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        struct Free {
            void operator()(CadaclysmHealth* h) const noexcept { ::cadaclysm_brep_health_free(h); }
        };
        std::unique_ptr<CadaclysmHealth, Free> h(::cadaclysm_brep_health(ptr_.get(), tolerance.value_or(std::nan("")), mesh));
        if (!h) return detail::reader_error("health");
        std::uint32_t counts[18] = {};
        double sizes[8] = {};
        if (!::cadaclysm_brep_health_summary(h.get(), counts, sizes)) return detail::reader_error("health");
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> free = detail::health_rows(
            [](const CadaclysmHealth* p, std::uint32_t* ids, double* s) { return ::cadaclysm_brep_health_free_edges(p, ids, s); },
            h.get(), 6, 2, "health");
        if (!free) return free.error();
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> wires = detail::health_rows(
            [](const CadaclysmHealth* p, std::uint32_t* ids, double* s) { return ::cadaclysm_brep_health_wires(p, ids, s); },
            h.get(), 3, 2, "health");
        if (!wires) return wires.error();
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> small = detail::health_rows(
            [](const CadaclysmHealth* p, std::uint32_t* ids, double* s) { return ::cadaclysm_brep_health_small(p, ids, s); },
            h.get(), 2, 1, "health");
        if (!small) return small.error();
        std::uint32_t n = ::cadaclysm_brep_health_crack_edges(h.get(), nullptr);
        std::vector<std::uint32_t> cracks(n);
        if (n && ::cadaclysm_brep_health_crack_edges(h.get(), cracks.data()) != n) {
            return Error{"health: the crack edges changed count between reads", Origin::reader};
        }
        return detail::health_report(counts, sizes, free->first, free->second, wires->first, wires->second, small->first,
                                     small->second, cracks);
    }

    // This brep with its small features removed, and what was done, as a new Brep and a
    // HealReport; this one is left as it was. The features are the ones health() lists as
    // small at `tolerance`: short and collapsed edges, sliver and tiny faces, small holes.
    // Every fix is a vertex merge, and an edge it moves records how far as its
    // edge_tolerance(). A guard compares the result's health with this one's and refuses
    // fixes that made it worse (`guarded`). `edges`, `faces` and `holes` switch each kind of
    // fix; a kind switched off is refused as "toggled". `tolerance` nullopt, or a value that
    // is not finite and positive, takes the default (the report shows what was used).
    Result<std::pair<Brep, HealReport>> heal(std::optional<double> tolerance = std::nullopt, bool edges = true,
                                               bool faces = true, bool holes = true) const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        struct Free {
            void operator()(CadaclysmHeal* h) const noexcept { ::cadaclysm_brep_heal_free(h); }
        };
        std::unique_ptr<CadaclysmHeal, Free> h(
            ::cadaclysm_brep_healed(ptr_.get(), tolerance.value_or(std::nan("")), detail::heal_flags(edges, faces, holes)));
        if (!h) return detail::reader_error("healed");
        std::uint32_t counts[11] = {};
        double sizes[2] = {};
        if (!::cadaclysm_brep_heal_summary(h.get(), counts, sizes)) return detail::reader_error("healed");
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> fixes = detail::health_rows(
            [](const CadaclysmHeal* p, std::uint32_t* items, double* s) { return ::cadaclysm_brep_heal_fixes(p, items, s); },
            h.get(), 2, 2, "healed");
        if (!fixes) return fixes.error();
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> refused = detail::health_rows(
            [](const CadaclysmHeal* p, std::uint32_t* items, double* s) { return ::cadaclysm_brep_heal_refused(p, items, s); },
            h.get(), 3, 1, "healed");
        if (!refused) return refused.error();
        Result<HealReport> report =
            detail::heal_report(counts, sizes, fixes->first, fixes->second, refused->first, refused->second);
        if (!report) return report.error();
        const CadaclysmBrep* body = ::cadaclysm_brep_heal_body(h.get());
        if (body == nullptr) return detail::reader_error("healed");
        return std::pair<Brep, HealReport>(Brep(body), std::move(report).value());
    }

    // How far brep edge `edge` (as a HealFix or FreeEdge names one) may lie off its curve: 0
    // for an exact edge, the distance healing (or sewing) moved it where that is recorded,
    // nullopt when no trim names the id (an edge healing removed).
    Result<std::optional<double>> edge_tolerance(std::uint32_t edge) const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        double t = ::cadaclysm_brep_edge_tolerance(ptr_.get(), edge);
        if (std::isnan(t)) return std::optional<double>();
        return std::optional<double>(t);
    }

    // This brep with its free-form surfaces and edge curves given their analytic kind, and
    // what was taken, as a new Brep and a RecognizeReport; this one is left as it was. A
    // NURBS (or revolved, extruded or swept) surface that is a plane, cylinder, cone, sphere or
    // torus within `tolerance` of every sample of its faces and every point of their edges
    // becomes exactly that, and an edge curve that is a line, circle or ellipse within it
    // likewise -- so a file that stored analytic faces as NURBS (a .3dm especially) comes back
    // as they were made. Faces and edges keep their numbers. `tolerance` nullopt, or a value
    // that is not finite and positive, takes the default, 1e-6 of the body's extent -- not the
    // file's declared tolerance, at which a fillet's blend reads as a torus (the report shows
    // what was used).
    Result<std::pair<Brep, RecognizeReport>> recognize(std::optional<double> tolerance = std::nullopt) const {
        if (!ptr_) return Error{"brep: released", Origin::reader};
        struct Free {
            void operator()(CadaclysmRecognize* r) const noexcept { ::cadaclysm_brep_recognize_free(r); }
        };
        std::unique_ptr<CadaclysmRecognize, Free> h(::cadaclysm_brep_recognized(ptr_.get(), tolerance.value_or(std::nan(""))));
        if (!h) return detail::reader_error("recognized");
        std::uint32_t counts[10] = {};
        double sizes[3] = {};
        if (!::cadaclysm_brep_recognize_summary(h.get(), counts, sizes)) return detail::reader_error("recognized");
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> faces = detail::health_rows(
            [](const CadaclysmRecognize* p, std::uint32_t* items, double* s) { return ::cadaclysm_brep_recognize_faces(p, items, s); },
            h.get(), 2, 1, "recognized");
        if (!faces) return faces.error();
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> refused = detail::health_rows(
            [](const CadaclysmRecognize* p, std::uint32_t* items, double* s) { return ::cadaclysm_brep_recognize_refused(p, items, s); },
            h.get(), 2, 1, "recognized");
        if (!refused) return refused.error();
        Result<std::pair<std::vector<std::uint32_t>, std::vector<double>>> edges = detail::health_rows(
            [](const CadaclysmRecognize* p, std::uint32_t* items, double* s) { return ::cadaclysm_brep_recognize_edges(p, items, s); },
            h.get(), 2, 1, "recognized");
        if (!edges) return edges.error();
        Result<RecognizeReport> report = detail::recognize_report(counts, sizes, faces->first, faces->second, refused->first,
                                                                  refused->second, edges->first, edges->second);
        if (!report) return report.error();
        const CadaclysmBrep* body = ::cadaclysm_brep_recognize_body(h.get());
        if (body == nullptr) return detail::reader_error("recognized");
        return std::pair<Brep, RecognizeReport>(Brep(body), std::move(report).value());
    }

    void release() noexcept { ptr_.reset(); }

private:
    friend class Node;
    struct Release {
        void operator()(const CadaclysmBrep* brep) const noexcept { ::cadaclysm_brep_release(brep); }
    };
    explicit Brep(const CadaclysmBrep* brep) : ptr_(brep) {}

    std::unique_ptr<const CadaclysmBrep, Release> ptr_;
};

// One meshlet, copied out: the vectors are yours.
struct Meshlet {
    std::uint32_t index = 0;
    std::uint32_t level = 0;   // 0 for a leaf over the mesh itself, higher for a simplified level above it
    std::uint32_t group = 0;
    float error = 0;           // how far this meshlet's level moved the surface; zero at level 0
    std::vector<float> positions;         // 3 a vertex
    std::vector<float> normals;           // 3 a vertex; zeros where the mesh had none
    std::vector<std::uint32_t> indices;   // 3 a triangle, into this meshlet's own vertices
    std::vector<std::uint32_t> children;  // the finer meshlets below this one, for a levelled build

    std::uint32_t vertex_count() const noexcept { return static_cast<std::uint32_t>(positions.size() / 3); }
    std::uint32_t triangle_count() const noexcept { return static_cast<std::uint32_t>(indices.size() / 3); }
};

// A mesh split into meshlets, optionally with coarser levels above them, for a
// mesh-shader or meshlet-based renderer. Built from any mesh -- a Node's or arrays of
// your own -- and owned by you: freed when destroyed, or on free().
class Meshlets {
public:
    Meshlets(Meshlets&&) noexcept = default;
    Meshlets& operator=(Meshlets&&) noexcept = default;

    // Split positions (3 floats a vertex), normals (the same, or an empty span for
    // none) and indices (3 a triangle) into meshlets of at most max_triangles and
    // max_vertices each -- the consumer's own limits, with no default: Nanite takes
    // 128/256, a mesh-shader pipeline 124/64. levels above 0 groups and simplifies
    // each level into the next until one meshlet is left.
    static Result<Meshlets> build(Span<const float> positions, Span<const float> normals, Span<const std::uint32_t> indices,
                                  std::uint32_t max_triangles, std::uint32_t max_vertices, std::int32_t levels = 0) {
        if (max_triangles == 0 || max_vertices == 0) return Error{"meshlets: max_triangles and max_vertices are required", Origin::reader};
        if (positions.size() % 3 != 0 || indices.size() % 3 != 0) {
            return Error{"meshlets: positions must hold three floats a vertex and indices three a triangle", Origin::reader};
        }
        if (!normals.empty() && normals.size() != positions.size()) {
            return Error{"meshlets: normals must hold one per vertex, three floats each", Origin::reader};
        }
        CadaclysmMeshlets* handle = ::cadaclysm_meshlets_build(positions.data(), normals.empty() ? nullptr : normals.data(), positions.size() / 3,
                                                               indices.data(), indices.size(), max_triangles, max_vertices, levels);
        if (!handle) return detail::reader_error("meshlets: build failed");
        return Meshlets(handle);
    }

    bool freed() const noexcept { return !ptr_; }
    // Give the meshlets back now. Idempotent.
    void free() noexcept { ptr_.reset(); }

    // How many meshlets, every level counted.
    std::uint32_t count() const { return ::cadaclysm_meshlets_count(live()); }
    std::uint32_t triangle_count(std::uint32_t i) const { return ::cadaclysm_meshlet_triangle_count(live(), i); }
    std::uint32_t vertex_count(std::uint32_t i) const { return ::cadaclysm_meshlet_vertex_count(live(), i); }
    std::uint32_t level(std::uint32_t i) const { return ::cadaclysm_meshlet_level(live(), i); }
    std::uint32_t group(std::uint32_t i) const { return ::cadaclysm_meshlet_group(live(), i); }
    float error(std::uint32_t i) const { return ::cadaclysm_meshlet_error(live(), i); }
    std::uint32_t child_count(std::uint32_t i) const { return ::cadaclysm_meshlet_child_count(live(), i); }

    // One meshlet's arrays and numbers, copied out.
    Meshlet meshlet(std::uint32_t i) const {
        const CadaclysmMeshlets* h = live();
        Meshlet out;
        out.index = i;
        out.level = ::cadaclysm_meshlet_level(h, i);
        out.group = ::cadaclysm_meshlet_group(h, i);
        out.error = ::cadaclysm_meshlet_error(h, i);
        std::uint32_t vertices = ::cadaclysm_meshlet_vertex_count(h, i);
        std::uint32_t triangles = ::cadaclysm_meshlet_triangle_count(h, i);
        std::uint32_t kids = ::cadaclysm_meshlet_child_count(h, i);
        out.positions.assign(static_cast<std::size_t>(vertices) * 3, 0.0f);
        out.normals.assign(static_cast<std::size_t>(vertices) * 3, 0.0f);
        out.indices.assign(static_cast<std::size_t>(triangles) * 3, 0u);
        out.children.assign(kids, 0u);
        if (vertices) {
            ::cadaclysm_meshlet_positions(h, i, out.positions.data());
            ::cadaclysm_meshlet_normals(h, i, out.normals.data());
        }
        if (triangles) ::cadaclysm_meshlet_indices(h, i, out.indices.data());
        if (kids) ::cadaclysm_meshlet_children(h, i, out.children.data());
        return out;
    }

private:
    struct Free {
        void operator()(CadaclysmMeshlets* handle) const noexcept { ::cadaclysm_meshlets_free(handle); }
    };
    explicit Meshlets(CadaclysmMeshlets* handle) : ptr_(handle) {}
    // Traps on a freed handle the way the other views trap on a closed scene: a
    // read after free() is a bug in the caller, not a recoverable state.
    const CadaclysmMeshlets* live() const {
        if (!ptr_) detail::bad_access("Meshlets", "freed");
        return ptr_.get();
    }

    std::unique_ptr<CadaclysmMeshlets, Free> ptr_;
};

// ---- the FEM surface mesh -------------------------------------------------------------

// One B-rep edge of a FEM mesh: the chain of nodes along it, and where that chain breaks.
//
// The two arrays are spans into the FemMesh's own memory, as Face's are into the scene's,
// and they die with it: FemMesh::edges() checks the handle before it hands the list over,
// and a span already in hand is a pointer and a length from then on. Copy anything that
// must outlive the mesh.
struct FemEdge {
    // The **body's own** B-rep edge id -- `LoopTrim::edge` on the brep Node::brep hands
    // over, the number the file gave the edge.
    //
    // **Not this mesh's edge index, and on a read body rarely equal to it.**
    // FemMesh::edges() is a densely renumbered *subset* of the body's edges -- ascending
    // by id, with every edge collapsed to a point left out -- so edge 0 of a STEP body's
    // mesh routinely reports an id in the hundreds. Everything else here that names an
    // edge means the *index*: a FemMesh::node_kind() of 1 read through
    // FemMesh::node_entity(), the third number of an open or folded census row, and the
    // `edge_<i>` physical group of FemMesh::msh_text(). This is the one way back from any
    // of them to the topology the file wrote.
    std::uint32_t id = 0;
    // This mesh's node indices in order along the edge, its end vertices included; a
    // closed edge repeats no node.
    Span<const std::uint32_t> nodes;
    // Where each connected run of `nodes` begins; `[0]` for one chain along the whole
    // edge. **Read nodes[runs[i] .. runs[i + 1]] (the last run to the end) as one
    // polyline and join nothing across a boundary** -- chains() does that walk. The two
    // ends either side of one are two points of the edge with no mesh edge between them:
    // a crack along the edge, or a stretch of it the mesher sampled on one face only.
    Span<const std::uint32_t> runs;
    // The two faces it bounds, the second NONE on an open body's rim. **`0` is a real
    // face, not a sentinel.** A non-manifold edge's third and further faces are not here;
    // Brep::manifold() is where the whole list of them is read.
    std::pair<std::uint32_t, std::uint32_t> faces{NONE, NONE};
    // The two B-rep vertices its chain ends at, as FemMesh::vertices() indexes them, the
    // second NONE where both ends are one vertex -- a closed edge, a circle's rim, a
    // full-turn seam. **`0` is a real vertex, not a sentinel.** Which end comes first is
    // the first trim's direction and means nothing else: the pair bounds the edge, it
    // does not orient it.
    std::pair<std::uint32_t, std::uint32_t> ends{NONE, NONE};
    // The nodes make one loop. False wherever `runs` is longer than one.
    bool closed = false;
    // Bounded twice by one face: a closed surface's seam rather than a real boundary.
    // Both `faces` are then that same face.
    bool seam = false;

    // Each connected run of `nodes` as its own polyline, in order along the edge: what
    // `runs` is for, and one row is the ordinary answer. The last run reaches the end of
    // the chain. A run start past the chain -- which the library does not produce -- is
    // clamped rather than read.
    std::vector<Span<const std::uint32_t>> chains() const {
        std::vector<Span<const std::uint32_t>> out;
        out.reserve(runs.size());
        for (std::size_t i = 0; i < runs.size(); ++i) {
            std::size_t start = std::min(static_cast<std::size_t>(runs[i]), nodes.size());
            std::size_t end = i + 1 < runs.size() ? std::min(static_cast<std::size_t>(runs[i + 1]), nodes.size()) : nodes.size();
            out.push_back(nodes.subspan(start, end > start ? end - start : 0));
        }
        return out;
    }
};

// One B-rep vertex of a FEM mesh: the node the mesh put there, if any, and where the
// topology says it is, if that is known. Plain data, copied out of the handle.
struct FemVertex {
    // The mesh node at this vertex, or NONE where the mesh has none there.
    //
    // **A sentinel here is ordinary, not a fault.** The analysis rebuilds a vertex
    // wherever two trims meet, and a pole's polyline runs give a sphere 48 of them where
    // the mesh has 2 points; a caller walking these skips the sentinel rather than
    // treating it as a gap.
    std::uint32_t node = NONE;
    // Where the vertex is, in the same space and under the same placement as
    // FemMesh::nodes(). The file's own vertex rather than a mesh node, so the two can
    // differ by the reader's rounding. **Meaningless unless has_position**: it is zeroed
    // then, a point no geometry has and one a solver would take for a node at the origin.
    Vec3 point{};
    // `point` was placed. False where every trim meeting at this vertex is a curve with
    // no geometry to read an end off -- then there is **no position at all**, reported as
    // this flag rather than as a plausible-looking (0, 0, 0).
    bool has_position = false;
};

namespace detail {

// One CadaclysmFemEdge as a FemEdge: the two arrays lent as spans, the pairs paired.
// Tested over rows built by hand in tests/fem_test.cpp, because no fixture in this repo
// has an edge whose chain breaks, or a closed or seam edge.
inline FemEdge fem_edge_of(const CadaclysmFemEdge& raw) {
    FemEdge out;
    out.id = raw.id;
    out.nodes = raw.nodes ? Span<const std::uint32_t>(raw.nodes, raw.node_count) : Span<const std::uint32_t>();
    out.runs = raw.runs ? Span<const std::uint32_t>(raw.runs, raw.run_count) : Span<const std::uint32_t>();
    out.faces = {raw.face_a, raw.face_b};
    out.ends = {raw.end_a, raw.end_b};
    out.closed = raw.closed;
    out.seam = raw.seam;
    return out;
}

// One CadaclysmFemVertex as a FemVertex: the three doubles copied, the flag carried.
inline FemVertex fem_vertex_of(const CadaclysmFemVertex& raw) {
    FemVertex out;
    out.node = raw.node;
    for (int k = 0; k < 3; ++k) out.point[k] = raw.point[k];
    out.has_position = raw.has_position;
    return out;
}

// One crack or fold census, row by row: `row(i, &a, &b, &brep_edge)` fills row i and says
// whether it could, and `fail(i)` words the refusal. The shape open_edges() and
// folded_edges() share -- on both sides of the ABI -- so the four cannot drift. Tested
// over a synthetic `row` in tests/fem_test.cpp: every fixture in this repo is either
// closed and clean, where both censuses are empty, or an open sheet, where they are not
// asked, so nothing else here reaches this arithmetic at all.
template <class Row, class Fail>
Result<std::vector<std::array<std::uint32_t, 3>>> census_rows(std::uint32_t count, Row row, Fail fail) {
    std::vector<std::array<std::uint32_t, 3>> out;
    out.reserve(count);
    for (std::uint32_t i = 0; i < count; ++i) {
        std::array<std::uint32_t, 3> at{};
        if (!row(i, &at[0], &at[1], &at[2])) return fail(i);
        out.push_back(at);
    }
    return out;
}

// As census_rows(), but for crossings(): `row(i, &a, &b)` fills row i, two fields rather
// than three -- the shape open_edges()/folded_edges() and crossings() do *not* share, a
// crossing naming no B-rep edge. The shape crossings() shares on both sides of the ABI,
// so the two cannot drift. Tested over a synthetic `row` in tests/fem_test.cpp:
// `samples/dented-box.stp` exercises the real one, through the smoke.
template <class Row, class Fail>
Result<std::vector<std::array<std::uint32_t, 2>>> crossing_rows(std::uint32_t count, Row row, Fail fail) {
    std::vector<std::array<std::uint32_t, 2>> out;
    out.reserve(count);
    for (std::uint32_t i = 0; i < count; ++i) {
        std::array<std::uint32_t, 2> at{};
        if (!row(i, &at[0], &at[1])) return fail(i);
        out.push_back(at);
    }
    return out;
}

}  // namespace detail

// One body meshed for a solver: nodes welded by bits, triangles wound outward, every node
// tagged with the lowest-dimension B-rep entity it lies on, and every crack reported
// rather than closed. What Node::fem_mesh() returns, and **owned by you**: freed when
// destroyed, or on free(). Move-only, as Meshlets is.
//
// A handle rather than a snapshot, and its big arrays are Spans into the library's own
// memory, exactly as Mesh's are and for the same reason: a solver mesh is megabytes, and
// copying it to hand it over would cost that twice.
//
// **The owner of those spans is this object, not the scene.** That is the one thing this
// class does differently from every other view in this header: Scene::close() neither
// frees a FEM mesh nor stales one, and meshing the body again does not either -- only
// free() (or the destructor) does. There is no generation check here as the kernel's mesh
// views have: a FEM view's pointers are built with the handle and never move.
//
// Every accessor below checks the handle first, and **in both modes**, not only under
// CADACLYSM_CHECKED: what it guards is a pointer handed to C, as Meshlets::live() guards
// one, rather than a borrowed view's owner. So a *call* on a freed mesh is caught. A span
// already in hand is a pointer and a length from then on, and reading one after the free
// reads freed memory with nothing to say so -- copy anything that must outlive the handle.
class FemMesh {
public:
    FemMesh(FemMesh&&) noexcept = default;
    FemMesh& operator=(FemMesh&&) noexcept = default;

    // Whether free() has run (or this mesh has been moved from).
    bool freed() const noexcept { return !ptr_; }
    // Give the mesh back, and with it every span taken from it. Idempotent.
    void free() noexcept { ptr_.reset(); }

    // Every node's position, three doubles each -- placed, and in the space
    // Node::fem_mesh() and from_mesh() describe. Every node is used by a triangle.
    Span<const double> nodes() const {
        const CadaclysmFemMeshView& r = view("FemMesh::nodes");
        return r.nodes ? Span<const double>(r.nodes, static_cast<std::size_t>(r.node_count) * 3) : Span<const double>();
    }
    // Three node indices a triangle, wound outward -- a mirroring placement is wound back.
    Span<const std::uint32_t> triangles() const {
        const CadaclysmFemMeshView& r = view("FemMesh::triangles");
        return r.triangles ? Span<const std::uint32_t>(r.triangles, static_cast<std::size_t>(r.triangle_count) * 3)
                           : Span<const std::uint32_t>();
    }
    // The B-rep face each triangle lies on, one per triangle, into face_count() faces.
    Span<const std::uint32_t> triangle_face() const {
        const CadaclysmFemMeshView& r = view("FemMesh::triangle_face");
        return r.triangle_face ? Span<const std::uint32_t>(r.triangle_face, r.triangle_count) : Span<const std::uint32_t>();
    }
    // What each node lies on -- `0` a B-rep vertex, `1` an edge, `2` a face -- one per
    // node: the lowest-dimension entity it lies on, which is the `.msh` format's own
    // classification rule. node_entity() says which entity of that kind.
    Span<const std::uint32_t> node_kind() const {
        const CadaclysmFemMeshView& r = view("FemMesh::node_kind");
        return r.node_kind ? Span<const std::uint32_t>(r.node_kind, r.node_count) : Span<const std::uint32_t>();
    }
    // Which vertex, edge or face each node lies on, read by the matching node_kind(): an
    // index into vertices(), into edges(), or into the body's faces. One per node.
    Span<const std::uint32_t> node_entity() const {
        const CadaclysmFemMeshView& r = view("FemMesh::node_entity");
        return r.node_entity ? Span<const std::uint32_t>(r.node_entity, r.node_count) : Span<const std::uint32_t>();
    }

    // The body's faces; triangle_face() and a node_kind() of `2` index them. The same
    // faces Node::surfaces() hands over, in the same order.
    std::uint32_t face_count() const { return view("FemMesh::face_count").face_count; }

    // One FemEdge per B-rep edge, in the order a node_kind() of `1` indexes them. Empty
    // for a from_mesh() body, which has no B-rep edges at all. **This list's own
    // numbering, not the body's**: each FemEdge::id carries the body's own edge id.
    Result<std::vector<FemEdge>> edges() const {
        const CadaclysmFemMesh* handle = live("FemMesh::edges");
        std::vector<FemEdge> out;
        out.reserve(view_.edge_count);
        for (std::uint32_t i = 0; i < view_.edge_count; ++i) {
            CadaclysmFemEdge raw{};
            if (!::cadaclysm_fem_mesh_edge(handle, i, &raw)) return detail::reader_error("fem mesh edge");
            out.push_back(detail::fem_edge_of(raw));
        }
        return out;
    }

    // One FemVertex per B-rep vertex, in the order a node_kind() of `0` indexes them.
    // Empty for a from_mesh() body.
    Result<std::vector<FemVertex>> vertices() const {
        const CadaclysmFemMesh* handle = live("FemMesh::vertices");
        std::vector<FemVertex> out;
        out.reserve(view_.vertex_count);
        for (std::uint32_t i = 0; i < view_.vertex_count; ++i) {
            CadaclysmFemVertex raw{};
            if (!::cadaclysm_fem_mesh_vertex(handle, i, &raw)) return detail::reader_error("fem mesh vertex");
            out.push_back(detail::fem_vertex_of(raw));
        }
        return out;
    }

    // Every crack, as `{a, b, brep_edge}`: a directed mesh edge (a, b) with no (b, a), and
    // the B-rep edge both nodes lie on -- by FemEdge's own index, not its id -- or NONE
    // where they share none.
    //
    // **Empty unless the body's topology is closed, for a B-rep body**, whose mesh is
    // otherwise not asked about at all: such a body reports watertight() false with this
    // and folded_edges() *both* empty, and that trio together says "not asked", not
    // "nothing found".
    //
    // **A from_mesh() body is the other case, and the opposite one.** A bare mesh carries
    // no topology to say whether it ought to close, so its census always runs over the
    // welded triangles: an open render mesh reports its cracks here with watertight()
    // false, a closed one reports it true, and an empty census there really does mean
    // "nothing found".
    Result<std::vector<std::array<std::uint32_t, 3>>> open_edges() const {
        const CadaclysmFemMesh* handle = live("FemMesh::open_edges");
        return detail::census_rows(
            view_.open_edge_count,
            [handle](std::uint32_t i, std::uint32_t* a, std::uint32_t* b, std::uint32_t* edge) {
                return ::cadaclysm_fem_mesh_open_edge(handle, i, a, b, edge);
            },
            [](std::uint32_t i) { return detail::reader_error(("fem mesh open edge " + std::to_string(i)).c_str()); });
    }

    // Every fold, as open_edges() reports a crack: a directed mesh edge used by more than
    // one triangle. **A body can be folded without being open** -- a solid no thicker than
    // a line leaves no hole for an open edge to find, and the closure census's own
    // known-bad bodies are folds rather than open cracks, so a caller that checks
    // open_edges() alone calls such a body sound. Empty under the same rule.
    Result<std::vector<std::array<std::uint32_t, 3>>> folded_edges() const {
        const CadaclysmFemMesh* handle = live("FemMesh::folded_edges");
        return detail::census_rows(
            view_.folded_edge_count,
            [handle](std::uint32_t i, std::uint32_t* a, std::uint32_t* b, std::uint32_t* edge) {
                return ::cadaclysm_fem_mesh_folded_edge(handle, i, a, b, edge);
            },
            [](std::uint32_t i) { return detail::reader_error(("fem mesh folded edge " + std::to_string(i)).c_str()); });
    }

    // Every pair of triangles that pass through each other, as {a, b} with a < b,
    // sorted: an edge of one through the other's interior. Their B-rep faces are
    // triangle_face()[a] and [b].
    //
    // **Computed for every body, open or closed.** The census watertight(), open_edges()
    // and folded_edges() report is topological and cannot see a surface passing through
    // itself; a mesh is ready for a volume mesher when it is watertight() **and** this is
    // empty -- Gmsh refuses one that crosses. A copy.
    Result<std::vector<std::array<std::uint32_t, 2>>> crossings() const {
        const CadaclysmFemMesh* handle = live("FemMesh::crossings");
        return detail::crossing_rows(
            ::cadaclysm_fem_mesh_crossing_count(handle),
            [handle](std::uint32_t i, std::uint32_t* a, std::uint32_t* b) {
                return ::cadaclysm_fem_mesh_crossing(handle, i, a, b);
            },
            [](std::uint32_t i) { return detail::reader_error(("fem mesh crossing " + std::to_string(i)).c_str()); });
    }

    // The welded mesh closes -- and, for a B-rep body, so does the topology behind it.
    // **False for every B-rep body whose topology is not closed**, whose mesh is then not
    // asked about at all; read open_edges() for what an empty census beside a false here
    // does and does not mean. A from_mesh() body has no topology to ask of, so this says
    // only that its triangles close.
    bool watertight() const { return view("FemMesh::watertight").watertight; }

    // This came from the scene's own mesh rather than from a brep: one face, every node on
    // face `0`, no edges and no vertices.
    //
    // **It is also which space the mesh is in.** A B-rep body's FEM mesh is in the file's
    // own units and axes, whatever Convention the scene was opened with, because it is
    // taken off the brep. A node with no brep falls back to the scene's mesh, which *is*
    // converted, so it comes back in the scene's convention, wound counter-clockwise about
    // the outward normal even where the convention winds the other way. Under a non-native
    // convention those are two different spaces. It is also which contract watertight()
    // and the two censuses are reporting under: read open_edges().
    bool from_mesh() const { return view("FemMesh::from_mesh").from_mesh; }

    // The smallest interior angle of any triangle, in radians. There is always one: a body
    // that meshed to no triangles is a refusal, not a mesh.
    double min_angle() const { return view("FemMesh::min_angle").min_angle; }
    // The triangle with that angle, as an index into triangles() by triple.
    std::uint32_t worst_triangle() const { return view("FemMesh::worst_triangle").worst_triangle; }
    // The longest triangle edge, placed.
    //
    // **The figure to check against Node::fem_mesh()'s max_size, and the only one that
    // says what the mesh actually is**: max_size bounds the boundary segments and merely
    // *targets* the interior -- measured at 1.03 x max_size on a face whose parameters run
    // unevenly -- and one small enough beside the body to reach the mesher's own piece and
    // station ceilings is not honoured at all.
    double longest_edge() const { return view("FemMesh::longest_edge").longest_edge; }

    // The mesh as Gmsh 4.1 ASCII `.msh` text: an entity per B-rep vertex, edge and face, a
    // volume where the body closes, and a physical group naming each.
    //
    // **The library's text is borrowed from this handle** and replaced by the next call on
    // it -- this ABI's convention, and the opposite of the kernel library's, where
    // blacksmith::FemMesh::msh_text() is handed an owned string to free. Nothing here has
    // to free anything either way: the `char *` is copied into a std::string on the way
    // out, which outlives the handle.
    //
    // **No unlicensed notice is printed here.** Node::fem_mesh() gave it once when the
    // mesh was built, and this ABI deliberately does not repeat it on either `.msh` call --
    // where the kernel library notices on both of its writers and *not* on its builder.
    // Each matches its own siblings, so moving the call to look like the other side breaks
    // a convention.
    //
    // An Error for a mesh the writer refuses, naming the field it cannot honour.
    Result<std::string> msh_text() const {
        const char* text = ::cadaclysm_fem_mesh_msh_text(live("FemMesh::msh_text"));
        if (!text) return detail::reader_error("msh text");
        return std::string(text);
    }

    // msh_text() written to `path` by the library itself: the same bytes from the same
    // writer, straight to the file rather than through the borrowed slot, so a msh_text()
    // call on this handle from another thread cannot free the text under the write. No
    // notice here either; see msh_text().
    Result<void> save_msh(const std::string& path) const {
        if (!::cadaclysm_fem_mesh_save_msh(live("FemMesh::save_msh"), path.c_str())) {
            return detail::reader_error(("could not write " + path).c_str());
        }
        return {};
    }

private:
    friend class Node;
    struct Free {
        void operator()(CadaclysmFemMesh* mesh) const noexcept { ::cadaclysm_fem_mesh_free(mesh); }
    };
    FemMesh(CadaclysmFemMesh* handle, const CadaclysmFemMeshView& read) : ptr_(handle), view_(read) {}

    // The handle, refusing a freed (or moved-from) one: a read after free() is a bug in
    // the caller, not a recoverable state, exactly as Meshlets has it.
    const CadaclysmFemMesh* live(const char* what) const {
        if (!ptr_) detail::bad_access(what, "the FEM mesh is freed");
        return ptr_.get();
    }
    // The view, read once when the handle was made: every pointer in it is built with the
    // handle and good until it is freed -- nothing in this ABI is built lazily -- so asking
    // again per accessor would be one C call per array for the same answer.
    const CadaclysmFemMeshView& view(const char* what) const {
        live(what);
        return view_;
    }

    std::unique_ptr<CadaclysmFemMesh, Free> ptr_;
    CadaclysmFemMeshView view_{};
};

namespace detail {
inline bool truthy(const Attribute& attribute) {
    if (const auto* s = std::get_if<std::string>(&attribute.value)) return !s->empty();
    if (const auto* i = std::get_if<std::int64_t>(&attribute.value)) return *i != 0;
    if (const auto* d = std::get_if<double>(&attribute.value)) return *d != 0.0;
    if (const auto* b = std::get_if<bool>(&attribute.value)) return *b;
    return false;
}

// Column-major 16 (as the ABI hands matrices over) to rows.
template <class Number>
Matrix4 rows_of(const Number* column_major) {
    Matrix4 m{};
    for (int i = 0; i < 4; ++i)
        for (int j = 0; j < 4; ++j) m[i][j] = static_cast<double>(column_major[j * 4 + i]);
    return m;
}
}  // namespace detail

// ---- svg ----------------------------------------------------------------------------

// One of the seven camera angles SvgOptions::view understands -- the same table
// cadaclysm_view.VIEWS gives Python's show() and svg() both.
enum class SvgView { front, back, left, right, top, bottom, iso };

namespace detail {
// This view's (azimuth, elevation) in radians; iso is -50 and 28 degrees.
inline std::pair<double, double> svg_view_angles(SvgView view) {
    constexpr double pi = 3.14159265358979323846, degree = pi / 180.0;
    switch (view) {
        case SvgView::front: return {-pi / 2, 0.0};
        case SvgView::back: return {pi / 2, 0.0};
        case SvgView::left: return {pi, 0.0};
        case SvgView::right: return {0.0, 0.0};
        case SvgView::top: return {-pi / 2, pi / 2};
        case SvgView::bottom: return {-pi / 2, -pi / 2};
        case SvgView::iso: return {-50.0 * degree, 28.0 * degree};
    }
    return {-50.0 * degree, 28.0 * degree};  // unreachable; every enumerator above returns
}
}  // namespace detail

// How an SVG drawing is made -- the camera in the viewer's words, the page, the pen
// and which line sets. Mirrors CadaclysmSvgOptions, defaulted the way
// cadaclysm_svg_options_init defaults the struct, with `view` supplying
// azimuth/elevation unless they are set directly (non-nullopt).
//
// Passed to Scene::svg_text, Scene::svg, Node::svg_text and Node::svg. A refused
// option (an out-of-range fov, say) is an Error naming the field, worded by the
// library itself.
struct SvgOptions {
    // front back left right top bottom iso -- fills azimuth/elevation unless they are
    // set directly. Default iso.
    SvgView view = SvgView::iso;
    // Radians about the up axis from +X, overriding view's: -pi/2 looks from -Y, the
    // front. nullopt keeps view's own.
    std::optional<double> azimuth;
    // Radians above the horizon, overriding view's. nullopt keeps view's own.
    std::optional<double> elevation;
    // "y" or "z"; nullopt keeps the scene's own convention -- Convention::unity and
    // Convention::y_up give "y", every other convention "z".
    std::optional<std::string> up;
    // Vertical field of view in radians (1 to 179 degrees); 0 (the default) is orthographic.
    double fov = 0.0;
    // The page's viewBox width and height, page units. Default 1000 each.
    double width = 1000.0;
    double height = 1000.0;
    // Fraction of the content's extent left each side. Default 0.05.
    double margin = 0.05;
    // How far a written curve may stray, in page units. Default 0.1.
    double tolerance = 0.1;
    // The pen colour: "#rgb", "#rrggbb", a CSS colour name or a packed 0xRRGGBB (an
    // SvgColour) -- `stroke = "navy"` or `stroke = 0x000080`. Default black.
    SvgColour stroke = 0x000000;
    // The pen's width, page units. Default 1.
    double stroke_width = 1.0;
    // 0xRRGGBB, or nullopt (the default) for no <rect> behind the drawing -- the page
    // left to whatever the viewer composites it onto. "#rgb", "#rrggbb", a CSS colour
    // name or a packed 0xRRGGBB (an SvgColour), e.g. `background = "navy"`.
    std::optional<SvgColour> background;
    // Each shape's feature edges -- the exact curves the flattened polylines are drawn
    // from. Default true.
    bool edges = true;
    // Each shape's free curves -- the ones that are not the edge of any face. Default
    // false.
    bool curves = false;
    // Each shape's isocurves -- the constant-parameter lines across a curved face.
    // Default false.
    bool isocurves = false;
    // Write every line as straight segments within tolerance, instead of being fitted
    // back to cubic Beziers. Default false.
    bool polylines = false;
    // Also draw where each body's surfaces turn away from the eye -- the outline a
    // sphere has no edge for. One group per placement, after that placement's lines.
    // Default true: a sphere's and a torus's only curves are the seams where their one
    // face meets itself, which are not edges of the body and are never drawn, so
    // without this those two draw a blank page. A line set in its own right -- set it
    // with edges false for the outline alone, or clear it for the lines alone.
    bool silhouettes = true;
};

namespace detail {
// `options` packed into a CadaclysmSvgOptions: `view` fills azimuth/elevation unless
// they are set directly, `up` falls back to `default_up` ("y" or "z").
// cadaclysm_svg_options_init fills the struct first -- size included -- so a field
// this function never sets still carries the library's own default rather than a
// zeroed struct's. An Error where stroke or background is colour text the library
// refuses.
inline Result<CadaclysmSvgOptions> build_svg_options(const SvgOptions& options, const std::string& default_up) {
    CADACLYSM_TRY(stroke, svg_colour_packed(options.stroke, "svg: stroke", ::cadaclysm_parse_colour, Origin::reader));
    std::uint32_t background = CADACLYSM_SVG_TRANSPARENT;
    if (options.background) {
        CADACLYSM_TRY(packed_background, svg_colour_packed(*options.background, "svg: background", ::cadaclysm_parse_colour, Origin::reader));
        background = packed_background;
    }
    CadaclysmSvgOptions raw;
    ::cadaclysm_svg_options_init(&raw);
    auto [base_azimuth, base_elevation] = svg_view_angles(options.view);
    const std::string& up = options.up ? *options.up : default_up;
    raw.up = (!up.empty() && (up.front() == 'y' || up.front() == 'Y')) ? 1u : 0u;
    raw.azimuth = options.azimuth.value_or(base_azimuth);
    raw.elevation = options.elevation.value_or(base_elevation);
    raw.fov = options.fov;
    raw.width = options.width;
    raw.height = options.height;
    raw.margin = options.margin;
    raw.tolerance = options.tolerance;
    raw.stroke_width = options.stroke_width;
    raw.stroke = stroke;
    raw.background = background;
    raw.flags = (options.edges ? CADACLYSM_SVG_EDGES : 0u) | (options.curves ? CADACLYSM_SVG_CURVES : 0u) |
                (options.isocurves ? CADACLYSM_SVG_ISOCURVES : 0u) | (options.polylines ? CADACLYSM_SVG_POLYLINES : 0u) |
                (options.silhouettes ? CADACLYSM_SVG_SILHOUETTES : 0u);
    return raw;
}

// "y" or "z": what SvgOptions::up falls back to when left nullopt --
// Convention::unity and Convention::y_up give "y", every other convention "z".
// FILE_UNITS/UV_WORLD are masked out first, since they OR into the packed
// convention a scene carries.
inline std::string default_up_of(std::uint32_t convention) {
    std::uint32_t base = convention & ~(FILE_UNITS | UV_WORLD);
    bool y_up = base == static_cast<std::uint32_t>(Convention::unity) || base == static_cast<std::uint32_t>(Convention::y_up);
    return y_up ? "y" : "z";
}
}  // namespace detail

// ---- nodes ------------------------------------------------------------------------

// One node of an open scene: a cheap handle (scene + index), copied freely. Valid
// while its Scene is open; in checked mode a read after close() is a bad access.
class Node {
public:
    std::uint32_t index() const noexcept { return index_; }

    std::string name() const { return detail::text(::cadaclysm_node_name(h(), index_)); }
    std::string id() const { return detail::text(::cadaclysm_node_id(h(), index_)); }
    std::string kind() const { return detail::text(::cadaclysm_node_kind(h(), index_)); }
    bool visible() const { return ::cadaclysm_node_visible(h(), index_); }

    // Visible, and so is every ancestor.
    bool visible_now() const {
        std::optional<Node> node = *this;
        while (node) {
            if (!node->visible()) return false;
            node = node->parent();
        }
        return true;
    }

    // Draw the scene with the siblings along this node's path hidden, this node framed,
    // through the view library in use: on a window library show() blocks until the window
    // is closed; the terminal prints a still. view() returns the Camera it was left at.
    // Include <cadaclysm/view.hpp> to call them. Borrows the scene: keep it open -- on a
    // closed scene they are a bad access (CADACLYSM_BAD_ACCESS), as every Node call is.
    template <class V = View, class O = ShowOptions>
    Result<void> show(const O& options = O{}) const {
        auto drawn = V::draw(*this, options, false);
        if (!drawn) return drawn.error();
        return {};
    }
    template <class V = View, class O = ShowOptions>
    auto view(const O& options = O{}) const {
        return V::draw(*this, options, true);
    }

    // The "Locked" attribute, read as Python's bool() reads it; false without one.
    bool locked() const {
        for (const Attribute& attribute : attributes()) {
            if (attribute.name == "Locked") return detail::truthy(attribute);
        }
        return false;
    }

    // The name, else the kind, else "#<index>".
    std::string label() const {
        std::string n = name();
        if (!n.empty()) return n;
        std::string k = kind();
        if (!k.empty()) return k;
        return "#" + std::to_string(index_);
    }

    std::uint32_t depth() const { return ::cadaclysm_node_depth(h(), index_); }
    std::string generator() const { return detail::text(::cadaclysm_node_generator(h(), index_)); }
    std::optional<Node> parent() const { return or_none(::cadaclysm_node_parent(h(), index_)); }

    std::vector<Node> children() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_node_child_count(scene, index_);
        std::vector<Node> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Node(scene_, ::cadaclysm_node_child(scene, index_, i)));
        return out;
    }

    std::optional<Node> instance_of() const { return or_none(::cadaclysm_node_instance_of(h(), index_)); }

    // What a click on this node should select: itself unless the file says otherwise.
    Node select_as() const {
        std::uint32_t chosen = ::cadaclysm_node_select_as(h(), index_);
        return chosen == NONE ? *this : Node(scene_, chosen);
    }

    std::vector<Attribute> attributes() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_node_attribute_count(scene, index_);
        std::vector<Attribute> out;
        for (std::uint32_t i = 0; i < count; ++i) {
            CadaclysmAttribute raw = ::cadaclysm_node_attribute(scene, index_, i);
            if (raw.name == nullptr) continue;  // one past the end; a real "" name is kept
            Attribute a;
            a.name = raw.name;
            std::uint32_t raw_kind = static_cast<std::uint32_t>(raw.kind);
            a.kind = raw_kind <= 6 ? static_cast<ValueKind>(raw_kind) : ValueKind::none;
            switch (a.kind) {
                case ValueKind::text:
                case ValueKind::list:
                case ValueKind::reference: a.value = detail::text(raw.text); break;
                case ValueKind::integer: a.value = static_cast<std::int64_t>(raw.integer); break;
                case ValueKind::real: a.value = raw.real; break;
                case ValueKind::boolean: a.value = static_cast<bool>(raw.boolean); break;
                case ValueKind::none: break;
            }
            out.push_back(std::move(a));
        }
        return out;
    }

    bool can_mesh() const { return ::cadaclysm_node_can_mesh(h(), index_); }

    // Write this node's mesh alone: "stl", "stl-ascii", "obj", "3mf", "ply", ... (see mesh_formats()).
    Result<void> save_mesh(const std::string& path, const std::string& format = "stl") const {
        if (!::cadaclysm_node_save_mesh(h(), index_, path.c_str(), format.c_str())) {
            return detail::reader_error(("could not write " + path).c_str());
        }
        return {};
    }

    // This node's own wireframe as SVG text, in its own frame -- Scene::svg_text's
    // `options`, read from just this node rather than every placement.
    Result<std::string> svg_text(const SvgOptions& options = SvgOptions()) const {
        CADACLYSM_TRY(raw, detail::build_svg_options(options, detail::default_up_of(scene_.get("Node").convention)));
        const char* text = ::cadaclysm_node_svg_text(h(), index_, &raw);
        if (!text) return detail::reader_error("svg");
        return std::string(text);
    }
    // svg_text() written to `path` by the library itself.
    Result<void> svg(const std::string& path, const SvgOptions& options = SvgOptions()) const {
        CADACLYSM_TRY(raw, detail::build_svg_options(options, detail::default_up_of(scene_.get("Node").convention)));
        if (!::cadaclysm_node_svg(h(), index_, path.c_str(), &raw)) {
            return detail::reader_error(("could not write " + path).c_str());
        }
        return {};
    }

    // This node's silhouette from the camera `options` describes -- where its surfaces turn
    // away from the eye, which no edge of it lies on. The same camera words as svg_text();
    // `tolerance` and `width` matter here (the library reads the tolerance as the page
    // fraction tolerance / width), while the line sets, `margin`, `stroke_width` and
    // `background` change nothing. BeziersData64 in the layout Beziers64 documents:
    // points, four control points a curve, three doubles each (count * 12); weights, one a
    // control point (count * 4), all ones for a polynomial curve.
    //
    // **Copied, unlike every other Bezier here.** The library keeps one silhouette slot
    // per scene and the next silhouette call on that scene, for any node, refills it in
    // place, so the arrays it hands back are a view that the next call changes under you.
    // They are copied into vectors of your own before this returns, which is what makes
    // asking for several nodes' silhouettes in a loop safe. Threads sharing one scene must
    // serialise their silhouette calls themselves, as the library documents.
    //
    // A body with no silhouette (every face planar) is an empty answer, a BeziersData64
    // with count() == 0, not an Error. An Error, whose message begins "silhouette: ", for
    // a refused option (a tolerance that is not finite and positive, say) or a body the
    // library cannot measure.
    Result<BeziersData64> silhouette_beziers(const SvgOptions& options = SvgOptions()) const {
        CADACLYSM_TRY(raw, detail::build_svg_options(options, detail::default_up_of(scene_.get("Node").convention)));
        CadaclysmBeziers64 got = ::cadaclysm_node_silhouette_beziers(h(), index_, &raw);
        BeziersData64 out;
        if (!got.points || !got.weights || got.count == 0) {
            // Both the empty answer and a refusal are all-null with count 0: the thread's
            // error tells them apart, and the call clears it on entry.
            if (!detail::text(::cadaclysm_last_error()).empty()) return detail::reader_error("silhouette_beziers");
            return out;
        }
        out.points.assign(got.points, got.points + static_cast<std::size_t>(got.count) * 12);
        out.weights.assign(got.weights, got.weights + static_cast<std::size_t>(got.count) * 4);
        return out;
    }

    // Its triangles, in its own frame, built now if they have not been.
    Mesh mesh() const { return Mesh(scene_, ::cadaclysm_node_mesh(h(), index_)); }

    // mesh()'s own mesh, in `double`, lent rather than narrowed -- see Mesh64. All-null
    // (empty()) for a node with nothing to mesh. Stamped with the scene's forget count,
    // so reading it after a Scene::forget_meshes is caught rather than read.
    Mesh64 mesh64() const {
        detail::SceneState& state = scene_.get("Node");
        return Mesh64(scene_, ::cadaclysm_node_mesh64(state.handle, index_), state.forgets);
    }

    // Its triangles at a coarser level of detail: 0 is mesh() itself, 1 up to
    // lod_levels() each about a quarter of the triangles of the one before, and past
    // that empty. Every level shares the level-0 vertices -- the same positions, only
    // the indices differ -- so upload the vertices once and switch level by index range.
    Mesh mesh_lod(std::uint32_t level) const { return Mesh(scene_, ::cadaclysm_node_mesh_lod(h(), index_, level)); }
    // A second set of texture coordinates for mesh(), two floats a vertex in its order, packed
    // into the unit square with no two triangles overlapping: what a baked lightmap needs. Empty
    // when not asked for at open, for a node with no B-rep, and for a body whose charts did not
    // fit. A view into the scene.
    Span<const float> lightmap_uvs() const {
        std::uint32_t count = 0;
        const float* p = ::cadaclysm_node_mesh_lightmap_uvs(h(), index_, &count);
        return p != nullptr && count != 0 ? Span<const float>(p, std::size_t(count) * 2) : Span<const float>();
    }
    // How far mesh_lod(level) moved the surface, in the scene's units; zero at level 0.
    float lod_error(std::uint32_t level) const { return ::cadaclysm_node_lod_error(h(), index_, level); }

    // This node's body meshed for a solver, as a FemMesh: nodes welded by bits, triangles
    // wound outward, each node tagged with the lowest-dimension B-rep entity it lies on,
    // and every crack reported rather than closed. **Owned by the caller** -- it outlives
    // the scene, and nothing but free() or its destructor gives it back.
    //
    // `tolerance` is the chordal tolerance in model units, finite and above zero, and **it
    // alone governs how closely the mesh follows the geometry**. `max_size` is a size
    // ceiling, finite and zero or more, `0` being no ceiling (curvature alone): **it bounds
    // the boundary segments and merely targets the interior**, which is not a
    // longest-element-edge guarantee -- it adds boundary nodes without refining boundary
    // geometry, and FemMesh::longest_edge() is what the mesh actually came to, the figure
    // to check against this.
    //
    // **Those two defaults are FemOptions::default()'s own**, restated here so that the
    // signature says what a caller gets -- and 0.01 is not the 0.05 that mesh() and its
    // neighbours default to. The library's struct is still filled by
    // `cadaclysm_fem_options_init` first, so a field added to it later defaults without
    // this line being touched; only these two are overwritten.
    //
    // `placement` is 16 numbers, column-major, as bounds_placed() takes them (nothing for
    // the identity), applied in `double` throughout. The kernel library's
    // blacksmith::Solid::fem_mesh takes **twelve** instead -- origin, x, y, z -- so a
    // caller moving between the two reformats the placement.
    //
    // **The space is the body's, not the scene's, for a B-rep -- and the scene's for a
    // mesh**, which FemMesh::from_mesh() is the flag for; read it there, because under a
    // non-native Convention the two are different spaces. Meshed in the part's own frame
    // and following the hop from an instance to the shape it draws that mesh() follows, so
    // a node instanced six times meshes once.
    //
    // **A cracked body is not a failure**: it comes back with FemMesh::watertight() false
    // and its cracks in FemMesh::open_edges() and FemMesh::folded_edges() -- *both* -- and
    // nothing is welded shut to make it look sound. An Error for a tolerance or size the
    // mesher refuses, a placement that is not finite and invertible, a node with neither a
    // brep nor a mesh (an assembly, a storey, a layer, an empty definition, a curve), and a
    // body that meshes to no triangles at all, carrying the library's own words for it.
    // Neither `tolerance` nor `max_size` is checked here: the mesh-only path reads neither
    // (its mesher takes no options at all), so a wrapper that refused either would refuse
    // calls the library answers.
    //
    // Prints the unlicensed notice once, here, and not again on either of the mesh's
    // `.msh` calls.
    Result<FemMesh> fem_mesh(double tolerance = 0.01, double max_size = 0.0,
                             const std::optional<std::array<double, 16>>& placement = std::nullopt) const {
        CadaclysmFemOptions options{};
        // `init` writes `sizeof(CadaclysmFemOptions)` bytes as the *library* knows that
        // type; `size` is then set to this header's own sizeof, which is what the growth
        // rule asks of a caller. Nothing is transcribed here -- this wrapper compiles
        // against the library's own header -- so there is no layout to pin.
        ::cadaclysm_fem_options_init(&options);
        options.size = sizeof(CadaclysmFemOptions);
        options.tolerance = tolerance;
        options.max_size = max_size;
        CadaclysmFemMesh* handle =
            ::cadaclysm_node_fem_mesh(h(), index_, placement ? placement->data() : nullptr, &options);
        if (!handle) return detail::reader_error("fem_mesh");
        CadaclysmFemMeshView read{};
        if (!::cadaclysm_fem_mesh_view(handle, &read)) {
            Error why = detail::reader_error("fem mesh view");
            ::cadaclysm_fem_mesh_free(handle);
            return why;
        }
        return FemMesh(handle, read);
    }

    Polylines edges() const { return Polylines(scene_, ::cadaclysm_node_edges(h(), index_)); }
    // One RGBA per polyline of edges(), empty optional for an edge the file does not
    // style; empty vector when nothing is styled.
    std::vector<std::optional<std::array<float, 4>>> edge_colours() const { return colours_of(::cadaclysm_node_edge_colors(h(), index_)); }
    Polylines curves() const { return Polylines(scene_, ::cadaclysm_node_curves(h(), index_)); }
    // Isocurves across the faces, so a curved face reads as curved.
    Polylines isocurves() const { return Polylines(scene_, ::cadaclysm_node_isocurves(h(), index_)); }

    // Its feature edges as cubic Bézier curves -- exact where the file's curves were,
    // where edges() are their chords. Builds the geometry if needed.
    Beziers edge_beziers() const { return Beziers(scene_, ::cadaclysm_node_edge_beziers(h(), index_)); }
    Beziers curve_beziers() const { return Beziers(scene_, ::cadaclysm_node_curve_beziers(h(), index_)); }
    Beziers isocurve_beziers() const { return Beziers(scene_, ::cadaclysm_node_isocurve_beziers(h(), index_)); }

    // The same three, unnarrowed -- see Beziers64.
    Beziers64 edge_beziers64() const { return Beziers64(scene_, ::cadaclysm_node_edge_beziers64(h(), index_)); }
    Beziers64 curve_beziers64() const { return Beziers64(scene_, ::cadaclysm_node_curve_beziers64(h(), index_)); }
    Beziers64 isocurve_beziers64() const {
        return Beziers64(scene_, ::cadaclysm_node_isocurve_beziers64(h(), index_));
    }

    // The collision body for what this node draws, building its mesh if it is not
    // built. hull_budget is the most triangles a hull may have; 0 asks for the Unity
    // limit (255) and is not clamped to it. Nothing for a node that draws nothing.
    // Cached per node and budget.
    std::optional<Collision> collision(std::uint32_t hull_budget = 0) const {
        CadaclysmCollision raw{};
        raw.size = sizeof(CadaclysmCollision);
        if (!::cadaclysm_node_collision(h(), index_, hull_budget, &raw)) return std::nullopt;
        Collision out;
        out.shape = raw.shape;
        out.confidence = raw.confidence;
        out.axis = raw.axis;
        for (int i = 0; i < 16; ++i) out.frame[i] = raw.frame[i];
        for (int i = 0; i < 3; ++i) out.half_extent[i] = raw.half_extent[i];
        out.radius = raw.radius;
        out.height = raw.height;
        out.error = raw.error;
        out.hull_vertex_count = raw.hull_vertex_count;
        out.hull_index_count = raw.hull_index_count;
        return out;
    }

    // The convex hull collision() counted, as triangles. Empty for a node that draws
    // nothing. A view into the scene, good until it closes or this node is asked for a
    // different hull_budget, which refits and frees it.
    CollisionHull collision_hull(std::uint32_t hull_budget = 0) const {
        return CollisionHull(scene_, ::cadaclysm_node_collision_hull(h(), index_, hull_budget));
    }

    Surfaces surfaces() const {
        CadaclysmSurfaces raw = ::cadaclysm_node_surfaces(h(), index_);
        std::vector<Face> faces;
        faces.reserve(raw.face_count);
        for (std::uint32_t i = 0; i < raw.face_count; ++i) {
            const CadaclysmFace& f = raw.faces[i];
            Face face;
            face.kind = f.kind;
            face.reversed = f.reversed != 0;
            face.transposed = f.transposed != 0;
            for (int k = 0; k < 3; ++k) {
                face.origin[k] = f.origin[k];
                face.ax[k] = f.ax[k];
                face.ay[k] = f.ay[k];
                face.az[k] = f.az[k];
            }
            for (int k = 0; k < 4; ++k) {
                face.domain[k] = f.domain[k];
                face.scalars[k] = f.scalars[k];
            }
            for (std::uint32_t l = 0; l < f.loop_count; ++l) {
                std::uint32_t start = raw.loops[2 * (f.loop_start + l)];
                std::uint32_t length = raw.loops[2 * (f.loop_start + l) + 1];
                face.loops.push_back(Span<const float>(raw.points + 2 * static_cast<std::size_t>(start), 2 * static_cast<std::size_t>(length)));
            }
            face.profile = Span<const float>(raw.profiles + 4 * static_cast<std::size_t>(f.profile_start), 4 * static_cast<std::size_t>(f.profile_count));
            face.profile2 = Span<const float>(raw.profiles + 4 * static_cast<std::size_t>(f.profile2_start), 4 * static_cast<std::size_t>(f.profile2_count));
            face.nurbs = Span<const float>(raw.nurbs + f.nurbs_start, f.nurbs_count);
            faces.push_back(std::move(face));
        }
        return Surfaces(scene_, std::move(faces));
    }

    // Its exact B-rep, or nothing (a mesh, a curve, a CSG body, an open OpenSCAD polyhedron, or an OpenSCAD file read without the kernel).
    std::optional<Brep> brep() const {
        const CadaclysmBrep* pointer = ::cadaclysm_node_brep(h(), index_);
        if (!pointer) return std::nullopt;
        return Brep(pointer);
    }

    // RGBA in 0..1, or nothing where the file gave the node no colour.
    std::optional<std::array<float, 4>> colour() const {
        std::array<float, 4> rgba{};
        if (!::cadaclysm_node_color(h(), index_, rgba.data())) return std::nullopt;
        return rgba;
    }

    // This part's PBR material (a glTF primitive's), or nothing -- every part of every other
    // format. Its own, else its shape's, as colour() resolves.
    std::optional<Material> material() const {
        CadaclysmMaterial raw{};
        if (!::cadaclysm_node_material(h(), index_, &raw)) return std::nullopt;
        Material out;
        out.name = detail::text(raw.name);
        for (int i = 0; i < 4; ++i) out.base_color[i] = raw.base_color[i];
        out.metallic = raw.metallic;
        out.roughness = raw.roughness;
        out.alpha_mode = raw.alpha_mode;
        out.alpha_cutoff = raw.alpha_cutoff;
        out.double_sided = raw.double_sided;
        if (raw.base_color_image != NONE) out.base_color_image = raw.base_color_image;
        out.base_color_uv_set = raw.base_color_uv_set;
        for (int i = 0; i < 2; ++i) {
            out.uv_offset[i] = raw.uv_offset[i];
            out.uv_scale[i] = raw.uv_scale[i];
        }
        out.uv_rotation = raw.uv_rotation;
        out.wrap_u = raw.wrap_u;
        out.wrap_v = raw.wrap_v;
        out.mag_filter = raw.mag_filter;
        out.min_filter = raw.min_filter;
        return out;
    }

    // Where to draw it, as rows.
    Matrix4 transform() const {
        std::array<double, 16> raw = raw_transform();
        return detail::rows_of(raw.data());
    }

    // The sixteen numbers as the ABI hands them over: column-major.
    std::array<double, 16> raw_transform() const {
        std::array<double, 16> out{};
        ::cadaclysm_node_transform(h(), index_, out.data());
        return out;
    }

    // The box of the node's exact surfaces carried through the convention and
    // placement (sixteen column-major doubles, as raw_transform() gives them) --
    // without meshing. The all-zero box for a node that has no surfaces.
    Bounds bounds_placed(const std::array<double, 16>& placement) const {
        return bounds_of(::cadaclysm_node_bounds_placed(h(), index_, placement.data()));
    }
    // The same in the node's own frame.
    Bounds bounds_placed() const { return bounds_of(::cadaclysm_node_bounds_placed(h(), index_, nullptr)); }

    // bounds_placed(placement), in `double`.
    Bounds64 bounds_placed64(const std::array<double, 16>& placement) const {
        return bounds64_of(::cadaclysm_node_bounds_placed64(h(), index_, placement.data()));
    }
    // bounds_placed(), in `double`.
    Bounds64 bounds_placed64() const { return bounds64_of(::cadaclysm_node_bounds_placed64(h(), index_, nullptr)); }

    // Whether the triangles are built and held. Asking for surface products
    // (surface_edges, surface_pick, ...) leaves this false.
    bool is_meshed() const { return ::cadaclysm_node_is_meshed(h(), index_); }

    // The node's edges from its trim loops, without meshing, in the surfaces' frame
    // (Scene::surface_matrix). Empty for a node without surfaces.
    Polylines surface_edges() const { return Polylines(scene_, ::cadaclysm_node_surface_edges(h(), index_)); }
    // edge_colours() for surface_edges().
    std::vector<std::optional<std::array<float, 4>>> surface_edge_colours() const { return colours_of(::cadaclysm_node_surface_edge_colors(h(), index_)); }

    // Its edges as the exact curves, where the reader has them without meshing -- a Rhino
    // extrusion's rims are its profile -- and empty everywhere else, so a caller drawing
    // from surfaces tries this before surface_edges(), whose trims are thinned to the mesh
    // tolerance. The same segments as edge_beziers(), in the same space: not the surfaces'
    // frame, so no Scene::surface_matrix.
    Beziers surface_edge_beziers() const { return Beziers(scene_, ::cadaclysm_node_surface_edge_beziers(h(), index_)); }
    // Isocurves the same way.
    Polylines surface_isocurves() const { return Polylines(scene_, ::cadaclysm_node_surface_isocurves(h(), index_)); }

    // Where the segment from -> to (in the surfaces' frame) first hits the node's
    // exact surfaces, without meshing. Nothing where it misses, or without surfaces.
    std::optional<Vec3> surface_pick(const Vec3& from, const Vec3& to) const {
        Vec3 out{};
        if (!::cadaclysm_node_surface_pick(h(), index_, from.data(), to.data(), out.data())) return std::nullopt;
        return out;
    }

    // A coarse stand-in for the mesh: each face gridded cells x cells, in the
    // scene's space like mesh(). Built once per node at the first cells asked.
    // Empty without surfaces or for cells == 0.
    Mesh surface_proxy_mesh(std::uint32_t cells) const {
        return Mesh(scene_, ::cadaclysm_node_surface_proxy_mesh(h(), index_, cells));
    }

    // How many triangles mesh() would hold, if the reader can say without meshing;
    // -1 where it cannot.
    std::int64_t triangle_estimate() const { return ::cadaclysm_node_triangle_estimate(h(), index_); }

    // In the node's own frame. Meshes the node to find out.
    Bounds bounds() const { return bounds_of(::cadaclysm_node_bounds(h(), index_)); }

    // bounds(), in `double`.
    Bounds64 bounds64() const { return bounds64_of(::cadaclysm_node_bounds64(h(), index_)); }

    // This node and every node under it, parents before children.
    std::vector<Node> walk() const {
        std::vector<Node> out;
        std::vector<Node> stack{*this};
        while (!stack.empty()) {
            Node node = stack.back();
            stack.pop_back();
            out.push_back(node);
            std::vector<Node> kids = node.children();
            for (auto it = kids.rbegin(); it != kids.rend(); ++it) stack.push_back(*it);
        }
        return out;
    }

    bool operator==(const Node& other) const noexcept {
        return index_ == other.index_ && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const Node& other) const noexcept { return !(*this == other); }

private:
    friend class Placement;
    friend class Link;
    friend class Scene;
    friend struct Task;
    friend struct WorkSchedule;
    friend struct detail::Access;
    friend struct detail::ViewAccess;

    Node(detail::Ref<detail::SceneState> scene, std::uint32_t which) : scene_(std::move(scene)), index_(which) {}

    const CadaclysmScene* h() const { return scene_.get("Node").handle; }
    std::optional<Node> or_none(std::uint32_t which) const {
        if (which == NONE) return std::nullopt;
        return Node(scene_, which);
    }

    static Bounds bounds_of(const CadaclysmBounds& raw) {
        Bounds b;
        for (int i = 0; i < 3; ++i) {
            b.min[i] = raw.min[i];
            b.max[i] = raw.max[i];
        }
        return b;
    }

    static Bounds64 bounds64_of(const CadaclysmBounds64& raw) {
        Bounds64 b;
        for (int i = 0; i < 3; ++i) {
            b.min[i] = raw.min[i];
            b.max[i] = raw.max[i];
        }
        return b;
    }

    // One RGBA per polyline, copied out; an edge the file does not style comes back as
    // an empty optional rather than a zeroed colour, so "no style" and "styled black"
    // stay distinct. Empty vector for {nullptr, 0} -- nothing styled -- not one entry a
    // polyline.
    static std::vector<std::optional<std::array<float, 4>>> colours_of(const CadaclysmEdgeColors& raw) {
        std::vector<std::optional<std::array<float, 4>>> out;
        if (!raw.rgba || raw.count == 0) return out;
        out.reserve(raw.count);
        for (std::uint32_t i = 0; i < raw.count; ++i) {
            const float* c = raw.rgba + 4 * static_cast<std::size_t>(i);
            if (c[3] < 0) {
                out.emplace_back(std::nullopt);
            } else {
                out.push_back(std::array<float, 4>{c[0], c[1], c[2], c[3]});
            }
        }
        return out;
    }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t index_ = 0;
};

namespace detail {
struct Access {
    // The packed convention the node's scene was opened with.
    static std::uint32_t convention(const Node& node) { return node.scene_.get("Node").convention; }
    // The handle of the scene the node reads from.
    static const CadaclysmScene* scene_handle(const Node& node) { return node.scene_.get("Node").handle; }
};
}  // namespace detail

// One drawing of one node's geometry, at one place -- the list to iterate to draw.
class Placement {
public:
    std::uint32_t index() const noexcept { return index_; }

    // The node whose mesh, edges and curves this draws.
    Node geometry() const { return Node(scene_, ::cadaclysm_placement_geometry(h(), index_)); }

    // What a click on this drawing should select.
    Node select() const { return Node(scene_, ::cadaclysm_placement_select(h(), index_)); }

    Matrix4 transform() const {
        std::array<double, 16> raw = raw_transform();
        return detail::rows_of(raw.data());
    }

    std::array<double, 16> raw_transform() const {
        std::array<double, 16> out{};
        ::cadaclysm_placement_transform(h(), index_, out.data());
        return out;
    }

private:
    friend class Scene;
    Placement(detail::Ref<detail::SceneState> scene, std::uint32_t which) : scene_(std::move(scene)), index_(which) {}
    const CadaclysmScene* h() const { return scene_.get("Placement").handle; }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t index_ = 0;
};

// A rigid body of the file's mechanism: the nodes that move together when a joint
// moves it. From Scene::links; borrows from the scene like Node.
class Link {
public:
    std::uint32_t index() const noexcept { return index_; }

    // The link's name as the file gives it.
    std::string name() const { return detail::text(::cadaclysm_link_name(h(), index_)); }

    // The topmost node of each subtree this link moves, in node order: moving these
    // moves everything under them.
    std::vector<Node> nodes() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_link_node_count(scene, index_);
        std::vector<Node> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Node(scene_, ::cadaclysm_link_node(scene, index_, i)));
        return out;
    }

    bool operator==(const Link& other) const noexcept {
        return index_ == other.index_ && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const Link& other) const noexcept { return !(*this == other); }

private:
    friend class Scene;
    friend class Joint;
    friend struct detail::ViewAccess;
    Link(detail::Ref<detail::SceneState> scene, std::uint32_t which) : scene_(std::move(scene)), index_(which) {}
    const CadaclysmScene* h() const { return scene_.get("Link").handle; }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t index_ = 0;
};

// ---- pairs, freedoms and states ------------------------------------------------------

struct State;
namespace detail {
State read_state(detail::Ref<detail::SceneState> scene, std::uint32_t index);
}

// Which kind of relative motion a Pair allows -- CadaclysmPairKind.
enum class PairKind : std::int32_t {
    revolute = 0,
    prismatic = 1,
    cylindrical = 2,
    spherical = 3,
    spherical_with_pin = 4,
    planar = 5,
    universal = 6,
    homokinetic = 7,
    screw = 8,
    fully_constrained = 9,
    unconstrained = 10,
    low_order = 11,
    other = 12,
};

// Which motion a Freedom is -- CadaclysmMotion.
enum class Motion : std::uint32_t { rotation = 0, translation = 1 };

// Which contact-frame axis a Freedom is about or along -- CadaclysmFreedomAxis.
enum class FreedomAxis : std::uint32_t { x = 0, y = 1, z = 2 };

// One degree of freedom of a Pair: which motion, about or along which contact-frame
// axis, and its optional range. From Pair::freedoms.
struct Freedom {
    Motion motion = Motion::rotation;
    FreedomAxis axis = FreedomAxis::x;
    // Radians, or the scene's length unit; nothing when unbounded.
    std::optional<double> lower;
    std::optional<double> upper;
};

namespace detail {
inline Freedom freedom_of(const CadaclysmFreedom& raw) {
    Freedom out;
    out.motion = static_cast<Motion>(raw.motion);
    out.axis = static_cast<FreedomAxis>(raw.axis);
    if (raw.has_lower) out.lower = raw.lower;
    if (raw.has_upper) out.upper = raw.upper;
    return out;
}
}  // namespace detail

namespace detail {
inline std::string pair_kind_text(PairKind kind) {
    switch (kind) {
        case PairKind::revolute: return "revolute";
        case PairKind::prismatic: return "prismatic";
        case PairKind::cylindrical: return "cylindrical";
        case PairKind::spherical: return "spherical";
        case PairKind::spherical_with_pin: return "spherical_with_pin";
        case PairKind::planar: return "planar";
        case PairKind::universal: return "universal";
        case PairKind::homokinetic: return "homokinetic";
        case PairKind::screw: return "screw";
        case PairKind::fully_constrained: return "fully_constrained";
        case PairKind::unconstrained: return "unconstrained";
        case PairKind::low_order: return "low_order";
        case PairKind::other: return "other";
    }
    return "other";
}
}  // namespace detail

// A kinematic pair: the kind of relative motion a joint allows between its two links --
// what Joint::pair returns.
class Pair {
public:
    PairKind kind() const noexcept { return kind_; }

    // The pair's entity type name ("GEAR_PAIR"), for PairKind::other; nothing otherwise.
    std::optional<std::string> type_name() const {
        const char* raw = ::cadaclysm_joint_pair_type(h(), joint_);
        if (!raw) return std::nullopt;
        return detail::text(raw);
    }

    // Its pitch -- length per revolution, in the scene's units -- for PairKind::screw;
    // nothing otherwise.
    std::optional<double> pitch() const {
        double raw = ::cadaclysm_joint_pair_pitch(h(), joint_);
        if (std::isnan(raw)) return std::nullopt;
        return raw;
    }

    // The pair's kind by name ("revolute", "screw", "gear", "rack_and_pinion", ...). Unlike
    // kind(), which reads PairKind::other for a gear or a rack and pinion, this tells them
    // apart.
    std::string kind_name() const {
        const char* raw = ::cadaclysm_joint_pair_kind_name(h(), joint_);
        if (raw) return detail::text(raw);
        return detail::pair_kind_text(kind_);
    }

    // The pair's own numbers, in the kind's order: empty for most kinds; one for a screw
    // (pitch) and a rack_and_pinion (pinion radius); five for a gear (radius of the first
    // link's gear, radius of the second's, ratio, bevel angle, helical angle).
    std::vector<double> parameters() const {
        std::size_t count = ::cadaclysm_joint_pair_parameters(h(), joint_, nullptr, 0);
        std::vector<double> out(count);
        if (count > 0) ::cadaclysm_joint_pair_parameters(h(), joint_, out.data(), count);
        return out;
    }

    // The pair's contact frame fixed in its joint's start link, in world coordinates
    // at the file's rest pose, as sixteen column-major doubles -- Node::raw_transform's
    // layout.
    std::array<double, 16> raw_frame_start() const { return raw_frames().first; }

    // The pair's contact frame fixed in its joint's end link, as sixteen column-major
    // doubles.
    std::array<double, 16> raw_frame_end() const { return raw_frames().second; }

    // raw_frame_start as rows, like Node::transform.
    Matrix4 frame_start() const {
        std::array<double, 16> raw = raw_frame_start();
        return detail::rows_of(raw.data());
    }

    // raw_frame_end as rows, like Node::transform.
    Matrix4 frame_end() const {
        std::array<double, 16> raw = raw_frame_end();
        return detail::rows_of(raw.data());
    }

    // Its degrees of freedom, in the reader's per-kind order. A State's values compose
    // in this order.
    std::vector<Freedom> freedoms() const {
        std::uint32_t count = ::cadaclysm_joint_freedom_count(h(), joint_);
        std::vector<Freedom> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) {
            CadaclysmFreedom raw{};
            if (::cadaclysm_joint_freedom(h(), joint_, i, &raw)) out.push_back(detail::freedom_of(raw));
        }
        return out;
    }

private:
    friend class Joint;
    Pair(detail::Ref<detail::SceneState> scene, std::uint32_t joint, PairKind kind)
        : scene_(std::move(scene)), joint_(joint), kind_(kind) {}
    const CadaclysmScene* h() const { return scene_.get("Pair").handle; }

    std::pair<std::array<double, 16>, std::array<double, 16>> raw_frames() const {
        std::array<double, 16> start{};
        std::array<double, 16> end{};
        ::cadaclysm_joint_pair_frames(h(), joint_, start.data(), end.data());
        return {start, end};
    }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t joint_ = 0;
    PairKind kind_ = PairKind::revolute;
};

// A connection between two links of the file's mechanism, and, when the file names
// one, the kinematic pair saying how it moves. From Scene::joints.
class Joint {
public:
    std::uint32_t index() const noexcept { return index_; }

    // The joint's name as the file gives it.
    std::string name() const { return detail::text(::cadaclysm_joint_name(h(), index_)); }

    // The link this joint starts at, in the file's order -- not a parent: a
    // mechanism may be a network with loops.
    Link start() const { return Link(scene_, ::cadaclysm_joint_start(h(), index_)); }

    // The link this joint ends at, in the file's order.
    Link end() const { return Link(scene_, ::cadaclysm_joint_end(h(), index_)); }

    // How this joint moves: the kinematic pair naming it, or nothing when the file
    // gives it none.
    std::optional<Pair> pair() const {
        std::int32_t kind = ::cadaclysm_joint_pair_kind(h(), index_);
        if (kind < 0) return std::nullopt;
        return Pair(scene_, index_, static_cast<PairKind>(kind));
    }

    bool operator==(const Joint& other) const noexcept {
        return index_ == other.index_ && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const Joint& other) const noexcept { return !(*this == other); }

private:
    friend class Scene;
    friend State detail::read_state(detail::Ref<detail::SceneState> scene, std::uint32_t index);
    Joint(detail::Ref<detail::SceneState> scene, std::uint32_t which) : scene_(std::move(scene)), index_(which) {}
    const CadaclysmScene* h() const { return scene_.get("Joint").handle; }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t index_ = 0;
};

// One row of a State: the joint it sets, and one value per freedom of its pair, in the
// pair's freedom order.
struct StateValue {
    Joint joint;
    std::vector<double> values;
};

// A named pose of the file's mechanism: a MECHANISM_STATE_REPRESENTATION. From
// Scene::states.
struct State {
    std::uint32_t index = 0;
    std::string name;
    // One row per joint this state sets, in file order.
    std::vector<StateValue> values;
};

namespace detail {
inline State read_state(detail::Ref<detail::SceneState> scene, std::uint32_t index) {
    const CadaclysmScene* handle = scene.get("State").handle;
    State out;
    out.index = index;
    out.name = detail::text(::cadaclysm_state_name(handle, index));
    std::uint32_t rows = ::cadaclysm_state_value_count(handle, index);
    out.values.reserve(rows);
    for (std::uint32_t row = 0; row < rows; ++row) {
        std::uint32_t joint = NONE;
        std::uint32_t n = ::cadaclysm_state_value(handle, index, row, &joint, nullptr, 0);
        std::vector<double> values(n);
        ::cadaclysm_state_value(handle, index, row, &joint, values.data(), n);
        if (joint == NONE) continue;
        out.values.push_back(StateValue{Joint(scene, joint), std::move(values)});
    }
    return out;
}
}  // namespace detail

// One stop of a Sequence: the state it reaches, at which parameter, and how the motion
// leaves it.
struct Segment {
    State state;
    double t = 0;
    // "undefined", "discontinuous", "synchronous" or "linear".
    std::string interpolation;
};

struct Pose;

// A named motion over the file's states: an INTERPOLATED_CONFIGURATION_SEQUENCE. From
// Scene::sequences.
struct Sequence {
    std::uint32_t index = 0;
    std::string name;
    // Whether it returns to its first segment (its last segment is not discontinuous).
    bool closed = false;
    // Seconds per unit of the parameter, or nothing where the file states no time unit (read
    // the parameter as seconds).
    std::optional<double> seconds_per_unit;
    // At least two, in parameter order.
    std::vector<Segment> segments;

    // The parameter of the first segment.
    double start() const { return segments.empty() ? 0.0 : segments.front().t; }
    // The parameter of the last segment.
    double end() const { return segments.empty() ? 0.0 : segments.back().t; }

    // The mechanism posed at parameter `t` (the file's own parameter; see seconds_per_unit),
    // with `ground` held fixed as Scene::pose does. An Error for a `t` that is not finite,
    // carrying cadaclysm_last_error()'s text unchanged. Defined after Scene.
    Result<Pose> pose(double t, std::optional<Link> ground = std::nullopt) const;

private:
    friend class Scene;
    detail::Ref<detail::SceneState> scene_;
};

namespace detail {
inline const char* interpolation_word(std::uint32_t code) {
    switch (code) {
        case 1: return "discontinuous";
        case 2: return "synchronous";
        case 3: return "linear";
        default: return "undefined";
    }
}
}  // namespace detail

// A posed mechanism: Scene::pose or Scene::pose_state's answer. The document itself is
// unchanged.
//
// Copied eagerly out of the C handle at construction time (Scene::copy_pose_), so a Pose
// holds no C pointer and outlives the call that made it -- closing the scene does not
// invalidate it.
struct Pose {
    // The link held fixed.
    Link ground;
    // Joints that close a loop and were not honoured, in file order.
    std::vector<Joint> unsolved;
    // What the posing had to say, in the kernel's words (e.g. a coupling whose two sides
    // were both given and disagree), in order. Empty when nothing needs saying.
    std::vector<std::string> diagnostics;
    // (joint, freedom index, value) for every given value outside its freedom's range.
    std::vector<std::tuple<Joint, std::uint32_t, double>> out_of_range;
    // One entry per scene node, in Node::raw_transform's layout.
    std::vector<std::array<double, 16>> transforms;

    // node's posed transform, as rows -- the same type Node::transform returns.
    Matrix4 transform(const Node& node) const {
        std::array<double, 16> raw = raw_transform(node);
        return detail::rows_of(raw.data());
    }

    // The same matrix in the ABI's own column-major order, as sixteen doubles, exactly as
    // Node::raw_transform lays them out. The identity for a node this pose has no entry for.
    std::array<double, 16> raw_transform(const Node& node) const {
        std::uint32_t index = node.index();
        if (index < transforms.size()) return transforms[index];
        return std::array<double, 16>{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};
    }

    // Draw this pose's scene, as Scene::show does, with every node at its posed transform
    // (cadaclysm_view_set_node_transforms): on a window library show() blocks until the
    // window is closed; the terminal prints a still. view() returns the Camera it was left
    // at. Include <cadaclysm/view.hpp> to call them. Borrows the scene (through `ground`): keep
    // it open -- on a closed scene they are a bad access (CADACLYSM_BAD_ACCESS), as a Link's
    // calls are.
    template <class V = View, class O = ShowOptions>
    Result<void> show(const O& options = O{}) const {
        auto drawn = V::draw(*this, options, false);
        if (!drawn) return drawn.error();
        return {};
    }
    template <class V = View, class O = ShowOptions>
    auto view(const O& options = O{}) const {
        return V::draw(*this, options, true);
    }
};

// ---- work schedules -------------------------------------------------------------------

// What one element is doing on a date: WorkSchedule::at's rows.
struct ElementState {
    // The element.
    Node node;
    // "unbuilt", "building", "built", "demolishing" or "demolished".
    std::string phase;
    // 0..1 through the window that governs the phase.
    double progress = 0;
    // Seconds late (positive) or early (negative) against the schedule, or nothing where
    // there is none to give.
    std::optional<double> variance;
};

// Every date pair a task gives, each seconds since 1970-01-01T00:00 -- no zone:
// `std::chrono::sys_seconds{std::chrono::seconds{static_cast<long long>(seconds)}}` -- or
// nothing where the file gives none. `duration` is in seconds.
//
// `duration_kind` is "ELAPSEDTIME", "WORKTIME" or "NOTDEFINED", nothing where the file gives
// none; `work_duration` is the duration in working time, nothing where there is none (an
// IFC2X3 task, or no duration).

// A duration in working time: that many working days, then that many seconds of working time.
struct WorkDuration {
    double days = 0;
    double seconds = 0;
};

struct TaskTime {
    std::optional<double> schedule_start;
    std::optional<double> schedule_finish;
    std::optional<double> early_start;
    std::optional<double> early_finish;
    std::optional<double> late_start;
    std::optional<double> late_finish;
    std::optional<double> actual_start;
    std::optional<double> actual_finish;
    std::optional<double> duration;
    std::optional<std::string> duration_kind;
    std::optional<WorkDuration> work_duration;
};

namespace detail {
inline const char* calendar_kind_word(std::uint32_t code) {
    static const char* const words[] = {"FIRSTSHIFT", "SECONDSHIFT", "THIRDSHIFT", "NOTDEFINED", "USERDEFINED"};
    return words[code < 5 ? code : 3];  // out of range: "NOTDEFINED"
}
inline const char* recurrence_kind_word(std::uint32_t code) {
    static const char* const words[] = {"DAILY", "WEEKLY", "MONTHLY_BY_DAY_OF_MONTH", "MONTHLY_BY_POSITION",
                                        "BY_DAY_COUNT", "BY_WEEKDAY_COUNT", "YEARLY_BY_DAY_OF_MONTH",
                                        "YEARLY_BY_POSITION"};
    return words[code < 8 ? code : 0];  // out of range: "DAILY"
}
inline std::optional<std::string> duration_kind_word(std::uint32_t code) {
    static const char* const words[] = {"ELAPSEDTIME", "WORKTIME", "NOTDEFINED"};
    if (code < 3) return std::string(words[code]);
    return std::nullopt;
}
inline const char* schedule_kind_word(std::uint32_t code) {
    static const char* const words[] = {"planned", "actual", "baseline", "notdefined", "other"};
    return words[code < 5 ? code : 3];  // out of range: "notdefined"
}
inline const char* task_kind_word(std::uint32_t code) {
    static const char* const words[] = {"attendance", "construction", "demolition", "dismantle", "disposal",
                                        "installation", "logistic", "maintenance", "move", "operation",
                                        "removal", "renovation", "notdefined", "other"};
    return words[code < 14 ? code : 12];  // out of range: "notdefined"
}
inline const char* link_kind_word(std::uint32_t code) {
    static const char* const words[] = {"finish_start", "start_start", "finish_finish",
                                        "start_finish", "notdefined", "other"};
    return words[code < 6 ? code : 4];  // out of range: "notdefined"
}
inline const char* phase_word(std::uint32_t code) {
    static const char* const words[] = {"unbuilt", "building", "built", "demolishing", "demolished"};
    return words[code < 5 ? code : 0];  // out of range: "unbuilt"
}
inline std::optional<double> given(bool has, double value) {
    if (has) return value;
    return std::nullopt;
}
}  // namespace detail

// A repeating set of days (and times of day) in a WorkTime's pattern (IfcRecurrencePattern).
struct Recurrence {
    // "DAILY", "WEEKLY", "MONTHLY_BY_DAY_OF_MONTH", "MONTHLY_BY_POSITION", "BY_DAY_COUNT",
    // "BY_WEEKDAY_COUNT", "YEARLY_BY_DAY_OF_MONTH" or "YEARLY_BY_POSITION".
    std::string kind;
    // Days of the month (1..31), weekdays (1 = Monday .. 7 = Sunday) and months (1..12), sorted.
    std::vector<std::uint8_t> days;
    std::vector<std::uint8_t> weekdays;
    std::vector<std::uint8_t> months;
    std::optional<std::int32_t> position;
    std::optional<std::uint32_t> interval;
    std::optional<std::uint32_t> occurrences;
    // (start, end) pairs in seconds after midnight; empty for all day.
    std::vector<std::pair<double, double>> periods;
};

// A repeating set of working (or, among a calendar's exceptions, non-working) periods, valid
// between two dates (IfcWorkTime). `start` and `finish` are midnight of their day, in seconds
// since 1970-01-01T00:00, or nothing for an open end; the finish day is included. `pattern`
// is nothing for every day of the range, all day.
struct WorkTime {
    std::string name;
    std::optional<double> start;
    std::optional<double> finish;
    std::optional<Recurrence> pattern;
};

// When work happens (IfcWorkCalendar). From Scene::calendars or Task::calendar. Borrows from
// the scene like Node. Dates are seconds since 1970-01-01T00:00, no zone. The queries return an
// Error carrying the library's message for a date that is not finite or a `from` after `to`.
struct WorkCalendar {
    // Its index in Scene::calendars.
    std::uint32_t index = 0;
    // Its name, else its identification, else "calendar #k" (k from 1, in file order).
    std::string name;
    // "" where none.
    std::string identification;
    // "FIRSTSHIFT", "SECONDSHIFT", "THIRDSHIFT", "NOTDEFINED" or "USERDEFINED".
    std::string kind;
    // The text of a user-defined kind (kind == "USERDEFINED"); "" otherwise.
    std::string kind_name;

    // Its working times, in file order.
    std::vector<WorkTime> working() const {
        const CadaclysmScene* handle = scene_.get("WorkCalendar").handle;
        return work_times(handle, false, ::cadaclysm_calendar_working_count(handle, index));
    }

    // Its exception (non-working) times, in file order.
    std::vector<WorkTime> exceptions() const {
        const CadaclysmScene* handle = scene_.get("WorkCalendar").handle;
        return work_times(handle, true, ::cadaclysm_calendar_exception_count(handle, index));
    }

    // The working periods overlapping `from`..`to`, clipped to it, sorted and merged:
    // (start, end) pairs, no two touching or overlapping.
    Result<std::vector<std::pair<double, double>>> working_periods(double from, double to) const {
        const CadaclysmScene* handle = scene_.get("WorkCalendar").handle;
        std::uint32_t count = 0;
        std::uint32_t status = ::cadaclysm_calendar_working_periods(handle, index, from, to, nullptr, 0, &count);
        if (status != 0) return status_error(status);
        std::vector<double> flat(2 * static_cast<std::size_t>(count));
        if (count > 0) {
            status = ::cadaclysm_calendar_working_periods(handle, index, from, to, flat.data(), count, &count);
            if (status != 0) return status_error(status);
        }
        std::vector<std::pair<double, double>> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count && 2 * static_cast<std::size_t>(i) + 1 < flat.size(); ++i) {
            out.emplace_back(flat[2 * i], flat[2 * i + 1]);
        }
        return out;
    }

    // The working seconds in `from`..`to`.
    Result<double> working_seconds(double from, double to) const {
        const CadaclysmScene* handle = scene_.get("WorkCalendar").handle;
        double out = 0;
        std::uint32_t status = ::cadaclysm_calendar_working_seconds(handle, index, from, to, &out);
        if (status != 0) return status_error(status);
        return out;
    }

    // The date `days` working days and then `seconds` of working time after `from` (before it,
    // when negative). A forward result landing at the start of a working day is the end of the
    // previous one. An Error when no working time lies within 100 years.
    Result<double> add_work(double from, double days, double seconds = 0) const {
        const CadaclysmScene* handle = scene_.get("WorkCalendar").handle;
        double out = 0;
        std::uint32_t status = ::cadaclysm_calendar_add_work(handle, index, from, days, seconds, &out);
        if (status != 0) return status_error(status);
        return out;
    }

    // Same scene, same index.
    bool operator==(const WorkCalendar& other) const noexcept {
        return index == other.index && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const WorkCalendar& other) const noexcept { return !(*this == other); }

private:
    friend class Scene;
    friend struct Task;

    static Error status_error(std::uint32_t status) {
        return Error{detail::text(::cadaclysm_calendar_error_message(status)), Origin::reader};
    }

    static WorkCalendar read(const detail::Ref<detail::SceneState>& scene, std::uint32_t c) {
        const CadaclysmScene* handle = scene.get("WorkCalendar").handle;
        WorkCalendar calendar;
        calendar.index = c;
        calendar.name = detail::text(::cadaclysm_calendar_name(handle, c));
        calendar.identification = detail::text(::cadaclysm_calendar_identification(handle, c));
        calendar.kind = detail::calendar_kind_word(::cadaclysm_calendar_kind(handle, c));
        calendar.kind_name = detail::text(::cadaclysm_calendar_kind_name(handle, c));
        calendar.scene_ = scene;
        return calendar;
    }

    enum class List { days, weekdays, months };

    // One of a work time's number lists; each C call is written out so the parity gate sees it.
    static std::uint32_t list_call(List which, const CadaclysmScene* handle, std::uint32_t c, bool exception,
                                   std::uint32_t w, std::uint8_t* out, std::uint32_t capacity) {
        switch (which) {
            case List::days: return ::cadaclysm_calendar_work_time_days(handle, c, exception, w, out, capacity);
            case List::weekdays: return ::cadaclysm_calendar_work_time_weekdays(handle, c, exception, w, out, capacity);
            case List::months: return ::cadaclysm_calendar_work_time_months(handle, c, exception, w, out, capacity);
        }
        return 0;
    }

    static std::vector<std::uint8_t> numbers(const CadaclysmScene* handle, std::uint32_t c, bool exception,
                                             std::uint32_t w, List which) {
        std::uint32_t n = list_call(which, handle, c, exception, w, nullptr, 0);
        std::vector<std::uint8_t> out(n);
        if (n > 0) list_call(which, handle, c, exception, w, out.data(), n);
        return out;
    }

    std::vector<WorkTime> work_times(const CadaclysmScene* handle, bool exception, std::uint32_t count) const {
        std::vector<WorkTime> out;
        out.reserve(count);
        for (std::uint32_t w = 0; w < count; ++w) {
            CadaclysmWorkTime raw{};
            ::cadaclysm_calendar_work_time(handle, index, exception, w, &raw);
            WorkTime time;
            time.name = detail::text(::cadaclysm_calendar_work_time_name(handle, index, exception, w));
            time.start = detail::given(raw.has_start, raw.start);
            time.finish = detail::given(raw.has_finish, raw.finish);
            if (raw.has_pattern) {
                Recurrence pattern;
                pattern.kind = detail::recurrence_kind_word(raw.kind);
                pattern.days = numbers(handle, index, exception, w, List::days);
                pattern.weekdays = numbers(handle, index, exception, w, List::weekdays);
                pattern.months = numbers(handle, index, exception, w, List::months);
                if (raw.has_position) pattern.position = raw.position;
                if (raw.has_interval) pattern.interval = raw.interval;
                if (raw.has_occurrences) pattern.occurrences = raw.occurrences;
                std::uint32_t n = ::cadaclysm_calendar_work_time_periods(handle, index, exception, w, nullptr, 0);
                std::vector<double> flat(2 * static_cast<std::size_t>(n));
                if (n > 0) ::cadaclysm_calendar_work_time_periods(handle, index, exception, w, flat.data(), n);
                for (std::uint32_t i = 0; i < n; ++i) pattern.periods.emplace_back(flat[2 * i], flat[2 * i + 1]);
                time.pattern = std::move(pattern);
            }
            out.push_back(std::move(time));
        }
        return out;
    }

    detail::Ref<detail::SceneState> scene_;
};

// One task of a WorkSchedule, from WorkSchedule::tasks. Borrows from the scene like Node.
struct Task {
    // Its index in WorkSchedule::tasks.
    std::uint32_t index = 0;
    std::string name;
    // "" where none.
    std::string identification;
    // "attendance", "construction", "demolition", "dismantle", "disposal", "installation",
    // "logistic", "maintenance", "move", "operation", "removal", "renovation", "notdefined"
    // or "other".
    std::string kind;
    // The text of a user-defined kind (kind == "other"); "" otherwise.
    std::string kind_name;
    // Its status as the file writes it, "" where none.
    std::string status;
    bool milestone = false;
    // Every date pair it gives.
    TaskTime time;

    // The index of the work schedule this task belongs to (scene.schedules()[i]).
    std::uint32_t schedule_index() const { return schedule_; }

    // The index of the work calendar this task works on (scene.calendars()[i]), nothing where
    // it has none.
    std::optional<std::uint32_t> calendar_index() const {
        const CadaclysmScene* handle = scene_.get("Task").handle;
        std::uint32_t out = 0;
        if (!::cadaclysm_task_calendar(handle, schedule_, index, &out)) return std::nullopt;
        return out;
    }

    // The work calendar this task works on, nothing where it has none.
    std::optional<WorkCalendar> calendar() const {
        std::optional<std::uint32_t> c = calendar_index();
        if (!c) return std::nullopt;
        return WorkCalendar::read(scene_, *c);
    }

    // The summary task nesting it, nothing at the top.
    std::optional<Task> parent() const {
        const CadaclysmScene* handle = scene_.get("Task").handle;
        std::uint32_t out = 0;
        if (!::cadaclysm_task_parent(handle, schedule_, index, &out)) return std::nullopt;
        return read(scene_, schedule_, out);
    }

    // The nodes it builds or removes.
    std::vector<Node> nodes() const {
        const CadaclysmScene* handle = scene_.get("Task").handle;
        std::uint32_t count = ::cadaclysm_task_node_count(handle, schedule_, index);
        std::vector<std::uint32_t> raw(count);
        ::cadaclysm_task_nodes(handle, schedule_, index, raw.data(), count);
        std::vector<Node> out;
        out.reserve(count);
        for (std::uint32_t n : raw) out.push_back(Node(scene_, n));
        return out;
    }

    // Same schedule of the same scene, same index.
    bool operator==(const Task& other) const noexcept {
        return index == other.index && schedule_ == other.schedule_ && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const Task& other) const noexcept { return !(*this == other); }

private:
    friend class Scene;
    friend struct WorkSchedule;

    static Task read(const detail::Ref<detail::SceneState>& scene, std::uint32_t s, std::uint32_t t) {
        const CadaclysmScene* handle = scene.get("Task").handle;
        Task task;
        task.index = t;
        task.name = detail::text(::cadaclysm_task_name(handle, s, t));
        task.identification = detail::text(::cadaclysm_task_identification(handle, s, t));
        task.kind = detail::task_kind_word(::cadaclysm_task_kind(handle, s, t));
        task.kind_name = detail::text(::cadaclysm_task_kind_name(handle, s, t));
        task.status = detail::text(::cadaclysm_task_status(handle, s, t));
        task.milestone = ::cadaclysm_task_milestone(handle, s, t);
        CadaclysmTaskTime raw{};
        ::cadaclysm_task_time(handle, s, t, &raw);
        task.time.schedule_start = detail::given(raw.has_schedule_start, raw.schedule_start);
        task.time.schedule_finish = detail::given(raw.has_schedule_finish, raw.schedule_finish);
        task.time.early_start = detail::given(raw.has_early_start, raw.early_start);
        task.time.early_finish = detail::given(raw.has_early_finish, raw.early_finish);
        task.time.late_start = detail::given(raw.has_late_start, raw.late_start);
        task.time.late_finish = detail::given(raw.has_late_finish, raw.late_finish);
        task.time.actual_start = detail::given(raw.has_actual_start, raw.actual_start);
        task.time.actual_finish = detail::given(raw.has_actual_finish, raw.actual_finish);
        task.time.duration = detail::given(raw.has_duration, raw.duration);
        task.time.duration_kind = detail::duration_kind_word(::cadaclysm_task_duration_kind(handle, s, t));
        double work_days = 0;
        double work_seconds = 0;
        if (::cadaclysm_task_work_duration(handle, s, t, &work_days, &work_seconds)) {
            task.time.work_duration = WorkDuration{work_days, work_seconds};
        }
        task.scene_ = scene;
        task.schedule_ = s;
        return task;
    }

    detail::Ref<detail::SceneState> scene_;
    std::uint32_t schedule_ = 0;
};

// One compartment of a tolerance's datum reference frame: a letter ("A") or a common datum
// ("A-B"), with its modifiers.
struct PmiDatum {
    std::string label;
    std::vector<std::string> modifiers;
};

// One element a Pmi annotates: the node's index, element "face", "edge" or "body", index the
// face's position among the node's B-rep faces or the B-rep's id for the edge (0 for the
// body), and side 0, or 1 for the second side of a location dimension, which runs from side 0
// to side 1.
struct PmiTarget {
    std::uint32_t node = 0;
    std::string element;
    std::uint32_t index = 0;
    std::uint32_t side = 0;

    bool operator==(const PmiTarget& o) const {
        return node == o.node && element == o.element && index == o.index && side == o.side;
    }
    bool operator!=(const PmiTarget& o) const { return !(*this == o); }
};

// One item of the file's PMI: a datum, datum target, dimension, geometric tolerance, note or
// surface finish, or drawn presentation that presents none of them. From Scene::pmi; copied
// out of the scene when that is read, so it outlives the scene.
struct Pmi {
    // Its position in Scene::pmi().
    std::uint32_t index = 0;
    // "datum", "datum_target", "dimension", "tolerance", "note", "surface_finish" or
    // "graphical".
    std::string kind;
    // A tolerance's class ("flatness", "position", ...) or a dimension's ("diameter",
    // "linear_distance", ...); "" where the kind has no subtype.
    std::string type;
    // The file's own name for it, "" where it gives none.
    std::string name;
    // A datum's letter ("A") or a datum target's id ("A1"); "" otherwise.
    std::string label;
    // A note's text, or anything else the file says about the item in words.
    std::string text;
    // The item as a drawing writes it, with the standard symbols (UTF-8).
    std::string callout;
    // A dimension's nominal or a tolerance's zone, in document length units (radians for an
    // angular dimension), or nothing where the file gives none.
    std::optional<double> value;
    // A dimension's signed deviation below the nominal, or nothing.
    std::optional<double> lower;
    // A dimension's signed deviation above the nominal, or nothing.
    std::optional<double> upper;
    // A limits-and-fits class ("H7", "g6"), "" where there is none.
    std::string fit;
    // Its modifiers: "M", "L", "P", ... and words for the rest ("all_around", ...).
    std::vector<std::string> modifiers;
    // A tolerance's datum reference frame, in compartment order.
    std::vector<PmiDatum> datums;
    // What it annotates, sorted and without repeats.
    std::vector<PmiTarget> targets;
    // Its drawn presentation, polylines of x, y, z points in the document's coordinates.
    std::vector<std::vector<std::array<double, 3>>> polylines;
    // A per-unit tolerance's unit, in document length units: the length its zone holds over,
    // or, per unit area, a square's side, a rectangle's first side, a circle's diameter;
    // nothing for a zone over the whole feature. The callout writes it after the zone
    // ("⏥ 0.05/25×25").
    std::optional<double> unit_size;
    // A rectangular unit area's second side, or nothing.
    std::optional<double> unit_second_size;
    // The unit area: "square", "rectangular" or "circular"; "" for a unit length or no unit.
    std::string unit_area;
};

// A saved view's section plane: a point on it and its unit normal, in document
// coordinates. The view keeps the model on the side the normal points away from.
struct PmiClipPlane {
    std::array<double, 3> point{};
    std::array<double, 3> normal{};
};

// One saved view of the file: a named camera and the PMI items it shows. From
// Scene::pmi_views; copied out of the scene when that is read, so it outlives the scene.
struct PmiView {
    // Its position in Scene::pmi_views().
    std::uint32_t index = 0;
    // The file's name for it ("MBD_A"), "" where it gives none.
    std::string name;
    // Where the camera stands, in document coordinates.
    std::array<double, 3> eye{};
    // The unit vector it looks along.
    std::array<double, 3> direction{};
    // The unit vector up on the screen.
    std::array<double, 3> up{};
    // True for a central projection, false for a parallel one.
    bool perspective = false;
    // From the eye to the view plane, where the view window is window_width by window_height
    // -- all in document length units.
    double view_plane_distance = 0;
    double window_width = 0;
    double window_height = 0;
    // The clipping planes' distances from the eye, nothing where the view does not clip.
    std::optional<double> front_clip;
    std::optional<double> back_clip;
    // The section planes the view cuts the model with: it is shown only behind every one.
    // Empty for a view that does not cut.
    std::vector<PmiClipPlane> clip_planes;
    // The indices into Scene::pmi() of the items the view shows, ascending.
    std::vector<std::uint32_t> items;
};

namespace detail {
// The PMI of the scene behind `handle`: Scene::pmi(), and the kernel's Solid::from_node on a
// node's scene.
inline std::vector<Pmi> read_pmi(const CadaclysmScene* handle) {
    std::uint32_t count = ::cadaclysm_pmi_count(handle);
    std::vector<Pmi> out;
    out.reserve(count);
    // The kind code is -1 past the end: an item the count promised and the scene does not
    // answer ends the list rather than reading as empty strings.
    for (std::uint32_t i = 0; i < count && ::cadaclysm_pmi_kind(handle, i) >= 0; ++i) {
        Pmi item;
        item.index = i;
        item.kind = detail::text(::cadaclysm_pmi_kind_name(handle, i));
        item.type = detail::text(::cadaclysm_pmi_type(handle, i));
        item.name = detail::text(::cadaclysm_pmi_name(handle, i));
        item.label = detail::text(::cadaclysm_pmi_label(handle, i));
        item.text = detail::text(::cadaclysm_pmi_text(handle, i));
        item.callout = detail::text(::cadaclysm_pmi_callout(handle, i));
        double value = ::cadaclysm_pmi_value(handle, i);
        if (!std::isnan(value)) item.value = value;
        double lower = ::cadaclysm_pmi_lower(handle, i);
        if (!std::isnan(lower)) item.lower = lower;
        double upper = ::cadaclysm_pmi_upper(handle, i);
        if (!std::isnan(upper)) item.upper = upper;
        item.fit = detail::text(::cadaclysm_pmi_fit(handle, i));
        for (std::uint32_t m = 0, n = ::cadaclysm_pmi_modifier_count(handle, i); m < n; ++m)
            item.modifiers.push_back(detail::text(::cadaclysm_pmi_modifier(handle, i, m)));
        for (std::uint32_t d = 0, n = ::cadaclysm_pmi_datum_count(handle, i); d < n; ++d) {
            PmiDatum datum;
            datum.label = detail::text(::cadaclysm_pmi_datum_label(handle, i, d));
            std::string joined = detail::text(::cadaclysm_pmi_datum_modifiers(handle, i, d));
            std::size_t at = 0;
            while (!joined.empty()) {
                std::size_t comma = joined.find(',', at);
                datum.modifiers.push_back(joined.substr(at, comma == std::string::npos ? std::string::npos : comma - at));
                if (comma == std::string::npos) break;
                at = comma + 1;
            }
            item.datums.push_back(std::move(datum));
        }
        static const char* const elements[] = {"face", "edge", "body"};
        for (std::uint32_t k = 0, n = ::cadaclysm_pmi_target_count(handle, i); k < n; ++k) {
            std::uint32_t node = 0, element = 0, index = 0, side = 0;
            if (!::cadaclysm_pmi_target(handle, i, k, &node, &element, &index, &side) || element > 2) continue;
            item.targets.push_back(PmiTarget{node, elements[element], index, side});
        }
        for (std::uint32_t p = 0, n = ::cadaclysm_pmi_polyline_count(handle, i); p < n; ++p) {
            std::uint32_t points = ::cadaclysm_pmi_polyline(handle, i, p, nullptr, 0);
            std::vector<std::array<double, 3>> line(points);
            if (points) ::cadaclysm_pmi_polyline(handle, i, p, line.data()->data(), points);
            item.polylines.push_back(std::move(line));
        }
        double unit_size = ::cadaclysm_pmi_unit_size(handle, i);
        if (!std::isnan(unit_size)) item.unit_size = unit_size;
        double unit_second_size = ::cadaclysm_pmi_unit_second_size(handle, i);
        if (!std::isnan(unit_second_size)) item.unit_second_size = unit_second_size;
        item.unit_area = detail::text(::cadaclysm_pmi_unit_area(handle, i));
        out.push_back(std::move(item));
    }
    return out;
}

// The saved views of the scene behind `handle`: Scene::pmi_views().
inline std::vector<PmiView> read_pmi_views(const CadaclysmScene* handle) {
    std::uint32_t count = ::cadaclysm_pmi_view_count(handle);
    std::vector<PmiView> out;
    out.reserve(count);
    for (std::uint32_t v = 0; v < count; ++v) {
        double camera[14];
        // false past the end: a view the count promised and the scene does not answer ends
        // the list.
        if (!::cadaclysm_pmi_view_camera(handle, v, camera)) break;
        PmiView view;
        view.index = v;
        view.name = detail::text(::cadaclysm_pmi_view_name(handle, v));
        view.eye = {camera[0], camera[1], camera[2]};
        view.direction = {camera[3], camera[4], camera[5]};
        view.up = {camera[6], camera[7], camera[8]};
        view.view_plane_distance = camera[9];
        view.window_width = camera[10];
        view.window_height = camera[11];
        if (!std::isnan(camera[12])) view.front_clip = camera[12];
        if (!std::isnan(camera[13])) view.back_clip = camera[13];
        view.perspective = ::cadaclysm_pmi_view_perspective(handle, v) == 1;
        for (std::uint32_t k = 0, n = ::cadaclysm_pmi_view_clip_plane_count(handle, v); k < n; ++k) {
            double plane[6];
            if (!::cadaclysm_pmi_view_clip_plane(handle, v, k, plane)) break;
            view.clip_planes.push_back(PmiClipPlane{{plane[0], plane[1], plane[2]}, {plane[3], plane[4], plane[5]}});
        }
        for (std::uint32_t k = 0, n = ::cadaclysm_pmi_view_item_count(handle, v); k < n; ++k)
            view.items.push_back(::cadaclysm_pmi_view_item(handle, v, k));
        out.push_back(std::move(view));
    }
    return out;
}
}  // namespace detail

// A sequence between two tasks of one schedule. From WorkSchedule::links.
struct TaskLink {
    // The predecessor.
    Task from;
    // The successor.
    Task to;
    // "finish_start", "start_start", "finish_finish", "start_finish", "notdefined" or "other".
    std::string kind;
    // The text of a user-defined kind (kind == "other"); "" otherwise.
    std::string kind_name;
    // The time lag in seconds, or nothing where the file gives none.
    std::optional<double> lag;
};

// A building's programme: an IfcWorkSchedule and the tasks it controls. From
// Scene::schedules. Borrows from the scene like Node.
//
// at() says what each element it names is doing on a date. Dates are seconds since
// 1970-01-01T00:00, no zone.
struct WorkSchedule {
    // Its index in Scene::schedules.
    std::uint32_t index = 0;
    // Its name, else its identification, else "schedule #k" (k from 1, in file order).
    std::string name;
    // "" where none.
    std::string identification;
    // "planned", "actual", "baseline", "notdefined" or "other".
    std::string kind;
    // The text of a user-defined kind (kind == "other"); "" otherwise.
    std::string kind_name;
    // The schedule's start and finish, or nothing where the file gives none.
    std::optional<double> start;
    std::optional<double> finish;

    // Its tasks, in file order.
    std::vector<Task> tasks() const {
        const CadaclysmScene* handle = scene_.get("WorkSchedule").handle;
        std::uint32_t count = ::cadaclysm_task_count(handle, index);
        std::vector<Task> out;
        out.reserve(count);
        for (std::uint32_t t = 0; t < count; ++t) out.push_back(Task::read(scene_, index, t));
        return out;
    }

    // Its task links (IfcRelSequence), in file order.
    std::vector<TaskLink> links() const {
        const CadaclysmScene* handle = scene_.get("WorkSchedule").handle;
        std::vector<Task> all = tasks();
        std::uint32_t count = ::cadaclysm_task_link_count(handle, index);
        std::vector<TaskLink> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) {
            std::uint32_t from = 0;
            std::uint32_t to = 0;
            std::uint32_t kind = 0;
            double lag = 0;
            bool has_lag = false;
            if (!::cadaclysm_task_link(handle, index, i, &from, &to, &kind, &lag, &has_lag)) continue;
            out.push_back(TaskLink{all[from], all[to], detail::link_kind_word(kind),
                                   detail::text(::cadaclysm_task_link_kind_name(handle, index, i)),
                                   detail::given(has_lag, lag)});
        }
        return out;
    }

    // What each element this schedule names is doing on `date` (seconds since
    // 1970-01-01T00:00), in node order; elements no task names are not listed. `dates` is
    // "scheduled" or "actual" -- which of a task's dates to play. An Error for any other
    // `dates` ("dates must be 'scheduled' or 'actual'") and for a `date` that is not finite,
    // carrying cadaclysm_last_error()'s text unchanged.
    Result<std::vector<ElementState>> at(double date, std::string_view dates = "scheduled") const {
        std::uint32_t which = 0;
        if (dates == "actual") {
            which = 1;
        } else if (dates != "scheduled") {
            return Error{"dates must be 'scheduled' or 'actual'", Origin::reader};
        }
        const CadaclysmScene* handle = scene_.get("WorkSchedule").handle;
        std::int64_t count = ::cadaclysm_schedule_at(handle, index, date, which, nullptr, 0);
        if (count < 0) return detail::reader_error("at");
        std::vector<CadaclysmElementState> rows(static_cast<std::size_t>(count));
        std::int64_t filled = ::cadaclysm_schedule_at(handle, index, date, which, rows.data(),
                                                      static_cast<std::uint32_t>(count));
        if (filled < 0) return detail::reader_error("at");
        rows.resize(std::min(static_cast<std::size_t>(filled), rows.size()));
        std::vector<ElementState> out;
        out.reserve(rows.size());
        for (const CadaclysmElementState& row : rows) {
            out.push_back(ElementState{Node(scene_, row.node), detail::phase_word(row.phase), row.progress,
                                       detail::given(row.has_variance, row.variance)});
        }
        return out;
    }

    // Same scene, same index.
    bool operator==(const WorkSchedule& other) const noexcept {
        return index == other.index && scene_.identity() == other.scene_.identity();
    }
    bool operator!=(const WorkSchedule& other) const noexcept { return !(*this == other); }

private:
    friend class Scene;
    detail::Ref<detail::SceneState> scene_;
};

// ---- the scene ----------------------------------------------------------------------

// An open document. Move-only; closes when destroyed or on close(). Everything it
// hands back borrows from it.
class Scene {
public:
    Scene(Scene&&) noexcept = default;
    Scene& operator=(Scene&&) noexcept = default;
    Scene(const Scene&) = delete;
    Scene& operator=(const Scene&) = delete;
    ~Scene() = default;

    // The file this was read from (open_memory: the name it was given).
    const std::string& path() const { return state("path").path; }
    // The schema passed to open, if any.
    const std::optional<std::string>& schema_path() const { return state("schema_path").schema_path; }
    // The packed convention this was opened with.
    std::uint32_t convention() const { return state("convention").convention; }

    bool closed() const noexcept { return !state_ || !state_->live(); }
    // Give the scene back. Idempotent. Every borrowed view is invalid afterwards.
    void close() noexcept {
        if (state_) state_->close();
    }

    std::string version() const { return cadaclysm::version(); }
    std::string schema() const { return detail::text(::cadaclysm_schema(h())); }
    std::string schema_read() const { return detail::text(::cadaclysm_schema_read(h())); }

    // Whether the file was read under a schema other than the one it declared.
    bool substituted() const {
        std::string read = schema_read();
        if (read.empty()) return false;
        auto bare = [](std::string entry) {
            entry = entry.substr(0, entry.find('{'));
            const char* trim = " \t\r\n\f\v.";
            std::size_t first = entry.find_first_not_of(trim);
            if (first == std::string::npos) return std::string();
            entry = entry.substr(first, entry.find_last_not_of(trim) - first + 1);
            for (char& c : entry) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
            return entry;
        };
        std::string wanted = bare(read);
        std::string declared = schema();
        std::size_t start = 0;
        while (start <= declared.size()) {
            std::size_t end = declared.find(',', start);
            if (end == std::string::npos) end = declared.size();
            if (bare(declared.substr(start, end - start)) == wanted) return false;
            start = end + 1;
        }
        return true;
    }

    double metres_per_unit() const { return ::cadaclysm_metres_per_unit(h()); }
    // What the file declares about its own precision, as Tolerances: the absolute tolerance in
    // the file's own unit (beside metres_per_unit(), whatever convention the scene was opened
    // into) and the angular one in radians, nullopt for one it does not declare -- a 3dm's units
    // and tolerances, STEP's uncertainty, SAT's resabs, IGES's resolution; other formats declare
    // nothing. Each body read from the file carries a copy, which the kernel's verbs given a
    // nullopt tolerance work from.
    Tolerances tolerances() const {
        double absolute = std::nan("");
        double angular = std::nan("");
        ::cadaclysm_tolerances(h(), &absolute, &angular);
        Tolerances out;
        if (!std::isnan(absolute)) out.absolute = absolute;
        if (!std::isnan(angular)) out.angular = angular;
        return out;
    }

    // Draw every visible placement through the view library in use: on a window library
    // show() blocks until the window is closed; the terminal prints a still. view()
    // returns the Camera it was left at. Include <cadaclysm/view.hpp> to call them.
    template <class V = View, class O = ShowOptions>
    Result<void> show(const O& options = O{}) const {
        auto drawn = V::draw(*this, options, false);
        if (!drawn) return drawn.error();
        return {};
    }
    template <class V = View, class O = ShowOptions>
    auto view(const O& options = O{}) const {
        return V::draw(*this, options, true);
    }

    // The whole scene's bounds. Meshes all of it to find out.
    Bounds bounds() const {
        CadaclysmBounds raw = ::cadaclysm_bounds(h());
        Bounds b;
        for (int i = 0; i < 3; ++i) {
            b.min[i] = raw.min[i];
            b.max[i] = raw.max[i];
        }
        return b;
    }

    // bounds(), in `double`. This meshes all of it too, being the only way to know how
    // far it reaches.
    Bounds64 bounds64() const {
        CadaclysmBounds64 raw = ::cadaclysm_bounds64(h());
        Bounds64 b;
        for (int i = 0; i < 3; ++i) {
            b.min[i] = raw.min[i];
            b.max[i] = raw.max[i];
        }
        return b;
    }

    std::vector<std::string> diagnostics() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_diagnostic_count(scene);
        std::vector<std::string> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(detail::text(::cadaclysm_diagnostic(scene, i)));
        return out;
    }

    // diagnostics() as structured JSON, `[{"level", "code", "message", "faces", "edges",
    // "nodes"}]`, one entry per line, in order (cadaclysm_diagnostics_json).
    std::string diagnostics_json() const { return detail::text(::cadaclysm_diagnostics_json(h())); }

    // diagnostics() structured: one Diagnostic per line, in order, `message` the line
    // unchanged. The readers write prose, so `level` ("info" or "warning") and `code`
    // ("assumed_unit", "unread", "dropped", "unbuilt", "schema", "assumed" or "note") are read
    // off its words; `faces`, `edges` and `nodes` are empty.
    Result<std::vector<Diagnostic>> diagnostic_entries() const {
        const char* raw = ::cadaclysm_diagnostics_json(h());
        if (!raw) return detail::reader_error("diagnostics_json");
        return parse_diagnostics(raw);
    }

    // What the reader built but the geometry stage could not finish -- a face that
    // would not trim, a surface that would not mesh. diagnostics() is what the file
    // held that could not be read; this is what the geometry did.
    std::vector<std::string> geometry_diagnostics() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_geometry_diagnostic_count(scene);
        std::vector<std::string> out;
        out.reserve(count);
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(detail::text(::cadaclysm_geometry_diagnostic(scene, i)));
        return out;
    }

    // The member a .zip was opened through, or nothing.
    std::optional<std::string> source_name() const {
        const char* raw = ::cadaclysm_source_name(h());
        if (!raw) return std::nullopt;
        return std::string(raw);
    }

    // The 4x4 (rows) that puts Node surfaces in the space everything else is in.
    Matrix4 surface_matrix() const {
        std::array<float, 16> out{};
        ::cadaclysm_surface_matrix(h(), out.data());
        return detail::rows_of(out.data());
    }

    std::uint32_t size() const { return ::cadaclysm_node_count(h()); }

    std::optional<Node> node(std::uint32_t index) const {
        if (index >= size()) return std::nullopt;
        return Node(ref(), index);
    }

    std::vector<Node> nodes() const {
        std::uint32_t count = size();
        std::vector<Node> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Node(r, i));
        return out;
    }

    // How many images the scene's materials name (image()); 0 for every format but glTF.
    std::uint32_t image_count() const { return ::cadaclysm_image_count(h()); }

    // Image `index` (0 to image_count() - 1), encoded as the file held it -- the
    // base_color_image a Material names, its bytes copied out. An Error past the last, in
    // Python's IndexError words.
    Result<Image> image(std::uint32_t index) const {
        const CadaclysmScene* scene = h();
        CadaclysmImage raw{};
        if (!::cadaclysm_image(scene, index, &raw)) {
            return Error{"image " + std::to_string(index) + ": the scene has " +
                             std::to_string(::cadaclysm_image_count(scene)),
                         Origin::reader};
        }
        Image out;
        if (raw.bytes && raw.size) out.data.assign(raw.bytes, raw.bytes + raw.size);
        out.mime = detail::text(raw.mime);
        out.name = detail::text(raw.name);
        return out;
    }

    // The indices of the nodes a filter matches -- `class == solid and name == Wall`.
    // An error carries the parser's own message; an empty result is not an error.
    Result<std::vector<std::uint32_t>> query(const std::string& filter) const {
        const CadaclysmScene* scene = h();
        std::uint32_t total = ::cadaclysm_query(scene, filter.c_str(), nullptr, 0);
        if (total == 0) {
            std::string reason = detail::text(::cadaclysm_last_error());
            if (!reason.empty()) return Error{detail::file_name(path()) + ": " + reason, Origin::reader};
            return std::vector<std::uint32_t>();
        }
        std::vector<std::uint32_t> out(total);
        std::uint32_t written = ::cadaclysm_query(scene, filter.c_str(), out.data(), total);
        out.resize(written < total ? written : total);
        return out;
    }

    std::vector<Placement> placements() const {
        std::uint32_t count = ::cadaclysm_placement_count(h());
        std::vector<Placement> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Placement(r, i));
        return out;
    }

    // The file's mechanism: rigid bodies and the joints between them. Empty when the
    // file names no mechanism.
    std::vector<Link> links() const {
        std::uint32_t count = ::cadaclysm_link_count(h());
        std::vector<Link> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Link(r, i));
        return out;
    }

    std::vector<Joint> joints() const {
        std::uint32_t count = ::cadaclysm_joint_count(h());
        std::vector<Joint> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(Joint(r, i));
        return out;
    }

    // The file's named mechanism states, e.g. STEP's MECHANISM_STATE_REPRESENTATION.
    // Empty for a file that records none.
    std::vector<State> states() const {
        std::uint32_t count = ::cadaclysm_state_count(h());
        std::vector<State> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(detail::read_state(r, i));
        return out;
    }

    // The file's motion sequences -- INTERPOLATED_CONFIGURATION_SEQUENCE, each a named walk
    // through its states. Empty for a file that records none.
    std::vector<Sequence> sequences() const {
        const CadaclysmScene* handle = h();
        std::uint32_t count = ::cadaclysm_sequence_count(handle);
        std::vector<Sequence> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) {
            Sequence sequence;
            sequence.index = i;
            sequence.name = detail::text(::cadaclysm_sequence_name(handle, i));
            sequence.closed = ::cadaclysm_sequence_closed(handle, i);
            double per_unit = ::cadaclysm_sequence_seconds_per_unit(handle, i);
            if (per_unit > 0) sequence.seconds_per_unit = per_unit;
            std::uint32_t segments = ::cadaclysm_sequence_segment_count(handle, i);
            for (std::uint32_t k = 0; k < segments; ++k) {
                std::uint32_t state = 0;
                double t = 0;
                std::uint32_t interpolation = 0;
                if (::cadaclysm_sequence_segment(handle, i, k, &state, &t, &interpolation)) {
                    sequence.segments.push_back(
                        Segment{detail::read_state(r, state), t, detail::interpolation_word(interpolation)});
                }
            }
            sequence.scene_ = r;
            out.push_back(std::move(sequence));
        }
        return out;
    }

    // The file's work schedules -- IfcWorkSchedule, each a programme of tasks. Empty for a
    // file that records none.
    std::vector<WorkSchedule> schedules() const {
        const CadaclysmScene* handle = h();
        std::uint32_t count = ::cadaclysm_schedule_count(handle);
        std::vector<WorkSchedule> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) {
            WorkSchedule schedule;
            schedule.index = i;
            schedule.name = detail::text(::cadaclysm_schedule_name(handle, i));
            schedule.identification = detail::text(::cadaclysm_schedule_identification(handle, i));
            schedule.kind = detail::schedule_kind_word(::cadaclysm_schedule_kind(handle, i));
            schedule.kind_name = detail::text(::cadaclysm_schedule_kind_name(handle, i));
            double value = 0;
            if (::cadaclysm_schedule_start(handle, i, &value)) schedule.start = value;
            if (::cadaclysm_schedule_finish(handle, i, &value)) schedule.finish = value;
            schedule.scene_ = r;
            out.push_back(std::move(schedule));
        }
        return out;
    }

    // The file's PMI -- datums, dimensions, geometric tolerances, notes and their drawn
    // presentation -- in the reader's order; empty for a file that carries none.
    std::vector<Pmi> pmi() const { return detail::read_pmi(h()); }

    // The file's saved views -- named cameras, each showing some of pmi() -- in the file's
    // order; empty for a file that carries none.
    std::vector<PmiView> pmi_views() const { return detail::read_pmi_views(h()); }

    // The file's work calendars -- IfcWorkCalendar, each when work happens. Empty for a file
    // that records none.
    std::vector<WorkCalendar> calendars() const {
        const CadaclysmScene* handle = h();
        std::uint32_t count = ::cadaclysm_calendar_count(handle);
        std::vector<WorkCalendar> out;
        out.reserve(count);
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) out.push_back(WorkCalendar::read(r, i));
        return out;
    }

    // The link the file declares as the mechanism's base, or nothing when it declares
    // none (the default ground is then the link on the most joints; see pose()).
    std::optional<Link> base() const {
        std::uint32_t index = ::cadaclysm_kinematics_base(h());
        if (index == NONE) return std::nullopt;
        return Link(ref(), index);
    }

    // The mechanism posed by `values`: one (joint, values) row per joint to set -- exactly
    // StateValue's own row type, so pose(state.values) poses like pose_state(state) --
    // with `ground` (a Link, or nothing for the default ground) held fixed. Values outside
    // a freedom's range are used as given and reported in the answer's out_of_range.
    //
    // An Error on a bad row (a joint given twice, one with the wrong number of values,
    // ...) or a file with no mechanism, carrying cadaclysm_last_error()'s text unchanged.
    Result<Pose> pose(const std::vector<StateValue>& values = {}, std::optional<Link> ground = std::nullopt) const {
        std::vector<std::uint32_t> joints;
        std::vector<std::uint32_t> counts;
        std::vector<double> flat;
        joints.reserve(values.size());
        counts.reserve(values.size());
        for (const StateValue& row : values) {
            joints.push_back(row.joint.index());
            counts.push_back(static_cast<std::uint32_t>(row.values.size()));
            flat.insert(flat.end(), row.values.begin(), row.values.end());
        }
        std::uint32_t ground_index = ground ? ground->index() : NONE;
        CadaclysmPose* ptr = ::cadaclysm_pose(h(), joints.empty() ? nullptr : joints.data(),
                                              counts.empty() ? nullptr : counts.data(),
                                              flat.empty() ? nullptr : flat.data(),
                                              static_cast<std::uint32_t>(values.size()), ground_index);
        if (!ptr) return detail::reader_error("pose");
        return copy_pose_(ref(), ptr);
    }

    // The mechanism posed by `state`'s values, with `ground` held fixed as pose() does. An
    // Error as pose() does.
    Result<Pose> pose_state(const State& state, std::optional<Link> ground = std::nullopt) const {
        std::uint32_t ground_index = ground ? ground->index() : NONE;
        CadaclysmPose* ptr = ::cadaclysm_pose_state(h(), state.index, ground_index);
        if (!ptr) return detail::reader_error("pose");
        return copy_pose_(ref(), ptr);
    }

    std::vector<Node> roots() const {
        const CadaclysmScene* scene = h();
        std::uint32_t count = ::cadaclysm_root_count(scene);
        std::vector<Node> out;
        detail::Ref<detail::SceneState> r = ref();
        for (std::uint32_t i = 0; i < count; ++i) {
            std::uint32_t index = ::cadaclysm_root(scene, i);
            if (index != NONE) out.push_back(Node(r, index));
        }
        return out;
    }

    // Every node under every root, parents before children.
    std::vector<Node> walk() const {
        std::vector<Node> out;
        for (const Node& root : roots()) {
            std::vector<Node> below = root.walk();
            out.insert(out.end(), below.begin(), below.end());
        }
        return out;
    }

    // Mesh every node now, over every core. Safe to watch from another thread.
    std::uint32_t realize_all() const { return ::cadaclysm_realize_all(h()); }
    // realize_all, leaving the parts that carry exact surfaces alone when
    // skip_surfaced (the surface path draws those without triangles). How many it
    // meshed.
    std::uint32_t realize_meshes(bool skip_surfaced = true) const {
        return ::cadaclysm_realize_meshes(h(), skip_surfaced ? 1u : 0u);
    }
    std::uint32_t realized() const { return ::cadaclysm_realized(h()); }
    std::uint32_t realize_total() const { return ::cadaclysm_realize_total(h()); }
    // Stop realize_all, for the life of the scene.
    void cancel() const { ::cadaclysm_cancel(h()); }

    // Drop every mesh the scene has built; the next ask rebuilds. What it frees is the
    // document's own mesh: the Mesh64s handed out before it lend that and are over freed
    // memory, so this counts the forget and a checked build reports one of them rather
    // than reading it. Mesh, Polylines and the Béziers are the library's own caches,
    // which a forget does not touch (the C ABI says so) and which stay good until the
    // scene closes; a Node is an index and keeps working.
    void forget_meshes() const {
        detail::SceneState& scene = state("forget_meshes");
        ::cadaclysm_forget_meshes(scene.handle);
        ++scene.forgets;
    }

    // Every placement of every shape as one file: "glb", "gltf", "obj", "usda", "3mf", "ply"
    // (binary) or "ply-ascii" -- PLY with every placement baked into one body.
    Result<void> save(const std::string& path, const std::string& format = "glb") const {
        if (!::cadaclysm_scene_save(h(), path.c_str(), format.c_str())) {
            return detail::reader_error(("could not write " + path).c_str());
        }
        return {};
    }

    // Every visible placement's wireframe as SVG text, from the camera `options`
    // describes -- the library's own camera, not a viewer. See SvgOptions.
    Result<std::string> svg_text(const SvgOptions& options = SvgOptions()) const {
        CADACLYSM_TRY(raw, detail::build_svg_options(options, detail::default_up_of(convention())));
        const char* text = ::cadaclysm_scene_svg_text(h(), &raw);
        if (!text) return detail::reader_error("svg");
        return std::string(text);
    }
    // svg_text() written to `path` by the library itself.
    Result<void> svg(const std::string& path, const SvgOptions& options = SvgOptions()) const {
        CADACLYSM_TRY(raw, detail::build_svg_options(options, detail::default_up_of(convention())));
        if (!::cadaclysm_scene_svg(h(), path.c_str(), &raw)) {
            return detail::reader_error(("could not write " + path).c_str());
        }
        return {};
    }

private:
    friend Result<Scene> open(const std::string&, const OpenOptions&);
    friend Result<Scene> open_memory(const void*, std::size_t, const std::string&, const OpenOptions&);

    explicit Scene(std::shared_ptr<detail::SceneState> owned) : state_(std::move(owned)) {}

    // Reads everything out of a CadaclysmPose* into a Pose, then frees it (ruling 2 of the
    // posing plan: wrappers copy eagerly, never holding the C pointer). The guard's
    // destructor frees the handle even if copying throws (e.g. std::bad_alloc), even
    // though nothing else in this header does.
    static Pose copy_pose_(const detail::Ref<detail::SceneState>& scene_ref, CadaclysmPose* pose_ptr) {
        struct Guard {
            CadaclysmPose* ptr;
            ~Guard() { ::cadaclysm_pose_free(ptr); }
        } guard{pose_ptr};

        // Pose is an aggregate with no default constructor (Link has none), so every
        // field is built here and handed to Pose{...} at the end rather than assigned
        // into a default-constructed Pose.
        Link ground(scene_ref, ::cadaclysm_pose_ground(pose_ptr));

        std::vector<std::array<double, 16>> transforms;
        std::uint32_t node_count = ::cadaclysm_pose_node_count(pose_ptr);
        transforms.reserve(node_count);
        for (std::uint32_t node = 0; node < node_count; ++node) {
            std::array<double, 16> raw{};
            ::cadaclysm_pose_node_transform(pose_ptr, node, raw.data());
            transforms.push_back(raw);
        }

        std::vector<Joint> unsolved;
        std::uint32_t unsolved_count = ::cadaclysm_pose_unsolved_count(pose_ptr);
        for (std::uint32_t i = 0; i < unsolved_count; ++i) {
            std::uint32_t joint = ::cadaclysm_pose_unsolved(pose_ptr, i);
            if (joint != NONE) unsolved.push_back(Joint(scene_ref, joint));
        }

        std::vector<std::string> diagnostics;
        std::uint32_t diagnostic_count = ::cadaclysm_pose_diagnostic_count(pose_ptr);
        for (std::uint32_t i = 0; i < diagnostic_count; ++i) {
            const char* text = ::cadaclysm_pose_diagnostic(pose_ptr, i);
            if (text) diagnostics.push_back(detail::text(text));
        }

        std::vector<std::tuple<Joint, std::uint32_t, double>> out_of_range;
        std::uint32_t out_of_range_count = ::cadaclysm_pose_out_of_range_count(pose_ptr);
        for (std::uint32_t i = 0; i < out_of_range_count; ++i) {
            std::uint32_t joint = 0;
            std::uint32_t freedom = 0;
            double value = 0;
            if (::cadaclysm_pose_out_of_range(pose_ptr, i, &joint, &freedom, &value)) {
                out_of_range.emplace_back(Joint(scene_ref, joint), freedom, value);
            }
        }

        return Pose{std::move(ground), std::move(unsolved), std::move(diagnostics), std::move(out_of_range), std::move(transforms)};
    }

    friend struct detail::ViewAccess;
    detail::SceneState& state(const char* what) const {
        if (!state_) detail::bad_access(what, "the scene is empty (moved from)");
        if (!state_->live()) detail::bad_access(what, "the scene is closed");
        return *state_;
    }
    CadaclysmScene* h(const char* what = "Scene") const { return state(what).handle; }
    detail::Ref<detail::SceneState> ref() const {
        state("Scene");
        return detail::Ref<detail::SceneState>(state_);
    }

    std::shared_ptr<detail::SceneState> state_;
    friend struct Sequence;
};

inline Result<Pose> Sequence::pose(double t, std::optional<Link> ground) const {
    std::uint32_t ground_index = ground ? ground->index() : NONE;
    CadaclysmPose* ptr = ::cadaclysm_pose_sequence(scene_.get("Sequence").handle, index, t, ground_index);
    if (!ptr) return detail::reader_error("pose");
    return Scene::copy_pose_(scene_, ptr);
}

// ---- schemas --------------------------------------------------------------------------

// The schema a STEP or IFC file says it speaks, from its FILE_SCHEMA line.
inline Result<std::string> declared_schema(const std::string& model) {
    std::ifstream in(detail::fs_path(model), std::ios::binary);
    if (!in) return Error{model + ": cannot read", Origin::reader};
    std::string head(8192, '\0');
    in.read(&head[0], static_cast<std::streamsize>(head.size()));
    head.resize(static_cast<std::size_t>(in.gcount()));
    std::string upper = head;
    for (char& c : upper) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    std::size_t at = upper.find("FILE_SCHEMA");
    if (at == std::string::npos) return std::string();
    // FILE_SCHEMA \s* ( \s* ( \s* '<name>'
    std::size_t i = at + 11;
    auto skip_space = [&] { while (i < head.size() && std::isspace(static_cast<unsigned char>(head[i]))) ++i; };
    for (char expected : {'(', '('}) {
        skip_space();
        if (i >= head.size() || head[i] != expected) return std::string();
        ++i;
    }
    skip_space();
    if (i >= head.size() || head[i] != '\'') return std::string();
    std::size_t end = head.find('\'', i + 1);
    if (end == std::string::npos || end == i + 1) return std::string();
    return head.substr(i + 1, end - i - 1);
}

// `schema` resolved against `model`: one .exp to use, or a list of fallbacks to try.
struct SchemaChoice {
    std::optional<std::string> chosen;
    std::vector<std::string> fallbacks;
};

inline Result<SchemaChoice> resolve_schema(const std::string& model, const std::optional<std::string>& schema) {
    namespace fs = std::filesystem;
    if (!schema) return SchemaChoice{};
    std::error_code ignored;
    fs::path dir = detail::fs_path(*schema);
    if (fs::is_regular_file(dir, ignored)) return SchemaChoice{*schema, {}};
    if (!fs::is_directory(dir, ignored)) {
        return Error{"schema " + *schema + " is neither a file nor a directory", Origin::reader};
    }
    std::vector<fs::path> available;
    // A range-for's implicit operator++ throws on an OS error advancing the scan;
    // only increment(error_code&) does not. Walk it by hand so a bad entry (an
    // unreadable directory, a broken symlink) reports through Result instead.
    std::error_code scan;
    fs::directory_iterator it(dir, scan);
    fs::directory_iterator end;
    while (!scan && it != end) {
        if (it->path().extension() == ".exp") available.push_back(it->path());
        it.increment(scan);
    }
    if (scan) return Error{"schema " + *schema + ": " + scan.message(), Origin::reader};
    std::sort(available.begin(), available.end());
    if (available.empty()) return Error{"no .exp schemas in " + *schema, Origin::reader};
    auto plain = [](const std::string& name) {
        std::string out;
        for (char c : name) {
            if (std::isalnum(static_cast<unsigned char>(c))) out += static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        }
        return out;
    };
    CADACLYSM_TRY(declared_text, declared_schema(model));
    std::string declared = plain(declared_text);
    const fs::path* best = nullptr;
    std::size_t best_length = 0;
    for (const fs::path& exp : available) {
        std::string stem = plain(detail::utf8(exp.stem()));
        bool matches = !declared.empty() && (declared.rfind(stem, 0) == 0 || stem.rfind(declared, 0) == 0);
        if (matches && (!best || stem.size() > best_length)) {  // the most specific match wins
            best = &exp;
            best_length = stem.size();
        }
    }
    if (best) return SchemaChoice{detail::utf8(*best), {}};
    SchemaChoice choice;
    for (const fs::path& exp : available) choice.fallbacks.push_back(detail::utf8(exp));
    return choice;
}

// ---- opening --------------------------------------------------------------------------

namespace detail {
inline void fill_options(CadaclysmOpenOptions& raw, const OpenOptions& options) {
    ::cadaclysm_open_options_init(&raw);
    raw.convention = options.convention & ~(FILE_UNITS | UV_WORLD);
    raw.file_units = (options.convention & FILE_UNITS) != 0;
    raw.uvs = (options.convention & UV_WORLD) ? CADACLYSM_UV_WORLD_SCALE : CADACLYSM_UV_NONE;
    raw.colors = options.colors ? CADACLYSM_COLORS_PER_FACE : CADACLYSM_COLORS_NONE;
    raw.source_meters_per_unit = options.source_metres_per_unit;
    raw.lightmap_resolution = options.lightmap_resolution;
    raw.recognize_tolerance = options.recognize_tolerance;
    raw.heal = options.heal ? options.heal->c_str() : nullptr;  // `options` outlives the open call
}

inline Result<void> check_schema(const OpenOptions& options) {
    std::error_code ignored;
    if (options.schema && !std::filesystem::exists(fs_path(*options.schema), ignored)) {
        return Error{"schema " + *options.schema + " is neither a file nor a directory", Origin::reader};
    }
    return {};
}
}  // namespace detail

// Open a CAD file. The library converts into `options.convention` on the way out.
inline Result<Scene> open(const std::string& path, const OpenOptions& options) {
    std::error_code ignored;
    if (!std::filesystem::exists(detail::fs_path(path), ignored)) {
        return Error{path + ": no such file", Origin::reader};
    }
    CADACLYSM_TRY_VOID(detail::check_schema(options));
    CadaclysmOpenOptions raw;
    detail::fill_options(raw, options);
    const char* schemas[1] = {options.schema ? options.schema->c_str() : nullptr};
    if (options.schema) {
        raw.schemas = schemas;
        raw.schema_count = 1;
    }
    CadaclysmScene* handle = ::cadaclysm_open(path.c_str(), &raw);
    if (!handle) return detail::named_error(detail::file_name(path));
    auto state = std::make_shared<detail::SceneState>();
    state->handle = handle;
    state->path = path;
    state->schema_path = options.schema;
    state->convention = options.convention;
    return Scene(std::move(state));
}

// Open a CAD file already in memory. `format` names the kind as an extension would:
// "step", "ifc", "igs", "brep", "3dm", "scad", "3mf", "ply" (a leading dot is ignored).
inline Result<Scene> open_memory(const void* data, std::size_t size, const std::string& format,
                                 const OpenOptions& options) {
    CADACLYSM_TRY_VOID(detail::check_schema(options));
    CadaclysmOpenOptions raw;
    detail::fill_options(raw, options);
    const char* schemas[1] = {options.schema ? options.schema->c_str() : nullptr};
    if (options.schema) {
        raw.schemas = schemas;
        raw.schema_count = 1;
    }
    CadaclysmScene* handle =
        ::cadaclysm_open_memory(static_cast<const std::uint8_t*>(data), size, format.c_str(), &raw);
    if (!handle) return detail::named_error(options.name);
    auto state = std::make_shared<detail::SceneState>();
    state->handle = handle;
    state->path = options.name;
    state->schema_path = options.schema;
    state->convention = options.convention;
    return Scene(std::move(state));
}

}  // namespace CADACLYSM_ABI
}  // namespace cadaclysm

#endif  // CADACLYSM_HPP
