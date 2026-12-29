// Gym training, the part a script cannot do. GPL-3.0.
//
// 1. Exercises. The game's gym scripts report every exercise to the game's own statistics, with two natives that VISE's
//    catalog lists: STATS::_STAT_GYM_EXERCISE_STARTED (gym, exercise) and STATS::_STAT_GYM_EXERCISE_RESULT (gym,
//    exercise, score, good). This listens to both and passes each report on as the event "gym_training.exercise".
//    The game's own call always goes through unchanged.
// 2. Levels. vi_body.asi keeps the muscle groups, but ViceHook loads that one, so it cannot send VISE events itself. This
//    reads its export once a second and sends "gym_training.levels" for the menu page.
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <vise.h>
#include <stdio.h>
#include <string.h>
#include <stdint.h>

namespace {
using Read = uint32_t(WINAPI *)(uint32_t lead, float *out);
constexpr const char *kLeads[2] = { "lucia", "jason" };
const vise_host_api_v1 *g_host;
vise_handle_t g_tick, g_event;
Read g_read;
double g_wait;
// Up to 1.000 for each number: 2 x 12 x 6 characters and the names.
constexpr int kMuscles = 12, kText = 256;
char g_last[2][kText];

// How the game calls a native: one 8-byte cell per argument. A negative count only asks the handler for its hash.
struct Call { const uint64_t *args; uint64_t *result; int32_t count; };
using Handler = void (*)(Call *);
struct Native { uint64_t hash; uint64_t rva; int32_t args; bool finished; Handler detour; Handler original; vise_handle_t hook; };

void report(const Native &n, const Call *c) {
    if (!c || !c->args || c->count < n.args) return;
    const auto cell = [&](int i) { return static_cast<uint32_t>(c->args[i]); };
    char t[160];
    const int len = snprintf(t, sizeof t, "{\"finished\":%s,\"gym\":\"%08x\",\"exercise\":\"%08x\",\"score\":%d,\"good\":%s}",
        n.finished ? "true" : "false", cell(0), cell(1), n.finished ? static_cast<int>(cell(2)) : 0, n.finished && cell(3) ? "true" : "false");
    if (len > 0 && len < static_cast<int>(sizeof t))
        g_host->emit_event(g_host->ctx, vise_str_view_t{ "gym_training.exercise", 21 }, vise_str_view_t{ t, static_cast<size_t>(len) }, VISE_EVENT_EMIT_DEFERRED);
}
void on_started(Call *);
void on_result(Call *);
Native g_started{ 0x2D863BDBD9D067A5, 0x04463AB0, 2, false, on_started };
Native g_result{ 0xE5DA754A18F1D809, 0x04463A50, 4, true, on_result };
// Reported first: the game may reuse the cells.
void on_started(Call *c) { report(g_started, c); g_started.original(c); }
void on_result(Call *c) { report(g_result, c); g_result.original(c); }

void say(vise_log_level_t level, const char *text) { g_host->log(g_host->ctx, level, vise_str_view_t{ text, strlen(text) }); }

// A native's handler carries its own hash in its code (at most 0x60 bytes long here), so another build of the game is
// noticed before anything is touched.
bool is_handler(const vise_target_image_info_v1 &image, const Native &n) {
    constexpr uint64_t kSpan = 0x60;
    if (n.rva + kSpan > image.image_size) return false;
    const auto *code = reinterpret_cast<const uint8_t *>(image.base_address + n.rva);
    for (uint64_t i = 0; i + sizeof n.hash <= kSpan; ++i) if (!memcmp(code + i, &n.hash, sizeof n.hash)) return true;
    return false;
}
bool listen() {
    vise_target_image_info_v1 image{};
    image.size = sizeof image;
    if (g_host->target_image(g_host->ctx, &image) != VISE_OK || !is_handler(image, g_started) || !is_handler(image, g_result)) {
        say(VISE_LOG_WARN, "gym training: this build of the game is not known, exercises are not heard");
        return false;
    }
    bool all = true;
    Native *const both[] = { &g_started, &g_result };
    for (Native *n : both) {
        vise_hook_desc_v1 d{};
        d.size = sizeof d;
        d.target_rva = n->rva;
        d.detour = reinterpret_cast<void *>(n->detour);
        d.original = reinterpret_cast<void **>(&n->original);
        const vise_status_t s = g_host->register_hook(g_host->ctx, &d, &n->hook);
        if (s == VISE_OK) continue;
        all = false;
        char t[160];
        snprintf(t, sizeof t, "gym training: cannot hear exercises %s (status %d)%s", n->finished ? "finish" : "start", static_cast<int>(s),
            s == VISE_ERR_ALREADY_REGISTERED ? ": another plugin listens there, is jacked.asi still installed?" : "");
        say(VISE_LOG_WARN, t);
    }
    return all;
}

// "name":[...] with the numbers of every muscle.
int list(char *out, size_t room, const char *name, const float *v) {
    int at = snprintf(out, room, ",\"%s\":[", name);
    for (int i = 0; i < kMuscles; ++i) at += snprintf(out + at, room - at, i ? ",%.3f" : "%.3f", v[i]);
    return at + snprintf(out + at, room - at, "]");
}
void tell(int lead, bool again) {
    float v[2 * kMuscles];
    char t[kText];
    int len;
    if (g_read(lead, v)) {
        len = snprintf(t, sizeof t, "{\"lead\":\"%s\",\"on\":true", kLeads[lead]);
        len += list(t + len, sizeof t - len, "shown", v);
        len += list(t + len, sizeof t - len, "trained", v + kMuscles);
        len += snprintf(t + len, sizeof t - len, "}");
    } else {
        len = snprintf(t, sizeof t, "{\"lead\":\"%s\",\"on\":false}", kLeads[lead]);
    }
    if (len <= 0 || len >= static_cast<int>(sizeof t) || (!again && !strcmp(t, g_last[lead]))) return;
    memcpy(g_last[lead], t, len + 1);
    g_host->emit_event(g_host->ctx, vise_str_view_t{ "gym_training.levels", 19 }, vise_str_view_t{ t, static_cast<size_t>(len) }, VISE_EVENT_EMIT_DEFERRED);
}
void look(bool again) {
    if (!g_read) {
        // ViceHook can load vi_body later than VISE loads this.
        const HMODULE m = GetModuleHandleW(L"vi_body.asi");
        g_read = m ? reinterpret_cast<Read>(reinterpret_cast<void *>(GetProcAddress(m, "vi_body_gym12"))) : nullptr;
    }
    if (g_read) for (int lead = 0; lead < 2; ++lead) tell(lead, again);
}
void VISE_CALL on_tick(void *, double dt) {
    if ((g_wait -= dt) > 0) return;
    g_wait = 1.0;
    look(false);
}
void VISE_CALL on_event(void *, vise_str_view_t name, vise_str_view_t) {
    if (name.len == 16 && !memcmp(name.data, "gym_training.ask", 16)) look(true);
}
} // namespace

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *host, vise_plugin_info_v1 *info) {
    if (!vise_host_compatible(host) || !info) return VISE_ERR_ABI_MISMATCH;
    g_host = host;
    info->size = sizeof *info; info->abi_major = VISE_ABI_MAJOR; info->abi_minor = VISE_ABI_MINOR;
    info->name = vise_str_view_t{ "gym_training", 12 }; info->version = vise_str_view_t{ "0.4.0", 5 }; info->author = vise_str_view_t{ "M. Roshi", 8 };
    if (listen()) say(VISE_LOG_INFO, "gym training: hears the game's exercises");
    const vise_status_t a = host->register_tick(host->ctx, on_tick, nullptr, &g_tick);
    return a != VISE_OK ? a : host->subscribe_event(host->ctx, vise_str_view_t{ "gym_training.ask", 16 }, on_event, nullptr, &g_event);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *) { g_read = nullptr; }
