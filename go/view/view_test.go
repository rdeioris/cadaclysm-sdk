package view_test

import (
	"bytes"
	"encoding/binary"
	"errors"
	"fmt"
	"image"
	"image/color"
	"image/png"
	"math"
	"os"
	"path/filepath"
	"reflect"
	"regexp"
	"runtime"
	"strconv"
	"strings"
	"testing"
	"time"
	"unsafe"
	"weak"

	"github.com/rdeioris/cadaclysm-sdk/go/blacksmith"
	"github.com/rdeioris/cadaclysm-sdk/go/cadaclysm"
	"github.com/rdeioris/cadaclysm-sdk/go/view"
	"github.com/rdeioris/cadaclysm-sdk/go/view/internal/viewrig"
)

func skipOrFail(t *testing.T, err error) {
	t.Helper()
	if os.Getenv("CADACLYSM_REQUIRE_WGPU") != "" {
		t.Fatalf("CADACLYSM_REQUIRE_WGPU is set, but: %v", err)
	}
	t.Skipf("no GPU view here: %v", err)
}

func useTerminal(t *testing.T) *view.Library {
	t.Helper()
	lib, err := view.UseTerminal()
	if err != nil {
		if os.Getenv("CADACLYSM_REQUIRE_TERMINAL") == "1" {
			t.Fatalf("CADACLYSM_REQUIRE_TERMINAL=1, but: %v", err)
		}
		t.Skipf("no terminal library here: %v", err)
	}
	return lib
}

// mechanism is samples/mechanism-solid.stp: a nested node, and mechanism states to pose.
func mechanism(t *testing.T) string {
	t.Helper()
	// The repository tree first, then the SDK layout (go/ and samples/ side by side).
	repo := filepath.Join("..", "..", "..", "..", "..", "samples", "mechanism-solid.stp")
	sdk := filepath.Join("..", "..", "samples", "mechanism-solid.stp")
	for _, path := range []string{repo, sdk} {
		if _, err := os.Stat(path); err == nil {
			return path
		}
	}
	if os.Getenv("CADACLYSM_SAMPLES_OPTIONAL") != "" {
		t.Skip("samples/mechanism-solid.stp is missing")
	}
	t.Fatalf("samples/mechanism-solid.stp is missing (a worktree: scripts/link-samples.py)")
	return ""
}

// nestedLeaf is a node below a root, with no children, that has geometry.
func nestedLeaf(scene *cadaclysm.Scene) *cadaclysm.Node {
	for _, n := range scene.Nodes() {
		if n.Parent() != nil && len(n.Children()) == 0 && n.CanMesh() {
			return n
		}
	}
	return nil
}

func differing(a, b *image.RGBA) int {
	n := 0
	for i := 0; i+3 < len(a.Pix) && i+3 < len(b.Pix); i += 4 {
		if a.Pix[i] != b.Pix[i] || a.Pix[i+1] != b.Pix[i+1] || a.Pix[i+2] != b.Pix[i+2] || a.Pix[i+3] != b.Pix[i+3] {
			n++
		}
	}
	return n
}

func message(err error) string {
	if err == nil {
		return "<accepted>"
	}
	return err.Error()
}

func TestTheTerminalLoadsAndRefusesAnOffscreenView(t *testing.T) {
	lib := useTerminal(t)
	if !lib.IsTerminal() || lib.IsWgpu() {
		t.Fatalf("the terminal library is %q", lib.Name)
	}
	if v, err := view.Offscreen(64, 64, nil); err == nil {
		v.Close()
		t.Fatal("the terminal made an offscreen view")
	}
}

func TestAMissingLibraryIsRefusedWithTheContractsMessage(t *testing.T) {
	dir := t.TempDir()
	_, err := view.FindForTest("cadaclysm_view_absent", "CADACLYSM_VIEW_ABSENT_LIBRARY", "terminal", []string{dir})
	if err == nil {
		t.Fatal("found a library that does not exist")
	}
	m := err.Error()
	if !strings.HasPrefix(m, "no view library: the terminal library was not found (searched: ") ||
		!strings.Contains(m, dir) ||
		!strings.HasSuffix(m, "-- reinstall cadaclysm, set CADACLYSM_VIEW_ABSENT_LIBRARY to the library, or set CADACLYSM_VIEW") {
		t.Fatalf("message: %s", m)
	}
}

func TestTheDefaultIsTheGpuWindowOnWindowsAndTheTerminalElsewhereEachFallingBack(t *testing.T) {
	const tv, wv = "CADACLYSM_VIEW_ABSENT_T_LIBRARY", "CADACLYSM_VIEW_ABSENT_W_LIBRARY"
	file := func(stem string) string {
		switch runtime.GOOS {
		case "windows":
			return stem + ".dll"
		case "darwin":
			return "lib" + stem + ".dylib"
		}
		return "lib" + stem + ".so"
	}
	tfile, wfile := file("cadaclysm_view_absent_t"), file("cadaclysm_view_absent_w")
	root := t.TempDir()
	dir := func(name string, files ...string) string {
		d := filepath.Join(root, name)
		if err := os.Mkdir(d, 0o755); err != nil {
			t.Fatal(err)
		}
		for _, f := range files {
			if err := os.WriteFile(filepath.Join(d, f), []byte("x"), 0o644); err != nil {
				t.Fatal(err)
			}
		}
		return d
	}
	both, wonly, tonly, none := dir("both", tfile, wfile), dir("w", wfile), dir("t", tfile), dir("none")
	t.Setenv(tv, "")
	t.Setenv(wv, "")
	find := func(windows bool, d string) (string, error) {
		return view.FindEitherForTest(windows, "cadaclysm_view_absent_t", tv, "cadaclysm_view_absent_w", wv, []string{d})
	}
	for _, c := range []struct {
		windows bool
		dir     string
		want    string
	}{
		{true, both, wfile}, {true, wonly, wfile}, {true, tonly, tfile},
		{false, both, tfile}, {false, tonly, tfile}, {false, wonly, wfile},
	} {
		got, err := find(c.windows, c.dir)
		if err != nil || filepath.Clean(got) != filepath.Join(c.dir, c.want) {
			t.Errorf("windows %v, %s: %q %v; want %s", c.windows, filepath.Base(c.dir), got, err, c.want)
		}
	}
	// Neither: one message naming both searches in the order tried, and how to fix it.
	for _, windows := range []bool{true, false} {
		_, err := find(windows, none)
		m := message(err)
		if !strings.HasPrefix(m, "no view library: neither "+wfile+" nor the terminal library was found (searched: ") ||
			!strings.HasSuffix(m, ") -- reinstall cadaclysm, set "+wv+" or "+tv+" to a library, or set CADACLYSM_VIEW") {
			t.Fatalf("message: %s", m)
		}
		first, second := tfile, wfile
		if windows {
			first, second = wfile, tfile
		}
		searched := m[strings.Index(m, "(searched: "):]
		semi := strings.Index(searched, "; ")
		if i, j := strings.Index(searched, first), strings.Index(searched, second); semi < 0 || i < 0 || i > semi || j < semi {
			t.Fatalf("windows %v: the searches are not in the order tried: %s", windows, m)
		}
	}
	// A variable naming nothing is its own error, not a reason to fall back.
	missing := filepath.Join(root, "missing")
	t.Setenv(wv, missing)
	if _, err := find(true, tonly); message(err) != wv+"="+missing+" names nothing that exists" {
		t.Errorf("windows, a wrong wgpu variable: %s", message(err))
	}
	t.Setenv(wv, "")
	t.Setenv(tv, missing)
	if _, err := find(false, wonly); message(err) != tv+"="+missing+" names nothing that exists" {
		t.Errorf("elsewhere, a wrong terminal variable: %s", message(err))
	}
}

func TestTheLodStructIsTwelveBytes(t *testing.T) {
	size, minTriangles, motion := view.LodLayoutForTest()
	if size != 12 || minTriangles != 4 || motion != 8 {
		t.Fatalf("CadaclysmViewLod: size %d, min_triangles at %d, motion at %d; want 12, 4, 8", size, minTriangles, motion)
	}
}

func TestOccludedStyleRoundTrips(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	grey := [3]float32{0.5, 0.5, 0.5}
	if err := v.SetOccludedStyle(view.OccludedStyle{Dash: 10, Gap: 5, Dim: 0.25, Colour: &grey}); err != nil {
		t.Fatal(err)
	}
	s, err := v.OccludedStyle()
	if err != nil || s.Dash != 10 || s.Colour == nil || *s.Colour != grey {
		t.Fatalf("got %+v, %v", s, err)
	}
	if err := v.SetOccludedStyle(view.OccludedStyle{Dim: 1.5}); err == nil {
		t.Fatal("dim 1.5 accepted")
	}
	if err := v.SetOccludedStyle(view.OccludedStyle{}); err != nil {
		t.Fatal(err)
	}
	if s, _ := v.OccludedStyle(); s != view.DefaultOccludedStyle() {
		t.Fatalf("zero value is the default, got %+v", s)
	}
}

// 1.23's line colours: a view-wide colour read back, an item's own curve colour drawn on its
// segment and cleared with nil.
func TestLineColoursDrawAndClear(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if err := v.SetIsocurveColour("#00ff00", true); err != nil {
		t.Fatal(err)
	}
	if s, err := v.IsocurveColour(); err != nil || !s.FromPart || s.Colour != [3]float32{0, 1, 0} {
		t.Fatalf("got %+v, %v", s, err)
	}
	if s, err := v.CurveColour(); err != nil || !s.FromPart {
		t.Fatalf("curves follow their part by default: %+v, %v", s, err)
	}
	if err := v.SetEdgeColour("#202020", false); err != nil {
		t.Fatal(err)
	}
	line, err := v.ShowLines([]float32{-0.8, 0, 0, 0.8, 0, 0}, "red")
	if err != nil {
		t.Fatal(err)
	}
	if err := v.Standard("top"); err != nil {
		t.Fatal(err)
	}
	if err := line.Frame(); err != nil {
		t.Fatal(err)
	}
	greens := func() int {
		img, err := v.Image()
		if err != nil {
			t.Fatal(err)
		}
		n := 0
		for k := 0; k < len(img.Pix); k += 4 {
			if img.Pix[k+1] > 150 && img.Pix[k] < 100 && img.Pix[k+2] < 100 {
				n++
			}
		}
		return n
	}
	if n := greens(); n != 0 {
		t.Fatalf("%d green pixels before any line colour", n)
	}
	if err := line.SetCurveColour("lime"); err != nil {
		t.Fatal(err)
	}
	if greens() == 0 {
		t.Fatal("the segment's curve colour did not draw")
	}
	if err := line.SetCurveColour(nil); err != nil {
		t.Fatal(err)
	}
	if n := greens(); n != 0 {
		t.Fatalf("%d green pixels after clearing", n)
	}
}

// 1.31's clip planes on the real library: a capped, hatched plane read back with its normal
// made unit length, a plain one with the defaults, a refusal that changes nothing, a clear.
func TestClipPlanesRoundTrip(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if view.ClipPlanes != 6 {
		t.Fatalf("%d slots", view.ClipPlanes)
	}
	if p, err := v.ClipPlane(0); p != nil || err != nil {
		t.Fatalf("a new view's slot 0: %+v, %v", p, err)
	}
	red, black := [3]float32{1, 0, 0}, [3]float32{0, 0, 0}
	want := view.NewClipPlane([3]float64{1, 2, 3}, [3]float64{0, 0, 2})
	want.Cap, want.Hatch = &red, &black
	want.HatchAngle, want.HatchSpacing, want.HatchWidth = 0.5, 0.5, 2
	if err := v.SetClipPlane(0, want); err != nil {
		t.Fatal(err)
	}
	got, err := v.ClipPlane(0)
	if err != nil || got == nil {
		t.Fatalf("slot 0: %+v, %v", got, err)
	}
	want.Normal = [3]float64{0, 0, 1}
	if got.Point != want.Point || got.Normal != want.Normal || got.Cap == nil || *got.Cap != red ||
		got.Hatch == nil || *got.Hatch != black || got.HatchAngle != 0.5 || got.HatchSpacing != 0.5 || got.HatchWidth != 2 {
		t.Fatalf("slot 0: %+v", got)
	}
	plain := view.NewClipPlane([3]float64{0, 0, 0}, [3]float64{1, 0, 0})
	if err := v.SetClipPlane(5, plain); err != nil {
		t.Fatal(err)
	}
	if got, err := v.ClipPlane(5); err != nil || got == nil || *got != plain {
		t.Fatalf("slot 5: %+v, %v, want the defaults %+v", got, err, plain)
	}
	hatchOnly := view.NewClipPlane([3]float64{0, 0, 0}, [3]float64{1, 0, 0})
	hatchOnly.Hatch = &black
	if got := message(v.SetClipPlane(5, hatchOnly)); !strings.Contains(got, "cadaclysm_view_set_clip_plane") || !strings.Contains(got, "hatch") {
		t.Fatalf("a hatch without a cap: %q", got)
	}
	if got, _ := v.ClipPlane(5); got == nil || *got != plain {
		t.Fatalf("a refused plane changed slot 5: %+v", got)
	}
	if got := message(v.SetClipPlane(6, plain)); !strings.Contains(got, "slot 6") {
		t.Fatalf("slot 6: %q", got)
	}
	if _, err := v.ClipPlane(6); err == nil {
		t.Fatal("slot 6 read")
	}
	if err := v.ClearClipPlane(0); err != nil {
		t.Fatal(err)
	}
	if p, err := v.ClipPlane(0); p != nil || err != nil {
		t.Fatalf("a cleared slot 0: %+v, %v", p, err)
	}
	if err := v.ClearClipPlane(0); err != nil {
		t.Fatalf("clearing an empty slot: %v", err)
	}
}

// 1.33's textures switch on the real library: on by default, off once set off, on again.
func TestTexturesRoundTrip(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if on, err := v.Textures(); err != nil || !on {
		t.Fatalf("textures default on: %v, %v", on, err)
	}
	if err := v.SetTextures(false); err != nil {
		t.Fatal(err)
	}
	if on, err := v.Textures(); err != nil || on {
		t.Fatalf("textures set off: %v, %v", on, err)
	}
	if err := v.SetTextures(true); err != nil {
		t.Fatal(err)
	}
	if on, err := v.Textures(); err != nil || !on {
		t.Fatalf("textures back on: %v, %v", on, err)
	}
}

// 1.32's clip sets on the real library: an outlined plane read back (width 0 as 1), an
// outline width above 100 refused, the mode pair (mode 3 refused), viewport 0's own plane
// round trip, and inherit dropping it.
func TestClipSetsRoundTrip(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if view.ClipViewports != 8 || view.ClipIntersection != 0 || view.ClipCutaway != 1 || view.ClipInherit != 2 {
		t.Fatalf("%d viewports, modes %d %d %d", view.ClipViewports, view.ClipIntersection, view.ClipCutaway, view.ClipInherit)
	}
	red, grey := [3]float32{1, 0, 0}, [3]float32{0.5, 0.5, 0.5}
	outlined := view.NewClipPlane([3]float64{0, 0, 1}, [3]float64{0, 0, 1})
	outlined.Cap, outlined.Outline, outlined.OutlineWidth = &grey, &red, 0
	if err := v.SetClipPlane(0, outlined); err != nil {
		t.Fatal(err)
	}
	got, err := v.ClipPlane(0)
	if err != nil || got == nil || got.Outline == nil || *got.Outline != red || got.OutlineWidth != 1 {
		t.Fatalf("slot 0's outline: %+v, %v", got, err)
	}
	plain := view.NewClipPlane([3]float64{0, 0, 0}, [3]float64{1, 0, 0})
	if err := v.SetClipPlane(1, plain); err != nil {
		t.Fatal(err)
	}
	if got, err := v.ClipPlane(1); err != nil || got == nil || got.Outline != nil || got.OutlineWidth != 1 {
		t.Fatalf("slot 1 without an outline: %+v, %v", got, err)
	}
	wide := plain
	wide.Outline, wide.OutlineWidth = &red, 200
	if got := message(v.SetClipPlane(2, wide)); got != "cadaclysm_view_set_clip_plane: outline width 200 is above 100 points" {
		t.Fatalf("outline width 200: %q", got)
	}
	if m, err := v.ClipMode(); err != nil || m != view.ClipIntersection {
		t.Fatalf("the default mode: %v, %v", m, err)
	}
	if err := v.SetClipMode(view.ClipCutaway); err != nil {
		t.Fatal(err)
	}
	if m, err := v.ClipMode(); err != nil || m != view.ClipCutaway || m.String() != "cutaway" {
		t.Fatalf("the cutaway: %v, %v", m, err)
	}
	if got := message(v.SetClipMode(3)); got != "cadaclysm_view_set_clip_mode: mode 3 is not a clip mode (0 intersection, 1 cutaway)" {
		t.Fatalf("mode 3: %q", got)
	}
	if got := message(v.SetClipMode(view.ClipInherit)); got != "cadaclysm_view_set_clip_mode: mode 2 (inherit) is a viewport's" {
		t.Fatalf("inherit view-wide: %q", got)
	}
	if m, _ := v.ClipMode(); m != view.ClipCutaway {
		t.Fatalf("a refused mode changed the mode: %v", m)
	}
	if err := v.SetClipMode(view.ClipIntersection); err != nil {
		t.Fatal(err)
	}
	// Viewport 0 (the window: no viewports set) given a plane of its own.
	if m, err := v.ViewportClipMode(0); err != nil || m != view.ClipInherit {
		t.Fatalf("viewport 0 at first: %v, %v", m, err)
	}
	if p, err := v.ViewportClipPlane(0, 0); p != nil || err != nil {
		t.Fatalf("viewport 0's slot 0 with no set: %+v, %v", p, err)
	}
	blue, white := [3]float32{0, 0, 1}, [3]float32{1, 1, 1}
	own := view.NewClipPlane([3]float64{0, 0, 0}, [3]float64{0, 3, 0})
	own.Cap, own.Outline, own.OutlineWidth = &blue, &white, 2
	if err := v.SetViewportClipPlane(0, 4, own); err != nil {
		t.Fatal(err)
	}
	got, err = v.ViewportClipPlane(0, 4)
	if err != nil || got == nil || got.Normal != [3]float64{0, 1, 0} || got.Cap == nil || *got.Cap != blue ||
		got.Outline == nil || *got.Outline != white || got.OutlineWidth != 2 {
		t.Fatalf("viewport 0's slot 4: %+v, %v", got, err)
	}
	if p, err := v.ViewportClipPlane(0, 0); p != nil || err != nil {
		t.Fatalf("viewport 0's empty slot 0: %+v, %v", p, err)
	}
	if m, err := v.ViewportClipMode(0); err != nil || m != view.ClipIntersection {
		t.Fatalf("viewport 0's own mode: %v, %v", m, err)
	}
	if err := v.SetViewportClipMode(0, view.ClipCutaway); err != nil {
		t.Fatal(err)
	}
	if m, _ := v.ViewportClipMode(0); m != view.ClipCutaway {
		t.Fatalf("viewport 0's cutaway: %v", m)
	}
	if got := message(v.SetViewportClipPlane(1, 0, plain)); got != "cadaclysm_view_set_viewport_clip_plane: no viewport 1 (there are 1)" {
		t.Fatalf("viewport 1: %q", got)
	}
	if _, err := v.ViewportClipPlane(0, 6); err == nil {
		t.Fatal("viewport 0's slot 6 read")
	}
	if err := v.ClearViewportClipPlane(0, 4); err != nil {
		t.Fatal(err)
	}
	if p, err := v.ViewportClipPlane(0, 4); p != nil || err != nil {
		t.Fatalf("viewport 0's cleared slot 4: %+v, %v", p, err)
	}
	if m, _ := v.ViewportClipMode(0); m != view.ClipCutaway {
		t.Fatalf("clearing a plane dropped viewport 0's set: %v", m)
	}
	if err := v.SetViewportClipPlane(0, 4, plain); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportClipMode(0, view.ClipInherit); err != nil {
		t.Fatal(err)
	}
	if m, _ := v.ViewportClipMode(0); m != view.ClipInherit {
		t.Fatalf("inherit kept viewport 0's set: %v", m)
	}
	if p, err := v.ViewportClipPlane(0, 4); p != nil || err != nil {
		t.Fatalf("viewport 0's slot 4 after inherit: %+v, %v", p, err)
	}
}

func TestABrokenVariableNamesItself(t *testing.T) {
	missing := filepath.Join(t.TempDir(), "nothing-here")
	t.Setenv("CADACLYSM_TERMINAL_LIBRARY", missing)
	_, err := view.UseTerminal()
	want := "CADACLYSM_TERMINAL_LIBRARY=" + missing + " names nothing that exists"
	if err == nil || err.Error() != want {
		t.Fatalf("got %v, want %s", err, want)
	}
}

// heldSolid is a solid in a block of its own: the Go pointer field keeps it out of the
// tiny allocator (see TestOffscreenSolidByHandle).
type heldSolid struct {
	*blacksmith.Solid
	_ *int
}

// A solid in a material and an opacity, and two of its faces alone (1.21); a material or a
// face the solid does not have is refused, named.
func TestOffscreenSolidMaterialOpacityAndFaces(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	cube, err := blacksmith.Cuboid(1, 1, 1)
	if err != nil {
		t.Fatal(err)
	}
	half := float32(0.5)
	if _, err := v.ShowSolid(cube, blacksmith.DefaultTolerance, nil, view.SolidOptions{Material: "glass", Opacity: &half, Faces: []uint32{0, 1}}); err != nil {
		t.Fatal(err)
	}
	if _, err := v.ShowSolid(cube, blacksmith.DefaultTolerance, nil, view.SolidOptions{Material: "metal"}); err != nil {
		t.Fatal(err)
	}
	if _, err := v.ShowSolid(cube, blacksmith.DefaultTolerance, nil, view.SolidOptions{Material: "chrome"}); !strings.HasPrefix(message(err), "material: \"chrome\" is not") {
		t.Fatalf("material chrome: %v", err)
	}
	if _, err := v.ShowSolid(cube, blacksmith.DefaultTolerance, nil, view.SolidOptions{Faces: []uint32{99}}); !strings.Contains(message(err), "face 99 is not one of the solid's 6 faces") {
		t.Fatalf("face 99: %v", err)
	}
}

func TestOffscreenSolidByHandle(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(320, 240, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if err := v.Standard("front"); err != nil {
		t.Fatal(err)
	}
	empty, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	s, err := blacksmith.Sphere(10)
	if err != nil {
		t.Fatal(err)
	}
	// Shown through a wrapper with a Go pointer field: a *blacksmith.Solid alone is an 8-byte
	// object without Go pointers (its handle is a C pointer), which the tiny allocator packs
	// beside other objects -- a weak pointer to it may stay set while a neighbour lives.
	held := &heldSolid{Solid: s}
	kept := weak.Make(held)
	item, err := v.ShowSolid(held, blacksmith.DefaultTolerance, &[3]float32{0.9, 0.2, 0.1})
	if err != nil {
		t.Fatal(err)
	}
	s, held = nil, nil
	runtime.GC() // the item keeps the solid reachable: neither the collector nor the Solid's
	runtime.GC() // finalizer (which frees the C solid) may run under the item
	if kept.Value() == nil {
		t.Fatal("the item let go of the solid")
	}
	if err := v.Frame(); err != nil {
		t.Fatal(err)
	}
	drawn, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if drawn.RGBAAt(160, 120) == empty.RGBAAt(160, 120) {
		t.Fatalf("nothing drawn at the centre: %v", drawn.RGBAAt(160, 120))
	}
	pick, err := v.Pick(160, 120, 0)
	if err != nil || pick.Item != item.ID() {
		t.Fatalf("pick: %+v %v, want item %d", pick, err, item.ID())
	}
	// 1.16's user layers: the solid on layer 3, the layer off (the centre no longer the solid's)
	// and on again (the solid's again); layer 32 refused, for an item and for the view.
	if err := item.SetUserLayer(3); err != nil {
		t.Fatalf("user layer 3: %v", err)
	}
	for _, on := range []bool{false, true} {
		if err := v.SetUserLayer(3, on); err != nil {
			t.Fatalf("user layer 3 %v: %v", on, err)
		}
		got, err := v.Image()
		if err != nil {
			t.Fatal(err)
		}
		if (got.RGBAAt(160, 120) == drawn.RGBAAt(160, 120)) != on {
			t.Fatalf("user layer 3 %v: the centre is %v, the solid's %v", on, got.RGBAAt(160, 120), drawn.RGBAAt(160, 120))
		}
	}
	if err := item.SetUserLayer(32); err == nil || !strings.Contains(err.Error(), "past 31") {
		t.Fatalf("item layer 32: %v", err)
	}
	if err := v.SetUserLayer(32, false); err == nil || !strings.Contains(err.Error(), "past 31") {
		t.Fatalf("user layer 32: %v", err)
	}
	// Master's three: levels on and off, the wake answer, node transforms refused on a solid.
	if err := v.SetLod("smooth", 0); err != nil {
		t.Fatalf("lod smooth: %v", err)
	}
	if _, _, err := v.WakeMs(); err != nil {
		t.Fatalf("wake_ms: %v", err)
	}
	if err := v.SetLod("", 0); err != nil {
		t.Fatalf("lod off: %v", err)
	}
	if err := item.SetNodeTransforms([][16]float64{}); err == nil {
		t.Fatal("node transforms on a solid were accepted")
	}
	// 1.9's lighting: the headlight by default, studio set and read back, another name refused
	// before C (the lighting unchanged), and the headlight again.
	lit := func(want string) {
		t.Helper()
		if got, err := v.Lighting(); err != nil || got != want {
			t.Fatalf("lighting: %q %v, want %q", got, err, want)
		}
	}
	lit("headlight")
	if err := v.SetLighting("studio"); err != nil {
		t.Fatalf("lighting studio: %v", err)
	}
	lit("studio")
	if got := message(v.SetLighting("noon")); got != "lighting 'noon': 'headlight' or 'studio'" {
		t.Fatalf("lighting noon: %s", got)
	}
	lit("studio")
	if err := v.SetLighting("headlight"); err != nil {
		t.Fatalf("lighting headlight: %v", err)
	}
	lit("headlight")
	// Plain triangles and a picture: Go slices inside a C struct, pinned for the call.
	mesh, err := v.ShowMesh(view.Mesh{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 0, 1}, Indices: []uint32{0, 1, 2},
		Normals: []float32{0, -1, 0, 0, -1, 0, 0, -1, 0}, Edges: []float32{0, 0, 0, 1, 0, 0}, RGB: &[3]float32{0, 1, 0}})
	if err != nil {
		t.Fatalf("show_mesh: %v", err)
	}
	picture, err := v.ShowImage([12]float32{0, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1}, []byte{255, 0, 0, 255}, 1, 1, 1)
	if err != nil {
		t.Fatalf("show_image: %v", err)
	}
	// Two points on the real library: an item.
	points, err := v.ShowPoints([]float32{0, 0, 0, 1, 1, 1}, "red", 8)
	if err != nil || points.ID() == 0 {
		t.Fatalf("show_points: %v", err)
	}
	for _, extra := range []*view.Item{mesh, picture, points} {
		if err := extra.Remove(); err != nil {
			t.Fatal(err)
		}
	}
	path := filepath.Join(t.TempDir(), "view.png")
	if err := v.Save(path); err != nil {
		t.Fatal(err)
	}
	f, err := os.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	decoded, err := png.Decode(f)
	f.Close()
	if err != nil || decoded.Bounds().Dx() != 320 || decoded.Bounds().Dy() != 240 {
		t.Fatalf("saved PNG: %v %v", err, decoded)
	}
	if err := item.Remove(); err != nil {
		t.Fatal(err)
	}
	// Let go of: unreachable within a few collections (one may find a stale copy of the
	// pointer in a conservatively scanned frame, so a few are allowed).
	for i := 0; i < 20 && kept.Value() != nil; i++ {
		runtime.GC()
		time.Sleep(5 * time.Millisecond)
	}
	if kept.Value() != nil {
		t.Fatal("a removed item still keeps the solid")
	}
	if n := view.ShownForTest(v); n != 0 {
		t.Fatalf("a removed item is still an owner: %d", n)
	}
	removed, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if removed.RGBAAt(160, 120) != empty.RGBAAt(160, 120) {
		t.Fatal("a removed item is still drawn")
	}
	v.Close()
	_, err = v.ShowLines([]float32{0, 0, 0, 1, 1, 1}, nil)
	if !errors.Is(err, view.ErrClosed) || err.Error() != "cadaclysm_view_show_lines: the view is closed" {
		t.Fatalf("a closed view answered: %v", err)
	}
	if err := item.Frame(); !errors.Is(err, view.ErrClosed) || err.Error() != "cadaclysm_view_frame: the view is closed" {
		t.Fatalf("an item of a closed view answered: %v", err)
	}
}

