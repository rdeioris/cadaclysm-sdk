// Package view draws through a view library -- one that implements cadaclysm_view.h --
// opened at run time: by default the GPU window (cadaclysm_view, on wgpu) on Windows where it
// is found, else the terminal (cadaclysm_terminal), and elsewhere the terminal, else the GPU
// window; the GPU window after UseWgpu, the terminal after UseTerminal, any other with
// Use(path) or CADACLYSM_VIEW.
// Nothing of it is linked; a program that draws only meshes, lines, curves or images loads
// neither the reader nor the kernel. Python's cadaclysm.view, in Go.
//
// # Drawing
//
//	solid, _ := blacksmith.Sphere(10)
//	view.UseWgpu()          // else the terminal prints a still
//	solid.Show(nil)         // blocks until the window is closed
//	cam, _ := solid.View(&view.ShowOptions{View: "top"})
//
// A View of your own holds several items and stays open:
//
//	v, _ := view.New(&view.Options{Title: "Parts", Width: 900, Height: 600})
//	defer v.Close()
//	item, _ := v.ShowSolid(solid, blacksmith.DefaultTolerance, nil)
//	item.SetColour([3]float32{0.9, 0.3, 0.1}) // or "#e64d1a", "tomato"
//	v.Frame()
//	v.Run()                 // or Pump in a loop of your own
//
// Offscreen needs no display (SSH, CI): Image and Save read its pixels. InWindow draws in
// a host's native window; the host forwards Input, Resize and Draw.
//
// # Where the library is found
//
// UseTerminal reads CADACLYSM_TERMINAL_LIBRARY, UseWgpu CADACLYSM_VIEW_LIBRARY (the library
// or its directory); otherwise beside the loaded reader, beside the executable, this
// package's ../../lib (an SDK checkout) and the repository's target/release, then the
// platform loader's path. Nothing found is "no view library: ...".
//
// # Colours
//
// Every colour argument is a Colour: numbers, or text the view library reads itself --
// "#rgb", "#rrggbb" or a CSS colour name, as in every wrapper.
//
// # Errors
//
// Every failure is an *Error: the library's own message ("the view library failed" when
// it left none), or the package's refusal in Python's words. A call on a closed View (or an
// Item of one) is "<cadaclysm_view_call>: the view is closed", and once the view's own
// window was closed "<cadaclysm_view_call>: the window is closed"; errors.Is matches them
// against ErrClosed and ErrWindowClosed.
//
// # Threads and lifetimes
//
// A View belongs to the goroutine that made it: New, Offscreen and InWindow lock that
// goroutine to its OS thread until Close, and every call of the view, Close included, must
// come from that goroutine -- the view library keeps its state and its last error per OS
// thread. A call from another goroutine is refused, as Python refuses another thread's:
// "<cadaclysm_view_call>: a view belongs to the thread that made it" ("close: ..." for
// Close, which then leaves the view and every thread lock as they were). The view knows
// its maker by its OS thread, which no other goroutine can run on while the view is alive;
// the one gap is a maker that ended without Close, whose thread id the system may reuse.
// Pump reaches the windows of the calling goroutine's thread only.
//
// On macOS a window of the view's own (New, Show, View) must be made on the main thread.
// Go starts main on it but may move it; lock it there before anything else runs, in
// package main:
//
//	func init() { runtime.LockOSThread() }
//
// This package does not do that itself: every program that imports the reader or the kernel
// imports it, and most never open a window.
//
// Close a View -- there is no finalizer, which would run on another thread. An item shown
// by handle (ShowSolid, ShowScene) keeps its solid or scene reachable until the item is
// removed or the view is closed. Scene.Close first removes the items of this thread's
// views that show the scene (Release); closing a solid yourself while it is shown is a
// use-after-free in the library. Show and View (on a solid, a scene, a node or a pose) draw
// in a view of their own, on the calling goroutine's thread for the call, which Scene.Close
// does not see while they run: do not close the scene they draw from another goroutine
// meanwhile.
package view

/*
#cgo CFLAGS: -I${SRCDIR} -I${SRCDIR}/../../include -I${SRCDIR}/../../../../cadaclysm-view-capi/include
// view_loader.h's camera arithmetic (atan2, asin, hypot, log) is libm's, separate from libc on glibc.
#cgo linux LDFLAGS: -ldl -lm
// syscall() is a GNU extension: defined before the first system header.
#if defined(__linux__) && !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include <stdlib.h>
// <...>, not "...": on Windows cgo compiles its probes from %TEMP% (see cad.go).
#include <view_loader.h>
#if defined(__linux__)
#include <sys/syscall.h>
#include <unistd.h>
#elif !defined(_WIN32)
#include <pthread.h>
#endif

// The OS thread this runs on, as a number: a View remembers its own (Pump and Release
// reach the calling thread's views only).
static uint64_t cv_thread(void) {
#if defined(_WIN32)
    return (uint64_t)GetCurrentThreadId();
#elif defined(__linux__)
    return (uint64_t)syscall(SYS_gettid); // pthread_self() values are reused by glibc
#elif defined(__APPLE__)
    uint64_t id = 0;
    pthread_threadid_np(NULL, &id);
    return id;
#else
    return (uint64_t)(uintptr_t)pthread_self();
#endif
}

// Go cannot call a C function pointer: one forwarding call each.
static CvlTable *cv_table(void) { return (CvlTable *)calloc(1, sizeof(CvlTable)); }
static const char *cv_last_error(const CvlTable *t) { return t->last_error(); }
static bool cv_parse_colour(const CvlTable *t, const char *text, float *out) { return t->parse_colour(text, out); }
static void cv_destroy(const CvlTable *t, CadaclysmView *v) { t->destroy(v); }
static uint32_t cv_pump(const CvlTable *t, CadaclysmView *v, uint32_t ms) { return t->pump(v, ms); }
static bool cv_run(const CvlTable *t, CadaclysmView *v, CadaclysmViewCamera *c, CadaclysmViewPick *p) { return t->run(v, c, p); }
static bool cv_resize(const CvlTable *t, CadaclysmView *v, uint32_t w, uint32_t h) { return t->resize(v, w, h); }
static bool cv_needs_draw(const CvlTable *t, CadaclysmView *v) { return t->needs_draw(v); }
static bool cv_draw(const CvlTable *t, CadaclysmView *v) { return t->draw(v); }
static bool cv_size(const CvlTable *t, CadaclysmView *v, uint32_t *w, uint32_t *h) { return t->size(v, w, h); }
static bool cv_image(const CvlTable *t, CadaclysmView *v, uint8_t *rgba, size_t n) { return t->image(v, rgba, n); }
static uint32_t cv_show(const CvlTable *t, CadaclysmView *v, void *scene) { return t->show(v, (const CadaclysmScene *)scene); }
static bool cv_remove(const CvlTable *t, CadaclysmView *v, uint32_t item) { return t->remove(v, item); }
static bool cv_clear(const CvlTable *t, CadaclysmView *v) { return t->clear(v); }
static uint32_t cv_item_count(const CvlTable *t, CadaclysmView *v) { return t->item_count(v); }
static uint32_t cv_items(const CvlTable *t, CadaclysmView *v, uint32_t *out, uint32_t capacity) { return t->items(v, out, capacity); }
static bool cv_set_grid_style(const CvlTable *t, CadaclysmView *v, uint32_t axes, double step, double extent, uint32_t fit) { return t->set_grid_style(v, axes, step, extent, fit); }
static bool cv_set_surfaces(const CvlTable *t, CadaclysmView *v, uint32_t s) { return t->set_surfaces(v, s); }
static void cv_orbit(const CvlTable *t, CadaclysmView *v, float dx, float dy) { t->orbit(v, dx, dy); }
static void cv_pan(const CvlTable *t, CadaclysmView *v, float dx, float dy) { t->pan(v, dx, dy); }
static void cv_zoom(const CvlTable *t, CadaclysmView *v, float s) { t->zoom(v, s); }
static bool cv_frame(const CvlTable *t, CadaclysmView *v, uint32_t item) { return t->frame(v, item); }
static bool cv_standard(const CvlTable *t, CadaclysmView *v, uint32_t w) { return t->standard(v, w); }
static void cv_set_orthographic(const CvlTable *t, CadaclysmView *v, bool on) { t->set_orthographic(v, on); }
static bool cv_set_layer(const CvlTable *t, CadaclysmView *v, uint32_t l, bool on) { return t->set_layer(v, l, on); }
static bool cv_set_item_layer(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t l) { return t->set_item_layer(v, i, l); }
static bool cv_set_user_layer(const CvlTable *t, CadaclysmView *v, uint32_t l, bool on) { return t->set_user_layer(v, l, on); }
static void cv_set_background(const CvlTable *t, CadaclysmView *v, const float *rgb) { t->set_background(v, rgb); }
static bool cv_set_lighting(const CvlTable *t, CadaclysmView *v, uint32_t l) { return t->set_lighting(v, l); }
static uint32_t cv_lighting(const CvlTable *t, CadaclysmView *v) { return t->lighting(v); }
static bool cv_set_occluded_style(const CvlTable *t, CadaclysmView *v, const CadaclysmViewOccludedStyle *s) { return t->set_occluded_style(v, s); }
static bool cv_occluded_style(const CvlTable *t, CadaclysmView *v, CadaclysmViewOccludedStyle *s) { return t->occluded_style(v, s); }
static bool cv_set_clip_plane(const CvlTable *t, CadaclysmView *v, uint32_t slot, const CadaclysmViewClipPlane *p) { return t->set_clip_plane(v, slot, p); }
static bool cv_clip_plane(const CvlTable *t, CadaclysmView *v, uint32_t slot, CadaclysmViewClipPlane *p) { return t->clip_plane(v, slot, p); }
static bool cv_set_clip_mode(const CvlTable *t, CadaclysmView *v, uint32_t m) { return t->set_clip_mode(v, m); }
static uint32_t cv_clip_mode(const CvlTable *t, CadaclysmView *v) { return t->clip_mode(v); }
static bool cv_set_viewport_clip_plane(const CvlTable *t, CadaclysmView *v, uint32_t vp, uint32_t slot, const CadaclysmViewClipPlane *p) { return t->set_viewport_clip_plane(v, vp, slot, p); }
static bool cv_viewport_clip_plane(const CvlTable *t, CadaclysmView *v, uint32_t vp, uint32_t slot, CadaclysmViewClipPlane *p) { return t->viewport_clip_plane(v, vp, slot, p); }
static bool cv_set_viewport_clip_mode(const CvlTable *t, CadaclysmView *v, uint32_t vp, uint32_t m) { return t->set_viewport_clip_mode(v, vp, m); }
static uint32_t cv_viewport_clip_mode(const CvlTable *t, CadaclysmView *v, uint32_t vp) { return t->viewport_clip_mode(v, vp); }
static bool cv_set_textures(const CvlTable *t, CadaclysmView *v, bool on) { return t->set_textures(v, on); }
static bool cv_textures(const CvlTable *t, CadaclysmView *v) { return t->textures(v); }
static uint32_t cv_show_pmi(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *rgb) { return t->show_pmi(v, i, rgb); }
static bool cv_hide_pmi(const CvlTable *t, CadaclysmView *v, uint32_t i) { return t->hide_pmi(v, i); }
static uint32_t cv_pmi_at(const CvlTable *t, CadaclysmView *v, uint32_t picked, uint32_t segment, uint32_t *scene) { return t->pmi_at(v, picked, segment, scene); }
static bool cv_set_pmi_highlight(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t pmi, const float *rgb) { return t->set_pmi_highlight(v, i, pmi, rgb); }
static uint32_t cv_show_instances(const CvlTable *t, CadaclysmView *v, uint32_t source, const double *m, uint32_t n, const float *rgb) { return t->show_instances(v, source, m, n, rgb); }
static bool cv_set_instances(const CvlTable *t, CadaclysmView *v, uint32_t i, const double *m, uint32_t n, const float *rgb) { return t->set_instances(v, i, m, n, rgb); }
static int64_t cv_instance_count(const CvlTable *t, CadaclysmView *v, uint32_t i) { return t->instance_count(v, i); }
static bool cv_set_look(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t material, float opacity) { return t->set_look(v, i, material, opacity); }
static uint32_t cv_show_decal(const CvlTable *t, CadaclysmView *v, uint32_t target, const CadaclysmViewDecal *d) { return t->show_decal(v, target, d); }
static bool cv_set_material(const CvlTable *t, CadaclysmView *v, uint32_t i, const char *wgsl, const char *reflection, const char *values) { return t->set_material(v, i, wgsl, reflection, values); }
static bool cv_set_material_value(const CvlTable *t, CadaclysmView *v, uint32_t i, const char *name, const float *value, uint32_t n) { return t->set_material_value(v, i, name, value, n); }
static bool cv_set_material_texture(const CvlTable *t, CadaclysmView *v, uint32_t i, const char *name, const uint8_t *bytes, size_t len) { return t->set_material_texture(v, i, name, bytes, len); }
static bool cv_set_samples(const CvlTable *t, CadaclysmView *v, uint32_t n) { return t->set_samples(v, n); }
static uint32_t cv_samples(const CvlTable *t, CadaclysmView *v) { return t->samples(v); }
static bool cv_set_line_width(const CvlTable *t, CadaclysmView *v, uint32_t i, float w) { return t->set_line_width(v, i, w); }
static bool cv_set_lod(const CvlTable *t, CadaclysmView *v, const CadaclysmViewLod *l) { return t->set_lod(v, l); }
static uint32_t cv_wake_ms(const CvlTable *t, CadaclysmView *v) { return t->wake_ms(v); }
static bool cv_set_node_visible(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t n, bool on) { return t->set_node_visible(v, i, n, on); }
static bool cv_set_node_color(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t n, const float *c) { return t->set_node_color(v, i, n, c); }
static bool cv_set_node_highlight(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t n, const float *c) { return t->set_node_highlight(v, i, n, c); }
static bool cv_set_viewports(const CvlTable *t, CadaclysmView *v, const CadaclysmViewViewport *p, uint32_t n) { return t->set_viewports(v, p, n); }
static bool cv_frame_node(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t n) { return t->frame_node(v, i, n); }
static void cv_set_double_click_frames(const CvlTable *t, CadaclysmView *v, bool on) { t->set_double_click_frames(v, on); }
static bool cv_focus(const CvlTable *t, CadaclysmView *v, const float *p) { return t->focus(v, p); }
static bool cv_look_at(const CvlTable *t, CadaclysmView *v, uint32_t vp, const double *eye, const double *target, const float *up) { return t->look_at(v, vp, eye, target, up); }
static bool cv_looking_at(const CvlTable *t, CadaclysmView *v, uint32_t vp, double *eye, double *target, float *up) { return t->looking_at(v, vp, eye, target, up); }
static bool cv_project_in(const CvlTable *t, CadaclysmView *v, uint32_t vp, const double *point, double *out) { return t->project_in(v, vp, point, out); }
static uint32_t cv_navigation(const CvlTable *t, CadaclysmView *v) { return t->navigation(v); }
static bool cv_pick_result(const CvlTable *t, CadaclysmView *v, CadaclysmViewPick *p) { return t->pick_result(v, p); }
static void cv_look(const CvlTable *t, CadaclysmView *v, float dx, float dy) { t->look(v, dx, dy); }
static void cv_dolly(const CvlTable *t, CadaclysmView *v, float r) { t->dolly(v, r); }
static uint32_t cv_input(const CvlTable *t, CadaclysmView *v, const CadaclysmViewEvent *e) { return t->input(v, e); }
static uint32_t cv_show_mesh(const CvlTable *t, CadaclysmView *v, const CadaclysmViewMesh *m) { return t->show_mesh(v, m); }
static uint32_t cv_show_lines(const CvlTable *t, CadaclysmView *v, const float *s, uint32_t n, const float *rgb) { return t->show_lines(v, s, n, rgb); }
static uint32_t cv_show_points(const CvlTable *t, CadaclysmView *v, const float *p, uint32_t n, const float *rgb, float size_px) { return t->show_points(v, p, n, rgb, size_px); }
static uint32_t cv_show_machining(const CvlTable *t, CadaclysmView *v, const CadaclysmViewMachining *m) { return t->show_machining(v, m); }
static bool cv_machining_seek(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t to) { return t->machining_seek(v, i, to); }
static bool cv_machining_colour_by(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t m) { return t->machining_colour_by(v, i, m); }
static bool cv_machining_overlays(const CvlTable *t, CadaclysmView *v, uint32_t i, bool p, bool tool) { return t->machining_overlays(v, i, p, tool); }
static bool cv_machining_info(const CvlTable *t, CadaclysmView *v, uint32_t i, CadaclysmViewMachiningInfo *o) { return t->machining_info(v, i, o); }
static bool cv_machining_heights(const CvlTable *t, CadaclysmView *v, uint32_t i, float *z, size_t n) { return t->machining_heights(v, i, z, n); }
static bool cv_timeline_remove(const CvlTable *t, CadaclysmView *v, uint32_t track) { return t->timeline_remove(v, track); }
static uint32_t cv_play_animation(const CvlTable *t, CadaclysmView *v, const void *a, const CadaclysmViewAnimationBinding *b, uint32_t n) { return t->play_animation(v, (const CadaclysmBlacksmithAnimation *)a, b, n); }
static bool cv_set_item_visible(const CvlTable *t, CadaclysmView *v, uint32_t i, bool on) { return t->set_item_visible(v, i, on); }
static bool cv_set_node_ghosts(const CvlTable *t, CadaclysmView *v, uint32_t i, const uint32_t *n, uint32_t c) { return t->set_node_ghosts(v, i, n, c); }
static bool cv_timeline_play(const CvlTable *t, CadaclysmView *v, double s) { return t->timeline_play(v, s); }
static bool cv_timeline_pause(const CvlTable *t, CadaclysmView *v) { return t->timeline_pause(v); }
static bool cv_timeline_seek(const CvlTable *t, CadaclysmView *v, double s) { return t->timeline_seek(v, s); }
static bool cv_timeline_set_loop(const CvlTable *t, CadaclysmView *v, bool on) { return t->timeline_set_loop(v, on); }
static double cv_timeline_time(const CvlTable *t, CadaclysmView *v) { return t->timeline_time(v); }
static double cv_timeline_duration(const CvlTable *t, CadaclysmView *v) { return t->timeline_duration(v); }
static bool cv_timeline_playing(const CvlTable *t, CadaclysmView *v) { return t->timeline_playing(v); }
static size_t cv_timeline_status(const CvlTable *t, CadaclysmView *v, char *s, size_t n) { return t->timeline_status(v, s, n); }
static uint32_t cv_show_curves(const CvlTable *t, CadaclysmView *v, const float *b, uint32_t n, const float *rgb) { return t->show_curves(v, b, n, rgb); }
static uint32_t cv_show_nurbs(const CvlTable *t, CadaclysmView *v, const uint32_t *degrees, const uint32_t *counts, uint32_t n,
                              const double *controls, const double *knots, const float *rgb) {
    return t->show_nurbs(v, degrees, counts, n, controls, knots, rgb);
}
static uint32_t cv_show_profiles(const CvlTable *t, CadaclysmView *v, const double *beziers, uint32_t n, const uint32_t *segments,
                                 const uint32_t *counts, uint32_t profiles, const float *rgb) {
    return t->show_profiles(v, beziers, n, segments, counts, profiles, rgb);
}
static uint32_t cv_show_image(const CvlTable *t, CadaclysmView *v, const CadaclysmViewImage *i) { return t->show_image(v, i); }
static uint32_t cv_show_overlay(const CvlTable *t, CadaclysmView *v, const CadaclysmViewOverlay *o) { return t->show_overlay(v, o); }
static uint32_t cv_show_overlay_image(const CvlTable *t, CadaclysmView *v, const CadaclysmViewOverlayImage *o) { return t->show_overlay_image(v, o); }
static uint32_t cv_show_fe_mesh(const CvlTable *t, CadaclysmView *v, const CadaclysmViewFeMesh *m, float *range) { return t->show_fe_mesh(v, m, range); }
static bool cv_fe_pick(const CvlTable *t, const CadaclysmView *v, uint32_t i, const float *p, CadaclysmViewFePick *o) { return t->fe_pick(v, i, p, o); }
static uint32_t cv_show_fe_vectors(const CvlTable *t, CadaclysmView *v, const CadaclysmViewFeVectors *m, float *range) { return t->show_fe_vectors(v, m, range); }
static bool cv_ramp_colour(const CvlTable *t, uint32_t ramp, float lo, float hi, float value, float *rgb) { return t->ramp_colour(ramp, lo, hi, value, rgb); }
static uint32_t cv_show_colour_scale(const CvlTable *t, CadaclysmView *v, const CadaclysmViewColourScale *s) { return t->show_colour_scale(v, s); }
static uint32_t cv_show_view_cube(const CvlTable *t, CadaclysmView *v, const CadaclysmViewOrientation *s) { return t->show_view_cube(v, s); }
static uint32_t cv_show_trihedron(const CvlTable *t, CadaclysmView *v, const CadaclysmViewOrientation *s) { return t->show_trihedron(v, s); }
static bool cv_aim_cube_face(const CvlTable *t, CadaclysmView *v, uint32_t face) { return t->aim_cube_face(v, face); }
static bool cv_move_overlay(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t a, float x, float y) { return t->move_overlay(v, i, a, x, y); }
static bool cv_stats(const CvlTable *t, CadaclysmView *v, CadaclysmViewStats *o) { return t->stats(v, o); }
static bool cv_next_event(const CvlTable *t, CadaclysmView *v, CadaclysmViewInputEvent *e) { return t->next_event(v, e); }
static bool cv_close(const CvlTable *t, CadaclysmView *v) { return t->close(v); }
static bool cv_set_colour(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *rgb) { return t->set_colour(v, i, rgb); }
static bool cv_set_xray(const CvlTable *t, CadaclysmView *v, uint32_t i, bool on) { return t->set_xray(v, i, on); }
static bool cv_set_occluded(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t m) { return t->set_occluded(v, i, m); }
static bool cv_set_line_style(const CvlTable *t, CadaclysmView *v, uint32_t i, float d, float g) { return t->set_line_style(v, i, d, g); }
static bool cv_set_point_style(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t s, bool h) { return t->set_point_style(v, i, s, h); }
static bool cv_set_point_states(const CvlTable *t, CadaclysmView *v, uint32_t i, const uint8_t *s, size_t n) { return t->set_point_states(v, i, s, n); }
static void cv_set_point_state_colours(const CvlTable *t, CadaclysmView *v, const float *h, const float *s, const float *f) { t->set_point_state_colours(v, h, s, f); }
static bool cv_set_viewport_label(const CvlTable *t, CadaclysmView *v, uint32_t k, const char *s, const float *c) { return t->set_viewport_label(v, k, s, c); }
static bool cv_set_viewport_border(const CvlTable *t, CadaclysmView *v, uint32_t k, const float *c) { return t->set_viewport_border(v, k, c); }
static bool cv_set_on_top(const CvlTable *t, CadaclysmView *v, uint32_t i, bool on) { return t->set_on_top(v, i, on); }
static bool cv_set_lines(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *s, size_t n) { return t->set_lines(v, i, s, n); }
static bool cv_set_pick_aperture(const CvlTable *t, CadaclysmView *v, float a) { return t->set_pick_aperture(v, a); }
static size_t cv_pick_rect(const CvlTable *t, CadaclysmView *v, uint32_t vp, float x, float y, float w, float h, bool c, CadaclysmViewRectHit *o, size_t n) { return t->pick_rect(v, vp, x, y, w, h, c, o, n); }
static bool cv_set_snap_points(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *xyz, size_t n, const char *label) { return t->set_snap_points(v, i, xyz, n, label); }
static bool cv_set_snap_base(const CvlTable *t, CadaclysmView *v, const float *xyz, float step) { return t->set_snap_base(v, xyz, step); }
static bool cv_set_curves(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *b, size_t n) { return t->set_curves(v, i, b, n); }
static bool cv_set_points(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *p, size_t n) { return t->set_points(v, i, p, n); }
static bool cv_set_mesh_positions(const CvlTable *t, CadaclysmView *v, uint32_t i, const float *p, const float *nrm, size_t n) { return t->set_mesh_positions(v, i, p, nrm, n); }
static uint32_t cv_show_glyphs(const CvlTable *t, CadaclysmView *v, const float *at, const float *dir, size_t n, uint32_t kind, float size_pt, const float *c) { return t->show_glyphs(v, at, dir, n, kind, size_pt, c); }
static bool cv_set_item_line_colour(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t l, const float *rgb) { return t->set_item_line_colour(v, i, l, rgb); }
static bool cv_set_line_colour(const CvlTable *t, CadaclysmView *v, uint32_t l, const float *rgb, uint32_t p) { return t->set_line_colour(v, l, rgb, p); }
static bool cv_line_colour(const CvlTable *t, CadaclysmView *v, uint32_t l, float *rgb, uint32_t *p) { return t->line_colour(v, l, rgb, p); }
static bool cv_set_finish(const CvlTable *t, CadaclysmView *v, uint32_t i, uint32_t f) { return t->set_finish(v, i, f); }
static bool cv_set_face_colours(const CvlTable *t, CadaclysmView *v, uint32_t i, const uint32_t *f, const float *c, uint32_t n) { return t->set_face_colours(v, i, f, c, n); }
static bool cv_set_placement(const CvlTable *t, CadaclysmView *v, uint32_t i, const double *m) { return t->set_placement(v, i, m); }
static bool cv_set_node_transforms(const CvlTable *t, CadaclysmView *v, uint32_t i, const double *m, uint32_t n) { return t->set_node_transforms(v, i, m, n); }
static uint32_t cv_show_solid(const CvlTable *t, CadaclysmView *v, void *solid, double tol, const float *rgb) { return t->show_solid(v, (const CadaclysmBlacksmithSolid *)solid, tol, rgb); }
static uint32_t cv_show_solid_faces(const CvlTable *t, CadaclysmView *v, void *solid, double tol, const float *rgb, uint32_t material, float opacity, const uint32_t *faces, uint32_t count) { return t->show_solid_faces(v, (const CadaclysmBlacksmithSolid *)solid, tol, rgb, material, opacity, faces, count); }
static uint32_t cv_load_font(const CvlTable *t, const uint8_t *bytes, size_t n) { return t->load_font(bytes, n); }
static uint32_t cv_show_text(const CvlTable *t, CadaclysmView *v, const CadaclysmViewText *text) { return t->show_text(v, text); }
static bool cv_set_text(const CvlTable *t, CadaclysmView *v, uint32_t i, const char *text) { return t->set_text(v, i, text); }
static bool cv_set_snap(const CvlTable *t, CadaclysmView *v, const CadaclysmViewSnapSettings *s) { return t->set_snap(v, s); }
static bool cv_snap_result(const CvlTable *t, CadaclysmView *v, CadaclysmViewSnap *s) { return t->snap_result(v, s); }
static void cv_clear_snap(const CvlTable *t, CadaclysmView *v) { t->clear_snap(v); }
static bool cv_set_work_plane(const CvlTable *t, CadaclysmView *v, const double *o, const double *x, const double *n, double step) { return t->set_work_plane(v, o, x, n, step); }
static bool cv_clear_work_plane(const CvlTable *t, CadaclysmView *v) { return t->clear_work_plane(v); }
static int cv_draw_object(const CvlTable *t, int interactive, const char *default_view, void *solid, double tol,
                          void *scene, const double *transforms, uint32_t transform_count, const uint32_t *hide,
                          uint32_t hide_count, uint32_t node, const CvlShow *o, CadaclysmViewCamera *c,
                          CadaclysmViewPick *p, char *err, size_t n) {
    return cvl_draw_object(t, interactive, default_view, (const CadaclysmBlacksmithSolid *)solid, tol,
                           (const CadaclysmScene *)scene, transforms, transform_count, hide, hide_count, node, o, c,
                           p, err, n);
}

// The package's tests swap a library's calls for stand-ins through this (cgo is not
// allowed in a _test.go file): 1 when `name` is a call of the table.
static int cv_rig(CvlTable *t, const char *name, void *fn) {
#define CV_RIG(n_, r, p)                       \
    if (strcmp(name, #n_) == 0) {              \
        memcpy(&t->n_, &fn, sizeof fn);        \
        return 1;                              \
    }
    CVL_CALLS(CV_RIG)
#undef CV_RIG
    return 0;
}
*/
import "C"

import (
	"encoding/json"
	"errors"
	"fmt"
	"image"
	"math"
	"os"
	"path/filepath"
	"reflect"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"
	"unsafe"
)

// Error is what a view library refused, in its own words, or the package's own refusal.
// A closed view's refusal unwraps to ErrClosed or ErrWindowClosed.
type Error struct {
	Message string
	err     error
}

func (e *Error) Error() string { return e.Message }

// Unwrap is ErrClosed or ErrWindowClosed for a closed view's refusal, else nil.
func (e *Error) Unwrap() error { return e.err }

// ErrClosed is what every call on a closed View (or an Item of one) wraps:
// "<cadaclysm_view_call>: the view is closed".
var ErrClosed = errors.New("the view is closed")

// ErrWindowClosed is what every call but Close wraps once the view's own window was
// closed -- its close button or the end of Run (seen by Pump), or Escape through Input:
// "<cadaclysm_view_call>: the window is closed".
var ErrWindowClosed = errors.New("the window is closed")

func refused(message string) error { return &Error{Message: message} }

// CadaclysmViewLod is three u32, 12 bytes: either bound goes negative, and the package fails
// to compile, if the header's struct ever differs.
var _ [unsafe.Sizeof(C.CadaclysmViewLod{}) - 12]struct{}
var _ [12 - unsafe.Sizeof(C.CadaclysmViewLod{})]struct{}

// lodLayout is the struct's size and its two later fields' offsets, for the layout test.
func lodLayout() (size, minTriangles, motion uintptr) {
	var l C.CadaclysmViewLod
	return unsafe.Sizeof(l), unsafe.Offsetof(l.min_triangles), unsafe.Offsetof(l.motion)
}

// CadaclysmViewSnapSettings is 16 bytes (1.22), CadaclysmViewSnap 232 (1.30) and the event's
// frozen CadaclysmViewEventSnap 88: the package fails to compile if the header's structs ever
// differ.
var _ [unsafe.Sizeof(C.CadaclysmViewSnapSettings{}) - 16]struct{}
var _ [16 - unsafe.Sizeof(C.CadaclysmViewSnapSettings{})]struct{}
var _ [unsafe.Sizeof(C.CadaclysmViewSnap{}) - 232]struct{}
var _ [232 - unsafe.Sizeof(C.CadaclysmViewSnap{})]struct{}
var _ [unsafe.Sizeof(C.CadaclysmViewEventSnap{}) - 88]struct{}
var _ [88 - unsafe.Sizeof(C.CadaclysmViewEventSnap{})]struct{}

// CadaclysmViewFeMesh (1.45) is 88 bytes, displacements at 72, deform_scale at 80 and bands at 84;
// CadaclysmViewColourScale (1.45) is 64 bytes, bands at 56; CadaclysmViewOrientation (1.45) is 24, order at 20.
var _ [unsafe.Sizeof(C.CadaclysmViewFeMesh{}) - 88]struct{}
var _ [88 - unsafe.Sizeof(C.CadaclysmViewFeMesh{})]struct{}
var _ [unsafe.Offsetof(C.CadaclysmViewFeMesh{}.displacements) - 72]struct{}
var _ [72 - unsafe.Offsetof(C.CadaclysmViewFeMesh{}.displacements)]struct{}
var _ [unsafe.Offsetof(C.CadaclysmViewFeMesh{}.deform_scale) - 80]struct{}
var _ [80 - unsafe.Offsetof(C.CadaclysmViewFeMesh{}.deform_scale)]struct{}
var _ [unsafe.Offsetof(C.CadaclysmViewFeMesh{}.bands) - 84]struct{}
var _ [84 - unsafe.Offsetof(C.CadaclysmViewFeMesh{}.bands)]struct{}
var _ [unsafe.Sizeof(C.CadaclysmViewColourScale{}) - 64]struct{}
var _ [64 - unsafe.Sizeof(C.CadaclysmViewColourScale{})]struct{}
var _ [unsafe.Offsetof(C.CadaclysmViewColourScale{}.bands) - 56]struct{}
var _ [56 - unsafe.Offsetof(C.CadaclysmViewColourScale{}.bands)]struct{}
var _ [unsafe.Sizeof(C.CadaclysmViewOrientation{}) - 24]struct{}
var _ [24 - unsafe.Sizeof(C.CadaclysmViewOrientation{})]struct{}
var _ [unsafe.Offsetof(C.CadaclysmViewOrientation{}.order) - 20]struct{}
var _ [20 - unsafe.Offsetof(C.CadaclysmViewOrientation{}.order)]struct{}