// A pose's transforms on a shown scene draw it posed; nil is the rest pose again; an empty
// list reaches the library, which refuses it.
func TestAPoseDrawsAndTheRestPoseReturns(t *testing.T) {
	path := mechanism(t)
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(320, 240, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	scene, err := cadaclysm.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer scene.Close()
	shown, err := v.ShowScene(scene)
	if err != nil {
		t.Fatal(err)
	}
	if err := v.Standard("iso"); err != nil {
		t.Fatal(err)
	}
	if err := v.Frame(); err != nil {
		t.Fatal(err)
	}
	rest, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	states := scene.States()
	if len(states) == 0 {
		t.Fatal("mechanism-solid.stp records no state")
	}
	pose, err := scene.PoseState(states[0], nil)
	if err != nil {
		t.Fatal(err)
	}
	nodes := scene.Nodes()
	transforms := make([][16]float64, len(nodes))
	for _, n := range nodes {
		transforms[n.Index()] = pose.RawTransform(n)
	}
	if err := shown.SetNodeTransforms(transforms); err != nil {
		t.Fatalf("node transforms: %v", err)
	}
	posed, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if differing(rest, posed) == 0 {
		t.Fatal("the posed image is the rest image")
	}
	if err := shown.SetNodeTransforms(nil); err != nil {
		t.Fatalf("the rest pose: %v", err)
	}
	back, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if d := differing(rest, back); d > len(rest.Pix)/4/1000 {
		t.Fatalf("the rest pose again differs from the rest image in %d pixels", d)
	}
	if err := shown.SetNodeTransforms([][16]float64{}); err == nil || !strings.Contains(err.Error(), "0 transforms were given") {
		t.Fatalf("an empty pose: %s", message(err))
	}
}

// Scene.Close removes the items of this thread's views first; a view of another thread
// keeps the scene open, refused in Python's words.
func TestClosingASceneReleasesItsItems(t *testing.T) {
	path := mechanism(t)
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 64, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	scene, err := cadaclysm.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	item, err := v.ShowScene(scene)
	if err != nil {
		t.Fatal(err)
	}
	if n := view.ShownForTest(v); n != 1 {
		t.Fatalf("the item keeps %d", n)
	}
	if err := scene.Close(); err != nil {
		t.Fatalf("close: %v", err)
	}
	if n := view.ShownForTest(v); n != 0 || !scene.Closed() {
		t.Fatalf("an item of a closed scene is still shown (%d kept, closed %v)", n, scene.Closed())
	}
	if _, err := v.Image(); err != nil {
		t.Fatalf("the view after the release: %v", err)
	}
	if err := item.Remove(); err == nil {
		t.Fatal("the release left the scene's item in the library")
	}

	other, err := cadaclysm.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	ready, done, finished := make(chan error), make(chan struct{}), make(chan struct{})
	go func() {
		defer close(finished)
		w, err := view.Offscreen(64, 64, nil)
		if err != nil {
			ready <- err
			return
		}
		defer w.Close()
		_, err = w.ShowScene(other)
		ready <- err
		<-done
	}()
	if err := <-ready; err != nil {
		close(done)
		t.Fatal(err)
	}
	err = other.Close()
	want := "1 view(s) made on another thread still show this -- close them from their own thread first; it stays open until then"
	if err == nil || err.Error() != want || other.Closed() {
		close(done)
		<-finished
		t.Fatalf("the scene was closed under another thread's view: %s (closed %v)", message(err), other.Closed())
	}
	close(done)
	<-finished
	if err := other.Close(); err != nil || !other.Closed() {
		t.Fatalf("close once that view is gone: %s", message(err))
	}
}

// Show on the terminal prints a still of a solid, a scene, a node and a pose; the refusals
// come before any drawing.
func TestTheTerminalDrawsStills(t *testing.T) {
	useTerminal(t)
	small := &view.ShowOptions{Width: 16, Height: 8}
	cube, err := blacksmith.Cuboid(5, 5, 5)
	if err != nil {
		t.Fatal(err)
	}
	defer cube.Close()
	if err := cube.Show(small); err != nil {
		t.Fatalf("a solid's still: %v", err)
	}
	tolerant := *small
	tolerant.Tolerance = 0.1
	if err := cube.Show(&tolerant); err != nil {
		t.Fatalf("a solid takes a tolerance: %v", err)
	}
	sideways := *small
	sideways.Up = "x"
	if err := cube.Show(&sideways); message(err) != "up 'x': 'y' or 'z'" {
		t.Fatalf("up: %s", message(err))
	}
	sideways = *small
	sideways.View = "sideways"
	if err := cube.Show(&sideways); !strings.HasPrefix(message(err), "view 'sideways': one of front") {
		t.Fatalf("view: %s", message(err))
	}

	scene, err := cadaclysm.Open(mechanism(t))
	if err != nil {
		t.Fatal(err)
	}
	defer scene.Close()
	if err := scene.Show(small); err != nil {
		t.Fatalf("a scene's still: %v", err)
	}
	const rest = " takes no tolerance: a document is drawn at the tolerance it was read with"
	if err := scene.Show(&tolerant); message(err) != "Scene.Show"+rest {
		t.Fatalf("scene tolerance: %s", message(err))
	}
	if _, err := scene.View(&tolerant); message(err) != "Scene.View"+rest {
		t.Fatalf("scene view tolerance: %s", message(err))
	}
	leaf := nestedLeaf(scene)
	if leaf == nil {
		t.Fatal("mechanism-solid.stp has no leaf below a root with geometry")
	}
	if err := leaf.Show(small); err != nil {
		t.Fatalf("a node's still: %v", err)
	}
	if _, err := leaf.View(&tolerant); message(err) != "Node.View"+rest {
		t.Fatalf("node tolerance: %s", message(err))
	}
	states := scene.States()
	if len(states) == 0 {
		t.Fatal("mechanism-solid.stp records no state")
	}
	pose, err := scene.PoseState(states[0], nil)
	if err != nil {
		t.Fatal(err)
	}
	if err := pose.Show(small); err != nil {
		t.Fatalf("a pose's still: %v", err)
	}
	if err := pose.Show(&tolerant); message(err) != "Pose.Show"+rest {
		t.Fatalf("pose tolerance: %s", message(err))
	}
	closed, err := cadaclysm.Open(mechanism(t))
	if err != nil {
		t.Fatal(err)
	}
	closed.Close()
	if err := closed.Show(small); message(err) != "mechanism-solid.stp: the scene is closed" {
		t.Fatalf("a closed scene: %s", message(err))
	}
}

// rig is a copy of the wgpu library whose named calls are viewrig's stand-ins, in use until
// the test ends.
func rig(t *testing.T, calls ...string) {
	t.Helper()
	base, err := view.UseWgpu()
	if err != nil {
		skipOrFail(t, err)
	}
	lib, err := view.RiggedForTest(base, viewrig.Calls(calls...))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(view.UseForTest(lib))
	viewrig.Reset()
}

// Every buffer is checked before C, in Python's words; an empty one reaches C as a non-NULL
// pointer with count 0, NULL only where the call means "none".
func TestBuffersAreCheckedAndEmptyOnesAreNotNull(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "orbit", "frame", "remove", "show_lines", "show_curves", "show_mesh",
		"show_image", "set_face_colours", "set_node_transforms", "set_viewports", "show_nurbs", "show_profiles")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item, err := v.ShowLines([]float32{0, 0, 0, 1, 1, 1}, nil)
	if err != nil {
		t.Fatal(err)
	}
	viewrig.Reset()
	corners := [12]float32{}
	for _, c := range []struct {
		err  error
		want string
	}{
		{second(v.ShowLines(make([]float32, 7), nil)), "segments is two points a segment (6 numbers), not 7"},
		{second(v.ShowCurves(make([]float32, 15), nil)), "show_curves takes four x, y, z, w control points (16 numbers) a curve, not 15"},
		{second(v.ShowProfiles(nil, nil)), "show_profiles: no profiles"},
		{second(v.ShowProfiles([]view.Profile{}, nil)), "show_profiles: no profiles"},
		{second(v.ShowProfiles([]view.Profile{nil}, nil)), "show_profiles: a profile, not nil"},
		{second(v.ShowProfiles([]view.Profile{(*fakeProfile)(nil)}, nil)), "show_profiles: a profile, not nil"},
		{second(v.ShowNurbs(nil, nil)), "ShowNurbs: no curves"},
		{second(v.ShowNurbs([]view.NurbsCurve{}, nil)), "ShowNurbs: no curves"},
		{second(v.ShowNurbs([]view.NurbsCurve{nil}, nil)), "ShowNurbs takes NURBS curves"},
		{second(v.ShowNurbs([]view.NurbsCurve{(*fakeCurve)(nil)}, nil)), "ShowNurbs takes NURBS curves"},
		{second(v.ShowMesh(view.Mesh{Positions: make([]float32, 4)})), "positions is three numbers a point, not 4"},
		{second(v.ShowMesh(view.Mesh{Positions: make([]float32, 9), Normals: make([]float32, 6)})), "a mesh has 3 positions but 2 normals"},
		{second(v.ShowMesh(view.Mesh{Positions: make([]float32, 9), Edges: make([]float32, 5)})), "edges is two points a segment (6 numbers), not 5"},
		{second(v.ShowImage(corners, make([]byte, 3), 1, 1, 1)), "show_image: 1 x 1 pixels need 4 bytes (rgba), not 3"},
		{second(v.ShowImage(corners, make([]byte, 5), 1, 1, 1)), "show_image: 1 x 1 pixels need 4 bytes (rgba), not 5"},
		{second(v.ShowImage(corners, nil, math.MaxUint32, math.MaxUint32, 1)), "show_image: 4294967295 x 4294967295 pixels is too large"},
		{item.SetFaceColours([]uint32{1, 2}, [][4]float32{{1, 0, 0, 1}}), "8 numbers (rgba, 4 a face), not 4"},
	} {
		if message(c.err) != c.want {
			t.Errorf("got %s, want %s", message(c.err), c.want)
		}
	}
	if _, _, calls := viewrig.Seen(); calls != 0 {
		t.Fatalf("%d refused buffers reached the library", calls)
	}
	for _, c := range []struct {
		what  string
		call  func() error
		null  bool
		count uint32
	}{
		{"show_lines(nil)", func() error { return second(v.ShowLines(nil, nil)) }, false, 0},
		{"show_lines([])", func() error { return second(v.ShowLines([]float32{}, nil)) }, false, 0},
		{"show_curves(nil)", func() error { return second(v.ShowCurves(nil, nil)) }, false, 0},
		{"show_mesh({})", func() error { return second(v.ShowMesh(view.Mesh{})) }, false, 0},
		{"show_image(0 x 0)", func() error { return second(v.ShowImage(corners, nil, 0, 0, 1)) }, false, 0},
		{"face_colours([], [])", func() error { return item.SetFaceColours(nil, nil) }, false, 0},
		{"node_transforms([])", func() error { return item.SetNodeTransforms([][16]float64{}) }, false, 0},
		{"node_transforms(nil)", func() error { return item.SetNodeTransforms(nil) }, true, 0},
		{"viewports(nil)", func() error { return v.SetViewports(nil) }, true, 0},
	} {
		if err := c.call(); err != nil {
			t.Errorf("%s: %v", c.what, err)
			continue
		}
		if null, count, _ := viewrig.Seen(); null != c.null || count != c.count {
			t.Errorf("%s reached the library as NULL %v, count %d; want NULL %v, count %d", c.what, null, count, c.null, c.count)
		}
	}
	// A void call's refusal is the message it left; a refusal with none is Python's fallback.
	viewrig.Say("orbit: refused")
	if err := v.Orbit(1, 1); message(err) != "orbit: refused" {
		t.Errorf("a void call's refusal: %s", message(err))
	}
	viewrig.Say("")
	if err := v.Orbit(1, 1); err != nil {
		t.Errorf("orbit: %v", err)
	}
	if err := v.Frame(); message(err) != "the view library failed" {
		t.Errorf("a silent refusal: %s", message(err))
	}
}

// fakeProfile is a Profile of a fixed number of curves (16 numbers each), for the rig.
type fakeProfile struct{ curves int }

func (f *fakeProfile) ProfileBeziers() ([]float64, error) { return make([]float64, 16*f.curves), nil }
func (f *fakeProfile) ProfileBezierSegments() ([]uint32, error) {
	out := make([]uint32, f.curves)
	for i := range out {
		out[i] = uint32(i)
	}
	return out, nil
}
func (f *fakeProfile) Colour() ([3]float64, bool, error) { return [3]float64{}, false, nil }

// ShowProfiles hands every profile's Beziers, their segment indices and the per-profile
// counts to show_profiles as one item.
func TestShowProfilesDrawsEveryCurveOfEveryProfileAsOneItem(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_profiles")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.Reset()
	item, err := v.ShowProfiles([]view.Profile{&fakeProfile{1}, &fakeProfile{2}}, "red")
	if err != nil || item == nil {
		t.Fatalf("show_profiles: %v", err)
	}
	got := viewrig.ProfilesSeen()
	if got.Calls != 1 || got.Beziers != 3 || got.Profiles != 2 || got.RGBNull || got.RGB != [3]float32{1, 0, 0} ||
		got.Counts[0] != 1 || got.Counts[1] != 2 || got.Segments[0] != 0 || got.Segments[1] != 0 || got.Segments[2] != 1 {
		t.Fatalf("show_profiles was handed %+v; want 1 call, 3 Beziers, 2 profiles (1 and 2), segments 0 0 1, red", got)
	}
	viewrig.Reset()
	if _, err := v.ShowProfiles([]view.Profile{&fakeProfile{1}}, nil); err != nil {
		t.Fatal(err)
	}
	if got := viewrig.ProfilesSeen(); !got.RGBNull {
		t.Fatalf("no colour was not sent as NULL: %+v", got)
	}
}

// fakeCurve is a NurbsCurve of fixed numbers, for the rig.
type fakeCurve struct {
	degree  int
	points  [][3]float64
	weights []float64
	knots   []float64
}

func (f *fakeCurve) Degree() (int, error)                 { return f.degree, nil }
func (f *fakeCurve) ControlPoints() ([][3]float64, error) { return f.points, nil }
func (f *fakeCurve) Weights() ([]float64, error)          { return f.weights, nil }
func (f *fakeCurve) Knots() ([]float64, error)            { return f.knots, nil }

// A *blacksmith.NurbsCurve is what ShowNurbs takes.
var _ view.NurbsCurve = (*blacksmith.NurbsCurve)(nil)

// ShowNurbs packs degrees, counts, x y z w controls and knots, end to end, in one item.
func TestShowNurbsPacksEveryCurveAsOneItem(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_nurbs")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	one := &fakeCurve{1, [][3]float64{{1, 2, 3}, {4, 5, 6}}, []float64{2, 1}, []float64{0, 0, 1, 1}}
	two := &fakeCurve{2, [][3]float64{{0, 0, 0}, {1, 1, 0}, {2, 0, 0}}, []float64{1, 1, 1}, []float64{0, 0, 0, 1, 1, 1}}
	viewrig.Reset()
	item, err := v.ShowNurbs([]view.NurbsCurve{one}, nil)
	if err != nil || item == nil {
		t.Fatalf("show_nurbs: %v", err)
	}
	got := viewrig.NurbsSeen()
	if got.Calls != 1 || got.Curves != 1 || got.Degrees[0] != 1 || got.Counts[0] != 2 || !got.RGBNull || got.KnotTotal != 4 ||
		got.First != [4]float64{1, 2, 3, 2} || got.Knots[2] != 1 {
		t.Fatalf("one curve: show_nurbs was handed %+v", got)
	}
	viewrig.Reset()
	if item, err = v.ShowNurbs([]view.NurbsCurve{one, two}, "blue"); err != nil || item == nil {
		t.Fatalf("show_nurbs of two: %v", err)
	}
	got = viewrig.NurbsSeen()
	if got.Calls != 1 || got.Curves != 2 || got.Degrees[0] != 1 || got.Degrees[1] != 2 || got.Counts[0] != 2 || got.Counts[1] != 3 ||
		got.KnotTotal != 10 || got.Knots[4] != 0 || got.Knots[7] != 1 || got.RGBNull || got.RGB != [3]float32{0, 0, 1} {
		t.Fatalf("two curves: show_nurbs was handed %+v", got)
	}
	// A weight count that does not match the control points is refused before the library.
	viewrig.Reset()
	bad := &fakeCurve{1, one.points, []float64{1}, one.knots}
	if _, err := v.ShowNurbs([]view.NurbsCurve{bad}, nil); err == nil || viewrig.NurbsSeen().Calls != 0 {
		t.Fatalf("a curve with one weight for two points: %v", err)
	}
	// A knot vector of the wrong length is refused before the library too.
	short := &fakeCurve{1, one.points, one.weights, []float64{0, 1, 1}}
	if _, err := v.ShowNurbs([]view.NurbsCurve{short}, nil); err == nil || !strings.Contains(err.Error(), "needs 4 knots, not 3") || viewrig.NurbsSeen().Calls != 0 {
		t.Fatalf("a curve with 3 knots for 2 points of degree 1: %v", err)
	}
}

// A pick's t (1.36) reads from has_t and t, in a pick and in an event; none is HasT false.
func TestPickCarriesTheCurveParameter(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "pick_result", "next_event")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.SetPick(3, 1, 0, 1, false, [3]float32{})
	if p, landed, err := v.LastPick(); err != nil || !landed || p.HasT || p.T != 0 {
		t.Fatalf("a pick with no t: %+v %v", p, err)
	}
	viewrig.SetPickT(true, 0.25)
	if p, _, err := v.LastPick(); err != nil || !p.HasT || p.T != 0.25 {
		t.Fatalf("a pick with t 0.25: %+v %v", p, err)
	}
	half := 0.5
	viewrig.QueueEvents(viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1}, viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1, PickT: &half})
	for i, want := range []struct {
		has bool
		t   float64
	}{{false, 0}, {true, 0.5}} {
		e, ok, err := v.NextEvent()
		if err != nil || !ok || e.Pick == nil || e.Pick.HasT != want.has || e.Pick.T != want.t {
			t.Fatalf("event %d: %+v %v %v", i, e.Pick, ok, err)
		}
	}
}

func second(_ *view.Item, err error) error { return err }

func sameFloats(a, b []float32) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

// show_points (view ABI 1.11): the points, their count, the colour and the size reach the
// library as given and an item comes back; no colour is rgb NULL; four numbers and a
// two-number colour are refused before the library.
func TestShowPointsReachesTheContractAndReturnsAnItem(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_points")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item, err := v.ShowPoints([]float32{0, 0, 0, 1, 2, 3}, "red", 12)
	if err != nil || item == nil || item.ID() != 17 {
		t.Fatalf("show_points: %v", err)
	}
	positions, rgb, size, calls := viewrig.Points()
	if calls != 1 || !sameFloats(positions, []float32{0, 0, 0, 1, 2, 3}) {
		t.Fatalf("the library got %d calls, positions %v", calls, positions)
	}
	if !sameFloats(rgb, []float32{1, 0, 0}) || size != 12 {
		t.Fatalf("red at 12 reached the library as rgb %v, size %v", rgb, size)
	}
	// Go has no default arguments: 8 is the other wrappers' default, passed here.
	item, err = v.ShowPoints([]float32{1, 2, 3}, nil, 8)
	if err != nil || item.ID() != 17 {
		t.Fatalf("one point: %v", err)
	}
	positions, rgb, size, calls = viewrig.Points()
	if calls != 2 || !sameFloats(positions, []float32{1, 2, 3}) || rgb != nil || size != 8 {
		t.Fatalf("no colour at 8 reached the library as %v, rgb %v, size %v (%d calls)", positions, rgb, size, calls)
	}
	if _, err := v.ShowPoints([]float32{1, 2, 3, 4}, nil, 8); message(err) != "show_points: three numbers a point, not 4" {
		t.Errorf("four numbers: %s", message(err))
	}
	if _, err := v.ShowPoints([]float32{1, 2, 3}, []float32{1, 0}, 8); message(err) != "colour: 3 or 4 numbers, not 2" {
		t.Errorf("a two-number colour: %s", message(err))
	}
	if _, _, _, calls := viewrig.Points(); calls != 2 {
		t.Fatalf("a refused show_points reached the library (%d calls)", calls)
	}
}

// A failed create is the library's message, with the hint where it says "no display".
func TestAFailedCreateIsTheLibrarysMessage(t *testing.T) {
	rig(t, "last_error", "create_fails")
	hint := " -- draw without a display with view.Offscreen, or the terminal (view.UseTerminal())"
	viewrig.Say("cadaclysm_view_create: no display (DISPLAY is not set)")
	if _, err := view.New(nil); message(err) != "cadaclysm_view_create: no display (DISPLAY is not set)"+hint {
		t.Errorf("no display: %s", message(err))
	}
	viewrig.Say("cadaclysm_view_create: no adapter")
	if _, err := view.Offscreen(8, 8, nil); message(err) != "cadaclysm_view_create: no adapter" {
		t.Errorf("no adapter: %s", message(err))
	}
	viewrig.Say("")
	if _, err := view.Offscreen(8, 8, nil); message(err) != "the view library failed" {
		t.Errorf("a silent failure: %s", message(err))
	}
	s, err := blacksmith.Sphere(1)
	if err != nil {
		t.Fatal(err)
	}
	defer s.Close()
	viewrig.Say("cadaclysm_view_create: no display")
	if err := s.Show(nil); message(err) != "cadaclysm_view_create: no display"+hint {
		t.Errorf("show without a display: %s", message(err))
	}
}

// Pump waits on the first window only, pumps every window before the first failure,
// keeps a failed window open, clamps its wait; Input and NeedsDraw refuse.
func TestPumpInputAndNeedsDraw(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "pump", "input", "needs_draw")
	a, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer a.Close()
	b, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer b.Close()
	viewrig.PumpAnswers(0, view.ClosedForTest)
	viewrig.Say("pump: refused")
	open, err := view.Pump(time.Second)
	n, waits := viewrig.Pumps()
	if message(err) != "pump: refused" || n != 2 || len(waits) != 2 || waits[0] != 1000 || waits[1] != 0 {
		t.Fatalf("every window pumped before the failure: %s, %d calls, waits %v", message(err), n, waits)
	}
	if open != 1 || a.Closed() || !b.Closed() {
		t.Fatalf("open %d; the failure closed the first %v; CLOSED closed the second %v", open, a.Closed(), b.Closed())
	}
	if _, err := b.NeedsDraw(); !errors.Is(err, view.ErrWindowClosed) || err.Error() != "cadaclysm_view_needs_draw: the window is closed" {
		t.Fatalf("a closed window's needs_draw: %s", message(err))
	}
	for _, c := range []struct {
		timeout time.Duration
		want    uint32
	}{{-time.Second, 0}, {time.Duration(math.MaxInt64), math.MaxUint32}, {1500 * time.Microsecond, 1}} {
		viewrig.Reset()
		if open, err := view.Pump(c.timeout); err != nil || open != 1 {
			t.Fatalf("pump(%v): %d open, %v", c.timeout, open, err)
		}
		if _, waits := viewrig.Pumps(); len(waits) != 1 || waits[0] != c.want {
			t.Fatalf("pump(%v) waited %v ms, want %d", c.timeout, waits, c.want)
		}
	}
	if needs, err := a.NeedsDraw(); err != nil || !needs {
		t.Fatalf("needs_draw: %v %v", needs, err)
	}
	viewrig.Reset()
	viewrig.Say("input: refused")
	if _, err := a.Input(view.Event{Kind: view.EventKey, Key: "KeyT", KeyDown: true}); message(err) != "input: refused" {
		t.Fatalf("input's refusal: %s", message(err))
	}
	viewrig.Reset()
	viewrig.InputBits(view.InputClose)
	if bits, err := a.Input(view.Event{Kind: view.EventKey, Key: "Escape", KeyDown: true}); err != nil || bits != view.InputClose {
		t.Fatalf("input: %d %v", bits, err)
	}
	if !a.Closed() {
		t.Fatal("Escape did not close a window of its own")
	}
	if open, err := view.Pump(0); err != nil || open != 0 {
		t.Fatalf("pump with every window closed: %d %v", open, err)
	}
	a.Close()
	if _, err := a.NeedsDraw(); !errors.Is(err, view.ErrClosed) || err.Error() != "cadaclysm_view_needs_draw: the view is closed" {
		t.Fatalf("a closed view's needs_draw: %s", message(err))
	}
	if _, err := a.Input(view.Event{}); err == nil || err.Error() != "cadaclysm_view_input: the view is closed" {
		t.Fatalf("a closed view's input: %s", message(err))
	}
}

// Run reads the camera in the view's own up axis, then the window is closed.
func TestRunReadsTheCameraInTheViewsUpAxis(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "run")
	for _, c := range []struct {
		up        string
		elevation float64
	}{{"y", math.Pi / 2}, {"z", 0}} {
		v, err := view.New(&view.Options{Up: c.up})
		if err != nil {
			t.Fatal(err)
		}
		cam, err := v.Run()
		if err != nil || math.Abs(cam.Elevation-c.elevation) > 1e-6 || cam.Pick != nil {
			t.Errorf("run, up %s: elevation %v (want %v), pick %v, %v", c.up, cam.Elevation, c.elevation, cam.Pick, err)
		}
		if _, err := v.Run(); !errors.Is(err, view.ErrWindowClosed) || err.Error() != "cadaclysm_view_run: the window is closed" {
			t.Errorf("run after run: %s", message(err))
		}
		v.Close()
	}
}

// A view belongs to the goroutine that made it: another goroutine's calls and Close are
// refused and change nothing; the maker's view works on.
func TestAnotherGoroutinesCallsAreRefused(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "orbit", "needs_draw")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	refusals := make(chan [3]string)
	go func() {
		_, needs := v.NeedsDraw()
		refusals <- [3]string{message(v.Orbit(1, 1)), message(needs), message(v.Close())}
	}()
	got := <-refusals
	want := [3]string{"cadaclysm_view_orbit: a view belongs to the thread that made it",
		"cadaclysm_view_needs_draw: a view belongs to the thread that made it",
		"close: a view belongs to the thread that made it"}
	if got != want {
		t.Fatalf("another goroutine's calls: %q, want %q", got, want)
	}
	if v.Closed() {
		t.Fatal("another goroutine's Close closed the view")
	}
	if err := v.Orbit(1, 1); err != nil {
		t.Fatalf("the maker's view after another goroutine's calls: %v", err)
	}
	if _, err := v.NeedsDraw(); err != nil {
		t.Fatalf("the maker's needs_draw: %v", err)
	}
	if err := v.Close(); err != nil || !v.Closed() {
		t.Fatalf("the maker's close: %v", err)
	}
	if err := v.Orbit(1, 1); !errors.Is(err, view.ErrClosed) {
		t.Fatalf("closed: %s", message(err))
	}
}

// With no window of its own Pump just waits: a loop around it does not spin.
func TestPumpWithNoWindowWaits(t *testing.T) {
	start := time.Now()
	if open, err := view.Pump(40 * time.Millisecond); err != nil || open != 0 {
		t.Fatalf("pump: %d %v", open, err)
	}
	if waited := time.Since(start); waited < 40*time.Millisecond {
		t.Fatalf("pump(40 ms) returned after %v", waited)
	}
	start = time.Now()
	if _, err := view.Pump(-time.Hour); err != nil {
		t.Fatal(err)
	}
	if waited := time.Since(start); waited > 500*time.Millisecond {
		t.Fatalf("pump(-1 h) waited %v", waited)
	}
}

// The loader binds 165 calls of cadaclysm_view.h 1.45 (all but 1.14's analysis calls,
// 1.19's KMS pair, 1.12's texture targets, 1.34's image_of and 1.43's XR host frame): a 1.44
// library (no show_fe_mesh) is refused before any call is bound, in Python's words; 1.45 and
// later 1.x are taken.
func TestTheLoaderNeedsViewABI145(t *testing.T) {
	for _, ok := range []uint32{0x1002D, 0x1002E} {
		if err := view.CheckABIForTest(ok, "lib"); err != nil {
			t.Fatalf("%#x refused: %v", ok, err)
		}
	}
	for version, want := range map[uint32]string{
		0x1002C: "lib: view ABI 1.44, this SDK needs 1.45 or a later 1.x",
		0x1002B: "lib: view ABI 1.43, this SDK needs 1.45 or a later 1.x",
		0x1002A: "lib: view ABI 1.42, this SDK needs 1.45 or a later 1.x",
		0x1001C: "lib: view ABI 1.28, this SDK needs 1.45 or a later 1.x",
		0x2002B: "lib: view ABI 2.43, this SDK needs 1.45 or a later 1.x",
	} {
		if got := message(view.CheckABIForTest(version, "lib")); got != want {
			t.Fatalf("%#x: %s, want %s", version, got, want)
		}
	}
}

// ---- kernel animations (view ABI 1.27) ----

// fakeAnimation is an Animation whose handle is any address: the rig only records it.
type fakeAnimation struct{ p *byte }

func (a fakeAnimation) AnimationHandle() unsafe.Pointer { return unsafe.Pointer(a.p) }

func nodeAt(n uint32) *uint32 { return &n }

// CadaclysmViewAnimationBinding is 16 bytes: target at 0, item at 8, node at 12.
func TestTheAnimationBindingIsTheHeadersLayout(t *testing.T) {
	if got, want := viewrig.BindingLayout(), [4]uintptr{0, 8, 12, 16}; got != want {
		t.Fatalf("CadaclysmViewAnimationBinding offsets and size: %v, want %v", got, want)
	}
}

// Each binding reaches the library with its target, item and node (nil: ALL_NODES, 0xFFFFFFFF),
// the animation by its handle; no bindings is a NULL array with count 0; the track ids come
// back; the checks that run before the library never reach it.
func TestPlayAnimationHandsTheLibraryEachBindingsItemAndNode(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_mesh", "play_animation", "timeline_remove", "set_item_visible",
		"set_node_ghosts")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	tri := view.Mesh{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, Indices: []uint32{0, 1, 2}}
	item := must(v.ShowMesh(tri))
	other := must(v.ShowMesh(tri))
	anim := fakeAnimation{new(byte)}
	track, err := v.PlayAnimation(anim, []view.AnimationBinding{
		{Target: "lid", Item: item, Node: nodeAt(3)}, {Target: "spin", Item: other}, {Target: "arm", Item: item, Node: nodeAt(5)}})
	if err != nil || track != 1 {
		t.Fatalf("track %d, %v", track, err)
	}
	p := viewrig.PlayedAnimation()
	want := []viewrig.SeenBinding{{Target: "lid", Item: item.ID(), Node: 3}, {Target: "spin", Item: other.ID(), Node: 0xFFFFFFFF},
		{Target: "arm", Item: item.ID(), Node: 5}}
	if p.AnimNull || p.Animation != uintptr(unsafe.Pointer(anim.p)) || p.ArrayNull || p.Count != 3 || !reflect.DeepEqual(p.Bindings, want) {
		t.Fatalf("play_animation was handed %+v, want the animation and 3 bindings %+v", p, want)
	}
	if track, err = v.PlayAnimation(anim, nil); err != nil || track != 2 {
		t.Fatalf("no bindings: track %d, %v", track, err)
	}
	if p = viewrig.PlayedAnimation(); !p.ArrayNull || p.Count != 0 {
		t.Fatalf("no bindings: %+v, want a NULL array with count 0", p)
	}
	if _, err = v.PlayAnimation(nil, nil); err != nil {
		t.Fatal(err)
	}
	if p = viewrig.PlayedAnimation(); !p.AnimNull {
		t.Fatalf("a nil animation: %+v, want NULL", p)
	}
	calls := viewrig.PlayedAnimation().AnimCalls
	for k, c := range []struct {
		anim     view.Animation
		bindings []view.AnimationBinding
		want     string
	}{
		{anim, []view.AnimationBinding{{Target: "a\x00b", Item: item}}, "binding 0: target holds a NUL"},
		{anim, []view.AnimationBinding{{Target: "spin", Item: item}, {Target: "spin"}}, "binding 1: item is nil or not an item of this view"},
		{fakeAnimation{}, []view.AnimationBinding{{Target: "spin", Item: item}}, "animation: closed"},
	} {
		if _, err := v.PlayAnimation(c.anim, c.bindings); message(err) != c.want {
			t.Fatalf("refusal %d: %q, want %q", k, message(err), c.want)
		}
	}
	if got := viewrig.PlayedAnimation().AnimCalls; got != calls {
		t.Fatalf("a refusal before the library reached it: %d calls, was %d", got, calls)
	}

	if err := v.RemoveTrack(7); err != nil || viewrig.PlayedAnimation().RemovedTrack != 7 {
		t.Fatalf("RemoveTrack(7): %v, saw %d", err, viewrig.PlayedAnimation().RemovedTrack)
	}
	if err := item.SetVisible(false); err != nil {
		t.Fatal(err)
	}
	if id, on := viewrig.Visible(); id != item.ID() || on {
		t.Fatalf("SetVisible(false): item %d, on %v", id, on)
	}
	if err := other.SetVisible(true); err != nil {
		t.Fatal(err)
	}
	if id, on := viewrig.Visible(); id != other.ID() || !on {
		t.Fatalf("SetVisible(true): item %d, on %v", id, on)
	}
	for _, c := range []struct {
		nodes []uint32
		null  bool
		want  []uint32
	}{{[]uint32{0, 2}, false, []uint32{0, 2}}, {nil, true, nil}, {[]uint32{}, false, nil}} {
		if err := item.SetNodeGhosts(c.nodes); err != nil {
			t.Fatal(err)
		}
		id, null, n, nodes := viewrig.Ghosts()
		if id != item.ID() || null != c.null || n != uint32(len(c.nodes)) || !reflect.DeepEqual(nodes, c.want) {
			t.Fatalf("SetNodeGhosts(%v): item %d, null %v, count %d, nodes %v", c.nodes, id, null, n, nodes)
		}
	}

	viewrig.RefuseAnimations("play_animation: no item 9999")
	if track, err = v.PlayAnimation(anim, []view.AnimationBinding{{Target: "spin", Item: item}}); track != 0 || message(err) != "play_animation: no item 9999" {
		t.Fatalf("a refusal: track %d, %s", track, message(err))
	}
	viewrig.RefuseAnimations("timeline_remove: no track 1")
	if err := v.RemoveTrack(1); message(err) != "timeline_remove: no track 1" {
		t.Fatalf("remove refusal: %s", message(err))
	}
	viewrig.RefuseAnimations("set_item_visible: no item 9999")
	if err := item.SetVisible(true); message(err) != "set_item_visible: no item 9999" {
		t.Fatalf("visible refusal: %s", message(err))
	}
	viewrig.RefuseAnimations("set_node_ghosts: no item 9999")
	if err := item.SetNodeGhosts(nil); message(err) != "set_node_ghosts: no item 9999" {
		t.Fatalf("ghosts refusal: %s", message(err))
	}
}