// snapLayout is the snap answer's size and its fields' offsets, in the header's order, for
// the layout test.
func snapLayout() [12]uintptr {
	var s C.CadaclysmViewSnap
	return [12]uintptr{unsafe.Sizeof(s), unsafe.Offsetof(s.kind), unsafe.Offsetof(s.point), unsafe.Offsetof(s.item),
		unsafe.Offsetof(s.node), unsafe.Offsetof(s.face), unsafe.Offsetof(s.edge), unsafe.Offsetof(s.tangent),
		unsafe.Offsetof(s.axis), unsafe.Offsetof(s.radius), unsafe.Offsetof(s.distance_px), unsafe.Offsetof(s.clicks)}
}

// noDisplay is appended to a create failure that says "no display" (cvl_create_failed).
var noDisplay = C.CString(" -- draw without a display with view.Offscreen, or the terminal (view.UseTerminal())")

// Stand-ins for an empty array: a pointer the library reads nothing through, with count 0.
// NULL means "none" to the library (Python passes a non-NULL empty array).
var (
	standInF32 [1]C.float
	standInU32 [1]C.uint32_t
	standInF64 [1]C.double
	standInU8  [1]C.uint8_t
)

// cadaclysm_view.h's numbers, for the calls that take them.
const (
	WindowWin32   = C.CADACLYSM_VIEW_WINDOW_WIN32 // Window.Kind
	WindowXlib    = C.CADACLYSM_VIEW_WINDOW_XLIB
	WindowXcb     = C.CADACLYSM_VIEW_WINDOW_XCB
	WindowWayland = C.CADACLYSM_VIEW_WINDOW_WAYLAND
	WindowAppKit  = C.CADACLYSM_VIEW_WINDOW_APPKIT
	WindowKms     = C.CADACLYSM_VIEW_WINDOW_KMS // 1.17: Window.WindowId the connector, Window.Display an *C.int DRM fd or nil

	LayerSurfaces  = C.CADACLYSM_VIEW_LAYER_SURFACES // View.SetLayer
	LayerEdges     = C.CADACLYSM_VIEW_LAYER_EDGES
	LayerCurves    = C.CADACLYSM_VIEW_LAYER_CURVES
	LayerIsocurves = C.CADACLYSM_VIEW_LAYER_ISOCURVES
	LayerGrid      = C.CADACLYSM_VIEW_LAYER_GRID
	LayerText      = C.CADACLYSM_VIEW_LAYER_TEXT // every text item, labels and world text

	GridNone  = C.CADACLYSM_VIEW_GRID_NONE // Viewport.Grid
	GridTop   = C.CADACLYSM_VIEW_GRID_TOP
	GridFront = C.CADACLYSM_VIEW_GRID_FRONT
	GridRight = C.CADACLYSM_VIEW_GRID_RIGHT

	EventDown   = C.CADACLYSM_VIEW_EVENT_DOWN // Event.Kind
	EventMove   = C.CADACLYSM_VIEW_EVENT_MOVE
	EventUp     = C.CADACLYSM_VIEW_EVENT_UP
	EventCancel = C.CADACLYSM_VIEW_EVENT_CANCEL
	EventWheel  = C.CADACLYSM_VIEW_EVENT_WHEEL
	EventKey    = C.CADACLYSM_VIEW_EVENT_KEY

	PointerMouse = C.CADACLYSM_VIEW_POINTER_MOUSE // Event.Pointer
	PointerTouch = C.CADACLYSM_VIEW_POINTER_TOUCH
	PointerPen   = C.CADACLYSM_VIEW_POINTER_PEN

	ButtonLeft   = C.CADACLYSM_VIEW_BUTTON_LEFT // Event.Button
	ButtonMiddle = C.CADACLYSM_VIEW_BUTTON_MIDDLE
	ButtonRight  = C.CADACLYSM_VIEW_BUTTON_RIGHT

	InputClose  = C.CADACLYSM_VIEW_INPUT_CLOSE // Input's bits
	InputPicked = C.CADACLYSM_VIEW_INPUT_PICKED

	// Pump's answers of the library, for a test's stand-in.
	stateOpen   = C.CADACLYSM_VIEW_OPEN
	stateClosed = C.CADACLYSM_VIEW_CLOSED
)

// Colour is a colour argument, as Python's Colour: three numbers in 0..1 -- [3]float32 or
// *[3]float32 -- four where a call takes an alpha ([4]float32, *[4]float32; a call that
// takes none reads the first three), a []float32 of three or four, or text: a string,
// "#rgb", "#rrggbb" (the "#" optional) or one of the 148 CSS colour names, any case, read
// by the view library's own cadaclysm_view_parse_colour, so the forms are those of every
// wrapper. Text (or three numbers) where an alpha is taken means an alpha of 1. nil, or a
// nil pointer, is "none" where a call takes none (ShowSolid's rgb: the solid's own paint;
// SetNodeColour: the node's own colour) and refused where it does not. Text the library
// refuses is refused with its message; any other type is refused.
type Colour interface{}

// Solid is a kernel solid shown by handle: *blacksmith.Solid.
type Solid interface{ SolidHandle() unsafe.Pointer }

// Scene is a reader scene shown by handle: *cadaclysm.Scene.
type Scene interface{ SceneHandle() unsafe.Pointer }

// ---- the library ---------------------------------------------------------------------

// Library is a loaded view library. Never unloaded.
type Library struct {
	// Name is cadaclysm_view_name(): "cadaclysm-view <version>", "cadaclysm-terminal <version>", ...
	Name string
	// Path is the file it was loaded from.
	Path string
	t    *C.CvlTable
}

// IsTerminal is whether this is the terminal library.
func (l *Library) IsTerminal() bool { return C.cvl_is_terminal(l.t) != 0 }

// IsWgpu is whether this is the GPU window, cadaclysm_view on wgpu: the one whose Show runs
// a window. Any other library prints a still for Show.
func (l *Library) IsWgpu() bool { return C.cvl_is_wgpu(l.t) != 0 }

// rigged is a copy of l whose calls named in calls are replaced by the C functions given:
// the seam the package's own tests swap a library's answers through.
func (l *Library) rigged(calls map[string]unsafe.Pointer) (*Library, error) {
	t := C.cv_table()
	*t = *l.t
	for name, fn := range calls {
		cn := C.CString(name)
		ok := C.cv_rig(t, cn, fn)
		C.free(unsafe.Pointer(cn))
		if ok == 0 {
			C.free(unsafe.Pointer(t))
			return nil, refused(name + ": not a call of cadaclysm_view.h")
		}
	}
	return &Library{Name: l.Name, Path: l.Path, t: t}, nil
}

var (
	mu      sync.Mutex
	current *Library
	loaded  = map[string]*Library{}
)

// searchDirs are this package's build-time neighbours: an SDK checkout's lib/ and the
// repository's target/release.
func searchDirs() []string {
	_, file, _, ok := runtime.Caller(0)
	if !ok {
		return nil
	}
	here := filepath.Dir(file)
	return []string{filepath.Join(here, "..", "..", "lib"), filepath.Join(here, "..", "..", "..", "..", "..", "target", "release")}
}

// cStrings is dirs as a C array, and what frees it.
func cStrings(dirs []string) (**C.char, func()) {
	if len(dirs) == 0 {
		return nil, func() {}
	}
	array := (**C.char)(C.malloc(C.size_t(len(dirs)) * C.size_t(unsafe.Sizeof((*C.char)(nil)))))
	items := unsafe.Slice(array, len(dirs))
	for i, d := range dirs {
		items[i] = C.CString(d)
	}
	return array, func() {
		for _, s := range items {
			C.free(unsafe.Pointer(s))
		}
		C.free(unsafe.Pointer(array))
	}
}

func find(stem, variable, what string, dirs []string) (string, error) {
	cs, cv, cw := C.CString(stem), C.CString(variable), C.CString(what)
	defer C.free(unsafe.Pointer(cs))
	defer C.free(unsafe.Pointer(cv))
	defer C.free(unsafe.Pointer(cw))
	array, free := cStrings(dirs)
	defer free()
	var out [C.CVL_PATH]C.char
	var msg [C.CVL_ERROR]C.char
	if C.cvl_find(cs, cv, cw, array, C.size_t(len(dirs)), &out[0], C.CVL_PATH, &msg[0], C.CVL_ERROR) == 0 {
		return "", refused(C.GoString(&msg[0]))
	}
	return C.GoString(&out[0]), nil
}

// findEither is cvl_find_either, the default's search: with `windows` the wgpu library first,
// else the terminal first, each falling back to the other where the search did not find it.
func findEither(windows bool, terminalStem, terminalVariable, wgpuStem, wgpuVariable string, dirs []string) (string, error) {
	ts, tv, ws, wv := C.CString(terminalStem), C.CString(terminalVariable), C.CString(wgpuStem), C.CString(wgpuVariable)
	defer C.free(unsafe.Pointer(ts))
	defer C.free(unsafe.Pointer(tv))
	defer C.free(unsafe.Pointer(ws))
	defer C.free(unsafe.Pointer(wv))
	array, free := cStrings(dirs)
	defer free()
	w := C.int(0)
	if windows {
		w = 1
	}
	var out [C.CVL_PATH]C.char
	var msg [C.CVL_ERROR]C.char
	if C.cvl_find_either(w, ts, tv, ws, wv, array, C.size_t(len(dirs)), &out[0], C.CVL_PATH, &msg[0], C.CVL_ERROR) == 0 {
		return "", refused(C.GoString(&msg[0]))
	}
	return C.GoString(&out[0]), nil
}

// checkABI is cvl_check_abi, which every open runs on the library's answer first: nil for
// 1.37 or a later 1.x, else the refusal naming `path`.
func checkABI(version uint32, path string) error {
	cp := C.CString(path)
	defer C.free(unsafe.Pointer(cp))
	var msg [C.CVL_ERROR]C.char
	if C.cvl_check_abi(C.uint32_t(version), cp, &msg[0], C.CVL_ERROR) == 0 {
		return refused(C.GoString(&msg[0]))
	}
	return nil
}

// choose opens `which` ("terminal", "wgpu", a path; "" for the default).
func choose(which string, remember bool) (*Library, error) {
	mu.Lock()
	defer mu.Unlock()
	if which == "" && current != nil {
		return current, nil
	}
	t := C.cv_table()
	var msg [C.CVL_ERROR]C.char
	dirs := searchDirs()
	array, free := cStrings(dirs)
	var ok C.int
	if which == "" {
		ok = C.cvl_default(t, array, C.size_t(len(dirs)), &msg[0], C.CVL_ERROR)
	} else {
		cw := C.CString(which)
		ok = C.cvl_use(t, cw, array, C.size_t(len(dirs)), &msg[0], C.CVL_ERROR)
		C.free(unsafe.Pointer(cw))
	}
	free()
	if ok == 0 {
		C.free(unsafe.Pointer(t))
		return nil, refused(C.GoString(&msg[0]))
	}
	path := C.GoString(&t.path[0])
	lib, seen := loaded[path]
	if seen {
		C.free(unsafe.Pointer(t))
	} else {
		lib = &Library{Name: C.GoString(&t.label[0]), Path: path, t: t}
		loaded[path] = lib
	}
	if remember || current == nil {
		current = lib
	}
	return lib, nil
}

// UseTerminal draws with the bundled terminal library from now on.
func UseTerminal() (*Library, error) { return choose("terminal", true) }

// UseWgpu draws with the GPU window, cadaclysm_view on wgpu, from now on.
func UseWgpu() (*Library, error) { return choose("wgpu", true) }

// Use draws with "terminal", "wgpu" or the view library at a path from now on.
func Use(which string) (*Library, error) {
	if which == "" {
		return nil, refused(`use: "terminal", "wgpu" or a path`)
	}
	return choose(which, true)
}

// Current is the library in use: the last Use*; else CADACLYSM_VIEW ("terminal", "wgpu" or
// a file); else on Windows the GPU window where it is found, else the terminal; elsewhere the
// terminal, else the GPU window. A failure is not remembered.
func Current() (*Library, error) { return choose("", false) }

// ---- views -----------------------------------------------------------------------------

// Options is how a View is made. Zero values are the defaults.
type Options struct {
	Title         string
	Width, Height uint32 // the own window's, logical pixels; 0: the library's
	Surfaces      string // "exact" (default) or "triangles"
	Up            string // "z" (default) or "y"
}

// Window is a host's native window: Kind is a CADACLYSM_VIEW_WINDOW_* value, Width and
// Height its client size in physical pixels.
type Window struct {
	Kind          uint32
	Handle        unsafe.Pointer
	ID            uint64
	Display       unsafe.Pointer
	Width, Height uint32
}

// View is one view: an own window, an offscreen one, or one in a host's window.
type View struct {
	lib    *Library
	handle *C.CadaclysmView
	thread uint64 // the OS thread that made it
	own    bool   // a window of its own
	pumped bool   // a window of its own on the wgpu library: Pump reaches it
	closed bool   // that window was closed (its button, Escape, the end of Run)
	yUp    bool
	drawn  C.int          // drawn once: Pick draws a never-drawn view first
	owners map[uint32]any // what each item keeps reachable
}

// Item is one shown thing of a View.
type Item struct {
	view *View
	id   uint32
}

// Pick is what is under a pixel: Item 0 with ViewportLabel -1 for nothing; Item 0 with
// ViewportLabel 0 or more is a viewport label's (1.28). Clicks is 2 for a double click's
// pick, else 1; Point is where the ray met the model, in the coordinates the items were
// shown in, when HasPoint -- false (and Point zero) where the library read no depth (no
// hit, a machining stock, the terminal library). Overlay (1.24): the item is an overlay --
// it was over the pixel, so nothing of the scene beneath it was picked (Face is a text
// overlay's line, else 0). Segment (1.30) is the wire hit's segment -- a lines item's segment,
// a curves item's Bezier, a kernel solid's edge index -- when HasSegment: false (and Segment 0)
// for a face, a point, a glyph or a label; DistancePx the cursor's distance to the hit in
// device pixels (0 for a face). Every field is a value, so two picks compare with ==.
type Pick struct {
	Item, Node, Face, Clicks uint32
	HasPoint                 bool
	Point                    [3]float32
	Overlay                  bool
	// ViewportLabel (1.28): the viewport whose label was over the pixel, else -1. Every
	// answer sets it; a Pick built by hand (the zero value, Pick{}) reads 0 -- viewport 0's
	// label -- so set it to -1 there.
	ViewportLabel int32
	Segment       uint32
	HasSegment    bool
	DistancePx    float32
	// T (1.36): on a show_nurbs curve, the curve parameter at the hit; HasT is false on any
	// other hit (T is then 0).
	HasT bool
	T    float64
}

// segmentOf is a pick's segment and whether it has one: none for UINT32_MAX.
func segmentOf(s C.uint32_t) (uint32, bool) {
	if uint32(s) == 0xFFFFFFFF {
		return 0, false
	}
	return uint32(s), true
}

// pickOf is a library's pick answer as a Pick.
func pickOf(p *C.CadaclysmViewPick) Pick {
	out := Pick{Item: uint32(p.item), Node: uint32(p.node), Face: uint32(p.face), Clicks: uint32(p.clicks)}
	if p.has_point != 0 {
		out.HasPoint = true
		out.Point = [3]float32{float32(p.point[0]), float32(p.point[1]), float32(p.point[2])}
	}
	out.Overlay = p.overlay != 0
	out.ViewportLabel = int32(p.viewport_label)
	out.Segment, out.HasSegment = segmentOf(p.segment)
	out.DistancePx = float32(p.distance_px)
	if p.has_t != 0 {
		out.HasT, out.T = true, float64(p.t)
	}
	return out
}

// eventPickOf is pickOf for an input event's pick (CadaclysmViewEventPick, the 1.26 layout;
// the label is the event's own pick_viewport_label, 1.28, and the segment and distance its
// pick_segment and pick_distance_px, 1.30).
func eventPickOf(p *C.CadaclysmViewEventPick, label C.int32_t, segment C.uint32_t, distance C.float, hasT C.uint32_t, t C.double) Pick {
	out := Pick{Item: uint32(p.item), Node: uint32(p.node), Face: uint32(p.face), Clicks: uint32(p.clicks)}
	if p.has_point != 0 {
		out.HasPoint = true
		out.Point = [3]float32{float32(p.point[0]), float32(p.point[1]), float32(p.point[2])}
	}
	out.Overlay = p.overlay != 0
	out.ViewportLabel = int32(label)
	out.Segment, out.HasSegment = segmentOf(segment)
	out.DistancePx = float32(distance)
	if hasT != 0 {
		out.HasT, out.T = true, float64(t)
	}
	return out
}

// SnapKind is a set of CADACLYSM_VIEW_SNAP_* bits: what SetSnap lets a snap land on, and,
// one bit alone, what a Snap landed on (0: nothing).
type SnapKind uint32

const (
	SnapVertex   SnapKind = C.CADACLYSM_VIEW_SNAP_VERTEX
	SnapMidpoint SnapKind = C.CADACLYSM_VIEW_SNAP_MIDPOINT
	SnapCentre   SnapKind = C.CADACLYSM_VIEW_SNAP_CENTRE // a circular edge's centre
	SnapQuadrant SnapKind = C.CADACLYSM_VIEW_SNAP_QUADRANT
	SnapEdge     SnapKind = C.CADACLYSM_VIEW_SNAP_EDGE
	SnapFace     SnapKind = C.CADACLYSM_VIEW_SNAP_FACE
	SnapGrid     SnapKind = C.CADACLYSM_VIEW_SNAP_GRID
	SnapPlane    SnapKind = C.CADACLYSM_VIEW_SNAP_PLANE
	// 1.30: a lines or curves item's piece ends; edges crossing on screen; a point an item
	// gave with SetSnapPoints; lined up with an earlier snap.
	SnapEnd          SnapKind = C.CADACLYSM_VIEW_SNAP_END
	SnapIntersection SnapKind = C.CADACLYSM_VIEW_SNAP_INTERSECTION
	SnapPoint        SnapKind = C.CADACLYSM_VIEW_SNAP_POINT
	SnapAlignment    SnapKind = C.CADACLYSM_VIEW_SNAP_ALIGNMENT
	SnapAll          SnapKind = C.CADACLYSM_VIEW_SNAP_ALL // every kind (twelve since 1.30)
	// SnapDefault (1.30) is the library's default set: the first eight and SnapPoint.
	SnapDefault SnapKind = C.CADACLYSM_VIEW_SNAP_DEFAULT
)

var snapNames = [...]struct {
	kind SnapKind
	name string
}{{SnapVertex, "vertex"}, {SnapMidpoint, "midpoint"}, {SnapCentre, "centre"}, {SnapQuadrant, "quadrant"},
	{SnapEdge, "edge"}, {SnapFace, "face"}, {SnapGrid, "grid"}, {SnapPlane, "plane"}, {SnapEnd, "end"},
	{SnapIntersection, "intersection"}, {SnapPoint, "point"}, {SnapAlignment, "alignment"}}

// String is the kinds' names, as Python's ("vertex", "midpoint", "centre", "quadrant",
// "edge", "face", "grid", "plane", "end", "intersection", "point", "alignment"), joined by
// "|"; "" for none.
func (k SnapKind) String() string {
	var names []string
	for _, n := range snapNames {
		if k&n.kind != 0 {
			names = append(names, n.name)
		}
	}
	return strings.Join(names, "|")
}

// Snap is what a snap found, as Python's Snap: Kind (0 where nothing in the kinds SetSnap
// chose lay within the aperture, or snapping is off), Point in world coordinates, the Item,
// Node and Face it lies on, its Edge when HasEdge (false for a face, grid or plane snap), the
// edge's unit Tangent there, a circular edge's Axis and Radius (zeros otherwise), DistancePx
// from the cursor, and Clicks: 0 for View.Snap and a hover, 1 for a click's snap, 2 for a
// double click's. 1.30: Label is a SnapPoint's label, else the kind's name; when Locked,
// LockedAngle is the lock's angle in radians (0..2π) where SetSnapBase turned the point (0
// otherwise); Guides[:GuideCount] are 0 to 2 guides, each its start and end in world
// coordinates (alignment guides, or the lock's ray), the rest zero. Every field is a value,
// so two snaps compare with ==.
type Snap struct {
	Kind             SnapKind
	Point            [3]float64
	Item, Node, Face uint32
	Edge             uint32
	HasEdge          bool
	Tangent, Axis    [3]float32
	Radius           float64
	DistancePx       float32
	Clicks           uint32
	Label            string
	Locked           bool
	LockedAngle      float32
	Guides           [2][2][3]float64
	GuideCount       int
}

// snapTail adds the 1.30 fields to a Snap: the label up to its NUL, the angle where locked,
// and at most two guides (a guide_count past 2 never reads past the twelve doubles).
func snapTail(out *Snap, label *[32]C.char, locked C.uint32_t, angle C.float, count C.uint32_t, guides *[12]C.double) {
	b := make([]byte, 0, len(label))
	for _, c := range label {
		if c == 0 {
			break
		}
		b = append(b, byte(c))
	}
	out.Label = string(b)
	if locked != 0 {
		out.Locked, out.LockedAngle = true, float32(angle)
	}
	n := int(count)
	if n > 2 {
		n = 2
	}
	for g := 0; g < n; g++ {
		for k := 0; k < 3; k++ {
			out.Guides[g][0][k] = float64(guides[6*g+k])
			out.Guides[g][1][k] = float64(guides[6*g+3+k])
		}
	}
	out.GuideCount = n
}

// snapOf is a library's snap answer as a Snap.
func snapOf(s *C.CadaclysmViewSnap) Snap {
	out := snapHead(s.kind, &s.point, s.item, s.node, s.face, s.edge, &s.tangent, &s.axis, s.radius, s.distance_px, s.clicks)
	snapTail(&out, &s.label, s.locked, s.locked_angle, s.guide_count, &s.guides)
	return out
}

// eventSnapOf is an input event's snap: its frozen 1.22 snap and its snap_* tail (1.30).
func eventSnapOf(raw *C.CadaclysmViewInputEvent) Snap {
	s := &raw.snap
	out := snapHead(s.kind, &s.point, s.item, s.node, s.face, s.edge, &s.tangent, &s.axis, s.radius, s.distance_px, s.clicks)
	snapTail(&out, &raw.snap_label, raw.snap_locked, raw.snap_locked_angle, raw.snap_guide_count, &raw.snap_guides)
	return out
}

// snapHead is a snap answer's 1.22 fields as a Snap.
func snapHead(kind C.uint32_t, point *[3]C.double, item, node, face, edge C.uint32_t, tangent, axis *[3]C.float, radius C.double,
	distance C.float, clicks C.uint32_t) Snap {
	out := Snap{Kind: SnapKind(kind), Item: uint32(item), Node: uint32(node), Face: uint32(face),
		Radius: float64(radius), DistancePx: float32(distance), Clicks: uint32(clicks)}
	if uint32(edge) != 0xFFFFFFFF {
		out.Edge, out.HasEdge = uint32(edge), true
	}
	for i := 0; i < 3; i++ {
		out.Point[i] = float64(point[i])
		out.Tangent[i] = float32(tangent[i])
		out.Axis[i] = float32(axis[i])
	}
	return out
}

// HitKind is what a rectangle pick hit (View.PickRect, view ABI 1.30): CADACLYSM_VIEW_HIT_*.
type HitKind uint32

const (
	HitFace    HitKind = C.CADACLYSM_VIEW_HIT_FACE    // a face, numbered as Pick numbers it
	HitNode    HitKind = C.CADACLYSM_VIEW_HIT_NODE    // a node of an item with no face ranges
	HitSegment HitKind = C.CADACLYSM_VIEW_HIT_SEGMENT // a lines item's segment, a curves item's Bezier
	HitEdge    HitKind = C.CADACLYSM_VIEW_HIT_EDGE    // a kernel solid's or read scene's edge index
	HitPoint   HitKind = C.CADACLYSM_VIEW_HIT_POINT   // a point's or glyph's index
)

// String is "face", "node", "segment", "edge" or "point" (the number for another).
func (k HitKind) String() string {
	switch k {
	case HitFace:
		return "face"
	case HitNode:
		return "node"
	case HitSegment:
		return "segment"
	case HitEdge:
		return "edge"
	case HitPoint:
		return "point"
	}
	return strconv.FormatUint(uint64(k), 10)
}

// RectHit is one thing View.PickRect found: its item, what it is, and that thing's index.
type RectHit struct {
	Item  uint32
	Kind  HitKind
	Index uint32
}

// Navigation is how a left drag moves the camera: NavigationOrbit (about the target) or
// NavigationFly (the view turns about the eye).
type Navigation uint32

const (
	NavigationOrbit Navigation = C.CADACLYSM_VIEW_NAVIGATION_ORBIT
	NavigationFly   Navigation = C.CADACLYSM_VIEW_NAVIGATION_FLY
)

// String is "orbit" or "fly", as Python's View.navigation.
func (n Navigation) String() string {
	if n == NavigationFly {
		return "fly"
	}
	return "orbit"
}

// Camera is where Run or View left the camera (Azimuth and Elevation in radians, as
// ShowOptions takes them), and what was last clicked (nil: nothing).
type Camera struct {
	Eye, Target, Up    [3]float32
	Orthographic       bool
	Azimuth, Elevation float64
	Pick               *Pick
}

// InputKind is what an InputEvent reports: a CADACLYSM_VIEW_INPUT_EVENT_* (view ABI 1.26; the timeline kind 1.27).
type InputKind uint32

const (
	InputEventPointerDown InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_POINTER_DOWN
	InputEventPointerMove InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_POINTER_MOVE
	InputEventPointerUp   InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_POINTER_UP
	InputEventWheel       InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_WHEEL
	InputEventKeyDown     InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_KEY_DOWN
	InputEventKeyUp       InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_KEY_UP
	InputEventResize      InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_RESIZE
	InputEventPick        InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_PICK
	InputEventSnap        InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_SNAP
	InputEventClose       InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_CLOSE
	InputEventTimeline    InputKind = C.CADACLYSM_VIEW_INPUT_EVENT_TIMELINE
)

var inputKindNames = map[InputKind]string{
	InputEventPointerDown: "pointer_down", InputEventPointerMove: "pointer_move", InputEventPointerUp: "pointer_up",
	InputEventWheel: "wheel", InputEventKeyDown: "key_down", InputEventKeyUp: "key_up", InputEventResize: "resize",
	InputEventPick: "pick", InputEventSnap: "snap", InputEventClose: "close", InputEventTimeline: "timeline",
}

// String is the kind as Python's next_event names it: "pointer_down", "pointer_move",
// "pointer_up", "wheel", "key_down", "key_up", "resize", "pick", "snap", "close" or "timeline".
func (k InputKind) String() string {
	if name, ok := inputKindNames[k]; ok {
		return name
	}
	return strconv.FormatUint(uint64(k), 10)
}

// InputEvent is one input event a view's own window handled (view ABI 1.26, View.NextEvent
// and View.RunWith): the window still orbits, zooms and closes by itself -- the events report,
// they do not intercept. Kind says which fields mean anything:
//   - InputEventPointerDown, InputEventPointerMove, InputEventPointerUp: X, Y in physical
//     pixels; Button (ButtonLeft, ButtonMiddle, ButtonRight; 0 for a move); the modifiers
//     held; Pointer "mouse", "touch" or "pen", and the touch's PointerID.
//   - InputEventWheel: X, Y and WheelY, a DOM deltaY (negative forward, about 100 a notch);
//     the modifiers.
//   - InputEventKeyDown, InputEventKeyUp: Key, its DOM code ("KeyR", "Digit1", "Space",
//     "Escape", "ArrowUp", "ShiftLeft", "F5") -- every key, the ones the view binds too; the
//     modifiers; Repeat for the system's auto-repeat.
//   - InputEventResize: Width x Height, the drawing area's new physical size.
//   - InputEventPick: a click's pick has landed -- Pick, nil for nothing; LastPick gets the
//     same answer.
//   - InputEventSnap: with snapping on, a hover's or a click's snap has landed -- Snap, nil
//     for none; LastSnap gets the same answer.
//   - InputEventClose: the window closed (Escape, its close button, CloseWindow) -- the last
//     event; Camera the camera it closed on, as Run returns it (its Pick nil).
//   - InputEventTimeline (view ABI 1.27): a draw whose timeline clock moved -- no fields beyond
//     TimeMS and Dropped.
//
// Every event has TimeMS on the library's own clock (only differences mean anything) and
// Dropped, how many events a full queue (1024) dropped just before this one.
type InputEvent struct {
	Kind                   InputKind
	TimeMS                 float64
	Dropped                uint32
	X, Y, WheelY           float32
	Button                 uint32
	Shift, Ctrl, Alt, Meta bool
	Pointer                string
	PointerID              uint32
	Key                    string
	Repeat                 bool
	Width, Height          uint32
	Pick                   *Pick
	Snap                   *Snap
	Camera                 *Camera
}

// inputEventOf is a library's input event as an InputEvent; a kind this package does not
// know is refused.
func inputEventOf(raw *C.CadaclysmViewInputEvent, yUp bool) (InputEvent, error) {
	e := InputEvent{Kind: InputKind(raw.kind), TimeMS: float64(raw.time_ms), Dropped: uint32(raw.dropped)}
	mods := uint32(raw.modifiers)
	switch e.Kind {
	case InputEventPointerDown, InputEventPointerMove, InputEventPointerUp:
		e.X, e.Y, e.Button, e.PointerID = float32(raw.x), float32(raw.y), uint32(raw.button), uint32(raw.pointer_id)
		switch uint32(raw.pointer) {
		case C.CADACLYSM_VIEW_POINTER_MOUSE:
			e.Pointer = "mouse"
		case C.CADACLYSM_VIEW_POINTER_TOUCH:
			e.Pointer = "touch"
		case C.CADACLYSM_VIEW_POINTER_PEN:
			e.Pointer = "pen"
		default:
			e.Pointer = strconv.FormatUint(uint64(raw.pointer), 10)
		}
	case InputEventWheel:
		e.X, e.Y, e.WheelY = float32(raw.x), float32(raw.y), float32(raw.wheel_y)
	case InputEventKeyDown, InputEventKeyUp:
		key := make([]byte, 0, len(raw.key))
		for _, c := range raw.key {
			if c == 0 {
				break
			}
			key = append(key, byte(c))
		}
		e.Key, e.Repeat = string(key), raw.repeat != 0
	case InputEventResize:
		e.Width, e.Height = uint32(raw.width), uint32(raw.height)
	case InputEventPick:
		if raw.pick.item != 0 || raw.pick_viewport_label >= 0 {
			pick := eventPickOf(&raw.pick, raw.pick_viewport_label, raw.pick_segment, raw.pick_distance_px, raw.pick_has_t, raw.pick_t)
			e.Pick = &pick
		}
	case InputEventSnap:
		if raw.snap.kind != 0 {
			snap := eventSnapOf(raw)
			e.Snap = &snap
		}
	case InputEventTimeline:
		// the stamp and the drop count alone
	case InputEventClose:
		var none C.CadaclysmViewPick
		none.viewport_label = -1
		none.segment = 0xFFFFFFFF
		cam := camera(&raw.camera, &none, yUp)
		e.Camera = &cam
	default:
		return InputEvent{}, refused(fmt.Sprintf("next_event: kind %d is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows", uint32(raw.kind)))
	}
	if e.Kind <= InputEventKeyUp {
		e.Shift = mods&C.CADACLYSM_VIEW_MOD_SHIFT != 0
		e.Ctrl = mods&C.CADACLYSM_VIEW_MOD_CTRL != 0
		e.Alt = mods&C.CADACLYSM_VIEW_MOD_ALT != 0
		e.Meta = mods&C.CADACLYSM_VIEW_MOD_META != 0
	}
	return e, nil
}

// The views of every thread, alive (not yet Closed). views and each view's handle, closed
// and owners are read across goroutines (Pump's count, Release) under viewsMu; only the
// view's own goroutine writes them, under it too.
var (
	viewsMu sync.Mutex
	views   []*View
)

func thread() uint64 { return uint64(C.cv_thread()) }

func create(w *C.CadaclysmViewWindow, o *Options, width, height, offscreen uint32) (*View, error) {
	if o == nil {
		o = &Options{}
	}
	var surfaces, yUp C.uint32_t
	switch o.Surfaces {
	case "", "exact":
	case "triangles":
		surfaces = C.CADACLYSM_VIEW_SURFACES_TRIANGLES
	default:
		return nil, refused(fmt.Sprintf("surfaces '%s': 'exact' or 'triangles'", o.Surfaces))
	}
	switch o.Up {
	case "", "z":
	case "y":
		yUp = 1
	default:
		return nil, refused(fmt.Sprintf("up '%s': 'y' or 'z'", o.Up))
	}
	lib, err := Current()
	if err != nil {
		return nil, err
	}
	var title *C.char
	if o.Title != "" {
		title = C.CString(o.Title)
		defer C.free(unsafe.Pointer(title))
	}
	runtime.LockOSThread() // until Close: the view's calls all come from this thread
	h := C.cvl_create(lib.t, w, title, C.uint32_t(width), C.uint32_t(height), surfaces, yUp, C.uint32_t(offscreen))
	if h == nil {
		var msg [C.CVL_ERROR]C.char
		C.cvl_create_failed(lib.t, noDisplay, &msg[0], C.CVL_ERROR)
		runtime.UnlockOSThread()
		return nil, refused(C.GoString(&msg[0]))
	}
	v := &View{lib: lib, handle: h, thread: thread(), own: w == nil && offscreen == 0, yUp: yUp == 1,
		owners: map[uint32]any{}}
	v.pumped = v.own && lib.IsWgpu()
	viewsMu.Lock()
	views = append(views, v)
	viewsMu.Unlock()
	return v, nil
}

// New opens a view in a window of its own (the terminal: drawn in the terminal).
func New(o *Options) (*View, error) {
	var w, h uint32
	if o != nil {
		w, h = o.Width, o.Height
	}
	return create(nil, o, w, h, 0)
}

// Offscreen is a view with no window and no display: a GPU adapter is enough. 0 x 0 is
// 1280 x 800. The terminal library refuses it.
func Offscreen(width, height uint32, o *Options) (*View, error) {
	if width == 0 {
		width = 1280
	}
	if height == 0 {
		height = 800
	}
	return create(nil, o, width, height, 1)
}