// The anchors are the header's ALIGN codes, in its order.
func TestTheAnchorsAreTheHeadersAlignCodes(t *testing.T) {
	got := []view.Anchor{view.AnchorTopLeft, view.AnchorTop, view.AnchorTopRight, view.AnchorLeft, view.AnchorCentre,
		view.AnchorRight, view.AnchorBottomLeft, view.AnchorBottom, view.AnchorBottomRight}
	for k, a := range got {
		if uint32(a) != uint32(k) {
			t.Fatalf("anchor %d is %d", k, a)
		}
	}
}

// CadaclysmViewInputEvent as the header lays it out: 272 bytes, no implicit padding; 424 since
// 1.30 (its tail: TestPickingAndSnappingWire), 440 since 1.36 (the pick's t).
func TestTheInputEventIsTheHeaders126Layout(t *testing.T) {
	want := [21]uintptr{0, 4, 8, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64, 96, 136, 224, 268, 440}
	if got := viewrig.InputEventLayout(); got != want {
		t.Fatalf("CadaclysmViewInputEvent offsets and size: %v, want %v", got, want)
	}
}

// NextEvent turns each raw kind and modifier bit, given here by the header's numbers (kinds
// 1..11; SHIFT 1, CTRL 2, ALT 4, META 8), into its InputEvent: a swapped kind or bit in
// view.go fails. The kinds' names are Python's.
func TestNextEventReadsEachKindByTheHeadersNumbers(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "next_event")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	for k, name := range []string{"pointer_down", "pointer_move", "pointer_up", "wheel", "key_down", "key_up", "resize",
		"pick", "snap", "close", "timeline"} {
		if got := view.InputKind(k + 1).String(); got != name {
			t.Fatalf("kind %d is %q, want %q", k+1, got, name)
		}
	}
	viewrig.QueueEvents(
		viewrig.Event{Kind: 1, X: 10, Y: 20, Button: 2, Modifiers: 1 | 4, TimeMS: 5},
		viewrig.Event{Kind: 2, X: 11, Y: 21, Pointer: 1, PointerID: 3},
		viewrig.Event{Kind: 3, Pointer: 2},
		viewrig.Event{Kind: 4, X: 1, Y: 2, WheelY: -100, Modifiers: 2},
		viewrig.Event{Kind: 5, Key: "KeyR", Repeat: 1, Modifiers: 8, Dropped: 4},
		viewrig.Event{Kind: 6, Key: "KeyR"},
		viewrig.Event{Kind: 7, Width: 640, Height: 480},
		viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 2},
		viewrig.Event{Kind: 8},
		viewrig.Event{Kind: 9, SnapKind: 1, SnapEdge: 4},
		viewrig.Event{Kind: 9},
		viewrig.Event{Kind: 10, Eye: [3]float32{0, -5, 0}, Up: [3]float32{0, 0, 1}},
		viewrig.Event{Kind: 5, Key: strings.Repeat("A", 32)},
		viewrig.Event{Kind: 11, TimeMS: 7, Dropped: 2},
		viewrig.Event{Kind: 12},
	)
	var got []view.InputEvent
	for i := 0; i < 14; i++ {
		e, ok, err := v.NextEvent()
		if err != nil || !ok {
			t.Fatalf("event %d: %v %v", i, ok, err)
		}
		got = append(got, e)
	}
	kinds := make([]string, len(got))
	for i, e := range got {
		kinds[i] = e.Kind.String()
	}
	if strings.Join(kinds, " ") != "pointer_down pointer_move pointer_up wheel key_down key_up resize pick pick snap snap close key_down timeline" {
		t.Fatalf("the kinds: %v", kinds)
	}
	if d := got[0]; d.X != 10 || d.Y != 20 || d.Button != view.ButtonRight || d.Pointer != "mouse" || d.TimeMS != 5 ||
		!d.Shift || d.Ctrl || !d.Alt || d.Meta {
		t.Fatalf("POINTER_DOWN, SHIFT 1 and ALT 4: %+v", d)
	}
	if m := got[1]; m.Pointer != "touch" || m.PointerID != 3 || m.X != 11 || m.Shift {
		t.Fatalf("POINTER_MOVE: %+v", m)
	}
	if u := got[2]; u.Pointer != "pen" {
		t.Fatalf("POINTER_UP: %+v", u)
	}
	if w := got[3]; w.WheelY != -100 || w.X != 1 || w.Y != 2 || w.Shift || !w.Ctrl || w.Alt || w.Meta {
		t.Fatalf("WHEEL, CTRL 2: %+v", w)
	}
	if k := got[4]; k.Key != "KeyR" || !k.Repeat || k.Dropped != 4 || k.Shift || k.Ctrl || k.Alt || !k.Meta {
		t.Fatalf("KEY_DOWN, META 8: %+v", k)
	}
	if k := got[5]; k.Key != "KeyR" || k.Repeat {
		t.Fatalf("KEY_UP: %+v", k)
	}
	if r := got[6]; r.Width != 640 || r.Height != 480 {
		t.Fatalf("RESIZE: %+v", r)
	}
	if p := got[7].Pick; p == nil || p.Item != 3 || p.Clicks != 2 {
		t.Fatalf("PICK: %+v", got[7].Pick)
	}
	if got[8].Pick != nil {
		t.Fatalf("PICK of nothing: %+v", got[8].Pick)
	}
	if s := got[9].Snap; s == nil || s.Kind != view.SnapVertex || !s.HasEdge || s.Edge != 4 {
		t.Fatalf("SNAP: %+v", got[9].Snap)
	}
	if got[10].Snap != nil {
		t.Fatalf("SNAP of none: %+v", got[10].Snap)
	}
	if c := got[11].Camera; c == nil || c.Eye != [3]float32{0, -5, 0} || math.Abs(c.Azimuth+math.Pi/2) > 1e-6 || c.Pick != nil {
		t.Fatalf("CLOSE: %+v", got[11].Camera)
	}
	if got[12].Key != strings.Repeat("A", 32) {
		t.Fatalf("a 32-byte key name: %q", got[12].Key)
	}
	if tl := got[13]; tl.TimeMS != 7 || tl.Dropped != 2 || tl.Pick != nil || tl.Snap != nil || tl.Camera != nil || tl.Key != "" || tl.X != 0 || tl.Width != 0 {
		t.Fatalf("TIMELINE: the stamp and the drop count alone: %+v", tl)
	}
	if _, _, err := v.NextEvent(); message(err) != "next_event: kind 12 is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows" {
		t.Fatalf("kind 12: %s", message(err))
	}
	if _, ok, err := v.NextEvent(); ok || err != nil {
		t.Fatalf("an empty queue: %v %v", ok, err)
	}
	if calls, size := viewrig.EventCalls(); calls != 16 || size != 440 { // 1.36's event
		t.Fatalf("%d next_event calls, the struct's size %d", calls, size)
	}
	viewrig.RefuseEvents("cadaclysm_view_next_event: CadaclysmViewInputEvent.size is 8; this library needs at least 272")
	if _, _, err := v.NextEvent(); !strings.HasSuffix(message(err), "needs at least 272") {
		t.Fatalf("a failure other than no event: %s", message(err))
	}
}

// RunWith hands every event over; false closes the window: the event after it is not handed
// over, the camera is the close event's, the pick the last pick event's (none left for
// pick_result); a closed window still answers NextEvent, and CloseWindow on it is nothing.
func TestRunWithHandsEveryEventOverAndFalseCloses(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "next_event", "close", "pump_events", "pick_result_or_none", "orbit")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.PickLanded(false)
	viewrig.QueueEvents(viewrig.Event{Kind: 5, Key: "KeyR"}, viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1},
		viewrig.Event{Kind: 5, Key: "KeyQ"}, viewrig.Event{Kind: 6, Key: "KeyQ"})
	var seen []string
	cam, err := v.RunWith(func(e view.InputEvent) bool {
		seen = append(seen, e.Kind.String()+":"+e.Key)
		if e.Key == "KeyR" {
			if err := v.Orbit(1, 1); err != nil { // the callback may change the view
				t.Errorf("orbit in the callback: %v", err)
			}
		}
		return e.Key != "KeyQ"
	})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Join(seen, " ") != "key_down:KeyR pick: key_down:KeyQ" {
		t.Fatalf("false stops: %v", seen)
	}
	if viewrig.Closes() != 1 || !v.Closed() {
		t.Fatalf("returning false closed the window: %d closes, closed %v", viewrig.Closes(), v.Closed())
	}
	if cam.Eye != [3]float32{0, -5, 0} || cam.Pick == nil || cam.Pick.Item != 3 {
		t.Fatalf("the close event's camera, the pick event's pick: %+v", cam)
	}
	if _, waits := viewrig.Pumps(); len(waits) == 0 || waits[0] != 16 {
		t.Fatalf("pump(16): %v", waits)
	}
	if err := v.Frame(); !errors.Is(err, view.ErrWindowClosed) {
		t.Fatalf("a closed window's frame: %s", message(err))
	}
	if _, ok, err := v.NextEvent(); ok || err != nil {
		t.Fatalf("a closed window still answers next_event: %v %v", ok, err)
	}
	if err := v.CloseWindow(); err != nil || viewrig.Closes() != 1 {
		t.Fatalf("close_window on a closed window: %v, %d closes", err, viewrig.Closes())
	}
}

// The window closes by itself (pump answers CLOSED): its close event is handed over last,
// close is not called, and a pick pick_result still has is the one returned.
func TestRunWithEndsOnTheWindowsOwnClose(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "next_event", "close", "pump_events", "pick_result")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.SetPick(7, 0, 1, 1, false, [3]float32{})
	viewrig.QueueEvents(viewrig.Event{Kind: 7, Width: 5, Height: 6})
	viewrig.ClosingEvent(viewrig.Event{Kind: 10, Eye: [3]float32{7, 0, 0}, Up: [3]float32{0, 0, 1}})
	viewrig.PumpAnswers(view.OpenForTest, view.ClosedForTest)
	var seen []string
	cam, err := v.RunWith(func(e view.InputEvent) bool {
		seen = append(seen, e.Kind.String())
		return true
	})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Join(seen, " ") != "resize close" {
		t.Fatalf("the events: %v", seen)
	}
	if n, _ := viewrig.Pumps(); n != 2 || viewrig.Closes() != 0 || !v.Closed() {
		t.Fatalf("%d pumps, %d closes, closed %v", n, viewrig.Closes(), v.Closed())
	}
	if cam.Eye != [3]float32{7, 0, 0} || cam.Pick == nil || cam.Pick.Item != 7 {
		t.Fatalf("the window's own close: %+v", cam)
	}
}

// A failed pump is the library's message, and leaves the window open.
func TestRunWithAFailedPump(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "next_event", "close", "pump_events")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.PumpAnswers(0)
	if _, err := v.RunWith(func(view.InputEvent) bool { return true }); message(err) != "pump: refused" {
		t.Fatalf("a failed pump: %s", message(err))
	}
	if v.Closed() {
		t.Fatal("a failed pump closed the window")
	}
	if _, err := v.RunWith(nil); message(err) != "run: no callback" {
		t.Fatalf("no callback: %s", message(err))
	}
}

// 1.26 on the real library: an offscreen view queues nothing and has no window to close; with
// CADACLYSM_VIEW_TEST_QUEUE_INPUT=1 as it is made, it queues what Input hands it -- a key, a
// shifted right press, a left click on the red square (its pick landing on the next draw, the
// same answer LastPick gives), a wheel -- read back through NextEvent.
func TestTheRealLibraryQueuesInputUnderTheTestingHook(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	plain, err := view.Offscreen(32, 24, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	if _, ok, err := plain.NextEvent(); ok || err != nil {
		t.Fatalf("an offscreen view queues nothing: %v %v", ok, err)
	}
	if err := plain.CloseWindow(); !strings.HasSuffix(message(err), "only a view with a window of its own is closed") {
		t.Fatalf("an offscreen view's close_window: %s", message(err))
	}
	if plain.Closed() {
		t.Fatal("a refused close_window closed the view")
	}
	plain.Close()

	t.Setenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT", "1")
	v, err := view.Offscreen(64, 48, nil)
	os.Unsetenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT")
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item, err := v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0},
		Indices: []uint32{0, 1, 2, 0, 2, 3}, RGB: "red"})
	if err != nil {
		t.Fatal(err)
	}
	for _, err := range []error{v.Standard("top"), v.Frame(), v.Draw()} {
		if err != nil {
			t.Fatal(err)
		}
	}
	for _, e := range []view.Event{
		{Kind: view.EventKey, Key: "KeyZ", KeyDown: true},
		{Kind: view.EventDown, X: 32, Y: 24, Shift: true, Button: view.ButtonRight, TimeMS: 1000},
		{Kind: view.EventUp, X: 32, Y: 24, Button: view.ButtonRight, TimeMS: 1010},
		{Kind: view.EventDown, X: 32, Y: 24, TimeMS: 2000},
		{Kind: view.EventUp, X: 32, Y: 24, TimeMS: 2010},
	} {
		if _, err := v.Input(e); err != nil {
			t.Fatal(err)
		}
	}
	if err := v.Draw(); err != nil { // lands the click's pick
		t.Fatal(err)
	}
	if _, err := v.Input(view.Event{Kind: view.EventWheel, X: 3, Y: 4, WheelY: -100}); err != nil {
		t.Fatal(err)
	}
	var got []view.InputEvent
	for {
		e, ok, err := v.NextEvent()
		if err != nil {
			t.Fatal(err)
		}
		if !ok || len(got) > 64 {
			break
		}
		got = append(got, e)
	}
	kinds := make([]string, len(got))
	for i, e := range got {
		kinds[i] = e.Kind.String()
	}
	if strings.Join(kinds, " ") != "key_down pointer_down pointer_up pointer_down pointer_up pick wheel" {
		t.Fatalf("the events: %v", kinds)
	}
	if got[0].Key != "KeyZ" || got[0].Shift {
		t.Fatalf("the key: %+v", got[0])
	}
	if p := got[1]; p.Button != view.ButtonRight || !p.Shift || p.Ctrl || p.Alt || p.Meta || p.Pointer != "mouse" || p.X != 32 || p.Y != 24 {
		t.Fatalf("the shifted right press: %+v", p)
	}
	if p := got[3]; p.Button != view.ButtonLeft || p.Shift {
		t.Fatalf("the left press: %+v", p)
	}
	if w := got[6]; w.WheelY != -100 || w.X != 3 {
		t.Fatalf("the wheel: %+v", w)
	}
	if p := got[5].Pick; p == nil || p.Item != item.ID() || p.Clicks != 1 {
		t.Fatalf("the click's pick: %+v", got[5].Pick)
	}
	last, landed, err := v.LastPick()
	if err != nil || !landed || last.Item != got[5].Pick.Item {
		t.Fatalf("LastPick still has it: %+v %v %v", last, landed, err)
	}
}

// 1.25's stats on wgpu offscreen: an offscreen view's frames are its images, each counted once
// with its CPU time, triangles and draw calls; a draw that renders nothing counts none.
func TestStatsCountTheFramesDrawn(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	sv, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer sv.Close()
	if s := must(sv.Stats()); s.FramesDrawn != 0 || s.Triangles != 0 {
		t.Fatalf("a new view drew nothing: %+v", s)
	}
	must(sv.ShowSolid(must(blacksmith.Cuboid(20, 20, 20)), 0.05, nil))
	if err := sv.Draw(); err != nil {
		t.Fatal(err)
	}
	if s := must(sv.Stats()); s.FramesDrawn != 0 {
		t.Fatalf("an offscreen draw renders nothing: %+v", s)
	}
	must(sv.Image())
	s := must(sv.Stats())
	if s.FramesDrawn != 1 || s.LastFrameMs <= 0 || s.Triangles < 12 || s.DrawCalls < 1 {
		t.Fatalf("one frame, with its cost: %+v", s)
	}
	if s.LastGpuMs != -1 && (s.LastGpuMs < 0 || s.LastGpuMs >= 1000) {
		t.Fatalf("the GPU time: %v", s.LastGpuMs)
	}
	must(sv.Image())
	if s := must(sv.Stats()); s.FramesDrawn != 2 {
		t.Fatalf("each image counts: %+v", s)
	}
}

// 1.24's overlays on wgpu offscreen: a holed panel at the centre (its hole picks the part
// beneath), a stroked crosshair, text at the top right, an image moved from the bottom left
// to the bottom right, order, an outline, a removed overlay, and the refusals.
func TestOverlaysDrawPickAndMove(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	ov, err := view.Offscreen(200, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer ov.Close()
	if err := ov.SetBackground("black"); err != nil {
		t.Fatal(err)
	}
	cube := must(blacksmith.Cuboid(80, 80, 20))
	under := must(ov.ShowSolid(cube, 0.05, "#808080"))
	if err := ov.Standard("top"); err != nil {
		t.Fatal(err)
	}
	if err := ov.Frame(); err != nil {
		t.Fatal(err)
	}
	img := func() *image.RGBA { return must(ov.Image()) }
	is := func(m *image.RGBA, x, y int, r, g, b int) bool {
		c := m.RGBAAt(x, y)
		d := func(a uint8, w int) bool { return math.Abs(float64(int(a)-w)) < 40 }
		return d(c.R, r) && d(c.G, g) && d(c.B, b)
	}
	// A rounded panel with a round hole, filled red (an outline by default), at the window's centre.
	plateShape := must(must(must(must(blacksmith.Rect(60, 40)).Round(6, nil, false)).WithHole(must(blacksmith.Circle(8)))).ColouredText("red"))
	panel := must(ov.ShowOverlay(plateShape, view.AnchorCentre, 0, 0, &view.OverlayStyle{Fill: "red"}))
	m := img()
	if !is(m, 120, 60, 255, 0, 0) {
		t.Fatalf("the panel red right of its hole: %v", m.RGBAAt(120, 60))
	}
	if is(m, 100, 60, 255, 0, 0) {
		t.Fatal("the hole is filled")
	}
	if p := must(ov.Pick(120, 60, 0)); !p.Overlay || p.HasPoint || p.Item != panel.ID() {
		t.Fatalf("a pick on the panel: %+v", p)
	}
	if p := must(ov.Pick(100, 60, 0)); p.Overlay || p.Item != under.ID() {
		t.Fatalf("a pick in the hole reaches the part: %+v", p)
	}
	// A stroked crosshair of two open profiles, 20 px in from the top left.
	across := must(blacksmith.Polyline([][2]float64{{-8, 0}, {8, 0}}, false))
	down := must(blacksmith.Polyline([][2]float64{{0, -8}, {0, 8}}, false))
	cross := must(ov.ShowOverlayProfiles([]view.Profile{across, down}, view.AnchorTopLeft, 20, 20, &view.OverlayStyle{Stroke: "lime", StrokeWidth: 2}))
	m = img()
	if !is(m, 20, 20, 0, 255, 0) || !is(m, 26, 20, 0, 255, 0) || !is(m, 20, 14, 0, 255, 0) {
		t.Fatalf("the crosshair's arms: %v %v %v", m.RGBAAt(20, 20), m.RGBAAt(26, 20), m.RGBAAt(20, 14))
	}
	if is(m, 25, 25, 0, 255, 0) {
		t.Fatal("between the arms")
	}
	if p := must(ov.Pick(26, 21, 0)); !p.Overlay || p.Item != cross.ID() {
		t.Fatalf("a pick on the crosshair: %+v", p)
	}
	if curves := must(ov.ShowProfiles([]view.Profile{across, down}, "red")); curves == nil {
		t.Fatal("show_profiles: no item")
	}
	// Text at the top right, its box's corner 4 px in; SetText changes it.
	fps := must(ov.ShowOverlayText("FPS 60", view.AnchorTopRight, 4, 4, &view.TextOptions{Colour: "white", Size: 14, Box: "blue"}, 0))
	m = img()
	if !is(m, 194, 6, 0, 0, 255) || is(m, 197, 2, 0, 0, 255) {
		t.Fatalf("the text's box hangs from the top-right corner: %v %v", m.RGBAAt(194, 6), m.RGBAAt(197, 2))
	}
	if err := fps.SetText("FPS 120"); err != nil {
		t.Fatal(err)
	}
	if p := must(ov.Pick(194, 6, 0)); !p.Overlay || p.Item != fps.ID() {
		t.Fatalf("a pick on the text: %+v", p)
	}
	// An image, 2 x 2 yellow pixels drawn 10 x 10, at the bottom left; moved to the bottom right.
	var yellow []byte
	for k := 0; k < 4; k++ {
		yellow = append(yellow, 255, 255, 0, 255)
	}
	pic := must(ov.ShowOverlayImage(yellow, 2, 2, view.AnchorBottomLeft, 4, 4, &view.OverlayImageOptions{DrawWidth: 10, DrawHeight: 10}))
	if m = img(); !is(m, 8, 110, 255, 255, 0) {
		t.Fatalf("the image at the bottom left: %v", m.RGBAAt(8, 110))
	}
	if err := pic.MoveToAnchor(view.AnchorBottomRight, 4, 4); err != nil {
		t.Fatal(err)
	}
	if m = img(); pic.Anchor() != view.AnchorBottomRight || !is(m, 190, 110, 255, 255, 0) || is(m, 8, 110, 255, 255, 0) {
		t.Fatalf("moved to the bottom right: %v %v", m.RGBAAt(190, 110), m.RGBAAt(8, 110))
	}
	if err := pic.MoveTo(6, 6); err != nil {
		t.Fatal(err)
	}
	if m = img(); !is(m, 188, 108, 255, 255, 0) {
		t.Fatalf("moved, the anchor kept: %v", m.RGBAAt(188, 108))
	}
	// Order: a green square of order 1 shown first stays over a later blue one of order 0.
	sq := must(blacksmith.Rect(20, 20))
	must(ov.ShowOverlay(sq, view.AnchorBottomLeft, 60, 30, &view.OverlayStyle{Fill: "lime", Order: 1}))
	must(ov.ShowOverlay(sq, view.AnchorBottomLeft, 65, 30, &view.OverlayStyle{Fill: "blue"}))
	if m = img(); !is(m, 63, 90, 0, 255, 0) {
		t.Fatalf("order 1 over order 0: %v", m.RGBAAt(63, 90))
	}
	// An outline only: "none" fills nothing.
	outline := must(ov.ShowOverlay(sq, view.AnchorTop, 0, 30, &view.OverlayStyle{Fill: "none", Stroke: "white", StrokeWidth: 2}))
	if m = img(); !is(m, 110, 30, 255, 255, 255) || is(m, 100, 30, 255, 255, 255) {
		t.Fatalf("an outline, its inside not filled: %v %v", m.RGBAAt(110, 30), m.RGBAAt(100, 30))
	}
	// Removed: gone, and the part is picked there again.
	if err := panel.Remove(); err != nil {
		t.Fatal(err)
	}
	if m = img(); is(m, 120, 60, 255, 0, 0) {
		t.Fatal("a removed overlay draws")
	}
	if p := must(ov.Pick(120, 60, 0)); p.Overlay {
		t.Fatalf("a removed overlay is picked: %+v", p)
	}
	if err := outline.Remove(); err != nil {
		t.Fatal(err)
	}
	if msg := message(second3(ov.ShowOverlayCurves(make([]float32, 15), view.AnchorTopLeft, 0, 0, nil))); !strings.HasPrefix(msg, "show_overlay: 16 numbers a curve") {
		t.Fatalf("15 numbers: %s", msg)
	}
	if msg := message(cross.MoveTo(float32(math.NaN()), 0)); !strings.Contains(msg, "finite") {
		t.Fatalf("a NaN move: %s", msg)
	}
	if msg := message(second3(ov.ShowOverlayImage(yellow, 3, 2, view.AnchorTopLeft, 0, 0, nil))); !strings.HasPrefix(msg, "show_overlay_image: 3 x 2 pixels need 24 bytes") {
		t.Fatalf("image bytes: %s", msg)
	}
}

func second3(_ *view.Overlay, err error) error { return err }

// A profile is a sketch: with no style it is stroked -- in its own colour, else white -- and
// not filled; a fill draws only where given; fill only is a Fill and Stroke "none"; neither
// is refused.
func TestOverlayProfilesDrawAsTheirOutlineByDefault(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	ov, err := view.Offscreen(120, 80, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer ov.Close()
	if err := ov.SetBackground("black"); err != nil {
		t.Fatal(err)
	}
	square := must(blacksmith.Rect(40, 40)) // x 40..80, y 20..60 at the window's centre
	// edge: any pixel of row 40 across the right edge (x 80) passing ok -- a 1 px stroke may
	// fall across two columns.
	edge := func(m *image.RGBA, x0, x1 int, ok func(c color.RGBA) bool) bool {
		for x := x0; x <= x1; x++ {
			if ok(m.RGBAAt(x, 40)) {
				return true
			}
		}
		return false
	}
	white := func(c color.RGBA) bool { return c.R > 100 && c.G > 100 && c.B > 100 }
	red := func(c color.RGBA) bool { return c.R > 100 && c.G < 60 && c.B < 60 }
	dark := func(c color.RGBA) bool { return c.R < 40 && c.G < 40 && c.B < 40 }
	// (a) No style: a white edge, an unfilled inside.
	o := must(ov.ShowOverlay(square, view.AnchorCentre, 0, 0, nil))
	m := must(ov.Image())
	if !edge(m, 78, 82, white) {
		t.Fatalf("no style: the edge is stroked white: %v %v", m.RGBAAt(79, 40), m.RGBAAt(80, 40))
	}
	if !dark(m.RGBAAt(60, 40)) {
		t.Fatalf("no style: the inside is not filled: %v", m.RGBAAt(60, 40))
	}
	must0(t, o.Remove())
	// (b) A coloured profile: stroked in its colour, still not filled.
	o = must(ov.ShowOverlay(must(square.ColouredText("red")), view.AnchorCentre, 0, 0, nil))
	m = must(ov.Image())
	if !edge(m, 78, 82, red) || edge(m, 78, 82, white) {
		t.Fatalf("a coloured profile strokes in its colour: %v %v", m.RGBAAt(79, 40), m.RGBAAt(80, 40))
	}
	if !dark(m.RGBAAt(60, 40)) {
		t.Fatalf("a coloured profile is not filled: %v", m.RGBAAt(60, 40))
	}
	must0(t, o.Remove())
	// (c) Fill only: a Fill and Stroke "none".
	o = must(ov.ShowOverlay(square, view.AnchorCentre, 0, 0, &view.OverlayStyle{Fill: "lime", Stroke: "none"}))
	m = must(ov.Image())
	if c := m.RGBAAt(60, 40); c.G < 200 || c.R > 60 || c.B > 60 {
		t.Fatalf("fill only: the inside is lime: %v", c)
	}
	if edge(m, 76, 84, func(c color.RGBA) bool { return c.R > 60 || c.B > 60 }) {
		t.Fatal("fill only: a stroke on the edge")
	}
	must0(t, o.Remove())
	// Raw Beziers have no colour of their own: white.
	flat := must(square.ProfileBeziers())
	curves := make([]float32, len(flat))
	for i, f := range flat {
		curves[i] = float32(f)
	}
	o = must(ov.ShowOverlayCurves(curves, view.AnchorCentre, 0, 0, nil))
	if m = must(ov.Image()); !edge(m, 78, 82, white) || !dark(m.RGBAAt(60, 40)) {
		t.Fatalf("raw Beziers: stroked white, not filled: %v %v", m.RGBAAt(80, 40), m.RGBAAt(60, 40))
	}
	must0(t, o.Remove())
	// (d) Neither a fill nor a stroke: refused.
	if msg := message(second3(ov.ShowOverlay(square, view.AnchorCentre, 0, 0, &view.OverlayStyle{Fill: "none", Stroke: "none"}))); msg != "show_overlay: neither a fill nor a stroke" {
		t.Fatalf("both none: %q", msg)
	}
	if msg := message(second3(ov.ShowOverlay(square, view.AnchorCentre, 0, 0, &view.OverlayStyle{Stroke: " NONE "}))); msg != "show_overlay: neither a fill nor a stroke" {
		t.Fatalf("no fill and no stroke: %q", msg)
	}
}

func must0(t *testing.T, err error) {
	t.Helper()
	if err != nil {
		t.Fatal(err)
	}
}

// coloursDrawn is one picture of everything that takes a colour, each given as text or as
// the numbers the text names (in the forms the package took before colour text, so those
// keep compiling): the background, a mesh, a solid and its face colours, an item
// recoloured, lines, curves; with a scene, a node's colour and highlight.
func coloursDrawn(t *testing.T, text bool, scene *cadaclysm.Scene) *image.RGBA {
	t.Helper()
	v, err := view.Offscreen(160, 120, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	pick := func(words string, numbers view.Colour) view.Colour {
		if text {
			return words
		}
		return numbers
	}
	check := func(what string, err error) {
		t.Helper()
		if err != nil {
			t.Fatalf("%s: %v", what, err)
		}
	}
	check("grid off", v.SetLayer(view.LayerGrid, false))
	check("background", v.SetBackground(pick("#ff0", [3]float32{1, 1, 0})))
	square := []float32{-4, -1, 0, -2, -1, 0, -2, 1, 0, -4, 1, 0}
	triangles := []uint32{0, 1, 2, 0, 2, 3}
	_, err = v.ShowMesh(view.Mesh{Positions: square, Indices: triangles, RGB: pick("Red", &[3]float32{1, 0, 0})})
	check("show_mesh", err)
	lifted := append([]float32(nil), square...)
	for i := 1; i < len(lifted); i += 3 {
		lifted[i] += 2.5
	}
	recoloured, err := v.ShowMesh(view.Mesh{Positions: lifted, Indices: triangles})
	check("show_mesh", err)
	check("colour", recoloured.SetColour(pick("#00f", [3]float32{0, 0, 1})))
	cube, err := blacksmith.Cuboid(2, 2, 2)
	check("cuboid", err)
	defer cube.Close()
	solid, err := v.ShowSolid(cube, blacksmith.DefaultTolerance, pick("LIME", &[3]float32{0, 1, 0}))
	check("show_solid", err)
	if text {
		check("face_colours", solid.SetFaceColours([]uint32{0, 1}, []string{"00ff80", "black"}))
	} else {
		check("face_colours", solid.SetFaceColours([]uint32{0, 1}, [][4]float32{{0, 1, 128.0 / 255, 1}, {0, 0, 0, 1}}))
	}
	_, err = v.ShowLines([]float32{3, 0, 0, 5, 2, 2}, pick("#ffffff", &[3]float32{1, 1, 1}))
	check("show_lines", err)
	_, err = v.ShowCurves([]float32{3, -2, 0, 1, 4, -1, 0, 1, 5, -2, 1, 1, 6, -1, 0, 1},
		pick("purple", &[3]float32{128.0 / 255, 0, 128.0 / 255}))
	check("show_curves", err)
	if scene != nil {
		whole, err := v.ShowScene(scene)
		check("show the scene", err)
		check("node_colour", whole.SetNodeColour(0, pick("white", &[4]float32{1, 1, 1, 1})))
		check("node_highlight", whole.SetNodeHighlight(0, pick("#f00", &[4]float32{1, 0, 0, 1})))
	}
	check("iso", v.Standard("iso"))
	check("frame", v.Frame())
	picture, err := v.Image()
	check("image", err)
	return picture
}

// Colour text, read by the library's cadaclysm_view_parse_colour, draws the pixels its
// numbers draw in every call that takes a colour.
func TestColourTextDrawsItsNumbers(t *testing.T) {
	path := mechanism(t)
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	scene, err := cadaclysm.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer scene.Close()
	for _, with := range []*cadaclysm.Scene{nil, scene} {
		numbers, text := coloursDrawn(t, false, with), coloursDrawn(t, true, with)
		if n := differing(numbers, text); n != 0 || len(numbers.Pix) == 0 {
			t.Fatalf("colour text drew %d pixels unlike its numbers (with a scene: %v)", n, with != nil)
		}
	}
}

// Text the library refuses is refused with its message, and nothing reaches the view.
func TestRefusedColourTextIsTheLibrarysMessage(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	square, err := v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0},
		Indices: []uint32{0, 1, 2, 0, 2, 3}, RGB: "gray"})
	if err != nil {
		t.Fatal(err)
	}
	if err := v.Standard("top"); err != nil {
		t.Fatal(err)
	}
	if err := v.Frame(); err != nil {
		t.Fatal(err)
	}
	before, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	for _, bad := range []string{"blurple", "transparent", "rgb(1, 2, 3)", "#f00a", ""} {
		want := `cadaclysm_view_parse_colour: colour: "#rgb", "#rrggbb" or a CSS colour name, not '` + bad + "'"
		if got := message(square.SetColour(bad)); got != want {
			t.Errorf("Colour(%q): %s", bad, got)
		}
	}
	cube, err := blacksmith.Cuboid(1, 1, 1)
	if err != nil {
		t.Fatal(err)
	}
	defer cube.Close()
	for what, err := range map[string]error{
		"Background":    v.SetBackground("nope"),
		"ShowLines":     second(v.ShowLines([]float32{0, 0, 0, 1, 1, 1}, "nope")),
		"ShowCurves":    second(v.ShowCurves(make([]float32, 16), "nope")),
		"ShowMesh":      second(v.ShowMesh(view.Mesh{Positions: make([]float32, 9), Indices: []uint32{0, 1, 2}, RGB: "nope"})),
		"ShowSolid":     second(v.ShowSolid(cube, blacksmith.DefaultTolerance, "nope")),
		"FaceColours":   square.SetFaceColours([]uint32{0}, []string{"nope"}),
		"NodeColour":    square.SetNodeColour(0, "nope"),
		"NodeHighlight": square.SetNodeHighlight(0, "nope"),
	} {
		if !strings.HasSuffix(message(err), "not 'nope'") {
			t.Errorf("%s: %s", what, message(err))
		}
	}
	// Not a colour at all, and nil where a colour is needed: the package's own refusals.
	if got := message(square.SetColour(42)); got != "colour 42: numbers ([3]float32, [4]float32) or text, not a int" {
		t.Errorf("Colour(42): %s", got)
	}
	if got := message(v.SetBackground(nil)); got != "colour: nil is no colour (numbers or text)" {
		t.Errorf("Background(nil): %s", got)
	}
	after, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if n := differing(before, after); n != 0 {
		t.Fatalf("a refused colour reached the view: %d pixels changed", n)
	}
}