// InWindow draws in a host's native window; the host forwards Input, Resize and Draw.
func InWindow(win Window, o *Options) (*View, error) {
	if win.Width == 0 || win.Height == 0 {
		return nil, refused("a host's window needs a width and a height: its client size in physical pixels")
	}
	raw := C.CadaclysmViewWindow{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.kind = C.uint32_t(win.Kind)
	raw.window = win.Handle
	raw.window_id = C.uint64_t(win.ID)
	raw.display = win.Display
	raw.width = C.uint32_t(win.Width)
	raw.height = C.uint32_t(win.Height)
	return create(&raw, o, win.Width, win.Height, 0)
}

// Library is the view library this view draws with.
func (v *View) Library() *Library { return v.lib }

// Closed is whether the view was closed (Close) or its window was (Run ended, Escape, its
// close button).
func (v *View) Closed() bool {
	viewsMu.Lock()
	defer viewsMu.Unlock()
	return v == nil || v.handle == nil || v.closed
}

// Close destroys the view and its window, then lets go of what its items kept. Idempotent.
// Refused from another goroutine than the one that made the view (see the package doc),
// which then changes nothing.
func (v *View) Close() error {
	if v == nil {
		return nil
	}
	viewsMu.Lock()
	h, owners := v.handle, v.owners
	viewsMu.Unlock()
	if h == nil {
		return nil
	}
	if !v.mine() {
		return refused("close: a view belongs to the thread that made it")
	}
	viewsMu.Lock()
	v.handle, v.owners = nil, nil
	for i, w := range views {
		if w == v {
			views = append(views[:i], views[i+1:]...)
			break
		}
	}
	viewsMu.Unlock()
	C.cv_destroy(v.lib.t, h) // the C view first, then what its items kept (C11)
	runtime.KeepAlive(owners)
	runtime.UnlockOSThread() // create's lock
	return nil
}

// mine is whether the calling goroutine made v. While v is alive its maker is locked to
// v.thread, and a locked thread runs no other goroutine; the lock here only holds this
// goroutine still for the read, and is undone at once (the maker's own lock nests).
func (v *View) mine() bool {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	return thread() == v.thread
}

// liveRefusal is a closed view or another goroutine's view, refused with the C call's name:
// the refusals of a call that a closed window still answers (next_event, close). A closed
// view is checked first: Close unlocked its maker, which may since run on another thread.
func (v *View) liveRefusal(call string) error {
	if v == nil || v.handle == nil {
		return &Error{Message: call + ": " + ErrClosed.Error(), err: ErrClosed}
	}
	if !v.mine() {
		return refused(call + ": a view belongs to the thread that made it")
	}
	return nil
}

// refusal is Python's _call: a closed view, another goroutine's view, a closed window, each
// refused with the C call's name.
func (v *View) refusal(call string) error {
	if err := v.liveRefusal(call); err != nil {
		return err
	}
	if v.closed {
		return &Error{Message: call + ": " + ErrWindowClosed.Error(), err: ErrWindowClosed}
	}
	return nil
}

// failed is the library's own message, or Python's fallback when it left none.
func (v *View) failed() error { return refused(C.GoString(C.cvl_error(v.lib.t))) }

// said is whether the library left a message: a void call's refusal (Python's _void).
func (v *View) said() bool { return C.GoString(C.cv_last_error(v.lib.t)) != "" }

func (v *View) markClosed() {
	viewsMu.Lock()
	v.closed = true
	viewsMu.Unlock()
}

func (v *View) ok(call string, f func() C.bool) error {
	if err := v.refusal(call); err != nil {
		return err
	}
	if !bool(f()) {
		return v.failed()
	}
	return nil
}

func (v *View) act(call string, f func()) error {
	if err := v.refusal(call); err != nil {
		return err
	}
	f()
	if v.said() {
		return v.failed()
	}
	return nil
}

func (v *View) add(call string, f func() C.uint32_t, owner any) (*Item, error) {
	if err := v.refusal(call); err != nil {
		return nil, err
	}
	id := f()
	if id == 0 {
		return nil, v.failed()
	}
	if owner != nil {
		viewsMu.Lock()
		v.owners[uint32(id)] = owner
		viewsMu.Unlock()
	}
	return &Item{view: v, id: uint32(id)}, nil
}

func (v *View) forget(id uint32) {
	viewsMu.Lock()
	delete(v.owners, id)
	viewsMu.Unlock()
}

// count is n as the library's u32, or the refusal of more.
func count(n int, what string) (C.uint32_t, error) {
	if uint64(n) > math.MaxUint32 {
		return 0, refused(what + ": " + strconv.Itoa(n) + " is too many for the library")
	}
	return C.uint32_t(n), nil
}

// pixelBytes is width x height RGBA8 in bytes, checked: no product may wrap.
func pixelBytes(width, height uint32, what string) (uint64, error) {
	pixels := uint64(width) * uint64(height) // < 2^64
	if pixels > uint64(math.MaxInt)/4 {
		return 0, refused(fmt.Sprintf("%s: %d x %d pixels is too large", what, width, height))
	}
	return pixels * 4, nil
}

// paint is Python's _colour, as the library takes it: four floats (r, g, b, a; a call that
// reads three reads the first three), or nil for none. Text goes through the library's
// cadaclysm_view_parse_colour (alpha 1) and is refused with its message, else Python's
// "colour '<text>'".
func (l *Library) paint(c Colour) (*[4]C.float, error) {
	var n []float32
	switch x := c.(type) {
	case nil:
		return nil, nil
	case string:
		text := C.CString(x)
		defer C.free(unsafe.Pointer(text))
		var rgb [3]C.float
		if !bool(C.cv_parse_colour(l.t, text, &rgb[0])) {
			if said := C.GoString(C.cv_last_error(l.t)); said != "" {
				return nil, refused(said)
			}
			return nil, refused("colour '" + x + "'")
		}
		return &[4]C.float{rgb[0], rgb[1], rgb[2], 1}, nil
	case [3]float32:
		n = x[:]
	case *[3]float32:
		if x == nil {
			return nil, nil
		}
		n = x[:]
	case [4]float32:
		n = x[:]
	case *[4]float32:
		if x == nil {
			return nil, nil
		}
		n = x[:]
	case []float32:
		if len(x) != 3 && len(x) != 4 {
			return nil, refused(fmt.Sprintf("colour: 3 or 4 numbers, not %d", len(x)))
		}
		n = x
	default:
		return nil, refused(fmt.Sprintf("colour %v: numbers ([3]float32, [4]float32) or text, not a %T", c, c))
	}
	out := [4]C.float{0, 0, 0, 1}
	for k, f := range n {
		out[k] = C.float(f)
	}
	return &out, nil
}

// paintFor is c for `call` on v: v's refusal first (closed, another goroutine's), then the
// colour's; `required` refuses nil.
func (v *View) paintFor(call string, c Colour, required bool) (*C.float, error) {
	if err := v.refusal(call); err != nil {
		return nil, err
	}
	p, err := v.lib.paint(c)
	if err != nil {
		return nil, err
	}
	if p == nil {
		if required {
			return nil, refused("colour: nil is no colour (numbers or text)")
		}
		return nil, nil
	}
	return &p[0], nil
}

// floats is s's first element, or the stand-in for an empty s.
func floats(s []float32) *C.float {
	if len(s) == 0 {
		return &standInF32[0]
	}
	return (*C.float)(unsafe.Pointer(&s[0]))
}

func doubles(s []float64) *C.double {
	if len(s) == 0 {
		return &standInF64[0]
	}
	return (*C.double)(unsafe.Pointer(&s[0]))
}

func uint32s(s []uint32) *C.uint32_t {
	if len(s) == 0 {
		return &standInU32[0]
	}
	return (*C.uint32_t)(unsafe.Pointer(&s[0]))
}

// SolidOptions is how ShowSolid draws a solid (view ABI 1.21). Material: "default",
// "plastic", "metal", "matte", "paint", "brushed" or "glass" ("" the default). Opacity: 0..1
// (nil: 1, opaque). Faces: the solid's face numbers to show alone, with no edges -- a trim's
// ghost (nil: every face). The item's faces are numbered as the solid numbers them.
type SolidOptions struct {
	Material string
	Opacity  *float32
	Faces    []uint32
}

// ShowSolid shows a kernel solid by handle, exact where its surfaces draw, triangles at
// tolerance otherwise; rgb (a Colour) nil keeps its paint. The item keeps the solid
// reachable. An options value (1.21) gives a material, an opacity and the faces to show
// alone; without one, or with a zero one, the 1.4 call.
func (v *View) ShowSolid(s Solid, tolerance float64, rgb Colour, options ...SolidOptions) (*Item, error) {
	h := s.SolidHandle()
	if h == nil {
		return nil, refused("solid: closed")
	}
	defer runtime.KeepAlive(s)
	if len(options) > 1 {
		return nil, refused("ShowSolid: one SolidOptions at most")
	}
	var o SolidOptions
	if len(options) == 1 {
		o = options[0]
	}
	material, err := materialCode(o.Material)
	if err != nil {
		return nil, err
	}
	if o.Material == "" && o.Opacity == nil && o.Faces == nil {
		c, err := v.paintFor("cadaclysm_view_show_solid", rgb, false)
		if err != nil {
			return nil, err
		}
		return v.add("cadaclysm_view_show_solid", func() C.uint32_t {
			return C.cv_show_solid(v.lib.t, v.handle, h, C.double(tolerance), c)
		}, s)
	}
	c, err := v.paintFor("cadaclysm_view_show_solid_faces", rgb, false)
	if err != nil {
		return nil, err
	}
	opacity := C.float(1)
	if o.Opacity != nil {
		opacity = C.float(*o.Opacity)
	}
	var faces *C.uint32_t
	if o.Faces != nil {
		faces = uint32s(o.Faces)
	}
	defer runtime.KeepAlive(o.Faces)
	return v.add("cadaclysm_view_show_solid_faces", func() C.uint32_t {
		return C.cv_show_solid_faces(v.lib.t, v.handle, h, C.double(tolerance), c, material, opacity, faces, C.uint32_t(len(o.Faces)))
	}, s)
}

// materialCode is a material's CADACLYSM_VIEW_MATERIAL_* code: "default" (also ""),
// "plastic", "metal", "matte", "paint", "brushed" or "glass".
func materialCode(name string) (C.uint32_t, error) {
	if name == "" {
		return C.CADACLYSM_VIEW_MATERIAL_DEFAULT, nil
	}
	m, ok := map[string]C.uint32_t{"default": C.CADACLYSM_VIEW_MATERIAL_DEFAULT, "plastic": C.CADACLYSM_VIEW_MATERIAL_PLASTIC,
		"metal": C.CADACLYSM_VIEW_MATERIAL_METAL, "matte": C.CADACLYSM_VIEW_MATERIAL_MATTE, "paint": C.CADACLYSM_VIEW_MATERIAL_PAINT,
		"brushed": C.CADACLYSM_VIEW_MATERIAL_BRUSHED, "glass": C.CADACLYSM_VIEW_MATERIAL_GLASS}[name]
	if !ok {
		return 0, fmt.Errorf("material: %q is not \"default\", \"plastic\", \"metal\", \"matte\", \"paint\", \"brushed\" or \"glass\"", name)
	}
	return m, nil
}

// ShowScene shows a reader scene by handle. The item keeps the scene reachable;
// Scene.Close removes it first.
func (v *View) ShowScene(s Scene) (*Item, error) {
	h := s.SceneHandle()
	if h == nil {
		if p, ok := s.(interface{ Path() string }); ok {
			return nil, refused(filepath.Base(p.Path()) + ": the scene is closed")
		}
		return nil, refused("the scene is closed")
	}
	defer runtime.KeepAlive(s)
	return v.add("cadaclysm_view_show", func() C.uint32_t { return C.cv_show(v.lib.t, v.handle, h) }, s)
}

// Mesh is plain triangles: Positions three floats a point, Indices three a triangle,
// Normals (empty: none) one a position, Edges (empty: none) two points a segment, RGB a
// Colour (nil: the library's default). Material and Opacity (view ABI 1.40) are its look, as
// Item.SetLook takes them: "" and nil leave the library's default material, opaque. Colours
// (view ABI 1.44; empty: none) is three floats (RGB, 0..1) a vertex, painted over RGB, which
// stays the item's colour for a pick or a hover. Copied before ShowMesh returns.
type Mesh struct {
	Positions, Normals []float32
	Indices            []uint32
	Edges              []float32
	RGB                Colour
	Material           string
	Opacity            *float32
	Colours            []float32
}

// ShowMesh shows plain triangles. A Material or an Opacity is set with SetLook right after the
// show; where the library refuses it the item is removed and its refusal returned.
func (v *View) ShowMesh(m Mesh) (*Item, error) {
	if m.Material != "" || m.Opacity != nil {
		material, err := materialCode(m.Material)
		if err != nil {
			return nil, err
		}
		opacity := float32(1)
		if m.Opacity != nil {
			opacity = *m.Opacity
		}
		m.Material, m.Opacity = "", nil
		item, err := v.ShowMesh(m)
		if err != nil {
			return nil, err
		}
		if err := item.setLook(material, opacity); err != nil {
			_ = item.Remove()
			return nil, err
		}
		return item, nil
	}
	if len(m.Positions)%3 != 0 {
		return nil, refused(fmt.Sprintf("positions is three numbers a point, not %d", len(m.Positions)))
	}
	if len(m.Normals) > 0 && len(m.Normals) != len(m.Positions) {
		return nil, refused(fmt.Sprintf("a mesh has %d positions but %d normals", len(m.Positions)/3, len(m.Normals)/3))
	}
	if len(m.Edges)%6 != 0 {
		return nil, refused(fmt.Sprintf("edges is two points a segment (6 numbers), not %d", len(m.Edges)))
	}
	if len(m.Colours) > 0 && len(m.Colours) != len(m.Positions) {
		return nil, refused(fmt.Sprintf("a mesh has %d positions but %d colour numbers, not three a vertex", len(m.Positions)/3, len(m.Colours)))
	}
	vertices, err := count(len(m.Positions)/3, "show_mesh positions")
	if err != nil {
		return nil, err
	}
	indices, err := count(len(m.Indices), "show_mesh indices")
	if err != nil {
		return nil, err
	}
	edges, err := count(len(m.Edges)/6, "show_mesh edges")
	if err != nil {
		return nil, err
	}
	rgb, err := v.paintFor("cadaclysm_view_show_mesh", m.RGB, false)
	if err != nil {
		return nil, err
	}
	// The struct is Go memory handed to C: every Go pointer in it is pinned for the call.
	var pin runtime.Pinner
	defer pin.Unpin()
	raw := C.CadaclysmViewMesh{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.positions = floats(m.Positions)
	raw.vertex_count = vertices
	raw.indices = uint32s(m.Indices)
	raw.index_count = indices
	if len(m.Positions) > 0 {
		pin.Pin(&m.Positions[0])
	}
	if len(m.Indices) > 0 {
		pin.Pin(&m.Indices[0])
	}
	if len(m.Normals) > 0 {
		pin.Pin(&m.Normals[0])
		raw.normals = (*C.float)(unsafe.Pointer(&m.Normals[0]))
	}
	if len(m.Edges) > 0 {
		pin.Pin(&m.Edges[0])
		raw.edges = (*C.float)(unsafe.Pointer(&m.Edges[0]))
	}
	raw.edge_count = edges
	if rgb != nil {
		pin.Pin(rgb)
		raw.rgb = rgb
	}
	if len(m.Colours) > 0 {
		pin.Pin(&m.Colours[0])
		raw.colours = (*C.float)(unsafe.Pointer(&m.Colours[0]))
	}
	return v.add("cadaclysm_view_show_mesh", func() C.uint32_t { return C.cv_show_mesh(v.lib.t, v.handle, &raw) }, nil)
}

// FeMeshOptions is how ShowFeMesh draws a finite-element mesh (view ABI 1.45), as Python's
// show_fe_mesh. Kind is every element's ("tri3", "quad4", "tet4", "hex8", "wedge6",
// "pyramid5", numbered as VTK's linear cells, or the quadratic tri6 .. pyramid13, numbered
// as VTK's quadratic cells, drawn curved; "": "tri3"), or Kinds one an element for a mesh
// of mixed kinds (non-empty: Kind unused). Values is one a node (smooth between nodes) or
// ElementValues one an element (each element in one colour), not both, coloured on Ramp
// ("rainbow", "viridis", "grey", "cool-warm"; "": "rainbow") over Range (low, high; nil: the
// values' own); a NaN draws grey, neither the default colour. Edges: each outer face's own
// edges drawn. Displacements (three a node; nil: none): the mesh drawn deformed (OCCT's
// MeshVS_DeformedDataSource), each node moved by its displacement times DeformScale (model
// units a unit of displacement; 0: the largest displacement a tenth of the nodes' bounding box
// diagonal); show the mesh again without them for the undeformed shape. Bands (0: smooth; up
// to 256): banded contours, the range cut into that many even bands, each face split where a
// band ends and each piece flat in its band's middle colour. A nil *FeMeshOptions is every
// default. Copied before ShowFeMesh returns.
type FeMeshOptions struct {
	Kind                  string
	Kinds                 []string
	Values, ElementValues []float32
	Ramp                  string
	Range                 *[2]float32
	Edges                 bool
	Displacements         []float32
	DeformScale           float32
	Bands                 uint32
}

// FeVectorsOptions is how ShowFeVectors draws its arrows (view ABI 1.45), as Python's
// show_fe_vectors: each in the colour its magnitude takes on Ramp (as FeMeshOptions') over
// Range (low, high; nil: the magnitudes' own), or every arrow in Colour (nil: by magnitude).
// Scale is model units an arrow is long a unit of magnitude (0: the longest arrow a tenth of
// the points' bounding box diagonal). A nil *FeVectorsOptions is every default.
type FeVectorsOptions struct {
	Ramp   string
	Colour Colour
	Scale  float32
	Range  *[2]float32
}

// FeMesh is a finite-element mesh shown (ShowFeMesh, view ABI 1.45) or its vectors
// (ShowFeVectors): a mesh item, with Range the (low, high) its values (or magnitudes) were
// coloured over -- the given one, or the values' own -- for ShowColourScale to match. Every
// Item method works on it.
type FeMesh struct {
	*Item
	Range [2]float32
}

// FePick is where a point falls on a finite-element mesh (FeMesh.Pick, view ABI 1.45), as
// Python's FePick: the element whose drawn faces lie nearest it, that element's node nearest it
// (both numbered as given), the node where it is drawn (deformed and placed as the item is),
// and the distance to the faces.
type FePick struct {
	Element   uint32
	Node      uint32
	NodePoint [3]float32
	Distance  float32
}

// Pick is where world point -- a Pick's Point -- falls on this mesh (view ABI 1.45, OCCT's
// MeshVS node and element selection). The library refuses a point not finite, a vectors item,
// or where it shows no finite-element meshes (the render view library), in its own words.
func (m *FeMesh) Pick(point [3]float32) (FePick, error) {
	defer runtime.KeepAlive(m.view)
	out := (*C.CadaclysmViewFePick)(C.calloc(1, C.size_t(unsafe.Sizeof(C.CadaclysmViewFePick{}))))
	defer C.free(unsafe.Pointer(out))
	out.size = C.uint32_t(unsafe.Sizeof(*out))
	p := [3]C.float{C.float(point[0]), C.float(point[1]), C.float(point[2])}
	if err := m.ok("cadaclysm_view_fe_pick", func(v *View) C.bool {
		return C.cv_fe_pick(v.lib.t, v.handle, C.uint32_t(m.id), &p[0], out)
	}); err != nil {
		return FePick{}, err
	}
	return FePick{Element: uint32(out.element), Node: uint32(out.node),
		NodePoint: [3]float32{float32(out.node_point[0]), float32(out.node_point[1]), float32(out.node_point[2])},
		Distance:  float32(out.distance)}, nil
}

// feKinds are the CADACLYSM_VIEW_FE_* kinds by name, in code order, and their node counts.
var feKinds = [...]string{"tri3", "quad4", "tet4", "hex8", "wedge6", "pyramid5",
	"tri6", "quad8", "tet10", "hex20", "wedge15", "pyramid13"}
var feNodes = [...]int{3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13}

func feKind(kind string) (int, error) {
	for k, name := range feKinds {
		if name == kind {
			return k, nil
		}
	}
	return 0, refused(fmt.Sprintf("show_fe_mesh: element kind %q: one of %s", kind, strings.Join(feKinds[:], ", ")))
}

// rampCode is a ramp's CADACLYSM_VIEW_RAMP_* by name ("" the rainbow; "_" taken for "-" and
// "gray" for "grey"), as Python's _ramp.
func rampCode(ramp, call string) (C.uint32_t, error) {
	switch strings.ReplaceAll(ramp, "_", "-") {
	case "", "rainbow":
		return C.CADACLYSM_VIEW_RAMP_RAINBOW, nil
	case "viridis":
		return C.CADACLYSM_VIEW_RAMP_VIRIDIS, nil
	case "grey", "gray":
		return C.CADACLYSM_VIEW_RAMP_GREY, nil
	case "cool-warm":
		return C.CADACLYSM_VIEW_RAMP_COOL_WARM, nil
	}
	return 0, refused(fmt.Sprintf("%s: ramp %q: one of rainbow, viridis, grey, cool-warm", call, ramp))
}

// ShowFeMesh shows a finite-element mesh (view ABI 1.45, OCCT's MeshVS): nodes three floats a
// node and elements its elements' node numbers, element after element, drawn as its outer faces
// (a volume element's where no other element shares them) coloured as o says. A *FeMesh whose
// Range is the one used. The render view library refuses it (no vertex colours).
func (v *View) ShowFeMesh(nodes []float32, elements []uint32, o *FeMeshOptions) (*FeMesh, error) {
	if o == nil {
		o = &FeMeshOptions{}
	}
	if len(o.Values) > 0 && len(o.ElementValues) > 0 {
		return nil, refused("show_fe_mesh: give values a node or element_values, not both")
	}
	if len(nodes) == 0 || len(nodes)%3 != 0 {
		return nil, refused(fmt.Sprintf("show_fe_mesh: nodes is three numbers a node, not %d", len(nodes)))
	}
	nodeCount, err := count(len(nodes)/3, "show_fe_mesh nodes")
	if err != nil {
		return nil, err
	}
	var pin runtime.Pinner
	defer pin.Unpin()
	raw := C.CadaclysmViewFeMesh{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.node_count = nodeCount
	pin.Pin(&nodes[0])
	raw.nodes = floats(nodes)
	if len(elements) > 0 {
		pin.Pin(&elements[0])
	}
	raw.elements = uint32s(elements)
	var kinds []uint32
	if len(o.Kinds) > 0 {
		kinds = make([]uint32, len(o.Kinds))
		for i, name := range o.Kinds {
			k, err := feKind(name)
			if err != nil {
				return nil, err
			}
			kinds[i] = uint32(k)
		}
		n, err := count(len(kinds), "show_fe_mesh kinds")
		if err != nil {
			return nil, err
		}
		pin.Pin(&kinds[0])
		raw.element_kinds = uint32s(kinds)
		raw.element_count = n
	} else {
		kind := o.Kind
		if kind == "" {
			kind = "tri3"
		}
		k, err := feKind(kind)
		if err != nil {
			return nil, err
		}
		per := feNodes[k]
		if len(elements) == 0 || len(elements)%per != 0 {
			return nil, refused(fmt.Sprintf("show_fe_mesh: %d node numbers are no whole %s elements of %d", len(elements), kind, per))
		}
		n, err := count(len(elements)/per, "show_fe_mesh elements")
		if err != nil {
			return nil, err
		}
		raw.element_kind = C.uint32_t(k)
		raw.element_count = n
	}
	if len(o.Values) > 0 {
		if len(o.Values) != int(raw.node_count) {
			return nil, refused(fmt.Sprintf("show_fe_mesh: %d values for %d nodes", len(o.Values), raw.node_count))
		}
		pin.Pin(&o.Values[0])
		raw.values = floats(o.Values)
	}
	if len(o.ElementValues) > 0 {
		if len(o.ElementValues) != int(raw.element_count) {
			return nil, refused(fmt.Sprintf("show_fe_mesh: %d element values for %d elements", len(o.ElementValues), raw.element_count))
		}
		pin.Pin(&o.ElementValues[0])
		raw.element_values = floats(o.ElementValues)
	}
	ramp, err := rampCode(o.Ramp, "show_fe_mesh")
	if err != nil {
		return nil, err
	}
	raw.ramp = ramp
	if o.Edges {
		raw.edges = 1
	}
	if len(o.Displacements) > 0 {
		if len(o.Displacements) != len(nodes) {
			return nil, refused(fmt.Sprintf("show_fe_mesh: %d displacement numbers for %d nodes: three a node", len(o.Displacements), raw.node_count))
		}
		pin.Pin(&o.Displacements[0])
		raw.displacements = floats(o.Displacements)
	}
	if !(o.DeformScale >= 0) || math.IsInf(float64(o.DeformScale), 0) {
		return nil, refused(fmt.Sprintf("show_fe_mesh: deform scale %g: finite and positive, or 0 for the automatic one", o.DeformScale))
	}
	raw.deform_scale = C.float(o.DeformScale)
	if o.Bands > 256 {
		return nil, refused(fmt.Sprintf("show_fe_mesh: %d bands: 0 (smooth) to 256", o.Bands))
	}
	raw.bands = C.uint32_t(o.Bands)
	if o.Range != nil {
		low, high := o.Range[0], o.Range[1]
		if !(low < high) {
			return nil, refused(fmt.Sprintf("show_fe_mesh: range %g..%g: the smaller first, not equal", low, high))
		}
		raw._range[0], raw._range[1] = C.float(low), C.float(high)
	}
	var used [2]C.float
	item, err := v.add("cadaclysm_view_show_fe_mesh", func() C.uint32_t {
		return C.cv_show_fe_mesh(v.lib.t, v.handle, &raw, &used[0])
	}, nil)
	if err != nil {
		return nil, err
	}
	return &FeMesh{Item: item, Range: [2]float32{float32(used[0]), float32(used[1])}}, nil
}

// ShowFeVectors shows vectors as arrows (view ABI 1.45, OCCT's MeshVS_VectorPrsBuilder): from
// each of points (three floats a point: nodes, element centres) along its three floats of
// vectors, a solid shaft and cone head, coloured as o says. A zero or NaN vector draws nothing.
// A *FeMesh whose Range is the magnitudes' range used, for ShowColourScale. The render view
// library refuses it (no vertex colours).
func (v *View) ShowFeVectors(points, vectors []float32, o *FeVectorsOptions) (*FeMesh, error) {
	if o == nil {
		o = &FeVectorsOptions{}
	}
	if len(points) == 0 || len(points)%3 != 0 {
		return nil, refused(fmt.Sprintf("show_fe_vectors: points is three numbers a point, not %d", len(points)))
	}
	if len(vectors) != len(points) {
		n := len(vectors)
		if n%3 == 0 {
			n /= 3
		}
		return nil, refused(fmt.Sprintf("show_fe_vectors: %d vectors for %d points", n, len(points)/3))
	}
	pointCount, err := count(len(points)/3, "show_fe_vectors points")
	if err != nil {
		return nil, err
	}
	ramp, err := rampCode(o.Ramp, "show_fe_vectors")
	if err != nil {
		return nil, err
	}
	if !(o.Scale >= 0) {
		return nil, refused(fmt.Sprintf("show_fe_vectors: scale %g: positive, or 0 for the automatic one", o.Scale))
	}
	var pin runtime.Pinner
	defer pin.Unpin()
	raw := C.CadaclysmViewFeVectors{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.point_count = pointCount
	pin.Pin(&points[0])
	raw.points = floats(points)
	pin.Pin(&vectors[0])
	raw.vectors = floats(vectors)
	raw.ramp = ramp
	raw.scale = C.float(o.Scale)
	if o.Range != nil {
		low, high := o.Range[0], o.Range[1]
		if !(low < high) {
			return nil, refused(fmt.Sprintf("show_fe_vectors: range %g..%g: the smaller first, not equal", low, high))
		}
		raw._range[0], raw._range[1] = C.float(low), C.float(high)
	}
	c, err := v.paintFor("cadaclysm_view_show_fe_vectors", o.Colour, false)
	if err != nil {
		return nil, err
	}
	if c != nil {
		rgb := unsafe.Slice(c, 3)
		raw.has_rgb = 1
		raw.rgb[0], raw.rgb[1], raw.rgb[2] = rgb[0], rgb[1], rgb[2]
	}
	var used [2]C.float
	item, err := v.add("cadaclysm_view_show_fe_vectors", func() C.uint32_t {
		return C.cv_show_fe_vectors(v.lib.t, v.handle, &raw, &used[0])
	}, nil)
	if err != nil {
		return nil, err
	}
	return &FeMesh{Item: item, Range: [2]float32{float32(used[0]), float32(used[1])}}, nil
}

// instanceColours is ShowInstances' colours as the library takes them: nil for none, else
// three floats an instance, a nil Colour's first one -1 (none: the item's colour).
func (v *View) instanceColours(colours []Colour, n int) ([]C.float, error) {
	if colours == nil {
		return nil, nil
	}
	if len(colours) != n {
		return nil, refused(fmt.Sprintf("instances: %d colours for %d placements", len(colours), n))
	}
	out := make([]C.float, 0, 3*n)
	for _, c := range colours {
		p, err := v.lib.paint(c)
		if err != nil {
			return nil, err
		}
		if p == nil {
			out = append(out, -1, 0, 0)
		} else {
			out = append(out, p[0], p[1], p[2])
		}
	}
	return out, nil
}

// instances is placements and colours as the C calls take them: the placements' first double,
// their count and the colours' first float (nil for none), after v's refusal.
func (v *View) instances(call string, placements [][16]float64, colours []Colour) (*C.double, C.uint32_t, *C.float, error) {
	if err := v.refusal(call); err != nil {
		return nil, 0, nil, err
	}
	n, err := count(len(placements), "instances")
	if err != nil {
		return nil, 0, nil, err
	}
	rgb, err := v.instanceColours(colours, len(placements))
	if err != nil {
		return nil, 0, nil, err
	}
	p := &standInF64[0]
	if len(placements) > 0 {
		p = (*C.double)(unsafe.Pointer(&placements[0][0]))
	}
	var c *C.float
	if rgb != nil {
		c = &standInF32[0]
		if len(rgb) > 0 {
			c = &rgb[0]
		}
	}
	return p, n, c, nil
}

// ShowInstances draws source's triangles at each placement as one new item (view ABI 1.40):
// one tessellation however many instances draw it. A placement is a column-major 4x4, world
// from the source's own coordinates (the source's own placement is not applied). Colours is
// nil for none, else one Colour an instance, a nil one for none (the item's colour, else the
// source's). The source's material and opacity (SetLook) are the instances'; the source stays
// shown. The library refuses a source with no triangles, a placement not finite or not
// invertible, and a view library that draws no instances (the terminal, the render view
// library), in its own words.
func (v *View) ShowInstances(source *Item, placements [][16]float64, colours []Colour) (*Item, error) {
	if source == nil || source.view != v {
		return nil, refused("ShowInstances: source is nil or not an item of this view")
	}
	p, n, c, err := v.instances("cadaclysm_view_show_instances", placements, colours)
	if err != nil {
		return nil, err
	}
	defer runtime.KeepAlive(placements)
	return v.add("cadaclysm_view_show_instances", func() C.uint32_t {
		return C.cv_show_instances(v.lib.t, v.handle, C.uint32_t(source.id), p, n, c)
	}, nil)
}

// A decal's projections (view ABI 1.40), DecalOptions.Projection.
const (
	DecalPlanar      = "planar"      // straight along the normal of the image's plane
	DecalCylindrical = "cylindrical" // wrapped around an axis
)

// A decal's modes (view ABI 1.40), DecalOptions.Mode.
const (
	DecalOverlay = "overlay" // printed over the faces, by its alpha
	DecalReplace = "replace" // in place of the triangles it covers, a texel under half alpha a hole
)

// DecalOptions is how ShowDecal lays an image (view ABI 1.40), in the target's own
// coordinates. Projection: "planar" (also "") or "cylindrical". Centre: the image's centre
// (cylindrical: a point on the axis level with it). Right and Up: planar, the image's x and y
// (y made square to x); cylindrical, the axis (the image's y along it) and the direction from
// the axis towards the image's centre -- Axis and Towards name them too, and win when
// non-zero. Width and Height: the image's size in model units (cylindrical: across is the arc
// length at the surface). Depth (planar): only surface within Depth/2 of the image's plane
// takes it; 0, any. Mode: "overlay" (also "") or "replace". Repeat: how often the image
// repeats across and up its rectangle, 0 read as 1. Faces: the target's face numbers (as a
// pick answers) that take it, nil for every face.
type DecalOptions struct {
	Projection           string
	Centre, Right, Up    [3]float64
	Axis, Towards        [3]float64
	Width, Height, Depth float64
	Mode                 string
	Repeat               [2]float32
	Faces                []uint32
}

// ShowDecal lays image (encoded PNG, JPEG, WebP or KTX2 bytes) on target's faces as a new
// item (view ABI 1.40): the image a base-colour texture in the target's material. The decal
// takes the target's placement, visibility and layer, and goes when the target goes. An
// unknown Projection or Mode is refused before C; the library refuses an empty or unreadable
// image, a size or axis that makes no rectangle, a target with no surface or nothing of it
// under the rectangle, and a view library that draws no decals, in its own words.
func (v *View) ShowDecal(target *Item, image []byte, o DecalOptions) (*Item, error) {
	if target == nil || target.view != v {
		return nil, refused("ShowDecal: target is nil or not an item of this view")
	}
	raw := C.CadaclysmViewDecal{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	switch o.Projection {
	case "", DecalPlanar:
		raw.projection = C.CADACLYSM_VIEW_DECAL_PLANAR
	case DecalCylindrical:
		raw.projection = C.CADACLYSM_VIEW_DECAL_CYLINDRICAL
	default:
		return nil, refused(fmt.Sprintf("ShowDecal projection '%s': 'planar' or 'cylindrical'", o.Projection))
	}
	switch o.Mode {
	case "", DecalOverlay:
		raw.mode = C.CADACLYSM_VIEW_DECAL_OVERLAY
	case DecalReplace:
		raw.mode = C.CADACLYSM_VIEW_DECAL_REPLACE
	default:
		return nil, refused(fmt.Sprintf("ShowDecal mode '%s': 'overlay' or 'replace'", o.Mode))
	}
	n, err := count(len(image), "decal image")
	if err != nil {
		return nil, err
	}
	faces, err := count(len(o.Faces), "decal faces")
	if err != nil {
		return nil, err
	}
	right, up := o.Right, o.Up
	if o.Axis != ([3]float64{}) {
		right = o.Axis
	}
	if o.Towards != ([3]float64{}) {
		up = o.Towards
	}
	for k := 0; k < 3; k++ {
		raw.centre[k], raw.right[k], raw.up[k] = C.double(o.Centre[k]), C.double(right[k]), C.double(up[k])
	}
	raw.width, raw.height, raw.depth = C.double(o.Width), C.double(o.Height), C.double(o.Depth)
	raw.repeat[0], raw.repeat[1] = C.float(o.Repeat[0]), C.float(o.Repeat[1])
	// The struct is Go memory handed to C: every Go pointer in it is pinned for the call.
	var pin runtime.Pinner
	defer pin.Unpin()
	raw.image = &standInU8[0]
	if len(image) > 0 {
		pin.Pin(&image[0])
		raw.image = (*C.uint8_t)(unsafe.Pointer(&image[0]))
	}
	raw.image_len = n
	if o.Faces != nil {
		raw.faces = &standInU32[0]
		if len(o.Faces) > 0 {
			pin.Pin(&o.Faces[0])
			raw.faces = (*C.uint32_t)(unsafe.Pointer(&o.Faces[0]))
		}
		raw.face_count = faces
	}
	return v.add("cadaclysm_view_show_decal", func() C.uint32_t {
		return C.cv_show_decal(v.lib.t, v.handle, C.uint32_t(target.id), &raw)
	}, nil)
}

// ShowLines shows segments, six floats (two points) each; rgb a Colour, nil the default.
func (v *View) ShowLines(segments []float32, rgb Colour) (*Item, error) {
	if len(segments)%6 != 0 {
		return nil, refused(fmt.Sprintf("segments is two points a segment (6 numbers), not %d", len(segments)))
	}
	n, err := count(len(segments)/6, "show_lines")
	if err != nil {
		return nil, err
	}
	c, err := v.paintFor("cadaclysm_view_show_lines", rgb, false)
	if err != nil {
		return nil, err
	}
	return v.add("cadaclysm_view_show_lines", func() C.uint32_t {
		return C.cv_show_lines(v.lib.t, v.handle, floats(segments), n, c)
	}, nil)
}

// GlyphKind is a glyph's kind (ShowGlyphs, view ABI 1.29), the header's CADACLYSM_VIEW_GLYPH_*.
type GlyphKind uint32

const (
	GlyphArrow         GlyphKind = C.CADACLYSM_VIEW_GLYPH_ARROW
	GlyphTick          GlyphKind = C.CADACLYSM_VIEW_GLYPH_TICK
	GlyphCross         GlyphKind = C.CADACLYSM_VIEW_GLYPH_CROSS
	GlyphSquare        GlyphKind = C.CADACLYSM_VIEW_GLYPH_SQUARE
	GlyphTriangle      GlyphKind = C.CADACLYSM_VIEW_GLYPH_TRIANGLE
	GlyphParallel      GlyphKind = C.CADACLYSM_VIEW_GLYPH_PARALLEL
	GlyphPerpendicular GlyphKind = C.CADACLYSM_VIEW_GLYPH_PERPENDICULAR
	GlyphCoincident    GlyphKind = C.CADACLYSM_VIEW_GLYPH_COINCIDENT
	GlyphTangent       GlyphKind = C.CADACLYSM_VIEW_GLYPH_TANGENT
	GlyphFixed         GlyphKind = C.CADACLYSM_VIEW_GLYPH_FIXED
	GlyphHorizontal    GlyphKind = C.CADACLYSM_VIEW_GLYPH_HORIZONTAL
	GlyphVertical      GlyphKind = C.CADACLYSM_VIEW_GLYPH_VERTICAL
)

// ShowGlyphs shows drafting glyphs of one kind at each point of at (three floats each),
// sizePt points across (1 to 128), in colour (a Colour, nil the edge colour), turned to
// dir (three floats a glyph, as projected on the screen; nil: unturned; an arrow points along
// it), as one item (view ABI 1.29). Glyph i is node i: it picks as the item and node i. The
// terminal and render view libraries draw no glyphs and refuse it. Go has no default
// arguments: the other wrappers' default size is 12.
func (v *View) ShowGlyphs(at []float32, kind GlyphKind, sizePt float32, colour Colour, dir []float32) (*Item, error) {
	if len(at)%3 != 0 {
		return nil, refused(fmt.Sprintf("show_glyphs takes three numbers a point, not %d", len(at)))
	}
	if dir != nil && len(dir) != len(at) {
		return nil, refused(fmt.Sprintf("show_glyphs has %d points but %d directions", len(at)/3, len(dir)/3))
	}
	c, err := v.paintFor("cadaclysm_view_show_glyphs", colour, false)
	if err != nil {
		return nil, err
	}
	var d *C.float
	if dir != nil {
		d = floats(dir)
	}
	return v.add("cadaclysm_view_show_glyphs", func() C.uint32_t {
		return C.cv_show_glyphs(v.lib.t, v.handle, floats(at), d, C.size_t(len(at)/3), C.uint32_t(kind), C.float(sizePt), c)
	}, nil)
}

// ShowPoints shows points, three floats each: a disc sizePx device pixels across (1 to 64)
// at each, in rgb (a Colour, nil the edge colour), as one item. A point does not pick; the
// item is framed by its points' box. The library refuses a value that is not finite and a
// size out of range; the terminal library refuses points. Go has no default arguments: the
// other wrappers' default size is 8.
func (v *View) ShowPoints(positions []float32, rgb Colour, sizePx float32) (*Item, error) {
	if len(positions)%3 != 0 {
		return nil, refused(fmt.Sprintf("show_points: three numbers a point, not %d", len(positions)))
	}
	n, err := count(len(positions)/3, "show_points")
	if err != nil {
		return nil, err
	}
	c, err := v.paintFor("cadaclysm_view_show_points", rgb, false)
	if err != nil {
		return nil, err
	}
	return v.add("cadaclysm_view_show_points", func() C.uint32_t {
		return C.cv_show_points(v.lib.t, v.handle, floats(positions), n, c, C.float(sizePx))
	}, nil)
}

// A tool as the machining view takes it: Shape is "flat", "ball", "drill", "vbit" or
// "bullnose"; Angle is a V-bit's included angle in radians, CornerRadius a bull-nose's; FluteLength 0 is
// not given.
type MachiningTool struct {
	Number                                     uint32
	Shape                                      string
	Diameter, FluteLength, Angle, CornerRadius float64
}

// MachiningProgram is one program of a job: G-code run with a tool.
type MachiningProgram struct {
	Tool  MachiningTool
	Gcode string
}

// MachiningStock is the blank: its lowest and highest corners, mm.
type MachiningStock struct{ Min, Max [3]float64 }

// MachiningPart is a mesh to colour by deviation against: Positions three floats a vertex,
// Indices three a triangle.
type MachiningPart struct {
	Positions []float32
	Indices   []uint32
}

// MachiningOptions: a nil field is the library's own default.
type MachiningOptions struct{ Cell, Tolerance, Skin, RapidRate *float64 }

// Stats is what a view has drawn (View.Stats, view ABI 1.25): the frames drawn so far -- each
// frame drawn to the window, and each Image rendered; a pump or draw that owes nothing adds
// none -- and the last frame's CPU time, GPU time (-1: not measurable), triangles and draw calls.
type Stats struct {
	FramesDrawn uint64
	LastFrameMs float32
	LastGpuMs   float32 // -1: unknown (no timestamps on the device, the terminal)
	Triangles   uint64
	DrawCalls   uint32
}

// MachiningInfo is a machining's facts: its Moves, the Move done (as of the last draw), the
// heights' grid (Nx, Ny, Cell, Min) and the job's CycleTime in seconds.
type MachiningInfo struct {
	Moves, Move, Nx, Ny uint32
	Cell                float32
	Min                 [2]float32
	CycleTime           float64
}

// Machining is a CAM job shown in a View (ShowMachining): the stock is this item and the
// view's timeline plays it (View.Play, Seek, Status). Every Item method works on it too.
type Machining struct{ *Item }

// ShowMachining shows a CAM job on a stock, paused at its start: programs in run order, the
// stock box, an optional part (nil: none) for colouring by deviation, and options (nil: all
// defaults) whose nil fields are the library's own (tolerance 0.05, skin 0.3, rapid rate 5000
// mm/min). Play it with Play. A shape that is none of "flat", "ball", "drill", "vbit" or
// "bullnose", a number that is not finite, a NUL in the G-code, a part that is not whole
// triangles of x y z triples and an index past its vertices are refused before the library.
func (v *View) ShowMachining(programs []MachiningProgram, stock MachiningStock, part *MachiningPart, o *MachiningOptions) (*Machining, error) {
	shapes := map[string]C.uint32_t{"flat": C.CADACLYSM_VIEW_TOOL_FLAT, "ball": C.CADACLYSM_VIEW_TOOL_BALL,
		"drill": C.CADACLYSM_VIEW_TOOL_DRILL, "vbit": C.CADACLYSM_VIEW_TOOL_VBIT, "bullnose": C.CADACLYSM_VIEW_TOOL_BULLNOSE}
	finite := func(xs ...float64) bool {
		for _, x := range xs {
			if math.IsNaN(x) || math.IsInf(x, 0) {
				return false
			}
		}
		return true
	}
	n, err := count(len(programs), "show_machining")
	if err != nil {
		return nil, err
	}
	for _, p := range programs {
		if _, ok := shapes[p.Tool.Shape]; !ok {
			return nil, refused(fmt.Sprintf("shape '%s': one of flat, ball, drill, vbit, bullnose", p.Tool.Shape))
		}
		if !finite(p.Tool.Diameter, p.Tool.FluteLength, p.Tool.Angle, p.Tool.CornerRadius) {
			return nil, refused("tool: diameter, flute_length, angle and corner_radius are finite numbers")
		}
		if strings.IndexByte(p.Gcode, 0) >= 0 {
			return nil, refused("gcode: a NUL character cannot be sent (the C string ends there)")
		}
	}
	if !finite(stock.Min[0], stock.Min[1], stock.Min[2], stock.Max[0], stock.Max[1], stock.Max[2]) {
		return nil, refused("stock: min and max are finite numbers")
	}
	var vertices, indices C.uint32_t
	if part != nil {
		for _, x := range part.Positions {
			if !finite(float64(x)) {
				return nil, refused("part positions: finite numbers")
			}
		}
		if len(part.Positions)%3 != 0 {
			return nil, refused(fmt.Sprintf("part positions: %d numbers is not a whole number of x y z triples", len(part.Positions)))
		}
		if len(part.Indices)%3 != 0 {
			return nil, refused(fmt.Sprintf("part indices: %d is not a whole number of triangles", len(part.Indices)))
		}
		for _, k := range part.Indices {
			if uint64(k) >= uint64(len(part.Positions)/3) {
				return nil, refused(fmt.Sprintf("part indices: %d is past the last of %d vertices", k, len(part.Positions)/3))
			}
		}
		if vertices, err = count(len(part.Positions)/3, "show_machining part"); err != nil {
			return nil, err
		}
		if indices, err = count(len(part.Indices), "show_machining part"); err != nil {
			return nil, err
		}
	}
	if o != nil {
		for _, x := range []*float64{o.Cell, o.Tolerance, o.Skin, o.RapidRate} {
			if x != nil && !finite(*x) {
				return nil, refused("show_machining options: cell, tolerance, skin and rapid_rate are finite numbers")
			}
		}
	}

	// cgo's pointer rules: no Go pointer inside memory C reads, so every array the struct
	// points at is C memory, freed when the call returns.
	size := C.size_t(unsafe.Sizeof(C.CadaclysmViewProgram{}))
	base := C.calloc(C.size_t(len(programs))+1, size)
	defer C.free(base)
	raw := unsafe.Slice((*C.CadaclysmViewProgram)(base), len(programs)+1)
	for k, p := range programs {
		text := C.CString(p.Gcode)
		defer C.free(unsafe.Pointer(text))
		raw[k] = C.CadaclysmViewProgram{size: C.uint32_t(size), tool_number: C.uint32_t(p.Tool.Number), tool_shape: shapes[p.Tool.Shape],
			tool_diameter: C.double(p.Tool.Diameter), tool_flute_length: C.double(p.Tool.FluteLength), tool_angle: C.double(p.Tool.Angle),
			tool_corner_radius: C.double(p.Tool.CornerRadius), gcode: text}
	}
	m := (*C.CadaclysmViewMachining)(C.calloc(1, C.size_t(unsafe.Sizeof(C.CadaclysmViewMachining{}))))
	defer C.free(unsafe.Pointer(m))
	m.size, m.program_count, m.programs = C.uint32_t(unsafe.Sizeof(*m)), n, (*C.CadaclysmViewProgram)(base)
	for a := 0; a < 3; a++ {
		m.stock_min[a], m.stock_max[a] = C.double(stock.Min[a]), C.double(stock.Max[a])
	}
	if part != nil {
		positions := C.malloc((C.size_t(len(part.Positions)) + 1) * 4)
		defer C.free(positions)
		triangles := C.malloc((C.size_t(len(part.Indices)) + 1) * 4)
		defer C.free(triangles)
		copy(unsafe.Slice((*float32)(positions), len(part.Positions)+1), part.Positions)
		copy(unsafe.Slice((*uint32)(triangles), len(part.Indices)+1), part.Indices)
		m.part_positions, m.part_indices = (*C.float)(positions), (*C.uint32_t)(triangles)
		m.part_vertex_count, m.part_index_count = vertices, indices
	}
	if o != nil {
		if o.Cell != nil {
			m.cell = C.double(*o.Cell)
		}
		if o.Tolerance != nil {
			m.tolerance = C.double(*o.Tolerance)
		}
		if o.RapidRate != nil {
			m.rapid_rate = C.double(*o.RapidRate)
		}
		if o.Skin != nil {
			m.skin, m.skin_set = C.double(*o.Skin), 1
		}
	}
	item, err := v.add("cadaclysm_view_show_machining", func() C.uint32_t { return C.cv_show_machining(v.lib.t, v.handle, m) }, nil)
	runtime.KeepAlive(v)
	if err != nil {
		return nil, err
	}
	return &Machining{Item: item}, nil
}

// SeekMove jumps the timeline to the end of move `move` (0: the untouched stock; Info's
// Moves: the end). The stock gets there over the next draws, or at once on Heights.
func (m *Machining) SeekMove(move uint32) error {
	defer runtime.KeepAlive(m.view)
	return m.ok("cadaclysm_view_machining_seek", func(v *View) C.bool {
		return C.cv_machining_seek(v.lib.t, v.handle, C.uint32_t(m.id), C.uint32_t(move))
	})
}

// SetColourBy colours the stock: "height", "tool" or "deviation" (the last needs a part).
func (m *Machining) SetColourBy(mode string) error {
	modes := map[string]C.uint32_t{"height": C.CADACLYSM_VIEW_COLOUR_BY_HEIGHT, "tool": C.CADACLYSM_VIEW_COLOUR_BY_TOOL,
		"deviation": C.CADACLYSM_VIEW_COLOUR_BY_DEVIATION}
	c, ok := modes[mode]
	if !ok {
		return refused(fmt.Sprintf("mode '%s': one of height, tool, deviation", mode))
	}
	defer runtime.KeepAlive(m.view)
	return m.ok("cadaclysm_view_machining_colour_by", func(v *View) C.bool {
		return C.cv_machining_colour_by(v.lib.t, v.handle, C.uint32_t(m.id), c)
	})
}

// SetOverlays turns the toolpath and the tool on or off (both are on when shown).
func (m *Machining) SetOverlays(path, tool bool) error {
	defer runtime.KeepAlive(m.view)
	return m.ok("cadaclysm_view_machining_overlays", func(v *View) C.bool {
		return C.cv_machining_overlays(v.lib.t, v.handle, C.uint32_t(m.id), C.bool(path), C.bool(tool))
	})
}

// Info is the job's moves, the move done, the heights' grid and its cycle time.
func (m *Machining) Info() (MachiningInfo, error) {
	defer runtime.KeepAlive(m.view)
	out := (*C.CadaclysmViewMachiningInfo)(C.calloc(1, C.size_t(unsafe.Sizeof(C.CadaclysmViewMachiningInfo{}))))
	defer C.free(unsafe.Pointer(out))
	out.size = C.uint32_t(unsafe.Sizeof(*out))
	if err := m.ok("cadaclysm_view_machining_info", func(v *View) C.bool {
		return C.cv_machining_info(v.lib.t, v.handle, C.uint32_t(m.id), out)
	}); err != nil {
		return MachiningInfo{}, err
	}
	return MachiningInfo{Moves: uint32(out.moves), Move: uint32(out.move), Nx: uint32(out.nx), Ny: uint32(out.ny),
		Cell: float32(out.cell), Min: [2]float32{float32(out.min[0]), float32(out.min[1])}, CycleTime: float64(out.cycle_time)}, nil
}

// Heights is the stock's heights now, Nx x Ny floats, row y then x (z[j*Nx+i]), mm; it
// waits for the GPU.
func (m *Machining) Heights() ([]float32, error) {
	info, err := m.Info()
	if err != nil {
		return nil, err
	}
	cells := uint64(info.Nx) * uint64(info.Ny)
	if cells > uint64(math.MaxInt)/4 {
		return nil, refused(fmt.Sprintf("heights: %d x %d cells is too large", info.Nx, info.Ny))
	}
	defer runtime.KeepAlive(m.view)
	z := C.malloc((C.size_t(cells) + 1) * 4) // never NULL, even for an empty grid
	defer C.free(z)
	if err := m.ok("cadaclysm_view_machining_heights", func(v *View) C.bool {
		return C.cv_machining_heights(v.lib.t, v.handle, C.uint32_t(m.id), (*C.float)(z), C.size_t(cells))
	}); err != nil {
		return nil, err
	}
	out := make([]float32, cells)
	copy(out, unsafe.Slice((*float32)(z), cells))
	return out, nil
}

// ShowCurves shows rational cubics, sixteen floats each (four x, y, z, w control points);
// rgb a Colour, nil the default.
func (v *View) ShowCurves(beziers []float32, rgb Colour) (*Item, error) {
	if len(beziers)%16 != 0 {
		return nil, refused(fmt.Sprintf("show_curves takes four x, y, z, w control points (16 numbers) a curve, not %d", len(beziers)))
	}
	n, err := count(len(beziers)/16, "show_curves")
	if err != nil {
		return nil, err
	}
	c, err := v.paintFor("cadaclysm_view_show_curves", rgb, false)
	if err != nil {
		return nil, err
	}
	return v.add("cadaclysm_view_show_curves", func() C.uint32_t {
		return C.cv_show_curves(v.lib.t, v.handle, floats(beziers), n, c)
	}, nil)
}

// ShowProfiles draws profiles exact as their curves in their plane at z = 0: one item in
// rgb (nil: the curve colour).
func (v *View) ShowProfiles(profiles []Profile, rgb Colour) (*Item, error) {
	if len(profiles) == 0 {
		return nil, refused("show_profiles: no profiles")
	}
	var beziers []float64
	var segments, counts []uint32
	for _, p := range profiles {
		if isNilProfile(p) {
			return nil, refused("show_profiles: a profile, not nil")
		}
		b, err := p.ProfileBeziers()
		if err != nil {
			return nil, err
		}
		seg, err := p.ProfileBezierSegments()
		if err != nil {
			return nil, err
		}
		if len(seg)*16 != len(b) {
			return nil, refused(fmt.Sprintf("show_profiles: %d Bezier segment indices for %d Beziers", len(seg), len(b)/16))
		}
		beziers = append(beziers, b...)
		segments = append(segments, seg...)
		counts = append(counts, uint32(len(seg)))
	}
	n, err := count(len(segments), "show_profiles")
	if err != nil {
		return nil, err
	}
	c, err := v.paintFor("cadaclysm_view_show_profiles", rgb, false)
	if err != nil {
		return nil, err
	}
	b := doubles(beziers)
	return v.add("cadaclysm_view_show_profiles", func() C.uint32_t {
		return C.cv_show_profiles(v.lib.t, v.handle, b, n, uint32s(segments), uint32s(counts), C.uint32_t(len(counts)), c)
	}, nil)
}

// NurbsCurve is a NURBS curve ShowNurbs draws: a *blacksmith.NurbsCurve. Degree, ControlPoints
// (x, y, z), Weights (one a control point) and Knots (the full vector, control points +
// degree + 1 of them) are read when it is shown.
type NurbsCurve interface {
	Degree() (int, error)
	ControlPoints() ([][3]float64, error)
	Weights() ([]float64, error)
	Knots() ([]float64, error)
}

// isNilCurve is whether c is nil, or a nil pointer in the interface.
func isNilCurve(c NurbsCurve) bool {
	return c == nil || reflect.ValueOf(c).Kind() == reflect.Pointer && reflect.ValueOf(c).IsNil()
}

// ShowNurbs draws NURBS curves exact: one item in rgb (nil: the curve colour). A pick on it
// answers node (the curve's index in curves), segment (its Bezier piece) and t, the curve's
// parameter at the hit.
func (v *View) ShowNurbs(curves []NurbsCurve, rgb Colour) (*Item, error) {
	if len(curves) == 0 {
		return nil, refused("ShowNurbs: no curves")
	}
	var degrees, counts []uint32
	var controls, knots []float64
	for _, c := range curves {
		if isNilCurve(c) {
			return nil, refused("ShowNurbs takes NURBS curves")
		}
		degree, err := c.Degree()
		if err != nil {
			return nil, err
		}
		points, err := c.ControlPoints()
		if err != nil {
			return nil, err
		}
		weights, err := c.Weights()
		if err != nil {
			return nil, err
		}
		k, err := c.Knots()
		if err != nil {
			return nil, err
		}
		if degree < 0 || int64(degree) > math.MaxUint32 || len(weights) != len(points) {
			return nil, refused(fmt.Sprintf("ShowNurbs: degree %d with %d control points and %d weights", degree, len(points), len(weights)))
		}
		if len(k) != len(points)+degree+1 {
			return nil, refused(fmt.Sprintf("ShowNurbs: degree %d with %d control points needs %d knots, not %d", degree, len(points), len(points)+degree+1, len(k)))
		}
		degrees = append(degrees, uint32(degree))
		counts = append(counts, uint32(len(points)))
		for i, p := range points {
			controls = append(controls, p[0], p[1], p[2], weights[i])
		}
		knots = append(knots, k...)
	}
	n, err := count(len(curves), "ShowNurbs")
	if err != nil {
		return nil, err
	}
	col, err := v.paintFor("cadaclysm_view_show_nurbs", rgb, false)
	if err != nil {
		return nil, err
	}
	cp, kp := doubles(controls), doubles(knots)
	return v.add("cadaclysm_view_show_nurbs", func() C.uint32_t {
		return C.cv_show_nurbs(v.lib.t, v.handle, uint32s(degrees), uint32s(counts), n, cp, kp, col)
	}, nil)
}

// ShowImage shows an RGBA8 picture of width x height pixels (exactly width * height * 4
// bytes, rows from the top) on the quad corners: bottom-left, bottom-right, top-right,
// top-left.
func (v *View) ShowImage(corners [12]float32, rgba []byte, width, height uint32, opacity float32) (*Item, error) {
	need, err := pixelBytes(width, height, "show_image")
	if err != nil {
		return nil, err
	}
	if uint64(len(rgba)) != need {
		return nil, refused(fmt.Sprintf("show_image: %d x %d pixels need %d bytes (rgba), not %d", width, height, need, len(rgba)))
	}
	var pin runtime.Pinner
	defer pin.Unpin()
	raw := C.CadaclysmViewImage{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	for i, c := range corners {
		raw.corners[i] = C.float(c)
	}
	raw.rgba = &standInU8[0]
	if len(rgba) > 0 {
		pin.Pin(&rgba[0])
		raw.rgba = (*C.uint8_t)(unsafe.Pointer(&rgba[0]))
	}
	raw.width, raw.height, raw.opacity = C.uint32_t(width), C.uint32_t(height), C.float(opacity)
	return v.add("cadaclysm_view_show_image", func() C.uint32_t { return C.cv_show_image(v.lib.t, v.handle, &raw) }, nil)
}

// ---- overlays (1.24): a HUD over the whole window ------------------------------------

// Anchor is where an overlay hangs in the window (view ABI 1.24): a corner, the middle of an
// edge, or the centre -- the CADACLYSM_VIEW_ALIGN_* codes. An overlay's offset is measured
// inward from it: x away from the left edge for the left column and from the right edge for
// the right one (rightward for the middle column); y down from the top edge for the top row
// and up from the bottom edge for the bottom one (upward for the middle row). So
// (AnchorTopRight, 10, 10) is 10 pixels in from the right and from the top.
type Anchor uint32

const (
	AnchorTopLeft     Anchor = C.CADACLYSM_VIEW_ALIGN_TOP_LEFT
	AnchorTop         Anchor = C.CADACLYSM_VIEW_ALIGN_TOP
	AnchorTopRight    Anchor = C.CADACLYSM_VIEW_ALIGN_TOP_RIGHT
	AnchorLeft        Anchor = C.CADACLYSM_VIEW_ALIGN_LEFT
	AnchorCentre      Anchor = C.CADACLYSM_VIEW_ALIGN_CENTRE
	AnchorRight       Anchor = C.CADACLYSM_VIEW_ALIGN_RIGHT
	AnchorBottomLeft  Anchor = C.CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT
	AnchorBottom      Anchor = C.CADACLYSM_VIEW_ALIGN_BOTTOM
	AnchorBottomRight Anchor = C.CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT
)

// Profile is a 2D outline ShowOverlay draws: a *blacksmith.Profile. ProfileBeziers is its
// Beziers in its own xy (16 numbers a curve, its holes included), Colour its own colour.
type Profile interface {
	ProfileBeziers() ([]float64, error)
	ProfileBezierSegments() ([]uint32, error)
	Colour() ([3]float64, bool, error)
}

// isNilProfile is whether p is nil, or a nil pointer in the interface.
func isNilProfile(p Profile) bool {
	return p == nil || reflect.ValueOf(p).Kind() == reflect.Pointer && reflect.ValueOf(p).IsNil()
}

// OverlayStyle is how ShowOverlay draws a shape. A profile is a sketch, so it draws as its
// outline by default. Stroke: where set, its colour (a Colour), or "none" for no stroke; nil,
// the profile's own colour (Profile.Coloured), else white; StrokeWidth pixels wide (0: 1).
// Fill: only where set, its colour, or "none" for no fill -- a panel needs one. Fill only is
// a Fill and Stroke "none"; neither a fill nor a stroke is refused. Order: lower draws first,
// equal orders in show order (shapes, text and images share it). A nil *OverlayStyle is every
// default.
type OverlayStyle struct {
	Fill        Colour
	Stroke      Colour
	StrokeWidth float32
	Order       int32
}

// OverlayImageOptions is how ShowOverlayImage draws: DrawWidth x DrawHeight pixels (0: the
// image's own size), at Opacity (above 0, at most 1; 0: 1), in Order. A nil
// *OverlayImageOptions is every default.
type OverlayImageOptions struct {
	DrawWidth, DrawHeight float32
	Opacity               float32
	Order                 int32
}

// Overlay is an overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor
// of the window, drawn over everything, untouched by the camera. Every Item method works on
// it too (Remove, UserLayer, and SetText on text).
type Overlay struct {
	*Item
	anchor Anchor
}

// Anchor is the anchor it hangs from now.
func (o *Overlay) Anchor() Anchor { return o.anchor }

// MoveTo moves it to x, y pixels inward from its anchor (cadaclysm_view_move_overlay):
// cheap, for a HUD element that moves every frame.
func (o *Overlay) MoveTo(x, y float32) error { return o.MoveToAnchor(o.anchor, x, y) }

// MoveToAnchor hangs it from anchor instead, x, y pixels inward from it.
func (o *Overlay) MoveToAnchor(anchor Anchor, x, y float32) error {
	err := o.ok("cadaclysm_view_move_overlay", func(v *View) C.bool {
		return C.cv_move_overlay(v.lib.t, v.handle, C.uint32_t(o.id), C.uint32_t(anchor), C.float(x), C.float(y))
	})
	if err == nil {
		o.anchor = anchor
	}
	return err
}

// ShowOverlay shows a 2D shape over the window: shape in pixels (one profile unit a pixel,
// y up), its origin hung x, y pixels inward from anchor -- stroked, in its own colour or
// white, and its closed loops filled (holes cut, even-odd) only where style gives a fill
// (see OverlayStyle). Drawn after everything else, never moved by the
// camera, kept in place as the window resizes; a click on it picks it (Pick.Overlay) and
// nothing beneath.
func (v *View) ShowOverlay(shape Profile, anchor Anchor, x, y float32, style *OverlayStyle) (*Overlay, error) {
	return v.ShowOverlayProfiles([]Profile{shape}, anchor, x, y, style)
}

// ShowOverlayProfiles shows several profiles as one overlay -- a crosshair's two strokes, a
// frame's two loops: their fills together by the even-odd rule. The stroke falls back on the
// first coloured profile's colour.
func (v *View) ShowOverlayProfiles(shapes []Profile, anchor Anchor, x, y float32, style *OverlayStyle) (*Overlay, error) {
	if len(shapes) == 0 {
		return nil, refused("show_overlay: at least one profile")
	}
	var beziers []float32
	var own *[4]C.float
	for _, p := range shapes {
		if isNilProfile(p) {
			return nil, refused("show_overlay: a profile, not nil")
		}
		b, err := p.ProfileBeziers()
		if err != nil {
			return nil, err
		}
		for _, f := range b {
			beziers = append(beziers, float32(f))
		}
		if own == nil {
			rgb, has, err := p.Colour()
			if err != nil {
				return nil, err
			}
			if has {
				own = &[4]C.float{C.float(rgb[0]), C.float(rgb[1]), C.float(rgb[2]), 1}
			}
		}
	}
	return v.showOverlayCurves(beziers, own, anchor, x, y, style)
}

// ShowOverlayCurves shows rational cubic Beziers, sixteen floats each (x, y, z, w per
// control point, z not read: a profile's Beziers), in pixels, as one overlay: loops split
// where a curve does not start where the last ended, closed where one ends where it started.
func (v *View) ShowOverlayCurves(beziers []float32, anchor Anchor, x, y float32, style *OverlayStyle) (*Overlay, error) {
	return v.showOverlayCurves(beziers, nil, anchor, x, y, style)
}

func (v *View) showOverlayCurves(beziers []float32, own *[4]C.float, anchor Anchor, x, y float32, style *OverlayStyle) (*Overlay, error) {
	if len(beziers) == 0 || len(beziers)%16 != 0 {
		return nil, refused(fmt.Sprintf("show_overlay: 16 numbers a curve, at least one, not %d", len(beziers)))
	}
	n, err := count(len(beziers)/16, "show_overlay")
	if err != nil {
		return nil, err
	}
	if style == nil {
		style = &OverlayStyle{}
	}
	if err := v.refusal("cadaclysm_view_show_overlay"); err != nil {
		return nil, err
	}
	isNone := func(c Colour) bool {
		text, isText := c.(string)
		return isText && strings.EqualFold(strings.TrimSpace(text), "none")
	}
	var stroke, fill *[4]C.float
	switch {
	case isNone(style.Stroke):
	case style.Stroke != nil:
		if stroke, err = v.lib.paint(style.Stroke); err != nil {
			return nil, err
		}
	case own != nil:
		stroke = own
	default:
		stroke = &[4]C.float{1, 1, 1, 1}
	}
	if style.Fill != nil && !isNone(style.Fill) {
		if fill, err = v.lib.paint(style.Fill); err != nil {
			return nil, err
		}
	}
	if fill == nil && stroke == nil {
		return nil, refused("show_overlay: neither a fill nor a stroke")
	}
	var pin runtime.Pinner
	defer pin.Unpin()
	pin.Pin(&beziers[0])
	raw := C.CadaclysmViewOverlay{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.anchor = C.uint32_t(anchor)
	raw.beziers = (*C.float)(unsafe.Pointer(&beziers[0]))
	raw.curve_count = n
	raw.order = C.int32_t(style.Order)
	raw.offset[0], raw.offset[1] = C.float(x), C.float(y)
	if fill != nil {
		raw.has_fill = 1
		raw.fill_rgba = *fill
	}
	if stroke != nil {
		raw.has_stroke = 1
		raw.stroke_rgba = *stroke
	}
	raw.stroke_width = 1
	if style.StrokeWidth != 0 {
		raw.stroke_width = C.float(style.StrokeWidth)
	}
	item, err := v.add("cadaclysm_view_show_overlay", func() C.uint32_t { return C.cv_show_overlay(v.lib.t, v.handle, &raw) }, nil)
	if err != nil {
		return nil, err
	}
	return &Overlay{Item: item, anchor: anchor}, nil
}

// ShowOverlayText shows text over the window: its box hangs from anchor by the same point
// (its top-right corner for AnchorTopRight), x, y pixels inward -- the box's padding
// included where it has one. o as ShowText's, in pixels; its Mode, Align, Offset, OnTop,
// Right and Up are not read. SetText changes it cheaply (a frame counter).
func (v *View) ShowOverlayText(text string, anchor Anchor, x, y float32, o *TextOptions, order int32) (*Overlay, error) {
	if o == nil {
		o = &TextOptions{}
	}
	shown, err := textOf(text)
	if err != nil {
		return nil, err
	}
	defer C.free(unsafe.Pointer(shown))
	colour := o.Colour
	if colour == nil {
		colour = "white"
	}
	rgb, err := v.paintFor("cadaclysm_view_show_text", colour, true)
	if err != nil {
		return nil, err
	}
	box, err := v.lib.paint(o.Box)
	if err != nil {
		return nil, err
	}
	raw := C.CadaclysmViewText{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.text = shown
	raw.mode = C.CADACLYSM_VIEW_TEXT_SCREEN
	rgb3 := (*[4]C.float)(unsafe.Pointer(rgb))
	for k := 0; k < 3; k++ {
		raw.rgb[k] = rgb3[k]
	}
	raw.height = 12
	if o.Size != 0 {
		raw.height = C.float(o.Size)
	}
	raw.align = C.uint32_t(anchor)
	raw.offset[0], raw.offset[1] = C.float(x), C.float(y)
	if box != nil {
		raw.box_rgba = *box
	}
	raw.box_padding = 4
	if o.Padding != nil {
		raw.box_padding = C.float(*o.Padding)
	}
	raw.on_top = 1
	raw.font = C.uint32_t(o.Font)
	raw.order = C.int32_t(order)
	item, err := v.add("cadaclysm_view_show_text", func() C.uint32_t { return C.cv_show_text(v.lib.t, v.handle, &raw) }, nil)
	if err != nil {
		return nil, err
	}
	return &Overlay{Item: item, anchor: anchor}, nil
}

// ShowOverlayImage shows an image over the window: rgba (width x height x 4 bytes, rows from
// the top, straight alpha), its box hanging from anchor by the same point, x, y pixels
// inward, drawn as o says (nil: its own size, opaque, order 0).
func (v *View) ShowOverlayImage(rgba []byte, width, height uint32, anchor Anchor, x, y float32, o *OverlayImageOptions) (*Overlay, error) {
	if o == nil {
		o = &OverlayImageOptions{}
	}
	need, err := pixelBytes(width, height, "show_overlay_image")
	if err != nil {
		return nil, err
	}
	if uint64(len(rgba)) != need {
		return nil, refused(fmt.Sprintf("show_overlay_image: %d x %d pixels need %d bytes (w * h * 4), not %d", width, height, need, len(rgba)))
	}
	opacity := o.Opacity
	if opacity == 0 {
		opacity = 1
	}
	if !(opacity > 0) {
		return nil, refused(fmt.Sprintf("show_overlay_image: opacity %v: more than 0, at most 1 (0 is 1)", o.Opacity))
	}
	var pin runtime.Pinner
	defer pin.Unpin()
	raw := C.CadaclysmViewOverlayImage{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.anchor = C.uint32_t(anchor)
	raw.rgba = &standInU8[0]
	if len(rgba) > 0 {
		pin.Pin(&rgba[0])
		raw.rgba = (*C.uint8_t)(unsafe.Pointer(&rgba[0]))
	}
	raw.width, raw.height = C.uint32_t(width), C.uint32_t(height)
	raw.offset[0], raw.offset[1] = C.float(x), C.float(y)
	raw.extent[0], raw.extent[1] = C.float(o.DrawWidth), C.float(o.DrawHeight)
	raw.opacity = C.float(opacity)
	raw.order = C.int32_t(o.Order)
	item, err := v.add("cadaclysm_view_show_overlay_image", func() C.uint32_t { return C.cv_show_overlay_image(v.lib.t, v.handle, &raw) }, nil)
	if err != nil {
		return nil, err
	}
	return &Overlay{Item: item, anchor: anchor}, nil
}

// ColourScaleOptions is how ShowColourScale draws (view ABI 1.45): Ramp as FeMeshOptions'
// ("": "rainbow"); Title written over the bar ("": none); Labels values beside it, 2 to 64
// (0: 5, or a value at each step's end with Bands); Bar its width and height in pixels (0: 18
// by 200); TextSize the text's height in pixels (0: 12); Order as OverlayStyle's; Bands the bar
// drawn in that many even steps (up to 256), as a banded ShowFeMesh's (0: smooth). A nil
// *ColourScaleOptions is every default.
type ColourScaleOptions struct {
	Ramp     string
	Title    string
	Labels   uint32
	Bar      [2]float32
	TextSize float32
	Order    int32
	Bands    uint32
}

// ShowColourScale shows a colour scale over the window (view ABI 1.45, OCCT's AIS_ColorScale):
// o.Ramp's bar with valueRange[0] at its bottom and valueRange[1] at its top (a FeMesh's
// Range), values beside it and the title over it, white on a dark box hung x, y pixels inward
// from anchor. An *Overlay: moved and removed as one. The terminal and render view libraries
// refuse it.
func (v *View) ShowColourScale(valueRange [2]float32, anchor Anchor, x, y float32, o *ColourScaleOptions) (*Overlay, error) {
	if o == nil {
		o = &ColourScaleOptions{}
	}
	ramp, err := rampCode(o.Ramp, "show_colour_scale")
	if err != nil {
		return nil, err
	}
	raw := C.CadaclysmViewColourScale{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.ramp = ramp
	raw._range[0], raw._range[1] = C.float(valueRange[0]), C.float(valueRange[1])
	raw.anchor = C.uint32_t(anchor)
	raw.labels = C.uint32_t(o.Labels)
	raw.offset[0], raw.offset[1] = C.float(x), C.float(y)
	raw.bar[0], raw.bar[1] = C.float(o.Bar[0]), C.float(o.Bar[1])
	raw.text_height = C.float(o.TextSize)
	raw.order = C.int32_t(o.Order)
	raw.bands = C.uint32_t(o.Bands)
	if o.Title != "" {
		title, err := textOf(o.Title)
		if err != nil {
			return nil, err
		}
		defer C.free(unsafe.Pointer(title))
		raw.title = title
	}
	item, err := v.add("cadaclysm_view_show_colour_scale", func() C.uint32_t { return C.cv_show_colour_scale(v.lib.t, v.handle, &raw) }, nil)
	if err != nil {
		return nil, err
	}
	return &Overlay{Item: item, anchor: anchor}, nil
}

// CubeFace is a face of the view cube (CADACLYSM_VIEW_CUBE_*, view ABI 1.45): what a Pick over
// the cube answers in Face, and what AimCubeFace takes.
type CubeFace uint32

// The view cube's faces.
const (
	CubeTop    CubeFace = C.CADACLYSM_VIEW_CUBE_TOP
	CubeBottom CubeFace = C.CADACLYSM_VIEW_CUBE_BOTTOM
	CubeFront  CubeFace = C.CADACLYSM_VIEW_CUBE_FRONT
	CubeBack   CubeFace = C.CADACLYSM_VIEW_CUBE_BACK
	CubeRight  CubeFace = C.CADACLYSM_VIEW_CUBE_RIGHT
	CubeLeft   CubeFace = C.CADACLYSM_VIEW_CUBE_LEFT
)

var cubeFaceNames = []string{"top", "bottom", "front", "back", "right", "left"}

// CubeFaceNamed is the face called name: "top", "bottom", "front", "back", "right" or "left".
func CubeFaceNamed(name string) (CubeFace, error) {
	for k, n := range cubeFaceNames {
		if n == name {
			return CubeFace(k + 1), nil
		}
	}
	return 0, refused(fmt.Sprintf("aim_cube_face: face %q: one of %s", name, strings.Join(cubeFaceNames, ", ")))
}

// OrientationOptions is how ShowViewCube and ShowTrihedron draw (view ABI 1.45): Side the
// square's side in pixels, at most 1024 (0: 96 for the cube, 80 for the axes); Order as
// OverlayStyle's. A nil *OrientationOptions is every default.
type OrientationOptions struct {
	Side  float32
	Order int32
}

func (v *View) showOrientation(call string, anchor Anchor, x, y float32, o *OrientationOptions,
	show func(*C.CadaclysmViewOrientation) C.uint32_t) (*Overlay, error) {
	if o == nil {
		o = &OrientationOptions{}
	}
	raw := C.CadaclysmViewOrientation{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.anchor = C.uint32_t(anchor)
	raw.offset[0], raw.offset[1] = C.float(x), C.float(y)
	raw.side = C.float(o.Side)
	raw.order = C.int32_t(o.Order)
	item, err := v.add(call, func() C.uint32_t { return show(&raw) }, nil)
	if err != nil {
		return nil, err
	}
	return &Overlay{Item: item, anchor: anchor}, nil
}

// ShowViewCube shows a view cube over the window (view ABI 1.45, OCCT's AIS_ViewCube): a cube
// in the world's axes, each face named, turning with the camera, o.Side pixels square hung x, y
// pixels inward from anchor. A Pick over one of its faces answers the cube's id with Overlay
// true and Face the face (a CubeFace; pass it to AimCubeFace); beside its faces a pick goes
// through. An *Overlay: moved and removed as one. The terminal and render view libraries
// refuse it.
func (v *View) ShowViewCube(anchor Anchor, x, y float32, o *OrientationOptions) (*Overlay, error) {
	return v.showOrientation("cadaclysm_view_show_view_cube", anchor, x, y, o, func(raw *C.CadaclysmViewOrientation) C.uint32_t {
		return C.cv_show_view_cube(v.lib.t, v.handle, raw)
	})
}

// ShowTrihedron shows the world's axes over the window (view ABI 1.45, OCCT's AIS_Trihedron as a
// corner widget): X red, Y green, Z blue, turning with the camera, o.Side pixels square hung x,
// y pixels inward from anchor. A pick goes through it. An *Overlay. The terminal and render view
// libraries refuse it.
func (v *View) ShowTrihedron(anchor Anchor, x, y float32, o *OrientationOptions) (*Overlay, error) {
	return v.showOrientation("cadaclysm_view_show_trihedron", anchor, x, y, o, func(raw *C.CadaclysmViewOrientation) C.uint32_t {
		return C.cv_show_trihedron(v.lib.t, v.handle, raw)
	})
}

// AimCubeFace turns viewport 0's camera to look square into view cube face face (view ABI
// 1.45): a CubeFace (CubeFaceNamed for one by name) or the number a pick over the cube
// answered, as CubeFace(pick.Face). A number past the six or a camera that cannot be aimed (a
// fixed one) is the library's refusal.
func (v *View) AimCubeFace(face CubeFace) error {
	return v.ok("cadaclysm_view_aim_cube_face", func() C.bool { return C.cv_aim_cube_face(v.lib.t, v.handle, C.uint32_t(face)) })
}

// RampColour is the colour (three floats in 0..1) value takes on ramp ("rainbow", "viridis",
// "grey", "cool-warm"; "": "rainbow") from low, the ramp's start, to high, its end -- what
// ShowFeMesh paints a node of that value (view ABI 1.45) -- through the library in use
// (Current); no view needed. Past the range clamped, a NaN grey, low == high the ramp's middle;
// a range not finite or reversed is the library's refusal.
func RampColour(value, low, high float32, ramp string) ([3]float32, error) {
	code, err := rampCode(ramp, "ramp_colour")
	if err != nil {
		return [3]float32{}, err
	}
	l, err := Current()
	if err != nil {
		return [3]float32{}, err
	}
	var rgb [3]C.float
	if !C.cv_ramp_colour(l.t, code, C.float(low), C.float(high), C.float(value), &rgb[0]) {
		return [3]float32{}, refused(C.GoString(C.cvl_error(l.t)))
	}
	return [3]float32{float32(rgb[0]), float32(rgb[1]), float32(rgb[2])}, nil
}

// ---- text ----------------------------------------------------------------------------

// TextOptions is ShowText's keywords, as Python's show_text. A nil *TextOptions, or a zero
// TextOptions{}, is every default: a white 12-pixel label, its bottom-left corner on the
// point, no box, padding 4, hidden where its point is, the bundled font. Go's zero values
// stand for the defaults where Python's defaults are not zero: an empty Mode is "label", an
// empty Align "bottom-left", a zero Size 12, a nil Colour "white", a nil Padding 4. Any
// other value reaches the library as given, which refuses a Size that is not finite and
// positive (a negative one, NaN) with its reason. DefaultTextOptions spells the defaults out.
type TextOptions struct {
	// Mode is "label" (a screen label: Size is its height in pixels, always facing the
	// viewer) or "world" (a quad in the scene: Size is its height in model units, laid along
	// Right and Up, turning and shrinking with the camera). "": "label".
	Mode string
	// Size is one line's height: pixels for a label, model units for world text. 0: 12.
	Size float32
	// Colour is the glyphs' colour (a Colour; the alpha is not drawn). nil: "white".
	Colour Colour
	// Align is which corner or edge of the text sits on the point: top-left, top, top-right,
	// left, centre (or center), right, bottom-left, bottom, bottom-right. "": "bottom-left".
	Align string
	// Offset nudges a label by pixels, right and up.
	Offset [2]float32
	// Box is a label's backing rectangle (a Colour: text or three numbers alpha 1, four as
	// given); nil: none.
	Box Colour
	// Padding is the pixels between a label and its box's edge; nil: 4.
	Padding *float32
	// OnTop draws a label even where its point is hidden.
	OnTop bool
	// Font is a LoadFont id; 0 the bundled font.
	Font uint32
	// Right and Up lay world text out: the baseline's direction and the glyphs' up (made
	// perpendicular to Right); nil: x and y.
	Right, Up *[3]float32
}

// DefaultTextOptions is ShowText's defaults spelled out (what a nil *TextOptions means).
func DefaultTextOptions() *TextOptions {
	padding := float32(4)
	return &TextOptions{Mode: "label", Size: 12, Colour: "white", Align: "bottom-left", Padding: &padding}
}

var textModes = []struct {
	name  string
	value C.uint32_t
}{{"label", C.CADACLYSM_VIEW_TEXT_LABEL}, {"world", C.CADACLYSM_VIEW_TEXT_WORLD}}

var textAligns = []struct {
	name  string
	value C.uint32_t
}{
	{"top-left", C.CADACLYSM_VIEW_ALIGN_TOP_LEFT}, {"top", C.CADACLYSM_VIEW_ALIGN_TOP},
	{"top-right", C.CADACLYSM_VIEW_ALIGN_TOP_RIGHT}, {"left", C.CADACLYSM_VIEW_ALIGN_LEFT},
	{"centre", C.CADACLYSM_VIEW_ALIGN_CENTRE}, {"center", C.CADACLYSM_VIEW_ALIGN_CENTRE},
	{"right", C.CADACLYSM_VIEW_ALIGN_RIGHT}, {"bottom-left", C.CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT},
	{"bottom", C.CADACLYSM_VIEW_ALIGN_BOTTOM}, {"bottom-right", C.CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT},
}

// pyRepr is s as Python's repr writes a str in a message: in single quotes (double where it
// holds a single quote and no double one), backslash, the quote, \n, \r and \t escaped, any
// other control character as \xNN.
func pyRepr(s string) string {
	q := byte('\'')
	if strings.IndexByte(s, '\'') >= 0 && strings.IndexByte(s, '"') < 0 {
		q = '"'
	}
	var b strings.Builder
	b.WriteByte(q)
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c == '\\' || c == q:
			b.WriteByte('\\')
			b.WriteByte(c)
		case c == '\n':
			b.WriteString(`\n`)
		case c == '\r':
			b.WriteString(`\r`)
		case c == '\t':
			b.WriteString(`\t`)
		case c < 0x20 || c == 0x7f:
			fmt.Fprintf(&b, `\x%02x`, c)
		default:
			b.WriteByte(c)
		}
	}
	b.WriteByte(q)
	return b.String()
}

// named is value's number in table, or Python's "<what> '<value>': one of ..." refusal.
func named(table []struct {
	name  string
	value C.uint32_t
}, value, what string) (C.uint32_t, error) {
	names := make([]string, len(table))
	for k, e := range table {
		if e.name == value {
			return e.value, nil
		}
		names[k] = e.name
	}
	return 0, refused(what + " " + pyRepr(value) + ": one of " + strings.Join(names, ", "))
}

// textOf is text as the C string ShowText and SetText pass, freed by the caller: a NUL
// would end it there, silently -- refused instead, in Python's words.
func textOf(text string) (*C.char, error) {
	if strings.IndexByte(text, 0) >= 0 {
		return nil, refused("text " + pyRepr(text) + ": a NUL character cannot be shown (the C string ends there)")
	}
	return C.CString(text), nil
}

// ShowText shows text at the point at: a label or world text, as o says (nil: every
// default, see TextOptions). Item.SetText changes the string later. Refused: an unknown
// Mode or Align, a NUL in text, colour text the library refuses, and what the library
// refuses (a Size not finite and positive, world Right and Up parallel, an unknown font),
// with its reason.
func (v *View) ShowText(text string, at [3]float32, o *TextOptions) (*Item, error) {
	if o == nil {
		o = &TextOptions{}
	}
	modeName, alignName := o.Mode, o.Align
	if modeName == "" {
		modeName = "label"
	}
	if alignName == "" {
		alignName = "bottom-left"
	}
	mode, err := named(textModes, modeName, "mode")
	if err != nil {
		return nil, err
	}
	align, err := named(textAligns, alignName, "align")
	if err != nil {
		return nil, err
	}
	shown, err := textOf(text)
	if err != nil {
		return nil, err
	}
	defer C.free(unsafe.Pointer(shown))
	colour := o.Colour
	if colour == nil {
		colour = "white"
	}
	rgb, err := v.paintFor("cadaclysm_view_show_text", colour, true)
	if err != nil {
		return nil, err
	}
	box, err := v.lib.paint(o.Box)
	if err != nil {
		return nil, err
	}
	raw := C.CadaclysmViewText{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.text = shown
	raw.mode = mode
	rgb3 := (*[4]C.float)(unsafe.Pointer(rgb))
	for k := 0; k < 3; k++ {
		raw.at[k] = C.float(at[k])
		if o.Right != nil {
			raw.right[k] = C.float(o.Right[k])
		}
		if o.Up != nil {
			raw.up[k] = C.float(o.Up[k])
		}
		raw.rgb[k] = rgb3[k]
	}
	raw.height = 12
	if o.Size != 0 {
		raw.height = C.float(o.Size)
	}
	raw.align = align
	raw.offset[0], raw.offset[1] = C.float(o.Offset[0]), C.float(o.Offset[1])
	if box != nil {
		raw.box_rgba = *box
	}
	raw.box_padding = 4
	if o.Padding != nil {
		raw.box_padding = C.float(*o.Padding)
	}
	if o.OnTop {
		raw.on_top = 1
	}
	raw.font = C.uint32_t(o.Font)
	return v.add("cadaclysm_view_show_text", func() C.uint32_t { return C.cv_show_text(v.lib.t, v.handle, &raw) }, nil)
}

// SetText replaces a text item's string, nothing else changed. Refused: a NUL in text, and
// an item that is not text (the library's reason).
func (i *Item) SetText(text string) error {
	shown, err := textOf(text)
	if err != nil {
		return err
	}
	defer C.free(unsafe.Pointer(shown))
	return i.ok("cadaclysm_view_set_text", func(v *View) C.bool {
		return C.cv_set_text(v.lib.t, v.handle, C.uint32_t(i.id), shown)
	})
}

// LoadFont loads a font for every view of the library in use (Current) from TTF or OTF
// bytes, copied in; its id for TextOptions.Font. 0 is the bundled font and needs no
// loading. Bytes that are no font are refused with the library's reason.
func LoadFont(font []byte) (uint32, error) {
	l, err := Current()
	if err != nil {
		return 0, err
	}
	bytes := &standInU8[0]
	if len(font) > 0 {
		var pin runtime.Pinner
		defer pin.Unpin()
		pin.Pin(&font[0])
		bytes = (*C.uint8_t)(unsafe.Pointer(&font[0]))
	}
	id := C.cv_load_font(l.t, bytes, C.size_t(len(font)))
	if id == 0 {
		return 0, refused(C.GoString(C.cvl_error(l.t)))
	}
	return uint32(id), nil
}

// LoadFontFile is LoadFont of the file at path; a file that cannot be read is refused
// naming it: "<path>: the font could not be read (<why>)".
func LoadFontFile(path string) (uint32, error) {
	font, err := os.ReadFile(path)
	if err != nil {
		why := err.Error()
		var pe *os.PathError
		if errors.As(err, &pe) {
			why = pe.Err.Error()
		}
		return 0, &Error{Message: path + ": the font could not be read (" + why + ")", err: err}
	}
	return LoadFont(font)
}

// ID is the item's id, as Pick reports it.
func (i *Item) ID() uint32 { return i.id }

func (i *Item) ok(call string, f func(v *View) C.bool) error {
	v := i.view
	return v.ok(call, func() C.bool { return f(v) })
}

// Remove takes the item out of the view and lets go of what it showed.
func (i *Item) Remove() error {
	err := i.ok("cadaclysm_view_remove", func(v *View) C.bool { return C.cv_remove(v.lib.t, v.handle, C.uint32_t(i.id)) })
	if err == nil {
		i.view.forget(i.id)
	}
	return err
}

// SetColour paints the whole item: numbers or text (a Colour; not nil).
func (i *Item) SetColour(rgb Colour) error {
	c, err := i.view.paintFor("cadaclysm_view_set_colour", rgb, true)
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_colour", func(v *View) C.bool {
		return C.cv_set_colour(v.lib.t, v.handle, C.uint32_t(i.id), c)
	})
}

// SetPlacement is a column-major 4x4, kept across uploads; nil takes it back.
func (i *Item) SetPlacement(m *[16]float64) error {
	return i.ok("cadaclysm_view_set_placement", func(v *View) C.bool {
		var p *C.double
		if m != nil {
			p = (*C.double)(unsafe.Pointer(&m[0]))
		}
		return C.cv_set_placement(v.lib.t, v.handle, C.uint32_t(i.id), p)
	})
}

// SetFaceColours paints faces (the item's pick numbering), one colour each (the alpha is not
// drawn): rgba is a [][4]float32, a [][3]float32, a []string of colour text or a []Colour,
// as long as faces; both empty (or nil): every face its own colour again.
func (i *Item) SetFaceColours(faces []uint32, rgba any) error {
	var list []Colour
	switch x := rgba.(type) {
	case nil:
	case [][4]float32:
		for _, c := range x {
			list = append(list, c)
		}
	case [][3]float32:
		for _, c := range x {
			list = append(list, c)
		}
	case []string:
		for _, c := range x {
			list = append(list, c)
		}
	case []Colour:
		list = x
	default:
		return refused(fmt.Sprintf("face_colours: a [][4]float32, [][3]float32, []string or []view.Colour, not a %T", rgba))
	}
	if len(faces) != len(list) {
		return refused(fmt.Sprintf("%d numbers (rgba, 4 a face), not %d", 4*uint64(len(faces)), 4*uint64(len(list))))
	}
	n, err := count(len(faces), "face_colours")
	if err != nil {
		return err
	}
	if err := i.view.refusal("cadaclysm_view_set_face_colours"); err != nil {
		return err
	}
	flat := make([]C.float, 0, 4*len(list))
	for _, c := range list {
		p, err := i.view.lib.paint(c)
		if err != nil {
			return err
		}
		if p == nil {
			return refused("face_colours: nil is no colour (numbers or text)")
		}
		flat = append(flat, p[:]...)
	}
	colours := &standInF32[0]
	if len(flat) > 0 {
		colours = &flat[0]
	}
	return i.ok("cadaclysm_view_set_face_colours", func(v *View) C.bool {
		return C.cv_set_face_colours(v.lib.t, v.handle, C.uint32_t(i.id), uint32s(faces), colours, n)
	})
}

// Frame fits the camera to this item.
func (i *Item) Frame() error {
	return i.ok("cadaclysm_view_frame", func(v *View) C.bool { return C.cv_frame(v.lib.t, v.handle, C.uint32_t(i.id)) })
}

// SetXray draws the item's triangles through whatever is in front of them.
func (i *Item) SetXray(on bool) error {
	return i.ok("cadaclysm_view_set_xray", func(v *View) C.bool {
		return C.cv_set_xray(v.lib.t, v.handle, C.uint32_t(i.id), C.bool(on))
	})
}

// SetOccluded sets how the item's lines and points draw where a surface hides them: "off"
// (not drawn, the default), "solid" (drawn through) or "dashed" (dashed and dimmed).
func (i *Item) SetOccluded(mode string) error {
	m, ok := map[string]C.uint32_t{"off": C.CADACLYSM_VIEW_OCCLUDED_OFF, "solid": C.CADACLYSM_VIEW_OCCLUDED_SOLID, "dashed": C.CADACLYSM_VIEW_OCCLUDED_DASHED}[mode]
	if !ok {
		return fmt.Errorf("occluded: %q is not \"off\", \"solid\" or \"dashed\"", mode)
	}
	return i.ok("cadaclysm_view_set_occluded", func(v *View) C.bool {
		return C.cv_set_occluded(v.lib.t, v.handle, C.uint32_t(i.id), m)
	})
}

var pointShapes = []string{"disc", "ring", "square", "diamond"}
var pointStates = []string{"normal", "hover", "selected", "first"}

// The numbers sent for each name: the header's own constants, so the tables cannot drift from it.
var pointShapeCodes = [4]C.uint32_t{C.CADACLYSM_VIEW_POINT_DISC, C.CADACLYSM_VIEW_POINT_RING, C.CADACLYSM_VIEW_POINT_SQUARE, C.CADACLYSM_VIEW_POINT_DIAMOND}
var pointStateCodes = [4]C.uint8_t{C.CADACLYSM_VIEW_POINT_STATE_NORMAL, C.CADACLYSM_VIEW_POINT_STATE_HOVER, C.CADACLYSM_VIEW_POINT_STATE_SELECTED, C.CADACLYSM_VIEW_POINT_STATE_FIRST}

// SetLineStyle draws the item's lines in its own dash (view ABI 1.28): dash points on, gap
// off; 0 is solid.
func (i *Item) SetLineStyle(dash, gap float32) error {
	return i.ok("cadaclysm_view_set_line_style", func(v *View) C.bool {
		return C.cv_set_line_style(v.lib.t, v.handle, C.uint32_t(i.id), C.float(dash), C.float(gap))
	})
}

// SetLineWidth draws a lines or curves item's lines width points wide (view ABI 1.42), scaled
// like a point's size; 0 is the default, 1, at most 64. Wider than a point, a lines item's
// segments are round-capped, and a pick reaches the whole width. A negative, NaN or infinite
// width, one past 64, or an item of another kind is refused in the library's words.
func (i *Item) SetLineWidth(width float32) error {
	return i.ok("cadaclysm_view_set_line_width", func(v *View) C.bool {
		return C.cv_set_line_width(v.lib.t, v.handle, C.uint32_t(i.id), C.float(width))
	})
}

// SetPointStyle sets a points item's marker (view ABI 1.28): "disc", "ring", "square" or
// "diamond", filled or hollow.
func (i *Item) SetPointStyle(shape string, hollow bool) error {
	s := slices.Index(pointShapes, shape)
	if s < 0 {
		return fmt.Errorf("point style: '%s' is not 'disc', 'ring', 'square' or 'diamond'", shape)
	}
	return i.ok("cadaclysm_view_set_point_style", func(v *View) C.bool {
		return C.cv_set_point_style(v.lib.t, v.handle, C.uint32_t(i.id), pointShapeCodes[s], C.bool(hollow))
	})
}

// SetPointStates sets one state a point (view ABI 1.28): "normal", "hover", "selected" or "first".
func (i *Item) SetPointStates(states []string) error {
	codes := make([]C.uint8_t, len(states)+1)
	for k, s := range states {
		c := slices.Index(pointStates, s)
		if c < 0 {
			return fmt.Errorf("point states: '%s' is not 'normal', 'hover', 'selected' or 'first'", s)
		}
		codes[k] = pointStateCodes[c]
	}
	return i.ok("cadaclysm_view_set_point_states", func(v *View) C.bool {
		return C.cv_set_point_states(v.lib.t, v.handle, C.uint32_t(i.id), &codes[0], C.size_t(len(states)))
	})
}

// SetLines replaces a lines item's segments in place (view ABI 1.29), six floats (two points)
// each; empty empties it. Refused (the library's message) for any other kind of item.
func (i *Item) SetLines(segments []float32) error {
	if len(segments)%6 != 0 {
		return refused(fmt.Sprintf("set_lines takes six numbers a segment, not %d", len(segments)))
	}
	return i.ok("cadaclysm_view_set_lines", func(v *View) C.bool {
		return C.cv_set_lines(v.lib.t, v.handle, C.uint32_t(i.id), floats(segments), C.size_t(len(segments)/6))
	})
}

// SetSnapPoints gives the item points a SnapPoint snap lands on (view ABI 1.30): three numbers
// each, in the coordinates the item was shown in, moving with its node 0, each answering label
// (at most 31 bytes of UTF-8). Go strings cannot be nil, so an empty label goes to the library
// as NULL; the library answers "point" for NULL and empty alike, so every language agrees (D15).
// No points clear them (NULL, count 0); they also go with the item's removal. A count not a
// multiple of three and a label holding a NUL are refused before the call; the library
// refuses text, glyph, image and machining items, a label past 31 bytes and a value that is
// not finite, in its own words. The terminal library refuses it.
func (i *Item) SetSnapPoints(xyz []float64, label string) error {
	if len(xyz)%3 != 0 {
		return refused(fmt.Sprintf("set_snap_points takes three numbers a point, not %d", len(xyz)))
	}
	if strings.ContainsRune(label, 0) {
		return refused("snap point label " + pyRepr(label) + ": a NUL character cannot be shown (the C string ends there)")
	}
	points := make([]float32, len(xyz))
	for k, x := range xyz {
		points[k] = float32(x)
	}
	var p *C.float
	if len(points) > 0 {
		p = (*C.float)(unsafe.Pointer(&points[0]))
	}
	var cs *C.char
	if label != "" {
		cs = C.CString(label)
		defer C.free(unsafe.Pointer(cs))
	}
	return i.ok("cadaclysm_view_set_snap_points", func(v *View) C.bool {
		return C.cv_set_snap_points(v.lib.t, v.handle, C.uint32_t(i.id), p, C.size_t(len(points)/3), cs)
	})
}

// SetCurves replaces a curves item's rational cubics in place (view ABI 1.29), sixteen floats
// (four x, y, z, w control points) each.
func (i *Item) SetCurves(beziers []float32) error {
	if len(beziers)%16 != 0 {
		return refused(fmt.Sprintf("set_curves takes four x, y, z, w control points (16 numbers) a curve, not %d", len(beziers)))
	}
	return i.ok("cadaclysm_view_set_curves", func(v *View) C.bool {
		return C.cv_set_curves(v.lib.t, v.handle, C.uint32_t(i.id), floats(beziers), C.size_t(len(beziers)/16))
	})
}

// SetPoints replaces a points item's positions in place (view ABI 1.29), three floats each;
// the point states stay, by index.
func (i *Item) SetPoints(positions []float32) error {
	if len(positions)%3 != 0 {
		return refused(fmt.Sprintf("set_points takes three numbers a point, not %d", len(positions)))
	}
	return i.ok("cadaclysm_view_set_points", func(v *View) C.bool {
		return C.cv_set_points(v.lib.t, v.handle, C.uint32_t(i.id), floats(positions), C.size_t(len(positions)/3))
	})
}

// SetMeshPositions moves a mesh item's vertices in place (view ABI 1.29): the same count,
// three floats each. normals nil: recomputed; otherwise three floats a vertex too.
func (i *Item) SetMeshPositions(positions, normals []float32) error {
	if len(positions)%3 != 0 {
		return refused(fmt.Sprintf("set_mesh_positions takes three numbers a vertex, not %d", len(positions)))
	}
	var nrm *C.float
	if normals != nil {
		if len(normals) != len(positions) {
			return refused(fmt.Sprintf("set_mesh_positions has %d positions but %d normals", len(positions)/3, len(normals)/3))
		}
		nrm = floats(normals)
	}
	return i.ok("cadaclysm_view_set_mesh_positions", func(v *View) C.bool {
		return C.cv_set_mesh_positions(v.lib.t, v.handle, C.uint32_t(i.id), floats(positions), nrm, C.size_t(len(positions)/3))
	})
}

// SetOnTop draws the item after every other, depth testing off (view ABI 1.28); it is picked
// ahead of what is under it. Refused (the library's message) for overlays, text, images,
// exact-surface and show_curves items.
func (i *Item) SetOnTop(on bool) error {
	return i.ok("cadaclysm_view_set_on_top", func(v *View) C.bool {
		return C.cv_set_on_top(v.lib.t, v.handle, C.uint32_t(i.id), C.bool(on))
	})
}

// SetFinish sets the item's finish: "gloss" (an item shows with this until it is set) -- under
// the showroom lighting a clear coat mirroring the room, silver at a grazing angle -- "satin"
// (a weaker, blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads the
// scene again, as a show does: set it as each item is shown rather than over a finished
// scene item by item.
func (i *Item) SetFinish(finish string) error {
	f, ok := map[string]C.uint32_t{"gloss": C.CADACLYSM_VIEW_FINISH_GLOSS, "satin": C.CADACLYSM_VIEW_FINISH_SATIN, "matte": C.CADACLYSM_VIEW_FINISH_MATTE}[finish]
	if !ok {
		return fmt.Errorf("finish: %q is not \"gloss\", \"satin\" or \"matte\"", finish)
	}
	return i.ok("cadaclysm_view_set_finish", func(v *View) C.bool {
		return C.cv_set_finish(v.lib.t, v.handle, C.uint32_t(i.id), f)
	})
}

// SetLook shades the item in a material -- "default" (also ""), "plastic", "metal", "matte",
// "paint", "brushed" or "glass" -- at opacity 0..1 (1 opaque) (view ABI 1.40): any shaded
// item, a mesh, a scene, a solid or an instanced item. The opacity scales the alphas the item
// was shown with. Uploads again, as a show does. An unknown material is refused before C; the
// library refuses an item that is not shaded (an overlay, an image, a text, points), an
// opacity outside 0..1, and the render view library all but the default material, opaque.
func (i *Item) SetLook(material string, opacity float32) error {
	m, err := materialCode(material)
	if err != nil {
		return err
	}
	return i.setLook(m, opacity)
}

func (i *Item) setLook(material C.uint32_t, opacity float32) error {
	return i.ok("cadaclysm_view_set_look", func(v *View) C.bool {
		return C.cv_set_look(v.lib.t, v.handle, C.uint32_t(i.id), material, C.float(opacity))
	})
}

// SetMaterial draws the item through a compiled (shadewire) material (view ABI 1.41), in place
// of its own colour and finish: wgsl and reflection as shadewire writes them for the WGSL
// target, values its uniforms by name (a colour3 three numbers, a float one; nil for none),
// then each of textures (the reflection's file for it, or its index as "0", to an encoded PNG,
// JPEG, WebP or KTX2; nil for none) given in its own SetMaterialTexture, in name order; until
// then they sample white. wgsl "" draws the item as before. The library refuses a reflection or
// a value that does not fit, a contract version it does not read, and (the terminal and render
// view libraries) every material, in its own words.
func (i *Item) SetMaterial(wgsl, reflection string, values map[string][]float32, textures map[string][]byte) error {
	if wgsl == "" {
		return i.ok("cadaclysm_view_set_material", func(v *View) C.bool {
			return C.cv_set_material(v.lib.t, v.handle, C.uint32_t(i.id), nil, nil, nil)
		})
	}
	if strings.ContainsRune(wgsl, 0) || strings.ContainsRune(reflection, 0) {
		return &Error{Message: "material: a NUL character cannot be passed (the C string ends there)"}
	}
	var cvalues *C.char
	if len(values) > 0 {
		for name, numbers := range values {
			for _, x := range numbers {
				if math.IsNaN(float64(x)) || math.IsInf(float64(x), 0) {
					return &Error{Message: fmt.Sprintf("material value %q: not a finite number", name)}
				}
			}
		}
		text, err := json.Marshal(values)
		if err != nil {
			return &Error{Message: "material values: " + err.Error(), err: err}
		}
		cvalues = C.CString(string(text))
		defer C.free(unsafe.Pointer(cvalues))
	}
	cw, cr := C.CString(wgsl), C.CString(reflection)
	defer C.free(unsafe.Pointer(cw))
	defer C.free(unsafe.Pointer(cr))
	if err := i.ok("cadaclysm_view_set_material", func(v *View) C.bool {
		return C.cv_set_material(v.lib.t, v.handle, C.uint32_t(i.id), cw, cr, cvalues)
	}); err != nil {
		return err
	}
	names := make([]string, 0, len(textures))
	for name := range textures {
		names = append(names, name)
	}
	slices.Sort(names)
	for _, name := range names {
		if err := i.SetMaterialTexture(name, textures[name]); err != nil {
			return err
		}
	}
	return nil
}

// SetMaterialValue sets one uniform of the item's material (view ABI 1.41): a float one number,
// a colour3 three -- the pipeline kept, only its block written, what a slider drives. The
// library refuses an item with no material and a name the material has not (naming those it
// has).
func (i *Item) SetMaterialValue(name string, value []float32) error {
	if strings.ContainsRune(name, 0) {
		return &Error{Message: fmt.Sprintf("material value %q: a NUL character cannot be passed", name)}
	}
	cn := C.CString(name)
	defer C.free(unsafe.Pointer(cn))
	defer runtime.KeepAlive(value)
	return i.ok("cadaclysm_view_set_material_value", func(v *View) C.bool {
		return C.cv_set_material_value(v.lib.t, v.handle, C.uint32_t(i.id), cn, floats(value), C.uint32_t(len(value)))
	})
}

// SetMaterialTexture gives one texture of the item's material an encoded image (PNG, JPEG, WebP
// or KTX2) (view ABI 1.41), by the reflection's file for it or its index as "0", replacing one
// given before.
func (i *Item) SetMaterialTexture(name string, image []byte) error {
	if strings.ContainsRune(name, 0) {
		return &Error{Message: fmt.Sprintf("material texture %q: a NUL character cannot be passed", name)}
	}
	cn := C.CString(name)
	defer C.free(unsafe.Pointer(cn))
	bytes := &standInU8[0]
	if len(image) > 0 {
		bytes = (*C.uint8_t)(unsafe.Pointer(&image[0]))
	}
	defer runtime.KeepAlive(image)
	return i.ok("cadaclysm_view_set_material_texture", func(v *View) C.bool {
		return C.cv_set_material_texture(v.lib.t, v.handle, C.uint32_t(i.id), cn, bytes, C.size_t(len(image)))
	})
}

// SetInstances replaces an instanced item's placements and colours (view ABI 1.40), as
// ShowInstances takes them: the mesh is kept, only the instances written. The library refuses
// an item that is not instanced and a placement that does not fit.
func (i *Item) SetInstances(placements [][16]float64, colours []Colour) error {
	p, n, c, err := i.view.instances("cadaclysm_view_set_instances", placements, colours)
	if err != nil {
		return err
	}
	defer runtime.KeepAlive(placements)
	return i.ok("cadaclysm_view_set_instances", func(v *View) C.bool {
		return C.cv_set_instances(v.lib.t, v.handle, C.uint32_t(i.id), p, n, c)
	})
}

// InstanceCount is how many instances the item draws (view ABI 1.40), and false where it is
// not an instanced item (or not shown).
func (i *Item) InstanceCount() (int, bool, error) {
	v := i.view
	if err := v.refusal("cadaclysm_view_instance_count"); err != nil {
		return 0, false, err
	}
	n := int64(C.cv_instance_count(v.lib.t, v.handle, C.uint32_t(i.id)))
	if n < 0 {
		return 0, false, nil
	}
	return int(n), true, nil
}

// SetUserLayer puts the item on user layer `layer`, 0..31 (every item starts on 0): it draws
// while the layer is on (View.SetUserLayer) and in the viewports whose LayerMask has its bit. A
// layer past 31 is refused.
func (i *Item) SetUserLayer(layer uint32) error {
	return i.ok("cadaclysm_view_set_item_layer", func(v *View) C.bool {
		return C.cv_set_item_layer(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(layer))
	})
}

// SetVisible shows or hides the whole item (view ABI 1.27); an animation's visible track
// writes it too.
func (i *Item) SetVisible(on bool) error {
	return i.ok("cadaclysm_view_set_item_visible", func(v *View) C.bool {
		return C.cv_set_item_visible(v.lib.t, v.handle, C.uint32_t(i.id), C.bool(on))
	})
}

// SetNodeGhosts draws exactly these nodes of the item (the reader's indices, a solid has one,
// node 0) x-ray, and the rest as they were (view ABI 1.27). nil or empty clears the ghosts. A
// node past the item's is refused ("set_node_ghosts: item N has no node K (it has M)").
func (i *Item) SetNodeGhosts(nodes []uint32) error {
	n, err := count(len(nodes), "set_node_ghosts nodes")
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_node_ghosts", func(v *View) C.bool {
		var p *C.uint32_t // nil: NULL with count 0, as Python's None
		if nodes != nil {
			p = uint32s(nodes)
		}
		return C.cv_set_node_ghosts(v.lib.t, v.handle, C.uint32_t(i.id), p, n)
	})
}

// SetNodeVisible shows or hides a scene node (the reader's index) and its subtree.
func (i *Item) SetNodeVisible(node uint32, on bool) error {
	return i.ok("cadaclysm_view_set_node_visible", func(v *View) C.bool {
		return C.cv_set_node_visible(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(node), C.bool(on))
	})
}

// lineColour draws the item's lines on `layer` (CADACLYSM_VIEW_LAYER_EDGES, _CURVES or
// _ISOCURVES) in rgb; nil takes the view's colour again.
func (i *Item) lineColour(layer C.uint32_t, rgb Colour) error {
	p, err := i.view.paintFor("cadaclysm_view_set_item_line_colour", rgb, false)
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_item_line_colour", func(v *View) C.bool {
		return C.cv_set_item_line_colour(v.lib.t, v.handle, C.uint32_t(i.id), layer, p)
	})
}

// SetEdgeColour draws the item's edges in rgb (a Colour), over the view's SetEdgeColour, the
// item's colour and a solid's own edge paint; nil takes the view's colour again.
func (i *Item) SetEdgeColour(rgb Colour) error { return i.lineColour(C.CADACLYSM_VIEW_LAYER_EDGES, rgb) }

// SetCurveColour draws the item's curves in rgb, over the view's SetCurveColour and the item's
// colour; nil takes the view's colour again.
func (i *Item) SetCurveColour(rgb Colour) error { return i.lineColour(C.CADACLYSM_VIEW_LAYER_CURVES, rgb) }

// SetIsocurveColour draws the item's isocurves in rgb, over the view's SetIsocurveColour and the
// item's colour; nil takes the view's colour again.
func (i *Item) SetIsocurveColour(rgb Colour) error {
	return i.lineColour(C.CADACLYSM_VIEW_LAYER_ISOCURVES, rgb)
}

// SetNodeColour colours a node's subtree: a Colour (the alpha is not drawn); nil: the node's
// own colour.
func (i *Item) SetNodeColour(node uint32, rgba Colour) error {
	p, err := i.view.paintFor("cadaclysm_view_set_node_color", rgba, false)
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_node_color", func(v *View) C.bool {
		return C.cv_set_node_color(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(node), p)
	})
}

// SetNodeHighlight tints a node's subtree toward rgba's colour by its alpha (a Colour; text:
// alpha 1); nil clears.
func (i *Item) SetNodeHighlight(node uint32, rgba Colour) error {
	p, err := i.view.paintFor("cadaclysm_view_set_node_highlight", rgba, false)
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_node_highlight", func(v *View) C.bool {
		return C.cv_set_node_highlight(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(node), p)
	})
}

// FrameNode fits the camera to one node of a scene item.
func (i *Item) FrameNode(node uint32) error {
	return i.ok("cadaclysm_view_frame_node", func(v *View) C.bool {
		return C.cv_frame_node(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(node))
	})
}

// SetNodeTransforms poses a shown scene: one column-major 4x4 per scene node, in index order
// (Pose.RawTransform's layout), drawn in place of each node's rest transform; nil restores
// the rest pose. An empty, non-nil list reaches the library, which refuses it.
func (i *Item) SetNodeTransforms(transforms [][16]float64) error {
	n, err := count(len(transforms), "node_transforms")
	if err != nil {
		return err
	}
	var p *C.double // nil: the rest pose
	if transforms != nil {
		p = &standInF64[0]
		if len(transforms) > 0 {
			p = (*C.double)(unsafe.Pointer(&transforms[0][0]))
		}
	}
	return i.ok("cadaclysm_view_set_node_transforms", func(v *View) C.bool {
		return C.cv_set_node_transforms(v.lib.t, v.handle, C.uint32_t(i.id), p, n)
	})
}

// PmiNone is no PMI item (view ABI 1.35, CADACLYSM_VIEW_PMI_NONE): SetPmiHighlight's index
// that clears.
const PmiNone uint32 = 0xFFFFFFFF