// textView is an offscreen wgpu view of size x size, the grid off, on a black background.
func textView(t *testing.T, size uint32) *view.View {
	t.Helper()
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(size, size, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	if err := v.SetLayer(view.LayerGrid, false); err != nil {
		t.Fatal(err)
	}
	if err := v.SetBackground("black"); err != nil {
		t.Fatal(err)
	}
	return v
}

// pixelsOf counts img's pixels near pure red, lime (green) and blue.
func pixelsOf(img *image.RGBA) (red, lime, blue int) {
	for i := 0; i+3 < len(img.Pix); i += 4 {
		r, g, b := img.Pix[i], img.Pix[i+1], img.Pix[i+2]
		switch {
		case r > 200 && g < 60 && b < 60:
			red++
		case g > 200 && r < 60 && b < 60:
			lime++
		case b > 200 && r < 60 && g < 60:
			blue++
		}
	}
	return
}

// bundledFont is the bundled font's file in the repository tree; "" in an SDK layout.
func bundledFont(t *testing.T) string {
	t.Helper()
	path := filepath.Join("..", "..", "..", "..", "cadaclysm-text", "fonts", "LiberationSans-Regular.ttf")
	if _, err := os.Stat(path); err != nil {
		t.Logf("the bundled font's file is not here (an SDK layout): %v", err)
		return ""
	}
	return path
}

// Python's test_text_shows_changes_and_picks_its_line_on_the_real_library: a label shown,
// SetText giving it a second line, a pick answering the item and the line hit as its face;
// the bundled font's own bytes load, and a label in that font shows.
func TestTextShowsChangesAndPicksItsLine(t *testing.T) {
	v := textView(t, 96)
	defer v.Close()
	// Top left at the anchor, the picture's centre (48, 48): line 0 runs y 48..68, line 1 68..88.
	item, err := v.ShowText("one", [3]float32{}, &view.TextOptions{Size: 20, Colour: "red", Align: "top-left", OnTop: true})
	if err != nil {
		t.Fatal(err)
	}
	if hit, err := v.Pick(52, 58, 0); err != nil || ids(hit) != [4]uint32{item.ID(), 0, 0, 1} {
		t.Fatalf("pick on line 0: %+v %v (item %d)", hit, err, item.ID())
	}
	if hit, err := v.Pick(52, 78, 0); err != nil || hit.Item != 0 {
		t.Fatalf("one line: nothing below it, but %+v %v", hit, err)
	}
	before, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if err := item.SetText("one\ntwo"); err != nil {
		t.Fatal(err)
	}
	if hit, err := v.Pick(52, 78, 0); err != nil || ids(hit) != [4]uint32{item.ID(), 0, 1, 1} {
		t.Fatalf("the second line, after SetText: %+v %v (item %d)", hit, err, item.ID())
	}
	after, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if differing(before, after) == 0 {
		t.Fatal("SetText changed nothing in the picture")
	}
	path := bundledFont(t)
	if path == "" {
		return
	}
	bytes, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	font, err := view.LoadFont(bytes)
	if err != nil || font < 1 {
		t.Fatalf("LoadFont of the bundled font's bytes: %d %v", font, err)
	}
	fromFile, err := view.LoadFontFile(path)
	if err != nil || fromFile < 1 {
		t.Fatalf("LoadFontFile of the bundled font: %d %v", fromFile, err)
	}
	other, err := v.ShowText("HHH", [3]float32{}, &view.TextOptions{Size: 20, Colour: "red", OnTop: true, Font: font})
	if err != nil {
		t.Fatalf("a label in a loaded font: %v", err)
	}
	if other.ID() <= item.ID() {
		t.Fatalf("the label in a loaded font is item %d, after %d", other.ID(), item.ID())
	}
}

// Lime glyphs on a red box draw both colours, the box the larger; without a box no red
// remains; a nil Padding is 4 (a larger box than Padding 0).
func TestTextDrawsItsColourOnItsBox(t *testing.T) {
	label := func(o *view.TextOptions) *image.RGBA {
		t.Helper()
		v := textView(t, 64)
		defer v.Close()
		if _, err := v.ShowText("HH", [3]float32{}, o); err != nil {
			t.Fatal(err)
		}
		img, err := v.Image()
		if err != nil {
			t.Fatal(err)
		}
		return img
	}
	red, lime, _ := pixelsOf(label(&view.TextOptions{Colour: "lime", Size: 24, Align: "centre", Box: "red", OnTop: true}))
	if lime <= 20 || red <= 50 || red <= lime {
		t.Fatalf("lime glyphs on a red box: %d lime, %d red pixels", lime, red)
	}
	noBoxRed, noBoxLime, _ := pixelsOf(label(&view.TextOptions{Colour: "lime", Size: 24, Align: "center", OnTop: true}))
	if noBoxRed != 0 || noBoxLime <= 20 {
		t.Fatalf("without a box: %d red, %d lime pixels", noBoxRed, noBoxLime)
	}
	// Numbers as well: three for the glyphs, four (with an alpha) for the box.
	_, numberLime, numberBlue := pixelsOf(label(&view.TextOptions{Colour: [3]float32{0, 1, 0}, Size: 24, Align: "centre",
		Box: [4]float32{0, 0, 1, 1}, OnTop: true}))
	if numberLime <= 20 || numberBlue <= 50 {
		t.Fatalf("number colours: %d lime, %d blue pixels", numberLime, numberBlue)
	}
	zero := float32(0)
	tight, _, _ := pixelsOf(label(&view.TextOptions{Colour: "lime", Size: 24, Align: "centre", Box: "red", Padding: &zero, OnTop: true}))
	if tight >= red {
		t.Fatalf("Padding 0 drew a box of %d red pixels, the default (4) %d", tight, red)
	}
}

// A nil *TextOptions, a zero TextOptions and DefaultTextOptions draw the same white
// 12-pixel label; the text layer off hides text (the picture of a blank view), on shows it.
func TestTextDefaultsAndItsLayer(t *testing.T) {
	blankView := textView(t, 64)
	defer blankView.Close()
	blank, err := blankView.Image()
	if err != nil {
		t.Fatal(err)
	}
	drawn := func(o *view.TextOptions) *image.RGBA {
		t.Helper()
		v := textView(t, 64)
		defer v.Close()
		if _, err := v.ShowText("Hi", [3]float32{}, o); err != nil {
			t.Fatal(err)
		}
		img, err := v.Image()
		if err != nil {
			t.Fatal(err)
		}
		return img
	}
	defaults := drawn(view.DefaultTextOptions())
	if differing(defaults, blank) == 0 {
		t.Fatal("the default label drew nothing")
	}
	for what, img := range map[string]*image.RGBA{"nil": drawn(nil), "zero": drawn(&view.TextOptions{})} {
		if n := differing(img, defaults); n != 0 {
			t.Fatalf("%s options drew %d pixels unlike DefaultTextOptions", what, n)
		}
	}
	if n := differing(drawn(&view.TextOptions{Size: 16}), defaults); n == 0 {
		t.Fatal("Size 16 drew the default 12-pixel label")
	}
	if n := differing(drawn(&view.TextOptions{Align: "top-right"}), defaults); n == 0 {
		t.Fatal("Align top-right drew the default bottom-left label")
	}
	v := textView(t, 64)
	defer v.Close()
	if _, err := v.ShowText("HH", [3]float32{}, &view.TextOptions{Size: 24, Align: "centre", OnTop: true}); err != nil {
		t.Fatal(err)
	}
	if err := v.SetLayer(view.LayerText, false); err != nil {
		t.Fatal(err)
	}
	off, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if n := differing(off, blank); n != 0 {
		t.Fatalf("the text layer off: %d pixels unlike a blank view", n)
	}
	if err := v.SetLayer(view.LayerText, true); err != nil {
		t.Fatal(err)
	}
	on, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if differing(on, blank) == 0 {
		t.Fatal("the text layer on shows nothing")
	}
}

// Text's refusals, in Python's words: an unknown mode or align, a NUL (before any call),
// the library's own reasons (a size not finite and positive, an unknown font, bytes that
// are no font), a font file that cannot be read, and a closed view.
func TestTextRefusals(t *testing.T) {
	v := textView(t, 64)
	item, err := v.ShowText("ok", [3]float32{}, nil)
	if err != nil {
		t.Fatal(err)
	}
	for what, c := range map[string]struct {
		got  error
		want string
	}{
		"mode":              {second(v.ShowText("x", [3]float32{}, &view.TextOptions{Mode: "screen"})), "mode 'screen': one of label, world"},
		"align":             {second(v.ShowText("x", [3]float32{}, &view.TextOptions{Align: "middle"})), "align 'middle': one of top-left, top, top-right, left, centre, center, right, bottom-left, bottom, bottom-right"},
		"NUL":               {second(v.ShowText("a\x00b", [3]float32{}, nil)), `text 'a\x00b': a NUL character cannot be shown (the C string ends there)`},
		"NUL in SetText":    {item.SetText("a\x00b"), `text 'a\x00b': a NUL character cannot be shown (the C string ends there)`},
		"mode before align": {second(v.ShowText("a\x00b", [3]float32{}, &view.TextOptions{Mode: "screen", Align: "middle"})), "mode 'screen': one of label, world"},
		"align before NUL":  {second(v.ShowText("a\x00b", [3]float32{}, &view.TextOptions{Align: "middle"})), "align 'middle': one of top-left, top, top-right, left, centre, center, right, bottom-left, bottom, bottom-right"},
	} {
		if got := message(c.got); got != c.want {
			t.Errorf("%s: %s, want %s", what, got, c.want)
		}
	}
	// "world" and "center" are taken.
	if _, err := v.ShowText("w", [3]float32{}, &view.TextOptions{Mode: "world", Align: "center", Size: 0.5}); err != nil {
		t.Errorf("world text, centred: %v", err)
	}
	if got := message(second(v.ShowText("x", [3]float32{}, &view.TextOptions{Size: -1}))); !strings.HasPrefix(got, "cadaclysm_view_show_text: ") || !strings.Contains(got, "height") {
		t.Errorf("Size -1: %s", got)
	}
	if got := message(second(v.ShowText("x", [3]float32{}, &view.TextOptions{Font: 999}))); !strings.HasPrefix(got, "cadaclysm_view_show_text: ") || !strings.Contains(got, "font") {
		t.Errorf("an unknown font: %s", got)
	}
	parallel := [3]float32{1, 0, 0}
	if got := message(second(v.ShowText("x", [3]float32{}, &view.TextOptions{Mode: "world", Right: &parallel, Up: &parallel}))); !strings.HasPrefix(got, "cadaclysm_view_show_text: ") {
		t.Errorf("world Right and Up parallel: %s", got)
	}
	if got := message(second(v.ShowText("x", [3]float32{}, &view.TextOptions{Colour: "nope"}))); !strings.HasSuffix(got, "not 'nope'") {
		t.Errorf("colour text refused: %s", got)
	}
	if got := message(second(v.ShowText("x", [3]float32{}, &view.TextOptions{Box: "nope"}))); !strings.HasSuffix(got, "not 'nope'") {
		t.Errorf("box colour text refused: %s", got)
	}
	if got := message(second2(view.LoadFont([]byte("not a font at all")))); !strings.HasPrefix(got, "cadaclysm_view_load_font: ") || !strings.Contains(got, "font") {
		t.Errorf("garbage font bytes: %s", got)
	}
	if _, err := view.LoadFont(nil); err == nil {
		t.Error("no font bytes at all were taken")
	}
	missing := filepath.Join(t.TempDir(), "no-such-font.ttf")
	if got := message(second2(view.LoadFontFile(missing))); !strings.HasPrefix(got, missing+": the font could not be read (") {
		t.Errorf("an unreadable font file: %s", got)
	}
	if err := v.Close(); err != nil {
		t.Fatal(err)
	}
	if err := second(v.ShowText("x", [3]float32{}, nil)); !errors.Is(err, view.ErrClosed) || message(err) != "cadaclysm_view_show_text: the view is closed" {
		t.Errorf("ShowText on a closed view: %s", message(err))
	}
	if err := item.SetText("x"); !errors.Is(err, view.ErrClosed) || message(err) != "cadaclysm_view_set_text: the view is closed" {
		t.Errorf("SetText on a closed view: %s", message(err))
	}
}

func second2(_ uint32, err error) error { return err }

// A NUL is refused before the library is reached: the label keeps its picture (the library
// would have taken "cut", the C string's part before the NUL).
func TestANulInTextNeverReachesTheLibrary(t *testing.T) {
	v := textView(t, 64)
	defer v.Close()
	item, err := v.ShowText("ok", [3]float32{}, nil)
	if err != nil {
		t.Fatal(err)
	}
	before, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if err := item.SetText("cut\x00short"); err == nil {
		t.Fatal("a NUL in SetText was taken")
	}
	after, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if n := differing(before, after); n != 0 {
		t.Fatalf("a refused SetText reached the view: %d pixels changed", n)
	}
}

// ---- view ABI 1.8: the pick's clicks and point, the double-click opt-in, focus, navigation ----

// ids is a pick's numbers: item, node, face, clicks.
func ids(p view.Pick) [4]uint32 { return [4]uint32{p.Item, p.Node, p.Face, p.Clicks} }

// A pick answer and Run's pick carry Clicks, and Point only where the library set one.
func TestAPickCarriesClicksAndThePointOnlyWhereSet(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "draw", "request_pick_in", "pick_result", "run")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.SetPick(3, 4, 5, 2, true, [3]float32{1.5, -2, 0.25})
	hit, err := v.Pick(1, 1, 0)
	if err != nil || ids(hit) != [4]uint32{3, 4, 5, 2} {
		t.Fatalf("a double click's hit: %+v %v", hit, err)
	}
	if !hit.HasPoint || hit.Point != [3]float32{1.5, -2, 0.25} {
		t.Fatalf("the point it hit: %v %v", hit.HasPoint, hit.Point)
	}
	// A Pick is a value: == compares what was picked, never where it was kept.
	if want := (view.Pick{Item: 3, Node: 4, Face: 5, Clicks: 2, HasPoint: true, Point: [3]float32{1.5, -2, 0.25}, ViewportLabel: -1}); hit != want {
		t.Fatalf("a pick compared by value: %+v != %+v", hit, want)
	}
	viewrig.SetPick(3, 4, 5, 1, false, [3]float32{9, 9, 9})
	flat, err := v.Pick(1, 1, 0)
	if err != nil || flat != (view.Pick{Item: 3, Node: 4, Face: 5, Clicks: 1, ViewportLabel: -1}) {
		t.Fatalf("has_point 0: the point bytes mean nothing, but %+v %v", flat, err)
	}
	viewrig.SetPick(7, 0, 0, 2, true, [3]float32{1, 2, 3})
	if hit, landed, err := v.LastPick(); err != nil || !landed || hit != (view.Pick{Item: 7, Clicks: 2, HasPoint: true, Point: [3]float32{1, 2, 3}, ViewportLabel: -1}) {
		t.Fatalf("the landed answer: %+v %v %v", hit, landed, err)
	}
	viewrig.SetPick(7, 0, 0, 2, false, [3]float32{1, 2, 3})
	cam, err := v.Run()
	if err != nil || cam.Pick == nil || *cam.Pick != (view.Pick{Item: 7, Clicks: 2, ViewportLabel: -1}) {
		t.Fatalf("run's pick: %+v %v", cam.Pick, err)
	}
}

func TestTheSnapStructIsTheHeaders(t *testing.T) {
	want := [12]uintptr{232, 4, 8, 32, 36, 40, 44, 48, 60, 72, 80, 84}
	if got := view.SnapLayoutForTest(); got != want {
		t.Fatalf("CadaclysmViewSnap: size and offsets %v, want %v", got, want)
	}
	if view.SnapVertex != 1 || view.SnapFace != 32 || view.SnapPlane != 128 || view.SnapAll != 0xFFF || view.SnapDefault != 0x4FF {
		t.Fatal("the snap kinds' bits moved")
	}
	if got := (view.SnapVertex | view.SnapEdge).String(); got != "vertex|edge" {
		t.Fatalf("kinds' names: %q", got)
	}
	if got := view.SnapKind(0).String(); got != "" {
		t.Fatalf("no kind: %q", got)
	}
}

// SetSnap hands the library the kinds' bits, the aperture and the marker; Snap and LastSnap
// read the answer whole (no edge for a face snap, Kind 0 for nothing); ClearSnap,
// SetWorkPlane and ClearWorkPlane reach the library with their arguments.
func TestSnapSettingsAndAnswersReachTheLibrary(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "draw", "set_snap", "request_snap_in", "snap_result", "clear_snap",
		"set_work_plane", "clear_work_plane")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	for _, c := range []struct {
		kinds      view.SnapKind
		aperture   float32
		marker     bool
		wantMarker uint32
	}{
		{view.SnapAll, 0, true, 1},
		{view.SnapVertex | view.SnapEdge, 6, false, 0},
		{0, 0, true, 1},
	} {
		if err := v.SetSnap(c.kinds, c.aperture, c.marker); err != nil {
			t.Fatal(err)
		}
		size, kinds, aperture, marker, _ := viewrig.SnapSettings()
		if size != 16 || kinds != uint32(c.kinds) || aperture != c.aperture || marker != c.wantMarker {
			t.Fatalf("SetSnap(%#x, %v, %v) handed size %d, kinds %#x, aperture %v, marker %d",
				uint32(c.kinds), c.aperture, c.marker, size, kinds, aperture, marker)
		}
	}

	viewrig.SetSnapAnswer(viewrig.Answer{Kind: 1, Point: [3]float64{-1, 1, 0}, Item: 3, Node: 4, Face: 5, Edge: 2,
		Tangent: [3]float32{1, 0, 0}, DistancePx: 2.5})
	s, err := v.Snap(10, 20, 1)
	want := view.Snap{Kind: view.SnapVertex, Point: [3]float64{-1, 1, 0}, Item: 3, Node: 4, Face: 5, Edge: 2, HasEdge: true,
		Tangent: [3]float32{1, 0, 0}, DistancePx: 2.5} // 1.30: Label "" as the rig leaves it, unlocked, no guides
	// A Snap is a value: == compares what was snapped.
	if err != nil || s != want {
		t.Fatalf("the vertex snap: %+v %v, want %+v", s, err, want)
	}
	if got := viewrig.Log(); got != "snap 1 10 20" {
		t.Fatalf("snap asked %q", got)
	}
	viewrig.SetSnapAnswer(viewrig.Answer{Kind: 4, Item: 3, Axis: [3]float32{0, 0, 1}, Radius: 2.5})
	if s, err := v.Snap(1, 1, 0); err != nil || s.Kind != view.SnapCentre || s.Axis != [3]float32{0, 0, 1} || s.Radius != 2.5 {
		t.Fatalf("the centre snap: %+v %v", s, err)
	}
	viewrig.SetSnapAnswer(viewrig.Answer{Kind: 32, Item: 3, Face: 5, Edge: 0xFFFFFFFF})
	if s, err := v.Snap(1, 1, 0); err != nil || s.Kind != view.SnapFace || s.HasEdge || s.Edge != 0 {
		t.Fatalf("a face snap has no edge: %+v %v", s, err)
	}
	viewrig.SetSnapAnswer(viewrig.Answer{Edge: 0xFFFFFFFF})
	if s, err := v.Snap(1, 1, 0); err != nil || s.Kind != 0 {
		t.Fatalf("kind 0 is nothing snapped: %+v %v", s, err)
	}

	viewrig.SetSnapAnswer(viewrig.Answer{Kind: 16, Item: 3, Edge: 1, Clicks: 1})
	if s, landed, err := v.LastSnap(); err != nil || !landed || s.Kind != view.SnapEdge || s.Clicks != 1 {
		t.Fatalf("the landed answer: %+v %v %v", s, landed, err)
	}
	viewrig.SnapLanded(false)
	viewrig.Say("cadaclysm_view_snap_result: no snap result")
	if _, landed, err := v.LastSnap(); err != nil || landed {
		t.Fatalf("nothing landed yet: %v %v", landed, err)
	}
	viewrig.Say("boom from snap_result")
	if _, _, err := v.LastSnap(); message(err) != "boom from snap_result" {
		t.Fatalf("the library's refusal: %s", message(err))
	}
	viewrig.Say("")
	viewrig.SnapLanded(true)

	if err := v.ClearSnap(); err != nil {
		t.Fatal(err)
	}
	if err := v.SetWorkPlane([3]float64{1, 2, 3}, [3]float64{1, 0, 0}, [3]float64{0, 0, 1}, 0.5); err != nil {
		t.Fatal(err)
	}
	if err := v.ClearWorkPlane(); err != nil {
		t.Fatal(err)
	}
	if got, tail := viewrig.Log(), "clear snap; work plane 1 2 3, 1 0 0, 0 0 1, 0.5; ground plane"; !strings.HasSuffix(got, tail) {
		t.Fatalf("the library saw %q", got)
	}
}

// Python's test_a_snap_on_the_real_library_finds_the_squares_corner and
// test_snapping_is_off_until_set_snap: the red square with its four sides, from the top, on a
// 64 x 48 view. Snapping is off until SetSnap; then a snap 3 pixels inside the topmost (then
// leftmost) pixel that is not the background answers that corner, (-1, 1, 0), as a vertex of
// the square's item; a face snap lands on the face; off again, nothing.
func TestASnapFindsTheSquaresCorner(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	if err := v.SetLayer(view.LayerGrid, false); err != nil {
		t.Fatal(err)
	}
	square := []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0}
	var outline []float32
	for i := 0; i < 4; i++ {
		for _, k := range []int{i, (i + 1) % 4} {
			outline = append(outline, square[3*k:3*k+3]...)
		}
	}
	item, err := v.ShowMesh(view.Mesh{Positions: square, Indices: []uint32{0, 1, 2, 0, 2, 3}, Edges: outline,
		RGB: &[3]float32{1, 0, 0}})
	if err != nil {
		t.Fatal(err)
	}
	if err := v.Standard("top"); err != nil {
		t.Fatal(err)
	}
	if err := v.Frame(); err != nil {
		t.Fatal(err)
	}
	img, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	if s, err := v.Snap(32, 24, 0); err != nil || s.Kind != 0 {
		t.Fatalf("a view starts with snapping off: %+v %v", s, err)
	}
	if err := v.SetSnap(view.SnapAll, 0, true); err != nil {
		t.Fatal(err)
	}
	bg := img.RGBAAt(0, 0)
	cx, cy := -1, -1
	for y := 0; y < img.Bounds().Dy() && cy < 0; y++ {
		for x := 0; x < img.Bounds().Dx(); x++ {
			if p := img.RGBAAt(x, y); p.R != bg.R || p.G != bg.G || p.B != bg.B {
				cx, cy = x, y
				break
			}
		}
	}
	if cy < 0 {
		t.Fatal("the square drew nothing")
	}
	s, err := v.Snap(uint32(cx+3), uint32(cy+3), 0)
	if err != nil || s.Kind != view.SnapVertex || s.Item != item.ID() {
		t.Fatalf("the corner's snap: %+v %v (item %d)", s, err, item.ID())
	}
	for i, want := range [3]float64{-1, 1, 0} {
		if math.Abs(s.Point[i]-want) > 1e-6 {
			t.Fatalf("the corner is (-1, 1, 0), not %v", s.Point)
		}
	}
	if !s.HasEdge || s.Clicks != 0 {
		t.Fatalf("a vertex snap lies on an edge, asked by the host: %+v", s)
	}
	if err := v.ClearSnap(); err != nil {
		t.Fatal(err)
	}
	if err := v.SetSnap(view.SnapFace, 0, true); err != nil {
		t.Fatal(err)
	}
	if f, err := v.Snap(32, 24, 0); err != nil || f.Kind != view.SnapFace || f.Item != item.ID() || f.HasEdge {
		t.Fatalf("the face snap: %+v %v", f, err)
	}
	if err := v.SetSnap(0, 0, true); err != nil {
		t.Fatal(err)
	}
	if n, err := v.Snap(32, 24, 0); err != nil || n.Kind != 0 {
		t.Fatalf("snapping off answers nothing: %+v %v", n, err)
	}
}

// SetDoubleClickFrames, Focus and Navigation reach the library with their arguments; a
// point the library refuses is its own reason.
func TestDoubleClickFramesFocusAndNavigationReachTheLibrary(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "set_double_click_frames", "focus", "navigation")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	if err := v.SetDoubleClickFrames(true); err != nil {
		t.Fatal(err)
	}
	if err := v.SetDoubleClickFrames(false); err != nil {
		t.Fatal(err)
	}
	if err := v.Focus([3]float32{1, -2, 3.5}); err != nil {
		t.Fatal(err)
	}
	if n, err := v.Navigation(); err != nil || n != view.NavigationOrbit || n.String() != "orbit" {
		t.Fatalf("navigation: %v %v", n, err)
	}
	viewrig.SetNavigation(1)
	if n, err := v.Navigation(); err != nil || n != view.NavigationFly || n.String() != "fly" {
		t.Fatalf("navigation: %v %v", n, err)
	}
	want := "double click frames on; double click frames off; focus 1 -2 3.5; navigation; navigation"
	if got := viewrig.Log(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	if err := v.Focus([3]float32{float32(math.NaN()), 0, 0}); message(err) != "cadaclysm_view_focus: the point is not finite" {
		t.Fatalf("a point not finite: %s", message(err))
	}
	v.Close()
	if err := v.Focus([3]float32{}); !errors.Is(err, view.ErrClosed) || err.Error() != "cadaclysm_view_focus: the view is closed" {
		t.Fatalf("focus on a closed view: %s", message(err))
	}
	if _, err := v.Navigation(); !errors.Is(err, view.ErrClosed) {
		t.Fatalf("navigation on a closed view: %s", message(err))
	}
	if err := v.SetDoubleClickFrames(true); !errors.Is(err, view.ErrClosed) {
		t.Fatalf("set_double_click_frames on a closed view: %s", message(err))
	}
}