// ShowPmi draws this scene's PMI (an item Show made of a read scene) over it (view ABI 1.35):
// every PMI item's presentation polylines as one line item in rgb (a Colour; nil: the
// library's blue), each callout a label. It answers how many PMI items the scene has (0:
// none, nothing drawn). Showing it again replaces what was drawn; removing the item removes
// it. The library refuses an item that is not a shown scene, a colour not finite and a
// reader older than PMI in its own words.
func (i *Item) ShowPmi(rgb Colour) (uint32, error) {
	v := i.view
	p, err := v.paintFor("cadaclysm_view_show_pmi", rgb, false)
	if err != nil {
		return 0, err
	}
	n := uint32(C.cv_show_pmi(v.lib.t, v.handle, C.uint32_t(i.id), p))
	if n == PmiNone {
		return 0, v.failed()
	}
	return n, nil
}

// HidePmi takes away the PMI ShowPmi drew, and its highlight (view ABI 1.35); false where
// none was drawn.
func (i *Item) HidePmi() (bool, error) {
	v := i.view
	if err := v.refusal("cadaclysm_view_hide_pmi"); err != nil {
		return false, err
	}
	return bool(C.cv_hide_pmi(v.lib.t, v.handle, C.uint32_t(i.id))), nil
}

// SetPmiHighlight lights PMI item `index` (as the reader's PMI calls number it; View.PmiAt
// answers one) in rgb (a Colour; nil: the library's orange) -- the faces and edges it
// targets, its polylines and label; one at a time (view ABI 1.35). PmiNone clears it. The
// library refuses an item with no PMI drawn, an index past the last and a colour not finite.
func (i *Item) SetPmiHighlight(index uint32, rgb Colour) error {
	p, err := i.view.paintFor("cadaclysm_view_set_pmi_highlight", rgb, false)
	if err != nil {
		return err
	}
	return i.ok("cadaclysm_view_set_pmi_highlight", func(v *View) C.bool {
		return C.cv_set_pmi_highlight(v.lib.t, v.handle, C.uint32_t(i.id), C.uint32_t(index), p)
	})
}

// Orbit turns the camera by a drag of dx, dy pixels.
func (v *View) Orbit(dx, dy float32) error {
	return v.act("cadaclysm_view_orbit", func() { C.cv_orbit(v.lib.t, v.handle, C.float(dx), C.float(dy)) })
}

// Pan moves the camera by a drag of dx, dy pixels.
func (v *View) Pan(dx, dy float32) error {
	return v.act("cadaclysm_view_pan", func() { C.cv_pan(v.lib.t, v.handle, C.float(dx), C.float(dy)) })
}

// Zoom moves the camera by wheel steps.
func (v *View) Zoom(steps float32) error {
	return v.act("cadaclysm_view_zoom", func() { C.cv_zoom(v.lib.t, v.handle, C.float(steps)) })
}

// Look turns the camera about its eye.
func (v *View) Look(dx, dy float32) error {
	return v.act("cadaclysm_view_look", func() { C.cv_look(v.lib.t, v.handle, C.float(dx), C.float(dy)) })
}

// Dolly moves the eye toward the target by ratio.
func (v *View) Dolly(ratio float32) error {
	return v.act("cadaclysm_view_dolly", func() { C.cv_dolly(v.lib.t, v.handle, C.float(ratio)) })
}

// SetOrthographic switches the projection.
func (v *View) SetOrthographic(on bool) error {
	return v.act("cadaclysm_view_set_orthographic", func() { C.cv_set_orthographic(v.lib.t, v.handle, C.bool(on)) })
}

// SetBackground is the clear colour, linear 0..1: numbers or text (a Colour; not nil).
func (v *View) SetBackground(rgb Colour) error {
	c, err := v.paintFor("cadaclysm_view_set_background", rgb, true)
	if err != nil {
		return err
	}
	return v.act("cadaclysm_view_set_background", func() { C.cv_set_background(v.lib.t, v.handle, c) })
}

// Standard is "top", "front", "right" or "iso".
func (v *View) Standard(name string) error {
	which := map[string]C.uint32_t{"top": C.CADACLYSM_VIEW_STANDARD_TOP, "front": C.CADACLYSM_VIEW_STANDARD_FRONT,
		"right": C.CADACLYSM_VIEW_STANDARD_RIGHT, "iso": C.CADACLYSM_VIEW_STANDARD_ISO}
	w, ok := which[name]
	if !ok {
		return refused(fmt.Sprintf("standard view '%s': one of top, front, right, iso", name))
	}
	return v.ok("cadaclysm_view_standard", func() C.bool { return C.cv_standard(v.lib.t, v.handle, w) })
}

// Frame fits the camera to everything shown.
func (v *View) Frame() error {
	return v.ok("cadaclysm_view_frame", func() C.bool { return C.cv_frame(v.lib.t, v.handle, 0) })
}

// SetSurfaces is "exact" or "triangles".
func (v *View) SetSurfaces(which string) error {
	var s C.uint32_t
	switch which {
	case "exact":
	case "triangles":
		s = C.CADACLYSM_VIEW_SURFACES_TRIANGLES
	default:
		return refused(fmt.Sprintf("surfaces '%s': 'exact' or 'triangles'", which))
	}
	return v.ok("cadaclysm_view_set_surfaces", func() C.bool { return C.cv_set_surfaces(v.lib.t, v.handle, s) })
}

// SetLighting is how plain parts are lit, as Python's View.lighting: "headlight" (the
// default) -- whatever faces the camera is bright -- or "studio", a key light fixed above
// the scene with an ambient and a camera fill. Another name is refused before C.
func (v *View) SetLighting(name string) error {
	var l C.uint32_t
	switch name {
	case "headlight":
	case "studio":
		l = C.CADACLYSM_VIEW_LIGHTING_STUDIO
	default:
		return refused(fmt.Sprintf("lighting '%s': 'headlight' or 'studio'", name))
	}
	return v.ok("cadaclysm_view_set_lighting", func() C.bool { return C.cv_set_lighting(v.lib.t, v.handle, l) })
}

// Lighting is the lighting in use: "headlight" or "studio".
func (v *View) Lighting() (string, error) {
	if err := v.refusal("cadaclysm_view_lighting"); err != nil {
		return "headlight", err
	}
	if C.cv_lighting(v.lib.t, v.handle) == C.CADACLYSM_VIEW_LIGHTING_STUDIO {
		return "studio", nil
	}
	return "headlight", nil
}

// LineColour is the colour every edge, curve or isocurve draws in, as Python's LineColour:
// Colour (0..1 RGB), or each part's own colour where FromPart.
type LineColour struct {
	Colour   [3]float32
	FromPart bool
}

func (v *View) setLineColour(layer C.uint32_t, rgb Colour, fromPart bool) error {
	c, err := v.paintFor("cadaclysm_view_set_line_colour", rgb, true)
	if err != nil {
		return err
	}
	p := C.uint32_t(0)
	if fromPart {
		p = 1
	}
	return v.ok("cadaclysm_view_set_line_colour", func() C.bool { return C.cv_set_line_colour(v.lib.t, v.handle, layer, c, p) })
}

func (v *View) lineColour(layer C.uint32_t) (LineColour, error) {
	var rgb [3]C.float
	var p C.uint32_t
	if err := v.ok("cadaclysm_view_line_colour", func() C.bool { return C.cv_line_colour(v.lib.t, v.handle, layer, &rgb[0], &p) }); err != nil {
		return LineColour{}, err
	}
	return LineColour{Colour: [3]float32{float32(rgb[0]), float32(rgb[1]), float32(rgb[2])}, FromPart: p != 0}, nil
}

// SetEdgeColour sets the colour every edge draws in: rgb (a Colour; not nil), or with fromPart
// each part's own colour, brightened so an edge reads over its faces. An item's
// SetEdgeColour draws over it.
func (v *View) SetEdgeColour(rgb Colour, fromPart bool) error {
	return v.setLineColour(C.CADACLYSM_VIEW_LAYER_EDGES, rgb, fromPart)
}

// EdgeColour reports the edges' colour in use.
func (v *View) EdgeColour() (LineColour, error) { return v.lineColour(C.CADACLYSM_VIEW_LAYER_EDGES) }

// SetCurveColour sets the colour every curve (a curves or lines item's) draws in: rgb, or with
// fromPart each part's own colour -- the default.
func (v *View) SetCurveColour(rgb Colour, fromPart bool) error {
	return v.setLineColour(C.CADACLYSM_VIEW_LAYER_CURVES, rgb, fromPart)
}

// CurveColour reports the curves' colour in use.
func (v *View) CurveColour() (LineColour, error) { return v.lineColour(C.CADACLYSM_VIEW_LAYER_CURVES) }

// SetIsocurveColour sets the colour every isocurve draws in: rgb, or with fromPart each part's
// own colour.
func (v *View) SetIsocurveColour(rgb Colour, fromPart bool) error {
	return v.setLineColour(C.CADACLYSM_VIEW_LAYER_ISOCURVES, rgb, fromPart)
}

// IsocurveColour reports the isocurves' colour in use.
func (v *View) IsocurveColour() (LineColour, error) {
	return v.lineColour(C.CADACLYSM_VIEW_LAYER_ISOCURVES)
}

// OccludedStyle is how every "dashed" item's hidden lines and points look, as Python's
// OccludedStyle: a dash and a gap in points, the share of coverage kept (above 0, at most
// 1), and optionally one colour (0..1 RGB). Its zero value is the default: the library reads
// a zero dash, gap or dim as 6, 4 and 0.5.
type OccludedStyle struct {
	Dash, Gap, Dim float32
	Colour         *[3]float32
}

// DefaultOccludedStyle is the style a view starts with, as the library reports it.
func DefaultOccludedStyle() OccludedStyle { return OccludedStyle{Dash: 6, Gap: 4, Dim: 0.5} }