// framedSquare is a red square seen from the top, zoomed out so a framing visibly changes the
// picture, on a 64 x 48 offscreen wgpu view.
func framedSquare(t *testing.T) (*view.View, *view.Item) {
	t.Helper()
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	if err := v.SetLayer(view.LayerGrid, false); err != nil {
		t.Fatal(err)
	}
	item, err := v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0},
		Indices: []uint32{0, 1, 2, 0, 2, 3}, RGB: &[3]float32{1, 0, 0}})
	if err != nil {
		t.Fatal(err)
	}
	for _, step := range []error{v.Standard("top"), v.Frame(), v.Zoom(-3), v.Draw()} {
		if step != nil {
			t.Fatal(step)
		}
	}
	return v, item
}

// doubleClick is down, up, down, up of the left button at one pixel within the double-click time.
func doubleClick(t *testing.T, v *view.View, x, y float32) {
	t.Helper()
	for _, e := range []struct {
		kind uint32
		at   float64
	}{{view.EventDown, 0}, {view.EventUp, 10}, {view.EventDown, 60}, {view.EventUp, 70}} {
		if _, err := v.Input(view.Event{Kind: e.kind, Pointer: view.PointerMouse, Button: view.ButtonLeft, X: x, Y: y, TimeMS: 1000 + e.at}); err != nil {
			t.Fatal(err)
		}
	}
}

// land is the answer an input asked for, read through LastPick as the view's draws land it
// (ten seconds of wall time, 10 ms a draw, as Python's pick waits).
func land(t *testing.T, v *view.View) view.Pick {
	t.Helper()
	for end := time.Now().Add(10 * time.Second); time.Now().Before(end); time.Sleep(10 * time.Millisecond) {
		if err := v.Draw(); err != nil {
			t.Fatal(err)
		}
		hit, landed, err := v.LastPick()
		if err != nil {
			t.Fatal(err)
		}
		if landed {
			return hit
		}
	}
	t.Fatal("the pick never landed")
	return view.Pick{}
}

func image0(t *testing.T, v *view.View) *image.RGBA {
	t.Helper()
	img, err := v.Image()
	if err != nil {
		t.Fatal(err)
	}
	return img
}

// A double click through Input answers Clicks 2 with the point hit and leaves the picture.
func TestADoubleClickAnswersClicks2AndLeavesThePicture(t *testing.T) {
	v, item := framedSquare(t)
	defer v.Close()
	before := image0(t, v)
	if hit, landed, err := v.LastPick(); err != nil || landed {
		t.Fatalf("nothing clicked yet, but LastPick: %+v %v %v", hit, landed, err)
	}
	doubleClick(t, v, 32, 24)
	hit := land(t, v)
	if hit.Item != item.ID() || hit.Clicks != 2 {
		t.Fatalf("a double click's answer: %+v (item %d)", hit, item.ID())
	}
	if !hit.HasPoint || math.Abs(float64(hit.Point[2])) > 1e-3 || math.Abs(float64(hit.Point[0])) > 0.2 {
		t.Fatalf("the square's centre, z 0: %v %v", hit.HasPoint, hit.Point)
	}
	if n := differing(before, image0(t, v)); n != 0 {
		t.Fatalf("a double click moved the picture by default: %d pixels changed", n)
	}
	if again, landed, err := v.LastPick(); err != nil || landed {
		t.Fatalf("each answer is read once, but LastPick: %+v %v %v", again, landed, err)
	}
	// One click on the background, well after: landed, with nothing hit.
	for _, e := range []struct {
		kind uint32
		at   float64
	}{{view.EventDown, 5000}, {view.EventUp, 5010}} {
		if _, err := v.Input(view.Event{Kind: e.kind, Pointer: view.PointerMouse, Button: view.ButtonLeft, X: 1, Y: 1, TimeMS: e.at}); err != nil {
			t.Fatal(err)
		}
	}
	if miss := land(t, v); miss.Item != 0 || miss.HasPoint || miss.Clicks != 1 {
		t.Fatalf("a click on the background: %+v, want Item 0, no point, Clicks 1", miss)
	}
}

// SetDoubleClickFrames(true) makes the same double click frame what it hit.
func TestOptedInADoubleClickFrames(t *testing.T) {
	v, _ := framedSquare(t)
	defer v.Close()
	before := image0(t, v)
	if err := v.SetDoubleClickFrames(true); err != nil {
		t.Fatal(err)
	}
	doubleClick(t, v, 32, 24)
	if hit := land(t, v); hit.Clicks != 2 {
		t.Fatalf("opted in: still a pick of clicks 2, but %+v", hit)
	}
	if n := differing(before, image0(t, v)); n == 0 {
		t.Fatal("opted in, the double click did not frame what it hit")
	}
}

// Navigation is fly after a fly key (and stays after it is let go), Tab toggles it, Focus
// leaves it.
func TestNavigationFliesAfterAFlyKeyUntilTabOrFocus(t *testing.T) {
	v, _ := framedSquare(t)
	defer v.Close()
	key := func(k string) {
		for _, down := range []bool{true, false} {
			if _, err := v.Input(view.Event{Kind: view.EventKey, Key: k, KeyDown: down}); err != nil {
				t.Fatal(err)
			}
		}
	}
	nav := func() view.Navigation {
		n, err := v.Navigation()
		if err != nil {
			t.Fatal(err)
		}
		return n
	}
	if n := nav(); n != view.NavigationOrbit {
		t.Fatalf("a new view: %v", n)
	}
	key("KeyW")
	if n := nav(); n != view.NavigationFly {
		t.Fatalf("after KeyW (let go): %v, want fly", n)
	}
	key("Tab")
	if n := nav(); n != view.NavigationOrbit {
		t.Fatalf("after Tab: %v, want orbit", n)
	}
	key("KeyW")
	if err := v.Focus([3]float32{1, 2, 3}); err != nil {
		t.Fatal(err)
	}
	if n := nav(); n != view.NavigationOrbit {
		t.Fatalf("after Focus: %v, want orbit", n)
	}
}

// Focus moves the orbit point -- the centre then looks at it -- and focus back restores the
// picture; a point not finite is the library's refusal.
func TestFocusMovesTheOrbitPoint(t *testing.T) {
	v, _ := framedSquare(t)
	defer v.Close()
	before := image0(t, v)
	if hit, err := v.Pick(32, 24, 0); err != nil || !hit.HasPoint || math.Abs(float64(hit.Point[0])) > 0.2 {
		t.Fatalf("the centre looks at the middle of the square: %+v %v", hit, err)
	}
	if err := v.Focus([3]float32{0.5, 0, 0}); err != nil {
		t.Fatal(err)
	}
	if hit, err := v.Pick(32, 24, 0); err != nil || !hit.HasPoint || math.Abs(float64(hit.Point[0])-0.5) > 0.1 {
		t.Fatalf("the centre now looks at x = 0.5: %+v %v", hit, err)
	}
	if n := differing(before, image0(t, v)); n == 0 {
		t.Fatal("focus did not move the picture")
	}
	if err := v.Focus([3]float32{0, 0, 0}); err != nil {
		t.Fatal(err)
	}
	if n := differing(before, image0(t, v)); n != 0 {
		t.Fatalf("focus back did not restore the picture: %d pixels changed", n)
	}
	if err := v.Focus([3]float32{float32(math.Inf(1)), 0, 0}); err == nil || !strings.HasPrefix(err.Error(), "cadaclysm_view_focus") {
		t.Fatalf("a point not finite: %s", message(err))
	}
}

// ---- view ABI 1.7: the machining view and the timeline ----

var machiningCalls = []string{"last_error", "create", "destroy", "show_machining", "remove", "machining_seek",
	"machining_colour_by", "machining_overlays", "machining_info", "machining_heights", "timeline_play",
	"timeline_pause", "timeline_seek", "timeline_set_loop", "timeline_time", "timeline_duration",
	"timeline_playing", "timeline_status"}

func ptr(x float64) *float64 { return &x }

var (
	flatTool   = view.MachiningTool{Number: 3, Shape: "flat", Diameter: 6, FluteLength: 20}
	boxStock   = view.MachiningStock{Min: [3]float64{-42, -27, 0}, Max: [3]float64{42, 27, 14}}
	oneProgram = []view.MachiningProgram{{Tool: flatTool, Gcode: "G0 X1"}}
)

func machiningRig(t *testing.T) (*view.View, *view.Machining) {
	t.Helper()
	rig(t, machiningCalls...)
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { v.Close() })
	m, err := v.ShowMachining(oneProgram, boxStock, nil, nil)
	if err != nil || m == nil || m.ID() != 21 {
		t.Fatalf("show_machining: %v", err)
	}
	return v, m
}

// F1: programs, stock, part and options reach the library as given (every array C memory
// the library could read), with the struct sizes, and no part and no options are NULL and
// zeros -- a skin of 0 is given (skin_set 1), no skin is not.
func TestShowMachiningReachesTheContractAndReturnsAMachining(t *testing.T) {
	rig(t, machiningCalls...)
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	programs := []view.MachiningProgram{
		{Tool: view.MachiningTool{Number: 1, Shape: "flat", Diameter: 6, FluteLength: 20}, Gcode: "G0 X1\nG1 Z-1 F100"},
		{Tool: view.MachiningTool{Number: 2, Shape: "vbit", Diameter: 8, Angle: math.Pi / 2}, Gcode: "M30"},
		{Tool: view.MachiningTool{Number: 3, Shape: "bullnose", Diameter: 10, CornerRadius: 1.5}, Gcode: ""},
	}
	part := &view.MachiningPart{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0}, Indices: []uint32{0, 1, 2, 2, 1, 3}}
	m, err := v.ShowMachining(programs, boxStock, part, &view.MachiningOptions{Cell: ptr(0.5), Tolerance: ptr(0.02), Skin: ptr(0), RapidRate: ptr(4000)})
	if err != nil || m == nil || m.ID() != 21 || m.Item == nil {
		t.Fatalf("show_machining: %v", err)
	}
	s := viewrig.Machining()
	if s.Calls != 1 || s.ProgramCount != 3 || len(s.Programs) != 3 {
		t.Fatalf("the library saw %d calls, %d programs", s.Calls, s.ProgramCount)
	}
	if s.Size == 0 || s.ProgramSize == 0 || s.Programs[1].Size != s.ProgramSize || s.Programs[2].Size != s.ProgramSize {
		t.Fatalf("sizes: struct %d, programs %d, %d, %d", s.Size, s.ProgramSize, s.Programs[1].Size, s.Programs[2].Size)
	}
	want := []viewrig.ProgramSeen{
		{Size: s.ProgramSize, Number: 1, Shape: 0, Diameter: 6, FluteLength: 20, Gcode: "G0 X1\nG1 Z-1 F100"},
		{Size: s.ProgramSize, Number: 2, Shape: 3, Diameter: 8, Angle: math.Pi / 2, Gcode: "M30"},
		{Size: s.ProgramSize, Number: 3, Shape: 4, Diameter: 10, CornerRadius: 1.5, Gcode: ""},
	}
	for i := range want {
		if s.Programs[i] != want[i] {
			t.Errorf("program %d: %+v, wanted %+v", i, s.Programs[i], want[i])
		}
	}
	if s.StockMin != boxStock.Min || s.StockMax != boxStock.Max {
		t.Errorf("stock %v %v", s.StockMin, s.StockMax)
	}
	if s.PartNull || s.PartVertices != 4 || s.PartIndices != 6 || !sameFloats(s.PartPositions, part.Positions) || len(s.PartTriangles) != 6 || s.PartTriangles[5] != 3 {
		t.Errorf("part: %+v", s)
	}
	if s.Cell != 0.5 || s.Tolerance != 0.02 || s.Skin != 0 || s.SkinSet != 1 || s.RapidRate != 4000 {
		t.Errorf("options: %+v", s)
	}

	if _, err := v.ShowMachining(oneProgram, boxStock, nil, nil); err != nil {
		t.Fatal(err)
	}
	s = viewrig.Machining()
	if !s.PartNull || s.PartVertices != 0 || s.PartIndices != 0 || s.Cell != 0 || s.Tolerance != 0 || s.RapidRate != 0 || s.SkinSet != 0 {
		t.Errorf("no part, no options: %+v", s)
	}
	if _, err := v.ShowMachining(oneProgram, boxStock, nil, &view.MachiningOptions{}); err != nil || viewrig.Machining().SkinSet != 0 {
		t.Errorf("empty options: %v, skin_set %d", err, viewrig.Machining().SkinSet)
	}
	// An empty part is a part of nothing: counts 0, the arrays not NULL.
	if _, err := v.ShowMachining(oneProgram, boxStock, &view.MachiningPart{}, nil); err != nil || viewrig.Machining().PartNull || viewrig.Machining().PartVertices != 0 {
		t.Errorf("an empty part: %v, %+v", err, viewrig.Machining())
	}
	// No programs reach the library, which refuses them in its own words, as Python's.
	viewrig.Say("cadaclysm_view_show_machining: at least one program")
	before := viewrig.Machining().Calls
	if _, err := v.ShowMachining(nil, boxStock, nil, nil); message(err) != "cadaclysm_view_show_machining: at least one program" || viewrig.Machining().Calls != before+1 {
		t.Errorf("no programs: %s", message(err))
	}
}

// F2: what is wrong is refused before the library, in Python's words.
func TestShowMachiningRefusalsNeverReachTheLibrary(t *testing.T) {
	rig(t, machiningCalls...)
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	nan, inf := math.NaN(), math.Inf(1)
	withTool := func(f func(*view.MachiningTool)) []view.MachiningProgram {
		tool := flatTool
		f(&tool)
		return []view.MachiningProgram{{Tool: tool, Gcode: "G0"}}
	}
	triangle := []float32{0, 0, 0, 1, 0, 0, 0, 1, 0}
	cases := []struct {
		name     string
		programs []view.MachiningProgram
		stock    view.MachiningStock
		part     *view.MachiningPart
		options  *view.MachiningOptions
		want     string
	}{
		{"shape", withTool(func(x *view.MachiningTool) { x.Shape = "laser" }), boxStock, nil, nil, "shape 'laser': one of flat, ball, drill, vbit, bullnose"},
		{"no shape", withTool(func(x *view.MachiningTool) { x.Shape = "" }), boxStock, nil, nil, "shape '': one of flat, ball, drill, vbit, bullnose"},
		{"diameter", withTool(func(x *view.MachiningTool) { x.Diameter = nan }), boxStock, nil, nil, "tool: diameter, flute_length, angle and corner_radius are finite numbers"},
		{"flute", withTool(func(x *view.MachiningTool) { x.FluteLength = inf }), boxStock, nil, nil, "tool: diameter, flute_length, angle and corner_radius are finite numbers"},
		{"angle", withTool(func(x *view.MachiningTool) { x.Angle = inf }), boxStock, nil, nil, "tool: diameter, flute_length, angle and corner_radius are finite numbers"},
		{"corner", withTool(func(x *view.MachiningTool) { x.CornerRadius = nan }), boxStock, nil, nil, "tool: diameter, flute_length, angle and corner_radius are finite numbers"},
		{"nul", []view.MachiningProgram{{Tool: flatTool, Gcode: "G0\x00X1"}}, boxStock, nil, nil, "gcode: a NUL character cannot be sent (the C string ends there)"},
		{"stock", oneProgram, view.MachiningStock{Min: [3]float64{0, 0, nan}, Max: boxStock.Max}, nil, nil, "stock: min and max are finite numbers"},
		{"stock max", oneProgram, view.MachiningStock{Min: boxStock.Min, Max: [3]float64{0, inf, 0}}, nil, nil, "stock: min and max are finite numbers"},
		{"positions", oneProgram, boxStock, &view.MachiningPart{Positions: []float32{0, 0, 0, 1, 0}, Indices: nil}, nil, "part positions: 5 numbers is not a whole number of x y z triples"},
		{"nan position", oneProgram, boxStock, &view.MachiningPart{Positions: []float32{0, 0, float32(nan)}, Indices: nil}, nil, "part positions: finite numbers"},
		{"indices", oneProgram, boxStock, &view.MachiningPart{Positions: triangle, Indices: []uint32{0, 1}}, nil, "part indices: 2 is not a whole number of triangles"},
		{"past", oneProgram, boxStock, &view.MachiningPart{Positions: triangle, Indices: []uint32{0, 1, 3}}, nil, "part indices: 3 is past the last of 3 vertices"},
		{"past a lot", oneProgram, boxStock, &view.MachiningPart{Positions: triangle, Indices: []uint32{0, 1, math.MaxUint32}}, nil, "part indices: 4294967295 is past the last of 3 vertices"},
		{"cell", oneProgram, boxStock, nil, &view.MachiningOptions{Cell: ptr(nan)}, "show_machining options: cell, tolerance, skin and rapid_rate are finite numbers"},
		{"rapid", oneProgram, boxStock, nil, &view.MachiningOptions{RapidRate: ptr(inf)}, "show_machining options: cell, tolerance, skin and rapid_rate are finite numbers"},
	}
	for _, c := range cases {
		m, err := v.ShowMachining(c.programs, c.stock, c.part, c.options)
		if message(err) != c.want || m != nil {
			t.Errorf("%s: %s", c.name, message(err))
		}
	}
	if _, _, calls := viewrig.Seen(); calls != 0 {
		t.Fatalf("a refused show_machining reached the library (%d calls)", calls)
	}
	// A closed view is refused with the call's name.
	w, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	w.Close()
	if _, err := w.ShowMachining(oneProgram, boxStock, nil, nil); !errors.Is(err, view.ErrClosed) || !strings.HasPrefix(err.Error(), "cadaclysm_view_show_machining") {
		t.Errorf("a closed view: %s", message(err))
	}
}

// F3: every Machining method reaches its call with the item's id and its arguments; Info
// hands the library a struct of its size; Heights asks for exactly nx * ny floats, row y then x.
func TestMachiningMethodsReachTheirCalls(t *testing.T) {
	_, m := machiningRig(t)
	for _, err := range []error{m.SeekMove(7), m.SetColourBy("height"), m.SetColourBy("tool"), m.SetColourBy("deviation"),
		m.SetOverlays(true, false), m.SetOverlays(false, true)} {
		if err != nil {
			t.Fatal(err)
		}
	}
	viewrig.SetInfo(638, 370, 3, 2, 0.5, [2]float32{-1.5, 2.5}, 893.25)
	info, err := m.Info()
	if err != nil || info != (view.MachiningInfo{Moves: 638, Move: 370, Nx: 3, Ny: 2, Cell: 0.5, Min: [2]float32{-1.5, 2.5}, CycleTime: 893.25}) {
		t.Fatalf("info %+v: %v", info, err)
	}
	if viewrig.InfoSize() < 40 {
		t.Errorf("info was handed a struct of %d bytes", viewrig.InfoSize())
	}
	z, err := m.Heights()
	if err != nil || !sameFloats(z, []float32{0, 0.5, 1, 1.5, 2, 2.5}) || viewrig.HeightsCapacity() != 6 {
		t.Fatalf("heights %v (capacity %d): %v", z, viewrig.HeightsCapacity(), err)
	}
	want := "seek 21 7; colour_by 21 0; colour_by 21 1; colour_by 21 2; overlays 21 1 0; overlays 21 0 1; info 21; info 21; heights 21 6"
	if got := viewrig.Log(); got != want {
		t.Fatalf("the library saw\n %s\nwanted\n %s", got, want)
	}
	// An empty grid is an empty slice, with a buffer the library may point at.
	viewrig.SetInfo(0, 0, 0, 0, 0.5, [2]float32{}, 0)
	if z, err := m.Heights(); err != nil || len(z) != 0 {
		t.Errorf("an empty grid: %v %v", z, err)
	}
}

// F4: a mode that is none of the three is refused before the library; the library's
// refusals are its own words; a machining of a closed view says so.
func TestMachiningRefusals(t *testing.T) {
	v, m := machiningRig(t)
	if err := m.SetColourBy("rainbow"); message(err) != "mode 'rainbow': one of height, tool, deviation" {
		t.Errorf("a mode: %s", message(err))
	}
	if viewrig.Log() != "" {
		t.Errorf("a refused mode reached the library: %s", viewrig.Log())
	}
	viewrig.Say("cadaclysm_view_machining_colour_by: no machining 21 is shown")
	viewrig.Refusing(true)
	words := "refused by the rig"
	for name, err := range map[string]error{"seek": m.SeekMove(1), "colour_by": m.SetColourBy("tool"), "overlays": m.SetOverlays(true, true)} {
		if message(err) != words {
			t.Errorf("%s: %s", name, message(err))
		}
	}
	if _, err := m.Info(); message(err) != words {
		t.Errorf("info: %s", message(err))
	}
	if _, err := m.Heights(); message(err) != words {
		t.Errorf("heights: %s", message(err))
	}
	viewrig.Refusing(false)
	v.Close()
	for name, err := range map[string]error{"seek": m.SeekMove(1), "colour_by": m.SetColourBy("tool"), "overlays": m.SetOverlays(true, true)} {
		if !errors.Is(err, view.ErrClosed) {
			t.Errorf("%s on a closed view: %s", name, message(err))
		}
	}
	if _, err := m.Info(); !errors.Is(err, view.ErrClosed) || !strings.HasPrefix(err.Error(), "cadaclysm_view_machining_info") {
		t.Errorf("info on a closed view: %s", message(err))
	}
	if _, err := m.Heights(); !errors.Is(err, view.ErrClosed) {
		t.Errorf("heights on a closed view: %s", message(err))
	}
}

// F5: the transport reaches its calls with its arguments, and the answers come back.
func TestTimelineTransportReachesItsCallsAndAnswers(t *testing.T) {
	v, _ := machiningRig(t)
	for _, err := range []error{v.Play(2.5), v.Pause(), v.Seek(12.25), v.SetLoop(true), v.SetLoop(false)} {
		if err != nil {
			t.Fatal(err)
		}
	}
	if got, want := viewrig.Log(), "play 2.5; pause; timeline_seek 12.25; loop on; loop off"; got != want {
		t.Fatalf("the library saw\n %s\nwanted\n %s", got, want)
	}
	viewrig.SetTimeline(12.25, 893.5, true)
	if x, err := v.Time(); err != nil || x != 12.25 {
		t.Errorf("time %v: %v", x, err)
	}
	if x, err := v.Duration(); err != nil || x != 893.5 {
		t.Errorf("duration %v: %v", x, err)
	}
	if x, err := v.Playing(); err != nil || !x {
		t.Errorf("playing %v: %v", x, err)
	}
	viewrig.SetTimeline(0, 0, false)
	if x, err := v.Playing(); err != nil || x {
		t.Errorf("not playing %v: %v", x, err)
	}
	// Not finite: refused before the library.
	viewrig.Reset()
	nan := math.NaN()
	if err := v.Play(nan); message(err) != "play speed: a finite number" {
		t.Errorf("play nan: %s", message(err))
	}
	if err := v.Seek(math.Inf(-1)); message(err) != "seek seconds: a finite number" {
		t.Errorf("seek inf: %s", message(err))
	}
	if viewrig.Log() != "" {
		t.Errorf("a refusal reached the library: %s", viewrig.Log())
	}
	// The library's refusal.
	viewrig.Refusing(true)
	for name, err := range map[string]error{"play": v.Play(1), "pause": v.Pause(), "seek": v.Seek(1), "loop": v.SetLoop(true)} {
		if message(err) != "refused by the rig" {
			t.Errorf("%s: %s", name, message(err))
		}
	}
	viewrig.Refusing(false)
	// A closed view, with each call's name.
	v.Close()
	calls := map[string]error{
		"cadaclysm_view_timeline_play":     v.Play(1),
		"cadaclysm_view_timeline_pause":    v.Pause(),
		"cadaclysm_view_timeline_seek":     v.Seek(1),
		"cadaclysm_view_timeline_set_loop": v.SetLoop(true),
	}
	_, calls["cadaclysm_view_timeline_time"] = v.Time()
	_, calls["cadaclysm_view_timeline_duration"] = v.Duration()
	_, calls["cadaclysm_view_timeline_playing"] = v.Playing()
	_, calls["cadaclysm_view_timeline_status"] = v.Status()
	for name, err := range calls {
		if !errors.Is(err, view.ErrClosed) || !strings.HasPrefix(err.Error(), name+":") {
			t.Errorf("%s on a closed view: %s", name, message(err))
		}
	}
}

// F6: Status is the two-call idiom -- measure, fill -- and asks again with room when the line
// grew between the two calls; lines are split at newlines; none is an empty slice.
func TestTimelineStatusMeasuresFillsAndRetries(t *testing.T) {
	v, _ := machiningRig(t)
	if lines, err := v.Status(); err != nil || lines == nil || len(lines) != 0 {
		t.Fatalf("no tracks: %#v %v", lines, err)
	}
	viewrig.StatusAnswers("move 3 of 9 - T1 flat 6 mm\nmove 1 of 2 - T2 drill 3 mm")
	lines, err := v.Status()
	if err != nil || len(lines) != 2 || lines[0] != "move 3 of 9 - T1 flat 6 mm" || lines[1] != "move 1 of 2 - T2 drill 3 mm" || viewrig.StatusCalls() != 2 {
		t.Fatalf("two tracks: %q (%d calls) %v", lines, viewrig.StatusCalls(), err)
	}
	// The line grew between the measure and the fill: ask again, the way Python does.
	viewrig.Reset()
	viewrig.StatusAnswers("a", "a longer line than measured", "a longer line than measured")
	lines, err = v.Status()
	if err != nil || len(lines) != 1 || lines[0] != "a longer line than measured" || viewrig.StatusCalls() != 3 {
		t.Fatalf("a grown line: %q (%d calls) %v", lines, viewrig.StatusCalls(), err)
	}
	// An empty answer is no line.
	viewrig.Reset()
	viewrig.StatusAnswers("")
	if lines, err := v.Status(); err != nil || len(lines) != 0 || viewrig.StatusCalls() != 1 {
		t.Fatalf("an empty status: %q (%d calls) %v", lines, viewrig.StatusCalls(), err)
	}
	// The line emptied between the measure and the fill: no line, not one empty line.
	viewrig.Reset()
	viewrig.StatusAnswers("move 9 of 9", "")
	if lines, err := v.Status(); err != nil || lines == nil || len(lines) != 0 || viewrig.StatusCalls() != 2 {
		t.Fatalf("an emptied status: %q (%d calls) %v", lines, viewrig.StatusCalls(), err)
	}
}

// The plate of web/test/fixtures/machining-plate/job.json, from the repository tree: the
// fixture's directory found by walking up from the test's.
type plateJob struct {
	dir      string
	programs []view.MachiningProgram
	options  *view.MachiningOptions
}

func plate(t *testing.T) plateJob {
	t.Helper()
	dir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	for at := dir; ; at = filepath.Dir(at) {
		fixture := filepath.Join(at, "web", "test", "fixtures", "machining-plate")
		if _, err := os.Stat(filepath.Join(fixture, "job.json")); err == nil {
			read := func(name string) string {
				text, err := os.ReadFile(filepath.Join(fixture, name))
				if err != nil {
					t.Fatal(err)
				}
				return string(text)
			}
			return plateJob{dir: fixture, options: &view.MachiningOptions{Cell: ptr(0.5), RapidRate: ptr(5000)},
				programs: []view.MachiningProgram{
					{Tool: view.MachiningTool{Number: 1, Shape: "flat", Diameter: 6, FluteLength: 20}, Gcode: read("program-0.gcode")},
					{Tool: view.MachiningTool{Number: 2, Shape: "drill", Diameter: 6, FluteLength: 30}, Gcode: read("program-1.gcode")},
				}}
		}
		if filepath.Dir(at) == at {
			break
		}
	}
	if os.Getenv("CADACLYSM_SAMPLES_OPTIONAL") != "" {
		t.Skip("web/test/fixtures/machining-plate is missing")
	}
	t.Fatalf("web/test/fixtures/machining-plate is missing above %s", dir)
	return plateJob{}
}

// compareAtWalls is web/test/machining-selftest.js's rule, as Python's _compare_at_walls
// and Java's: a cell off the oracle's by more than 2e-3 fails, unless it is a wall (the
// oracle's 3x3 neighbourhood spans more than 0.5 mm) and one of the neighbours is within
// 2e-3 of it -- excused. Returns failed, excused and walls.
func compareAtWalls(gpu, oracle []float32, nx, ny int) (failed, excused, walls int) {
	for j := 0; j < ny; j++ {
		for i := 0; i < nx; i++ {
			lo, hi := float32(math.Inf(1)), float32(math.Inf(-1))
			for b := max(0, j-1); b < min(ny, j+2); b++ {
				for a := max(0, i-1); a < min(nx, i+2); a++ {
					lo, hi = min(lo, oracle[b*nx+a]), max(hi, oracle[b*nx+a])
				}
			}
			wall := hi-lo > 0.5
			if wall {
				walls++
			}
			g := gpu[j*nx+i]
			if math.Abs(float64(g-oracle[j*nx+i])) <= 2e-3 {
				continue
			}
			near := false
			if wall {
				for b := max(0, j-1); b < min(ny, j+2); b++ {
					for a := max(0, i-1); a < min(nx, i+2); a++ {
						near = near || math.Abs(float64(oracle[b*nx+a]-g)) <= 2e-3
					}
				}
			}
			if near {
				excused++
			} else {
				failed++
			}
		}
	}
	return
}

func machiningOffscreen(t *testing.T) *view.View {
	t.Helper()
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	t.Cleanup(func() { v.Close() })
	return v
}

// must is a call's answer, or a panic that fails the running test with the error.
func must[T any](x T, err error) T {
	if err != nil {
		panic(err)
	}
	return x
}