// SetOccludedStyle sets the view-wide occluded style; "solid" and "off" items never use it.
func (v *View) SetOccludedStyle(s OccludedStyle) error {
	raw := C.CadaclysmViewOccludedStyle{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.dash, raw.gap, raw.dim = C.float(s.Dash), C.float(s.Gap), C.float(s.Dim)
	if s.Colour != nil {
		raw.has_colour = 1
		for i, c := range s.Colour {
			raw.colour[i] = C.float(c)
		}
	}
	return v.ok("cadaclysm_view_set_occluded_style", func() C.bool { return C.cv_set_occluded_style(v.lib.t, v.handle, &raw) })
}

// SetPointStateColours sets the view-wide colours a hover, selected and first point draws in
// (view ABI 1.28), each a Colour (numbers or text); nil restores that state's default.
func (v *View) SetPointStateColours(hover, selected, first Colour) error {
	const call = "cadaclysm_view_set_point_state_colours"
	h, err := v.paintFor(call, hover, false)
	if err != nil {
		return err
	}
	s, err := v.paintFor(call, selected, false)
	if err != nil {
		return err
	}
	f, err := v.paintFor(call, first, false)
	if err != nil {
		return err
	}
	return v.act(call, func() { C.cv_set_point_state_colours(v.lib.t, v.handle, h, s, f) })
}

// SetViewportLabel names a viewport in its corner (view ABI 1.28): nil text takes the label
// off; colour is a Colour (numbers or text), nil the default (white). A NUL in text is
// refused (the C string ends there).
func (v *View) SetViewportLabel(viewport uint32, text *string, colour Colour) error {
	const call = "cadaclysm_view_set_viewport_label"
	if text != nil && strings.ContainsRune(*text, 0) {
		return refused("viewport label " + pyRepr(*text) + ": a NUL character cannot be shown (the C string ends there)")
	}
	c, err := v.paintFor(call, colour, false)
	if err != nil {
		return err
	}
	var cs *C.char
	if text != nil {
		cs = C.CString(*text)
		defer C.free(unsafe.Pointer(cs))
	}
	return v.ok(call, func() C.bool {
		return C.cv_set_viewport_label(v.lib.t, v.handle, C.uint32_t(viewport), cs, c)
	})
}

// SetViewportBorder sets the border drawn round a viewport (view ABI 1.28) in colour, a Colour
// (numbers or text); nil takes it off.
func (v *View) SetViewportBorder(viewport uint32, colour Colour) error {
	const call = "cadaclysm_view_set_viewport_border"
	c, err := v.paintFor(call, colour, false)
	if err != nil {
		return err
	}
	return v.ok(call, func() C.bool {
		return C.cv_set_viewport_border(v.lib.t, v.handle, C.uint32_t(viewport), c)
	})
}

// OccludedStyle reports the view's occluded style, the defaults as their values.
func (v *View) OccludedStyle() (OccludedStyle, error) {
	raw := C.CadaclysmViewOccludedStyle{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if err := v.ok("cadaclysm_view_occluded_style", func() C.bool { return C.cv_occluded_style(v.lib.t, v.handle, &raw) }); err != nil {
		return OccludedStyle{}, err
	}
	s := OccludedStyle{Dash: float32(raw.dash), Gap: float32(raw.gap), Dim: float32(raw.dim)}
	if raw.has_colour != 0 {
		c := [3]float32{float32(raw.colour[0]), float32(raw.colour[1]), float32(raw.colour[2])}
		s.Colour = &c
	}
	return s, nil
}

// ClipPlanes is the number of clip-plane slots (CADACLYSM_VIEW_CLIP_PLANES, view ABI 1.31).
const ClipPlanes = int(C.CADACLYSM_VIEW_CLIP_PLANES)

// ClipPlane is one clip-plane slot (view ABI 1.31), as Python's ClipPlane: what lies on the
// side Normal points to is hidden. Cap fills the cut of every body (0..1 RGB, nil: none);
// Hatch draws parallel lines on the cap (needs Cap): HatchAngle in radians from the plane's
// first axis, HatchSpacing in the scene's units (0: automatic, a fiftieth of the scene's
// size), HatchWidth in points. 1.32: Outline draws the cut as a line (0..1 RGB, nil: none),
// OutlineWidth points wide (0: 1, at most 100). 1.40: CapAlpha is the cap's opacity in 0..1,
// below 1 a screen-door translucent cap, the cut body's inside showing through it (0 reads as
// 1, opaque; ClipPlane reports 1 for an opaque cap or none). NewClipPlane gives the defaults;
// View.WithCap sets the cap from any Colour.
type ClipPlane struct {
	Point, Normal                        [3]float64
	Cap, Hatch                           *[3]float32
	HatchAngle, HatchSpacing, HatchWidth float32
	Outline                              *[3]float32
	OutlineWidth                         float32
	CapAlpha                             float32
}

// NewClipPlane is a plane through point hiding the side normal points to, with the defaults:
// no cap, no hatch, angle π/4 (45°), spacing 0 (automatic), width 1, no outline, outline width
// 1, cap alpha 1.
func NewClipPlane(point, normal [3]float64) ClipPlane {
	return ClipPlane{Point: point, Normal: normal, HatchAngle: math.Pi / 4, HatchWidth: 1, OutlineWidth: 1, CapAlpha: 1}
}

// WithCap is p with the cap `cap` (view ABI 1.40), a Colour as every colour argument takes it:
// text ("#3366ff", a CSS name) or three numbers, opaque, or four numbers, the fourth the cap's
// opacity (CapAlpha); nil: no cap, CapAlpha 1. Text the library refuses is refused with its
// message.
func (v *View) WithCap(p ClipPlane, cap Colour) (ClipPlane, error) {
	c, err := v.lib.paint(cap)
	if err != nil {
		return p, err
	}
	if c == nil {
		p.Cap, p.CapAlpha = nil, 1
		return p, nil
	}
	rgb := [3]float32{float32(c[0]), float32(c[1]), float32(c[2])}
	p.Cap, p.CapAlpha = &rgb, float32(c[3])
	return p, nil
}

// ClipMode is how a clip set's planes combine (view ABI 1.32): ClipIntersection (the default)
// draws where every plane keeps, ClipCutaway hides only where every plane hides (two planes
// cut a quarter away). ClipInherit is a viewport's: no set of its own, the view-wide one.
type ClipMode uint32

const (
	ClipIntersection ClipMode = C.CADACLYSM_VIEW_CLIP_INTERSECTION
	ClipCutaway      ClipMode = C.CADACLYSM_VIEW_CLIP_CUTAWAY
	ClipInherit      ClipMode = C.CADACLYSM_VIEW_CLIP_INHERIT
)

// ClipViewports is the number of viewports that may have a clip set of their own
// (CADACLYSM_VIEW_CLIP_VIEWPORTS, view ABI 1.32).
const ClipViewports = int(C.CADACLYSM_VIEW_CLIP_VIEWPORTS)

// String is "intersection", "cutaway", "inherit", or the number of another mode.
func (m ClipMode) String() string {
	switch m {
	case ClipIntersection:
		return "intersection"
	case ClipCutaway:
		return "cutaway"
	case ClipInherit:
		return "inherit"
	}
	return fmt.Sprintf("ClipMode(%d)", uint32(m))
}

// clipRaw is the library's clip plane for p (128 bytes: the loader needs 1.40).
func clipRaw(p ClipPlane) C.CadaclysmViewClipPlane {
	raw := C.CadaclysmViewClipPlane{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	for i := 0; i < 3; i++ {
		raw.point[i], raw.normal[i] = C.double(p.Point[i]), C.double(p.Normal[i])
	}
	if p.Cap != nil {
		raw.cap = 1
		for i, c := range p.Cap {
			raw.cap_colour[i] = C.float(c)
		}
	}
	if p.Hatch != nil {
		raw.hatch = 1
		for i, c := range p.Hatch {
			raw.hatch_colour[i] = C.float(c)
		}
	}
	raw.hatch_angle, raw.hatch_spacing, raw.hatch_width = C.float(p.HatchAngle), C.float(p.HatchSpacing), C.float(p.HatchWidth)
	if p.Outline != nil {
		raw.outline = 1
		for i, c := range p.Outline {
			raw.outline_colour[i] = C.float(c)
		}
	}
	raw.outline_width = C.float(p.OutlineWidth)
	raw.cap_alpha = C.float(p.CapAlpha)
	return raw
}

// clipOf is a library's clip-plane answer as a ClipPlane.
func clipOf(raw *C.CadaclysmViewClipPlane) *ClipPlane {
	p := NewClipPlane([3]float64{float64(raw.point[0]), float64(raw.point[1]), float64(raw.point[2])},
		[3]float64{float64(raw.normal[0]), float64(raw.normal[1]), float64(raw.normal[2])})
	if raw.cap != 0 {
		c := [3]float32{float32(raw.cap_colour[0]), float32(raw.cap_colour[1]), float32(raw.cap_colour[2])}
		p.Cap = &c
	}
	if raw.hatch != 0 {
		h := [3]float32{float32(raw.hatch_colour[0]), float32(raw.hatch_colour[1]), float32(raw.hatch_colour[2])}
		p.Hatch = &h
		p.HatchAngle, p.HatchSpacing, p.HatchWidth = float32(raw.hatch_angle), float32(raw.hatch_spacing), float32(raw.hatch_width)
	}
	if raw.outline != 0 {
		o := [3]float32{float32(raw.outline_colour[0]), float32(raw.outline_colour[1]), float32(raw.outline_colour[2])}
		p.Outline = &o
		p.OutlineWidth = float32(raw.outline_width)
	}
	p.CapAlpha = float32(raw.cap_alpha)
	return &p
}

// SetClipPlane sets clip-plane slot `slot` (0..ClipPlanes-1): a point is drawn only where
// every set plane keeps it. Refused, changing nothing, for a slot past the last, a zero or
// non-finite normal, a colour outside 0..1, a hatch without a cap, or a bad angle, spacing or
// width (hatch or outline). The terminal library draws no clip planes and refuses one.
func (v *View) SetClipPlane(slot int, p ClipPlane) error {
	const call = "cadaclysm_view_set_clip_plane"
	if slot < 0 {
		return refused(fmt.Sprintf("%s: slot %d is negative", call, slot))
	}
	raw := clipRaw(p)
	return v.ok(call, func() C.bool { return C.cv_set_clip_plane(v.lib.t, v.handle, C.uint32_t(slot), &raw) })
}

// ClearClipPlane empties clip-plane slot `slot`; an empty slot stays empty.
func (v *View) ClearClipPlane(slot int) error {
	const call = "cadaclysm_view_set_clip_plane"
	if slot < 0 {
		return refused(fmt.Sprintf("%s: slot %d is negative", call, slot))
	}
	return v.ok(call, func() C.bool { return C.cv_set_clip_plane(v.lib.t, v.handle, C.uint32_t(slot), nil) })
}

// ClipPlane reports clip-plane slot `slot`, nil where it is empty: as set, but with the
// normal of unit length and a zero width as 1; without a hatch (outline), its fields are the
// defaults (45, 0, 1; 1). A slot past the last is refused.
func (v *View) ClipPlane(slot int) (*ClipPlane, error) {
	const call = "cadaclysm_view_clip_plane"
	if slot < 0 {
		return nil, refused(fmt.Sprintf("%s: slot %d is negative", call, slot))
	}
	if err := v.refusal(call); err != nil {
		return nil, err
	}
	raw := C.CadaclysmViewClipPlane{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if !bool(C.cv_clip_plane(v.lib.t, v.handle, C.uint32_t(slot), &raw)) {
		if slot >= ClipPlanes {
			return nil, v.failed()
		}
		return nil, nil // an empty slot
	}
	return clipOf(&raw), nil
}

// SetClipMode sets how the view-wide planes combine (view ABI 1.32): ClipIntersection (the
// default) or ClipCutaway. ClipInherit is a viewport's, refused here as another mode is. The
// terminal library takes ClipIntersection and refuses ClipCutaway.
func (v *View) SetClipMode(mode ClipMode) error {
	return v.ok("cadaclysm_view_set_clip_mode", func() C.bool {
		return C.cv_set_clip_mode(v.lib.t, v.handle, C.uint32_t(mode))
	})
}

// ClipMode reports how the view-wide planes combine (view ABI 1.32).
func (v *View) ClipMode() (ClipMode, error) {
	if err := v.refusal("cadaclysm_view_clip_mode"); err != nil {
		return ClipIntersection, err
	}
	return ClipMode(C.cv_clip_mode(v.lib.t, v.handle)), nil
}

// SetTextures turns material textures on or off (view ABI 1.33; on by default): off, a
// textured part draws its base colour factor alone. The terminal and render-view libraries
// accept it and draw colours either way.
func (v *View) SetTextures(on bool) error {
	return v.ok("cadaclysm_view_set_textures", func() C.bool {
		return C.cv_set_textures(v.lib.t, v.handle, C.bool(on))
	})
}

// Textures reports whether material textures are drawn (view ABI 1.33).
func (v *View) Textures() (bool, error) {
	if err := v.refusal("cadaclysm_view_textures"); err != nil {
		return true, err
	}
	return bool(C.cv_textures(v.lib.t, v.handle)), nil
}

// SetSamples sets how many frames a resting view and an image average, at most 256 (view ABI
// 1.41): translucency (a hashed alpha test) converges to the exact blend and the edges are
// anti-aliased. 0, the default: 16 where something is translucent, one where nothing is. The
// terminal and render view libraries refuse it.
func (v *View) SetSamples(samples uint32) error {
	return v.ok("cadaclysm_view_set_samples", func() C.bool {
		return C.cv_set_samples(v.lib.t, v.handle, C.uint32_t(samples))
	})
}

// Samples is the frames SetSamples set (0: automatic) (view ABI 1.41).
func (v *View) Samples() (uint32, error) {
	if err := v.refusal("cadaclysm_view_samples"); err != nil {
		return 0, err
	}
	return uint32(C.cv_samples(v.lib.t, v.handle)), nil
}

// SetViewportClipPlane sets slot `slot` of viewport `viewport`'s own clip set (view ABI 1.32),
// as SetClipPlane sets the view-wide one, in that viewport only: the first gives the viewport
// a set of its own (every other slot empty, mode ClipIntersection), which it draws, picks and
// snaps with instead of the view-wide set. With no viewports set, viewport 0 is the window. A
// viewport past the last (or past ClipViewports-1) is refused, as is what SetClipPlane refuses.
func (v *View) SetViewportClipPlane(viewport, slot int, p ClipPlane) error {
	const call = "cadaclysm_view_set_viewport_clip_plane"
	if viewport < 0 || slot < 0 {
		return refused(fmt.Sprintf("%s: viewport %d or slot %d is negative", call, viewport, slot))
	}
	raw := clipRaw(p)
	return v.ok(call, func() C.bool {
		return C.cv_set_viewport_clip_plane(v.lib.t, v.handle, C.uint32_t(viewport), C.uint32_t(slot), &raw)
	})
}

// ClearViewportClipPlane empties slot `slot` of viewport `viewport`'s own set (view ABI 1.32);
// the set stays the viewport's (SetViewportClipMode with ClipInherit drops it).
func (v *View) ClearViewportClipPlane(viewport, slot int) error {
	const call = "cadaclysm_view_set_viewport_clip_plane"
	if viewport < 0 || slot < 0 {
		return refused(fmt.Sprintf("%s: viewport %d or slot %d is negative", call, viewport, slot))
	}
	return v.ok(call, func() C.bool {
		return C.cv_set_viewport_clip_plane(v.lib.t, v.handle, C.uint32_t(viewport), C.uint32_t(slot), nil)
	})
}

// ViewportClipPlane reports slot `slot` of viewport `viewport`'s own set (view ABI 1.32), as
// ClipPlane reports the view-wide one; nil where the slot is empty or the viewport has no set
// of its own (it draws with the view-wide planes). A slot past the last is refused.
func (v *View) ViewportClipPlane(viewport, slot int) (*ClipPlane, error) {
	const call = "cadaclysm_view_viewport_clip_plane"
	if viewport < 0 || slot < 0 {
		return nil, refused(fmt.Sprintf("%s: viewport %d or slot %d is negative", call, viewport, slot))
	}
	if err := v.refusal(call); err != nil {
		return nil, err
	}
	raw := C.CadaclysmViewClipPlane{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if !bool(C.cv_viewport_clip_plane(v.lib.t, v.handle, C.uint32_t(viewport), C.uint32_t(slot), &raw)) {
		if slot >= ClipPlanes {
			return nil, v.failed()
		}
		return nil, nil // an empty slot, or no set of its own
	}
	return clipOf(&raw), nil
}

// SetViewportClipMode sets viewport `viewport`'s clip mode (view ABI 1.32): ClipIntersection
// or ClipCutaway sets its own set's mode, giving it a set of its own if it had none (with no
// planes: that viewport is then not clipped while the others are); ClipInherit drops its set,
// back to the view-wide one.
func (v *View) SetViewportClipMode(viewport int, mode ClipMode) error {
	const call = "cadaclysm_view_set_viewport_clip_mode"
	if viewport < 0 {
		return refused(fmt.Sprintf("%s: viewport %d is negative", call, viewport))
	}
	return v.ok(call, func() C.bool {
		return C.cv_set_viewport_clip_mode(v.lib.t, v.handle, C.uint32_t(viewport), C.uint32_t(mode))
	})
}

// ViewportClipMode reports viewport `viewport`'s clip mode (view ABI 1.32): its own set's, or
// ClipInherit where it has none (and for a viewport past the last).
func (v *View) ViewportClipMode(viewport int) (ClipMode, error) {
	const call = "cadaclysm_view_viewport_clip_mode"
	if viewport < 0 {
		return ClipInherit, refused(fmt.Sprintf("%s: viewport %d is negative", call, viewport))
	}
	if err := v.refusal(call); err != nil {
		return ClipInherit, err
	}
	return ClipMode(C.cv_viewport_clip_mode(v.lib.t, v.handle, C.uint32_t(viewport))), nil
}

// Play plays the view's timeline at `speed` times real time: each Draw moves it on by the
// wall-clock time since the last. It stops at its end unless Loop is on; Play at the end
// starts again from 0.
func (v *View) Play(speed float64) error {
	if math.IsNaN(speed) || math.IsInf(speed, 0) {
		return refused("play speed: a finite number")
	}
	defer runtime.KeepAlive(v)
	return v.ok("cadaclysm_view_timeline_play", func() C.bool { return C.cv_timeline_play(v.lib.t, v.handle, C.double(speed)) })
}

// Pause stops the timeline where it is.
func (v *View) Pause() error {
	defer runtime.KeepAlive(v)
	return v.ok("cadaclysm_view_timeline_pause", func() C.bool { return C.cv_timeline_pause(v.lib.t, v.handle) })
}

// Animation is a kernel animation passed by handle: *blacksmith.Animation. The view plays its
// own copy, so the animation is the caller's again, free to change or Close, when
// PlayAnimation returns.
type Animation interface{ AnimationHandle() unsafe.Pointer }

// AnimationBinding binds one target of an Animation to a shown item (Item, an *Item of this
// view), or to a node of it and the node's whole subtree (Node, the reader's node index; nil
// binds the item itself). Python's AnimationBinding.
type AnimationBinding struct {
	Target string
	Item   *Item
	Node   *uint32
}

// PlayAnimation plays a kernel animation on the view's timeline (view ABI 1.27), each binding
// driving its target on its item or node, and returns the new track's id (1 or more), which
// RemoveTrack takes. The timeline does not start: Play and Seek move it. A nil animation reaches
// the library, which refuses it ("play_animation: the animation is null"); a closed one is
// refused as "animation: closed". A binding whose target holds a NUL, or whose item is nil or
// another view's, is refused before the library; the library refuses an item not shown, a node
// past the item's, a target bound twice and the rest, with its own text. No bindings is a NULL
// array with count 0.
func (v *View) PlayAnimation(a Animation, bindings []AnimationBinding) (uint32, error) {
	const call = "cadaclysm_view_play_animation"
	if err := v.refusal(call); err != nil {
		return 0, err
	}
	var h unsafe.Pointer
	if a != nil {
		if h = a.AnimationHandle(); h == nil {
			return 0, refused("animation: closed")
		}
	}
	defer runtime.KeepAlive(a)
	n, err := count(len(bindings), "play_animation bindings")
	if err != nil {
		return 0, err
	}
	var array *C.CadaclysmViewAnimationBinding
	if len(bindings) > 0 {
		for k, b := range bindings {
			if b.Item == nil || b.Item.view != v {
				return 0, refused(fmt.Sprintf("binding %d: item is nil or not an item of this view", k))
			}
			if strings.IndexByte(b.Target, 0) >= 0 {
				return 0, refused(fmt.Sprintf("binding %d: target holds a NUL", k))
			}
		}
		array = (*C.CadaclysmViewAnimationBinding)(C.malloc(C.size_t(len(bindings)) * C.size_t(unsafe.Sizeof(C.CadaclysmViewAnimationBinding{}))))
		defer C.free(unsafe.Pointer(array))
		slots := unsafe.Slice(array, len(bindings))
		for k, b := range bindings {
			target := C.CString(b.Target)
			defer C.free(unsafe.Pointer(target))
			slots[k].target = target
			slots[k].item = C.uint32_t(b.Item.id)
			slots[k].node = C.uint32_t(C.CADACLYSM_VIEW_ALL_NODES)
			if b.Node != nil {
				slots[k].node = C.uint32_t(*b.Node)
			}
		}
	}
	track := C.cv_play_animation(v.lib.t, v.handle, h, array, n)
	if track == 0 {
		return 0, v.failed()
	}
	return uint32(track), nil
}

// RemoveTrack takes animation track `track` off the timeline (view ABI 1.27), putting back
// what it drove as it was at play; a track no animation played is refused ("timeline_remove:
// no track N").
func (v *View) RemoveTrack(track uint32) error {
	return v.ok("cadaclysm_view_timeline_remove", func() C.bool {
		return C.cv_timeline_remove(v.lib.t, v.handle, C.uint32_t(track))
	})
}

// Seek sets the timeline's clock, clamped to [0, Duration].
func (v *View) Seek(seconds float64) error {
	if math.IsNaN(seconds) || math.IsInf(seconds, 0) {
		return refused("seek seconds: a finite number")
	}
	defer runtime.KeepAlive(v)
	return v.ok("cadaclysm_view_timeline_seek", func() C.bool { return C.cv_timeline_seek(v.lib.t, v.handle, C.double(seconds)) })
}

// SetLoop sets whether the timeline starts again at its end.
func (v *View) SetLoop(on bool) error {
	defer runtime.KeepAlive(v)
	return v.ok("cadaclysm_view_timeline_set_loop", func() C.bool { return C.cv_timeline_set_loop(v.lib.t, v.handle, C.bool(on)) })
}

// Time is the timeline's clock, seconds.
func (v *View) Time() (float64, error) {
	if err := v.refusal("cadaclysm_view_timeline_time"); err != nil {
		return 0, err
	}
	defer runtime.KeepAlive(v)
	return float64(C.cv_timeline_time(v.lib.t, v.handle)), nil
}

// Duration is the timeline's length, seconds: its longest track's.
func (v *View) Duration() (float64, error) {
	if err := v.refusal("cadaclysm_view_timeline_duration"); err != nil {
		return 0, err
	}
	defer runtime.KeepAlive(v)
	return float64(C.cv_timeline_duration(v.lib.t, v.handle)), nil
}

// Playing is whether the timeline plays.
func (v *View) Playing() (bool, error) {
	if err := v.refusal("cadaclysm_view_timeline_playing"); err != nil {
		return false, err
	}
	defer runtime.KeepAlive(v)
	return bool(C.cv_timeline_playing(v.lib.t, v.handle)), nil
}

// Status is one line per track at the clock's time, e.g. "move 370 of 638 - T1 flat 6 mm";
// none when nothing is on the timeline.
func (v *View) Status() ([]string, error) {
	if err := v.refusal("cadaclysm_view_timeline_status"); err != nil {
		return nil, err
	}
	defer runtime.KeepAlive(v)
	n := C.cv_timeline_status(v.lib.t, v.handle, nil, 0)
	for n > 0 {
		buffer := C.malloc(n + 1)
		got := C.cv_timeline_status(v.lib.t, v.handle, (*C.char)(buffer), n+1)
		if got < n+1 {
			text := C.GoStringN((*C.char)(buffer), C.int(got))
			C.free(buffer)
			if got == 0 { // the line emptied between the two calls
				return []string{}, nil
			}
			return strings.Split(text, "\n"), nil
		}
		C.free(buffer) // the line grew between the two calls: ask again with room for it
		n = got
	}
	return []string{}, nil
}

// SetLayer switches a CADACLYSM_VIEW_LAYER_* layer.
func (v *View) SetLayer(layer uint32, on bool) error {
	return v.ok("cadaclysm_view_set_layer", func() C.bool {
		return C.cv_set_layer(v.lib.t, v.handle, C.uint32_t(layer), C.bool(on))
	})
}

// SetUserLayer switches user layer `layer`, 0..31, on or off in every viewport (all start on);
// see Item.SetUserLayer. A layer past 31 is refused.
func (v *View) SetUserLayer(layer uint32, on bool) error {
	return v.ok("cadaclysm_view_set_user_layer", func() C.bool {
		return C.cv_set_user_layer(v.lib.t, v.handle, C.uint32_t(layer), C.bool(on))
	})
}

// Viewport is one pane: its rectangle (x, y, width, height in physical pixels from the top
// left), its camera's column-major view and projection, the eye, a CADACLYSM_VIEW_GRID_* grid,
// and the user layers it draws (LayerMask: bit n for layer n, see Item.SetUserLayer; 0, the zero
// value, draws every layer).
type Viewport struct {
	Rect             [4]uint32
	View, Projection [16]float32
	Eye              [3]float32
	Grid             uint32
	LayerMask        uint32
}

// SetViewports draws panes of their own cameras; nil or empty: the one camera again.
func (v *View) SetViewports(list []Viewport) error {
	n, err := count(len(list), "viewports")
	if err != nil {
		return err
	}
	raw := make([]C.CadaclysmViewViewport, len(list))
	for i, p := range list {
		raw[i].size = C.uint32_t(unsafe.Sizeof(raw[i]))
		for k := 0; k < 4; k++ {
			raw[i].rect[k] = C.uint32_t(p.Rect[k])
		}
		for k := 0; k < 16; k++ {
			raw[i].view[k], raw[i].projection[k] = C.float(p.View[k]), C.float(p.Projection[k])
		}
		for k := 0; k < 3; k++ {
			raw[i].eye[k] = C.float(p.Eye[k])
		}
		raw[i].grid = C.uint32_t(p.Grid)
		raw[i].layer_mask = C.uint32_t(p.LayerMask)
	}
	var first *C.CadaclysmViewViewport // NULL, 0 for none, as Python's
	if len(raw) > 0 {
		first = &raw[0]
	}
	return v.ok("cadaclysm_view_set_viewports", func() C.bool { return C.cv_set_viewports(v.lib.t, v.handle, first, n) })
}

// Pick is what is under (x, y) of a viewport; Item 0 for nothing, unless ViewportLabel is 0
// or more: a viewport label was hit (1.28). As Python's pick: a view
// never drawn is drawn first; a failure is the library's own message, or "pick: the answer
// never landed (...)".
func (v *View) Pick(x, y, viewport uint32) (Pick, error) {
	call := "cadaclysm_view_draw"
	if v != nil && v.drawn != 0 {
		call = "cadaclysm_view_request_pick_in"
	}
	if err := v.refusal(call); err != nil {
		return Pick{}, err
	}
	var raw C.CadaclysmViewPick
	raw.viewport_label = -1
	raw.segment = 0xFFFFFFFF // 1.30: no wire
	var msg [C.CVL_ERROR]C.char
	if C.cvl_pick(v.lib.t, v.handle, &v.drawn, C.uint32_t(viewport), C.uint32_t(x), C.uint32_t(y), &raw, &msg[0], C.CVL_ERROR) == 0 {
		return Pick{}, refused(C.GoString(&msg[0]))
	}
	return pickOf(&raw), nil
}

// LastPick is the newest pick answer that has landed, without asking or waiting -- Python's
// last_pick: a click or tap in the view's own window (Pump lands them as it draws), a
// double click's (Clicks 2), or one an Input asked for, landed by the draws after it.
// landed is false while none has; a click on nothing is landed with Item 0. Each answer is
// read once, and a newer one replaces one not read yet. A failure other than "no answer
// yet" is the library's own message.
func (v *View) LastPick() (pick Pick, landed bool, err error) {
	if err := v.refusal("cadaclysm_view_pick_result"); err != nil {
		return Pick{}, false, err
	}
	raw := C.CadaclysmViewPick{}
	raw.viewport_label = -1
	raw.segment = 0xFFFFFFFF // 1.30: no wire
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if C.cv_pick_result(v.lib.t, v.handle, &raw) {
		return pickOf(&raw), true, nil
	}
	said := C.GoString(C.cv_last_error(v.lib.t))
	if said != "" && !strings.HasSuffix(said, "no pick result") {
		return Pick{}, false, refused(said)
	}
	return Pick{}, false, nil
}

// SetSnap is what a snap may land on -- SnapAll, kinds or'ed together, or 0 to switch
// snapping off, as a view starts -- how far from the cursor a point kind may lie (aperturePx
// points; 0: the library's default, 10), and whether the view draws the marker at the snap.
// Once on, a mouse hovering over a view in its own window snaps, and so does a click
// (LastSnap reads them); Snap asks one at any pixel. Where kinds compete, a corner beats the
// face it sits on.
func (v *View) SetSnap(kinds SnapKind, aperturePx float32, marker bool) error {
	raw := C.CadaclysmViewSnapSettings{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.kinds = C.uint32_t(kinds)
	raw.aperture_px = C.float(aperturePx)
	if marker {
		raw.marker = 1
	}
	return v.ok("cadaclysm_view_set_snap", func() C.bool { return C.cv_set_snap(v.lib.t, v.handle, &raw) })
}

// Snap is the snap under (x, y) of a viewport; Kind 0 where nothing in the kinds SetSnap
// chose lies there -- always, while snapping is off. As Pick: a view never drawn is drawn
// first, then frames until the answer lands; a failure is the library's own message, or
// "snap: the answer never landed (...)".
func (v *View) Snap(x, y, viewport uint32) (Snap, error) {
	call := "cadaclysm_view_draw"
	if v != nil && v.drawn != 0 {
		call = "cadaclysm_view_request_snap_in"
	}
	if err := v.refusal(call); err != nil {
		return Snap{}, err
	}
	var raw C.CadaclysmViewSnap
	var msg [C.CVL_ERROR]C.char
	if C.cvl_snap(v.lib.t, v.handle, &v.drawn, C.uint32_t(viewport), C.uint32_t(x), C.uint32_t(y), &raw, &msg[0], C.CVL_ERROR) == 0 {
		return Snap{}, refused(C.GoString(&msg[0]))
	}
	return snapOf(&raw), nil
}

// LastSnap is the newest snap answer that has landed, without asking or waiting -- Python's
// last_snap: a hover or click in the view's own window (Pump lands them as it draws), or one
// an Input asked for. landed is false while none has; a snap that found nothing is landed
// with Kind 0. Each answer is read once; a hover's never replaces a click's not read yet. A
// failure other than "no answer yet" is the library's own message.
func (v *View) LastSnap() (snap Snap, landed bool, err error) {
	if err := v.refusal("cadaclysm_view_snap_result"); err != nil {
		return Snap{}, false, err
	}
	raw := C.CadaclysmViewSnap{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if C.cv_snap_result(v.lib.t, v.handle, &raw) {
		return snapOf(&raw), true, nil
	}
	said := C.GoString(C.cv_last_error(v.lib.t))
	if said != "" && !strings.HasSuffix(said, "no snap result") {
		return Snap{}, false, refused(said)
	}
	return Snap{}, false, nil
}

// SetSnapBase sets the angle lock (view ABI 1.30): snaps that land on no point kind turn about
// point (world, three numbers) onto the nearest multiple of step, in radians (0 < step <= π; 15° is 0.2618), in the
// work plane's directions or the plane facing the eye; the answer is SnapPlane with its
// LockedAngle and the lock's ray as its guide. A nil point clears it (NULL to the library, the
// step ignored). Other than three numbers is refused before the call; the library refuses a
// point that is not finite and a step out of range in its own words. The terminal library
// refuses it.
func (v *View) SetSnapBase(point []float64, step float32) error {
	if point == nil {
		return v.ok("cadaclysm_view_set_snap_base", func() C.bool {
			return C.cv_set_snap_base(v.lib.t, v.handle, nil, C.float(step))
		})
	}
	if len(point) != 3 {
		return refused(fmt.Sprintf("set_snap_base: a point is 3 numbers, not %d", len(point)))
	}
	xyz := [3]C.float{C.float(point[0]), C.float(point[1]), C.float(point[2])}
	return v.ok("cadaclysm_view_set_snap_base", func() C.bool {
		return C.cv_set_snap_base(v.lib.t, v.handle, &xyz[0], C.float(step))
	})
}

// SetPickAperture is how far a pick reaches for lines, curves, points and glyphs (view ABI
// 1.30), in points (times the screen density): 0 restores the default, 4; others clamp to
// 1..32. Faces are always the pixel's. The library refuses a negative size or one that is not
// finite, in its own words. The terminal library keeps it, but its picks are face picks.
func (v *View) SetPickAperture(points float32) error {
	return v.ok("cadaclysm_view_set_pick_aperture", func() C.bool {
		return C.cv_set_pick_aperture(v.lib.t, v.handle, C.float(points))
	})
}

// PickRect is what lies in a rectangle of a viewport (view ABI 1.30; device pixels from its
// top left, a negative w or h flipping it), CPU only: crossing keeps everything with a visible
// part inside, else what lies wholly inside and is visible. Hidden things come only drawn
// x-ray or on top; text, images, overlays, viewport labels, machining stocks and isocurves are
// left out. Every hit (see RectHit), sorted by item, kind and index; an exact item shown with
// no mesh has edges here, no faces. A rectangle wholly off the viewport, and a lost device,
// answer none. The library refuses a rectangle that is not finite and an unknown viewport in
// its own words.
func (v *View) PickRect(x, y, w, h float32, crossing bool, viewport uint32) ([]RectHit, error) {
	if err := v.refusal("cadaclysm_view_pick_rect"); err != nil {
		return nil, err
	}
	ask := func(capacity int) ([]C.CadaclysmViewRectHit, int) {
		buf := make([]C.CadaclysmViewRectHit, capacity)
		n := C.cv_pick_rect(v.lib.t, v.handle, C.uint32_t(viewport), C.float(x), C.float(y), C.float(w), C.float(h),
			C.bool(crossing), &buf[0], C.size_t(capacity))
		return buf, int(n)
	}
	buf, total := ask(64)
	if total == 0 && v.said() {
		return nil, v.failed() // this call's own refusal: the library cleared the error first
	}
	if total > len(buf) {
		// The count rule: asked again with a buffer of the total, never a cut list.
		buf, total = ask(total)
	}
	if total > len(buf) {
		total = len(buf)
	}
	hits := make([]RectHit, total)
	for k := range hits {
		hits[k] = RectHit{Item: uint32(buf[k].item), Kind: HitKind(buf[k].kind), Index: uint32(buf[k].index)}
	}
	return hits, nil
}

// PmiAt is the PMI item a pick (Pick, LastPick, a pick event) landed on (view ABI 1.35) -- a
// segment of a scene's PMI lines, its label, or what its highlight lights: that scene's Item
// and the PMI index, ok true; ok false for anything else.
func (v *View) PmiAt(p Pick) (item *Item, index uint32, ok bool, err error) {
	if err := v.refusal("cadaclysm_view_pmi_at"); err != nil {
		return nil, 0, false, err
	}
	segment := uint32(0xFFFFFFFF)
	if p.HasSegment {
		segment = p.Segment
	}
	var scene C.uint32_t
	at := uint32(C.cv_pmi_at(v.lib.t, v.handle, C.uint32_t(p.Item), C.uint32_t(segment), &scene))
	if at == PmiNone {
		return nil, 0, false, nil
	}
	return &Item{view: v, id: uint32(scene)}, at, true, nil
}

// ClearSnap hides the snap marker and drops any snap asked or answered and not yet read.
func (v *View) ClearSnap() error {
	return v.act("cadaclysm_view_clear_snap", func() { C.cv_clear_snap(v.lib.t, v.handle) })
}

// ItemCount is how many items are shown (view ABI 1.37): meshes, scenes, solids, lines, curves,
// points, text, images, stocks and overlays, whatever Item.Remove takes. What a scene's PMI
// draws is not counted.
func (v *View) ItemCount() (uint32, error) {
	if err := v.refusal("cadaclysm_view_item_count"); err != nil {
		return 0, err
	}
	return uint32(C.cv_item_count(v.lib.t, v.handle)), nil
}

// Items are the shown items in drawing order (view ABI 1.37): the scene's items as they were
// shown, then the overlays. Each is an Item for its id, as Show's answer is. The count is asked
// first and the list again if an item came between the two calls.
func (v *View) Items() ([]*Item, error) {
	if err := v.refusal("cadaclysm_view_items"); err != nil {
		return nil, err
	}
	for {
		total := int(C.cv_items(v.lib.t, v.handle, nil, 0))
		ids := make([]C.uint32_t, total+1)
		got := int(C.cv_items(v.lib.t, v.handle, &ids[0], C.uint32_t(total)))
		if got > total {
			continue
		}
		items := make([]*Item, got)
		for k := range items {
			items[k] = &Item{view: v, id: uint32(ids[k])}
		}
		return items, nil
	}
}

// Clear takes every item away in one call (view ABI 1.44), overlays too: a fresh start -- the
// next item shown is framed as a new view's first. The camera, style, lighting and viewports stay.
func (v *View) Clear() error {
	err := v.ok("cadaclysm_view_clear", func() C.bool { return C.cv_clear(v.lib.t, v.handle) })
	if err == nil {
		viewsMu.Lock()
		v.owners = map[uint32]any{}
		viewsMu.Unlock()
	}
	return err
}

// GridStyle is the ground grid's look (view ABI 1.37). Axes marks the two lines through the world origin; Step
// is the line spacing and Extent its half-size in world units, 0 for automatic (from the
// scene); Fit is how automatic values follow the scene: "steady" (also ""), "follow" (laid
// again as items come and go) or "hold" (kept as first laid).
type GridStyle struct {
	Axes         bool
	Step, Extent float64
	Fit          string
}

// SetGrid sets the ground grid's look. An unknown Fit is refused before C; the library refuses
// a negative or non-finite Step or Extent in its own words, and the render view library refuses
// the call.
func (v *View) SetGrid(g GridStyle) error {
	var fit C.uint32_t
	switch g.Fit {
	case "", "steady":
	case "follow":
		fit = C.CADACLYSM_VIEW_GRID_FIT_FOLLOW
	case "hold":
		fit = C.CADACLYSM_VIEW_GRID_FIT_HOLD
	default:
		return refused(fmt.Sprintf("SetGrid fit '%s': 'steady', 'follow' or 'hold'", g.Fit))
	}
	axes := C.uint32_t(0)
	if g.Axes {
		axes = 1
	}
	return v.ok("cadaclysm_view_set_grid_style", func() C.bool {
		return C.cv_set_grid_style(v.lib.t, v.handle, axes, C.double(g.Step), C.double(g.Extent), fit)
	})
}

// SetWorkPlane is the plane SnapGrid and SnapPlane snaps land on, in place of the ground
// grid: through origin, its grid lines along xAxis and across it, step apart (0: the ground
// grid's spacing). The axes need not be unit length, but must not be parallel.
func (v *View) SetWorkPlane(origin, xAxis, normal [3]float64, step float64) error {
	return v.ok("cadaclysm_view_set_work_plane", func() C.bool {
		return C.cv_set_work_plane(v.lib.t, v.handle, (*C.double)(unsafe.Pointer(&origin[0])),
			(*C.double)(unsafe.Pointer(&xAxis[0])), (*C.double)(unsafe.Pointer(&normal[0])), C.double(step))
	})
}

// ClearWorkPlane puts the ground grid back for SnapGrid and SnapPlane snaps.
func (v *View) ClearWorkPlane() error {
	return v.ok("cadaclysm_view_clear_work_plane", func() C.bool { return C.cv_clear_work_plane(v.lib.t, v.handle) })
}

// SetDoubleClickFrames is whether a double click frames what it hit (off by default: it is
// a pick answered with Clicks 2 and the camera stays). It applies where the view takes the
// pick itself (its own window, Pump, Run).
func (v *View) SetDoubleClickFrames(on bool) error {
	return v.act("cadaclysm_view_set_double_click_frames", func() {
		C.cv_set_double_click_frames(v.lib.t, v.handle, C.bool(on))
	})
}

// Focus moves the orbit point to point (as a Pick's Point): the eye keeps its direction and
// distance from it, so the camera moves sideways and does not turn. It leaves fly mode. A
// point not finite, or one while viewports are set, is the library's refusal.
func (v *View) Focus(point [3]float32) error {
	return v.ok("cadaclysm_view_focus", func() C.bool {
		return C.cv_focus(v.lib.t, v.handle, (*C.float)(unsafe.Pointer(&point[0])))
	})
}

// CameraLook is a viewport's camera in SetCamera's words (view ABI 1.40): its eye and what it
// looks at (world) and its screen up (unit).
type CameraLook struct {
	Eye, Target [3]float64
	Up          [3]float32
}

// SetCamera puts viewport `viewport`'s camera at eye looking at target (view ABI 1.40),
// keeping its kind and projection: an orbit camera orbits target at the eye's distance, a fly
// camera stands at eye, an ortho camera turns square to the view, centred on target, up its
// screen up (nil: +Y for a look along Z, else +Z; read only by an ortho camera). A value not
// finite, eye on target, a fixed camera and no such viewport are the library's refusal; the
// render view library refuses it.
func (v *View) SetCamera(eye, target [3]float64, up *[3]float32, viewport int) error {
	const call = "cadaclysm_view_look_at"
	if viewport < 0 {
		return refused(fmt.Sprintf("%s: viewport %d is negative", call, viewport))
	}
	var u *C.float
	if up != nil {
		u = (*C.float)(unsafe.Pointer(&up[0]))
	}
	return v.ok(call, func() C.bool {
		return C.cv_look_at(v.lib.t, v.handle, C.uint32_t(viewport), (*C.double)(unsafe.Pointer(&eye[0])),
			(*C.double)(unsafe.Pointer(&target[0])), u)
	})
}

// Camera reports viewport `viewport`'s camera in SetCamera's words (view ABI 1.40): its eye,
// what it looks at and its screen up. A viewport past the last is the library's refusal.
func (v *View) Camera(viewport int) (CameraLook, error) {
	const call = "cadaclysm_view_looking_at"
	var look CameraLook
	if viewport < 0 {
		return look, refused(fmt.Sprintf("%s: viewport %d is negative", call, viewport))
	}
	err := v.ok(call, func() C.bool {
		return C.cv_looking_at(v.lib.t, v.handle, C.uint32_t(viewport), (*C.double)(unsafe.Pointer(&look.Eye[0])),
			(*C.double)(unsafe.Pointer(&look.Target[0])), (*C.float)(unsafe.Pointer(&look.Up[0])))
	})
	return look, err
}

// Project reports where world point `point` is on viewport `viewport` (view ABI 1.44): its
// pixel {x, y} in physical pixels from the viewport's top left, y down -- the pixel Pick reads
// at the point -- as the next frame draws it. Not clipped to the viewport; nil (and no error)
// behind the eye. A viewport past the last or a point not finite is the library's refusal.
func (v *View) Project(point [3]float64, viewport int) (*[2]float64, error) {
	const call = "cadaclysm_view_project_in"
	if viewport < 0 {
		return nil, refused(fmt.Sprintf("%s: viewport %d is negative", call, viewport))
	}
	var pixel [2]float64
	err := v.ok(call, func() C.bool {
		return C.cv_project_in(v.lib.t, v.handle, C.uint32_t(viewport), (*C.double)(unsafe.Pointer(&point[0])),
			(*C.double)(unsafe.Pointer(&pixel[0])))
	})
	if err != nil {
		return nil, err
	}
	if math.IsNaN(pixel[0]) || math.IsNaN(pixel[1]) {
		return nil, nil
	}
	return &pixel, nil
}

// Navigation is how a left drag moves the camera. A fly key (W, A, S, D, E, Q) sent through
// Input enters fly mode and it stays after the key is let go; Tab toggles it; Frame,
// Standard and Focus leave it.
func (v *View) Navigation() (Navigation, error) {
	if err := v.refusal("cadaclysm_view_navigation"); err != nil {
		return NavigationOrbit, err
	}
	return Navigation(C.cv_navigation(v.lib.t, v.handle)), nil
}

// Draw draws one frame.
func (v *View) Draw() error {
	err := v.ok("cadaclysm_view_draw", func() C.bool { return C.cv_draw(v.lib.t, v.handle) })
	if err == nil {
		v.drawn = 1
	}
	return err
}

// SetLod sets the levels of detail, as Python's View.set_lod: parts of minTriangles or more (0:
// the library's default, 2,048) get coarser levels, and a moving frame draws as motion
// says -- "detailed" or "smooth" (see WakeMs); "" turns them off (the default).
func (v *View) SetLod(motion string, minTriangles uint32) error {
	if motion == "" {
		return v.ok("cadaclysm_view_set_lod", func() C.bool { return C.cv_set_lod(v.lib.t, v.handle, nil) })
	}
	lod := C.CadaclysmViewLod{}
	lod.size = C.uint32_t(unsafe.Sizeof(lod))
	lod.min_triangles = C.uint32_t(minTriangles)
	switch motion {
	case "detailed":
		lod.motion = C.CADACLYSM_VIEW_LOD_DETAILED
	case "smooth":
		lod.motion = C.CADACLYSM_VIEW_LOD_SMOOTH
	default:
		return refused(fmt.Sprintf("motion '%s': one of detailed, smooth or none", motion))
	}
	return v.ok("cadaclysm_view_set_lod", func() C.bool { return C.cv_set_lod(v.lib.t, v.handle, &lod) })
}

// WakeMs is how many milliseconds until NeedsDraw turns true by itself (a resting frame
// refining the picture; 0: one is owed now); coming false when none is.
func (v *View) WakeMs() (ms uint32, coming bool, err error) {
	if err := v.refusal("cadaclysm_view_wake_ms"); err != nil {
		return 0, false, err
	}
	got := uint32(C.cv_wake_ms(v.lib.t, v.handle))
	if got == math.MaxUint32 {
		return 0, false, nil
	}
	return got, true, nil
}

func camera(c *C.CadaclysmViewCamera, p *C.CadaclysmViewPick, yUp bool) Camera {
	var out Camera
	for i := 0; i < 3; i++ {
		out.Eye[i], out.Target[i], out.Up[i] = float32(c.eye[i]), float32(c.target[i]), float32(c.up[i])
	}
	out.Orthographic = c.orthographic != 0
	var az, el C.double
	y := C.int(0)
	if yUp {
		y = 1
	}
	C.cvl_angles(c, y, &az, &el)
	out.Azimuth, out.Elevation = float64(az), float64(el)
	if p.item != 0 || p.viewport_label >= 0 {
		pick := pickOf(p)
		out.Pick = &pick
	}
	return out
}

// Run blocks until the window is closed: the camera it was left at, and the last pick.
// The window is then closed (as Python's run): every call but Close refuses.
func (v *View) Run() (Camera, error) {
	if err := v.refusal("cadaclysm_view_run"); err != nil {
		return Camera{}, err
	}
	c := C.CadaclysmViewCamera{}
	c.size = C.uint32_t(unsafe.Sizeof(c))
	p := C.CadaclysmViewPick{}
	p.viewport_label = -1
	p.segment = 0xFFFFFFFF // 1.30: no wire
	p.size = C.uint32_t(unsafe.Sizeof(p))
	if !bool(C.cv_run(v.lib.t, v.handle, &c, &p)) {
		return Camera{}, v.failed()
	}
	v.markClosed()
	return camera(&c, &p, v.yUp), nil
}

// RunWith runs the window on this goroutine, handing each input event to onEvent as the
// window handles it (view ABI 1.26); returning false closes the window and ends the run. The
// callback may change the scene or the camera: it is called between pumps, never from inside
// the library. The close event is handed over last when the window closes by itself (Escape,
// its close button). As Run: the camera the window closed on and the last pick, and the
// window is then closed.
func (v *View) RunWith(onEvent func(InputEvent) bool) (Camera, error) {
	if err := v.liveRefusal("cadaclysm_view_pump"); err != nil {
		return Camera{}, err
	}
	if onEvent == nil {
		return Camera{}, refused("run: no callback")
	}
	var closedOn *Camera
	var picked *Pick
	stopping := false
	for closedOn == nil {
		state := C.uint32_t(C.CADACLYSM_VIEW_CLOSED)
		if !v.closed {
			state = C.cv_pump(v.lib.t, v.handle, 16)
		}
		if state != C.CADACLYSM_VIEW_OPEN && state != C.CADACLYSM_VIEW_CLOSED {
			return Camera{}, v.failed()
		}
		for closedOn == nil {
			e, ok, err := v.NextEvent()
			if err != nil {
				return Camera{}, err
			}
			if !ok {
				break
			}
			if e.Kind == InputEventPick {
				picked = e.Pick
			}
			if e.Kind == InputEventClose {
				closedOn = e.Camera
				if !stopping {
					onEvent(e)
				}
			} else if !stopping && !onEvent(e) {
				stopping = true
				if err := v.CloseWindow(); err != nil {
					return Camera{}, err
				}
			}
		}
		if state == C.CADACLYSM_VIEW_CLOSED && closedOn == nil {
			return Camera{}, refused("run: the window closed with no close event")
		}
	}
	// The answer the last click left for LastPick, taken as Run takes it; else the last pick
	// event's.
	raw := C.CadaclysmViewPick{}
	raw.viewport_label = -1
	raw.segment = 0xFFFFFFFF // 1.30: no wire
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	if C.cv_pick_result(v.lib.t, v.handle, &raw) {
		picked = nil
		if raw.item != 0 || raw.viewport_label >= 0 {
			pick := pickOf(&raw)
			picked = &pick
		}
	}
	v.markClosed()
	out := *closedOn
	out.Pick = picked
	return out, nil
}

// NextEvent is the oldest input event the view's own window handled and has not handed out
// yet (view ABI 1.26), without waiting: ok is false while none waits. Read them between
// Pumps, or let RunWith hand them over. A view in a host's window, or offscreen, queues
// nothing. Still answers once the window has closed. A failure other than "no event" is the
// library's own message.
func (v *View) NextEvent() (e InputEvent, ok bool, err error) {
	if err := v.liveRefusal("cadaclysm_view_next_event"); err != nil {
		return InputEvent{}, false, err
	}
	raw := C.CadaclysmViewInputEvent{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.pick_viewport_label = -1 // the none values (1.28, 1.30), should the library leave them
	raw.pick_segment = 0xFFFFFFFF
	if C.cv_next_event(v.lib.t, v.handle, &raw) {
		e, err := inputEventOf(&raw, v.yUp)
		if err != nil {
			return InputEvent{}, false, err
		}
		return e, true, nil
	}
	said := C.GoString(C.cv_last_error(v.lib.t))
	if said != "" && !strings.HasSuffix(said, "no event") {
		return InputEvent{}, false, refused(said)
	}
	return InputEvent{}, false, nil
}

// CloseWindow closes the view's own window as its close button does (view ABI 1.26): Closed
// turns true, a close event is queued and a loop around Pump ends; Close still owes the
// destroy. Nothing for a window already closed; a view in a host's window, or offscreen, has
// none to close: the library's refusal.
func (v *View) CloseWindow() error {
	if err := v.liveRefusal("cadaclysm_view_close"); err != nil {
		return err
	}
	if v.closed {
		return nil
	}
	if !bool(C.cv_close(v.lib.t, v.handle)) {
		return v.failed()
	}
	v.markClosed()
	return nil
}

// Size is what Image reads, in physical pixels.
func (v *View) Size() (width, height uint32, err error) {
	var w, h C.uint32_t
	if err := v.ok("cadaclysm_view_size", func() C.bool { return C.cv_size(v.lib.t, v.handle, &w, &h) }); err != nil {
		return 0, 0, err
	}
	return uint32(w), uint32(h), nil
}

// Image draws one frame at the view's current size and reads it back.
func (v *View) Image() (*image.RGBA, error) {
	w, h, err := v.Size()
	if err != nil {
		return nil, err
	}
	if _, err := pixelBytes(w, h, "image"); err != nil {
		return nil, err
	}
	img := image.NewRGBA(image.Rect(0, 0, int(w), int(h)))
	at := &standInU8[0]
	if len(img.Pix) > 0 {
		at = (*C.uint8_t)(unsafe.Pointer(&img.Pix[0]))
	}
	if err := v.ok("cadaclysm_view_image", func() C.bool {
		return C.cv_image(v.lib.t, v.handle, at, C.size_t(len(img.Pix)))
	}); err != nil {
		return nil, err
	}
	return img, nil
}

// Save writes Image as a PNG.
func (v *View) Save(path string) error {
	img, err := v.Image()
	if err != nil {
		return err
	}
	cp := C.CString(path)
	defer C.free(unsafe.Pointer(cp))
	var msg [C.CVL_ERROR]C.char
	at := &standInU8[0]
	if len(img.Pix) > 0 {
		at = (*C.uint8_t)(unsafe.Pointer(&img.Pix[0]))
	}
	b := img.Bounds()
	if C.cvl_write_png(cp, at, C.uint32_t(b.Dx()), C.uint32_t(b.Dy()), &msg[0], C.CVL_ERROR) == 0 {
		return refused(C.GoString(&msg[0]))
	}
	return nil
}

// Event is a host's input, as CadaclysmViewEvent's fields (Kind: CADACLYSM_VIEW_EVENT_*).
// KeyDown is a key event's direction: false is the key going up.
type Event struct {
	Kind, PointerID, Pointer, Button uint32
	Shift                            bool
	X, Y, WheelY                     float32
	Key                              string
	KeyDown                          bool
	TimeMS                           float64
}

// Input hands the view's gesture handler an event: the CADACLYSM_VIEW_INPUT_* bits. On a
// window of the view's own the close bit (Escape) closes it, as the user closing it does;
// Close still owes the destroy.
func (v *View) Input(e Event) (uint32, error) {
	if err := v.refusal("cadaclysm_view_input"); err != nil {
		return 0, err
	}
	raw := C.CadaclysmViewEvent{}
	raw.size = C.uint32_t(unsafe.Sizeof(raw))
	raw.kind, raw.pointer_id, raw.pointer, raw.button = C.uint32_t(e.Kind), C.uint32_t(e.PointerID), C.uint32_t(e.Pointer), C.uint32_t(e.Button)
	if e.Shift {
		raw.shift = 1
	}
	raw.x, raw.y, raw.wheel_y = C.float(e.X), C.float(e.Y), C.float(e.WheelY)
	if e.Key != "" {
		k := C.CString(e.Key)
		defer C.free(unsafe.Pointer(k))
		raw.key = k
	}
	if e.KeyDown {
		raw.key_down = 1
	}
	raw.time_ms = C.double(e.TimeMS)
	bits := uint32(C.cv_input(v.lib.t, v.handle, &raw))
	if bits == 0 && v.said() {
		return 0, v.failed()
	}
	if bits&C.CADACLYSM_VIEW_INPUT_CLOSE != 0 && v.own {
		v.markClosed()
	}
	return bits, nil
}

// Resize sets the view's size in physical pixels.
func (v *View) Resize(width, height uint32) error {
	return v.ok("cadaclysm_view_resize", func() C.bool {
		return C.cv_resize(v.lib.t, v.handle, C.uint32_t(width), C.uint32_t(height))
	})
}

// Stats is what the view has drawn (cadaclysm_view_stats, 1.25): an FPS counter read from it
// stays right while the scene is still.
func (v *View) Stats() (Stats, error) {
	out := (*C.CadaclysmViewStats)(C.calloc(1, C.size_t(unsafe.Sizeof(C.CadaclysmViewStats{}))))
	defer C.free(unsafe.Pointer(out))
	out.size = C.uint32_t(unsafe.Sizeof(*out))
	if err := v.ok("cadaclysm_view_stats", func() C.bool { return C.cv_stats(v.lib.t, v.handle, out) }); err != nil {
		return Stats{}, err
	}
	return Stats{FramesDrawn: uint64(out.frames_drawn), LastFrameMs: float32(out.last_frame_ms), LastGpuMs: float32(out.last_gpu_ms),
		Triangles: uint64(out.triangles), DrawCalls: uint32(out.draw_calls)}, nil
}

// NeedsDraw is whether the view owes a frame.
func (v *View) NeedsDraw() (bool, error) {
	if err := v.refusal("cadaclysm_view_needs_draw"); err != nil {
		return false, err
	}
	return bool(C.cv_needs_draw(v.lib.t, v.handle)), nil
}

// Pump handles the events of every open window of this thread's own (New, on the wgpu
// library), draws what is owed, waits at most timeout (negative: none; capped at
// 2^32-1 ms): the number of such windows of every goroutine still open -- for a program's
// own loop. Call it from the goroutine that made the windows. As Python's pump: with none
// of this thread's own it just waits timeout, so a loop around it does not spin; a window
// whose pump failed stays open; every window is pumped before the first failure is
// returned.
func Pump(timeout time.Duration) (int, error) {
	ms := uint32(0)
	if timeout > 0 {
		if timeout/time.Millisecond >= math.MaxUint32 {
			ms = math.MaxUint32
		} else {
			ms = uint32(timeout / time.Millisecond)
		}
	}
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	me := thread()
	viewsMu.Lock()
	var alive []*View
	for _, v := range views {
		if v.pumped && v.handle != nil && !v.closed && v.thread == me {
			alive = append(alive, v)
		}
	}
	viewsMu.Unlock()
	var first error
	if len(alive) == 0 {
		if ms > 0 {
			time.Sleep(time.Duration(ms) * time.Millisecond)
		}
	} else {
		for i, v := range alive {
			wait := C.uint32_t(0)
			if i == 0 {
				wait = C.uint32_t(ms)
			}
			switch C.cv_pump(v.lib.t, v.handle, wait) {
			case C.CADACLYSM_VIEW_OPEN:
			case C.CADACLYSM_VIEW_CLOSED:
				v.markClosed()
			default:
				if first == nil {
					first = v.failed()
				}
			}
		}
	}
	viewsMu.Lock()
	open := 0
	for _, v := range views {
		if v.pumped && v.handle != nil && !v.closed {
			open++
		}
	}
	viewsMu.Unlock()
	return open, first
}

// same is owner == o, for owners whose type can be compared.
func same(owner, o any) bool {
	if o == nil || reflect.TypeOf(o) != reflect.TypeOf(owner) || !reflect.TypeOf(o).Comparable() {
		return false
	}
	return o == owner
}

// Release removes every item showing owner (a Scene or a Solid shown by handle) from the
// views of the calling goroutine's thread -- a view whose window the user closed is closed
// now, the Close it owed anyway -- before owner's handle is freed: Scene.Close calls it
// first. A view of another thread cannot be called from this one, so when one still shows
// owner this returns Python's refusal after this thread's views are done, and the caller
// keeps owner open (it leaks rather than crashes).
func Release(owner any) error {
	if owner == nil {
		return nil
	}
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	me := thread()
	type shown struct {
		v   *View
		ids []uint32
	}
	var mine []shown
	foreign := 0
	viewsMu.Lock()
	for _, v := range views {
		if v.handle == nil {
			continue
		}
		var ids []uint32
		for id, o := range v.owners {
			if same(owner, o) {
				ids = append(ids, id)
			}
		}
		if len(ids) == 0 {
			continue
		}
		if v.thread != me {
			foreign++
		} else {
			mine = append(mine, shown{v, ids})
		}
	}
	viewsMu.Unlock()
	for _, s := range mine {
		if s.v.closed {
			s.v.Close()
			continue
		}
		for _, id := range s.ids {
			C.cv_remove(s.v.lib.t, s.v.handle, C.uint32_t(id))
			s.v.forget(id)
		}
	}
	if foreign > 0 {
		return refused(fmt.Sprintf("%d view(s) made on another thread still show this -- close them from their own "+
			"thread first; it stays open until then", foreign))
	}
	return nil
}

// ---- Show/View on the objects ---------------------------------------------------------

// ShowOptions are Show/View's keywords, as Python's; nil or zero values are the defaults.
// View is front, back, left, right, top, bottom or iso ("": iso); Azimuth/Elevation
// (radians) override it; Zoom is a multiple of the fit (0: the fit); Up "y" or "z" ("": the scene's
// own up axis, "z" for a solid); NoEdges hides the B-rep edges; Width and Height are the
// window's (0: the library's); Hint is the terminal's graphics protocol for this draw;
// Title ("": the scene's file name, "Solid" for a solid); Tolerance is a solid's (0: 0.05)
// and refused for a Scene, Node or Pose, which is drawn at the tolerance it was read with.
type ShowOptions struct {
	View               string
	Azimuth, Elevation *float64
	Zoom               float64
	Up                 string
	NoEdges            bool
	Width, Height      uint32
	Hint, Title        string
	Tolerance          float64
}

// Focus narrows a scene to one node: every node in Hide hidden (the siblings along the
// path from the node's root down to it), Node framed.
type Focus struct {
	Node uint32
	Hide []uint32
}

// draw is show()/view() on an object: a fresh view of it (cvl_draw_object). The wgpu
// library runs its window for both; any other prints a still for Show (interactive false)
// and runs for View. cvl_draw_object flushes C stdio first, as Python flushes before a
// still; Go's own os.Stdout and os.Stderr are unbuffered, so nothing of Go's waits.
func draw(solid, scene unsafe.Pointer, tolerance float64, transforms [][16]float64, label, defaultUp string,
	focus *Focus, o *ShowOptions, interactive bool) (Camera, error) {
	if o == nil {
		o = &ShowOptions{}
	}
	up := o.Up
	if up == "" {
		up = defaultUp
	}
	if up != "y" && up != "z" {
		return Camera{}, refused(fmt.Sprintf("up '%s': 'y' or 'z'", up))
	}
	posedCount, err := count(len(transforms), "node_transforms")
	if err != nil {
		return Camera{}, err
	}
	node := C.uint32_t(C.CVL_NO_NODE)
	hide := &standInU32[0]
	var hideCount C.uint32_t
	if focus != nil {
		node = C.uint32_t(focus.Node)
		hide = uint32s(focus.Hide)
		if hideCount, err = count(len(focus.Hide), "hide"); err != nil {
			return Camera{}, err
		}
	}
	lib, err := Current()
	if err != nil {
		return Camera{}, err
	}
	cs := C.CvlShow{}
	var strs []*C.char
	cstr := func(s string) *C.char {
		if s == "" {
			return nil
		}
		c := C.CString(s)
		strs = append(strs, c)
		return c
	}
	defer func() {
		for _, c := range strs {
			C.free(unsafe.Pointer(c))
		}
	}()
	title := o.Title
	if title == "" {
		title = label
	}
	cs.view, cs.title, cs.hint = cstr(o.View), cstr(title), cstr(o.Hint)
	cs.width, cs.height = C.uint32_t(o.Width), C.uint32_t(o.Height)
	if up == "y" {
		cs.y_up = 1
	}
	cs.azimuth, cs.elevation = C.double(math.NaN()), C.double(math.NaN())
	if o.Azimuth != nil {
		cs.azimuth = C.double(*o.Azimuth)
	}
	if o.Elevation != nil {
		cs.elevation = C.double(*o.Elevation)
	}
	cs.zoom = C.double(o.Zoom)
	if !o.NoEdges {
		cs.edges = 1
	}
	cs.no_display = noDisplay
	var posed *C.double // nil: no pose
	if transforms != nil {
		posed = &standInF64[0]
		if len(transforms) > 0 {
			posed = (*C.double)(unsafe.Pointer(&transforms[0][0]))
		}
	}
	c := C.CadaclysmViewCamera{}
	c.size = C.uint32_t(unsafe.Sizeof(c))
	p := C.CadaclysmViewPick{}
	p.viewport_label = -1
	p.segment = 0xFFFFFFFF // 1.30: no wire
	p.size = C.uint32_t(unsafe.Sizeof(p))
	mode := C.int(0)
	if interactive {
		mode = 1
	}
	defaultView := cstr("iso")
	var msg [C.CVL_ERROR]C.char
	runtime.LockOSThread() // the view lives and dies inside the call, on this thread
	defer runtime.UnlockOSThread()
	if C.cv_draw_object(lib.t, mode, defaultView, solid, C.double(tolerance), scene, posed, posedCount, hide, hideCount,
		node, &cs, &c, &p, &msg[0], C.CVL_ERROR) == 0 {
		return Camera{}, refused(C.GoString(&msg[0]))
	}
	return camera(&c, &p, up == "y"), nil
}

// noTolerance is Python's refusal of a tolerance for a document, in Go's method names.
func noTolerance(kind string, o *ShowOptions, interactive bool) error {
	if o == nil || o.Tolerance == 0 {
		return nil
	}
	call := ".Show"
	if interactive {
		call = ".View"
	}
	return refused(kind + call + " takes no tolerance: a document is drawn at the tolerance it was read with")
}

// DrawSolid is Solid.Show (interactive false) and Solid.View (true).
func DrawSolid(s Solid, o *ShowOptions, interactive bool) (Camera, error) {
	h := s.SolidHandle()
	if h == nil {
		return Camera{}, refused("solid: closed")
	}
	defer runtime.KeepAlive(s)
	tolerance := 0.05
	if o != nil && o.Tolerance != 0 {
		tolerance = o.Tolerance
	}
	return draw(h, nil, tolerance, nil, "Solid", "z", nil, o, interactive)
}

// DrawScene is Scene.Show/View and, with a Focus, Node.Show/View: label is the window's
// title (the file's name), defaultUp the scene's own up axis.
func DrawScene(s Scene, label, defaultUp string, focus *Focus, o *ShowOptions, interactive bool) (Camera, error) {
	kind := "Scene"
	if focus != nil {
		kind = "Node"
	}
	if err := noTolerance(kind, o, interactive); err != nil {
		return Camera{}, err
	}
	h := s.SceneHandle()
	if h == nil {
		return Camera{}, refused(label + ": the scene is closed")
	}
	defer runtime.KeepAlive(s)
	return draw(nil, h, 0, nil, label, defaultUp, focus, o, interactive)
}

// DrawPose is Pose.Show/View: the scene by handle, every node at its posed transform
// (cadaclysm_view_set_node_transforms), as Python's Pose.show.
func DrawPose(s Scene, label, defaultUp string, transforms [][16]float64, o *ShowOptions, interactive bool) (Camera, error) {
	if err := noTolerance("Pose", o, interactive); err != nil {
		return Camera{}, err
	}
	h := s.SceneHandle()
	if h == nil {
		return Camera{}, refused(label + ": the scene is closed")
	}
	defer runtime.KeepAlive(s)
	if transforms == nil {
		transforms = [][16]float64{} // a pose: reaches the library, which refuses a wrong count
	}
	return draw(nil, h, 0, transforms, label, defaultUp, nil, o, interactive)
}