// F7: the plate, seeked to its end, is the fixture's heights on the real library -- by the
// wall rule -- and the status line says so.
func TestMachiningPlatePlaysToTheFixturesHeightsOffscreen(t *testing.T) {
	job := plate(t)
	v := machiningOffscreen(t)
	m := must(v.ShowMachining(job.programs, boxStock, nil, job.options))
	if d := must(v.Duration()); math.Abs(d-893.247024) > 1e-3 {
		t.Errorf("duration %v", d)
	}
	info := must(m.Info())
	if info.Moves == 0 {
		t.Fatal("no moves")
	}
	if err := m.SeekMove(info.Moves); err != nil {
		t.Fatal(err)
	}
	gpu := must(m.Heights())
	raw, err := os.ReadFile(filepath.Join(job.dir, "heights.bin"))
	if err != nil {
		t.Fatal(err)
	}
	nx, ny := int(binary.LittleEndian.Uint32(raw[8:])), int(binary.LittleEndian.Uint32(raw[12:]))
	if int(info.Nx) != nx || int(info.Ny) != ny || len(gpu) != nx*ny {
		t.Fatalf("the grid %dx%d with %d floats, wanted %dx%d", info.Nx, info.Ny, len(gpu), nx, ny)
	}
	oracle := make([]float32, nx*ny)
	for k := range oracle {
		oracle[k] = math.Float32frombits(binary.LittleEndian.Uint32(raw[28+4*k:]))
	}
	failed, excused, walls := compareAtWalls(gpu, oracle, nx, ny)
	if failed != 0 || excused > max(4, walls/100) {
		t.Errorf("heights against heights.bin: failed %d, excused %d, walls %d", failed, excused, walls)
	}
	if err := v.Draw(); err != nil {
		t.Fatal(err)
	}
	lines := must(v.Status())
	if len(lines) == 0 || !strings.HasPrefix(lines[0], fmt.Sprintf("move %d of %d", info.Moves, info.Moves)) {
		t.Errorf("status %q", lines)
	}
	if err := m.Remove(); err != nil {
		t.Fatal(err)
	}
}

// F7b: every one of the fourteen calls on the real library, not only the plate's own.
func TestMachiningAndTimelineCallsOnTheRealLibrary(t *testing.T) {
	job := plate(t)
	v := machiningOffscreen(t)
	m := must(v.ShowMachining(job.programs, boxStock, nil, job.options))
	duration := must(v.Duration())
	if must(v.Playing()) {
		t.Error("a fresh machining is paused")
	}
	if err := v.Play(2); err != nil || !must(v.Playing()) {
		t.Errorf("play(2) did not play: %v", err)
	}
	if err := v.Pause(); err != nil || must(v.Playing()) {
		t.Errorf("pause did not pause: %v", err)
	}
	if err := v.Seek(10); err != nil {
		t.Fatal(err)
	}
	if err := v.Draw(); err != nil {
		t.Fatal(err)
	}
	if x := must(v.Time()); math.Abs(x-10) > 1e-6 {
		t.Errorf("time after seek(10): %v", x)
	}
	if err := v.Seek(duration + 100); err != nil {
		t.Fatal(err)
	}
	if err := v.Draw(); err != nil {
		t.Fatal(err)
	}
	if x := must(v.Time()); math.Abs(x-duration) > 1e-6 {
		t.Errorf("seek past the end clamps: %v", x)
	}
	for _, on := range []bool{true, false} {
		if err := v.SetLoop(on); err != nil {
			t.Fatal(err)
		}
	}
	if lines := must(v.Status()); len(lines) == 0 {
		t.Error("no status line")
	}
	for _, mode := range []string{"tool", "height"} {
		if err := m.SetColourBy(mode); err != nil {
			t.Fatal(err)
		}
	}
	if err := m.SetColourBy("deviation"); err == nil || !strings.Contains(err.Error(), "cadaclysm_view_machining_colour_by") {
		t.Errorf("deviation with no part: %s", message(err))
	}
	if err := m.SetOverlays(false, false); err != nil {
		t.Fatal(err)
	}
	if err := m.SetOverlays(true, true); err != nil {
		t.Fatal(err)
	}
	if err := v.Draw(); err != nil {
		t.Fatal(err)
	}
	if err := m.Remove(); err != nil {
		t.Fatal(err)
	}
	// With a part, colouring by deviation works.
	part := &view.MachiningPart{Positions: []float32{-42, -27, 14, 42, -27, 14, 0, 27, 14}, Indices: []uint32{0, 1, 2}}
	withPart := must(v.ShowMachining(job.programs, boxStock, part, job.options))
	if err := withPart.SetColourBy("deviation"); err != nil {
		t.Errorf("deviation with a part: %v", err)
	}
	if err := v.Draw(); err != nil {
		t.Fatal(err)
	}
	if err := withPart.Remove(); err != nil {
		t.Fatal(err)
	}
}

// ---- kernel animations on the real library ----

// turntable is a 4 x 2 x 1 kernel box shown and framed from the top, and an animation that
// turns "spin" by `degrees` over one second.
func turntable(t *testing.T, v *view.View, angle float64) (*view.Item, *blacksmith.Animation) {
	t.Helper()
	box, err := blacksmith.Cuboid(4, 2, 1)
	if err != nil {
		t.Fatal(err)
	}
	item := must(v.ShowSolid(box, blacksmith.DefaultTolerance, nil))
	must0(t, v.Standard("top"))
	must0(t, item.Frame())
	anim := must(blacksmith.NewAnimation())
	must(anim.Rotate("spin", []blacksmith.AnimationKey{blacksmith.Key(0, 0), blacksmith.Key(1, angle)}, nil, nil,
		blacksmith.InterpolateLinear))
	return item, anim
}

// frame is a drawn frame (the timeline ticked by the draw), read back.
func frame(t *testing.T, v *view.View) *image.RGBA {
	t.Helper()
	must0(t, v.Draw())
	return must(v.Image())
}

func realOffscreen(t *testing.T, o *view.Options) *view.View {
	t.Helper()
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(64, 48, o)
	if err != nil {
		skipOrFail(t, err)
	}
	t.Cleanup(func() { v.Close() })
	return v
}

func TestATurntablePlaysOnTheRealLibraryAndRemovingItRestoresTheRest(t *testing.T) {
	v := realOffscreen(t, nil)
	item, anim := turntable(t, v, math.Pi/6)
	rest := frame(t, v)
	track, err := v.PlayAnimation(anim, []view.AnimationBinding{{Target: "spin", Item: item}})
	if err != nil || track != 1 {
		t.Fatalf("the first track: %d %v", track, err)
	}
	anim.Close() // the view plays its own copy
	must0(t, v.Seek(1))
	if bytes.Equal(frame(t, v).Pix, rest.Pix) {
		t.Fatal("turned 30 degrees, the box draws where it did")
	}
	must0(t, v.RemoveTrack(track))
	if !bytes.Equal(frame(t, v).Pix, rest.Pix) {
		t.Fatal("removed: not the rest pose again, pixel for pixel")
	}
	if err := v.RemoveTrack(track); message(err) != "timeline_remove: no track 1" {
		t.Fatalf("a second remove: %s", message(err))
	}
}

func TestABindingTheLibraryRefusesRaisesItsText(t *testing.T) {
	v := realOffscreen(t, nil)
	item, anim := turntable(t, v, math.Pi/6)
	defer anim.Close()
	gone := must(v.ShowMesh(view.Mesh{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, Indices: []uint32{0, 1, 2}}))
	must0(t, gone.Remove())
	id := item.ID()
	for _, c := range []struct {
		bindings []view.AnimationBinding
		want     string
	}{
		{[]view.AnimationBinding{{Target: "spin", Item: gone}}, fmt.Sprintf("play_animation: no item %d", gone.ID())},
		{[]view.AnimationBinding{{Target: "spin", Item: item, Node: nodeAt(1)}}, fmt.Sprintf("play_animation: item %d has no node 1 (it has 1)", id)},
		{[]view.AnimationBinding{{Target: "spin", Item: item}, {Target: "spin", Item: item}}, fmt.Sprintf("play_animation: target \"spin\" is bound twice to item %d", id)},
	} {
		if _, err := v.PlayAnimation(anim, c.bindings); message(err) != c.want {
			t.Fatalf("%q, want %q", message(err), c.want)
		}
	}
	if _, err := v.PlayAnimation(nil, []view.AnimationBinding{{Target: "spin", Item: item}}); message(err) != "play_animation: the animation is null" {
		t.Fatalf("a nil animation: %s", message(err))
	}
}

func TestSetVisibleHidesTheItemAndShowsItAgainOnTheRealLibrary(t *testing.T) {
	v := realOffscreen(t, nil)
	item, anim := turntable(t, v, math.Pi/6)
	anim.Close()
	rest := frame(t, v)
	must0(t, item.SetVisible(false))
	if bytes.Equal(frame(t, v).Pix, rest.Pix) {
		t.Fatal("hidden: the box is still there")
	}
	must0(t, item.SetVisible(true))
	if !bytes.Equal(frame(t, v).Pix, rest.Pix) {
		t.Fatal("shown again: not the rest picture")
	}
	must0(t, item.Remove())
	if err := item.SetVisible(false); message(err) != fmt.Sprintf("set_item_visible: no item %d", item.ID()) {
		t.Fatalf("an item that is gone: %s", message(err))
	}
}

func TestSetNodeGhostsSetsThenClearsOnTheRealLibrary(t *testing.T) {
	// Triangles: the exact surfaces draw an x-ray item as they draw it opaque, alone in the picture.
	v := realOffscreen(t, &view.Options{Surfaces: "triangles"})
	item, anim := turntable(t, v, math.Pi/6)
	anim.Close()
	rest := frame(t, v)
	must0(t, item.SetXray(true))
	xray := frame(t, v)
	must0(t, item.SetXray(false))
	must0(t, item.SetNodeGhosts([]uint32{0}))
	ghosted := frame(t, v)
	if bytes.Equal(ghosted.Pix, rest.Pix) {
		t.Fatal("node 0 was not drawn x-ray")
	}
	if !bytes.Equal(ghosted.Pix, xray.Pix) {
		t.Fatal("a solid's one node ghosted is not the item x-ray")
	}
	must0(t, item.SetNodeGhosts(nil))
	if !bytes.Equal(frame(t, v).Pix, rest.Pix) {
		t.Fatal("cleared: not the rest picture")
	}
	if err := item.SetNodeGhosts([]uint32{1}); message(err) != fmt.Sprintf("set_node_ghosts: item %d has no node 1 (it has 1)", item.ID()) {
		t.Fatalf("a node past the item's: %s", message(err))
	}
	must0(t, item.Remove())
	if err := item.SetNodeGhosts(nil); message(err) != fmt.Sprintf("set_node_ghosts: no item %d", item.ID()) {
		t.Fatalf("an item that is gone: %s", message(err))
	}
}

// CADACLYSM_VIEW_TEST_QUEUE_INPUT=1: an offscreen view queues as an own window does -- one
// timeline event for a draw after a seek moved the clock, none for a draw after that.
func TestASeekAndADrawQueueOneTimelineEventUnderTheTestingHook(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	t.Setenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT", "1")
	v, err := view.Offscreen(64, 48, nil)
	os.Unsetenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT")
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	item, anim := turntable(t, v, math.Pi/6)
	must(v.PlayAnimation(anim, []view.AnimationBinding{{Target: "spin", Item: item}}))
	anim.Close()
	timelines := func() []view.InputEvent {
		var out []view.InputEvent
		for {
			e, ok, err := v.NextEvent()
			if err != nil {
				t.Fatal(err)
			}
			if !ok {
				return out
			}
			if e.Kind == view.InputEventTimeline {
				out = append(out, e)
			}
		}
	}
	must0(t, v.Draw())
	timelines()
	must0(t, v.Seek(0.5))
	must0(t, v.Draw())
	if got := timelines(); len(got) != 1 {
		t.Fatalf("a seek and a draw: %d timeline events, not 1", len(got))
	}
	must0(t, v.Draw())
	if got := timelines(); len(got) != 0 {
		t.Fatalf("the clock still: %d timeline events", len(got))
	}
}

// 1.28's drafting styles on the real library.
func TestDraftingStyles(t *testing.T) {
	v := realOffscreen(t, nil)
	line, err := v.ShowLines([]float32{-1, 0, 0, 1, 0, 0}, nil)
	if err != nil {
		t.Fatal(err)
	}
	if err := line.SetLineStyle(6, 4); err != nil {
		t.Fatal(err)
	}
	if err := line.SetLineStyle(6, 0); err == nil || !strings.Contains(err.Error(), "needs a gap above 0") {
		t.Fatalf("a dash with no gap: %v", err)
	}
	if err := line.SetOnTop(true); err != nil {
		t.Fatal(err)
	}
	pts, err := v.ShowPoints([]float32{0, 0, 0, 1, 0, 0}, nil, 9)
	if err != nil {
		t.Fatal(err)
	}
	if err := pts.SetPointStyle("diamond", true); err != nil {
		t.Fatal(err)
	}
	if err := pts.SetPointStyle("star", false); err == nil {
		t.Fatal("an unknown shape accepted")
	}
	if err := pts.SetPointStates([]string{"first", "hover"}); err != nil {
		t.Fatal(err)
	}
	if err := pts.SetPointStates([]string{"hover"}); err == nil || !strings.Contains(err.Error(), "states has 1 entries") {
		t.Fatalf("a short states list: %v", err)
	}
	red := [3]float32{1, 0, 0}
	if err := v.SetPointStateColours(&red, nil, nil); err != nil {
		t.Fatal(err)
	}
	// Text colours, as every other colour setter takes them, read by the library's parser.
	if err := v.SetPointStateColours(red, "red", "#378add"); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportBorder(0, &red); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportBorder(0, "red"); err != nil {
		t.Fatal(err)
	}
	name := "FRONT"
	if err := v.SetViewportLabel(0, &name, "notacolour"); err == nil {
		t.Fatal("a colour name the library does not know accepted")
	}
	if err := v.SetViewportLabel(0, &name, "white"); err != nil {
		t.Fatal(err)
	}
	found := false
	for _, xy := range [][2]uint32{{8, 8}, {10, 10}, {12, 8}, {9, 12}, {14, 10}, {7, 6}} {
		if found {
			break
		}
		p, err := v.Pick(xy[0], xy[1], 0)
		found = err == nil && p.ViewportLabel == 0 && p.Item == 0
	}
	if !found {
		t.Fatal("the label did not pick as viewport 0")
	}
	if p, err := v.Pick(60, 44, 0); err != nil || p.ViewportLabel != -1 {
		t.Fatalf("a pick off the label: %+v %v", p, err)
	}
	if err := v.SetViewportBorder(3, &red); err == nil || !strings.Contains(err.Error(), "no viewport 3") {
		t.Fatalf("a viewport past the last: %v", err)
	}
}

// A NUL in a label is refused, not cut short at it; nothing reaches the library.
func TestAViewportLabelWithANULIsRefused(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "set_viewport_label")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	bad := "FR\x00ONT"
	if err := v.SetViewportLabel(0, &bad, nil); err == nil || !strings.Contains(err.Error(), "NUL") {
		t.Fatalf("a label with a NUL: %v", err)
	}
	if got := viewrig.StyleLog(); got != "" {
		t.Fatalf("the refused label reached the library: %q", got)
	}
	ok := "FRONT"
	if err := v.SetViewportLabel(1, &ok, nil); err != nil || viewrig.StyleLog() != "label 1 FRONT nil" {
		t.Fatalf("a good label: %v %q", err, viewrig.StyleLog())
	}
}

// What reaches the library is the header's numbers, never the names: the shape, the state, the
// colours' presence, nil text and the on-top flag, each read back from the stand-in.
func TestTheDraftingCallsSendTheHeadersNumbers(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_points", "set_line_style", "set_point_style", "set_point_states",
		"set_point_state_colours", "set_viewport_label", "set_viewport_border", "set_on_top")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item, err := v.ShowPoints([]float32{0, 0, 0}, "red", 4)
	if err != nil {
		t.Fatal(err)
	}
	id := item.ID()
	// header: DISC 0, RING 1, SQUARE 2, DIAMOND 3; NORMAL 0, HOVER 1, SELECTED 2, FIRST 3.
	for k, shape := range []string{"disc", "ring", "square", "diamond"} {
		viewrig.Reset()
		if err := item.SetPointStyle(shape, k%2 == 1); err != nil {
			t.Fatal(err)
		}
		if want := fmt.Sprintf("point_style %d %d %d", id, k, k%2); viewrig.StyleLog() != want {
			t.Fatalf("shape %s: %q, want %q", shape, viewrig.StyleLog(), want)
		}
	}
	viewrig.Reset()
	if err := item.SetPointStates([]string{"normal", "hover", "selected", "first"}); err != nil {
		t.Fatal(err)
	}
	if want := fmt.Sprintf("point_states %d 4: 0 1 2 3", id); viewrig.StyleLog() != want {
		t.Fatalf("states: %q, want %q", viewrig.StyleLog(), want)
	}
	if err := item.SetPointStates([]string{"hovered"}); err == nil {
		t.Fatal("an unknown state accepted")
	}
	viewrig.Reset()
	if err := item.SetLineStyle(6, 4); err != nil {
		t.Fatal(err)
	}
	if err := item.SetOnTop(true); err != nil {
		t.Fatal(err)
	}
	if err := item.SetOnTop(false); err != nil {
		t.Fatal(err)
	}
	if want := fmt.Sprintf("line_style %d 6 4; on_top %d 1; on_top %d 0", id, id, id); viewrig.StyleLog() != want {
		t.Fatalf("line style and on top: %q, want %q", viewrig.StyleLog(), want)
	}
	viewrig.Reset()
	a, b := [3]float32{1, 0, 0}, [3]float32{0, 0.5, 1}
	if err := v.SetPointStateColours(&a, nil, &b); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportBorder(2, &b); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportBorder(2, nil); err != nil {
		t.Fatal(err)
	}
	if err := v.SetViewportLabel(1, nil, &a); err != nil {
		t.Fatal(err)
	}
	if want := "state_colours 1,0,0 nil 0,0.5,1; border 2 0,0.5,1; border 2 nil; label 1 nil 1,0,0"; viewrig.StyleLog() != want {
		t.Fatalf("colours: %q, want %q", viewrig.StyleLog(), want)
	}
}

// The label a pick carries is -1 (none) unless the library says: through pick, last_pick, run and the
// event path, and whether the library writes the field at all (an older one leaves the host's init).
func TestEveryPickPathCarriesTheViewportLabel(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "draw", "request_pick_in", "pick_result", "run", "next_event")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.SetPick(0, 0, 0, 1, false, [3]float32{})
	if p, err := v.Pick(1, 1, 0); err != nil || p.ViewportLabel != -1 || p.Item != 0 {
		t.Fatalf("a pick of nothing: %+v %v", p, err)
	}
	viewrig.SetPickLabel(2)
	if p, err := v.Pick(1, 1, 0); err != nil || p.ViewportLabel != 2 {
		t.Fatalf("pick of viewport 2's label: %+v %v", p, err)
	}
	if p, landed, err := v.LastPick(); err != nil || !landed || p.ViewportLabel != 2 {
		t.Fatalf("last_pick: %+v %v %v", p, landed, err)
	}
	// An older library never writes the label: the host's own -1 stands.
	viewrig.OldPick(true)
	if p, err := v.Pick(1, 1, 0); err != nil || p.ViewportLabel != -1 {
		t.Fatalf("pick on an old library: %+v %v", p, err)
	}
	if p, landed, err := v.LastPick(); err != nil || !landed || p.ViewportLabel != -1 {
		t.Fatalf("last_pick on an old library: %+v %v %v", p, landed, err)
	}
	viewrig.OldPick(false)
	viewrig.SetPick(0, 0, 0, 1, false, [3]float32{})
	cam, err := v.Run()
	if err != nil || cam.Pick == nil || cam.Pick.ViewportLabel != 2 || cam.Pick.Item != 0 {
		t.Fatalf("run's pick: %+v %v", cam.Pick, err)
	}
}

func TestAnEventPickCarriesTheViewportLabel(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "next_event")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	one, zero := int32(1), int32(0)
	viewrig.QueueEvents(
		viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1},
		viewrig.Event{Kind: 8, PickLabel: &one},
		viewrig.Event{Kind: 8, PickLabel: &zero},
		viewrig.Event{Kind: 8},
	)
	want := []*view.Pick{{Item: 3, Clicks: 1, ViewportLabel: -1}, {ViewportLabel: 1}, {ViewportLabel: 0}, nil}
	for i, w := range want {
		e, ok, err := v.NextEvent()
		if err != nil || !ok {
			t.Fatalf("event %d: %v %v", i, ok, err)
		}
		if (e.Pick == nil) != (w == nil) || (w != nil && *e.Pick != *w) {
			t.Fatalf("event %d: pick %+v, want %+v", i, e.Pick, w)
		}
	}
}

// Run and RunWith on an old library, which never writes the label: nothing was picked, so no pick
// comes back; on a current one, a label hit is a pick of nothing, carrying the label.
func TestRunPicksCarryTheLabelOnlyWhereTheLibraryWritesIt(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "run", "next_event", "close", "pump_events", "pick_result")
	runWith := func(old bool) *view.Pick {
		t.Helper()
		viewrig.Reset()
		viewrig.SetPick(0, 0, 0, 1, false, [3]float32{})
		viewrig.SetPickLabel(5)
		viewrig.OldPick(old)
		v, err := view.New(nil)
		if err != nil {
			t.Fatal(err)
		}
		defer v.Close()
		viewrig.QueueEvents(viewrig.Event{Kind: 7, Width: 5, Height: 6})
		viewrig.ClosingEvent(viewrig.Event{Kind: 10, Eye: [3]float32{7, 0, 0}, Up: [3]float32{0, 0, 1}})
		viewrig.PumpAnswers(view.OpenForTest, view.ClosedForTest)
		cam, err := v.RunWith(func(view.InputEvent) bool { return true })
		if err != nil {
			t.Fatal(err)
		}
		return cam.Pick
	}
	if p := runWith(true); p != nil {
		t.Fatalf("run_with on an old library: %+v", p)
	}
	if p := runWith(false); p == nil || p.ViewportLabel != 5 {
		t.Fatalf("run_with, a label hit: %+v", p)
	}
	for _, old := range []bool{true, false} {
		viewrig.Reset()
		viewrig.SetPick(0, 0, 0, 1, false, [3]float32{})
		viewrig.SetPickLabel(5)
		viewrig.OldPick(old)
		v, err := view.New(nil)
		if err != nil {
			t.Fatal(err)
		}
		cam, err := v.Run()
		v.Close()
		if err != nil || (cam.Pick == nil) != old || (!old && cam.Pick.ViewportLabel != 5) {
			t.Fatalf("run (old library %v): %+v %v", old, cam.Pick, err)
		}
	}
}

// ---- view ABI 1.29: live geometry and glyphs ----

// headerDefine reads `#define NAME <n>` out of the view header itself, so a constant is
// pinned to the header and never to a table read through itself.
func headerDefine(t *testing.T, name string) uint32 {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "cadaclysm-view-capi", "include", "cadaclysm_view.h"))
	if err != nil {
		t.Fatal(err)
	}
	m := regexp.MustCompile(`(?m)^#define ` + regexp.QuoteMeta(name) + ` (\d+)`).FindSubmatch(text)
	if m == nil {
		t.Fatalf("%s is not defined in cadaclysm_view.h", name)
	}
	n, _ := strconv.ParseUint(string(m[1]), 10, 32)
	return uint32(n)
}

// The twelve kinds, by name, in the header's order.
var glyphKindNames = []string{"ARROW", "TICK", "CROSS", "SQUARE", "TRIANGLE", "PARALLEL", "PERPENDICULAR", "COINCIDENT", "TANGENT", "FIXED", "HORIZONTAL", "VERTICAL"}
var glyphKinds = []view.GlyphKind{view.GlyphArrow, view.GlyphTick, view.GlyphCross, view.GlyphSquare, view.GlyphTriangle,
	view.GlyphParallel, view.GlyphPerpendicular, view.GlyphCoincident, view.GlyphTangent, view.GlyphFixed, view.GlyphHorizontal,
	view.GlyphVertical}

// Every Glyph constant is the header's number, read from the header text (a test file cannot
// import C).
func TestTheGlyphKindsAreTheHeadersNumbers(t *testing.T) {
	if len(glyphKinds) != len(glyphKindNames) || len(glyphKinds) != 12 {
		t.Fatalf("%d kinds, %d names", len(glyphKinds), len(glyphKindNames))
	}
	for k, name := range glyphKindNames {
		if want := headerDefine(t, "CADACLYSM_VIEW_GLYPH_"+name); uint32(glyphKinds[k]) != want {
			t.Fatalf("Glyph %s is %d, the header's is %d", name, glyphKinds[k], want)
		}
	}
}

// What reaches the library: counts in units, NULL for no normals and no dir, the kind as the
// header's number, the colour presence; a count that is not whole units is refused first.
func TestTheLiveCallsSendTheHeadersNumbers(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "show_points", "set_lines", "set_curves", "set_points", "set_mesh_positions",
		"show_glyphs")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item, err := v.ShowPoints([]float32{0, 0, 0}, nil, 4)
	if err != nil {
		t.Fatal(err)
	}
	id := item.ID()
	viewrig.Reset()
	must0(t, item.SetLines([]float32{0, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1}))
	must0(t, item.SetLines(nil))
	must0(t, item.SetCurves(make([]float32, 32)))
	must0(t, item.SetPoints([]float32{0, 0, 0, 1, 1, 1, 2, 2, 2}))
	must0(t, item.SetMeshPositions([]float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, nil))
	must0(t, item.SetMeshPositions([]float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, []float32{0, 0, 1, 0, 0, 1, 0, 0, 1}))
	want := fmt.Sprintf("lines %d 2; lines %d 0; curves %d 2; points %d 3; mesh %d 3 none; mesh %d 3 normals", id, id, id, id, id, id)
	if got := viewrig.StyleLog(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	viewrig.Reset()
	for _, err := range []error{item.SetLines([]float32{0, 0, 0}), item.SetCurves([]float32{0}), item.SetPoints([]float32{0, 0}),
		item.SetMeshPositions([]float32{0, 0}, nil), item.SetMeshPositions([]float32{0, 0, 0}, []float32{0, 0})} {
		if err == nil {
			t.Fatal("a count that is not whole units was accepted")
		}
	}
	if got := viewrig.StyleLog(); got != "" {
		t.Fatalf("a refused set reached the library: %q", got)
	}
	// Every kind, as the header's number; no dir is NULL.
	for k, name := range glyphKindNames {
		viewrig.Reset()
		g, err := v.ShowGlyphs([]float32{0, 0, 0}, glyphKinds[k], 12, nil, nil)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		if want := fmt.Sprintf("glyphs 1 %d 12 dir=nil colour=nil", headerDefine(t, "CADACLYSM_VIEW_GLYPH_"+name)); viewrig.StyleLog() != want || g.ID() != 21 {
			t.Fatalf("%s: %q (id %d), want %q", name, viewrig.StyleLog(), g.ID(), want)
		}
	}
	viewrig.Reset()
	if _, err := v.ShowGlyphs([]float32{0, 0, 0, 1, 0, 0}, view.GlyphTick, 16, [3]float32{1, 0, 0}, []float32{1, 0, 0, 0, 1, 0}); err != nil {
		t.Fatal(err)
	}
	if want := "glyphs 2 1 16 dir=given colour=1,0,0"; viewrig.StyleLog() != want {
		t.Fatalf("with colour and dir: %q, want %q", viewrig.StyleLog(), want)
	}
	viewrig.Reset()
	if _, err := v.ShowGlyphs([]float32{0, 0}, view.GlyphCross, 12, nil, nil); err == nil {
		t.Fatal("two numbers accepted as a point")
	}
	if _, err := v.ShowGlyphs([]float32{0, 0, 0}, view.GlyphCross, 12, nil, []float32{1, 0}); err == nil {
		t.Fatal("a short dir accepted")
	}
	if _, err := v.ShowGlyphs([]float32{0, 0, 0}, view.GlyphCross, 12, "notacolour", nil); err == nil {
		t.Fatal("colour text the library does not know accepted")
	}
	if got := viewrig.StyleLog(); got != "" {
		t.Fatalf("a refused show reached the library: %q", got)
	}
}

// 1.29 on the real library: the four sets in place, the point states kept by index, the
// count refusals, and a glyph picking as its node (on its own small view: a large solid in a
// shared one would hide glyphs at the origin).
func TestLiveGeometryAndGlyphs(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(96, 96, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	line := must(v.ShowLines([]float32{-1, 0, 0, 1, 0, 0}, nil))
	must0(t, line.SetLines([]float32{-1, 1, 0, 1, 1, 0, -1, -1, 0, 1, -1, 0}))
	must0(t, line.SetLines(nil))
	if err := line.SetCurves(make([]float32, 16)); err == nil || !strings.Contains(err.Error(), "is not a curves item") {
		t.Fatalf("set_curves on a lines item: %v", err)
	}
	curve := must(v.ShowCurves([]float32{0, 0, 0, 1, 1, 0, 0, 1, 2, 0, 0, 1, 3, 0, 0, 1}, nil))
	must0(t, curve.SetCurves([]float32{0, 1, 0, 1, 1, 1, 0, 1, 2, 1, 0, 1, 3, 1, 0, 1}))
	pts := must(v.ShowPoints([]float32{0, 0, 0, 1, 0, 0}, nil, 9))
	must0(t, pts.SetPoints([]float32{0, 1, 0, 1, 1, 0}))
	must0(t, pts.SetPointStates([]string{"selected", "normal"}))
	// A new count keeps the states by index: it succeeds, and a one-state list then fits.
	must0(t, pts.SetPoints([]float32{0, 0, 0}))
	must0(t, pts.SetPointStates([]string{"selected"}))
	mesh := must(v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 0, 1, 0}, Indices: []uint32{0, 1, 2}}))
	must0(t, mesh.SetMeshPositions([]float32{-1, -1, 1, 1, -1, 1, 0, 1, 1}, nil))
	if err := mesh.SetMeshPositions([]float32{0, 0, 0, 1, 0, 0}, nil); err == nil || !strings.Contains(err.Error(), "positions has 2 vertices") {
		t.Fatalf("a wrong vertex count: %v", err)
	}
	crosses := must(v.ShowGlyphs([]float32{-1, 0, 0, 1, 0, 0}, view.GlyphCross, 16, "red", []float32{1, 0, 0, 0, 1, 0}))
	frame(t, v)
	hit, second := false, false
	for y := uint32(40); y < 56; y += 2 {
		for x := uint32(0); x < 96; x += 2 {
			p, err := v.Pick(x, y, 0)
			if err == nil && p.Item == crosses.ID() {
				hit = true
				if p.Node == 1 {
					second = true
				}
			}
		}
	}
	if !hit {
		t.Fatal("a glyph did not pick")
	}
	if _, err := v.ShowGlyphs([]float32{0, 0, 0}, view.GlyphKind(99), 12, nil, nil); err == nil || !strings.Contains(err.Error(), "99") {
		t.Fatalf("a kind past 11: %v", err)
	}
	if !second {
		t.Fatal("a glyph did not pick as its node: node 1 never answered")
	}
}

// 1.36 on the real library: blacksmith curves and profiles draw as one item each, and a pick
// on the NURBS item answers its curve parameter, on the profile item none.
func TestShowNurbsAndProfilesOnTheRealLibrary(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(96, 96, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	curve := must(blacksmith.NewNurbsCurve([][3]float64{{-1, 0, 0}, {0, 0.5, 0}, {1, 0, 0}}, 2, nil, nil))
	defer curve.Close()
	item := must(v.ShowNurbs([]view.NurbsCurve{curve}, "red"))
	v.Frame()
	hit := false
	for y := uint32(0); y < 96 && !hit; y++ {
		for x := uint32(0); x < 96 && !hit; x++ {
			p, err := v.Pick(x, y, 0)
			if err == nil && p.Item == item.ID() {
				hit = true
				if !p.HasT || p.Node != 0 || p.T < 0 || p.T > 1 {
					t.Fatalf("a pick on the curve: %+v", p)
				}
			}
		}
	}
	if !hit {
		t.Fatal("the NURBS curve did not pick")
	}
	profile := must(blacksmith.Polyline([][2]float64{{-1, -1}, {1, -1}, {1, 1}}, true))
	defer profile.Close()
	shown := must(v.ShowProfiles([]view.Profile{profile}, nil))
	if shown.ID() == item.ID() {
		t.Fatal("the profiles item has the curve's id")
	}
	must0(t, v.Frame())
	profileHit := false
	for y := uint32(0); y < 96 && !profileHit; y++ {
		for x := uint32(0); x < 96 && !profileHit; x++ {
			p, err := v.Pick(x, y, 0)
			if err == nil && p.Item == shown.ID() {
				profileHit = true
				if p.HasT {
					t.Fatalf("a pick on a profile has a t: %+v", p)
				}
			}
		}
	}
	if !profileHit {
		t.Fatal("the profile did not pick")
	}
	if _, err := v.ShowNurbs(nil, nil); err == nil || !strings.Contains(err.Error(), "ShowNurbs: no curves") {
		t.Fatalf("no curves: %v", err)
	}
}

// ---- view ABI 1.30: picking and snapping ----

// The 1.30 wire, rigged: the layouts (through the rig's C), the snap kinds' and hit kinds'
// numbers against the header text, the aperture, PickRect's count rule and kinds, none sent as
// NULL (a cleared base, an empty label, no points), the refusals made before the library, the
// pick buffer starting at segment UINT32_MAX, the event tail and the guide cap.
func TestPickingAndSnappingWire(t *testing.T) {
	if got, want := viewrig.Layout130(), [12]uintptr{64, 44, 48, 232, 88, 136, 88, 440, 224, 272, 328, 12}; got != want {
		t.Fatalf("1.30 layouts (pick size, segment, distance_px; snap size, label, guides; event snap; event size, camera, pick_segment, snap_guides; rect hit) %v, want %v", got, want)
	}
	for name, k := range map[string]view.SnapKind{"END": view.SnapEnd, "INTERSECTION": view.SnapIntersection, "POINT": view.SnapPoint,
		"ALIGNMENT": view.SnapAlignment, "ALL": view.SnapAll, "DEFAULT": view.SnapDefault} {
		if want := headerDefine(t, "CADACLYSM_VIEW_SNAP_"+name); uint32(k) != want {
			t.Fatalf("Snap%s is %d, the header's is %d", name, k, want)
		}
	}
	if got := (view.SnapEnd | view.SnapIntersection | view.SnapPoint | view.SnapAlignment).String(); got != "end|intersection|point|alignment" {
		t.Fatalf("the 1.30 kinds' names: %q", got)
	}
	hitKinds := []view.HitKind{view.HitFace, view.HitNode, view.HitSegment, view.HitEdge, view.HitPoint}
	hitNames := []string{"FACE", "NODE", "SEGMENT", "EDGE", "POINT"}
	for k, name := range hitNames {
		if want := headerDefine(t, "CADACLYSM_VIEW_HIT_"+name); uint32(hitKinds[k]) != want {
			t.Fatalf("Hit%s is %d, the header's is %d", name, hitKinds[k], want)
		}
		if got := hitKinds[k].String(); got != strings.ToLower(name) {
			t.Fatalf("Hit%s names itself %q", name, got)
		}
	}
	rig(t, "last_error", "create", "destroy", "show_lines", "set_pick_aperture", "pick_rect", "set_snap_base", "set_snap_points",
		"pick_result", "snap_result", "next_event")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item := must(v.ShowLines([]float32{0, 0, 0, 1, 0, 0}, nil))
	id := item.ID()
	viewrig.Reset()
	// PickRect: each kind decoded; 64 first, then a buffer of the total.
	raw := make([][3]uint32, 5)
	for k := range raw {
		raw[k] = [3]uint32{7, uint32(hitKinds[k]), uint32(k)}
	}
	viewrig.SetRectHits(raw)
	hits, err := v.PickRect(0, 0, 8, 8, true, 0)
	if err != nil || len(hits) != 5 {
		t.Fatalf("PickRect: %v %v", hits, err)
	}
	for k, h := range hits {
		if h != (view.RectHit{Item: 7, Kind: hitKinds[k], Index: uint32(k)}) {
			t.Fatalf("hit %d: %+v", k, h)
		}
	}
	raw = make([][3]uint32, 70)
	for k := range raw {
		raw[k] = [3]uint32{9, uint32(view.HitSegment), uint32(k)}
	}
	viewrig.SetRectHits(raw)
	all, err := v.PickRect(1, 2, -3, 4, false, 2)
	if err != nil || len(all) != 70 || all[69].Index != 69 {
		t.Fatalf("PickRect past the first buffer: %d hits, %v", len(all), err)
	}
	if want := "rect 0 0 0 8 8 crossing 64; rect 2 1 2 -3 4 window 64; rect 2 1 2 -3 4 window 70"; viewrig.StyleLog() != want {
		t.Fatalf("pick_rect asked %q, want %q", viewrig.StyleLog(), want)
	}
	viewrig.SetRectHits(nil)
	if none, err := v.PickRect(0, 0, 8, 8, true, 0); err != nil || len(none) != 0 {
		t.Fatalf("no hits: %v %v", none, err)
	}
	viewrig.Say("cadaclysm_view_pick_rect: viewport 3 does not exist")
	if _, err := v.PickRect(0, 0, 8, 8, true, 3); message(err) != "cadaclysm_view_pick_rect: viewport 3 does not exist" || !isViewError(err) {
		t.Fatalf("a refused PickRect: %v", err)
	}
	viewrig.Say("")
	// None as NULL: the cleared base, the empty label, no points.
	viewrig.Reset()
	must0(t, v.SetPickAperture(6))
	must0(t, v.SetSnapBase([]float64{1, 2, 3}, 0.25))
	must0(t, v.SetSnapBase(nil, 0.25))
	must0(t, item.SetSnapPoints([]float64{0.5, 0.5, 0.01}, "hole"))
	must0(t, item.SetSnapPoints([]float64{1, 2, 3, 4, 5, 6}, ""))
	must0(t, item.SetSnapPoints(nil, ""))
	want := fmt.Sprintf("aperture 6; base 1 2 3 0.25; base NULL 0.25; points %d given 1 'hole'; points %d given 2 NULL; points %d NULL 0 NULL", id, id, id)
	if got := viewrig.StyleLog(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	// Refused before the library, as view errors.
	viewrig.Reset()
	for _, c := range []struct {
		err  error
		want string
	}{
		{v.SetSnapBase([]float64{1, 2}, 0.25), "3 numbers, not 2"},
		{item.SetSnapPoints([]float64{0, 0, 0}, "a\x00b"), "a NUL character cannot be shown"},
		{item.SetSnapPoints([]float64{0, 0}, ""), "three numbers a point, not 2"},
	} {
		if !strings.Contains(message(c.err), c.want) || !isViewError(c.err) {
			t.Fatalf("refusal %q: %v", c.want, c.err)
		}
	}
	if got := viewrig.StyleLog(); got != "" {
		t.Fatalf("a refused call reached the library: %q", got)
	}
	// The pick buffer starts at segment UINT32_MAX; a pick that leaves it has no segment, and
	// one that writes it reads its segment and distance.
	viewrig.SetPick(3, 0, 0, 1, false, [3]float32{})
	if p, landed, err := v.LastPick(); err != nil || !landed || p.HasSegment || p.Segment != 0 || p.DistancePx != 0 {
		t.Fatalf("a pick with no segment: %+v %v", p, err)
	}
	if seen := viewrig.PickSegmentSeen(); seen != 0xFFFFFFFF {
		t.Fatalf("LastPick's buffer starts at segment %d", seen)
	}
	viewrig.SetPickSegment(2, 1.5)
	if p, _, err := v.LastPick(); err != nil || !p.HasSegment || p.Segment != 2 || p.DistancePx != 1.5 {
		t.Fatalf("a wire pick: %+v %v", p, err)
	}
	// A Pick is a value: two answers for the same segment compare equal with ==, and equal the
	// literal (a pointer would compare where each was kept).
	first, _, _ := v.LastPick()
	second, _, _ := v.LastPick()
	if want := (view.Pick{Item: 3, Clicks: 1, ViewportLabel: -1, Segment: 2, HasSegment: true, DistancePx: 1.5}); first != second || first != want {
		t.Fatalf("two wire picks of segment 2 compared by value: %+v, %+v, want %+v", first, second, want)
	}
	if got, want := viewrig.Layout136(), [4]uintptr{52, 56, 424, 432}; got != want {
		t.Fatalf("1.36 layouts (pick has_t, t; event pick_has_t, pick_t) %v, want %v", got, want)
	}
	// A snap answer's tail, and a guide_count past 2 read as 2 guides.
	guides := [12]float64{0, 0, 0, 1, 1, 0, 2, 2, 0, 3, 3, 0}
	viewrig.SetSnapAnswer(viewrig.Answer{Kind: uint32(view.SnapPoint), Item: 3, Edge: 0xFFFFFFFF})
	viewrig.SetSnapTail("hole", true, math.Pi/2, 3, guides)
	if s, landed, err := v.LastSnap(); err != nil || !landed || s.Label != "hole" || !s.Locked || s.LockedAngle != math.Pi/2 ||
		s.GuideCount != 2 || s.Guides[1] != [2][3]float64{{2, 2, 0}, {3, 3, 0}} {
		t.Fatalf("a snap's tail, guide_count 3: %+v %v", s, err)
	}
	// A Snap is a value: two answers compare equal with ==, and equal the literal.
	a, _, _ := v.LastSnap()
	b, _, _ := v.LastSnap()
	wantSnap := view.Snap{Kind: view.SnapPoint, Item: 3, Label: "hole", Locked: true, LockedAngle: math.Pi / 2,
		Guides: [2][2][3]float64{{{0, 0, 0}, {1, 1, 0}}, {{2, 2, 0}, {3, 3, 0}}}, GuideCount: 2}
	if a != b || a != wantSnap {
		t.Fatalf("two snaps compared by value: %+v, %+v, want %+v", a, b, wantSnap)
	}
	// The event tail: a face pick has no segment; a wire pick's segment and distance; a snap's
	// label, lock and guides, at most two.
	two := uint32(2)
	viewrig.QueueEvents(
		viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1},
		viewrig.Event{Kind: 8, PickItem: 3, PickClicks: 1, PickSegment: &two, PickDistance: 1.5},
		viewrig.Event{Kind: 9, SnapKind: uint32(view.SnapPoint), SnapEdge: 0xFFFFFFFF, SnapLabel: "hole", SnapLocked: true, SnapAngle: math.Pi / 2,
			SnapGuideCount: 1, SnapGuides: guides},
		viewrig.Event{Kind: 9, SnapKind: uint32(view.SnapPoint), SnapEdge: 0xFFFFFFFF, SnapLabel: "hole", SnapGuideCount: 3, SnapGuides: guides},
	)
	var got []view.InputEvent
	for i := 0; i < 4; i++ {
		e, ok, err := v.NextEvent()
		if err != nil || !ok {
			t.Fatalf("event %d: %v %v", i, ok, err)
		}
		got = append(got, e)
	}
	if p := got[0].Pick; p == nil || p.HasSegment || p.DistancePx != 0 {
		t.Fatalf("a face pick's event: %+v", p)
	}
	if p := got[1].Pick; p == nil || !p.HasSegment || p.Segment != 2 || p.DistancePx != 1.5 {
		t.Fatalf("a wire pick's event: %+v", p)
	}
	if s := got[2].Snap; s == nil || s.Kind != view.SnapPoint || s.Label != "hole" || !s.Locked || s.LockedAngle != math.Pi/2 ||
		s.GuideCount != 1 || s.Guides[0] != [2][3]float64{{0, 0, 0}, {1, 1, 0}} || s.Guides[1] != [2][3]float64{} {
		t.Fatalf("a snap event's tail: %+v", s)
	}
	if s := got[3].Snap; s == nil || s.Locked || s.LockedAngle != 0 || s.GuideCount != 2 {
		t.Fatalf("a snap event's guide_count 3: %+v", s)
	}
	if label, segment := viewrig.EventBufferSeen(); label != -1 || segment != 0xFFFFFFFF {
		t.Fatalf("NextEvent's buffer starts at label %d, segment %d: not the none values", label, segment)
	}
}

// isViewError is whether err is the view package's own error type.
func isViewError(err error) bool {
	var ve *view.Error
	return errors.As(err, &ve)
}

// 1.30 on the real library, the P3 scene on a 96x96 view of its own, its input queued through
// the testing hook: the aperture, the pick sweep (a wire's segment, a face's none), the click's
// pick event and LastPick, PickRect with 80 short lines, a labelled snap point (an empty label
// answering "point" as NULL does) and its hover event and LastSnap, the points cleared, the
// label refusal, the angle lock and its clearing.
func TestPickingAndSnapping(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	t.Setenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT", "1")
	v, err := view.Offscreen(96, 96, nil)
	os.Unsetenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT")
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	must0(t, v.SetLayer(view.LayerGrid, false))
	square := must(v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0},
		Indices: []uint32{0, 1, 2, 0, 2, 3}, RGB: "red"}))
	line := must(v.ShowLines([]float32{-0.8, 0, 0.01, 0.8, 0, 0.01}, "white"))
	must0(t, line.SetSnapPoints([]float64{0.5, 0.5, 0.01}, "hole"))
	must0(t, v.Standard("top"))
	must0(t, v.Frame())
	must0(t, v.SetPickAperture(0))
	if err := v.SetPickAperture(-1); !strings.Contains(message(err), "is not a finite size of 0 or more points") || !isViewError(err) {
		t.Fatalf("SetPickAperture(-1): %v", err)
	}
	// The sweep: column 48, rows 36..59.
	wire, face, yLine := false, false, uint32(0)
	for y := uint32(36); y < 60; y++ {
		p := must(v.Pick(48, y, 0))
		if p.Item == line.ID() && p.HasSegment && p.Segment == 0 && p.DistancePx <= 4 {
			if !wire {
				yLine = y
			}
			wire = true
		}
		if p.Item == square.ID() && !p.HasSegment && p.DistancePx == 0 {
			face = true
		}
	}
	if !wire || !face {
		t.Fatalf("the sweep: a wire pick with segment 0 %v, a face pick with none %v", wire, face)
	}
	// The event path: a click on the line queues a pick event with its segment; LastPick the same.
	drain(v)
	must(v.Input(view.Event{Kind: view.EventDown, X: 48, Y: float32(yLine), TimeMS: 30000}))
	must(v.Input(view.Event{Kind: view.EventUp, X: 48, Y: float32(yLine), TimeMS: 30010}))
	var clicked *view.Pick
	for i := 0; i < 200 && clicked == nil; i++ {
		must0(t, v.Draw())
		for e, ok, _ := v.NextEvent(); ok; e, ok, _ = v.NextEvent() {
			if e.Kind == view.InputEventPick && e.Pick != nil {
				clicked = e.Pick
			}
		}
	}
	if clicked == nil || clicked.Item != line.ID() || !clicked.HasSegment || clicked.Segment != 0 {
		t.Fatalf("a pick event's segment: %+v", clicked)
	}
	if p, landed, err := v.LastPick(); err != nil || !landed || p.Item != line.ID() || !p.HasSegment || p.Segment != 0 {
		t.Fatalf("LastPick's segment: %+v %v", p, err)
	}
	// PickRect over the whole view, with 80 short lines: more hits than its first buffer.
	var many []float32
	for i := 0; i < 80; i++ {
		x := float32(-0.9 + 1.8*float64(i)/79)
		many = append(many, x, -0.6, 0.01, x, -0.5, 0.01)
	}
	lines80 := must(v.ShowLines(many, "green"))
	hits := must(v.PickRect(0, 0, 96, 96, true, 0))
	lineHit, squareHit, short := false, false, 0
	for _, h := range hits {
		lineHit = lineHit || h == view.RectHit{Item: line.ID(), Kind: view.HitSegment, Index: 0}
		squareHit = squareHit || h == view.RectHit{Item: square.ID(), Kind: view.HitNode, Index: 0}
		if h.Item == lines80.ID() {
			short++
		}
	}
	if !lineHit || !squareHit || short != 80 {
		t.Fatalf("PickRect: the line %v, the square as a node %v, %d of the 80 short lines", lineHit, squareHit, short)
	}
	if window := must(v.PickRect(0, 0, 96, 96, false, 0)); len(window) > len(hits) {
		t.Fatalf("a window answers more than a crossing: %d > %d", len(window), len(hits))
	}
	if _, err := v.PickRect(0, 0, float32(math.NaN()), 10, true, 0); !strings.Contains(message(err), "cadaclysm_view_pick_rect") || !isViewError(err) {
		t.Fatalf("a rectangle that is not finite: %v", err)
	}
	must0(t, lines80.Remove())
	// A labelled snap point, by the default kinds: rows 0..47, columns 48..95, step 2.
	must0(t, v.SetSnap(view.SnapDefault, 0, true))
	findPoint := func() (view.Snap, uint32, uint32, bool) {
		for y := uint32(0); y < 48; y += 2 {
			for x := uint32(48); x < 96; x += 2 {
				if s := must(v.Snap(x, y, 0)); s.Kind == view.SnapPoint {
					return s, x, y, true
				}
			}
		}
		return view.Snap{}, 0, 0, false
	}
	point, px, py, found := findPoint()
	if !found || point.Label != "hole" || point.Locked || point.GuideCount != 0 {
		t.Fatalf("a snap point's label: %+v (found %v)", point, found)
	}
	// The event path: a hover over the point queues a snap event with its label; LastSnap the same.
	drain(v)
	v.LastSnap()
	must(v.Input(view.Event{Kind: view.EventMove, X: float32(px), Y: float32(py), TimeMS: 40000}))
	var hovered *view.Snap
	for i := 0; i < 200 && hovered == nil; i++ {
		must0(t, v.Draw())
		for e, ok, _ := v.NextEvent(); ok; e, ok, _ = v.NextEvent() {
			if e.Kind == view.InputEventSnap && e.Snap != nil && e.Snap.Kind == view.SnapPoint {
				hovered = e.Snap
			}
		}
	}
	if hovered == nil || hovered.Label != "hole" {
		t.Fatalf("a snap event's label: %+v", hovered)
	}
	if s, landed, err := v.LastSnap(); err != nil || !landed || s.Label != "hole" {
		t.Fatalf("LastSnap's label: %+v %v", s, err)
	}
	// An empty label goes as NULL: the library answers "point", as for no label (D15).
	must0(t, line.SetSnapPoints([]float64{0.5, 0.5, 0.01}, ""))
	if s := must(v.Snap(px, py, 0)); s.Kind != view.SnapPoint || s.Label != "point" {
		t.Fatalf("an empty label: %+v", s)
	}
	must0(t, line.SetSnapPoints(nil, ""))
	if s := must(v.Snap(px, py, 0)); s.Kind == view.SnapPoint {
		t.Fatalf("the cleared points still snap: %+v", s)
	}
	if err := line.SetSnapPoints([]float64{0, 0, 0}, strings.Repeat("x", 32)); !strings.Contains(message(err), "at most 31") || !isViewError(err) {
		t.Fatalf("a 32-byte label: %v", err)
	}
	// The lock: face snaps turn onto 45-degree steps about the origin, the lock's ray their guide.
	must0(t, v.SetSnapBase([]float64{0, 0, 0}, math.Pi/4))
	must0(t, v.SetSnap(view.SnapFace|view.SnapPlane, 0, true))
	sweep := func() []view.Snap {
		var out []view.Snap
		for y := uint32(8); y < 40; y += 8 {
			for x := uint32(56); x < 88; x += 8 {
				if s := must(v.Snap(x, y, 0)); s.Kind != 0 {
					out = append(out, s)
				}
			}
		}
		return out
	}
	locked := sweep()
	for _, s := range locked {
		if s.Kind != view.SnapPlane || !s.Locked || !quarterTurnMultiple(s.LockedAngle) || s.GuideCount != 1 {
			t.Fatalf("the lock turns face snaps onto 45-degree steps: %+v", s)
		}
	}
	if len(locked) == 0 {
		t.Fatal("the locked sweep snapped nothing")
	}
	// Clearing passes a NULL point: the same sweep is no longer locked (a zeroed point would
	// lock about the origin).
	must0(t, v.SetSnapBase(nil, 15*math.Pi/180))
	unlocked := sweep()
	if len(unlocked) == 0 {
		t.Fatal("the cleared sweep snapped nothing")
	}
	for _, s := range unlocked {
		if s.Locked || s.GuideCount != 0 {
			t.Fatalf("the cleared lock still turns: %+v", s)
		}
	}
	must0(t, v.SetSnap(0, 0, true))
}

// drain reads every queued input event.
func drain(v *view.View) {
	for _, ok, _ := v.NextEvent(); ok; _, ok, _ = v.NextEvent() {
	}
}

// 1.35's PMI calls' wire, rigged: PmiNone is the header's; ShowPmi's count with no colour as
// NULL and a colour's numbers, PMI_NONE as the library's error; HidePmi's bool; PmiAt sending the
// pick's item and segment (none as UINT32_MAX) and answering the scene's Item and the index, or
// ok false; SetPmiHighlight's index and colour, PmiNone clearing, its refusal.
func TestPmiWire(t *testing.T) {
	if view.PmiNone != viewrig.PmiNone() || view.PmiNone != math.MaxUint32 {
		t.Fatalf("PmiNone is %d, the header's is %d", view.PmiNone, viewrig.PmiNone())
	}
	rig(t, "last_error", "create", "destroy", "show_lines", "show_pmi", "hide_pmi", "pmi_at", "set_pmi_highlight")
	v, err := view.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	item := must(v.ShowLines([]float32{0, 0, 0, 1, 0, 0}, nil))
	id := item.ID()
	viewrig.Reset()
	if n, err := item.ShowPmi(nil); err != nil || n != 3 {
		t.Fatalf("ShowPmi(nil): %d, %v", n, err)
	}
	if n, err := item.ShowPmi([3]float32{1, 0.5, 0}); err != nil || n != 3 {
		t.Fatalf("ShowPmi(rgb): %d, %v", n, err)
	}
	viewrig.SetPmi(0, true, math.MaxUint32, 0, true)
	if n, err := item.ShowPmi(nil); err != nil || n != 0 {
		t.Fatalf("ShowPmi of a scene with none: %d, %v", n, err)
	}
	viewrig.SetPmi(math.MaxUint32, true, math.MaxUint32, 0, true)
	viewrig.Say("cadaclysm_view_show_pmi: item 9 is not a scene shown by cadaclysm_view_show")
	if _, err := item.ShowPmi(nil); message(err) != "cadaclysm_view_show_pmi: item 9 is not a scene shown by cadaclysm_view_show" || !isViewError(err) {
		t.Fatalf("a refused ShowPmi: %v", err)
	}
	viewrig.Say("")
	want := fmt.Sprintf("show_pmi %d nil; show_pmi %d 1,0.5,0; show_pmi %d nil; show_pmi %d nil", id, id, id, id)
	if got := viewrig.StyleLog(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	// HidePmi: the library's bool.
	viewrig.Reset()
	if hid, err := item.HidePmi(); err != nil || !hid {
		t.Fatalf("HidePmi: %v, %v", hid, err)
	}
	viewrig.SetPmi(3, false, math.MaxUint32, 0, true)
	if hid, err := item.HidePmi(); err != nil || hid {
		t.Fatalf("HidePmi with none drawn: %v, %v", hid, err)
	}
	// PmiAt: the pick's item and segment; the scene as an Item and the index.
	viewrig.Reset()
	viewrig.SetPmi(3, true, 2, id, true)
	scene, index, ok, err := v.PmiAt(view.Pick{Item: 12, Segment: 4, HasSegment: true, ViewportLabel: -1})
	if err != nil || !ok || scene == nil || scene.ID() != id || index != 2 {
		t.Fatalf("PmiAt: %v %d %v %v", scene, index, ok, err)
	}
	// The answered Item is a live handle on the scene item: its calls reach the library.
	must0(t, scene.SetPmiHighlight(index, nil))
	viewrig.SetPmi(3, true, math.MaxUint32, 0, true)
	if scene, _, ok, err := v.PmiAt(view.Pick{Item: 5, ViewportLabel: -1}); err != nil || ok || scene != nil {
		t.Fatalf("PmiAt on a face: %v %v %v", scene, ok, err)
	}
	want = fmt.Sprintf("pmi_at 12 4; pmi_highlight %d 2 nil; pmi_at 5 4294967295", id)
	if got := viewrig.StyleLog(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	// SetPmiHighlight: the index and colour; PmiNone clears; the refusal.
	viewrig.Reset()
	must0(t, item.SetPmiHighlight(0, [3]float32{0, 1, 0}))
	must0(t, item.SetPmiHighlight(view.PmiNone, nil))
	want = fmt.Sprintf("pmi_highlight %d 0 0,1,0; pmi_highlight %d 4294967295 nil", id, id)
	if got := viewrig.StyleLog(); got != want {
		t.Fatalf("the library saw %q, want %q", got, want)
	}
	viewrig.SetPmi(3, true, math.MaxUint32, 0, false)
	viewrig.Say("cadaclysm_view_set_pmi_highlight: PMI item 7 is past the last (3)")
	if err := item.SetPmiHighlight(7, nil); message(err) != "cadaclysm_view_set_pmi_highlight: PMI item 7 is past the last (3)" || !isViewError(err) {
		t.Fatalf("a refused SetPmiHighlight: %v", err)
	}
	viewrig.Say("")
	// A colour that is no colour is refused before the call.
	viewrig.Reset()
	if _, err := item.ShowPmi(42); err == nil || viewrig.StyleLog() != "" {
		t.Fatalf("ShowPmi(42): %v, the library saw %q", err, viewrig.StyleLog())
	}
}

// 1.35 on the real library: samples/pmi-block.stp (a datum, a flatness tolerance and a
// dimension) shown, its PMI drawn (3 items) and restyled, item 0 lit and cleared, an index
// past the last refused, a pick on nothing no PMI item, hidden once (true) then again
// (false), and a lines item's PMI refused.
func TestPmiOnTheRealLibrary(t *testing.T) {
	repo := filepath.Join("..", "..", "..", "..", "..", "samples", "pmi-block.stp")
	sdk := filepath.Join("..", "..", "samples", "pmi-block.stp")
	path := ""
	for _, p := range []string{repo, sdk} {
		if _, err := os.Stat(p); err == nil {
			path = p
			break
		}
	}
	if path == "" {
		if os.Getenv("CADACLYSM_SAMPLES_OPTIONAL") != "" {
			t.Skip("samples/pmi-block.stp is missing")
		}
		t.Fatalf("samples/pmi-block.stp is missing (a worktree: scripts/link-samples.py)")
	}
	v := realOffscreen(t, nil)
	scene, err := cadaclysm.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer scene.Close()
	shown, err := v.ShowScene(scene)
	if err != nil {
		t.Fatal(err)
	}
	if n, err := shown.ShowPmi(nil); err != nil || n != 3 {
		t.Fatalf("ShowPmi: %d, %v", n, err)
	}
	if n, err := shown.ShowPmi("#3366ff"); err != nil || n != 3 {
		t.Fatalf("ShowPmi again, restyled: %d, %v", n, err)
	}
	must0(t, v.Frame())
	must0(t, shown.SetPmiHighlight(0, nil))
	if err := shown.SetPmiHighlight(3, "red"); err == nil || !isViewError(err) {
		t.Fatalf("SetPmiHighlight(3) of 3 items: %v", err)
	}
	must0(t, shown.SetPmiHighlight(view.PmiNone, nil))
	if item, _, ok, err := v.PmiAt(view.Pick{ViewportLabel: -1}); err != nil || ok || item != nil {
		t.Fatalf("PmiAt on nothing: %v %v %v", item, ok, err)
	}
	if hid, err := shown.HidePmi(); err != nil || !hid {
		t.Fatalf("HidePmi: %v, %v", hid, err)
	}
	if hid, err := shown.HidePmi(); err != nil || hid {
		t.Fatalf("HidePmi again: %v, %v", hid, err)
	}
	if err := shown.SetPmiHighlight(0, nil); err == nil {
		t.Fatal("SetPmiHighlight after HidePmi was accepted")
	}
	lines := must(v.ShowLines([]float32{0, 0, 0, 1, 0, 0}, nil))
	if _, err := lines.ShowPmi(nil); err == nil || !isViewError(err) {
		t.Fatalf("ShowPmi of a lines item: %v", err)
	}
}

// quarterTurnMultiple: whether a locked angle (radians, f32) is a whole multiple of π/4.
func quarterTurnMultiple(a float32) bool {
	k := float64(a) / (math.Pi / 4)
	return math.Abs(k-math.Round(k)) < 1e-5
}

// 1.37: item_count and items answer the live ids in order (asked again when one came between
// the calls); set_grid_style takes the fit by name and refuses an unknown one before C.
func TestItemCountItemsAndSetGridOnTheRig(t *testing.T) {
	rig(t, "last_error", "create", "destroy", "item_count", "items", "set_grid_style")
	v, err := view.Offscreen(8, 8, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer v.Close()
	viewrig.SetItems(false, 7, 9, 11)
	if n, err := v.ItemCount(); err != nil || n != 3 {
		t.Fatalf("ItemCount %d, %v", n, err)
	}
	items, err := v.Items()
	if err != nil || len(items) != 3 || items[0].ID() != 7 || items[1].ID() != 9 || items[2].ID() != 11 {
		t.Fatalf("Items %v, %v", items, err)
	}
	viewrig.SetItems(true, 7, 9)
	items, err = v.Items()
	if err != nil || len(items) != 3 || items[2].ID() != 99 || viewrig.ItemsCalls() != 4 {
		t.Fatalf("an item came between the calls: %v, %v, %d items calls", items, err, viewrig.ItemsCalls())
	}
	viewrig.SetItems(false)
	if items, err := v.Items(); err != nil || len(items) != 0 {
		t.Fatalf("no items: %v, %v", items, err)
	}
	if err := v.SetGrid(view.GridStyle{Step: 1, Extent: 10, Fit: "hold"}); err != nil || viewrig.StyleLog() != "grid 0 1 10 2" {
		t.Fatalf("SetGrid hold: %v %q", err, viewrig.StyleLog())
	}
	if err := v.SetGrid(view.GridStyle{Axes: true}); err != nil || !strings.HasSuffix(viewrig.StyleLog(), "grid 1 0 0 0") {
		t.Fatalf("SetGrid defaults: %v %q", err, viewrig.StyleLog())
	}
	before := viewrig.StyleLog()
	if err := v.SetGrid(view.GridStyle{Fit: "bogus"}); message(err) != "SetGrid fit 'bogus': 'steady', 'follow' or 'hold'" || viewrig.StyleLog() != before {
		t.Fatalf("an unknown fit: %v", err)
	}
	if err := v.SetGrid(view.GridStyle{Step: -1}); message(err) != "cadaclysm_view_set_grid_style: refused by the rig" {
		t.Fatalf("a negative step: %v", err)
	}
}

// 1.37 on the real library: show three items, remove one, and the two live ones are listed in order.
func TestItemCountItemsAndSetGridOnTheRealLibrary(t *testing.T) {
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(32, 32, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	defer v.Close()
	line := []float32{0, 0, 0, 1, 1, 1}
	a, b, c := must(v.ShowLines(line, nil)), must(v.ShowLines(line, nil)), must(v.ShowLines(line, nil))
	if n, err := v.ItemCount(); err != nil || n != 3 {
		t.Fatalf("three items: %d, %v", n, err)
	}
	if err := b.Remove(); err != nil {
		t.Fatal(err)
	}
	items, err := v.Items()
	if n, _ := v.ItemCount(); err != nil || n != 2 || len(items) != 2 || items[0].ID() != a.ID() || items[1].ID() != c.ID() {
		t.Fatalf("the two live ones: %v, %v", items, err)
	}
	if err := v.SetGrid(view.GridStyle{Step: 1, Extent: 10, Fit: "hold"}); err != nil {
		t.Fatalf("SetGrid: %v", err)
	}
	if err := v.SetGrid(view.GridStyle{Fit: "bogus"}); err == nil || !strings.Contains(err.Error(), "SetGrid") {
		t.Fatalf("a bogus fit: %v", err)
	}
	if err := v.SetGrid(view.GridStyle{Step: -1}); err == nil || !strings.Contains(err.Error(), "set_grid_style") {
		t.Fatalf("a negative step: %v", err)
	}
}

// ---- instances, looks and decals (view ABI 1.40) ----

// tinyPNG is a 2 x 2 opaque red RGBA PNG.
var tinyPNG = []byte{
	0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
	0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x02, 0x08, 0x06, 0x00, 0x00, 0x00, 0x72, 0xb6, 0x0d,
	0x24, 0x00, 0x00, 0x00, 0x11, 0x49, 0x44, 0x41, 0x54, 0x78, 0xda, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
	0x1f, 0x84, 0x19, 0x60, 0x0c, 0x00, 0x47, 0xca, 0x07, 0xf9, 0x1a, 0xb6, 0xf1, 0xa9, 0x00, 0x00,
	0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
}

// translation is a column-major 4x4 moving by (x, y, z).
func translation(x, y, z float64) [16]float64 {
	return [16]float64{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1}
}

func offscreenWgpu(t *testing.T) *view.View {
	t.Helper()
	if _, err := view.UseWgpu(); err != nil {
		skipOrFail(t, err)
	}
	v, err := view.Offscreen(96, 96, nil)
	if err != nil {
		skipOrFail(t, err)
	}
	return v
}

// Three placements make one item drawing three instances; SetInstances rewrites them; a mesh
// is not instanced; colours one short are refused before C.
func TestShowInstancesCountsItsPlacements(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	tri := must(v.ShowMesh(view.Mesh{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, Indices: []uint32{0, 1, 2}}))
	set := must(v.ShowInstances(tri, [][16]float64{translation(-2, 0, 0), translation(0, 0, 0), translation(2, 0, 0)},
		[]view.Colour{"red", nil, [3]float32{0, 0, 1}}))
	if n, ok, err := set.InstanceCount(); err != nil || !ok || n != 3 {
		t.Fatalf("instance count %d %v %v, want 3", n, ok, err)
	}
	must0(t, set.SetInstances([][16]float64{translation(0, 2, 0)}, nil))
	if n, ok, err := set.InstanceCount(); err != nil || !ok || n != 1 {
		t.Fatalf("after SetInstances: %d %v %v, want 1", n, ok, err)
	}
	if n, ok, err := tri.InstanceCount(); err != nil || ok || n != 0 {
		t.Fatalf("a mesh: %d %v %v, want not instanced", n, ok, err)
	}
	if _, err := v.ShowInstances(tri, [][16]float64{translation(0, 0, 0)}, []view.Colour{}); err == nil ||
		!strings.Contains(err.Error(), "0 colours for 1 placements") {
		t.Fatalf("colours one short: %v", err)
	}
	frame(t, v)
}

// SetLook shades a mesh; a mesh shown with a material and an opacity is set in the show; an
// unknown material is refused, before C and by name.
func TestSetLookAndAMeshsLook(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	tri := view.Mesh{Positions: []float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, Indices: []uint32{0, 1, 2}}
	plain := must(v.ShowMesh(tri))
	must0(t, plain.SetLook("glass", 0.4))
	must0(t, plain.SetLook("", 1))
	half := float32(0.5)
	metal := tri
	metal.Material, metal.Opacity = "metal", &half
	before := must(v.ItemCount())
	shown := must(v.ShowMesh(metal))
	if shown == nil || must(v.ItemCount()) != before+1 {
		t.Fatal("a metal mesh at half opacity was not shown")
	}
	if err := plain.SetLook("chrome", 1); err == nil || !strings.Contains(err.Error(), `"chrome"`) {
		t.Fatalf("an unknown material: %v", err)
	}
	bad := tri
	bad.Material = "chrome"
	if _, err := v.ShowMesh(bad); err == nil || !strings.Contains(err.Error(), `"chrome"`) {
		t.Fatalf("a mesh with an unknown material: %v", err)
	}
	// The library's refusal (an opacity past 1) removes the mesh it showed.
	over := float32(2)
	bad = tri
	bad.Opacity = &over
	if _, err := v.ShowMesh(bad); err == nil {
		t.Fatal("opacity 2 accepted")
	}
	if got := must(v.ItemCount()); got != before+1 {
		t.Fatalf("a refused look left its mesh: %d items, want %d", got, before+1)
	}
	frame(t, v)
}

// A planar overlay decal of a tiny PNG lies on a box's top face; an unknown mode is refused
// before C.
func TestShowDecalOnABox(t *testing.T) {
	box, err := blacksmith.Cuboid(10, 10, 10)
	if err != nil {
		t.Fatal(err)
	}
	defer box.Close() // after the view's Close: a shown solid must outlive its item
	v := offscreenWgpu(t)
	defer v.Close()
	target := must(v.ShowSolid(box, blacksmith.DefaultTolerance, nil))
	decal, err := v.ShowDecal(target, tinyPNG, view.DecalOptions{Projection: view.DecalPlanar, Centre: [3]float64{0, 0, 5},
		Right: [3]float64{1, 0, 0}, Up: [3]float64{0, 1, 0}, Width: 4, Height: 4, Mode: view.DecalOverlay, Repeat: [2]float32{1, 1}})
	if err != nil || decal == nil || decal.ID() == 0 || decal.ID() == target.ID() {
		t.Fatalf("decal %v, %v", decal, err)
	}
	if _, err := v.ShowDecal(target, tinyPNG, view.DecalOptions{Width: 4, Height: 4, Mode: "sticker"}); err == nil ||
		!strings.Contains(err.Error(), "'overlay' or 'replace'") {
		t.Fatalf("an unknown mode: %v", err)
	}
	must0(t, v.Frame())
	frame(t, v)
}

// 1.40: SetCamera then Camera reads the eye and target back; an eye on its target is refused
// and leaves the camera; a '#3366ff' cap at alpha 0.5 reads back with CapAlpha 0.5, as does a
// four-number cap; an opaque cap reads 1; an alpha past 1 is refused.
func TestSetCameraAndATranslucentCap(t *testing.T) {
	box, err := blacksmith.Cuboid(20, 20, 20)
	if err != nil {
		t.Fatal(err)
	}
	defer box.Close()
	v := offscreenWgpu(t)
	defer v.Close()
	must(v.ShowSolid(box, blacksmith.DefaultTolerance, nil))
	eye, target := [3]float64{100, -80, 60}, [3]float64{10, 10, 10}
	if err := v.SetCamera(eye, target, nil, 0); err != nil {
		t.Fatal(err)
	}
	look, err := v.Camera(0)
	if err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 3; i++ {
		if math.Abs(look.Eye[i]-eye[i]) > 1e-3 || math.Abs(look.Target[i]-target[i]) > 1e-3 {
			t.Fatalf("the camera read back: %+v", look)
		}
	}
	if n := math.Sqrt(float64(look.Up[0]*look.Up[0] + look.Up[1]*look.Up[1] + look.Up[2]*look.Up[2])); math.Abs(n-1) > 1e-3 {
		t.Fatalf("the camera's up is not unit: %v", look.Up)
	}
	if err := v.SetCamera(target, target, nil, 0); err == nil || !strings.Contains(err.Error(), "cadaclysm_view_look_at") {
		t.Fatalf("an eye on its target: %v", err)
	}
	if again, err := v.Camera(0); err != nil || math.Abs(again.Eye[0]-eye[0]) > 1e-3 {
		t.Fatalf("a refused SetCamera moved the camera: %+v, %v", again, err)
	}
	if _, err := v.Camera(7); err == nil || !strings.Contains(err.Error(), "cadaclysm_view_looking_at") {
		t.Fatalf("viewport 7's camera: %v", err)
	}

	base := view.NewClipPlane([3]float64{0, 0, 5}, [3]float64{0, 0, 1})
	blue := must(v.WithCap(base, "#3366ff"))
	blue.CapAlpha = 0.5
	must0(t, v.SetClipPlane(0, blue))
	got, err := v.ClipPlane(0)
	if err != nil || got == nil || got.Cap == nil || got.CapAlpha != 0.5 || math.Abs(float64(got.Cap[2])-1) > 1e-6 {
		t.Fatalf("the translucent cap read back: %+v, %v", got, err)
	}
	four := must(v.WithCap(base, [4]float32{0.2, 0.4, 1, 0.5}))
	must0(t, v.SetClipPlane(1, four))
	if got, err := v.ClipPlane(1); err != nil || got == nil || got.CapAlpha != 0.5 {
		t.Fatalf("a four-number cap: %+v, %v", got, err)
	}
	gray := must(v.WithCap(base, "gray"))
	must0(t, v.SetClipPlane(2, gray))
	if got, err := v.ClipPlane(2); err != nil || got == nil || got.CapAlpha != 1 {
		t.Fatalf("an opaque cap: %+v, %v", got, err)
	}
	gray.CapAlpha = 1.5
	if err := v.SetClipPlane(3, gray); err == nil || !strings.Contains(err.Error(), "cadaclysm_view_set_clip_plane") {
		t.Fatalf("a cap alpha past 1: %v", err)
	}
	if _, err := v.WithCap(base, "notacolour"); err == nil {
		t.Fatal("a colour the library refuses was taken")
	}
	must0(t, v.Frame())
}

// ---- compiled materials and averaged stills (view ABI 1.41) ----

// materialFixture is crates/cadaclysm-view/tests/fixtures/materials/<name>.{wgsl,json} (real
// shadewire output), found by walking up from the test's directory.
func materialFixture(t *testing.T, name string) (string, string) {
	t.Helper()
	dir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	for at := dir; ; at = filepath.Dir(at) {
		fixture := filepath.Join(at, "crates", "cadaclysm-view", "tests", "fixtures", "materials")
		if wgsl, err := os.ReadFile(filepath.Join(fixture, name+".wgsl")); err == nil {
			reflection, err := os.ReadFile(filepath.Join(fixture, name+".json"))
			if err != nil {
				t.Fatal(err)
			}
			return string(wgsl), string(reflection)
		}
		if filepath.Dir(at) == at {
			break
		}
	}
	if os.Getenv("CADACLYSM_SAMPLES_OPTIONAL") != "" {
		t.Skip("crates/cadaclysm-view/tests/fixtures/materials is missing")
	}
	t.Fatalf("crates/cadaclysm-view/tests/fixtures/materials is missing above %s", dir)
	return "", ""
}

// A compiled material (powder-coated steel) on a mesh: a uniform set, a name it has not
// refused by the library, the material cleared (a value then refused); and the samples.
func TestSetMaterialAndSamples(t *testing.T) {
	wgsl, reflection := materialFixture(t, "powder_coated_steel")
	v := offscreenWgpu(t)
	defer v.Close()
	mesh := must(v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0}, Indices: []uint32{0, 1, 2, 0, 2, 3}}))
	must0(t, mesh.SetMaterial(wgsl, reflection, map[string][]float32{"base_color": {0.2, 0.3, 0.4}}, nil))
	must0(t, mesh.SetMaterialValue("base_color", []float32{0.8, 0.1, 0.05}))
	if err := mesh.SetMaterialValue("no_such_uniform", []float32{1}); err == nil ||
		!strings.Contains(err.Error(), "cadaclysm_view_set_material_value") {
		t.Fatalf("a name the material has not: %v", err)
	}
	if err := mesh.SetMaterial(wgsl, reflection, map[string][]float32{"base_color": {float32(math.NaN()), 0, 0}}, nil); err == nil ||
		!strings.Contains(err.Error(), "not a finite number") {
		t.Fatalf("a NaN value: %v", err)
	}
	frame(t, v)
	must0(t, mesh.SetMaterial("", "", nil, nil))
	if err := mesh.SetMaterialValue("base_color", []float32{0.8, 0.1, 0.05}); err == nil {
		t.Fatal("a value taken with no material")
	}
	must0(t, v.SetSamples(8))
	if n := must(v.Samples()); n != 8 {
		t.Fatalf("samples %d, want 8", n)
	}
	if err := v.SetSamples(257); err == nil || !strings.Contains(err.Error(), "257 is more than 256") {
		t.Fatalf("257 samples: %v", err)
	}
	must0(t, v.SetSamples(0))
	frame(t, v)
}

// ---- line widths (view ABI 1.42) ----

// A lines item drawn 8 pt wide, back to 1 and the default; refusals in the view's words.
func TestSetLineWidth(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	line := must(v.ShowLines([]float32{-1, 0, 0, 1, 0, 0}, nil))
	must0(t, line.SetLineWidth(8))
	frame(t, v)
	must0(t, line.SetLineWidth(1))
	must0(t, line.SetLineWidth(0))
	if err := line.SetLineWidth(64.5); err == nil || !strings.Contains(err.Error(), "64.5 pt is past 64 pt") {
		t.Fatalf("64.5 pt: %v", err)
	}
	if err := line.SetLineWidth(-1); err == nil || !strings.Contains(err.Error(), "not a finite width") {
		t.Fatalf("-1 pt: %v", err)
	}
	mesh := must(v.ShowMesh(view.Mesh{Positions: []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0}, Indices: []uint32{0, 1, 2}}))
	if err := mesh.SetLineWidth(2); err == nil || !strings.Contains(err.Error(), "is not a lines or curves item") {
		t.Fatalf("a mesh: %v", err)
	}
}

// ---- every item taken away in one call (view ABI 1.44) ----

// Clear takes a mesh and an overlay away in one call (an empty view clears too); the next mesh
// shown, far from the first, is framed as a new view's first.
func TestClear(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	square := []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0}
	tris := []uint32{0, 1, 2, 0, 2, 3}
	must(v.ShowMesh(view.Mesh{Positions: square, Indices: tris}))
	must(v.ShowMesh(view.Mesh{Positions: square, Indices: tris}))
	must0(t, v.Standard("top"))
	frame(t, v)
	if n := must(v.ItemCount()); n != 2 {
		t.Fatalf("two items before Clear: %d", n)
	}
	must0(t, v.Clear())
	if n := must(v.ItemCount()); n != 0 {
		t.Fatalf("items after Clear: %d", n)
	}
	if items := must(v.Items()); len(items) != 0 {
		t.Fatalf("items listed after Clear: %d", len(items))
	}
	must0(t, v.Clear())
	far := make([]float32, len(square))
	for i := range square {
		far[i] = square[i]
		if i%3 != 2 {
			far[i] += 1000
		}
	}
	must(v.ShowMesh(view.Mesh{Positions: far, Indices: tris}))
	frame(t, v)
	at, err := v.Project([3]float64{1000, 1000, 0}, 0)
	if err != nil || at == nil || at[0] < 0 || at[0] >= 96 || at[1] < 0 || at[1] >= 96 {
		t.Fatalf("the next item is not framed: %v %v", at, err)
	}
}

// ---- a world point's pixel and a colour a vertex (view ABI 1.44) ----

// A square in a colour a vertex draws those colours over its own; a pick at the pixel Project
// answers for its centre hits it; a point behind the eye has no pixel; a viewport past the last,
// a point not finite and a colour not finite are the library's refusals.
func TestProjectAndVertexColours(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	must0(t, v.SetLayer(view.LayerGrid, false))
	square := []float32{-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0}
	tris := []uint32{0, 1, 2, 0, 2, 3}
	mesh := must(v.ShowMesh(view.Mesh{Positions: square, Indices: tris, RGB: "blue",
		Colours: []float32{1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0}}))
	must0(t, v.Standard("top"))
	must0(t, v.Frame())
	at, err := v.Project([3]float64{0, 0, 0}, 0)
	if err != nil || at == nil || at[0] < 0 || at[0] >= 96 || at[1] < 0 || at[1] >= 96 {
		t.Fatalf("the centre's pixel: %v %v", at, err)
	}
	img := frame(t, v)
	if c := img.RGBAAt(int(at[0]), int(at[1])); c.R < 128 || c.B > 100 {
		t.Fatalf("the vertex colours, not blue: %v", c)
	}
	hit, err := v.Pick(uint32(at[0]), uint32(at[1]), 0)
	if err != nil || hit.Item != mesh.ID() {
		t.Fatalf("a pick at the projected pixel: %+v %v", hit, err)
	}
	look := must(v.Camera(0))
	var behind [3]float64
	for i := range behind {
		behind[i] = 2*look.Eye[i] - look.Target[i]
	}
	if px, err := v.Project(behind, 0); err != nil || px != nil {
		t.Fatalf("behind the eye: %v %v", px, err)
	}
	if _, err := v.Project([3]float64{0, 0, 0}, 3); err == nil || !strings.Contains(err.Error(), "no viewport 3") {
		t.Fatalf("viewport 3: %v", err)
	}
	if _, err := v.Project([3]float64{math.NaN(), 0, 0}, 0); err == nil || !strings.Contains(err.Error(), "not finite") {
		t.Fatalf("a NaN point: %v", err)
	}
	inf := float32(math.Inf(1))
	if _, err := v.ShowMesh(view.Mesh{Positions: square, Indices: tris, Colours: []float32{inf, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0}}); err == nil ||
		!strings.Contains(err.Error(), "not finite") {
		t.Fatalf("an infinite colour: %v", err)
	}
	if _, err := v.ShowMesh(view.Mesh{Positions: square, Indices: tris, Colours: []float32{1, 0, 0}}); err == nil ||
		!strings.Contains(err.Error(), "4 positions but 3 colour numbers") {
		t.Fatalf("three colour numbers: %v", err)
	}
}

// ---- finite-element meshes and colour scales (view ABI 1.45) ----

// Two tetrahedra coloured by a value a node draw their outer faces and answer the values' own
// range (or the given one); a colour scale over that range is an overlay; RampColour reads the
// ramp's ends; both value arrays, an unknown kind or ramp and a short value array are refused
// before C.
func TestFeMeshAndColourScale(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	must0(t, v.SetLayer(view.LayerGrid, false))
	nodes := []float32{0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1}
	tets := []uint32{0, 1, 2, 3, 1, 2, 3, 4}
	mesh := must(v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{0, 1, 2, 3, 4}, Edges: true}))
	if mesh.Range != [2]float32{0, 4} {
		t.Fatalf("the values' own range: %v", mesh.Range)
	}
	if n := must(v.ItemCount()); n != 1 {
		t.Fatalf("one item: %d", n)
	}
	must0(t, v.Standard("iso"))
	must0(t, v.Frame())
	frame(t, v)
	given := must(v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kinds: []string{"tet4", "tet4"},
		ElementValues: []float32{1, 2}, Ramp: "cool_warm", Range: &[2]float32{-1, 5}}))
	if given.Range != [2]float32{-1, 5} {
		t.Fatalf("the given range: %v", given.Range)
	}
	scale := must(v.ShowColourScale(mesh.Range, view.AnchorTopRight, 4, 4, &view.ColourScaleOptions{Ramp: "viridis", Title: "Stress (MPa)"}))
	if scale.Anchor() != view.AnchorTopRight {
		t.Fatalf("the scale's anchor: %v", scale.Anchor())
	}
	frame(t, v)
	must0(t, scale.Remove())
	// Banded contours: eight flat bands, the scale in eight steps with a value at each step's end.
	banded := must(v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{0, 1, 2, 3, 4}, Bands: 8}))
	steps := must(v.ShowColourScale(banded.Range, view.AnchorTopLeft, 4, 4, &view.ColourScaleOptions{Bands: 8}))
	frame(t, v)
	must0(t, steps.Remove())
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{0, 1, 2, 3, 4}, Bands: 257}); err == nil ||
		!strings.Contains(err.Error(), "257 bands: 0 (smooth) to 256") {
		t.Fatalf("257 bands: %v", err)
	}
	if rgb := must(view.RampColour(0, 0, 1, "rainbow")); rgb[2] < 0.9 || rgb[0] > 0.1 {
		t.Fatalf("the rainbow's start is blue: %v", rgb)
	}
	if rgb := must(view.RampColour(1, 0, 1, "")); rgb[0] < 0.9 || rgb[2] > 0.1 {
		t.Fatalf("the rainbow's end is red: %v", rgb)
	}
	if rgb := must(view.RampColour(float32(math.NaN()), 0, 1, "grey")); rgb != [3]float32{0.5, 0.5, 0.5} {
		t.Fatalf("a NaN is grey: %v", rgb)
	}
	if _, err := view.RampColour(0, 1, 0, "grey"); err == nil {
		t.Fatal("a reversed range was taken")
	}
	if _, err := view.RampColour(0, 0, 1, "plasma"); err == nil || !strings.Contains(err.Error(), "ramp \"plasma\"") {
		t.Fatalf("an unknown ramp: %v", err)
	}
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{0, 1, 2, 3, 4},
		ElementValues: []float32{1, 2}}); err == nil || !strings.Contains(err.Error(), "not both") {
		t.Fatalf("both value arrays: %v", err)
	}
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "hex27"}); err == nil || !strings.Contains(err.Error(), "hex27") {
		t.Fatalf("an unknown kind: %v", err)
	}
	// 1.45's quadratic kinds: a ten-node tet (corners, then a node on each edge) is taken; nine
	// numbers are no whole one.
	tet10 := append(append([]float32{}, nodes[:12]...), 0.5, 0, 0, 0.5, 0.5, 0, 0, 0.5, 0, 0, 0, 0.5, 0.5, 0, 0.5, 0, 0.5, 0.5)
	must(v.ShowFeMesh(tet10, []uint32{0, 1, 2, 3, 4, 5, 6, 7, 8, 9}, &view.FeMeshOptions{Kind: "tet10", Edges: true}))
	if _, err := v.ShowFeMesh(tet10, []uint32{0, 1, 2, 3, 4, 5, 6, 7, 8}, &view.FeMeshOptions{Kind: "tet10"}); err == nil ||
		!strings.Contains(err.Error(), "9 node numbers are no whole tet10 elements of 10") {
		t.Fatalf("nine numbers for tet10: %v", err)
	}
	if _, err := v.ShowFeMesh(nodes, tets[:7], &view.FeMeshOptions{Kind: "tet4"}); err == nil ||
		!strings.Contains(err.Error(), "7 node numbers are no whole tet4 elements of 4") {
		t.Fatalf("seven numbers for tet4: %v", err)
	}
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{1, 2}}); err == nil ||
		!strings.Contains(err.Error(), "2 values for 5 nodes") {
		t.Fatalf("two values for five nodes: %v", err)
	}
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Range: &[2]float32{1, 1}}); err == nil ||
		!strings.Contains(err.Error(), "the smaller first") {
		t.Fatalf("an empty range: %v", err)
	}
	displaced := []float32{0, 0, 0, 0.1, 0, 0, 0, 0.1, 0, 0, 0, 0.1, 0.1, 0.1, 0.1}
	deformed := must(v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Values: []float32{0, 1, 2, 3, 4},
		Displacements: displaced, DeformScale: 2}))
	if deformed.Range != [2]float32{0, 4} {
		t.Fatalf("a deformed mesh's range: %v", deformed.Range)
	}
	must(v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Displacements: displaced}))
	frame(t, v)
	if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Displacements: displaced[:6]}); err == nil ||
		!strings.Contains(err.Error(), "6 displacement numbers for 5 nodes") {
		t.Fatalf("two displacements for five nodes: %v", err)
	}
	for _, s := range []float32{-1, float32(math.Inf(1)), float32(math.NaN())} {
		if _, err := v.ShowFeMesh(nodes, tets, &view.FeMeshOptions{Kind: "tet4", Displacements: displaced, DeformScale: s}); err == nil ||
			!strings.Contains(err.Error(), "deform scale") {
			t.Fatalf("deform scale %v: %v", s, err)
		}
	}
}

// A view cube and the axes are overlays hung from their anchors; the camera turns square into a
// cube face named or numbered; an unknown name is refused before C and a face past the six by
// the library.
func TestViewCubeAndTrihedron(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	cube := must(v.ShowViewCube(view.AnchorTopRight, 0, 0, &view.OrientationOptions{Side: 64, Order: 3}))
	if cube.Anchor() != view.AnchorTopRight {
		t.Fatalf("the cube's anchor: %v", cube.Anchor())
	}
	axes := must(v.ShowTrihedron(view.AnchorBottomLeft, 8, 9, nil))
	if axes.Anchor() != view.AnchorBottomLeft {
		t.Fatalf("the axes' anchor: %v", axes.Anchor())
	}
	frame(t, v)
	front := must(view.CubeFaceNamed("front"))
	if front != view.CubeFront || view.CubeTop != 1 || view.CubeLeft != 6 {
		t.Fatalf("the faces' numbers: front %d", front)
	}
	must0(t, v.AimCubeFace(front))
	must0(t, v.AimCubeFace(view.CubeFace(1)))
	if _, err := view.CubeFaceNamed("up"); err == nil || !strings.Contains(err.Error(), `face "up"`) {
		t.Fatalf("an unknown name: %v", err)
	}
	if err := v.AimCubeFace(9); err == nil {
		t.Fatalf("face 9 was taken")
	}
	if _, err := v.ShowViewCube(view.AnchorTopRight, 0, 0, &view.OrientationOptions{Side: 2000}); err == nil {
		t.Fatalf("a side past 1024 was taken")
	}
	must0(t, cube.Remove())
	must0(t, axes.Remove())
}

// A point's element and nearest node come back numbered as given, with the node where it is
// drawn and the distance to the faces; a point not finite and a vectors item are refused by the
// library.
func TestFePick(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	mesh := must(v.ShowFeMesh([]float32{0, 0, 0, 1, 0, 0, 0, 1, 0}, []uint32{0, 1, 2}, &view.FeMeshOptions{Kind: "tri3"}))
	hit := must(mesh.Pick([3]float32{0.9, 0.05, 0}))
	if hit.Element != 0 || hit.Node != 1 || hit.NodePoint != [3]float32{1, 0, 0} || hit.Distance > 1e-5 || hit.Distance < -1e-5 {
		t.Fatalf("the pick: %+v", hit)
	}
	if _, err := mesh.Pick([3]float32{0, float32(math.NaN()), 0}); err == nil || !strings.Contains(err.Error(), "not finite") {
		t.Fatalf("a NaN point: %v", err)
	}
	arrows := must(v.ShowFeVectors([]float32{0, 0, 0}, []float32{1, 0, 0}, nil))
	if _, err := arrows.Pick([3]float32{0, 0, 0}); err == nil || !strings.Contains(err.Error(), "not a finite-element mesh") {
		t.Fatalf("a vectors item picked: %v", err)
	}
}

// Arrows from points along vectors answer the magnitudes' own range (or the given one), in one
// colour or by magnitude; vectors short of the points, a negative scale or an empty range are
// refused before C, and vectors with no length by the library.
func TestFeVectors(t *testing.T) {
	v := offscreenWgpu(t)
	defer v.Close()
	must0(t, v.SetLayer(view.LayerGrid, false))
	points := []float32{-0.5, 0, 0, 0.5, 0, 0}
	arrows := must(v.ShowFeVectors(points, []float32{1, 0, 0, 0, 0, 0}, &view.FeVectorsOptions{Colour: "red"}))
	if arrows.Range != [2]float32{0, 1} {
		t.Fatalf("the magnitudes' own range: %v", arrows.Range)
	}
	must0(t, arrows.Frame())
	frame(t, v)
	given := must(v.ShowFeVectors(points, []float32{0, 0, 1, 2, 0, 0}, &view.FeVectorsOptions{Ramp: "viridis", Scale: 0.5,
		Range: &[2]float32{0, 3}}))
	if given.Range != [2]float32{0, 3} {
		t.Fatalf("the given range: %v", given.Range)
	}
	frame(t, v)
	if _, err := v.ShowFeVectors(points[:3], []float32{1, 0, 0, 0, 1, 0}, nil); err == nil ||
		!strings.Contains(err.Error(), "2 vectors for 1 points") {
		t.Fatalf("two vectors for one point: %v", err)
	}
	if _, err := v.ShowFeVectors(points[:3], []float32{1, 0, 0}, &view.FeVectorsOptions{Scale: -1}); err == nil ||
		!strings.Contains(err.Error(), "scale -1") {
		t.Fatalf("a negative scale: %v", err)
	}
	if _, err := v.ShowFeVectors(points[:3], []float32{1, 0, 0}, &view.FeVectorsOptions{Range: &[2]float32{1, 1}}); err == nil ||
		!strings.Contains(err.Error(), "the smaller first") {
		t.Fatalf("an empty range: %v", err)
	}
	if _, err := v.ShowFeVectors(points[:3], []float32{1, 0, 0}, &view.FeVectorsOptions{Ramp: "plasma"}); err == nil ||
		!strings.Contains(err.Error(), "ramp \"plasma\"") {
		t.Fatalf("an unknown ramp: %v", err)
	}
	if _, err := v.ShowFeVectors(points[:3], []float32{0, 0, 0}, nil); err == nil ||
		!strings.Contains(err.Error(), "no vector has a length") {
		t.Fatalf("no vector with a length: %v", err)
	}
}
