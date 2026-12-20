// Drawing through cadaclysm_view.h: by default the GPU window on Windows (where its library is
// found, else the terminal) and the terminal elsewhere (else the GPU window); the GPU window with
// ViewLibrary.UseWgpu(), a host's window with View.InWindow, or offscreen with View.Offscreen.
//
//     ViewLibrary.UseWgpu();
//     using var part = Solid.Cuboid(20, 20, 20);
//     part.Show();                                   // blocks until the window is closed
//     using var v = View.Offscreen(800, 600);        // no display needed
//     v.ShowSolid(part); v.Standard("iso"); v.Frame(); v.Save("part.png");
//
// Compile it with Cad.cs and Blacksmith.cs: each refers to the others (Cad.cs's Scene.Show and
// Scene.Close call into this file). Solids and scenes are shown by handle; an Item holds the
// object it shows. The view library is bound under the name "cadaclysm_view" through Cad.cs's
// resolver, once per process: choose it with ViewLibrary before the first view (or LoadFont, which
// binds it too); a later Use of another library is refused. A view belongs to the thread that made it: every call from another
// thread is refused, and a scene a live view of another thread still shows cannot be closed (it
// stays open, with the reason). A view nobody disposes is destroyed when the runtime collects it.
using System.IO.Compression;
using System.Runtime.InteropServices;
using Cadaclysm.Blacksmith;

namespace Cadaclysm.Views;

/// <summary>What a view library refused, in its own words.</summary>
public sealed class ViewException : Exception
{
    public ViewException(string message) : base(message) { }
    /// <summary>Where the search looked, when it found no library (the default's fallback); else null.</summary>
    internal string? Searched { get; init; }
}

// ---- the ABI's structs, one field per line (tests/bindings.rs reads them) ------------------

internal struct RawViewWindow
{
    public uint Size;
    public uint Kind;
    public IntPtr Window;
    public ulong WindowId;
    public IntPtr Display;
    public uint Width;
    public uint Height;
}

internal struct RawViewOptions
{
    public uint Size;
    public uint Surfaces;
    public uint Backend;
    public uint YUp;
    public IntPtr Title;
    public uint Width;
    public uint Height;
    public uint Offscreen;
}

internal unsafe struct RawViewCamera
{
    public uint Size;
    public fixed float Eye[3];
    public fixed float Target[3];
    public fixed float Up[3];
    public uint Orthographic;
}

internal unsafe struct RawViewPick
{
    public uint Size;
    public uint Item;
    public uint Node;
    public uint Face;
    public uint Clicks;
    public uint HasPoint;
    public fixed float Point[3];
    public uint Overlay;
    public int ViewportLabel;
    public uint Segment;
    public float DistancePx;
    public uint HasT;
    public double T;
}

/// <summary>CadaclysmViewEventPick: the pick inside an input event, CadaclysmViewPick as 1.26 laid the
/// event out (40 bytes); the 1.28 label hit is the event's own PickViewportLabel.</summary>
internal unsafe struct RawViewEventPick
{
    public uint Size;
    public uint Item;
    public uint Node;
    public uint Face;
    public uint Clicks;
    public uint HasPoint;
    public fixed float Point[3];
    public uint Overlay;
}

internal struct RawViewLod
{
    public uint Size;
    public uint MinTriangles;
    public uint Motion;
}

internal unsafe struct RawOccludedStyle
{
    public uint Size;
    public float Dash;
    public float Gap;
    public float Dim;
    public uint HasColour;
    public fixed float Colour[3];
}

/// <summary>How every "dashed" item's hidden lines and points look: a dash and a gap in points, the share of
/// coverage kept (above 0, at most 1), and optionally one colour (3 numbers in 0..1) for all of them.</summary>
public readonly record struct OccludedStyle(float Dash = 6f, float Gap = 4f, float Dim = 0.5f, float[]? Colour = null)
{
    /// <summary>The defaults (6, 4, 0.5, no colour): a parameterless <c>new OccludedStyle()</c> would otherwise be all zeros,
    /// because a struct's own parameterless constructor ignores the parameter defaults above.</summary>
    public OccludedStyle() : this(6f, 4f, 0.5f, null) { }
}

internal unsafe struct RawClipPlane
{
    public uint Size;
    public uint Cap;
    public fixed double Point[3];
    public fixed double Normal[3];
    public fixed float CapColour[3];
    public uint Hatch;
    public fixed float HatchColour[3];
    public float HatchAngle;
    public float HatchSpacing;
    public float HatchWidth;
    // 1.32: the cut's outline.
    public uint Outline;
    public fixed float OutlineColour[3];
    public float OutlineWidth;
    public uint Reserved;
    // 1.40: the cap's opacity (0 read as 1).
    public float CapAlpha;
    public uint Reserved140;
}

/// <summary>A clip plane as <see cref="View.ClipPlane(uint)"/> answers it (view ABI 1.31): what lies on the side
/// `Normal` (unit length) points to is hidden; `Cap` (3 numbers in 0..1, or null) fills the cut of every body and
/// `Hatch` (likewise, only with a cap) lines it at `HatchAngle` radians from the plane's first axis (π/4 by default), `HatchSpacing`
/// apart in model units (0: automatic, a fiftieth of the scene's size), `HatchWidth` points wide -- the defaults
/// where there is no hatch. 1.32: `Outline` (3 numbers in 0..1, or null) draws the cut as a line `OutlineWidth`
/// points wide (1 where there is no outline). 1.40: `CapAlpha` (0..1) the cap's opacity, below 1 a screen-door
/// translucent cap, the cut body's inside showing through it (1 for an opaque cap or none).</summary>
public readonly record struct ClipPlane(double[] Point, double[] Normal, float[]? Cap = null, float[]? Hatch = null,
    float HatchAngle = 0.785398163f /* 45 degrees */, float HatchSpacing = 0f, float HatchWidth = 1f, float[]? Outline = null, float OutlineWidth = 1f,
    float CapAlpha = 1f);

/// <summary>A viewport's camera in <see cref="View.SetCamera"/>'s words (view ABI 1.40): its eye and what it looks at
/// (3 numbers each, world) and its screen up (3 numbers, unit).</summary>
public sealed record CameraLook(double[] Eye, double[] Target, float[] Up);

/// <summary>How a clip set's planes combine (CADACLYSM_VIEW_CLIP_*, view ABI 1.32): Intersection (the default) draws
/// where every plane keeps, Cutaway hides only where every plane hides; Inherit is a viewport's: no set of its own,
/// the view-wide one.</summary>
public enum ClipMode : uint { Intersection = 0, Cutaway = 1, Inherit = 2 }

/// <summary>The colour every edge, curve or isocurve draws in (<see cref="View.EdgeColour()"/>,
/// <see cref="View.CurveColour()"/>, <see cref="View.IsocurveColour()"/>): <c>Colour</c> (3 numbers in
/// 0..1), or each part's own colour where <c>FromPart</c>.</summary>
public readonly record struct LineColour(float[] Colour, bool FromPart);

// CadaclysmViewAnimationBinding, 1.27: 16 bytes on a 64-bit target.
internal struct RawViewAnimationBinding
{
    public IntPtr Target;
    public uint Item;
    public uint Node;
}

internal unsafe struct RawViewSnap
{
    public uint Size;
    public uint Kind;
    public fixed double Point[3];
    public uint Item;
    public uint Node;
    public uint Face;
    public uint Edge;
    public fixed float Tangent[3];
    public fixed float Axis[3];
    public double Radius;
    public float DistancePx;
    public uint Clicks;
    public fixed byte Label[32];
    public uint Locked;
    public float LockedAngle;
    public uint GuideCount;
    public uint Pad0;
    public fixed double Guides[12];
}

/// <summary>CadaclysmViewEventSnap: the snap inside an input event, CadaclysmViewSnap as 1.22 laid it out
/// (88 bytes); the 1.30 fields are the event's own Snap* tail.</summary>
internal unsafe struct RawViewEventSnap
{
    public uint Size;
    public uint Kind;
    public fixed double Point[3];
    public uint Item;
    public uint Node;
    public uint Face;
    public uint Edge;
    public fixed float Tangent[3];
    public fixed float Axis[3];
    public double Radius;
    public float DistancePx;
    public uint Clicks;
}

/// <summary>CadaclysmViewRectHit (1.30): one thing in a rectangle, an array element with no size.</summary>
internal struct RawViewRectHit
{
    public uint Item;
    public uint Kind;
    public uint Index;
}

internal struct RawViewSnapSettings
{
    public uint Size;
    public uint Kinds;
    public float AperturePx;
    public uint Marker;
}

internal unsafe struct RawViewViewport
{
    public uint Size;
    public fixed uint Rect[4];
    public fixed float View[16];
    public fixed float Projection[16];
    public fixed float Eye[3];
    public uint Grid;
    public uint LayerMask;
}

internal struct RawViewEvent
{
    public uint Size;
    public uint Kind;
    public uint PointerId;
    public uint Pointer;
    public uint Button;
    public uint Shift;
    public float X;
    public float Y;
    public float WheelY;
    public IntPtr Key;
    public uint KeyDown;
    public double TimeMs;
    public uint Alt;
}

internal struct RawViewMesh
{
    public uint Size;
    public IntPtr Positions;
    public uint VertexCount;
    public IntPtr Normals;
    public IntPtr Indices;
    public uint IndexCount;
    public IntPtr Edges;
    public uint EdgeCount;
    public IntPtr Rgb;
    public IntPtr Colours;
}

/// <summary>CadaclysmViewDecal (1.40): 152 bytes on a 64-bit target, the C layout's padding
/// after Size and Repeat included.</summary>
internal unsafe struct RawViewDecal
{
    public uint Size;
    public IntPtr Image;
    public uint ImageLen;
    public uint Projection;
    public fixed double Centre[3];
    public fixed double Right[3];
    public fixed double Up[3];
    public double Width;
    public double Height;
    public double Depth;
    public uint Mode;
    public fixed float Repeat[2];
    public IntPtr Faces;
    public uint FaceCount;
}

internal unsafe struct RawViewImage
{
    public uint Size;
    public fixed float Corners[12];
    public IntPtr Rgba;
    public uint Width;
    public uint Height;
    public float Opacity;
    public uint FlipX;
    public uint FlipY;
}

internal unsafe struct RawViewText
{
    public uint Size;
    public IntPtr Text;
    public uint Mode;
    public fixed float At[3];
    public fixed float Right[3];
    public fixed float Up[3];
    public float Height;
    public fixed float Rgb[3];
    public uint Align;
    public fixed float Offset[2];
    public fixed float BoxRgba[4];
    public float BoxPadding;
    public uint OnTop;
    public uint Font;
    public int Order;
}

internal unsafe struct RawViewOverlay
{
    public uint Size;
    public uint Anchor;
    public IntPtr Beziers;
    public uint CurveCount;
    public int Order;
    public fixed float Offset[2];
    public uint HasFill;
    public fixed float FillRgba[4];
    public uint HasStroke;
    public fixed float StrokeRgba[4];
    public float StrokeWidth;
}

internal unsafe struct RawViewOverlayImage
{
    public uint Size;
    public uint Anchor;
    public IntPtr Rgba;
    public uint Width;
    public uint Height;
    public fixed float Offset[2];
    public fixed float Extent[2];
    public float Opacity;
    public int Order;
}

/// <summary>CadaclysmViewFeMesh (1.45): 88 bytes, `Displacements` at 72, `DeformScale` at 80, `Bands` at 84.</summary>
internal unsafe struct RawViewFeMesh
{
    public uint Size;
    public uint NodeCount;
    public IntPtr Nodes;
    public IntPtr Elements;
    public uint ElementCount;
    public uint ElementKind;
    public IntPtr ElementKinds;
    public IntPtr Values;
    public IntPtr ElementValues;
    public uint Ramp;
    public uint Edges;
    public fixed float Range[2];
    public IntPtr Displacements;
    public float DeformScale;
    public uint Bands;
}

/// <summary>CadaclysmViewFeVectors (1.45): 56 bytes, no padding.</summary>
internal unsafe struct RawViewFeVectors
{
    public uint Size;
    public uint PointCount;
    public IntPtr Points;
    public IntPtr Vectors;
    public uint Ramp;
    public uint HasRgb;
    public fixed float Rgb[3];
    public float Scale;
    public fixed float Range[2];
}

/// <summary>CadaclysmViewFePick (1.45): 28 bytes, no padding; `Size` set by the caller, never written.</summary>
internal unsafe struct RawViewFePick
{
    public uint Size;
    public uint Element;
    public uint Node;
    public fixed float NodePoint[3];
    public float Distance;
}

/// <summary>CadaclysmViewColourScale (1.45): 64 bytes, `Bands` at 56, 4 bytes tail padding.</summary>
internal unsafe struct RawViewColourScale
{
    public uint Size;
    public uint Ramp;
    public fixed float Range[2];
    public uint Anchor;
    public uint Labels;
    public fixed float Offset[2];
    public fixed float Bar[2];
    public float TextHeight;
    public int Order;
    public IntPtr Title;
    public uint Bands;
}

/// <summary>CadaclysmViewOrientation (1.45): 24 bytes, no padding; the view cube's or the axes' place and size.</summary>
internal unsafe struct RawViewOrientation
{
    public uint Size;
    public uint Anchor;
    public fixed float Offset[2];
    public float Side;
    public int Order;
}

internal unsafe struct RawViewProgram
{
    public uint Size;
    public uint ToolNumber;
    public uint ToolShape;
    public double ToolDiameter;
    public double ToolFluteLength;
    public double ToolAngle;
    public double ToolCornerRadius;
    public IntPtr Gcode;
}

internal unsafe struct RawViewMachining
{
    public uint Size;
    public uint ProgramCount;
    public IntPtr Programs;
    public fixed double StockMin[3];
    public fixed double StockMax[3];
    public IntPtr PartPositions;
    public IntPtr PartIndices;
    public uint PartVertexCount;
    public uint PartIndexCount;
    public double Cell;
    public double Tolerance;
    public double Skin;
    public double RapidRate;
    public uint SkinSet;
}

internal unsafe struct RawViewMachiningInfo
{
    public uint Size;
    public uint Moves;
    public uint Move;
    public uint Nx;
    public uint Ny;
    public float Cell;
    public fixed float Min[2];
    public double CycleTime;
}

// CadaclysmViewStats, 1.25: 40 bytes, padded explicitly, every field at its natural alignment.
internal struct RawViewStats
{
    public uint Size;
    public uint Pad0;
    public ulong FramesDrawn;
    public float LastFrameMs;
    public float LastGpuMs;
    public ulong Triangles;
    public uint DrawCalls;
    public uint Pad1;
}

// CadaclysmViewInputEvent, 1.26: 272 bytes, padded explicitly, every field at its natural alignment; 1.30 grew
// its tail to 424 (its snap frozen at the 1.22 88 bytes, so camera stays at 224).
internal unsafe struct RawViewInputEvent
{
    public uint Size;
    public uint Kind;
    public double TimeMs;
    public float X;
    public float Y;
    public float WheelY;
    public uint Button;
    public uint Modifiers;
    public uint Pointer;
    public uint PointerId;
    public uint Width;
    public uint Height;
    public uint Repeat;
    public uint Dropped;
    public uint Pad0;
    public fixed byte Key[32];
    public RawViewEventPick Pick;
    public RawViewEventSnap Snap;
    public RawViewCamera Camera;
    public int PickViewportLabel;
    public uint PickSegment;
    public float PickDistancePx;
    public fixed byte SnapLabel[32];
    public uint SnapLocked;
    public float SnapLockedAngle;
    public uint SnapGuideCount;
    public uint Pad1;
    public fixed double SnapGuides[12];
    public uint PickHasT;
    public uint Pad2;
    public double PickT;
}

// 1.10, bound only: nothing in this file fills one yet (C#'s viewport-camera API comes later).
#pragma warning disable CS0649
internal unsafe struct RawViewViewportCamera
{
    public uint Size;
    public uint Kind;
    public fixed uint Rect[4];
    public fixed float View[16];
    public fixed float Projection[16];
    public fixed float Eye[3];
    public fixed float Target[3];
    public float Distance;
    public float Yaw;
    public float Pitch;
    public uint Orthographic;
    public float Speed;
    public float Radius;
    public float Height;
    public fixed float AxisView[3];
    public fixed float AxisRight[3];
    public fixed float AxisUp[3];
}
#pragma warning restore CS0649

internal sealed class ViewHandle : CadaclysmHandle
{
    public ViewHandle() { }

    /// <summary>Tests: called just before the destroy.</summary>
    internal static Action? Destroying { get; set; }

    protected override bool ReleaseHandle()
    {
        Destroying?.Invoke();
        ViewNative.cadaclysm_view_destroy(handle);
        return true;
    }
}

/// <summary>Every call of `cadaclysm_view.h`, bound under the one name the resolver maps to the
/// chosen library.</summary>
internal static unsafe class ViewNative
{
    private const string Lib = "cadaclysm_view";

    static ViewNative()
    {
        Loader.View = ViewLibrary.Bind;
        Loader.Register();
    }

    [DllImport(Lib)] internal static extern uint cadaclysm_view_abi_version();
    [DllImport(Lib)] internal static extern IntPtr cadaclysm_view_last_error();
    [DllImport(Lib)] internal static extern IntPtr cadaclysm_view_name();
    // 1.5: colour text as three floats in 0..1; false, with the reason in last_error, for text that is no colour.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_parse_colour([MarshalAs(UnmanagedType.LPUTF8Str)] string text, float* rgb);
    [DllImport(Lib)] internal static extern ViewHandle cadaclysm_view_create(RawViewWindow* window, RawViewOptions* options);
    [DllImport(Lib)] internal static extern void cadaclysm_view_destroy(IntPtr view);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_pump(ViewHandle view, uint timeoutMs);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_run(ViewHandle view, RawViewCamera* camera, RawViewPick* pick);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_resize(ViewHandle view, uint width, uint height);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_needs_draw(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_draw(ViewHandle view);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show(ViewHandle view, SceneHandle scene);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_remove(ViewHandle view, uint item);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_clear(ViewHandle view);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_item_count(ViewHandle view);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_items(ViewHandle view, uint* output, uint capacity);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_grid_style(ViewHandle view, uint axes, double step, double extent, uint fit);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_surfaces(ViewHandle view, uint surfaces);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_surfaces(ViewHandle view);
    [DllImport(Lib)] internal static extern void cadaclysm_view_orbit(ViewHandle view, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_pan(ViewHandle view, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_zoom(ViewHandle view, float steps);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_frame(ViewHandle view, uint item);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_standard(ViewHandle view, uint which);
    [DllImport(Lib)] internal static extern void cadaclysm_view_set_orthographic(ViewHandle view, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_layer(ViewHandle view, uint layer, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_item_layer(ViewHandle view, uint item, uint layer);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_user_layer(ViewHandle view, uint layer, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] internal static extern void cadaclysm_view_set_background(ViewHandle view, float* rgb);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_lod(ViewHandle view, RawViewLod* lod);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_occluded_style(ViewHandle view, RawOccludedStyle* style);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_occluded_style(ViewHandle view, RawOccludedStyle* style);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_line_colour(ViewHandle view, uint layer, float* rgb, uint fromPart);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_line_colour(ViewHandle view, uint layer, float* rgb, uint* fromPart);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_wake_ms(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_node_visible(ViewHandle view, uint item, uint node, [MarshalAs(UnmanagedType.I1)] bool visible);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_node_color(ViewHandle view, uint item, uint node, float* rgba);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_node_highlight(ViewHandle view, uint item, uint node, float* rgba);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewports(ViewHandle view, RawViewViewport* viewports, uint count);
    [DllImport(Lib)] internal static extern void cadaclysm_view_request_pick(ViewHandle view, uint x, uint y);
    [DllImport(Lib)] internal static extern void cadaclysm_view_request_pick_in(ViewHandle view, uint viewport, uint x, uint y);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_pick_result(ViewHandle view, RawViewPick* output);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_snap(ViewHandle view, RawViewSnapSettings* settings);
    [DllImport(Lib)] internal static extern void cadaclysm_view_request_snap_in(ViewHandle view, uint viewport, uint x, uint y);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_snap_result(ViewHandle view, RawViewSnap* output);
    [DllImport(Lib)] internal static extern void cadaclysm_view_clear_snap(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_work_plane(ViewHandle view, double* origin, double* xAxis, double* normal, double step);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_clear_work_plane(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_frame_node(ViewHandle view, uint item, uint node);
    [DllImport(Lib)] internal static extern void cadaclysm_view_look(ViewHandle view, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_dolly(ViewHandle view, float ratio);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_input(ViewHandle view, RawViewEvent* ev);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_mesh(ViewHandle view, RawViewMesh* mesh);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_lines(ViewHandle view, float* segments, uint segmentCount, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_points(ViewHandle view, float* positions, uint pointCount, float* rgb, float sizePx);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_curves(ViewHandle view, float* beziers, uint curveCount, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_nurbs(ViewHandle view, uint* degrees, uint* counts, uint n, double* controls, double* knots, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_profiles(ViewHandle view, double* beziers, uint bezierCount, uint* segments, uint* profileBezierCounts, uint profileCount, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_image(ViewHandle view, RawViewImage* image);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_colour(ViewHandle view, uint item, float* rgb);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_xray(ViewHandle view, uint item, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_occluded(ViewHandle view, uint item, uint mode);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_line_style(ViewHandle view, uint item, float dashPt, float gapPt);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_point_style(ViewHandle view, uint item, uint shape, [MarshalAs(UnmanagedType.I1)] bool hollow);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_point_states(ViewHandle view, uint item, byte* states, nuint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_lines(ViewHandle view, uint item, float* segments, nuint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_curves(ViewHandle view, uint item, float* beziers, nuint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_points(ViewHandle view, uint item, float* positions, nuint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_mesh_positions(ViewHandle view, uint item, float* positions, float* normals, nuint count);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_glyphs(ViewHandle view, float* at, float* dir, nuint count, uint kind, float sizePt, float* colour);
    [DllImport(Lib)] internal static extern void cadaclysm_view_set_point_state_colours(ViewHandle view, float* hover, float* selected, float* first);
    // 1.30: picking and snapping.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_pick_aperture(ViewHandle view, float aperturePt);
    [DllImport(Lib)] internal static extern nuint cadaclysm_view_pick_rect(ViewHandle view, uint viewport, float x, float y, float w, float h,
        [MarshalAs(UnmanagedType.I1)] bool crossing, RawViewRectHit* out_, nuint capacity);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_snap_points(ViewHandle view, uint item, float* xyz, nuint count, byte* label);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_snap_base(ViewHandle view, float* xyz, float step);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_label(ViewHandle view, uint viewport, byte* text, float* colour);
    // 1.31: clip planes.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_clip_plane(ViewHandle view, uint slot, RawClipPlane* plane);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_clip_plane(ViewHandle view, uint slot, RawClipPlane* out_);
    // 1.32: clip sets.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_clip_mode(ViewHandle view, uint mode);
    [DllImport(Lib)]
    internal static extern uint cadaclysm_view_clip_mode(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_clip_plane(ViewHandle view, uint viewport, uint slot, RawClipPlane* plane);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_viewport_clip_plane(ViewHandle view, uint viewport, uint slot, RawClipPlane* out_);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_clip_mode(ViewHandle view, uint viewport, uint mode);
    [DllImport(Lib)]
    internal static extern uint cadaclysm_view_viewport_clip_mode(ViewHandle view, uint viewport);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_border(ViewHandle view, uint viewport, float* colour);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_on_top(ViewHandle view, uint item, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_item_line_colour(ViewHandle view, uint item, uint layer, float* rgb);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_finish(ViewHandle view, uint item, uint finish);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_face_colours(ViewHandle view, uint item, uint* faces, float* rgba, uint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_placement(ViewHandle view, uint item, double* matrix);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_node_transforms(ViewHandle view, uint item, double* transforms, uint count);
    // 1.7: the machining and the timeline.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_machining(ViewHandle view, RawViewMachining* machining);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_machining_seek(ViewHandle view, uint item, uint to);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_machining_colour_by(ViewHandle view, uint item, uint mode);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_machining_overlays(ViewHandle view, uint item, [MarshalAs(UnmanagedType.I1)] bool path, [MarshalAs(UnmanagedType.I1)] bool tool);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_machining_info(ViewHandle view, uint item, RawViewMachiningInfo* info);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_machining_heights(ViewHandle view, uint item, float* heights, nuint capacity);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_timeline_play(ViewHandle view, double speed);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_timeline_pause(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_timeline_seek(ViewHandle view, double seconds);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_timeline_set_loop(ViewHandle view, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] internal static extern double cadaclysm_view_timeline_time(ViewHandle view);
    [DllImport(Lib)] internal static extern double cadaclysm_view_timeline_duration(ViewHandle view);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_timeline_playing(ViewHandle view);
    [DllImport(Lib)] internal static extern nuint cadaclysm_view_timeline_status(ViewHandle view, byte* text, nuint capacity);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_solid(ViewHandle view, SolidHandle solid, double tolerance, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_solid_faces(ViewHandle view, SolidHandle solid, double tolerance, float* rgb, uint material, float opacity, uint* faces, uint faceCount);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_image(ViewHandle view, byte* rgba, nuint capacity);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_size(ViewHandle view, uint* width, uint* height);
    // 1.6: text.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_load_font(byte* bytes, nuint length);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_text(ViewHandle view, RawViewText* text);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_text(ViewHandle view, uint item, [MarshalAs(UnmanagedType.LPUTF8Str)] string text);
    // 1.24: overlays -- shapes, images and (show_text, SCREEN) text over the whole window.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_overlay(ViewHandle view, RawViewOverlay* shape);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_overlay_image(ViewHandle view, RawViewOverlayImage* image);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_move_overlay(ViewHandle view, uint item, uint anchor, float x, float y);
    // 1.25: frame statistics.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_stats(ViewHandle view, RawViewStats* stats);
    // 1.26: the own window's input events, one at a time; false with "no event" while none waits.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_next_event(ViewHandle view, RawViewInputEvent* output);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_close(ViewHandle view);
    // 1.27: animations on the timeline, per-item visibility, per-node ghosts.
    [DllImport(Lib)]
    internal static extern uint cadaclysm_view_play_animation(ViewHandle view, IntPtr animation, RawViewAnimationBinding* bindings, uint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_timeline_remove(ViewHandle view, uint track);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_item_visible(ViewHandle view, uint item, [MarshalAs(UnmanagedType.I1)] bool visible);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_node_ghosts(ViewHandle view, uint item, uint* nodes, uint count);
    // 1.8: the double-click opt-in, focus, the navigation mode.
    [DllImport(Lib)] internal static extern void cadaclysm_view_set_double_click_frames(ViewHandle view, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_focus(ViewHandle view, float* point);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_navigation(ViewHandle view);
    // 1.9: the lighting.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_lighting(ViewHandle view, uint lighting);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_lighting(ViewHandle view);
    // 1.33: textures.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_textures(ViewHandle view, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_textures(ViewHandle view);
    // 1.35: a read scene's PMI.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_pmi(ViewHandle view, uint item, float* rgb);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_hide_pmi(ViewHandle view, uint item);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_pmi_at(ViewHandle view, uint picked, uint segment, uint* scene);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_pmi_highlight(ViewHandle view, uint item, uint pmi, float* rgb);
    // 1.40: instanced items, looks and decals.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_instances(ViewHandle view, uint source, double* placements, uint count, float* rgb);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_instances(ViewHandle view, uint item, double* placements, uint count, float* rgb);
    [DllImport(Lib)] internal static extern long cadaclysm_view_instance_count(ViewHandle view, uint item);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_look(ViewHandle view, uint item, uint material, float opacity);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_decal(ViewHandle view, uint target, RawViewDecal* decal);
    // 1.41: compiled materials and averaged stills.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_material(ViewHandle view, uint item, [MarshalAs(UnmanagedType.LPUTF8Str)] string? wgsl, [MarshalAs(UnmanagedType.LPUTF8Str)] string? reflection, [MarshalAs(UnmanagedType.LPUTF8Str)] string? values);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_material_value(ViewHandle view, uint item, [MarshalAs(UnmanagedType.LPUTF8Str)] string name, float* value, uint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_material_texture(ViewHandle view, uint item, [MarshalAs(UnmanagedType.LPUTF8Str)] string name, byte* bytes, nuint len);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_samples(ViewHandle view, uint samples);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_samples(ViewHandle view);
    // 1.42: line widths.
    // 1.43: an XR host's frame -- create_on_native, draw_into_native and the rest (C only for now).
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_line_width(ViewHandle view, uint item, float width);
    // 1.44: a world point's pixel.
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_project_in(ViewHandle view, uint viewport, double* point, double* pixelOut);
    // 1.45: finite-element meshes, the ramps and the colour scale.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_fe_mesh(ViewHandle view, RawViewFeMesh* mesh, float* rangeOut);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_fe_vectors(ViewHandle view, RawViewFeVectors* vectors, float* rangeOut);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_fe_pick(ViewHandle view, uint item, float* point, RawViewFePick* pick);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_ramp_colour(uint ramp, float min, float max, float value, float* rgb);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_colour_scale(ViewHandle view, RawViewColourScale* scale);
    // 1.45: the view cube and the axes.
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_view_cube(ViewHandle view, RawViewOrientation* spec);
    [DllImport(Lib)] internal static extern uint cadaclysm_view_show_trihedron(ViewHandle view, RawViewOrientation* spec);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)] internal static extern bool cadaclysm_view_aim_cube_face(ViewHandle view, uint face);
    // 1.10: the viewport cameras (bound; C#'s own API for them comes later).
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_viewport_camera(ViewHandle view, uint viewport, RawViewViewportCamera* camera);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_camera(ViewHandle view, uint viewport, RawViewViewportCamera* camera);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_viewport_rects(ViewHandle view, uint* rects, uint count);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_aim(ViewHandle view, uint viewport, float* direction, float* up);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_look_at(ViewHandle view, uint viewport, double* eye, double* target, float* up);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_looking_at(ViewHandle view, uint viewport, double* eyeOut, double* targetOut, float* upOut);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_pivot(ViewHandle view, uint viewport, float* point);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_set_tap(ViewHandle view, float px, double ms);
    [DllImport(Lib)] internal static extern void cadaclysm_view_orbit_in(ViewHandle view, uint viewport, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_pan_in(ViewHandle view, uint viewport, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_zoom_in(ViewHandle view, uint viewport, float steps);
    [DllImport(Lib)] internal static extern void cadaclysm_view_look_in(ViewHandle view, uint viewport, float dx, float dy);
    [DllImport(Lib)] internal static extern void cadaclysm_view_dolly_in(ViewHandle view, uint viewport, float ratio);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_frame_in(ViewHandle view, uint viewport, uint item);
    [DllImport(Lib)] [return: MarshalAs(UnmanagedType.I1)]
    internal static extern bool cadaclysm_view_standard_in(ViewHandle view, uint viewport, uint which);

    internal static string LastError() => Marshal.PtrToStringUTF8(cadaclysm_view_last_error()) ?? "";

    /// <summary>A colour's text as r, g, b in 0..1 -- `"#rgb"`, `"#rrggbb"` (the `#` optional) or one of
    /// the 148 CSS colour names, any case -- read by the view library's own `cadaclysm_view_parse_colour`
    /// (Python's `_colour`), so every wrapper takes the same forms; null stays null. A ViewException with
    /// the library's message for text that is no colour.</summary>
    internal static float[]? Colour(string? text)
    {
        if (text is null) return null;
        var rgb = new float[3];
        fixed (float* c = rgb) if (cadaclysm_view_parse_colour(text, c)) return rgb;
        var why = LastError();
        throw new ViewException(why.Length == 0 ? $"colour '{text}'" : why);
    }

    /// <summary>Colour text as four floats, alpha 1 (text carries none); null stays null.</summary>
    internal static float[]? Rgba(string? text) => Colour(text) is { } c ? new[] { c[0], c[1], c[2], 1f } : null;

    /// <summary>The text, or a ViewException for one holding a NUL (the C string would end there).</summary>
    internal static string TextOf(string text) => text is null ? throw new ViewException("text: a string, not null") : text.Contains('\0')
        ? throw new ViewException($"text \"{text}\": a NUL character cannot be shown (the C string ends there)")
        : text;

    /// <summary>A compiled material's values as cadaclysm_view_set_material reads them (view ABI 1.41): a JSON
    /// object of uniform names to arrays of numbers, in name order; null for none. A value not finite (JSON has no
    /// NaN) is refused before the call.</summary>
    internal static string? MaterialValuesJson(IReadOnlyDictionary<string, float[]>? values)
    {
        if (values is null || values.Count == 0) return null;
        var out_ = new System.Text.StringBuilder("{");
        bool first = true;
        foreach (var name in values.Keys.OrderBy(k => k, StringComparer.Ordinal))
        {
            if (!first) out_.Append(',');
            first = false;
            out_.Append('"');
            foreach (char c in name)
            {
                if (c == '"' || c == '\\') out_.Append('\\').Append(c);
                else if (c < 0x20) out_.Append("\\u").Append(((int)c).ToString("x4", System.Globalization.CultureInfo.InvariantCulture));
                else out_.Append(c);
            }
            out_.Append("\":[");
            var numbers = values[name] ?? Array.Empty<float>();
            for (int i = 0; i < numbers.Length; i++)
            {
                if (!float.IsFinite(numbers[i])) throw new ViewException($"material value '{name}': not a finite number");
                if (i > 0) out_.Append(',');
                out_.Append(numbers[i].ToString("R", System.Globalization.CultureInfo.InvariantCulture));
            }
            out_.Append(']');
        }
        return out_.Append('}').ToString();
    }

    /// <summary>A material string as the C call takes it: a NUL inside is refused.</summary>
    internal static string MaterialText(string text, string what) => text.Contains('\0')
        ? throw new ViewException($"{what}: a NUL character cannot be passed (the C string ends there)")
        : text;

    /// <summary>The library's own reason, bare; Python's fallback when it gave none.</summary>
    internal static ViewException Failure()
    {
        var why = LastError();
        return new ViewException(why.Length == 0 ? "the view library failed" : why);
    }
}

/// <summary>Which view library draws: the terminal, the wgpu window library, or a path. By default the wgpu
/// window library on Windows where it is found, else the terminal; elsewhere the terminal, else the wgpu one.
/// The runtime binds a `DllImport` name once per process, so the choice is fixed at the first
/// view (asking <see cref="Name"/> or <see cref="Kind"/> fixes nothing): after that a `Use*` naming
/// another library is refused.</summary>
public static unsafe class ViewLibrary
{
    private static readonly object Gate = new();
    private static IntPtr _handle;
    private static string? _path;
    private static string _name = "";
    private static bool _bound;

    private static string FileName(string b) =>
        OperatingSystem.IsWindows() ? $"{b}.dll" : OperatingSystem.IsMacOS() ? $"lib{b}.dylib" : $"lib{b}.so";

    /// <summary>The variable (a file or a directory), beside this assembly, then lib/ and target/{release,debug} above it.</summary>
    internal static string Find(string b, string variable) =>
        Find(b, variable, Environment.GetEnvironmentVariable(variable), System.IO.Path.GetDirectoryName(typeof(ViewLibrary).Assembly.Location));

    /// <summary>Find with the variable's value and this assembly's folder given (tests).</summary>
    internal static string Find(string b, string variable, string? env, string? here)
    {
        var name = FileName(b);
        var terminal = b.EndsWith("_terminal");
        if (!string.IsNullOrEmpty(env))
        {
            var directory = Directory.Exists(env);
            var c = directory ? System.IO.Path.Combine(env, name) : env;
            if (File.Exists(c)) return c;
            // Python's words: the terminal's variable also says which file a directory lacks.
            throw new ViewException($"{variable}={env} names nothing that exists"
                + (terminal && directory ? $" (no {name} in that directory)" : ""));
        }
        var searched = SearchOrder(here, name);
        foreach (var c in searched) if (File.Exists(c)) return c;
        var where = string.Join(", ", searched);
        throw new ViewException(terminal
            ? $"no view library: the terminal library was not found (searched: {where}) "
                + "-- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, or set CADACLYSM_VIEW"
            : $"no view library: {name} was not found (searched: {where}) "
                + $"-- reinstall cadaclysm, set {variable} to it, or ViewLibrary.UseTerminal()") { Searched = where };
    }

    /// <summary>The default library's path, when nothing was chosen and CADACLYSM_VIEW is unset: on Windows
    /// the GPU window library where it is found, else the terminal; elsewhere the
    /// terminal, else the GPU window library. Only a library the search did not find falls back:
    /// CADACLYSM_VIEW_LIBRARY or CADACLYSM_TERMINAL_LIBRARY naming nothing is its own error. `windows` and
    /// `find` ("terminal" or "wgpu" to its path) stand in for the platform and Find (tests).</summary>
    internal static string FindDefault(bool windows, Func<string, string> find)
    {
        var searched = new List<string>();
        foreach (var which in windows ? new[] { "wgpu", "terminal" } : new[] { "terminal", "wgpu" })
        {
            try { return find(which); }
            catch (ViewException e) when (e.Searched is not null) { searched.Add(e.Searched); }
        }
        throw new ViewException($"no view library: neither {FileName("cadaclysm" + "_view")} nor the terminal library was found "
            + $"(searched: {string.Join("; ", searched)}) -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY or "
            + "CADACLYSM_TERMINAL_LIBRARY to a library, or set CADACLYSM_VIEW");
    }

    private static string FindDefault() => FindDefault(OperatingSystem.IsWindows(), which => which == "wgpu"
        ? Find("cadaclysm" + "_view", "CADACLYSM_VIEW_LIBRARY") : Find("cadaclysm" + "_terminal", "CADACLYSM_TERMINAL_LIBRARY"));

    /// <summary>Where a library named `name` is looked for from `here`: beside it, then where the NuGet package
    /// puts it (Loader.PackageDirectories), then every ancestor's lib/, and only then every ancestor's
    /// target/release and target/debug (Node's, Java's and Lua's order).</summary>
    internal static List<string> SearchOrder(string? here, string name)
    {
        var searched = new List<string>();
        if (string.IsNullOrEmpty(here)) return searched;
        searched.Add(System.IO.Path.Combine(here, name));
        searched.AddRange(Loader.PackageDirectories(here).Select(d => System.IO.Path.Combine(d, name)));
        var ancestors = new List<string>();
        for (var dir = here; !string.IsNullOrEmpty(dir); dir = System.IO.Path.GetDirectoryName(dir)) ancestors.Add(dir);
        foreach (var dir in ancestors) searched.Add(System.IO.Path.Combine(dir, "lib", name));
        foreach (var dir in ancestors)
        {
            searched.Add(System.IO.Path.Combine(dir, "target", "release", name));
            searched.Add(System.IO.Path.Combine(dir, "target", "debug", name));
        }
        return searched;
    }

    /// <summary>Draw with the terminal library (the default off Windows). Before the first view only.</summary>
    public static string UseTerminal() => Use(Find("cadaclysm" + "_terminal", "CADACLYSM_TERMINAL_LIBRARY"));

    /// <summary>Draw with the GPU window library, cadaclysm_view. Before the first view only.</summary>
    public static string UseWgpu() => Use(Find("cadaclysm" + "_view", "CADACLYSM_VIEW_LIBRARY"));

    /// <summary>A TTF/OTF font for every view of the bound library; its id for TextOptions.Font (0 is the bundled Liberation Sans).
    /// Choose the library first (UseWgpu/UseTerminal/Use): a font id belongs to the library that loaded it. LoadFont
    /// binds the library, as the first view does, so a UseWgpu or UseTerminal naming another library afterwards is refused.</summary>
    public static uint LoadFont(byte[] bytes)
    {
        if (bytes is null) throw new ViewException("LoadFont: font bytes, not null");
        Bind();
        fixed (byte* b = bytes)
        {
            uint id = ViewNative.cadaclysm_view_load_font(b, (nuint)bytes.Length);
            return id != 0 ? id : throw ViewNative.Failure();
        }
    }

    /// <summary><see cref="LoadFont(byte[])"/> from a file; a path that cannot be read is a ViewException naming it.</summary>
    public static uint LoadFont(string path)
    {
        if (path is null) throw new ViewException("LoadFont: a font path, not null");
        byte[] bytes;
        try { bytes = File.ReadAllBytes(path); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException or System.Security.SecurityException)
        {
            throw new ViewException($"{path}: the font could not be read: {e.Message}");
        }
        return LoadFont(bytes);
    }

    /// <summary>Why the library at `path`, answering `version` from cadaclysm_view_abi_version, is
    /// refused -- null when this wrapper takes it (1.45 or a later 1.x).</summary>
    internal const uint AbiMinor = 45;

    internal static string? AbiRefusal(string path, uint version)
    {
        uint major = version >> 16, minor = version & 0xFFFF;
        // 1.6: text -- show_text, set_text, load_font and the text layer. 1.7: the machining and
        // timeline calls (bound: ShowMachining, Machining, the transport). 1.8: the pick's clicks and point,
        // set_double_click_frames, focus, navigation. 1.9: set_lighting and lighting. 1.10: the
        // viewport cameras (bound; C#'s own API for them comes later). 1.11: show_points. 1.13: set_occluded.
        // 1.18: set_finish. 1.20: set_occluded_style and occluded_style. 1.21: show_solid_faces.
        // 1.22: snapping -- set_snap, request_snap_in, snap_result, clear_snap, set_work_plane, clear_work_plane.
        // 1.23: set_line_colour, line_colour and set_item_line_colour. 1.24: overlays -- show_overlay,
        // show_overlay_image, move_overlay, screen text, the pick's overlay flag. 1.25: stats. 1.26: next_event and close.
        // 1.27: play_animation, timeline_remove, set_item_visible, set_node_ghosts and the timeline event.
        // 1.28: the drafting styles and the pick's viewport label.
        // 1.29: live geometry (set_lines, set_curves, set_points, set_mesh_positions) and show_glyphs.
        // 1.30: picking and snapping -- set_pick_aperture, pick_rect, set_snap_points, set_snap_base, the pick's
        // segment, the snap's label, lock and guides, and the input event's tail.
        // 1.31: set_clip_plane and clip_plane.
        // 1.32: the clip plane's outline, set_clip_mode, clip_mode and viewports' own clip sets.
        // 1.33: set_textures and textures.
        // 1.34: image_of (C only for now).
        // 1.35: a read scene's PMI -- show_pmi, hide_pmi, pmi_at and set_pmi_highlight.
        // 1.36: show_nurbs and show_profiles, picks with t (ShowNurbs, pickable ShowProfiles, Pick.T).
        // 1.37: item_count, items and set_grid_style (ItemCount, Items, SetGrid).
        // 1.38: no call (a camera animation). 1.39: the Android and UIKit window kinds.
        // 1.40: show_instances, set_instances, instance_count, set_look and show_decal (ShowInstances,
        // Item.SetInstances, Item.InstanceCount, Item.SetLook, ShowMesh's material and opacity, ShowDecal).
        // 1.41: set_material, set_material_value, set_material_texture, set_samples and samples (Item.SetMaterial,
        // Item.SetMaterialValue, Item.SetMaterialTexture, View.Samples).
        // 1.42: set_line_width. 1.43: the XR host's frame (C only for now). 1.44: project_in, the mesh's colours and clear.
        // 1.45: show_fe_mesh, ramp_colour, show_colour_scale and show_fe_vectors (ShowFeMesh, FeMesh.Range, View.RampColour,
        // ShowColourScale, ShowFeVectors); fe_pick (FeMesh.Pick); show_view_cube, show_trihedron and aim_cube_face
        // (ShowViewCube, ShowTrihedron, AimCubeFace).
        return major != 1 || minor < AbiMinor ? $"{path}: view ABI {major}.{minor}, this wrapper needs 1.{AbiMinor} or a later 1.x" : null;
    }

    private static bool SamePath(string a, string? b) =>
        string.Equals(a, b, OperatingSystem.IsWindows() || OperatingSystem.IsMacOS() ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal);

    /// <summary>Draw with the library at `path`; answers its name. Before the first view only: the
    /// runtime binds the library once, so a different one is refused afterwards.</summary>
    public static string Use(string path)
    {
        lock (Gate)
        {
            var full = System.IO.Path.GetFullPath(path);
            if (_bound)
            {
                if (SamePath(full, _path)) return _name;
                throw new ViewException($"the view library is already bound ({_name}); choose it before the first view or LoadFont");
            }
            if (!NativeLibrary.TryLoad(full, out var h)) throw new ViewException($"{full}: could not load the view library");
            if (!NativeLibrary.TryGetExport(h, "cadaclysm_view_abi_version", out var abi)
                || !NativeLibrary.TryGetExport(h, "cadaclysm_view_name", out var nameFn))
            {
                NativeLibrary.Free(h);
                throw new ViewException($"{full}: not a view library (no cadaclysm_view_abi_version or cadaclysm_view_name)");
            }
            var refusal = AbiRefusal(full, ((delegate* unmanaged<uint>)abi)());
            if (refusal is not null)
            {
                NativeLibrary.Free(h);
                throw new ViewException(refusal);
            }
            var name = Marshal.PtrToStringUTF8(((delegate* unmanaged<IntPtr>)nameFn)()) ?? "";
            if (_handle != IntPtr.Zero) NativeLibrary.Free(_handle);   // a choice made and changed before any view
            (_handle, _path, _name) = (h, full, name);
            return _name;
        }
    }

    /// <summary>The library's name, choosing the default (`CADACLYSM_VIEW`, else on Windows the GPU window where
    /// found, else the terminal; elsewhere the terminal, else the GPU window) if none was.
    /// Asking binds nothing: another library may still be chosen until the first view.</summary>
    public static string Name { get { Choose(); return _name; } }

    /// <summary>"wgpu" (cadaclysm_view), "terminal" (cadaclysm_terminal), or "other" -- Python's Library.kind.</summary>
    public static string Kind => Name.StartsWith("cadaclysm-view ", StringComparison.Ordinal) ? "wgpu"
        : Name.StartsWith("cadaclysm-terminal ", StringComparison.Ordinal) ? "terminal" : "other";

    /// <summary>The handle the resolver gives `cadaclysm_view`; from here the choice is fixed.</summary>
    internal static IntPtr Bind()
    {
        lock (Gate)
        {
            Choose();
            _bound = true;
            return _handle;
        }
    }

    /// <summary>Loads the default library (`CADACLYSM_VIEW`, else <see cref="FindDefault()"/>'s) when none was chosen; binds nothing.</summary>
    private static void Choose()
    {
        lock (Gate)
        {
            if (_handle != IntPtr.Zero) return;
            var chosen = Environment.GetEnvironmentVariable("CADACLYSM_VIEW");
            if (chosen == "wgpu") UseWgpu();
            else if (chosen == "terminal") UseTerminal();
            else if (string.IsNullOrEmpty(chosen)) Use(FindDefault());
            else Use(chosen);
        }
    }

    /// <summary>Handles every open window's events of this thread, draws what is owed, waits at most
    /// `timeoutMs` (on the first window), and answers how many windows are still open -- for a
    /// program's own loop. With no window of this thread's own it just waits, so a loop around it
    /// does not spin. Every window's state is taken before a refusal is thrown.</summary>
    public static int Pump(uint timeoutMs = 0) => View.PumpAll(timeoutMs);
}

public sealed record ViewOptions(string? Title = null, uint Width = 0, uint Height = 0, string Surfaces = "exact", string Up = "z", uint Backend = 0);

/// <summary>A colour, from text or numbers, wherever the options take one: text -- `"#rgb"`,
/// `"#rrggbb"` (the `#` optional) or one of the 148 CSS colour names, any case, read by the view
/// library's own `cadaclysm_view_parse_colour`, so every wrapper takes the same forms -- or three or
/// four numbers in 0..1 (alpha 1 where three). `"none"` (any case) is <see cref="None"/>: no colour,
/// where a call takes none. A string or a float[] converts to it implicitly, so
/// <c>new OverlayStyle { Fill = "none", Stroke = "white" }</c> and <c>Stroke = new[] { 1f, .5f, 0f }</c>
/// both compile. The text is read when the colour is used: a wrong one is refused by the call that
/// takes it, in the library's words. <c>default(Colour)</c>, and a null string or array converted,
/// is no colour given: the call's own default.</summary>
public readonly struct Colour : IEquatable<Colour>
{
    private readonly string? text;
    private readonly float[]? values;
    private readonly bool none;

    private Colour(string? text, float[]? values, bool none)
    {
        this.text = text;
        this.values = values;
        this.none = none;
    }

    /// <summary>No colour: what the text "none" converts to.</summary>
    public static Colour None => new(null, null, true);

    /// <summary>Whether it is <see cref="None"/>.</summary>
    public bool IsNone => none;

    /// <summary>The text it was made from; null where it was made from numbers, or is None.</summary>
    public string? Text => text;

    /// <summary>A copy of the numbers it was made from; null where it was made from text, or is None.</summary>
    public float[]? Values => values?.ToArray();

    /// <summary>Colour text; "none" (any case, spaces around) is <see cref="None"/>.</summary>
    public static implicit operator Colour(string? text) =>
        text is not null && text.Trim().Equals("none", StringComparison.OrdinalIgnoreCase) ? None : new(text, null, false);

    /// <summary>Three or four numbers in 0..1, copied.</summary>
    public static implicit operator Colour(float[]? values) => new(null, values?.ToArray(), false);

    /// <summary>Neither text, numbers nor None: <c>default(Colour)</c>.</summary>
    internal bool IsDefault => !none && text is null && values is null;

    /// <summary>Given, and not default: a value the call reads.</summary>
    internal static bool Given(Colour? c) => c is { IsDefault: false };

    /// <summary>Four floats (alpha 1 where text or three numbers); null for None or default.</summary>
    internal float[]? Rgba(string what) =>
        none ? null : text is not null ? ViewNative.Rgba(text) : View.Rgba(values, what);

    /// <summary>Three floats; None is refused (`what` takes a colour), default is null.</summary>
    internal float[]? Rgb(string what) =>
        none ? throw new ViewException($"{what}: a colour, not none")
            : text is not null ? ViewNative.Colour(text) : View.Exact(values, 3, what);

    /// <summary>"none", the text as given, or the numbers as `[r, g, b]` / `[r, g, b, a]`; empty for default.</summary>
    public override string ToString() =>
        none ? "none" : text ?? (values is null ? "" : "[" + string.Join(", ", values.Select(v => v.ToString(System.Globalization.CultureInfo.InvariantCulture))) + "]");

    public bool Equals(Colour other) =>
        none == other.none && string.Equals(text, other.text, StringComparison.Ordinal)
        && (values is null ? other.values is null : other.values is not null && values.SequenceEqual(other.values));

    public override bool Equals(object? obj) => obj is Colour c && Equals(c);

    public override int GetHashCode()
    {
        var h = new HashCode();
        h.Add(none);
        h.Add(text, StringComparer.Ordinal);
        if (values is not null) foreach (var v in values) h.Add(v);
        return h.ToHashCode();
    }

    public static bool operator ==(Colour a, Colour b) => a.Equals(b);
    public static bool operator !=(Colour a, Colour b) => !a.Equals(b);
}

/// <summary>What Show() and View() on a Solid, Scene, Node or Pose take. `Up` null is the scene's own
/// up axis ("z" for a solid); `Tolerance` null is 0.05 for a solid and refused for a document, which
/// is drawn at the tolerance it was read with. The colour, `Rgb`, is a <see cref="Colour"/>: three
/// numbers in 0..1 or text (`"#rgb"`, `"#rrggbb"` or a CSS colour name, read by the view library);
/// unset or "none", the solid's own paint. `RgbText` is the old text form, kept for one release: it
/// wins over `Rgb` when both are given.</summary>
public sealed record ShowOptions(string View = "iso", double? Azimuth = null, double? Elevation = null, double? Zoom = null, string? Up = null,
    bool Edges = true, uint Width = 0, uint Height = 0, string? Title = null, double? Tolerance = null, Colour? Rgb = null,
    [property: Obsolete("use Rgb with a string")] string? RgbText = null);

/// <summary>An image laid on an item's faces by <see cref="View.ShowDecal(Item, byte[], DecalOptions)"/> (view ABI
/// 1.40), in the item's own coordinates (before its placement). <see cref="Projection"/> "planar" -- straight along
/// Right x Up onto the faces looking towards it; <see cref="Centre"/> the image's centre, <see cref="Right"/> its x,
/// <see cref="Up"/> its y (made square to Right) -- or "cylindrical": wrapped round the axis through Centre,
/// <see cref="Axis"/> (Right) the axis, the image's y along it, and <see cref="Towards"/> (Up) from the axis towards
/// the image's centre. <see cref="Width"/> and <see cref="Height"/> in model units (cylindrical: the width is the arc
/// length at the surface); a planar <see cref="Depth"/> keeps it to the surface within Depth / 2 of its plane (0:
/// any). <see cref="Mode"/> "overlay" (printed over the faces, by its alpha) or "replace" (in place of the triangles it
/// covers, the image repeating, a texel under half alpha a hole). <see cref="Repeat"/>: how often the image repeats
/// across and up. <see cref="Faces"/>: the face numbers (as a pick answers) that take it; null, every face.</summary>
public sealed class DecalOptions
{
    public string Projection { get; init; } = "planar";
    public double[] Centre { get; init; } = new double[3];
    public double[]? Right { get; init; }
    public double[]? Up { get; init; }
    /// <summary>Cylindrical: the axis -- another name for <see cref="Right"/>.</summary>
    public double[]? Axis { get => Right; init => Right = value; }
    /// <summary>Cylindrical: from the axis towards the image's centre -- another name for <see cref="Up"/>.</summary>
    public double[]? Towards { get => Up; init => Up = value; }
    public double Width { get; init; }
    public double Height { get; init; }
    public double Depth { get; init; }
    public string Mode { get; init; } = "overlay";
    public float[] Repeat { get; init; } = { 1f, 1f };
    public uint[]? Faces { get; init; }
}

/// <summary>ShowFeMesh's options (view ABI 1.45): `Kinds` one kind an element for a mesh of mixed kinds (null: every
/// element the call's kind); `Values` one a node (the colour smooth between nodes) or `ElementValues` one an element (each
/// element flat), not both -- neither, the default colour; NaN draws grey. `Ramp` "rainbow", "viridis", "grey" or
/// "cool-warm"; `Range` the values at the ramp's start and end, the smaller first (null: the values' own); `Edges` each
/// outer face's own edges drawn. `Displacements` three floats a node (null: none): the mesh drawn deformed (OCCT's
/// MeshVS_DeformedDataSource), each node moved by its displacement times `DeformScale` (0: the largest displacement a
/// tenth of the nodes' bounding box diagonal; not negative). `Bands` (0: smooth; up to 256): banded contours, the range
/// cut into that many even bands, each face split where a band ends and each piece flat in its band's middle colour.</summary>
public sealed class FeMeshOptions
{
    public string[]? Kinds { get; init; }
    public float[]? Values { get; init; }
    public float[]? ElementValues { get; init; }
    public string Ramp { get; init; } = "rainbow";
    public float[]? Range { get; init; }
    public bool Edges { get; init; }
    public float[]? Displacements { get; init; }
    public float DeformScale { get; init; }
    public uint Bands { get; init; }
}

/// <summary>ShowFeVectors' options (view ABI 1.45): `Ramp` "rainbow", "viridis", "grey" or "cool-warm" over `Range`, the
/// magnitudes at the ramp's start and end, the smaller first (null: the magnitudes' own) -- or every arrow in `Colour`
/// (three numbers in 0..1) or `ColourName` ("#rgb", "#rrggbb" or a CSS colour name), not both; `Scale` model units an
/// arrow is long a unit of magnitude (0: the longest arrow a tenth of the points' bounding box diagonal).</summary>
public sealed class FeVectorsOptions
{
    public string Ramp { get; init; } = "rainbow";
    public float[]? Colour { get; init; }
    public string? ColourName { get; init; }
    public float Scale { get; init; }
    public float[]? Range { get; init; }
}

/// <summary>ShowColourScale's options (view ABI 1.45): the ramp, a title over the bar (null: none), `Labels` values beside
/// it (2 to 64; 0: 5, or a value at each step's end with `Bands`), the bar's width and height and the text's height in
/// pixels, the overlay order; `Bands` the bar drawn in that many even steps (up to 256), as a banded ShowFeMesh's (0:
/// smooth).</summary>
public sealed class ColourScaleOptions
{
    public string Ramp { get; init; } = "rainbow";
    public string? Title { get; init; }
    public uint Labels { get; init; }
    public float[] Bar { get; init; } = { 18f, 200f };
    public float TextSize { get; init; } = 12f;
    public int Order { get; init; }
    public uint Bands { get; init; }
}

/// <summary>ShowText's options: a white 12 px label, bottom-left on its anchor, by default.</summary>
public sealed class TextOptions
{
    /// <summary>"label" (pixels, facing the camera) or "world" (model units, in the plane of Right and Up).</summary>
    public string Mode { get; init; } = "label";
    public float Size { get; init; } = 12f;
    /// <summary>The glyphs' colour as text: the old form, kept for one release; it wins over Colour when both are set.</summary>
    [Obsolete("use Colour with a string")]
    public string? ColourText { get; init; }
    /// <summary>The glyphs' colour (a <see cref="global::Cadaclysm.Views.Colour"/>: text or three numbers); white where unset.</summary>
    public Colour? Colour { get; init; }
    public string Align { get; init; } = "bottom-left";
    public float[]? Offset { get; init; }
    /// <summary>The label's background box as text: the old form, kept for one release; it wins over Box when both are set.</summary>
    [Obsolete("use Box with a string")]
    public string? BoxText { get; init; }
    /// <summary>The label's background box (a <see cref="global::Cadaclysm.Views.Colour"/>: text, alpha 1, or 3 or 4 numbers); none where unset or "none".</summary>
    public Colour? Box { get; init; }
    public float Padding { get; init; } = 4f;
    public bool OnTop { get; init; }
    public uint Font { get; init; }
    public float[]? Right { get; init; }
    public float[]? Up { get; init; }
}

/// <summary>A host's window: kind 1 win32, 2 xlib, 3 xcb, 4 wayland, 5 appkit.</summary>
public sealed record ViewWindow(uint Kind, IntPtr Window, ulong WindowId, IntPtr Display, uint Width, uint Height);

/// <summary>Type: pointer_down, pointer_move, pointer_up, pointer_cancel, wheel or key (Python's names); TimeMs 0 means now.</summary>
public sealed record ViewEvent(string Type, float X = 0, float Y = 0, uint Button = 0, bool Shift = false, uint PointerId = 0,
    string Pointer = "mouse", float WheelY = 0, string? Key = null, bool KeyDown = true, double TimeMs = 0);

/// <summary>Rect is x, y, w, h in physical pixels, the matrices column-major; Grid: none, top, front or right;
/// LayerMask: the user layers drawn here, bit n for layer n (<see cref="Item.SetUserLayer"/>), every one by default.</summary>
public sealed record Viewport(uint[] Rect, float[] View, float[] Projection, float[] Eye, string Grid = "none", uint LayerMask = 0xFFFFFFFFu);

/// <summary>A CAM tool: Shape is flat, ball, drill, vbit or bullnose; the flute length, a V-bit's included angle (radians, in (0, π)) and a bull-nose's corner radius are 0 where they mean nothing.</summary>
public sealed record MachiningTool(uint Number, string Shape, double Diameter, double FluteLength = 0, double Angle = 0, double CornerRadius = 0);

/// <summary>One program of a job: the tool that runs it and its G-code.</summary>
public sealed record MachiningProgram(MachiningTool Tool, string Gcode);

/// <summary>The finished part, for colouring by deviation: x y z floats a vertex, three indices a triangle.</summary>
public sealed record MachiningPart(float[] Positions, uint[] Indices);

/// <summary>The library's own default for any null. Skin, once given, is used even at 0.</summary>
public sealed record MachiningOptions(double? Cell = null, double? Tolerance = null, double? Skin = null, double? RapidRate = null);

/// <summary>Machining.Info(): the move the timeline is at of the job's moves, the height grid and the cycle time in seconds.</summary>
/// <summary>What a view has drawn (view ABI 1.25, View.Stats): the frames drawn so far -- each frame
/// drawn to the window, and each Image() rendered; a pump or draw that owes nothing adds none -- and
/// the last frame's CPU time, GPU time (-1 = unknown: no timestamps on the device, the terminal),
/// triangles and draw calls.</summary>
public sealed record ViewStats(ulong FramesDrawn, float LastFrameMs, float LastGpuMs, ulong Triangles, uint DrawCalls);

public sealed record MachiningInfo(uint Moves, uint Move, uint Nx, uint Ny, float Cell, float[] Min, double CycleTime);

/// <summary><see cref="FeMesh.Pick"/> (view ABI 1.45): the element whose drawn faces lie nearest the point, that
/// element's node nearest it (both numbered as given), the node where it is drawn (deformed and placed as the item is),
/// and the distance to the faces.</summary>
public sealed record FePick(uint Element, uint Node, float[] NodePoint, float Distance);

/// <summary>A CAM job shown in a View (View.ShowMachining): the stock is this item; the view's timeline plays it.</summary>
public sealed unsafe class Machining : Item
{
    internal Machining(View view, uint id) : base(view, id, null) { }

    private static readonly string[] Modes = { "height", "tool", "deviation" };

    /// <summary>Jump the timeline to the end of move `move` (0: the untouched stock).</summary>
    public void SeekMove(uint move) =>
        Ok(ViewNative.cadaclysm_view_machining_seek(View.Live("cadaclysm_view_machining_seek"), Id, move));

    /// <summary>"height", "tool" or "deviation" (needs the part given to ShowMachining).</summary>
    public void SetColourBy(string mode)
    {
        var m = mode is null ? -1 : Array.IndexOf(Modes, mode);
        if (m < 0) throw new ViewException($"mode '{mode}': one of {string.Join(", ", Modes)}");
        Ok(ViewNative.cadaclysm_view_machining_colour_by(View.Live("cadaclysm_view_machining_colour_by"), Id, (uint)m));
    }

    /// <summary>The toolpath and the tool, each on or off.</summary>
    public void SetOverlays(bool path = true, bool tool = true) =>
        Ok(ViewNative.cadaclysm_view_machining_overlays(View.Live("cadaclysm_view_machining_overlays"), Id, path, tool));

    public MachiningInfo Info()
    {
        var raw = new RawViewMachiningInfo { Size = (uint)sizeof(RawViewMachiningInfo) };
        Ok(ViewNative.cadaclysm_view_machining_info(View.Live("cadaclysm_view_machining_info"), Id, &raw));
        return new MachiningInfo(raw.Moves, raw.Move, raw.Nx, raw.Ny, raw.Cell, new[] { raw.Min[0], raw.Min[1] }, raw.CycleTime);
    }

    /// <summary>The stock's heights now, Nx * Ny floats, row y then x; waits for the GPU.</summary>
    public float[] Heights()
    {
        var info = Info();
        var n = (ulong)info.Nx * info.Ny;
        if (n > int.MaxValue) throw new ViewException($"heights: {info.Nx} x {info.Ny} cells is too large");
        var z = new float[Math.Max((int)n, 1)];
        fixed (float* p = z) Ok(ViewNative.cadaclysm_view_machining_heights(View.Live("cadaclysm_view_machining_heights"), Id, p, (nuint)n));
        return n == (ulong)z.Length ? z : Array.Empty<float>();
    }
}

/// <summary>A pick answer: the item, node and face hit; Clicks 2 for a double click, else 1; Point where
/// the ray met the model (x, y, z, in the coordinates the items were shown in), or null where the
/// library read no depth (a machining stock, the terminal library). Overlay (1.24): the item is an
/// overlay -- it was over the pixel, so nothing of the scene beneath it was picked (Face is a text
/// overlay's line, else 0). ViewportLabel (1.28): the viewport whose label was under the pixel (Item 0
/// then), else -1. Segment (1.30): a lines item's segment, a curves item's Bezier, a kernel solid's or read scene's
/// kernel edge index -- null for a face, a point, a glyph, a label or an overlay; DistancePx, how far the cursor was
/// from the wire (0 for a face).</summary>
public sealed record Pick(uint Item, uint Node, uint Face, uint Clicks = 1, float[]? Point = null, bool Overlay = false, int ViewportLabel = -1,
    uint? Segment = null, float DistancePx = 0, double? T = null);

/// <summary>One thing in a rectangle (view ABI 1.30, <see cref="View.PickRect"/>): its Item, its Kind -- "face" (numbered
/// as a pick numbers it), "node" (an item with no face ranges), "segment" (a lines item's segment or a curves item's
/// Bezier), "edge" (a kernel solid's or read scene's kernel edge index) or "point" (a point's or glyph's index) -- and
/// that Index.</summary>
public sealed record RectHit(uint Item, string Kind, uint Index);

/// <summary>A guide a snap answer drew (view ABI 1.30): From a trail point or the lock's base To the snapped point,
/// world coordinates.</summary>
public sealed record SnapGuide(double[] From, double[] To);

/// <summary>Where an overlay hangs in the window (view ABI 1.24): a corner, the middle of an edge, or
/// the centre. An overlay's offset is measured inward from it: x away from the left edge for the left
/// column and from the right edge for the right one (rightward for the middle column); y down from the
/// top edge for the top row and up from the bottom edge for the bottom one (upward for the middle
/// row). So (TopRight, 10, 10) is 10 pixels in from the right and from the top.</summary>
public enum Anchor { TopLeft, Top, TopRight, Left, Centre, Right, BottomLeft, Bottom, BottomRight }

/// <summary>A face of the view cube (CADACLYSM_VIEW_CUBE_*, view ABI 1.45): what a pick over the cube answers in `Face`,
/// and what <see cref="View.AimCubeFace(CubeFace)"/> takes.</summary>
public enum CubeFace : uint { Top = 1, Bottom = 2, Front = 3, Back = 4, Right = 5, Left = 6 }

/// <summary>How <see cref="View.ShowOverlay(Profile, Anchor, float, float, OverlayStyle?)"/> draws a shape.
/// A profile is a sketch, so it draws as its outline by default. The stroke: <see cref="Stroke"/>
/// where set ("none" for no stroke), else the profile's own colour (<see cref="Profile.Coloured(string)"/>),
/// else white; <see cref="StrokeWidth"/> pixels wide. The fill only where <see cref="Fill"/> is set
/// ("none" for no fill): a panel needs one. Fill-only is a fill and <c>Stroke = "none"</c>; neither a
/// fill nor a stroke is refused.</summary>
public sealed class OverlayStyle
{
    /// <summary>The fill as text: the old form, kept for one release; it wins over Fill.</summary>
    [Obsolete("use Fill with a string")]
    public string? FillText { get; init; }
    /// <summary>The fill (a <see cref="Colour"/>: text, "none", or 3 or 4 numbers in 0..1); none where unset.</summary>
    public Colour? Fill { get; init; }
    /// <summary>The stroke as text: the old form, kept for one release; it wins over Stroke.</summary>
    [Obsolete("use Stroke with a string")]
    public string? StrokeText { get; init; }
    /// <summary>The stroke (a <see cref="Colour"/>: text, "none", or 3 or 4 numbers in 0..1); unset, the
    /// profile's own colour, else white.</summary>
    public Colour? Stroke { get; init; }
    /// <summary>The stroke's width in pixels.</summary>
    public float StrokeWidth { get; init; } = 1f;
    /// <summary>Lower draws first; equal orders in show order. Shapes, text and images share it.</summary>
    public int Order { get; init; }
}

/// <summary>An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the
/// window, drawn over everything, untouched by the camera. Remove, UserLayer, Colour (a shape's fill
/// and stroke, or text's glyphs, in place) and, for text, SetText work as on any item; the item calls
/// that mean nothing for an overlay -- Colour on an image, Placement, Xray, the edge, curve and node
/// colours, Frame -- throw a ViewException saying it is an overlay.</summary>
/// <summary>A finite-element mesh shown (<see cref="View.ShowFeMesh"/>, view ABI 1.45): a mesh item, with `Range` the
/// (low, high) its values were coloured over -- the given one, or the values' own -- for <see cref="View.ShowColourScale"/>
/// to match.</summary>
public sealed unsafe class FeMesh : Item
{
    internal FeMesh(View view, uint id, float low, float high) : base(view, id, null) { Range = (low, high); }

    /// <summary>The (low, high) the values were coloured over.</summary>
    public (float Low, float High) Range { get; }

    /// <summary>Where world `point` (three floats, a pick's Point) falls on this mesh (view ABI 1.45, OCCT's MeshVS node
    /// and element selection): the element whose drawn faces lie nearest it, that element's node nearest it, the node's
    /// drawn position and the distance to the faces. The library refuses a point not finite, or where it shows no
    /// finite-element meshes, in its own words.</summary>
    public FePick Pick(float[] point)
    {
        if (point is null || point.Length != 3) throw new ViewException($"pick: point is 3 numbers, not {point?.Length ?? 0}");
        var raw = new RawViewFePick { Size = (uint)sizeof(RawViewFePick) };
        fixed (float* p = point) Ok(ViewNative.cadaclysm_view_fe_pick(View.Live("cadaclysm_view_fe_pick"), Id, p, &raw));
        return new FePick(raw.Element, raw.Node, new[] { raw.NodePoint[0], raw.NodePoint[1], raw.NodePoint[2] }, raw.Distance);
    }
}

public sealed unsafe class Overlay : Item
{
    internal Overlay(View view, uint id, object? shown, Anchor anchor) : base(view, id, shown) { Anchor = anchor; }

    /// <summary>The anchor it hangs from now.</summary>
    public Anchor Anchor { get; private set; }

    /// <summary>Moved to `x`, `y` pixels inward from its anchor (cadaclysm_view_move_overlay): cheap,
    /// for a HUD element that moves every frame.</summary>
    public void MoveTo(float x, float y) => MoveTo(Anchor, x, y);

    /// <summary>Hung from `anchor` instead, `x`, `y` pixels inward from it.</summary>
    public void MoveTo(Anchor anchor, float x, float y)
    {
        Ok(ViewNative.cadaclysm_view_move_overlay(View.Live("cadaclysm_view_move_overlay"), Id, (uint)anchor, x, y));
        Anchor = anchor;
    }
}

/// <summary>A snap answer (view ABI 1.22): its Kind ("vertex", "midpoint", "centre", "quadrant", "edge", "face",
/// "grid" or "plane"), the Point snapped to (x, y, z, in the coordinates the items were shown in), the item, node
/// and face it lies on (0 for a grid or plane snap), its Edge (null for a face, grid or plane snap), the edge's
/// unit Tangent there, a circular edge's unit Axis and Radius (centre and quadrant), how many pixels the cursor
/// was from it, and Clicks: 0 for <c>View.Snap</c> and a hover, 1 for a click's snap, 2 for a double click's.
/// 1.30: the kinds "end", "intersection", "point" and "alignment" too; Edge is a lines item's segment, a curves item's
/// Bezier or a kernel solid's kernel edge index; Label, the point's label for a "point" snap, else the kind's name;
/// LockedAngle, the angle in radians (0..2π) where the lock (<see cref="View.SetSnapBase"/>) turned the point, else null; and
/// Guides, the 0-2 guides drawn (an alignment's, or the lock's ray).</summary>
public sealed record Snap(string Kind, double[] Point, uint Item, uint Node, uint Face, uint? Edge, float[] Tangent,
    float[] Axis, double Radius, float DistancePx, uint Clicks, string Label, float? LockedAngle, SnapGuide[] Guides);

/// <summary>One binding of an animation's target to what it moves (view ABI 1.27, <see cref="View.PlayAnimation"/>):
/// the <see cref="Animation"/>'s Target name, the item shown, and Node -- a node of that item (its subtree moves
/// with it), or null for the item itself.</summary>
public sealed record AnimationBinding(string Target, uint Item, uint? Node = null)
{
    public AnimationBinding(string target, Item item, uint? node = null) : this(target, (item ?? throw new ArgumentNullException(nameof(item))).Id, node) { }
}

public sealed record Camera(float[] Eye, float[] Target, float[] Up, bool Orthographic, double Azimuth, double Elevation, Pick? Pick);

/// <summary>One input event a view's own window handled (view ABI 1.26, <see cref="View.NextEvent"/> and
/// <see cref="View.Run(Func{ViewInputEvent, bool})"/>): the window still orbits, zooms and closes by itself --
/// events report, they do not intercept. Match on the kind: <see cref="PointerEvent"/>, <see cref="WheelEvent"/>,
/// <see cref="KeyEvent"/>, <see cref="ResizeEvent"/>, <see cref="PickEvent"/>, <see cref="SnapEvent"/>,
/// <see cref="TimelineEvent"/>, <see cref="CloseEvent"/>. TimeMs is the library's own clock (only differences mean anything); Dropped, how
/// many events a full queue (1024) dropped before this one, the oldest pointer moves first.</summary>
public abstract record ViewInputEvent
{
    public double TimeMs { get; init; }
    public uint Dropped { get; init; }
}

/// <summary>A button went down, the pointer moved or a button went up: Type "down", "move" or "up"; X, Y in
/// physical pixels; Button 0 left, 1 middle, 2 right (0 for a move); the modifiers held; Pointer "mouse",
/// "touch" or "pen", and the touch's PointerId.</summary>
public sealed record PointerEvent(string Type, float X, float Y, uint Button, bool Shift, bool Ctrl, bool Alt, bool Meta = false,
    string Pointer = "mouse", uint PointerId = 0) : ViewInputEvent;

/// <summary>The wheel turned at X, Y: WheelY a DOM deltaY, negative forward (about 100 a notch).</summary>
public sealed record WheelEvent(float X, float Y, float WheelY, bool Shift, bool Ctrl, bool Alt, bool Meta = false) : ViewInputEvent;

/// <summary>A key went down (Down) or up: Key is its DOM code -- "KeyR", "Digit1", "Space", "Escape", "ArrowUp",
/// "ShiftLeft", "F5" -- every key, the ones the view binds too; Repeat for the system's auto-repeat.</summary>
public sealed record KeyEvent(string Key, bool Down, bool Shift, bool Ctrl, bool Alt, bool Meta = false, bool Repeat = false) : ViewInputEvent;

/// <summary>The window's drawing area is now Width x Height physical pixels.</summary>
public sealed record ResizeEvent(uint Width, uint Height) : ViewInputEvent;

/// <summary>A click's pick has landed: what it hit, or null for nothing. <see cref="View.LastPick"/> gets the same answer.</summary>
public sealed record PickEvent(Pick? Pick) : ViewInputEvent;

/// <summary>With snapping on, a hover's or click's snap has landed (Clicks 0 for a hover): the snap, or null for none.
/// <see cref="View.LastSnap"/> gets the same answer.</summary>
public sealed record SnapEvent(Snap? Snap) : ViewInputEvent;

/// <summary>The timeline's clock moved in a drawn frame (view ABI 1.27: playing, or a seek, play or pause since
/// the last frame), at most once per frame: no fields beyond the stamp. Read the clock with <see cref="View.Time"/>.</summary>
public sealed record TimelineEvent : ViewInputEvent;

/// <summary>The window closed (Escape, its close button, <see cref="View.CloseWindow"/>): the last event, with the
/// camera it closed on, as <see cref="View.Run()"/> returns it (its Pick null).</summary>
public sealed record CloseEvent(Camera Camera) : ViewInputEvent;

/// <summary>RGBA8, rows from the top.</summary>
public sealed record ViewImage(int Width, int Height, byte[] Rgba);

/// <summary>One thing a view shows. It holds the object it shows.</summary>
public unsafe class Item
{
    internal Item(View view, uint id, object? shown) { View = view; Id = id; Shown = shown; }
    public View View { get; }
    public uint Id { get; }
    public object? Shown { get; internal set; }

    internal void Ok(bool done) { if (!done) throw ViewNative.Failure(); }

    public void Remove()
    {
        Ok(ViewNative.cadaclysm_view_remove(View.Live("cadaclysm_view_remove"), Id));
        lock (View.Registry) View.Registry.Remove(Id);
        Shown = null;
    }

    /// <summary>Poses a shown scene: one world transform per node (sixteen doubles each, column-major,
    /// Pose.RawTransform's layout -- every node of the scene, in index order), drawn in place of each
    /// node's rest transform. null restores the rest pose.</summary>
    public void SetNodeTransforms(IReadOnlyList<double[]>? transforms)
    {
        if (transforms is null) { Ok(ViewNative.cadaclysm_view_set_node_transforms(View.Live("cadaclysm_view_set_node_transforms"), Id, null, 0)); return; }
        var flat = new double[16 * transforms.Count];
        for (var k = 0; k < transforms.Count; k++)
        {
            View.Exact(transforms[k], 16, $"transform {k}");
            transforms[k].CopyTo(flat, 16 * k);
        }
        var h = View.Live("cadaclysm_view_set_node_transforms");
        fixed (double* m = View.NonNull(flat)) Ok(ViewNative.cadaclysm_view_set_node_transforms(h, Id, m, (uint)transforms.Count));
    }

    /// <summary>Recolours the item: `"#rgb"`, `"#rrggbb"` or a CSS colour name, any case.</summary>
    public void SetColour(string rgb)
    {
        if (rgb is null) throw new ViewException("colour: 3 numbers, not none");
        SetColour(ViewNative.Colour(rgb)!);
    }

    public void SetColour(float[] rgb)
    {
        if (rgb is null) throw new ViewException("colour: 3 numbers, not none");
        View.Exact(rgb, 3, "colour");
        var h = View.Live("cadaclysm_view_set_colour");
        fixed (float* c = rgb) Ok(ViewNative.cadaclysm_view_set_colour(h, Id, c));
    }

    /// <summary>Sixteen doubles, column-major; null puts it back.</summary>
    public void SetPlacement(double[]? matrix)
    {
        View.Exact(matrix, 16, "placement");
        var h = View.Live("cadaclysm_view_set_placement");
        fixed (double* m = matrix) Ok(ViewNative.cadaclysm_view_set_placement(h, Id, m));
    }

    /// <summary>`faces` (pick numbers) coloured by `colours`, one text a face (alpha 1); null faces clears every one.</summary>
    public void SetFaceColours(uint[]? faces, string[] colours)
    {
        if (faces is null) { SetFaceColours(null, (float[]?)null); return; }
        var rgba = new float[4 * (colours?.Length ?? 0)];
        for (var k = 0; k < rgba.Length / 4; k++)
            (ViewNative.Rgba(colours![k]) ?? throw new ViewException($"faceColours: colour {k} is null")).CopyTo(rgba, 4 * k);
        SetFaceColours(faces, rgba);
    }

    /// <summary>`faces` (pick numbers) in `rgba`, four floats a face; null faces clears every one.</summary>
    public void SetFaceColours(uint[]? faces, float[]? rgba)
    {
        if (faces is not null && (rgba is null || rgba.Length != 4 * faces.Length))
            throw new ViewException($"faceColours: {4 * faces.Length} numbers (rgba, 4 a face), not {rgba?.Length ?? 0}");
        var h = View.Live("cadaclysm_view_set_face_colours");
        if (faces is null) { Ok(ViewNative.cadaclysm_view_set_face_colours(h, Id, null, null, 0)); return; }
        fixed (uint* f = View.NonNull(faces)) fixed (float* c = View.NonNull(rgba!))
            Ok(ViewNative.cadaclysm_view_set_face_colours(h, Id, f, c, (uint)faces.Length));
    }

    public void Frame() => Ok(ViewNative.cadaclysm_view_frame(View.Live("cadaclysm_view_frame"), Id));

    /// <summary>The text item's string replaced, nothing else changed (cadaclysm_view_set_text).</summary>
    public void SetText(string text)
    {
        var h = View.Live("cadaclysm_view_set_text");
        Ok(ViewNative.cadaclysm_view_set_text(h, Id, ViewNative.TextOf(text)));
    }

    public void SetXray(bool on) => Ok(ViewNative.cadaclysm_view_set_xray(View.Live("cadaclysm_view_set_xray"), Id, on));

    /// <summary>How the item's lines and points draw where a surface hides them: "off" (not drawn; an
    /// item shows with this until it is set), "solid" (drawn through) or "dashed" (dashed and dimmed).</summary>
    public void SetOccluded(string mode)
    {
        if (mode is null || !View.OccludedModes.TryGetValue(mode, out uint m))
            throw new ViewException($"occluded: '{mode}' is not 'off', 'solid' or 'dashed'");
        Ok(ViewNative.cadaclysm_view_set_occluded(View.Live("cadaclysm_view_set_occluded"), Id, m));
    }

    internal static readonly string[] PointShapes = { "disc", "ring", "square", "diamond" };
    internal static readonly string[] PointStates = { "normal", "hover", "selected", "first" };

    /// <summary>Draws the item's lines in its own dash: <paramref name="dash"/> points on, <paramref name="gap"/> off; 0 is solid.</summary>
    public void SetLineStyle(float dash = 0f, float gap = 0f) =>
        Ok(ViewNative.cadaclysm_view_set_line_style(View.Live("cadaclysm_view_set_line_style"), Id, dash, gap));

    /// <summary>1.42: a lines or curves item's lines <paramref name="width"/> points wide, scaled like a point's
    /// size; 0 is the default, 1, at most 64. Wider than a point, a lines item's segments are round-capped, and a
    /// pick reaches the whole width. A negative, NaN or infinite width, one past 64, or an item of another kind is
    /// refused in the library's words.</summary>
    public void SetLineWidth(float width = 0f) =>
        Ok(ViewNative.cadaclysm_view_set_line_width(View.Live("cadaclysm_view_set_line_width"), Id, width));

    /// <summary>A points item's marker: "disc", "ring", "square" or "diamond", filled or hollow.</summary>
    public void SetPointStyle(string shape = "disc", bool hollow = false)
    {
        int s = Array.IndexOf(PointShapes, shape);
        if (s < 0) throw new ViewException($"point style: '{shape}' is not 'disc', 'ring', 'square' or 'diamond'");
        Ok(ViewNative.cadaclysm_view_set_point_style(View.Live("cadaclysm_view_set_point_style"), Id, (uint)s, hollow));
    }

    /// <summary>One state a point: "normal", "hover", "selected" or "first".</summary>
    public void SetPointStates(IReadOnlyList<string> states)
    {
        var codes = new byte[states.Count];
        for (int i = 0; i < codes.Length; i++)
        {
            int c = Array.IndexOf(PointStates, states[i]);
            if (c < 0) throw new ViewException($"point states: '{states[i]}' is not 'normal', 'hover', 'selected' or 'first'");
            codes[i] = (byte)c;
        }
        SetPointStates(codes);
    }

    /// <summary>The states as the header's numbers (0 normal, 1 hover, 2 selected, 3 first), one per point.</summary>
    public unsafe void SetPointStates(ReadOnlySpan<byte> states)
    {
        fixed (byte* p = states)
            Ok(ViewNative.cadaclysm_view_set_point_states(View.Live("cadaclysm_view_set_point_states"), Id, p, (nuint)states.Length));
    }

    private unsafe void SetFloats(string call, float[] values, int per, string what, Func<ViewHandle, float[], nuint, bool> send)
    {
        if (values.Length % per != 0) throw new ViewException($"{what} takes {per} numbers each, not {values.Length}");
        Ok(send(View.Live(call), values, (nuint)(values.Length / per)));
    }

    /// <summary>Replaces a ShowLines item's segments (six floats each) under the same id: colour,
    /// layer, dash, placement and on top kept, the camera not re-framed.</summary>
    public unsafe void SetLines(float[] segments) =>
        SetFloats("cadaclysm_view_set_lines", segments, 6, "SetLines", (h, a, n) => { fixed (float* p = View.NonNull(a)) return ViewNative.cadaclysm_view_set_lines(h, Id, p, n); });

    /// <summary>Replaces a curves item's curves (sixteen floats each: four x, y, z, w control points).</summary>
    public unsafe void SetCurves(float[] beziers) =>
        SetFloats("cadaclysm_view_set_curves", beziers, 16, "SetCurves", (h, a, n) => { fixed (float* p = View.NonNull(a)) return ViewNative.cadaclysm_view_set_curves(h, Id, p, n); });

    /// <summary>Replaces a points item's points (three floats each). The same count keeps the point
    /// states; a new count keeps them by index, new points normal.</summary>
    public unsafe void SetPoints(float[] positions) =>
        SetFloats("cadaclysm_view_set_points", positions, 3, "SetPoints", (h, a, n) => { fixed (float* p = View.NonNull(a)) return ViewNative.cadaclysm_view_set_points(h, Id, p, n); });

    /// <summary>Moves a ShowMesh item's vertices (as many as it was shown with), its triangles kept.
    /// <paramref name="normals"/> the same length, or null to recompute them.</summary>
    public unsafe void SetMeshPositions(float[] positions, float[]? normals = null)
    {
        if (normals is not null && normals.Length != positions.Length)
            throw new ViewException($"SetMeshPositions has {positions.Length / 3} positions but {normals.Length / 3} normals");
        SetFloats("cadaclysm_view_set_mesh_positions", positions, 3, "SetMeshPositions", (h, a, n) =>
        {
            fixed (float* p = View.NonNull(a)) fixed (float* nr = normals)
                return ViewNative.cadaclysm_view_set_mesh_positions(h, Id, p, nr, n);
        });
    }

    /// <summary>Points a "point" snap lands on (view ABI 1.30): three numbers each, in the coordinates the item was shown
    /// in, moving with its node 0, each answering `label` (at most 31 bytes of UTF-8; null or "": "point"). No points
    /// clear them; they also go with the item's removal. Null goes to the library as NULL, never as "".</summary>
    /// <remarks>A count not a multiple of three and a label holding a NUL are refused before the call; the library
    /// refuses text, glyph, image and machining items, a label past 31 bytes and a value that is not finite with its own
    /// reason. The terminal and render view libraries refuse it.</remarks>
    public unsafe void SetSnapPoints(double[] xyz, string? label = null)
    {
        if (xyz is null) throw new ViewException("SetSnapPoints: points, not null (none clears them)");
        if (xyz.Length % 3 != 0) throw new ViewException($"SetSnapPoints takes 3 numbers each, not {xyz.Length}");
        if (label is not null && label.Contains('\0')) throw new ViewException($"snap point label \"{label}\": a NUL character cannot be shown (the C string ends there)");
        var points = new float[xyz.Length];
        for (var i = 0; i < xyz.Length; i++) points[i] = (float)xyz[i];
        byte[]? utf8 = label is null ? null : System.Text.Encoding.UTF8.GetBytes(label + "\0");
        var h = View.Live("cadaclysm_view_set_snap_points");
        fixed (float* p = points)
        fixed (byte* l = utf8)
            Ok(ViewNative.cadaclysm_view_set_snap_points(h, Id, points.Length == 0 ? null : p, (nuint)(points.Length / 3), l));
    }

    /// <summary>Draws the item after every other, depth testing off; picked ahead of what is under it.</summary>
    public void SetOnTop(bool on = true) =>
        Ok(ViewNative.cadaclysm_view_set_on_top(View.Live("cadaclysm_view_set_on_top"), Id, on));

    /// <summary>The item's finish: "gloss" (an item shows with this until it is set) -- under the
    /// showroom lighting a clear coat mirroring the room, silver at a grazing angle -- "satin" (a
    /// weaker, blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads the scene
    /// again, as a show does: set it as each item is shown rather than over a finished scene item by
    /// item.</summary>
    public void SetFinish(string finish)
    {
        if (finish is null || !View.Finishes.TryGetValue(finish, out uint f))
            throw new ViewException($"finish: '{finish}' is not 'gloss', 'satin' or 'matte'");
        Ok(ViewNative.cadaclysm_view_set_finish(View.Live("cadaclysm_view_set_finish"), Id, f));
    }

    /// <summary>The item shaded in `material` (view ABI 1.40) -- "default", "plastic", "metal", "matte", "paint",
    /// "brushed" or "glass", as <see cref="View.ShowSolid(Solid, double, float[], string, float?, uint[])"/> names them --
    /// at `opacity` (0..1, 1 opaque): any shaded item, a mesh (whose show takes no material of its own), a scene, a solid,
    /// an instanced item. The opacity scales the alphas the item was shown with. Uploads again, as a show does.</summary>
    /// <remarks>Another material name is refused before the call; the library refuses an overlay, an image, a text or
    /// points, an opacity outside 0..1, and (the render view library) all but the default material at full opacity, with
    /// its own reason.</remarks>
    public void SetLook(string material = "default", float opacity = 1f)
    {
        uint m = View.MaterialOf(material);
        Ok(ViewNative.cadaclysm_view_set_look(View.Live("cadaclysm_view_set_look"), Id, m, opacity));
    }

    /// <summary>The item drawn through a compiled (shadewire) material (view ABI 1.41), in place of its own colour and
    /// finish: `wgsl` and `reflection` as shadewire writes them for the WGSL target, `values` its uniforms by name (a
    /// colour3 three numbers, a float one), then each of `textures` (the reflection's `file` for it, or its index as
    /// "0", to an encoded PNG, JPEG, WebP or KTX2) given in its own <see cref="SetMaterialTexture"/>, in name order;
    /// until then they sample white. A null `wgsl` draws the item as before.</summary>
    /// <remarks>The library refuses a reflection or a value that does not fit, a contract version it does not read, and
    /// (the terminal and render view libraries) every material, with its own reason.</remarks>
    public void SetMaterial(string? wgsl, string reflection = "", IReadOnlyDictionary<string, float[]>? values = null,
                            IReadOnlyDictionary<string, byte[]>? textures = null)
    {
        if (wgsl is null)
        {
            Ok(ViewNative.cadaclysm_view_set_material(View.Live("cadaclysm_view_set_material"), Id, null, null, null));
            return;
        }
        string code = ViewNative.MaterialText(wgsl, "material"), shape = ViewNative.MaterialText(reflection ?? "", "material");
        string? json = ViewNative.MaterialValuesJson(values);
        Ok(ViewNative.cadaclysm_view_set_material(View.Live("cadaclysm_view_set_material"), Id, code, shape, json));
        if (textures is null) return;
        foreach (var name in textures.Keys.OrderBy(k => k, StringComparer.Ordinal)) SetMaterialTexture(name, textures[name]);
    }

    /// <summary>One uniform of the item's material set (view ABI 1.41): a float one number, a colour3 three -- the
    /// pipeline kept, only its block written, what a slider drives.</summary>
    /// <remarks>The library refuses an item with no material and a name the material has not (naming those it has).</remarks>
    public void SetMaterialValue(string name, params float[] value)
    {
        string n = ViewNative.MaterialText(name ?? throw new ViewException("material value: a name, not null"), $"material value '{name}'");
        var h = View.Live("cadaclysm_view_set_material_value");
        var v = value ?? Array.Empty<float>();
        fixed (float* p = View.NonNull(v))
            Ok(ViewNative.cadaclysm_view_set_material_value(h, Id, n, p, (uint)v.Length));
    }

    /// <summary>One texture of the item's material given an encoded image (PNG, JPEG, WebP or KTX2) (view ABI 1.41), by
    /// the reflection's `file` for it or its index as "0", replacing one given before.</summary>
    public void SetMaterialTexture(string name, byte[] image)
    {
        string n = ViewNative.MaterialText(name ?? throw new ViewException("material texture: a name, not null"), $"material texture '{name}'");
        var h = View.Live("cadaclysm_view_set_material_texture");
        var bytes = image ?? Array.Empty<byte>();
        fixed (byte* p = View.NonNull(bytes))
            Ok(ViewNative.cadaclysm_view_set_material_texture(h, Id, n, p, (nuint)bytes.Length));
    }

    /// <summary>An instanced item's (<see cref="View.ShowInstances(Item, IReadOnlyList{double[]}, IReadOnlyList{Colour})"/>)
    /// placements and colours replaced, as ShowInstances takes them (view ABI 1.40): the mesh kept, only the instances
    /// written.</summary>
    /// <remarks>The library refuses an item that is not an instanced item and a placement that does not fit.</remarks>
    public void SetInstances(IReadOnlyList<double[]> placements, IReadOnlyList<Colour>? colours = null)
    {
        var (flat, rgb) = View.InstancesOf(placements, colours);
        var h = View.Live("cadaclysm_view_set_instances");
        fixed (double* p = View.NonNull(flat)) fixed (float* c = rgb)
            Ok(ViewNative.cadaclysm_view_set_instances(h, Id, p, (uint)placements.Count, c));
    }

    /// <summary>How many instances the item draws (view ABI 1.40); null where it is not an instanced item.</summary>
    public long? InstanceCount()
    {
        long n = ViewNative.cadaclysm_view_instance_count(View.Live("cadaclysm_view_instance_count"), Id);
        return n < 0 ? null : n;
    }

    /// <summary>Draws the item's edges in <paramref name="rgb"/> -- `"#rgb"`, `"#rrggbb"` or a CSS colour
    /// name, any case -- over the view's <see cref="View.SetEdgeColour(string, bool)"/>, the item's colour and
    /// a solid's own edge paint; null takes the view's colour again.</summary>
    public void SetEdgeColour(string? rgb) => LineColourOf(View.LayerEdges, ViewNative.Colour(rgb));

    /// <summary><see cref="SetEdgeColour(string?)"/> with three numbers in 0..1.</summary>
    public void SetEdgeColour(float r, float g, float b) => LineColourOf(View.LayerEdges, new[] { r, g, b });

    /// <summary>Draws the item's curves in <paramref name="rgb"/>, over the view's
    /// <see cref="View.SetCurveColour(string, bool)"/> and the item's colour; null takes the view's colour again.</summary>
    public void SetCurveColour(string? rgb) => LineColourOf(View.LayerCurves, ViewNative.Colour(rgb));

    /// <summary><see cref="SetCurveColour(string?)"/> with three numbers in 0..1.</summary>
    public void SetCurveColour(float r, float g, float b) => LineColourOf(View.LayerCurves, new[] { r, g, b });

    /// <summary>Draws the item's isocurves in <paramref name="rgb"/>, over the view's
    /// <see cref="View.SetIsocurveColour(string, bool)"/> and the item's colour; null takes the view's colour again.</summary>
    public void SetIsocurveColour(string? rgb) => LineColourOf(View.LayerIsocurves, ViewNative.Colour(rgb));

    /// <summary><see cref="SetIsocurveColour(string?)"/> with three numbers in 0..1.</summary>
    public void SetIsocurveColour(float r, float g, float b) => LineColourOf(View.LayerIsocurves, new[] { r, g, b });

    private void LineColourOf(uint layer, float[]? rgb)
    {
        var h = View.Live("cadaclysm_view_set_item_line_colour");
        fixed (float* c = rgb) Ok(ViewNative.cadaclysm_view_set_item_line_colour(h, Id, layer, c));
    }

    /// <summary>The user layer the item is on, 0..31 (every item starts on 0): it draws while the layer is on
    /// (<see cref="View.SetUserLayer"/>) and in the viewports whose <see cref="Viewport.LayerMask"/> has its bit.
    /// A layer past 31 is refused.</summary>
    public void SetUserLayer(uint layer) => Ok(ViewNative.cadaclysm_view_set_item_layer(View.Live("cadaclysm_view_set_item_layer"), Id, layer));

    /// <summary>Shows or hides the whole item (view ABI 1.27): a hidden item draws nothing, is never picked or
    /// snapped, and is left out of Frame and the bounds the camera fits.</summary>
    public void SetVisible(bool visible) => Ok(ViewNative.cadaclysm_view_set_item_visible(View.Live("cadaclysm_view_set_item_visible"), Id, visible));

    /// <summary>Draws exactly these nodes of the item x-ray (ghosted), replacing its previous set (view ABI 1.27);
    /// null, or an empty list, clears. A node the item has not is refused. The exact surfaces draw a ghost as
    /// opaque: use <c>Surfaces = "triangles"</c> to see it.</summary>
    public void SetNodeGhosts(uint[]? nodes)
    {
        var h = View.Live("cadaclysm_view_set_node_ghosts");
        var pinned = nodes is null ? null : nodes.Length == 0 ? new uint[1] : nodes;
        fixed (uint* n = pinned)
            Ok(ViewNative.cadaclysm_view_set_node_ghosts(h, Id, pinned is null ? null : n, (uint)(nodes?.Length ?? 0)));
    }

    public void SetNodeVisible(uint node, bool on) => Ok(ViewNative.cadaclysm_view_set_node_visible(View.Live("cadaclysm_view_set_node_visible"), Id, node, on));

    /// <summary><see cref="SetNodeColour(uint, float[])"/> with the colour as text (alpha 1); null clears.</summary>
    public void SetNodeColour(uint node, string? rgba) => SetNodeColour(node, ViewNative.Rgba(rgba));

    /// <summary>Three or four numbers (alpha 1 when three); null clears.</summary>
    public void SetNodeColour(uint node, float[]? rgba)
    {
        var four = View.Rgba(rgba, "nodeColour");
        var h = View.Live("cadaclysm_view_set_node_color");
        fixed (float* c = four) Ok(ViewNative.cadaclysm_view_set_node_color(h, Id, node, c));
    }

    /// <summary><see cref="SetNodeHighlight(uint, float[])"/> with the colour as text: alpha 1, the colour itself; null clears.</summary>
    public void SetNodeHighlight(uint node, string? rgba) => SetNodeHighlight(node, ViewNative.Rgba(rgba));

    /// <summary>Tint `node` toward rgba's colour by its alpha (three or four numbers); null clears.</summary>
    public void SetNodeHighlight(uint node, float[]? rgba)
    {
        var four = View.Rgba(rgba, "nodeHighlight");
        var h = View.Live("cadaclysm_view_set_node_highlight");
        fixed (float* c = four) Ok(ViewNative.cadaclysm_view_set_node_highlight(h, Id, node, c));
    }

    public void FrameNode(uint node) => Ok(ViewNative.cadaclysm_view_frame_node(View.Live("cadaclysm_view_frame_node"), Id, node));

    /// <summary><see cref="ShowPmi(float[])"/> with the colour as text (`"#rgb"`, `"#rrggbb"`, a CSS name); null is the
    /// default drafting blue.</summary>
    public uint ShowPmi(string? rgb) => ShowPmi(ViewNative.Colour(rgb));

    /// <summary>Draws the PMI of this item, a scene <see cref="View.Show(object, float[], double)"/> showed (view ABI
    /// 1.35): every PMI item's presentation polylines as one line item in `rgb` (null: a drafting blue), on top of the
    /// parts, and every item's callout as a label, in the document's coordinates as the scene was shown. Showing it
    /// again replaces what was drawn (a new colour); removing the item takes it away too. The number of PMI items the
    /// scene has (0 for a file with none, where nothing is drawn).</summary>
    /// <remarks>Other than three numbers is refused before the call; the library refuses an item that is not a shown
    /// scene, a colour that is not finite and a reader older than PMI with its own reason.</remarks>
    public uint ShowPmi(float[]? rgb = null)
    {
        View.Exact(rgb, 3, "PMI colour");
        var h = View.Live("cadaclysm_view_show_pmi");
        uint n;
        fixed (float* c = rgb) n = ViewNative.cadaclysm_view_show_pmi(h, Id, c);
        if (n == View.PmiNone) throw ViewNative.Failure();
        return n;
    }

    /// <summary>Takes away the PMI <see cref="ShowPmi(float[])"/> drew for this item, and its highlight (view ABI 1.35):
    /// false where none is drawn.</summary>
    public bool HidePmi() => ViewNative.cadaclysm_view_hide_pmi(View.Live("cadaclysm_view_hide_pmi"), Id);

    /// <summary><see cref="SetPmiHighlight(uint?, float[])"/> with the colour as text; null is the default orange.</summary>
    public void SetPmiHighlight(uint? index, string? rgb) => SetPmiHighlight(index, ViewNative.Colour(rgb));

    /// <summary>Lights PMI item `index` of this scene (view ABI 1.35; numbered as the reader's PMI calls number it) in
    /// `rgb` (null: orange): the faces and edges it targets drawn over the part, its own polylines and its label. One
    /// item of a scene is lit at a time: this replaces the last; a null `index` clears it. Targets a reader cannot place
    /// are left unlit.</summary>
    /// <remarks>Other than three numbers is refused before the call; the library refuses an item whose PMI is not drawn,
    /// an index past the last and a colour that is not finite with its own reason.</remarks>
    public void SetPmiHighlight(uint? index, float[]? rgb = null)
    {
        View.Exact(rgb, 3, "PMI highlight colour");
        var h = View.Live("cadaclysm_view_set_pmi_highlight");
        fixed (float* c = rgb) Ok(ViewNative.cadaclysm_view_set_pmi_highlight(h, Id, index ?? View.PmiNone, c));
    }
}

public sealed unsafe class View : IDisposable
{
    private static readonly Dictionary<string, uint> Standards = new() { ["top"] = 0, ["front"] = 1, ["right"] = 2, ["iso"] = 3 };
    private static readonly Dictionary<string, uint> Layers = new() { ["surfaces"] = 0, ["edges"] = 1, ["curves"] = 2, ["isocurves"] = 3, ["grid"] = 4, ["text"] = 5 };
    /// <summary>Finite-element kinds by name (CADACLYSM_VIEW_FE_*, view ABI 1.45), nodes numbered as VTK's linear cells,
    /// or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved.</summary>
    internal static readonly Dictionary<string, uint> FeKinds = new()
    {
        ["tri3"] = 0, ["quad4"] = 1, ["tet4"] = 2, ["hex8"] = 3, ["wedge6"] = 4, ["pyramid5"] = 5,
        ["tri6"] = 6, ["quad8"] = 7, ["tet10"] = 8, ["hex20"] = 9, ["wedge15"] = 10, ["pyramid13"] = 11,
    };
    private static readonly int[] FeNodes = { 3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13 };
    /// <summary>Colour ramps by name (CADACLYSM_VIEW_RAMP_*, view ABI 1.45); "cool_warm" is read as "cool-warm".</summary>
    internal static readonly Dictionary<string, uint> Ramps = new() { ["rainbow"] = 0, ["viridis"] = 1, ["grey"] = 2, ["gray"] = 2, ["cool-warm"] = 3 };
    private static readonly Dictionary<string, uint> Aligns = new()
    {
        ["top-left"] = 0, ["top"] = 1, ["top-right"] = 2, ["left"] = 3, ["centre"] = 4, ["center"] = 4,
        ["right"] = 5, ["bottom-left"] = 6, ["bottom"] = 7, ["bottom-right"] = 8,
    };
    internal static readonly Dictionary<string, uint> OccludedModes = new() { ["off"] = 0, ["solid"] = 1, ["dashed"] = 2 };
    /// <summary>The CADACLYSM_VIEW_SNAP_* bits by the names SetSnap takes and Snap.Kind reports (1.22; 1.30 added "end",
    /// "intersection", "point" and "alignment"); "all" is every one, "default" the library's default (all but END,
    /// INTERSECTION and ALIGNMENT, which are opt-in).</summary>
    internal static readonly Dictionary<string, uint> SnapKinds = new()
    {
        ["vertex"] = 1, ["midpoint"] = 2, ["centre"] = 4, ["quadrant"] = 8, ["edge"] = 16, ["face"] = 32, ["grid"] = 64, ["plane"] = 128,
        ["end"] = 1u << 8, ["intersection"] = 1u << 9, ["point"] = 1u << 10, ["alignment"] = 1u << 11,
        ["all"] = 0xFFF, ["default"] = 0x4FF,
    };
    /// <summary>The CADACLYSM_VIEW_HIT_* kinds of a <see cref="RectHit"/> by name (1.30).</summary>
    internal static readonly Dictionary<string, uint> HitKinds = new() { ["face"] = 1, ["node"] = 2, ["segment"] = 3, ["edge"] = 4, ["point"] = 5 };
    private const uint SnapNoEdge = 0xFFFFFFFF;   // CadaclysmViewSnap.edge where the snap is on no edge
    internal static readonly Dictionary<string, uint> Finishes = new() { ["gloss"] = 0, ["satin"] = 1, ["matte"] = 2 };
    /// <summary>A shown solid's material (CADACLYSM_VIEW_MATERIAL_*, 1.21).</summary>
    internal static readonly Dictionary<string, uint> Materials = new()
    {
        ["default"] = 0, ["plastic"] = 1, ["metal"] = 2, ["matte"] = 3, ["paint"] = 4, ["brushed"] = 5, ["glass"] = 6,
    };

    /// <summary>A material's CADACLYSM_VIEW_MATERIAL_* number, or a ViewException naming the seven.</summary>
    internal static uint MaterialOf(string? material) =>
        material is not null && Materials.TryGetValue(material, out uint m) ? m
            : throw new ViewException($"material: '{material}' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'");

    private static readonly Dictionary<string, uint> DecalProjections = new() { ["planar"] = 0, ["cylindrical"] = 1 };
    private static readonly Dictionary<string, uint> DecalModes = new() { ["overlay"] = 0, ["replace"] = 1 };
    private static readonly Dictionary<string, uint> TextModes = new() { ["label"] = 0, ["world"] = 1 };
    private const uint TextScreen = 2;   // CADACLYSM_VIEW_TEXT_SCREEN (1.24): an overlay's text
    private static readonly Dictionary<string, uint> Events = new()
    {
        ["pointer_down"] = 1, ["pointer_move"] = 2, ["pointer_up"] = 3, ["pointer_cancel"] = 4, ["wheel"] = 5, ["key"] = 6,
    };
    private static readonly Dictionary<string, uint> Grids = new() { ["none"] = 0, ["top"] = 1, ["front"] = 2, ["right"] = 3 };
    private static readonly Dictionary<string, uint> LodMotion = new() { ["detailed"] = 0, ["smooth"] = 1 };
    private static readonly Dictionary<string, uint> SurfaceKinds = new() { ["exact"] = 0, ["triangles"] = 1 };
    private static readonly Dictionary<string, uint> GridFits = new() { ["steady"] = 0, ["follow"] = 1, ["hold"] = 2 };
    private static readonly Dictionary<string, uint> LightingKinds = new() { ["headlight"] = 0, ["studio"] = 1 };
    private static readonly Dictionary<string, uint> Pointers = new() { ["mouse"] = 0, ["touch"] = 1, ["pen"] = 2 };
    private static readonly Dictionary<string, (double Az, double El)> Views = new()
    {
        // Radians, as Python's VIEWS: iso is -50 and 28 degrees.
        ["front"] = (-Math.PI / 2, 0), ["back"] = (Math.PI / 2, 0), ["left"] = (Math.PI, 0), ["right"] = (0, 0),
        ["top"] = (-Math.PI / 2, Math.PI / 2), ["bottom"] = (-Math.PI / 2, -Math.PI / 2), ["iso"] = (-50 * Math.PI / 180, 28 * Math.PI / 180),
    };
    private const uint InputClose = 1, NoneComing = 0xFFFFFFFF;
    private const uint NavigationFly = 1;   // CADACLYSM_VIEW_NAVIGATION_FLY (ORBIT is 0)
    private const double OrbitPerPixel = 0.01, ZoomPerStep = 0.9;

    /// <summary>Every live view, weakly: <see cref="Release"/> walks it when a scene closes.</summary>
    private static readonly List<WeakReference<View>> Alive = new();
    /// <summary>Views with a window of their own on a window library, in the order made.</summary>
    private static readonly List<View> Open = new();

    private readonly ViewHandle _handle;
    private readonly bool _own, _yUp;
    private bool _windowClosed;
    private bool _drawn;
    private readonly int _thread = Environment.CurrentManagedThreadId;
    internal readonly Dictionary<uint, Item> Registry = new();

    /// <summary>Tests only: makes the view `Show()`/`View()` draw into, in place of a window of the
    /// library's own (so a test opens none on a desktop).</summary>
    internal static Func<ViewOptions, View>? OwnView { get; set; }

    /// <summary>Tests only: what `Show()`/`View()` run the view with, in place of `Run()`.</summary>
    internal static Func<View, Camera>? RunOwn { get; set; }

    /// <summary>A window of the library's own.</summary>
    public View(ViewOptions? options = null) : this(options ?? new ViewOptions(), null, false) { }

    public static View Offscreen(uint width, uint height, ViewOptions? options = null) =>
        new((options ?? new ViewOptions()) with { Width = width, Height = height }, null, true);

    /// <summary>A view in a host's window; the host forwards input and resizes and calls Draw.</summary>
    public static View InWindow(ViewWindow window, ViewOptions? options = null)
    {
        if (window.Width == 0 || window.Height == 0)
            throw new ViewException("a host's window needs width and height: its client size in physical pixels");
        if (window.Kind < 1 || window.Kind > 5)
            throw new ViewException($"kind {window.Kind}: 1 (win32) to 5 (appkit)");
        if (window.Kind is >= 2 and <= 4 && window.Display == IntPtr.Zero)
            throw new ViewException($"kind {window.Kind} needs Display (the Display*, xcb_connection_t* or wl_display*)");
        return new((options ?? new ViewOptions()) with { Width = window.Width, Height = window.Height }, window, false);
    }

    private View(ViewOptions o, ViewWindow? window, bool offscreen)
    {
        var up = (o.Up ?? "z").ToLowerInvariant();
        if (up != "y" && up != "z") throw new ViewException($"up \"{o.Up}\": 'y' or 'z'");
        var surfaces = Named(SurfaceKinds, o.Surfaces, "surfaces");
        _yUp = up == "y";
        ViewLibrary.Bind();   // a view fixes the choice: the library is loaded, with its own errors, before any call
        var kind = ViewLibrary.Kind;
        var title = Marshal.StringToCoTaskMemUTF8(string.IsNullOrEmpty(o.Title) ? "Cadaclysm" : o.Title);
        try
        {
            var raw = new RawViewOptions
            {
                Size = (uint)sizeof(RawViewOptions), Surfaces = surfaces, Backend = o.Backend,
                YUp = _yUp ? 1u : 0u, Title = title, Width = o.Width, Height = o.Height, Offscreen = offscreen ? 1u : 0u,
            };
            if (window is null)
            {
                _handle = ViewNative.cadaclysm_view_create(null, &raw);
            }
            else
            {
                var w = new RawViewWindow
                {
                    Size = (uint)sizeof(RawViewWindow), Kind = window.Kind, Window = window.Window, WindowId = window.WindowId,
                    Display = window.Display, Width = window.Width, Height = window.Height,
                };
                _handle = ViewNative.cadaclysm_view_create(&w, &raw);
            }
        }
        finally
        {
            Marshal.FreeCoTaskMem(title);
        }
        if (_handle.IsInvalid)
        {
            var message = ViewNative.LastError();
            if (message.Length == 0) message = "the view library failed";
            if (message.Contains("no display"))
                message += " -- draw without a display with View.Offscreen(width, height), or use the terminal (ViewLibrary.UseTerminal())";
            throw new ViewException(message);
        }
        _own = window is null && !offscreen;
        lock (Alive) Alive.Add(new WeakReference<View>(this));
        if (_own && kind == "wgpu") lock (Open) Open.Add(this);
    }

    /// <summary>The live handle for the C call `call`, refusing another thread's, a closed view and a closed window.</summary>
    internal ViewHandle Live(string call)
    {
        if (Environment.CurrentManagedThreadId != _thread) throw new ViewException($"{call}: a view belongs to the thread that made it");
        if (_handle.IsClosed) throw new ViewException($"{call}: the view is closed");
        if (_windowClosed) throw new ViewException($"{call}: the window is closed");
        return _handle;
    }

    public bool Closed => _handle.IsClosed || _windowClosed;

    private static void Ok(bool done) { if (!done) throw ViewNative.Failure(); }

    /// <summary>A call with no result: a refusal is the library's last error (Python's _void).</summary>
    internal void Void(string call, Action<ViewHandle> body)
    {
        body(Live(call));
        var why = ViewNative.LastError();
        if (why.Length > 0) throw new ViewException(why);
    }

    private Item NewItem(uint id, object? shown)
    {
        if (id == 0) throw ViewNative.Failure();
        var item = new Item(this, id, shown);
        lock (Registry) Registry[id] = item;
        return item;
    }

    private Overlay NewOverlay(uint id, object? shown, Anchor anchor)
    {
        if (id == 0) throw ViewNative.Failure();
        var item = new Overlay(this, id, shown, anchor);
        lock (Registry) Registry[id] = item;
        return item;
    }

    // ---- checks on what is handed to C

    internal static uint Named(Dictionary<string, uint> table, string? value, string what) =>
        value is not null && table.TryGetValue(value, out var found) ? found
            : throw new ViewException($"{what} {(value is null ? "null" : $"\"{value}\"")}: one of {string.Join(", ", table.Keys.Order(StringComparer.Ordinal))}");

    /// <summary>Exactly `n` numbers, or null: C reads that many.</summary>
    internal static T[]? Exact<T>(T[]? values, int n, string what) =>
        values is not null && values.Length != n ? throw new ViewException($"{what}: {n} numbers, not {values.Length}") : values;

    /// <summary>Three or four numbers as four floats (alpha 1 where only three were given); null stays null.</summary>
    internal static float[]? Rgba(float[]? values, string what)
    {
        if (values is null) return null;
        if (values.Length != 3 && values.Length != 4) throw new ViewException($"{what}: 3 or 4 numbers, not {values.Length}");
        return new[] { values[0], values[1], values[2], values.Length > 3 ? values[3] : 1f };
    }

    /// <summary>width x height x 4 bytes in checked arithmetic: a size nobody can allocate is the wrapper's error.</summary>
    internal static long PixelBytes(ulong width, ulong height, string what)
    {
        try
        {
            return checked((long)(width * height * 4));
        }
        catch (OverflowException)
        {
            throw new ViewException($"{what}: {width} x {height} pixels is too large");
        }
    }

    // ---- showing

    /// <summary>A blacksmith Solid, a Scene, a Node, a Profile or a NurbsCurve (or a list of them), by handle.</summary>
    public Item Show(object obj, float[]? rgb = null, double tolerance = 0.05) => obj switch
    {
        Solid solid => ShowSolid(solid, tolerance, rgb),
        Scene scene => ShowScene(scene),
        Node node => ShowNode(node),
        Profile profile => ShowProfiles(profile, rgb),
        NurbsCurve curve => ShowNurbs(curve, rgb),
        IEnumerable<NurbsCurve> curves => ShowNurbs(curves, rgb),
        _ => throw new ViewException($"show: a Solid, Scene, Node, Profile or NurbsCurve, not {obj?.GetType().Name ?? "null"}"),
    };

    /// <summary><see cref="Show(object, float[], double)"/> with the colour as text (`"#rgb"`, `"#rrggbb"`, a CSS name).</summary>
    public Item Show(object obj, string rgb, double tolerance = 0.05) => Show(obj, ViewNative.Colour(rgb), tolerance);

    /// <summary><see cref="ShowSolid(Solid, double, float[], string, float?, uint[])"/> with the colour as text.</summary>
    public Item ShowSolid(Solid solid, double tolerance, string rgb, string? material = null, float? opacity = null, uint[]? faces = null) =>
        ShowSolid(solid, tolerance, ViewNative.Colour(rgb), material, opacity, faces);

    /// <summary>A blacksmith Solid by handle, read in place. `material` (1.21) "default", "plastic",
    /// "metal", "matte", "paint", "brushed" or "glass"; `opacity` 0..1 (1 opaque); `faces` the
    /// solid's face numbers to show alone, with no edges -- a trim's ghost (null: every face).
    /// Without any of the three, the 1.4 call. The item's faces are numbered as the solid numbers
    /// them.</summary>
    public Item ShowSolid(Solid solid, double tolerance = 0.05, float[]? rgb = null, string? material = null, float? opacity = null, uint[]? faces = null)
    {
        Exact(rgb, 3, "showSolid rgb");
        uint m = material is null ? 0 : MaterialOf(material);
        if (material is null && opacity is null && faces is null)
        {
            var h = Live("cadaclysm_view_show_solid");
            fixed (float* c = rgb) return NewItem(ViewNative.cadaclysm_view_show_solid(h, solid.Handle, tolerance, c), solid);
        }
        var hf = Live("cadaclysm_view_show_solid_faces");
        uint none = 0;
        fixed (float* c = rgb)
        fixed (uint* f = faces)
        {
            uint* only = faces is null ? null : faces.Length == 0 ? &none : f;
            return NewItem(ViewNative.cadaclysm_view_show_solid_faces(hf, solid.Handle, tolerance, c, m, opacity ?? 1f, only, (uint)(faces?.Length ?? 0)), solid);
        }
    }

    public Item ShowScene(Scene scene) => ShowScene(scene, scene);

    private Item ShowScene(Scene scene, object shown)
    {
        var h = Live("cadaclysm_view_show");
        return NewItem(ViewNative.cadaclysm_view_show(h, scene.Handle), shown);
    }

    /// <summary>The node's scene by handle, every node outside this one hidden.</summary>
    public Item ShowNode(Node node)
    {
        var item = ShowScene(node.Scene, node);
        var chain = new List<Node>();
        for (Node? at = node; at is not null; at = at.Parent) chain.Insert(0, at);
        IReadOnlyList<Node> level = node.Scene.Roots;
        foreach (var on in chain)
        {
            foreach (var other in level) if (other.Index != on.Index) item.SetNodeVisible(other.Index, false);
            level = on.Children;
        }
        return item;
    }

    /// <summary>`fixed` pins an empty array as NULL, which the library reads as "none" (no faces: clear
    /// them all; no transforms: the rest pose; no segments: refused). Python hands it an empty array that
    /// is not NULL, so an empty list stays an empty list here too; the count passed is still 0.</summary>
    internal static T[] NonNull<T>(T[] a) where T : unmanaged => a.Length == 0 ? new T[1] : a;

    /// <summary><see cref="ShowMesh(float[], uint[], float[], float[], float[], string, float?, float[])"/> with the colour as text.</summary>
    public Item ShowMesh(float[] positions, uint[] indices, float[]? normals, float[]? edges, string rgb, string? material = null, float? opacity = null,
        float[]? colours = null) =>
        ShowMesh(positions, indices, normals, edges, ViewNative.Colour(rgb), material, opacity, colours);

    /// <summary>Three floats a vertex, three indices a triangle; normals (one a position) and edges (six floats a segment) may be null.
    /// `material` and `opacity` (view ABI 1.40): either given, <see cref="Item.SetLook"/> right after the show (a material
    /// unset is "default", an opacity 1); a refusal there removes the item and is thrown. `colours` (view ABI 1.44): null, or
    /// three floats (RGB, 0..1) a vertex, painted over `rgb`, which stays the item's colour for a pick or a hover; a component
    /// not finite is the library's refusal.</summary>
    public Item ShowMesh(float[] positions, uint[] indices, float[]? normals = null, float[]? edges = null, float[]? rgb = null,
        string? material = null, float? opacity = null, float[]? colours = null)
    {
        if (material is not null) MaterialOf(material);
        var item = ShowMeshOnly(positions, indices, normals, edges, rgb, colours);
        if (material is null && opacity is null) return item;
        try
        {
            item.SetLook(material ?? "default", opacity ?? 1f);
        }
        catch (ViewException)
        {
            try { item.Remove(); } catch (ViewException) { }
            throw;
        }
        return item;
    }

    private Item ShowMeshOnly(float[] positions, uint[] indices, float[]? normals, float[]? edges, float[]? rgb, float[]? colours)
    {
        if (positions is null || indices is null) throw new ViewException("showMesh: positions and indices are required");
        if (normals is not null && normals.Length != positions.Length)
            throw new ViewException($"showMesh: {positions.Length / 3} positions but {normals.Length / 3} normals");
        if (edges is not null && edges.Length % 6 != 0)
            throw new ViewException($"showMesh: edges are two points a segment (6 numbers), not {edges.Length}");
        if (colours is not null && colours.Length != positions.Length)
            throw new ViewException($"showMesh: {positions.Length / 3} positions but {colours.Length} colour numbers, not three a vertex");
        Exact(rgb, 3, "showMesh rgb");
        var h = Live("cadaclysm_view_show_mesh");
        fixed (float* p = positions) fixed (uint* i = indices) fixed (float* n = normals) fixed (float* e = edges) fixed (float* c = rgb)
        fixed (float* vc = colours)
        {
            var m = new RawViewMesh
            {
                Size = (uint)sizeof(RawViewMesh), Positions = (IntPtr)p, VertexCount = (uint)positions.Length / 3, Normals = (IntPtr)n,
                Indices = (IntPtr)i, IndexCount = (uint)indices.Length, Edges = (IntPtr)e, EdgeCount = (uint)(edges?.Length ?? 0) / 6, Rgb = (IntPtr)c,
                Colours = (IntPtr)vc,
            };
            return NewItem(ViewNative.cadaclysm_view_show_mesh(h, &m), null);
        }
    }

    /// <summary>Placements and colours as the instance calls take them: sixteen doubles a placement and, where
    /// colours are given, three floats an instance (a negative first one for none of its own).</summary>
    internal static (double[] Flat, float[]? Rgb) InstancesOf(IReadOnlyList<double[]> placements, IReadOnlyList<Colour>? colours)
    {
        if (placements is null) throw new ViewException("instances: the placements, not null");
        if (colours is not null && colours.Count != placements.Count)
            throw new ViewException($"{colours.Count} colours for {placements.Count} placements: one an instance, or none");
        var flat = new double[16 * placements.Count];
        for (var k = 0; k < placements.Count; k++)
        {
            var m = placements[k] ?? throw new ViewException($"placement {k}: 16 numbers, not null");
            Exact(m, 16, $"placement {k}");
            Array.Copy(m, 0, flat, 16 * k, 16);
        }
        if (colours is null) return (flat, null);
        var rgb = new float[3 * colours.Count];
        for (var k = 0; k < colours.Count; k++)
        {
            var c = colours[k].IsNone ? null : colours[k].Rgb($"instance {k} colour");
            if (c is null) { rgb[3 * k] = -1f; continue; }
            Array.Copy(c, 0, rgb, 3 * k, 3);
        }
        return (flat, rgb);
    }

    /// <summary><see cref="ShowInstances(Item, IReadOnlyList{double[]}, IReadOnlyList{Colour})"/> by the source's id.</summary>
    public Item ShowInstances(uint source, IReadOnlyList<double[]> placements, IReadOnlyList<Colour>? colours = null)
    {
        var (flat, rgb) = InstancesOf(placements, colours);
        var h = Live("cadaclysm_view_show_instances");
        fixed (double* p = NonNull(flat)) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_instances(h, source, p, (uint)placements.Count, c), null);
    }

    /// <summary>Item `source`'s triangles drawn at each placement as one new item, uploaded once (view ABI 1.40). A
    /// placement is sixteen doubles, a column-major 4x4, world from the source's own coordinates (the source's placement
    /// is not applied: the identity draws an instance where the source was shown). `colours`: null, or one an instance --
    /// its own colour, default or "none" for none of its own (the item's colour, <see cref="Item.SetColour(float[])"/>,
    /// else the source's). The source's material and opacity are the instances' (<see cref="Item.SetLook"/>). The new
    /// item draws triangles only; the source stays shown -- hide or remove it if only the instances should draw.</summary>
    /// <remarks>The library refuses a source with no triangles (an overlay, an image, a text, points, an instanced item),
    /// a placement not finite or not invertible, and (the terminal and the render view library) instances at all.</remarks>
    public Item ShowInstances(Item source, IReadOnlyList<double[]> placements, IReadOnlyList<Colour>? colours = null) =>
        ShowInstances(source.Id, placements, colours);

    /// <summary><see cref="ShowDecal(Item, byte[], DecalOptions)"/> by the target's id.</summary>
    public Item ShowDecal(uint target, byte[] image, DecalOptions options)
    {
        if (image is null) throw new ViewException("showDecal: the image's bytes, not null");
        if (options is null) throw new ViewException("showDecal: the options, not null");
        if (options.Projection is null || !DecalProjections.TryGetValue(options.Projection, out uint projection))
            throw new ViewException($"projection: '{options.Projection}' is not 'planar' or 'cylindrical'");
        if (options.Mode is null || !DecalModes.TryGetValue(options.Mode, out uint mode))
            throw new ViewException($"mode: '{options.Mode}' is not 'overlay' or 'replace'");
        var centre = Exact(options.Centre, 3, "decal centre") ?? throw new ViewException("decal centre: 3 numbers, not null");
        var right = Exact(options.Right, 3, "decal right") ?? throw new ViewException("decal right: 3 numbers, not null");
        var up = Exact(options.Up, 3, "decal up") ?? throw new ViewException("decal up: 3 numbers, not null");
        var repeat = Exact(options.Repeat, 2, "decal repeat") ?? new[] { 1f, 1f };
        var h = Live("cadaclysm_view_show_decal");
        fixed (byte* bytes = NonNull(image)) fixed (uint* f = options.Faces is null ? null : NonNull(options.Faces))
        {
            var raw = new RawViewDecal
            {
                Size = (uint)sizeof(RawViewDecal), Image = (IntPtr)bytes, ImageLen = (uint)image.Length, Projection = projection,
                Width = options.Width, Height = options.Height, Depth = options.Depth, Mode = mode,
                Faces = (IntPtr)f, FaceCount = (uint)(options.Faces?.Length ?? 0),
            };
            for (var i = 0; i < 3; i++)
            {
                raw.Centre[i] = centre[i];
                raw.Right[i] = right[i];
                raw.Up[i] = up[i];
            }
            raw.Repeat[0] = repeat[0];
            raw.Repeat[1] = repeat[1];
            return NewItem(ViewNative.cadaclysm_view_show_decal(h, target, &raw), null);
        }
    }

    /// <summary>`image` -- the bytes of a PNG, JPEG, WebP or KTX2 file -- laid on item `target`'s faces as a new item
    /// (view ABI 1.40; see <see cref="DecalOptions"/>), in the target's material: it takes the target's placement,
    /// visibility and layer, and goes when the target goes.</summary>
    /// <remarks>A projection or mode name other than DecalOptions' is refused before the call; the library refuses a
    /// target with no surface, an empty or unreadable image, a size or axis that makes no rectangle, nothing of the
    /// target under it, and (the terminal and the render view library) decals at all, with its own reason.</remarks>
    public Item ShowDecal(Item target, byte[] image, DecalOptions options) => ShowDecal(target.Id, image, options);

    /// <summary><see cref="ShowLines(float[], float[])"/> with the colour as text.</summary>
    public Item ShowLines(float[] segments, string rgb) => ShowLines(segments, ViewNative.Colour(rgb));

    /// <summary>Six floats a segment.</summary>
    public Item ShowLines(float[] segments, float[]? rgb = null)
    {
        if (segments.Length % 6 != 0) throw new ViewException($"showLines: 6 numbers a segment, not {segments.Length}");
        Exact(rgb, 3, "showLines rgb");
        var h = Live("cadaclysm_view_show_lines");
        fixed (float* s = NonNull(segments)) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_lines(h, s, (uint)segments.Length / 6, c), null);
    }

    /// <summary>The glyph kinds, in the header's order (CADACLYSM_VIEW_GLYPH_*).</summary>
    public static readonly string[] GlyphKinds =
        { "arrow", "tick", "cross", "square", "triangle", "parallel", "perpendicular", "coincident", "tangent", "fixed", "horizontal", "vertical" };

    /// <summary><see cref="ShowGlyphs(float[], string, float, float[], float[])"/> with the colour as text.</summary>
    public Item ShowGlyphs(float[] at, string kind, float sizePt, string colour, float[]? dir = null) =>
        ShowGlyphs(at, kind, sizePt, ViewNative.Colour(colour), dir);

    /// <summary>Drafting symbols of one <paramref name="kind"/> (see <see cref="GlyphKinds"/>) at the
    /// points <paramref name="at"/> (three floats each), <paramref name="sizePt"/> points across at any
    /// zoom, in <paramref name="rgb"/> (null: the edge colour), turned to <paramref name="dir"/>
    /// (three floats a point, as projected on the screen; null: unturned). Glyph i is node i.</summary>
    public Item ShowGlyphs(float[] at, string kind, float sizePt = 12f, float[]? rgb = null, float[]? dir = null)
    {
        int code = Array.IndexOf(GlyphKinds, kind);
        if (code < 0) throw new ViewException($"show glyphs: '{kind}' is not a glyph kind ({string.Join(", ", GlyphKinds)})");
        if (at.Length % 3 != 0) throw new ViewException($"ShowGlyphs takes three numbers a point, not {at.Length}");
        if (dir is not null && dir.Length != at.Length) throw new ViewException($"ShowGlyphs has {at.Length / 3} points but {dir.Length / 3} directions");
        Exact(rgb, 3, "ShowGlyphs rgb");
        var h = Live("cadaclysm_view_show_glyphs");
        fixed (float* a = NonNull(at)) fixed (float* d = dir) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_glyphs(h, a, d, (nuint)(at.Length / 3), (uint)code, sizePt, c), null);
    }

    /// <summary><see cref="ShowPoints(float[], float[], float)"/> with the colour as text.</summary>
    public Item ShowPoints(float[] positions, string rgb, float sizePx = 8f) => ShowPoints(positions, ViewNative.Colour(rgb), sizePx);

    /// <summary>Points as three floats each: a disc <paramref name="sizePx"/> device pixels across
    /// (1 to 64) at each, in <paramref name="rgb"/> (null: the edge colour), as one item. A point
    /// does not pick. The library refuses a number that is not finite and a size outside 1..64.</summary>
    public Item ShowPoints(float[] positions, float[]? rgb = null, float sizePx = 8f)
    {
        if (positions.Length % 3 != 0) throw new ViewException($"showPoints: three numbers a point, not {positions.Length}");
        Exact(rgb, 3, "showPoints rgb");
        var h = Live("cadaclysm_view_show_points");
        fixed (float* p = NonNull(positions)) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_points(h, p, (uint)positions.Length / 3, c, sizePx), null);
    }

    private static readonly string[] ToolShapes = { "flat", "ball", "drill", "vbit", "bullnose" };

    private static double FiniteOr0(double? value, string what) =>
        value is null ? 0 : double.IsFinite(value.Value) ? value.Value : throw new ViewException($"{what}: a finite number, not {value}");

    private static void FiniteAll(double[]? values, int n, string what)
    {
        if (values is null || values.Length != n) throw new ViewException($"{what}: {n} finite numbers, not {values?.Length ?? 0}");
        foreach (var d in values) if (!double.IsFinite(d)) throw new ViewException($"{what}: {n} finite numbers");
    }

    /// <summary>A CAM job on a stock, paused at its start: `programs` in run order, the stock's two
    /// corners, the finished `part` (null: none; SetColourBy("deviation") needs it) and the options (null,
    /// or a null in them: the library's defaults). Play it with Play(). A shape is one of flat, ball,
    /// drill, vbit, bullnose; a part's positions are x y z triples and its indices whole triangles
    /// inside them. Anything wrong is refused before the library is called.</summary>
    public unsafe Machining ShowMachining(IReadOnlyList<MachiningProgram> programs, double[] stockMin, double[] stockMax,
        MachiningPart? part = null, MachiningOptions? options = null)
    {
        if (programs is null) throw new ViewException("programs: a list, not null");
        foreach (var program in programs)
        {
            var tool = program?.Tool;
            if (tool is null || tool.Shape is null) throw new ViewException("tool needs number, shape and diameter");
            if (Array.IndexOf(ToolShapes, tool.Shape) < 0) throw new ViewException($"shape '{tool.Shape}': one of {string.Join(", ", ToolShapes)}");
            if (program!.Gcode is null) throw new ViewException("a program needs its gcode, not null");
            if (program.Gcode.Contains('\0')) throw new ViewException("a program's G-code cannot hold a NUL character (the C string ends there)");
            FiniteAll(new[] { tool.Diameter, tool.FluteLength, tool.Angle, tool.CornerRadius }, 4, "tool diameter, flute length, angle and corner radius");
        }
        FiniteAll(stockMin, 3, "stock min");
        FiniteAll(stockMax, 3, "stock max");
        var o = options ?? new MachiningOptions();
        double cell = FiniteOr0(o.Cell, "cell"), tolerance = FiniteOr0(o.Tolerance, "tolerance"),
            skin = FiniteOr0(o.Skin, "skin"), rapidRate = FiniteOr0(o.RapidRate, "rapid_rate");
        var positions = part?.Positions ?? Array.Empty<float>();
        var indices = part?.Indices ?? Array.Empty<uint>();
        if (part is not null)
        {
            if (positions.Length % 3 != 0) throw new ViewException($"part positions: {positions.Length} numbers is not a whole number of x y z triples");
            foreach (var f in positions) if (!float.IsFinite(f)) throw new ViewException("part positions: finite numbers");
            if (indices.Length % 3 != 0) throw new ViewException($"part indices: {indices.Length} is not a whole number of triangles");
            uint top = 0;
            foreach (var k in indices) if (k > top) top = k;
            if (indices.Length > 0 && top >= (uint)(positions.Length / 3)) throw new ViewException($"part indices: {top} is past the last of {positions.Length / 3} vertices");
        }
        var h = Live("cadaclysm_view_show_machining");
        var n = programs.Count;
        var texts = new IntPtr[n];
        var list = new RawViewProgram[Math.Max(n, 1)];
        try
        {
            for (var k = 0; k < n; k++)
            {
                var tool = programs[k].Tool;
                texts[k] = Marshal.StringToCoTaskMemUTF8(programs[k].Gcode);
                list[k] = new RawViewProgram
                {
                    Size = (uint)sizeof(RawViewProgram), ToolNumber = tool.Number, ToolShape = (uint)Array.IndexOf(ToolShapes, tool.Shape),
                    ToolDiameter = tool.Diameter, ToolFluteLength = tool.FluteLength, ToolAngle = tool.Angle, ToolCornerRadius = tool.CornerRadius,
                    Gcode = texts[k],
                };
            }
            var raw = new RawViewMachining { Size = (uint)sizeof(RawViewMachining), ProgramCount = (uint)n,
                Cell = cell, Tolerance = tolerance, Skin = skin, RapidRate = rapidRate, SkinSet = o.Skin is null ? 0u : 1u };
            for (var k = 0; k < 3; k++) { raw.StockMin[k] = stockMin[k]; raw.StockMax[k] = stockMax[k]; }
            fixed (RawViewProgram* programsPtr = list) fixed (float* pp = NonNull(positions)) fixed (uint* ip = NonNull(indices))
            {
                raw.Programs = n == 0 ? IntPtr.Zero : (IntPtr)programsPtr;
                if (part is not null)
                {
                    raw.PartPositions = (IntPtr)pp; raw.PartIndices = (IntPtr)ip;
                    raw.PartVertexCount = (uint)(positions.Length / 3); raw.PartIndexCount = (uint)indices.Length;
                }
                var id = ViewNative.cadaclysm_view_show_machining(h, &raw);
                if (id == 0) throw ViewNative.Failure();
                var shown = new Machining(this, id);
                lock (Registry) Registry[id] = shown;
                return shown;
            }
        }
        finally { foreach (var t in texts) if (t != IntPtr.Zero) Marshal.FreeCoTaskMem(t); }
    }

    // ---- the timeline (1.7): one per view, shared by whatever it shows

    /// <summary>Plays an <see cref="Animation"/> on the view's timeline (view ABI 1.27) over the items and nodes
    /// <paramref name="bindings"/> name, and returns the new track's id (1 or more). The view plays its own copy,
    /// so the animation may be disposed at once. It does not start playing: <see cref="Play"/> and
    /// <see cref="Seek"/> move the clock. A null animation, an unknown item or node and a target bound twice are
    /// refused with the library's text; a null binding and a null or NUL-holding target are refused before it.</summary>
    public uint PlayAnimation(Animation? animation, IEnumerable<AnimationBinding> bindings)
    {
        ArgumentNullException.ThrowIfNull(bindings);
        var list = bindings.ToList();
        var targets = new IntPtr[list.Count];
        try
        {
            var raw = new RawViewAnimationBinding[Math.Max(list.Count, 1)];
            for (var k = 0; k < list.Count; k++)
            {
                var b = list[k] ?? throw new ViewException($"binding {k}: is null");
                if (b.Target is null) throw new ViewException($"binding {k}: the target is null");
                if (b.Target.Contains('\0')) throw new ViewException($"binding {k}: the target holds a NUL");
                targets[k] = Marshal.StringToCoTaskMemUTF8(b.Target);
                raw[k] = new RawViewAnimationBinding { Target = targets[k], Item = b.Item, Node = b.Node ?? AllNodes };
            }
            var h = Live("cadaclysm_view_play_animation");
            var animationHandle = animation is null ? IntPtr.Zero : animation.Handle.DangerousGetHandle();
            fixed (RawViewAnimationBinding* r = raw)
            {
                var track = ViewNative.cadaclysm_view_play_animation(h, animationHandle, list.Count == 0 ? null : r, (uint)list.Count);
                GC.KeepAlive(animation);
                if (track == 0) throw ViewNative.Failure();
                return track;
            }
        }
        finally
        {
            foreach (var t in targets) if (t != IntPtr.Zero) Marshal.FreeCoTaskMem(t);
        }
    }

    /// <summary>The binding value that names the item itself rather than a node of it (CADACLYSM_VIEW_ALL_NODES).</summary>
    internal const uint AllNodes = 0xFFFFFFFF;

    /// <summary>Takes an animation track off the timeline (view ABI 1.27), putting back what it drove; a track no
    /// animation played is refused ("timeline_remove: no track N").</summary>
    public void RemoveTrack(uint track) => Ok(ViewNative.cadaclysm_view_timeline_remove(Live("cadaclysm_view_timeline_remove"), track));

    /// <summary>Play the timeline at `speed` times real time, from where it is (from the start once it has ended).</summary>
    public void Play(double speed = 1) => Ok(ViewNative.cadaclysm_view_timeline_play(Live("cadaclysm_view_timeline_play"), speed));

    public void Pause() => Ok(ViewNative.cadaclysm_view_timeline_pause(Live("cadaclysm_view_timeline_pause")));

    /// <summary>Set the clock, clamped to [0, Duration]; the next draw shows it.</summary>
    public void Seek(double seconds) => Ok(ViewNative.cadaclysm_view_timeline_seek(Live("cadaclysm_view_timeline_seek"), seconds));

    /// <summary>Whether the timeline starts over at its end.</summary>
    public void SetLoop(bool on = true) => Ok(ViewNative.cadaclysm_view_timeline_set_loop(Live("cadaclysm_view_timeline_set_loop"), on));

    /// <summary>Seconds into the timeline, as of the last draw.</summary>
    public double Time => ViewNative.cadaclysm_view_timeline_time(Live("cadaclysm_view_timeline_time"));

    /// <summary>The timeline's length in seconds; 0 with nothing to play.</summary>
    public double Duration => ViewNative.cadaclysm_view_timeline_duration(Live("cadaclysm_view_timeline_duration"));

    public bool Playing => ViewNative.cadaclysm_view_timeline_playing(Live("cadaclysm_view_timeline_playing"));

    /// <summary>What the timeline is doing, one line a track (for example "move 3 of 9 ..."); empty with no tracks.</summary>
    public unsafe IReadOnlyList<string> Status()
    {
        var h = Live("cadaclysm_view_timeline_status");
        var n = ViewNative.cadaclysm_view_timeline_status(h, null, 0);
        while (n != 0)
        {
            var buf = new byte[(int)n + 1];
            nuint got;
            fixed (byte* b = buf) got = ViewNative.cadaclysm_view_timeline_status(h, b, (nuint)buf.Length);
            if (got < (nuint)buf.Length)
            {
                if (got == 0) return Array.Empty<string>();
                return System.Text.Encoding.UTF8.GetString(buf, 0, (int)got).Split('\n');
            }
            n = got;   // the line grew between the two calls: ask again with room for it
        }
        return Array.Empty<string>();
    }

    /// <summary><see cref="ShowCurves(float[], float[])"/> with the colour as text.</summary>
    public Item ShowCurves(float[] beziers, string rgb) => ShowCurves(beziers, ViewNative.Colour(rgb));

    /// <summary>Sixteen floats a rational cubic: four control points as x, y, z, w.</summary>
    public Item ShowCurves(float[] beziers, float[]? rgb = null)
    {
        if (beziers.Length % 16 != 0) throw new ViewException($"showCurves: 16 numbers a curve, not {beziers.Length}");
        Exact(rgb, 3, "showCurves rgb");
        var h = Live("cadaclysm_view_show_curves");
        fixed (float* b = NonNull(beziers)) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_curves(h, b, (uint)beziers.Length / 16, c), null);
    }

    /// <summary>Profiles drawn exact as their curves in their plane at z = 0: one item in <paramref name="rgb"/> (else the curve colour).</summary>
    public Item ShowProfiles(IEnumerable<Profile> profiles, float[]? rgb = null)
    {
        var beziers = new List<double>();
        var segments = new List<uint>();
        var counts = new List<uint>();
        foreach (var p in profiles ?? throw new ViewException("showProfiles: profiles, not null"))
        {
            if (p is null) throw new ViewException("showProfiles: a profile, not null");
            var b = p.Beziers();
            beziers.AddRange(b);
            segments.AddRange(p.BezierSegments());
            counts.Add((uint)(b.Length / 16));
        }
        if (counts.Count == 0) throw new ViewException("showProfiles: no profiles");
        Exact(rgb, 3, "showProfiles rgb");
        var h = Live("cadaclysm_view_show_profiles");
        var bz = beziers.ToArray();
        var sg = segments.ToArray();
        var pc = counts.ToArray();
        fixed (double* b = bz) fixed (uint* s = sg) fixed (uint* n = pc) fixed (float* c = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_profiles(h, b, (uint)sg.Length, s, n, (uint)pc.Length, c), null);
    }

    /// <summary>One kernel NurbsCurve drawn exact, as one item in <paramref name="rgb"/> (else the curve colour).</summary>
    public Item ShowNurbs(NurbsCurve curve, float[]? rgb = null) =>
        ShowNurbs(new[] { curve ?? throw new ViewException("ShowNurbs takes NURBS curves") }, rgb);

    /// <summary><see cref="ShowNurbs(NurbsCurve, float[])"/> with the colour as text.</summary>
    public Item ShowNurbs(NurbsCurve curve, string rgb) => ShowNurbs(curve, ViewNative.Colour(rgb));

    /// <summary><see cref="ShowNurbs(IEnumerable{NurbsCurve}, float[])"/> with the colour as text.</summary>
    public Item ShowNurbs(IEnumerable<NurbsCurve> curves, string rgb) => ShowNurbs(curves, ViewNative.Colour(rgb));

    /// <summary>Kernel NurbsCurves drawn exact, as one item in one colour. Curve i is node i; a pick's
    /// <see cref="Pick.Segment"/> is the Bezier piece hit and <see cref="Pick.T"/> the curve parameter there.</summary>
    public Item ShowNurbs(IEnumerable<NurbsCurve> curves, float[]? rgb = null)
    {
        var degrees = new List<uint>();
        var counts = new List<uint>();
        var controls = new List<double>();
        var knots = new List<double>();
        foreach (var c in curves ?? throw new ViewException("ShowNurbs takes NURBS curves"))
        {
            if (c is null) throw new ViewException("ShowNurbs takes NURBS curves");
            var pts = c.ControlPoints;
            var w = c.Weights;
            degrees.Add((uint)c.Degree);
            counts.Add((uint)pts.Length);
            for (var i = 0; i < pts.Length; i++)
            {
                controls.Add(pts[i].X); controls.Add(pts[i].Y); controls.Add(pts[i].Z); controls.Add(w[i]);
            }
            knots.AddRange(c.Knots);
        }
        if (degrees.Count == 0) throw new ViewException("ShowNurbs: no curves");
        Exact(rgb, 3, "ShowNurbs rgb");
        var h = Live("cadaclysm_view_show_nurbs");
        var d = degrees.ToArray();
        var n = counts.ToArray();
        var cp = controls.ToArray();
        var kn = knots.ToArray();
        fixed (uint* dp = d) fixed (uint* np = n) fixed (double* cpp = cp) fixed (double* kp = kn) fixed (float* col = rgb)
            return NewItem(ViewNative.cadaclysm_view_show_nurbs(h, dp, np, (uint)d.Length, cpp, kp, col), null);
    }

    /// <summary><see cref="ShowProfiles(IEnumerable{Profile}, float[])"/> with the colour as text.</summary>
    public Item ShowProfiles(IEnumerable<Profile> profiles, string rgb) => ShowProfiles(profiles, ViewNative.Colour(rgb));

    /// <summary><see cref="ShowProfiles(IEnumerable{Profile}, float[])"/> for one profile.</summary>
    public Item ShowProfiles(Profile profile, float[]? rgb = null) => ShowProfiles(new[] { profile ?? throw new ViewException("showProfiles: a profile, not null") }, rgb);

    /// <summary><see cref="ShowProfiles(Profile, float[])"/> with the colour as text.</summary>
    public Item ShowProfiles(Profile profile, string rgb) => ShowProfiles(new[] { profile ?? throw new ViewException("showProfiles: a profile, not null") }, rgb);

    /// <summary>`corners`: twelve floats, bottom-left, bottom-right, top-right, top-left; rgba rows from the top, w * h * 4 bytes.</summary>
    public Item ShowImage(float[] corners, byte[] rgba, uint width, uint height, float opacity = 1)
    {
        if (corners is null || corners.Length != 12) throw new ViewException($"showImage: corners are 12 numbers, not {corners?.Length ?? 0}");
        var need = PixelBytes(width, height, "showImage");
        if (need != rgba.Length) throw new ViewException($"showImage: {width} x {height} pixels need {need} bytes (w * h * 4), not {rgba.Length}");
        var h = Live("cadaclysm_view_show_image");
        fixed (byte* px = rgba)
        {
            var img = new RawViewImage { Size = (uint)sizeof(RawViewImage), Rgba = (IntPtr)px, Width = width, Height = height, Opacity = opacity };
            for (var k = 0; k < 12; k++) img.Corners[k] = corners[k];
            return NewItem(ViewNative.cadaclysm_view_show_image(h, &img), null);
        }
    }

#pragma warning disable CS0618 // the obsolete ...Text properties are still honoured, and win, for one release
    /// <summary>The text's colour: ColourText where set, else Colour, else white.</summary>
    private static float[] TextRgb(TextOptions o, string what) =>
        o.ColourText is not null ? ViewNative.Colour(o.ColourText)!
            : global::Cadaclysm.Views.Colour.Given(o.Colour) ? o.Colour!.Value.Rgb(what)! : ViewNative.Colour("white")!;

    /// <summary>The text's box: BoxText where set, else Box; null for none.</summary>
    private static float[]? TextBox(TextOptions o, string what) =>
        o.BoxText is not null ? ViewNative.Rgba(o.BoxText) : global::Cadaclysm.Views.Colour.Given(o.Box) ? o.Box!.Value.Rgba(what) : null;

    /// <summary>An overlay style's fill and stroke, by the outline rule (see <see cref="OverlayStyle"/>):
    /// the stroke where given ("none": none), else `own`, else white; the fill only where given.</summary>
    private static (float[]? Fill, float[]? Stroke) OverlayPaint(OverlayStyle s, float[]? own)
    {
        Colour? fillGiven = s.FillText is not null ? s.FillText : s.Fill;
        Colour? strokeGiven = s.StrokeText is not null ? s.StrokeText : s.Stroke;
        var fill = global::Cadaclysm.Views.Colour.Given(fillGiven) ? fillGiven!.Value.Rgba("showOverlay fill") : null;
        var stroke = global::Cadaclysm.Views.Colour.Given(strokeGiven) ? strokeGiven!.Value.Rgba("showOverlay stroke") : own ?? new[] { 1f, 1f, 1f, 1f };
        if (fill is null && stroke is null) throw new ViewException("showOverlay: neither a fill nor a stroke");
        return (fill, stroke);
    }
#pragma warning restore CS0618

    /// <summary>Text shown as one item (cadaclysm_view_show_text): a label anchored to <paramref name="at"/>, or world text.</summary>
    public Item ShowText(string text, float[] at, TextOptions? options = null)
    {
        var o = options ?? new TextOptions();
        uint mode = Named(TextModes, o.Mode, "mode"), align = Named(Aligns, o.Align, "align");
        if (at is null || at.Length != 3) throw new ViewException($"showText at: 3 numbers, not {at?.Length ?? 0}");
        var rgb = TextRgb(o, "showText colour");
        var right = Exact(o.Right, 3, "showText right");
        var up = Exact(o.Up, 3, "showText up");
        var offset = Exact(o.Offset, 2, "showText offset");
        var box = TextBox(o, "showText box");
        var h = Live("cadaclysm_view_show_text");
        IntPtr utf8 = Marshal.StringToCoTaskMemUTF8(ViewNative.TextOf(text));
        try
        {
            var t = new RawViewText { Size = (uint)sizeof(RawViewText), Text = utf8, Mode = mode, Height = o.Size, Align = align,
                                      BoxPadding = o.Padding, OnTop = o.OnTop ? 1u : 0u, Font = o.Font };
            for (int k = 0; k < 3; k++)
            {
                t.At[k] = at[k];
                t.Rgb[k] = rgb[k];
                if (right is not null) t.Right[k] = right[k];
                if (up is not null) t.Up[k] = up[k];
            }
            if (offset is not null) { t.Offset[0] = offset[0]; t.Offset[1] = offset[1]; }
            if (box is not null) for (int k = 0; k < 4; k++) t.BoxRgba[k] = box[k];
            return NewItem(ViewNative.cadaclysm_view_show_text(h, &t), null);
        }
        finally { Marshal.FreeCoTaskMem(utf8); }
    }

    // ---- overlays (1.24): a HUD over the whole window

    /// <summary>A 2D shape over the window: `shape` in pixels (one profile unit a pixel, y up), its
    /// origin hung `x`, `y` pixels inward from `anchor` -- stroked, in its own colour or white, and its
    /// closed loops filled (holes cut, even-odd) only where the style gives a fill (<see cref="OverlayStyle"/>).
    /// Drawn after everything else, never
    /// moved by the camera, kept in place as the window resizes; a click on it picks it
    /// (<see cref="Pick.Overlay"/>) and nothing beneath.</summary>
    public Overlay ShowOverlay(Profile shape, Anchor anchor, float x, float y, OverlayStyle? style = null) =>
        ShowOverlay(new[] { shape }, anchor, x, y, style);

    /// <summary>Several profiles as one overlay -- a crosshair's two strokes, a frame's two loops: their
    /// fills together by the even-odd rule. The stroke falls back on the first coloured profile's colour.</summary>
    public Overlay ShowOverlay(IEnumerable<Profile> shapes, Anchor anchor, float x, float y, OverlayStyle? style = null)
    {
        var list = shapes?.ToList() ?? throw new ViewException("showOverlay: shapes, not null");
        if (list.Count == 0) throw new ViewException("showOverlay: at least one profile");
        var beziers = list.SelectMany(p => p.Beziers()).Select(v => (float)v).ToArray();
        var own = list.Select(p => p.Colour).FirstOrDefault(c => c is not null);
        var ownRgba = own is null ? null : new[] { (float)own[0], (float)own[1], (float)own[2], 1f };
        return ShowOverlayCurves(beziers, ownRgba, anchor, x, y, style, list.Count == 1 ? list[0] : list);
    }

    /// <summary>Rational cubic Beziers, sixteen floats each (x, y, z, w per control point, z not read: a
    /// profile's <see cref="Profile.Beziers"/>), in pixels, as one overlay: loops split where a curve
    /// does not start where the last ended, closed where one ends where it started.</summary>
    public Overlay ShowOverlay(float[] beziers, Anchor anchor, float x, float y, OverlayStyle? style = null) =>
        ShowOverlayCurves(beziers, null, anchor, x, y, style, null);

    private Overlay ShowOverlayCurves(float[] beziers, float[]? own, Anchor anchor, float x, float y, OverlayStyle? style, object? shown)
    {
        if (beziers is null || beziers.Length == 0 || beziers.Length % 16 != 0)
            throw new ViewException($"showOverlay: 16 numbers a curve, at least one, not {beziers?.Length ?? 0}");
        var s = style ?? new OverlayStyle();
        var (fill, stroke) = OverlayPaint(s, own);
        var h = Live("cadaclysm_view_show_overlay");
        fixed (float* b = beziers)
        {
            var raw = new RawViewOverlay
            {
                Size = (uint)sizeof(RawViewOverlay), Anchor = (uint)anchor, Beziers = (IntPtr)b, CurveCount = (uint)(beziers.Length / 16),
                Order = s.Order, HasFill = fill is null ? 0u : 1u, HasStroke = stroke is null ? 0u : 1u, StrokeWidth = s.StrokeWidth,
            };
            raw.Offset[0] = x;
            raw.Offset[1] = y;
            for (var k = 0; k < 4; k++)
            {
                if (fill is not null) raw.FillRgba[k] = fill[k];
                if (stroke is not null) raw.StrokeRgba[k] = stroke[k];
            }
            return NewOverlay(ViewNative.cadaclysm_view_show_overlay(h, &raw), shown, anchor);
        }
    }

    /// <summary>Text over the window: its box hangs from `anchor` by the same point (its top-right corner
    /// for TopRight), `x`, `y` pixels inward -- the box's padding included where it has one. `options`
    /// as <see cref="ShowText"/>'s, in pixels; its Mode, Align, OnTop, Right and Up are not read.
    /// <see cref="Item.SetText"/> changes it cheaply (a frame counter).</summary>
    public Overlay ShowOverlayText(string text, Anchor anchor, float x, float y, TextOptions? options = null, int order = 0)
    {
        var o = options ?? new TextOptions();
        var rgb = TextRgb(o, "showOverlayText colour");
        var box = TextBox(o, "showOverlayText box");
        var h = Live("cadaclysm_view_show_text");
        IntPtr utf8 = Marshal.StringToCoTaskMemUTF8(ViewNative.TextOf(text));
        try
        {
            var t = new RawViewText { Size = (uint)sizeof(RawViewText), Text = utf8, Mode = TextScreen, Height = o.Size, Align = (uint)anchor,
                                      BoxPadding = o.Padding, OnTop = 1, Font = o.Font, Order = order };
            for (int k = 0; k < 3; k++) t.Rgb[k] = rgb[k];
            t.Offset[0] = x;
            t.Offset[1] = y;
            if (box is not null) for (int k = 0; k < 4; k++) t.BoxRgba[k] = box[k];
            return NewOverlay(ViewNative.cadaclysm_view_show_text(h, &t), text, anchor);
        }
        finally { Marshal.FreeCoTaskMem(utf8); }
    }

    internal static uint RampOf(string? ramp, string what) => Named(Ramps, ramp?.Replace('_', '-'), $"{what}: ramp");

    /// <summary>The colour (r, g, b in 0..1) `value` takes on `ramp` ("rainbow", "viridis", "grey", "cool-warm") from `low`,
    /// the ramp's start, to `high`, its end (view ABI 1.45) -- what <see cref="ShowFeMesh"/> paints a node of that value. Past
    /// the range clamped, NaN grey, `low == high` the ramp's middle. No view needed: it binds the library as a view does. An
    /// unknown ramp, or a range not finite or reversed, is refused.</summary>
    public static float[] RampColour(float value, float low, float high, string ramp = "rainbow")
    {
        uint code = RampOf(ramp, "rampColour");
        ViewLibrary.Bind();
        var rgb = new float[3];
        fixed (float* c = rgb)
            if (!ViewNative.cadaclysm_view_ramp_colour(code, low, high, value, c)) throw ViewNative.Failure();
        return rgb;
    }

    /// <summary>A finite-element mesh (view ABI 1.45, OCCT's MeshVS): `nodes` three floats a node, `elements` its elements'
    /// node numbers, element after element, of `kind` ("tri3", "quad4", "tet4", "hex8", "wedge6", "pyramid5", numbered as
    /// VTK's linear cells, or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved) -- or
    /// <see cref="FeMeshOptions.Kinds"/>, one an element. Its outer faces are drawn (a volume
    /// element's where no other element shares them), coloured as `options` says. A <see cref="FeMesh"/> whose Range is the
    /// range used, for <see cref="ShowColourScale"/> to match. The library refuses where it draws no vertex colours (the
    /// render view library) and a node number past the last, in its own words.</summary>
    public FeMesh ShowFeMesh(float[] nodes, uint[] elements, string kind = "tri3", FeMeshOptions? options = null)
    {
        var o = options ?? new FeMeshOptions();
        const string what = "showFeMesh";
        if (o.Values is not null && o.ElementValues is not null) throw new ViewException($"{what}: give values a node or elementValues, not both");
        if (nodes is null || nodes.Length == 0 || nodes.Length % 3 != 0) throw new ViewException($"{what}: nodes is three numbers a node, not {nodes?.Length ?? 0}");
        if (elements is null) throw new ViewException($"{what}: elements, not null");
        uint nodeCount = (uint)(nodes.Length / 3), elementCount, elementKind = 0;
        uint[]? kinds = null;
        uint ramp = RampOf(o.Ramp, what);
        if (o.Kinds is not null)
        {
            kinds = new uint[o.Kinds.Length];
            for (int i = 0; i < kinds.Length; i++) kinds[i] = Named(FeKinds, o.Kinds[i], $"{what}: element kind");
            elementCount = (uint)kinds.Length;
        }
        else
        {
            elementKind = Named(FeKinds, kind, $"{what}: element kind");
            int per = FeNodes[elementKind];
            if (elements.Length == 0 || elements.Length % per != 0)
                throw new ViewException($"{what}: {elements.Length} node numbers are no whole {kind} elements of {per}");
            elementCount = (uint)(elements.Length / per);
        }
        if (o.Values is not null && o.Values.Length != nodeCount) throw new ViewException($"{what}: {o.Values.Length} values for {nodeCount} nodes");
        if (o.ElementValues is not null && o.ElementValues.Length != elementCount)
            throw new ViewException($"{what}: {o.ElementValues.Length} element values for {elementCount} elements");
        if (o.Range is not null)
        {
            Exact(o.Range, 2, $"{what} range");
            if (!(o.Range[0] < o.Range[1])) throw new ViewException($"{what}: range {o.Range[0]}..{o.Range[1]}: the smaller first, not equal");
        }
        if (o.Displacements is not null && o.Displacements.Length != nodes.Length)
            throw new ViewException($"{what}: {o.Displacements.Length} displacement numbers for {nodeCount} nodes, not three a node");
        if (!(o.DeformScale >= 0) || float.IsInfinity(o.DeformScale))
            throw new ViewException($"{what}: deformScale {o.DeformScale}: 0 (auto) or more, not negative");
        if (o.Bands > 256) throw new ViewException($"{what}: {o.Bands} bands: 0 (smooth) to 256");
        var h = Live("cadaclysm_view_show_fe_mesh");
        var range = new float[2];
        fixed (float* n = nodes) fixed (uint* e = NonNull(elements)) fixed (uint* k = kinds is null ? null : NonNull(kinds))
        fixed (float* v = o.Values) fixed (float* ev = o.ElementValues) fixed (float* r = range)
        fixed (float* d = o.Displacements)
        {
            var m = new RawViewFeMesh
            {
                Size = (uint)sizeof(RawViewFeMesh), NodeCount = nodeCount, Nodes = (IntPtr)n, Elements = (IntPtr)e,
                ElementCount = elementCount, ElementKind = elementKind, ElementKinds = (IntPtr)k, Values = (IntPtr)v,
                ElementValues = (IntPtr)ev, Ramp = ramp, Edges = o.Edges ? 1u : 0u, Displacements = (IntPtr)d,
                DeformScale = o.DeformScale, Bands = o.Bands,
            };
            if (o.Range is not null) { m.Range[0] = o.Range[0]; m.Range[1] = o.Range[1]; }
            uint id = ViewNative.cadaclysm_view_show_fe_mesh(h, &m, r);
            if (id == 0) throw ViewNative.Failure();
            var item = new FeMesh(this, id, range[0], range[1]);
            lock (Registry) Registry[id] = item;
            return item;
        }
    }

    /// <summary>A vector a point as arrows (view ABI 1.45, OCCT's MeshVS_VectorPrsBuilder): from each of `points` (three
    /// floats a point) along its one of `vectors` (as many), `|v| * Scale` long, each in the colour its magnitude takes on
    /// the ramp -- or all in one colour -- as `options` says. A zero or NaN vector draws nothing. A <see cref="FeMesh"/>
    /// whose Range is the magnitudes' range used, for <see cref="ShowColourScale"/> to match. The library refuses where
    /// it draws no vertex colours (the render view library), in its own words.</summary>
    public FeMesh ShowFeVectors(float[] points, float[] vectors, FeVectorsOptions? options = null)
    {
        var o = options ?? new FeVectorsOptions();
        const string what = "showFeVectors";
        if (points is null || points.Length == 0 || points.Length % 3 != 0) throw new ViewException($"{what}: points is three numbers a point, not {points?.Length ?? 0}");
        int n = vectors?.Length ?? 0;
        if (n != points.Length) throw new ViewException($"{what}: {n / 3} vectors for {points.Length / 3} points");
        uint ramp = RampOf(o.Ramp, what);
        if (o.Colour is not null && o.ColourName is not null) throw new ViewException($"{what}: give Colour or ColourName, not both");
        var rgb = o.ColourName is not null ? ViewNative.Colour(o.ColourName) : Exact(o.Colour, 3, $"{what} colour");
        if (!(o.Scale >= 0) || float.IsInfinity(o.Scale)) throw new ViewException($"{what}: scale {o.Scale}: 0 (auto) or more, not negative");
        if (o.Range is not null)
        {
            Exact(o.Range, 2, $"{what} range");
            if (!(o.Range[0] < o.Range[1])) throw new ViewException($"{what}: range {o.Range[0]}..{o.Range[1]}: the smaller first, not equal");
        }
        var h = Live("cadaclysm_view_show_fe_vectors");
        var range = new float[2];
        fixed (float* p = points) fixed (float* d = vectors) fixed (float* r = range)
        {
            var m = new RawViewFeVectors
            {
                Size = (uint)sizeof(RawViewFeVectors), PointCount = (uint)(points.Length / 3), Points = (IntPtr)p,
                Vectors = (IntPtr)d, Ramp = ramp, HasRgb = rgb is null ? 0u : 1u, Scale = o.Scale,
            };
            if (rgb is not null) { m.Rgb[0] = rgb[0]; m.Rgb[1] = rgb[1]; m.Rgb[2] = rgb[2]; }
            if (o.Range is not null) { m.Range[0] = o.Range[0]; m.Range[1] = o.Range[1]; }
            uint id = ViewNative.cadaclysm_view_show_fe_vectors(h, &m, r);
            if (id == 0) throw ViewNative.Failure();
            var item = new FeMesh(this, id, range[0], range[1]);
            lock (Registry) Registry[id] = item;
            return item;
        }
    }

    /// <summary>A colour scale over the window (view ABI 1.45, OCCT's AIS_ColorScale): the ramp's bar, `low` at its bottom
    /// and `high` at its top (a <see cref="FeMesh.Range"/>), values beside it and a title over it, white on a dark box hung
    /// `x`, `y` pixels inward from `anchor`. An <see cref="Overlay"/>: moved and removed as one. The library refuses where it
    /// draws no overlay images (the terminal and render view libraries).</summary>
    public Overlay ShowColourScale((float Low, float High) range, Anchor anchor = Anchor.TopRight, float x = 0, float y = 0,
        ColourScaleOptions? options = null)
    {
        var o = options ?? new ColourScaleOptions();
        const string what = "showColourScale";
        Exact(o.Bar, 2, $"{what} bar");
        uint ramp = RampOf(o.Ramp, what);
        var h = Live("cadaclysm_view_show_colour_scale");
        IntPtr title = o.Title is null ? IntPtr.Zero : Marshal.StringToCoTaskMemUTF8(ViewNative.TextOf(o.Title));
        try
        {
            var s = new RawViewColourScale
            {
                Size = (uint)sizeof(RawViewColourScale), Ramp = ramp, Anchor = (uint)anchor, Labels = o.Labels,
                TextHeight = o.TextSize, Order = o.Order, Title = title, Bands = o.Bands,
            };
            s.Range[0] = range.Low;
            s.Range[1] = range.High;
            s.Offset[0] = x;
            s.Offset[1] = y;
            if (o.Bar is not null) { s.Bar[0] = o.Bar[0]; s.Bar[1] = o.Bar[1]; }
            return NewOverlay(ViewNative.cadaclysm_view_show_colour_scale(h, &s), null, anchor);
        }
        finally { if (title != IntPtr.Zero) Marshal.FreeCoTaskMem(title); }
    }

    /// <summary>The view cube's faces by name (CADACLYSM_VIEW_CUBE_*, 1.45).</summary>
    internal static readonly Dictionary<string, uint> CubeFaces = new()
    {
        ["top"] = 1, ["bottom"] = 2, ["front"] = 3, ["back"] = 4, ["right"] = 5, ["left"] = 6,
    };

    private Overlay ShowOrientation(string call, Anchor anchor, float x, float y, float side, int order)
    {
        var h = Live(call);
        var s = new RawViewOrientation { Size = (uint)sizeof(RawViewOrientation), Anchor = (uint)anchor, Side = side, Order = order };
        s.Offset[0] = x;
        s.Offset[1] = y;
        uint id = call == "cadaclysm_view_show_view_cube" ? ViewNative.cadaclysm_view_show_view_cube(h, &s)
            : ViewNative.cadaclysm_view_show_trihedron(h, &s);
        return NewOverlay(id, null, anchor);
    }

    /// <summary>A view cube over the window (view ABI 1.45, OCCT's AIS_ViewCube): a cube in the world's axes, each face
    /// named, turning with the camera, `side` pixels square (0: 96) hung `x`, `y` pixels inward from `anchor`. A pick over
    /// one of its faces answers the cube's id with `Overlay` true and `Face` the face (a <see cref="CubeFace"/>; pass it to
    /// <see cref="AimCubeFace(uint)"/>); beside its faces a pick goes through. An <see cref="Overlay"/>: moved and removed
    /// as one. The library refuses where it draws no overlay images (the terminal and render view libraries).</summary>
    public Overlay ShowViewCube(Anchor anchor = Anchor.TopRight, float x = 0, float y = 0, float side = 0, int order = 0) =>
        ShowOrientation("cadaclysm_view_show_view_cube", anchor, x, y, side, order);

    /// <summary>The world's axes over the window (view ABI 1.45, OCCT's AIS_Trihedron as a corner widget): X red, Y green,
    /// Z blue, turning with the camera, `side` pixels square (0: 80) hung `x`, `y` pixels inward from `anchor`. A pick goes
    /// through it. An <see cref="Overlay"/>. The library refuses where it draws no overlay images.</summary>
    public Overlay ShowTrihedron(Anchor anchor = Anchor.BottomLeft, float x = 0, float y = 0, float side = 0, int order = 0) =>
        ShowOrientation("cadaclysm_view_show_trihedron", anchor, x, y, side, order);

    /// <summary>Viewport 0's camera turned to look square into view cube face `face` (view ABI 1.45). A camera that cannot
    /// be aimed (a fixed one) is refused.</summary>
    public void AimCubeFace(CubeFace face) => AimCubeFace((uint)face);

    /// <summary>As <see cref="AimCubeFace(CubeFace)"/> with the number a pick over the cube answered in `Face`; a number
    /// past the six is the library's refusal.</summary>
    public void AimCubeFace(uint face) => Ok(ViewNative.cadaclysm_view_aim_cube_face(Live("cadaclysm_view_aim_cube_face"), face));

    /// <summary>As <see cref="AimCubeFace(CubeFace)"/> with the face's name ("top", "front", ...); an unknown name is
    /// refused before the library.</summary>
    public void AimCubeFace(string name) => AimCubeFace(Named(CubeFaces, name, "aimCubeFace: face"));

    /// <summary>An image over the window: `rgba` (width x height x 4 bytes, rows from the top, straight
    /// alpha), its box hanging from `anchor` by the same point, `x`, `y` pixels inward, drawn `drawWidth`
    /// x `drawHeight` pixels (0: its own size) at `opacity`.</summary>
    public Overlay ShowOverlayImage(byte[] rgba, uint width, uint height, Anchor anchor, float x, float y,
        float drawWidth = 0, float drawHeight = 0, float opacity = 1, int order = 0)
    {
        var need = PixelBytes(width, height, "showOverlayImage");
        if (rgba is null || need != rgba.Length) throw new ViewException($"showOverlayImage: {width} x {height} pixels need {need} bytes (w * h * 4), not {rgba?.Length ?? 0}");
        if (opacity <= 0) throw new ViewException($"showOverlayImage: opacity {opacity}: more than 0, at most 1 (0 would be the library's 1)");
        var h = Live("cadaclysm_view_show_overlay_image");
        fixed (byte* px = NonNull(rgba))
        {
            var raw = new RawViewOverlayImage { Size = (uint)sizeof(RawViewOverlayImage), Anchor = (uint)anchor, Rgba = (IntPtr)px, Width = width, Height = height, Opacity = opacity, Order = order };
            raw.Offset[0] = x;
            raw.Offset[1] = y;
            raw.Extent[0] = drawWidth;
            raw.Extent[1] = drawHeight;
            return NewOverlay(ViewNative.cadaclysm_view_show_overlay_image(h, &raw), null, anchor);
        }
    }

    // ---- the camera

    public void Orbit(float dx, float dy) => Void("cadaclysm_view_orbit", h => ViewNative.cadaclysm_view_orbit(h, dx, dy));
    public void Pan(float dx, float dy) => Void("cadaclysm_view_pan", h => ViewNative.cadaclysm_view_pan(h, dx, dy));
    public void Zoom(float steps) => Void("cadaclysm_view_zoom", h => ViewNative.cadaclysm_view_zoom(h, steps));
    public void Look(float dx, float dy) => Void("cadaclysm_view_look", h => ViewNative.cadaclysm_view_look(h, dx, dy));
    public void Dolly(float ratio) => Void("cadaclysm_view_dolly", h => ViewNative.cadaclysm_view_dolly(h, ratio));

    /// <summary>top, front, right or iso.</summary>
    public void Standard(string name)
    {
        var which = Named(Standards, name, "standard view");
        Ok(ViewNative.cadaclysm_view_standard(Live("cadaclysm_view_standard"), which));
    }

    /// <summary>Fit the camera to everything shown.</summary>
    public void Frame() => Ok(ViewNative.cadaclysm_view_frame(Live("cadaclysm_view_frame"), 0));

    public void SetOrthographic(bool on) => Void("cadaclysm_view_set_orthographic", h => ViewNative.cadaclysm_view_set_orthographic(h, on));

    /// <summary>Whether a double click frames what it hit (off by default: it is a pick answered with
    /// Clicks 2 and the camera stays). Applies where the view takes the pick itself (its own window,
    /// pump, Run); a host reading picks frames if it chooses.</summary>
    public void SetDoubleClickFrames(bool on) =>
        Void("cadaclysm_view_set_double_click_frames", h => ViewNative.cadaclysm_view_set_double_click_frames(h, on));

    /// <summary>Moves the orbit point to `point` (x, y, z, as a pick's Point): the eye keeps its direction
    /// and distance from it, so the camera moves sideways and does not turn. Leaves fly mode. Other than
    /// three numbers is refused before the call; the library refuses a point that is not finite, or
    /// while viewports are set, with its own reason.</summary>
    public void Focus(float[] point)
    {
        if (point is null) throw new ViewException("focus: 3 numbers, not null");
        Exact(point, 3, "focus");
        var h = Live("cadaclysm_view_focus");
        fixed (float* p = point) Ok(ViewNative.cadaclysm_view_focus(h, p));
    }

    /// <summary>How a left drag moves the camera: "orbit" (about the target) or "fly" (the view turns
    /// about the eye). A fly key (W, A, S, D, E, Q) sent through Input enters fly mode and it stays
    /// after the key is let go; Tab toggles it; Frame, Standard and Focus leave it.</summary>
    public string Navigation => ViewNative.cadaclysm_view_navigation(Live("cadaclysm_view_navigation")) == NavigationFly ? "fly" : "orbit";

    /// <summary>Puts viewport `viewport`'s camera at `eye` looking at `target` (3 numbers each, world; view ABI 1.40),
    /// keeping its kind and projection: an orbit camera orbits `target` at the eye's distance, a fly camera stands at
    /// `eye`, an ortho camera turns square to the view, centred on `target`, `up` its screen up (null: +Y for a look
    /// along Z, else +Z; read only by an ortho camera).</summary>
    /// <remarks>Other than three numbers is refused before the call; the library refuses a value not finite, `eye`
    /// on `target`, a fixed camera and no such viewport with its own reason; the render view library refuses
    /// it.</remarks>
    public void SetCamera(double[] eye, double[] target, float[]? up = null, uint viewport = 0)
    {
        Exact(eye ?? throw new ViewException("camera eye: 3 numbers, not null"), 3, "camera eye");
        Exact(target ?? throw new ViewException("camera target: 3 numbers, not null"), 3, "camera target");
        if (up is not null) Exact(up, 3, "camera up");
        var h = Live("cadaclysm_view_look_at");
        fixed (double* e = eye)
        fixed (double* t = target)
        fixed (float* u = up)
            Ok(ViewNative.cadaclysm_view_look_at(h, viewport, e, t, up is null ? null : u));
    }

    /// <summary>Viewport `viewport`'s camera in <see cref="SetCamera"/>'s words (view ABI 1.40): its eye, what it
    /// looks at and its screen up.</summary>
    /// <remarks>The library refuses a viewport past the last with its own reason.</remarks>
    public CameraLook Camera(uint viewport = 0)
    {
        var eye = new double[3];
        var target = new double[3];
        var up = new float[3];
        var h = Live("cadaclysm_view_looking_at");
        fixed (double* e = eye)
        fixed (double* t = target)
        fixed (float* u = up)
            Ok(ViewNative.cadaclysm_view_looking_at(h, viewport, e, t, u));
        return new CameraLook(eye, target, up);
    }

    /// <summary>Where world point `point` is on viewport `viewport` (view ABI 1.44): its pixel {x, y} in physical pixels
    /// from the viewport's top left, y down -- the pixel <see cref="Pick(uint, uint, uint)"/> reads at the point -- as the next frame draws
    /// it. Not clipped to the viewport; null behind the eye.</summary>
    /// <remarks>The library refuses a viewport past the last or a point not finite with its own reason.</remarks>
    public double[]? Project(double[] point, uint viewport = 0)
    {
        Exact(point ?? throw new ViewException("project point: 3 numbers, not null"), 3, "project point");
        var pixel = new double[2];
        var h = Live("cadaclysm_view_project_in");
        fixed (double* p = point)
        fixed (double* o = pixel)
            Ok(ViewNative.cadaclysm_view_project_in(h, viewport, p, o));
        return double.IsNaN(pixel[0]) || double.IsNaN(pixel[1]) ? null : pixel;
    }

    public void SetViewports(IReadOnlyList<Viewport> list)
    {
        var grids = new uint[list.Count];
        for (var i = 0; i < list.Count; i++)
        {
            Exact(list[i].Rect, 4, "viewport rect");
            Exact(list[i].View, 16, "viewport view");
            Exact(list[i].Projection, 16, "viewport projection");
            Exact(list[i].Eye, 3, "viewport eye");
            grids[i] = Named(Grids, list[i].Grid ?? "none", "grid");
        }
        var handle = Live("cadaclysm_view_set_viewports");
        var raw = new RawViewViewport[list.Count];
        fixed (RawViewViewport* p = raw)
        {
            for (var i = 0; i < list.Count; i++)
            {
                p[i].Size = (uint)sizeof(RawViewViewport);
                for (var k = 0; k < 4; k++) p[i].Rect[k] = list[i].Rect[k];
                for (var k = 0; k < 16; k++) { p[i].View[k] = list[i].View[k]; p[i].Projection[k] = list[i].Projection[k]; }
                for (var k = 0; k < 3; k++) p[i].Eye[k] = list[i].Eye[k];
                p[i].Grid = grids[i];
                p[i].LayerMask = list[i].LayerMask;
            }
            Ok(ViewNative.cadaclysm_view_set_viewports(handle, p, (uint)raw.Length));
        }
    }

    /// <summary>surfaces, edges, curves, isocurves or grid.</summary>
    public void SetLayer(string name, bool on)
    {
        var which = Named(Layers, name, "layer");
        Ok(ViewNative.cadaclysm_view_set_layer(Live("cadaclysm_view_set_layer"), which, on));
    }

    /// <summary>User layer `layer`, 0..31, on or off in every viewport (all start on); see
    /// <see cref="Item.SetUserLayer"/>. A layer past 31 is refused.</summary>
    public void SetUserLayer(uint layer, bool on) => Ok(ViewNative.cadaclysm_view_set_user_layer(Live("cadaclysm_view_set_user_layer"), layer, on));

    /// <summary>The clear colour as text: `"#rgb"`, `"#rrggbb"` or a CSS colour name.</summary>
    public void SetBackground(string rgb)
    {
        if (rgb is null) throw new ViewException("background: 3 numbers, not none");
        SetBackground(ViewNative.Colour(rgb)!);
    }

    /// <summary>Three numbers, the clear colour.</summary>
    public void SetBackground(float[] rgb)
    {
        if (rgb is null) throw new ViewException("background: 3 numbers, not none");
        Exact(rgb, 3, "background");
        Void("cadaclysm_view_set_background", h => { fixed (float* c = rgb) ViewNative.cadaclysm_view_set_background(h, c); });
    }

    public string Surfaces
    {
        get => ViewNative.cadaclysm_view_surfaces(Live("cadaclysm_view_surfaces")) == 1 ? "triangles" : "exact";
        set => Ok(ViewNative.cadaclysm_view_set_surfaces(Live("cadaclysm_view_set_surfaces"), Named(SurfaceKinds, value, "surfaces")));
    }

    /// <summary>How plain parts are lit, as Python's View.lighting: "headlight" (the default) --
    /// whatever faces the camera is bright -- or "studio", a key light fixed above the scene with
    /// an ambient and a camera fill. Another name is refused before the library is called.</summary>
    public string Lighting
    {
        get => ViewNative.cadaclysm_view_lighting(Live("cadaclysm_view_lighting")) == 1 ? "studio" : "headlight";
        set => Ok(ViewNative.cadaclysm_view_set_lighting(Live("cadaclysm_view_set_lighting"), Named(LightingKinds, value, "lighting")));
    }

    /// <summary>Whether a textured material draws its texture (view ABI 1.33), as Python's View.textures:
    /// true by default; false draws each part in its colour. The terminal and render-view libraries take it
    /// and draw colours either way.</summary>
    public bool Textures
    {
        get => ViewNative.cadaclysm_view_textures(Live("cadaclysm_view_textures"));
        set => Ok(ViewNative.cadaclysm_view_set_textures(Live("cadaclysm_view_set_textures"), value));
    }

    /// <summary>How many frames a resting view and an image average, at most 256 (view ABI 1.41): translucency (a
    /// hashed alpha test) converges to the exact blend and the edges are anti-aliased. 0, the default: 16 where
    /// something is translucent, one where nothing is. The terminal and render view libraries refuse setting it.</summary>
    public uint Samples
    {
        get => ViewNative.cadaclysm_view_samples(Live("cadaclysm_view_samples"));
        set => Ok(ViewNative.cadaclysm_view_set_samples(Live("cadaclysm_view_set_samples"), value));
    }

    // CADACLYSM_VIEW_LAYER_EDGES, _CURVES and _ISOCURVES: the layers the line colours take.
    internal const uint LayerEdges = 1, LayerCurves = 2, LayerIsocurves = 3;

    /// <summary>The colour every edge draws in: <paramref name="rgb"/> -- `"#rgb"`, `"#rrggbb"` or a CSS
    /// colour name -- or, with <paramref name="fromPart"/>, each part's own colour, brightened so an edge
    /// reads over its faces (the colour kept for when it is turned off). An item's
    /// <see cref="Item.SetEdgeColour(string?)"/> draws over it.</summary>
    public void SetEdgeColour(string rgb, bool fromPart = false) => SetLineColour(LayerEdges, "edgeColour", rgb, fromPart);

    /// <summary><see cref="SetEdgeColour(string, bool)"/> with three numbers in 0..1.</summary>
    public void SetEdgeColour(float[] rgb, bool fromPart = false) => SetLineColour(LayerEdges, "edgeColour", rgb, fromPart);

    /// <summary>The edges' colour in use.</summary>
    public LineColour EdgeColour() => LineColourOf(LayerEdges);

    /// <summary>The colour every curve (a curves or lines item's) draws in: <paramref name="rgb"/>, or
    /// with <paramref name="fromPart"/> each part's own colour -- the default.</summary>
    public void SetCurveColour(string rgb, bool fromPart = false) => SetLineColour(LayerCurves, "curveColour", rgb, fromPart);

    /// <summary><see cref="SetCurveColour(string, bool)"/> with three numbers in 0..1.</summary>
    public void SetCurveColour(float[] rgb, bool fromPart = false) => SetLineColour(LayerCurves, "curveColour", rgb, fromPart);

    /// <summary>The curves' colour in use.</summary>
    public LineColour CurveColour() => LineColourOf(LayerCurves);

    /// <summary>The colour every isocurve draws in: <paramref name="rgb"/>, or with
    /// <paramref name="fromPart"/> each part's own colour.</summary>
    public void SetIsocurveColour(string rgb, bool fromPart = false) => SetLineColour(LayerIsocurves, "isocurveColour", rgb, fromPart);

    /// <summary><see cref="SetIsocurveColour(string, bool)"/> with three numbers in 0..1.</summary>
    public void SetIsocurveColour(float[] rgb, bool fromPart = false) => SetLineColour(LayerIsocurves, "isocurveColour", rgb, fromPart);

    /// <summary>The isocurves' colour in use.</summary>
    public LineColour IsocurveColour() => LineColourOf(LayerIsocurves);

    private void SetLineColour(uint layer, string what, string rgb, bool fromPart)
    {
        if (rgb is null) throw new ViewException($"{what}: a colour, not none");
        SetLineColour(layer, what, ViewNative.Colour(rgb)!, fromPart);
    }

    private void SetLineColour(uint layer, string what, float[] rgb, bool fromPart)
    {
        if (rgb is null) throw new ViewException($"{what}: 3 numbers, not none");
        Exact(rgb, 3, what);
        var h = Live("cadaclysm_view_set_line_colour");
        fixed (float* c = rgb) Ok(ViewNative.cadaclysm_view_set_line_colour(h, layer, c, fromPart ? 1u : 0u));
    }

    private LineColour LineColourOf(uint layer)
    {
        var rgb = new float[3];
        uint fromPart = 0;
        var h = Live("cadaclysm_view_line_colour");
        fixed (float* c = rgb) Ok(ViewNative.cadaclysm_view_line_colour(h, layer, c, &fromPart));
        return new LineColour(rgb, fromPart != 0);
    }

    /// <summary>A drafting colour (<see cref="Views.Colour"/>: text or numbers) as three floats; null, or none given, stays null.</summary>
    private static float[]? DraftRgb(Colour? colour, string what) =>
        global::Cadaclysm.Views.Colour.Given(colour) ? colour!.Value.Rgb(what) : null;

    /// <summary>The colours hover, selected and first points draw in, each a <see cref="Views.Colour"/> (text such as
    /// "red" or "#9cd3ff", or three numbers in 0..1); null restores that state's default.</summary>
    public unsafe void SetPointStateColours(Colour? hover = null, Colour? selected = null, Colour? first = null)
    {
        float[]? h0 = DraftRgb(hover, "hover"), s0 = DraftRgb(selected, "selected"), f0 = DraftRgb(first, "first");
        float[] h = h0 ?? new float[3], s = s0 ?? new float[3], f = f0 ?? new float[3];
        fixed (float* ph = h, ps = s, pf = f)
        {
            ViewNative.cadaclysm_view_set_point_state_colours(Live("cadaclysm_view_set_point_state_colours"), h0 is null ? null : ph, s0 is null ? null : ps, f0 is null ? null : pf);
            var why = ViewNative.LastError();
            if (why.Length > 0) throw new ViewException(why);
        }
    }

    /// <summary>Names viewport <paramref name="viewport"/> top left inside it in <paramref name="colour"/> (a
    /// <see cref="Views.Colour"/>, text or numbers; null: white); null text clears it. Text holding a NUL is refused.</summary>
    public unsafe void SetViewportLabel(uint viewport, string? text, Colour? colour = null)
    {
        if (text is not null && text.Contains('\0')) throw new ViewException($"viewport label \"{text}\": a NUL character cannot be shown (the C string ends there)");
        byte[]? utf8 = text is null ? null : System.Text.Encoding.UTF8.GetBytes(text + "\0");
        float[]? c0 = DraftRgb(colour, "colour");
        float[] c = c0 ?? new float[3];
        fixed (byte* t = utf8)
        fixed (float* pc = c)
            Ok(ViewNative.cadaclysm_view_set_viewport_label(Live("cadaclysm_view_set_viewport_label"), viewport, t, c0 is null ? null : pc));
    }

    /// <summary>Frames viewport <paramref name="viewport"/> one point inside its edge in <paramref name="colour"/> (a
    /// <see cref="Views.Colour"/>, text or numbers); null clears it.</summary>
    public unsafe void SetViewportBorder(uint viewport, Colour? colour)
    {
        float[]? c0 = DraftRgb(colour, "colour");
        float[] c = c0 ?? new float[3];
        fixed (float* pc = c)
            Ok(ViewNative.cadaclysm_view_set_viewport_border(Live("cadaclysm_view_set_viewport_border"), viewport, c0 is null ? null : pc));
    }

    /// <summary>The view-wide occluded style (see <see cref="OccludedStyle"/>); "solid" and "off" items never use it.</summary>
    public unsafe OccludedStyle OccludedStyle
    {
        get
        {
            var raw = new RawOccludedStyle { Size = (uint)sizeof(RawOccludedStyle) };
            Ok(ViewNative.cadaclysm_view_occluded_style(Live("cadaclysm_view_occluded_style"), &raw));
            float[]? colour = raw.HasColour != 0 ? new[] { raw.Colour[0], raw.Colour[1], raw.Colour[2] } : null;
            return new OccludedStyle(raw.Dash, raw.Gap, raw.Dim, colour);
        }
        set
        {
            if (value.Colour is { Length: not 3 }) throw new ArgumentException("occluded style: Colour is 3 numbers in 0..1");
            var raw = new RawOccludedStyle { Size = (uint)sizeof(RawOccludedStyle), Dash = value.Dash, Gap = value.Gap, Dim = value.Dim, HasColour = value.Colour is null ? 0u : 1u };
            if (value.Colour is { } c) { raw.Colour[0] = c[0]; raw.Colour[1] = c[1]; raw.Colour[2] = c[2]; }
            Ok(ViewNative.cadaclysm_view_set_occluded_style(Live("cadaclysm_view_set_occluded_style"), &raw));
        }
    }

    /// <summary>The number of clip-plane slots (CADACLYSM_VIEW_CLIP_PLANES, view ABI 1.31).</summary>
    public const uint ClipPlanes = 6;

    /// <summary>Sets clip-plane slot `slot` (0..5, view ABI 1.31): what lies on the side `normal` points to is hidden, in
    /// every viewport; a point is drawn only where every set plane keeps it. `cap` fills the cut of every body, `hatch`
    /// (only with a cap) lines it at `hatchAngle` radians, `hatchSpacing` apart in model units (0: automatic), each
    /// `hatchWidth` points wide (see <see cref="global::Cadaclysm.Views.ClipPlane"/>). Clips the surfaces, edges, curves,
    /// lines, points, glyphs, picks and snaps; not the grid, text, images, overlays or the machining stock.</summary>
    /// <remarks>Other than three numbers for the point or normal is refused before the call; the library refuses a slot
    /// past the last, a zero or not finite normal, a colour outside 0..1, a hatch without a cap, a negative spacing and a
    /// width above 100 points with its own reason. The terminal and render view libraries draw no clip planes and refuse
    /// every plane. 1.32: `outline` draws the cut as a line `outlineWidth` points wide (0: 1; the library refuses a
    /// width above 100 points); a viewport with a clip set of its own (SetViewportClipPlane) draws with that
    /// instead. 1.40: the cap's opacity is `capAlpha` where given, else the cap's fourth number (text or three
    /// numbers: 1); below 1 the cap is screen-door translucent (0 reads as 1; the library refuses one outside
    /// 0..1).</remarks>
    public void SetClipPlane(uint slot, double[] point, double[] normal, Colour? cap = null, Colour? hatch = null,
        float hatchAngle = 0.785398163f /* 45 degrees */, float hatchSpacing = 0f, float hatchWidth = 1f, Colour? outline = null, float outlineWidth = 1f,
        float? capAlpha = null)
    {
        var h = Live("cadaclysm_view_set_clip_plane");
        var raw = RawPlane(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth, capAlpha);
        Ok(ViewNative.cadaclysm_view_set_clip_plane(h, slot, &raw));
    }

    /// <summary>Sets clip-plane slot `slot` from a <see cref="global::Cadaclysm.Views.ClipPlane"/> (as
    /// <see cref="ClipPlane(uint)"/> answers one).</summary>
    public void SetClipPlane(uint slot, ClipPlane plane) =>
        SetClipPlane(slot, plane.Point, plane.Normal, plane.Cap, plane.Hatch, plane.HatchAngle, plane.HatchSpacing, plane.HatchWidth,
            plane.Outline, plane.OutlineWidth, plane.CapAlpha);

    private static RawClipPlane RawPlane(double[] point, double[] normal, Colour? cap, Colour? hatch,
        float hatchAngle, float hatchSpacing, float hatchWidth, Colour? outline, float outlineWidth, float? capAlpha)
    {
        Exact(point ?? throw new ViewException("clip plane point: 3 numbers, not null"), 3, "clip plane point");
        Exact(normal ?? throw new ViewException("clip plane normal: 3 numbers, not null"), 3, "clip plane normal");
        float[]? capRgb = global::Cadaclysm.Views.Colour.Given(cap) && !cap!.Value.IsNone ? cap.Value.Rgba("clip plane cap") : null;
        float[]? hatchRgb = global::Cadaclysm.Views.Colour.Given(hatch) && !hatch!.Value.IsNone ? hatch.Value.Rgb("clip plane hatch") : null;
        float[]? outlineRgb = global::Cadaclysm.Views.Colour.Given(outline) && !outline!.Value.IsNone ? outline.Value.Rgb("clip plane outline") : null;
        var raw = new RawClipPlane
        {
            Size = (uint)sizeof(RawClipPlane), Cap = capRgb is null ? 0u : 1u, Hatch = hatchRgb is null ? 0u : 1u,
            HatchAngle = hatchAngle, HatchSpacing = hatchSpacing, HatchWidth = hatchWidth,
            Outline = outlineRgb is null ? 0u : 1u, OutlineWidth = outlineWidth,
            CapAlpha = capAlpha ?? (capRgb is null ? 1f : capRgb[3]),
        };
        for (int i = 0; i < 3; i++)
        {
            raw.Point[i] = point[i];
            raw.Normal[i] = normal[i];
            if (capRgb is not null) raw.CapColour[i] = capRgb[i];
            if (hatchRgb is not null) raw.HatchColour[i] = hatchRgb[i];
            if (outlineRgb is not null) raw.OutlineColour[i] = outlineRgb[i];
        }
        return raw;
    }

    private static ClipPlane PlaneOf(in RawClipPlane raw)
    {
        var point = new[] { raw.Point[0], raw.Point[1], raw.Point[2] };
        var normal = new[] { raw.Normal[0], raw.Normal[1], raw.Normal[2] };
        float[]? capRgb = raw.Cap != 0 ? new[] { raw.CapColour[0], raw.CapColour[1], raw.CapColour[2] } : null;
        float[]? outlineRgb = raw.Outline != 0 ? new[] { raw.OutlineColour[0], raw.OutlineColour[1], raw.OutlineColour[2] } : null;
        float outlineWidth = raw.Outline != 0 ? raw.OutlineWidth : 1f;
        if (raw.Hatch == 0) return new ClipPlane(point, normal, capRgb, Outline: outlineRgb, OutlineWidth: outlineWidth, CapAlpha: raw.CapAlpha);
        return new ClipPlane(point, normal, capRgb, new[] { raw.HatchColour[0], raw.HatchColour[1], raw.HatchColour[2] },
            raw.HatchAngle, raw.HatchSpacing, raw.HatchWidth, outlineRgb, outlineWidth, raw.CapAlpha);
    }

    /// <summary>Empties clip-plane slot `slot` (view ABI 1.31); an empty slot stays so. Every view library takes it.</summary>
    /// <remarks>The library refuses a slot past the last with its own reason.</remarks>
    public void ClearClipPlane(uint slot) =>
        Ok(ViewNative.cadaclysm_view_set_clip_plane(Live("cadaclysm_view_set_clip_plane"), slot, null));

    /// <summary>Clip-plane slot `slot` (view ABI 1.31) as set, the normal of unit length; null for an empty slot (always,
    /// on the terminal and render view libraries).</summary>
    /// <remarks>The library refuses a slot past the last with its own reason.</remarks>
    public ClipPlane? ClipPlane(uint slot)
    {
        var raw = new RawClipPlane { Size = (uint)sizeof(RawClipPlane) };
        if (!ViewNative.cadaclysm_view_clip_plane(Live("cadaclysm_view_clip_plane"), slot, &raw))
        {
            var why = ViewNative.LastError();
            if (why.EndsWith("is empty", StringComparison.Ordinal)) return null;
            throw ViewNative.Failure();
        }
        return PlaneOf(raw);
    }

    /// <summary>How the view-wide clip planes combine (view ABI 1.32): <see cref="global::Cadaclysm.Views.ClipMode.Intersection"/> (the
    /// default) or <see cref="global::Cadaclysm.Views.ClipMode.Cutaway"/>; the library refuses Inherit (a viewport's). The terminal and
    /// render view libraries refuse a cutaway.</summary>
    public global::Cadaclysm.Views.ClipMode ClipMode
    {
        get => (global::Cadaclysm.Views.ClipMode)ViewNative.cadaclysm_view_clip_mode(Live("cadaclysm_view_clip_mode"));
        set => Ok(ViewNative.cadaclysm_view_set_clip_mode(Live("cadaclysm_view_set_clip_mode"), (uint)value));
    }

    /// <summary>Sets slot `slot` of viewport `viewport`'s own clip set (view ABI 1.32), as <c>SetClipPlane</c> sets the
    /// view-wide one, in that viewport only: the first gives it a set of its own (every other slot empty, mode
    /// intersection), which it then draws, picks and snaps with instead of the view-wide planes. With no viewports
    /// set, viewport 0 is the window.</summary>
    /// <remarks>The library refuses what SetClipPlane refuses, a viewport past the last and one past 7 with its own
    /// reason.</remarks>
    public void SetViewportClipPlane(uint viewport, uint slot, double[] point, double[] normal, Colour? cap = null, Colour? hatch = null,
        float hatchAngle = 0.785398163f /* 45 degrees */, float hatchSpacing = 0f, float hatchWidth = 1f, Colour? outline = null, float outlineWidth = 1f,
        float? capAlpha = null)
    {
        var h = Live("cadaclysm_view_set_viewport_clip_plane");
        var raw = RawPlane(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth, capAlpha);
        Ok(ViewNative.cadaclysm_view_set_viewport_clip_plane(h, viewport, slot, &raw));
    }

    /// <summary>Sets slot `slot` of viewport `viewport`'s own clip set from a <see cref="global::Cadaclysm.Views.ClipPlane"/>.</summary>
    public void SetViewportClipPlane(uint viewport, uint slot, ClipPlane plane) =>
        SetViewportClipPlane(viewport, slot, plane.Point, plane.Normal, plane.Cap, plane.Hatch, plane.HatchAngle, plane.HatchSpacing,
            plane.HatchWidth, plane.Outline, plane.OutlineWidth, plane.CapAlpha);

    /// <summary>Empties slot `slot` of viewport `viewport`'s own clip set (view ABI 1.32); the viewport keeps a set of
    /// its own (<see cref="SetViewportClipMode"/> with Inherit drops it).</summary>
    public void ClearViewportClipPlane(uint viewport, uint slot) =>
        Ok(ViewNative.cadaclysm_view_set_viewport_clip_plane(Live("cadaclysm_view_set_viewport_clip_plane"), viewport, slot, null));

    /// <summary>Slot `slot` of viewport `viewport`'s own clip set (view ABI 1.32), as <see cref="ClipPlane(uint)"/>
    /// answers the view-wide one; null for an empty slot or where the viewport has no set of its own (it draws with
    /// the view-wide planes).</summary>
    public ClipPlane? ViewportClipPlane(uint viewport, uint slot)
    {
        var raw = new RawClipPlane { Size = (uint)sizeof(RawClipPlane) };
        if (!ViewNative.cadaclysm_view_viewport_clip_plane(Live("cadaclysm_view_viewport_clip_plane"), viewport, slot, &raw))
        {
            var why = ViewNative.LastError();
            if (why.EndsWith("is empty", StringComparison.Ordinal) || why.EndsWith("has no clip planes of its own", StringComparison.Ordinal)) return null;
            throw ViewNative.Failure();
        }
        return PlaneOf(raw);
    }

    /// <summary>Sets viewport `viewport`'s clip mode (view ABI 1.32): Intersection or Cutaway sets its own set's mode,
    /// giving it a set of its own if it had none; Inherit drops its set, back to the view-wide one.</summary>
    /// <remarks>The library refuses a viewport past the last (past 7 for Inherit) with its own reason.</remarks>
    public void SetViewportClipMode(uint viewport, global::Cadaclysm.Views.ClipMode mode) =>
        Ok(ViewNative.cadaclysm_view_set_viewport_clip_mode(Live("cadaclysm_view_set_viewport_clip_mode"), viewport, (uint)mode));

    /// <summary>Viewport `viewport`'s clip mode (view ABI 1.32): its own set's, or Inherit where it has none.</summary>
    public global::Cadaclysm.Views.ClipMode ViewportClipMode(uint viewport) =>
        (global::Cadaclysm.Views.ClipMode)ViewNative.cadaclysm_view_viewport_clip_mode(Live("cadaclysm_view_viewport_clip_mode"), viewport);

    public bool NeedsDraw => ViewNative.cadaclysm_view_needs_draw(Live("cadaclysm_view_needs_draw"));

    /// <summary>What the view has drawn (cadaclysm_view_stats, 1.25): FramesDrawn counts only frames
    /// really drawn, so an FPS counter read from it stays right while the scene is still.</summary>
    public ViewStats Stats()
    {
        var raw = new RawViewStats { Size = (uint)sizeof(RawViewStats) };
        Ok(ViewNative.cadaclysm_view_stats(Live("cadaclysm_view_stats"), &raw));
        return new ViewStats(raw.FramesDrawn, raw.LastFrameMs, raw.LastGpuMs, raw.Triangles, raw.DrawCalls);
    }

    // ---- the rest

    /// <summary>What is under pixel (x, y) of `viewport`, or null for nothing.</summary>
    /// <remarks>A view never drawn is drawn first: the library answers a pick from the frame it
    /// has drawn. A failure other than "no answer yet" throws at once with the library's own message.</remarks>
    public Pick? Pick(uint x, uint y, uint viewport = 0)
    {
        if (!_drawn) Draw();
        var h = Live("cadaclysm_view_request_pick_in");
        Void("cadaclysm_view_request_pick_in", v => ViewNative.cadaclysm_view_request_pick_in(v, viewport, x, y));
        var output = new RawViewPick { Size = (uint)sizeof(RawViewPick), ViewportLabel = -1, Segment = uint.MaxValue };
        var waiting = "";
        for (var i = 0; i < 200; i++)
        {
            Draw();
            if (ViewNative.cadaclysm_view_pick_result(h, &output)) return PickOf(output);
            waiting = ViewNative.LastError();
            if (waiting.Length > 0 && !waiting.EndsWith("no pick result", StringComparison.Ordinal)) throw new ViewException(waiting);
            Thread.Sleep(10);
        }
        throw new ViewException($"pick: the answer never landed ({(waiting.Length > 0 ? waiting : "no error reported")})");
    }

    /// <summary>The newest pick answer that has landed, without asking or waiting (Python's
    /// `last_pick`): a click or tap in the view's own window (`Pump` lands them as it draws), a
    /// double click's (`Clicks` 2), or one an `Input` asked for, landed by the draws after it.
    /// False while none has; true with `pick` null for a click on nothing, or the pick for a hit.
    /// Each answer is read once, and a newer one replaces one not read yet.</summary>
    /// <remarks>A failure other than "no answer yet" throws the library's own message.</remarks>
    public bool LastPick(out Pick? pick)
    {
        var output = new RawViewPick { Size = (uint)sizeof(RawViewPick), ViewportLabel = -1, Segment = uint.MaxValue };
        if (ViewNative.cadaclysm_view_pick_result(Live("cadaclysm_view_pick_result"), &output))
        {
            pick = PickOf(output);
            return true;
        }
        var waiting = ViewNative.LastError();
        if (waiting.Length > 0 && !waiting.EndsWith("no pick result", StringComparison.Ordinal)) throw new ViewException(waiting);
        pick = null;
        return false;
    }

    /// <summary>CADACLYSM_VIEW_PMI_NONE (view ABI 1.35): no PMI item -- what clears a highlight, and what show_pmi and
    /// pmi_at answer for none.</summary>
    public const uint PmiNone = uint.MaxValue;

    /// <summary>The PMI item a pick landed on (view ABI 1.35): a segment of a scene's PMI lines, its label, or what
    /// lights it each name that PMI item -- the scene's <see cref="Item"/> and the item's index (as the reader's PMI
    /// calls number it, what <see cref="Item.SetPmiHighlight(uint?, float[])"/> takes); null for anything else (a
    /// null pick too).</summary>
    public (Item Scene, uint Index)? PmiAt(Pick? pick)
    {
        var h = Live("cadaclysm_view_pmi_at");
        if (pick is null) return null;
        uint scene = 0;
        var index = ViewNative.cadaclysm_view_pmi_at(h, pick.Item, pick.Segment ?? uint.MaxValue, &scene);
        if (index == PmiNone || scene == 0) return null;
        Item? item;
        lock (Registry) Registry.TryGetValue(scene, out item);
        return (item ?? new Item(this, scene, null), index);
    }

    /// <summary><see cref="SetSnap(string[], float, bool)"/> with the library's default aperture and the marker drawn:
    /// "default", "all", or any of the kinds' names; no names is "default", as Python's <c>set_snap()</c>; null switches snapping off.</summary>
    public void SetSnap(params string[]? kinds) => SetSnap(kinds, 0f, true);

    /// <summary>What a snap may land on: "default", "all", or any of "vertex", "midpoint", "centre" (a circular edge's),
    /// "quadrant", "edge", "face", "grid", "plane", and (1.30) "end", "intersection", "point" (the points
    /// <see cref="Item.SetSnapPoints"/> gave) and "alignment"; no names is "default" (the first eight and "point"), and
    /// null switches snapping off, as a view starts.
    /// `aperturePx` is how far from the cursor a point kind may lie (0: the library's default, 10 points; otherwise
    /// 2..32), `marker` whether the view draws the marker at the snap. Once on, a mouse hovering over a view in its
    /// own window snaps, and so does a click (<see cref="LastSnap"/> reads them); <see cref="Snap(uint, uint, uint)"/>
    /// asks one at any pixel. Where kinds compete, a corner beats the face it sits on.</summary>
    /// <remarks>An unknown name is refused before the call; the library refuses an aperture that is negative or not
    /// finite with its own reason.</remarks>
    public void SetSnap(string[]? kinds, float aperturePx, bool marker = true)
    {
        uint bits = 0;
        if (kinds is { Length: 0 }) bits = SnapKinds["default"];
        foreach (var name in kinds ?? Array.Empty<string>()) bits |= Named(SnapKinds, name, "snap kind");
        var raw = new RawViewSnapSettings { Size = (uint)sizeof(RawViewSnapSettings), Kinds = bits, AperturePx = aperturePx, Marker = marker ? 1u : 0u };
        Ok(ViewNative.cadaclysm_view_set_snap(Live("cadaclysm_view_set_snap"), &raw));
    }

    /// <summary>The snap under pixel (x, y) of `viewport` (see <see cref="Cadaclysm.Views.Snap"/>), or null where nothing in the
    /// kinds SetSnap chose lies there -- and always null while snapping is off.</summary>
    /// <remarks>Draws until the answer lands, as <see cref="Pick(uint, uint, uint)"/> does, a never-drawn view first.
    /// A failure other than "no answer yet" throws at once with the library's own message.</remarks>
    public Snap? Snap(uint x, uint y, uint viewport = 0)
    {
        if (!_drawn) Draw();
        var h = Live("cadaclysm_view_request_snap_in");
        Void("cadaclysm_view_request_snap_in", v => ViewNative.cadaclysm_view_request_snap_in(v, viewport, x, y));
        var output = new RawViewSnap { Size = (uint)sizeof(RawViewSnap) };
        var waiting = "";
        for (var i = 0; i < 200; i++)
        {
            Draw();
            if (ViewNative.cadaclysm_view_snap_result(h, &output)) return SnapOf(output);
            waiting = ViewNative.LastError();
            if (waiting.Length > 0 && !waiting.EndsWith("no snap result", StringComparison.Ordinal)) throw new ViewException(waiting);
            Thread.Sleep(10);
        }
        throw new ViewException($"snap: the answer never landed ({(waiting.Length > 0 ? waiting : "no error reported")})");
    }

    /// <summary>The newest snap answer that has landed, without asking or waiting (Python's `last_snap`): a hover or
    /// click in the view's own window (`Pump` lands them as it draws), or one asked with Snap's request. False while
    /// none has; true with `snap` null when the snap found nothing, or the snap. Each answer is read once; a hover's
    /// never replaces a click's not read yet.</summary>
    /// <remarks>A failure other than "no answer yet" throws the library's own message.</remarks>
    public bool LastSnap(out Snap? snap)
    {
        var output = new RawViewSnap { Size = (uint)sizeof(RawViewSnap) };
        if (ViewNative.cadaclysm_view_snap_result(Live("cadaclysm_view_snap_result"), &output))
        {
            snap = SnapOf(output);
            return true;
        }
        var waiting = ViewNative.LastError();
        if (waiting.Length > 0 && !waiting.EndsWith("no snap result", StringComparison.Ordinal)) throw new ViewException(waiting);
        snap = null;
        return false;
    }

    /// <summary>Hides the snap marker and drops any snap asked or answered and not yet read.</summary>
    public void ClearSnap() => Void("cadaclysm_view_clear_snap", h => ViewNative.cadaclysm_view_clear_snap(h));

    /// <summary>How many items are shown (view ABI 1.37): meshes, scenes, solids, lines, curves, points, text, images,
    /// stocks and overlays, whatever <see cref="Item.Remove"/> takes. What a scene's PMI draws is not counted.</summary>
    public uint ItemCount() => ViewNative.cadaclysm_view_item_count(Live("cadaclysm_view_item_count"));

    /// <summary>The shown items in drawing order (view ABI 1.37): the scene's items as they were shown, then the
    /// overlays. An item this wrapper made is the object it returned; one it has no object for is an
    /// <see cref="Item"/> made from the id.</summary>
    public IReadOnlyList<Item> Items()
    {
        var h = Live("cadaclysm_view_items");
        for (;;)
        {
            uint total = ViewNative.cadaclysm_view_items(h, null, 0);
            var ids = new uint[Math.Max(total, 1u)];
            uint got;
            fixed (uint* p = ids) got = ViewNative.cadaclysm_view_items(h, p, total);
            if (got > total) continue;   // items came between the calls: ask again
            var list = new List<Item>((int)got);
            lock (Registry)
                for (int i = 0; i < got; i++)
                    list.Add(Registry.TryGetValue(ids[i], out var known) ? known : new Item(this, ids[i], null));
            return list;
        }
    }

    /// <summary>Takes every item away in one call (view ABI 1.44), overlays too: a fresh start -- the next item shown is
    /// framed as a new view's first. The camera, style, lighting and viewports stay.</summary>
    public void Clear()
    {
        Ok(ViewNative.cadaclysm_view_clear(Live("cadaclysm_view_clear")));
        lock (Registry)
        {
            foreach (var item in Registry.Values) item.Shown = null;
            Registry.Clear();
        }
    }

    /// <summary>The ground grid's look (view ABI 1.37): `axes` marks the two lines through the world origin, `step` is the line spacing
    /// and `extent` its half-size in world units (null: automatic, from the scene), and `fit` is how automatic values
    /// follow the scene: "steady" (the default), "follow" (laid again as items come and go) or "hold" (kept as first
    /// laid).</summary>
    /// <remarks>An unknown `fit` and a non-finite `step` or `extent` are refused before the call; the library refuses
    /// a negative one with its own reason. The render view library refuses the call.</remarks>
    public void SetGrid(bool axes = false, double? step = null, double? extent = null, string fit = "steady")
    {
        uint code = Named(GridFits, fit, "SetGrid fit");
        double s = FiniteOr0(step, "SetGrid step"), e = FiniteOr0(extent, "SetGrid extent");
        Ok(ViewNative.cadaclysm_view_set_grid_style(Live("cadaclysm_view_set_grid_style"), axes ? 1u : 0u, s, e, code));
    }

    /// <summary>The plane "grid" and "plane" snaps land on, in place of the ground grid: through `origin`, its grid
    /// lines along `xAxis` (default 1, 0, 0) and across it, `step` apart (0: the ground grid's spacing), square to
    /// `normal` (default 0, 0, 1). The axes need not be unit length, but must not be parallel. A null `origin`
    /// puts the ground grid back.</summary>
    /// <remarks>Other than three numbers is refused before the call; the library refuses a value that is not finite,
    /// a negative step and parallel or zero axes with its own reason.</remarks>
    public void SetWorkPlane(double[]? origin, double[]? xAxis = null, double[]? normal = null, double step = 0)
    {
        if (origin is null)
        {
            Ok(ViewNative.cadaclysm_view_clear_work_plane(Live("cadaclysm_view_clear_work_plane")));
            return;
        }
        double[] o = Exact(origin, 3, "work plane origin")!, x = Exact(xAxis ?? new[] { 1.0, 0, 0 }, 3, "work plane xAxis")!,
            n = Exact(normal ?? new[] { 0.0, 0, 1 }, 3, "work plane normal")!;
        var h = Live("cadaclysm_view_set_work_plane");
        fixed (double* po = o, px = x, pn = n) Ok(ViewNative.cadaclysm_view_set_work_plane(h, po, px, pn, step));
    }

    /// <summary>A CadaclysmViewSnap as the answer: null for kind 0 (nothing snapped); Edge null where the snap is on
    /// no edge (Python's `_snap_dict`).</summary>
    internal static Snap? SnapOf(RawViewSnap raw) =>
        raw.Kind == 0 ? null : SnapOf(raw.Kind, raw.Point, raw.Item, raw.Node, raw.Face, raw.Edge, raw.Tangent, raw.Axis, raw.Radius,
            raw.DistancePx, raw.Clicks, raw.Label, raw.Locked, raw.LockedAngle, raw.GuideCount, raw.Guides);

    /// <summary>An input event's snap: the frozen 1.22 fields, and the 1.30 ones from the event's own tail.</summary>
    internal static Snap? SnapOf(RawViewInputEvent raw) =>
        raw.Snap.Kind == 0 ? null : SnapOf(raw.Snap.Kind, raw.Snap.Point, raw.Snap.Item, raw.Snap.Node, raw.Snap.Face, raw.Snap.Edge,
            raw.Snap.Tangent, raw.Snap.Axis, raw.Snap.Radius, raw.Snap.DistancePx, raw.Snap.Clicks,
            raw.SnapLabel, raw.SnapLocked, raw.SnapLockedAngle, raw.SnapGuideCount, raw.SnapGuides);

    private static Snap SnapOf(uint kind, double* point, uint item, uint node, uint face, uint edge, float* tangent, float* axis,
        double radius, float distancePx, uint clicks, byte* label, uint locked, float lockedAngle, uint guideCount, double* guides)
    {
        var n = 0;
        while (n < 32 && label[n] != 0) n++;
        var drawn = new SnapGuide[Math.Min(guideCount, 2u)];
        for (var g = 0; g < drawn.Length; g++)
            drawn[g] = new SnapGuide(new[] { guides[6 * g], guides[6 * g + 1], guides[6 * g + 2] },
                new[] { guides[6 * g + 3], guides[6 * g + 4], guides[6 * g + 5] });
        return new Snap(SnapKinds.FirstOrDefault(k => k.Value == kind && k.Key != "all" && k.Key != "default").Key ?? kind.ToString(),
            new[] { point[0], point[1], point[2] }, item, node, face,
            edge == SnapNoEdge ? null : (uint?)edge,
            new[] { tangent[0], tangent[1], tangent[2] }, new[] { axis[0], axis[1], axis[2] },
            radius, distancePx, clicks, System.Text.Encoding.UTF8.GetString(label, n), locked != 0 ? lockedAngle : null, drawn);
    }

    /// <summary>The angle lock (view ABI 1.30): snaps that land on no point kind turn about `point` (world, three numbers)
    /// onto the nearest multiple of `step` radians (0 &lt; step &lt;= π; default 15°), in the work plane's directions or the plane facing
    /// the eye; the answer is kind "plane" with its LockedAngle and the lock's ray as its guide. Null clears it (a NULL
    /// point goes to the library, the step ignored).</summary>
    /// <remarks>Other than three numbers is refused before the call; the library refuses a point that is not finite and a
    /// step out of range with its own reason. The terminal and render view libraries refuse it.</remarks>
    public void SetSnapBase(double[]? point, float step = 0.261799388f /* 15 degrees */)
    {
        var h = Live("cadaclysm_view_set_snap_base");
        if (point is null)
        {
            Ok(ViewNative.cadaclysm_view_set_snap_base(h, null, step));
            return;
        }
        Exact(point, 3, "snap base");
        var xyz = new[] { (float)point[0], (float)point[1], (float)point[2] };
        fixed (float* p = xyz) Ok(ViewNative.cadaclysm_view_set_snap_base(h, p, step));
    }

    /// <summary>How far a pick reaches for lines, curves, points and glyphs (view ABI 1.30), in points (times the screen
    /// density): 0 restores the default, 4; others clamp to 1..32. Faces are always the pixel's. The terminal and render
    /// view libraries keep it, but their picks are face picks.</summary>
    /// <remarks>The library refuses a negative size or one that is not finite with its own reason.</remarks>
    public void SetPickAperture(float points) =>
        Ok(ViewNative.cadaclysm_view_set_pick_aperture(Live("cadaclysm_view_set_pick_aperture"), points));

    /// <summary>What lies in a rectangle of `viewport` (view ABI 1.30; device pixels from its top left, a negative `w` or
    /// `h` flipping it), CPU only: with `crossing`, everything with a visible part inside, else what lies wholly inside
    /// and is visible. Hidden things come only drawn x-ray or on top; text, images, overlays, viewport labels, machining
    /// stocks and isocurves are left out. Every hit, sorted by item, kind and index (see <see cref="RectHit"/>); an
    /// exact item shown with no mesh has edges here, no faces. A rectangle wholly off the viewport, and a lost device,
    /// answer none.</summary>
    /// <remarks>The library refuses a rectangle that is not finite and an unknown viewport with its own reason; the
    /// render view library refuses the call.</remarks>
    public RectHit[] PickRect(float x, float y, float w, float h, bool crossing = true, uint viewport = 0)
    {
        var v = Live("cadaclysm_view_pick_rect");
        var buf = new RawViewRectHit[64];
        nuint n;
        fixed (RawViewRectHit* p = buf) n = ViewNative.cadaclysm_view_pick_rect(v, viewport, x, y, w, h, crossing, p, (nuint)buf.Length);
        if (n == 0)
        {
            var why = ViewNative.LastError();   // this call's own refusal: the library cleared the error first
            if (why.Length > 0) throw new ViewException(why);
        }
        if (n > (nuint)buf.Length)
        {
            buf = new RawViewRectHit[(int)n];   // the count rule: asked again with a buffer of the total
            fixed (RawViewRectHit* p = buf) n = ViewNative.cadaclysm_view_pick_rect(v, viewport, x, y, w, h, crossing, p, (nuint)buf.Length);
        }
        var hits = new RectHit[(int)Math.Min(n, (nuint)buf.Length)];
        for (var i = 0; i < hits.Length; i++)
        {
            var kind = buf[i].Kind;
            hits[i] = new RectHit(buf[i].Item, HitKinds.FirstOrDefault(k => k.Value == kind).Key ?? kind.ToString(), buf[i].Index);
        }
        return hits;
    }

    public void Draw() { Ok(ViewNative.cadaclysm_view_draw(Live("cadaclysm_view_draw"))); _drawn = true; }

    /// <summary>The oldest input event the view's own window handled and not handed out yet (view ABI 1.26),
    /// without waiting: false, with `e` null, while none waits. Read between <see cref="ViewLibrary.Pump"/>s,
    /// or let <see cref="Run(Func{ViewInputEvent, bool})"/> hand them over. A view in a host's window, or
    /// offscreen, queues nothing. Still answers once the window has closed.</summary>
    /// <remarks>A failure other than "no event" throws the library's own message.</remarks>
    public bool NextEvent(out ViewInputEvent? e)
    {
        if (Environment.CurrentManagedThreadId != _thread) throw new ViewException("cadaclysm_view_next_event: a view belongs to the thread that made it");
        if (_handle.IsClosed) throw new ViewException("cadaclysm_view_next_event: the view is closed");
        var raw = NewInputEvent();
        if (ViewNative.cadaclysm_view_next_event(_handle, &raw))
        {
            e = EventOf(raw, _yUp);
            return true;
        }
        var why = ViewNative.LastError();
        if (why.Length > 0 && !why.EndsWith("no event", StringComparison.Ordinal)) throw new ViewException(why);
        e = null;
        return false;
    }

    /// <summary>Closes the view's own window as its close button does (view ABI 1.26): <see cref="Closed"/> turns
    /// true, a <see cref="CloseEvent"/> is queued and a loop around Pump ends; Dispose still owes the destroy.
    /// Nothing for a window already closed; a view in a host's window, or offscreen, has none to close.</summary>
    public void CloseWindow()
    {
        if (!_handle.IsClosed && _windowClosed) return;
        Ok(ViewNative.cadaclysm_view_close(Live("cadaclysm_view_close")));
        MarkClosed();
    }

    /// <summary>Runs the window on this thread, handing each input event to `onEvent` as the window handles it
    /// (view ABI 1.26); returning false closes the window and ends the run. The callback may change the scene or
    /// the camera: it is called between pumps, never from inside the library. The <see cref="CloseEvent"/> is
    /// handed over last when the window closes by itself (Escape, its close button). Returns the camera the
    /// window closed on and the last pick, as <see cref="Run()"/> does.</summary>
    public Camera Run(Func<ViewInputEvent, bool> onEvent)
    {
        ArgumentNullException.ThrowIfNull(onEvent);
        Camera? closedOn = null;
        Pick? picked = null;
        var stopping = false;
        while (closedOn is null)
        {
            var state = _windowClosed ? 2u : ViewNative.cadaclysm_view_pump(Live("cadaclysm_view_pump"), 16);
            if (state != 1 && state != 2) throw ViewNative.Failure();
            while (closedOn is null && NextEvent(out var e))
            {
                if (e is PickEvent p) picked = p.Pick;
                if (e is CloseEvent c)
                {
                    closedOn = c.Camera;
                    if (!stopping) onEvent(e);
                }
                else if (!stopping && !onEvent(e!))
                {
                    stopping = true;
                    CloseWindow();
                }
            }
            if (state == 2 && closedOn is null) throw new ViewException("run: the window closed with no close event");
        }
        // The answer the last click left for LastPick, taken as Run() takes it; else the last pick event's.
        var raw = new RawViewPick { Size = (uint)sizeof(RawViewPick), ViewportLabel = -1, Segment = uint.MaxValue };
        if (ViewNative.cadaclysm_view_pick_result(_handle, &raw)) picked = PickOf(raw);
        MarkClosed();
        return closedOn with { Pick = picked };
    }

    /// <summary>The CADACLYSM_VIEW_INPUT_EVENT_* kinds by number, and the CADACLYSM_VIEW_MOD_* bits (1.26).</summary>
    internal const uint ModShift = 1, ModCtrl = 2, ModAlt = 4, ModMeta = 8;

    /// <summary>The buffer next_event fills: its size, and the tail at the none values (no viewport label, no segment),
    /// which is what an older library that leaves the tail alone answers.</summary>
    internal static RawViewInputEvent NewInputEvent() =>
        new() { Size = (uint)sizeof(RawViewInputEvent), PickViewportLabel = -1, PickSegment = uint.MaxValue };

    /// <summary>A CadaclysmViewInputEvent as its record.</summary>
    internal static ViewInputEvent EventOf(RawViewInputEvent raw, bool yUp)
    {
        bool shift = (raw.Modifiers & ModShift) != 0, ctrl = (raw.Modifiers & ModCtrl) != 0, alt = (raw.Modifiers & ModAlt) != 0, meta = (raw.Modifiers & ModMeta) != 0;
        var code = raw.Pointer;
        var pointer = Pointers.FirstOrDefault(p => p.Value == code).Key ?? code.ToString();
        ViewInputEvent e = raw.Kind switch
        {
            1 => new PointerEvent("down", raw.X, raw.Y, raw.Button, shift, ctrl, alt, meta, pointer, raw.PointerId),
            2 => new PointerEvent("move", raw.X, raw.Y, raw.Button, shift, ctrl, alt, meta, pointer, raw.PointerId),
            3 => new PointerEvent("up", raw.X, raw.Y, raw.Button, shift, ctrl, alt, meta, pointer, raw.PointerId),
            4 => new WheelEvent(raw.X, raw.Y, raw.WheelY, shift, ctrl, alt, meta),
            5 or 6 => new KeyEvent(KeyName(raw), raw.Kind == 5, shift, ctrl, alt, meta, raw.Repeat != 0),
            7 => new ResizeEvent(raw.Width, raw.Height),
            8 => new PickEvent(PickOf(raw.Pick, raw.PickViewportLabel, raw.PickSegment, raw.PickDistancePx, raw.PickHasT, raw.PickT)),
            9 => new SnapEvent(SnapOf(raw)),
            10 => new CloseEvent(CameraOf(new[] { raw.Camera.Eye[0], raw.Camera.Eye[1], raw.Camera.Eye[2] },
                new[] { raw.Camera.Target[0], raw.Camera.Target[1], raw.Camera.Target[2] },
                new[] { raw.Camera.Up[0], raw.Camera.Up[1], raw.Camera.Up[2] }, raw.Camera.Orthographic != 0, null, yUp)),
            11 => new TimelineEvent(),
            _ => throw new ViewException($"next_event: kind {raw.Kind} is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows"),
        };
        return e with { TimeMs = raw.TimeMs, Dropped = raw.Dropped };
    }

    private static string KeyName(RawViewInputEvent raw)
    {
        var n = 0;
        while (n < 32 && raw.Key[n] != 0) n++;
        return System.Text.Encoding.UTF8.GetString(raw.Key, n);
    }

    /// <summary>Blocks until the window is closed; the camera it ended on and the last pick.</summary>
    public Camera Run()
    {
        var h = Live("cadaclysm_view_run");
        var cam = new RawViewCamera { Size = (uint)sizeof(RawViewCamera) };
        var pick = new RawViewPick { Size = (uint)sizeof(RawViewPick), ViewportLabel = -1, Segment = uint.MaxValue };
        Ok(ViewNative.cadaclysm_view_run(h, &cam, &pick));
        MarkClosed();
        float[] eye = { cam.Eye[0], cam.Eye[1], cam.Eye[2] }, target = { cam.Target[0], cam.Target[1], cam.Target[2] }, up = { cam.Up[0], cam.Up[1], cam.Up[2] };
        return CameraOf(eye, target, up, cam.Orthographic != 0, PickOf(pick), _yUp);
    }

    /// <summary>A CadaclysmViewPick as the answer: null for no item; Point only where the library set
    /// has_point (Python's `_pick_dict`).</summary>
    internal static Pick? PickOf(RawViewPick raw) =>
        raw.Item == 0 && raw.ViewportLabel < 0 ? null : new Pick(raw.Item, raw.Node, raw.Face, raw.Clicks,
            raw.HasPoint != 0 ? new[] { raw.Point[0], raw.Point[1], raw.Point[2] } : null, raw.Overlay != 0, raw.ViewportLabel,
            raw.Segment == SnapNoEdge ? null : raw.Segment, raw.DistancePx, raw.HasT != 0 ? raw.T : null);

    /// <summary>An input event's pick (CadaclysmViewEventPick) as the answer, as PickOf reads a pick; the label, segment
    /// and distance are the event's own tail.</summary>
    internal static Pick? PickOf(RawViewEventPick raw, int label, uint segment, float distancePx, uint hasT = 0, double t = 0) =>
        raw.Item == 0 && label < 0 ? null : new Pick(raw.Item, raw.Node, raw.Face, raw.Clicks,
            raw.HasPoint != 0 ? new[] { raw.Point[0], raw.Point[1], raw.Point[2] } : null, raw.Overlay != 0, label,
            segment == SnapNoEdge ? null : segment, distancePx, hasT != 0 ? t : null);

    /// <summary>The buffer a frame of `width` x `height` is read into: a size nobody can allocate is the wrapper's error.</summary>
    internal static byte[] FrameBuffer(ulong width, ulong height)
    {
        var n = PixelBytes(width, height, "image");
        if (n > Array.MaxLength) throw new ViewException($"image: {width} x {height} pixels ({n} bytes) is too large to read back");
        return new byte[n];
    }

    /// <summary>One frame read back, RGBA8, rows from the top.</summary>
    public ViewImage Image()
    {
        var h = Live("cadaclysm_view_image");
        uint w, ht;
        Ok(ViewNative.cadaclysm_view_size(h, &w, &ht));   // the size the next frame is drawn at
        var rgba = FrameBuffer(w, ht);
        fixed (byte* p = rgba) Ok(ViewNative.cadaclysm_view_image(h, p, (nuint)rgba.Length));
        return new ViewImage((int)w, (int)ht, rgba);
    }

    /// <summary>The frame as a PNG, through System.IO.Compression -- no imaging library.</summary>
    public void Save(string path)
    {
        var img = Image();
        var stride = img.Width * 4;
        var raw = new byte[(stride + 1) * img.Height];
        for (var y = 0; y < img.Height; y++) Buffer.BlockCopy(img.Rgba, y * stride, raw, y * (stride + 1) + 1, stride);
        using var z = new MemoryStream();
        using (var deflate = new ZLibStream(z, CompressionLevel.Optimal, leaveOpen: true)) deflate.Write(raw);
        using var png = new MemoryStream();
        png.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 });
        var ihdr = new byte[13];
        Be32(ihdr, 0, (uint)img.Width); Be32(ihdr, 4, (uint)img.Height); ihdr[8] = 8; ihdr[9] = 6;
        Chunk(png, "IHDR", ihdr);
        Chunk(png, "IDAT", z.ToArray());
        Chunk(png, "IEND", Array.Empty<byte>());
        File.WriteAllBytes(path, png.ToArray());
    }

    private static readonly uint[] Crc = Enumerable.Range(0, 256).Select(n =>
    {
        var c = (uint)n;
        for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
        return c;
    }).ToArray();

    private static void Be32(byte[] b, int at, uint v) { b[at] = (byte)(v >> 24); b[at + 1] = (byte)(v >> 16); b[at + 2] = (byte)(v >> 8); b[at + 3] = (byte)v; }

    private static void Chunk(Stream s, string type, byte[] data)
    {
        var head = new byte[4]; Be32(head, 0, (uint)data.Length); s.Write(head);
        var body = new byte[4 + data.Length];
        System.Text.Encoding.ASCII.GetBytes(type).CopyTo(body, 0);
        data.CopyTo(body, 4);
        s.Write(body);
        var c = 0xFFFFFFFFu;
        foreach (var b in body) c = Crc[(c ^ b) & 0xFF] ^ (c >> 8);
        var tail = new byte[4]; Be32(tail, 0, c ^ 0xFFFFFFFFu); s.Write(tail);
    }

    /// <summary>Hands the gesture handler one event; the INPUT_* bits it asks of the host.</summary>
    public uint Input(ViewEvent e)
    {
        var kind = Named(Events, e.Type, "event type");
        var pointer = Named(Pointers, e.Pointer ?? "mouse", "pointer");
        var h = Live("cadaclysm_view_input");
        var key = e.Key is null ? IntPtr.Zero : Marshal.StringToCoTaskMemUTF8(e.Key);
        try
        {
            var raw = new RawViewEvent
            {
                Size = (uint)sizeof(RawViewEvent), Kind = kind,
                PointerId = e.PointerId, Pointer = pointer, Button = e.Button, Shift = e.Shift ? 1u : 0u,
                X = e.X, Y = e.Y, WheelY = e.WheelY, Key = key, KeyDown = e.KeyDown ? 1u : 0u,
                TimeMs = e.TimeMs == 0 ? Environment.TickCount64 : e.TimeMs,
            };
            var bits = ViewNative.cadaclysm_view_input(h, &raw);
            if (bits == 0 && ViewNative.LastError().Length > 0) throw ViewNative.Failure();
            // Escape on a window of the view's own ends it as the user closing it does; Dispose still owes the destroy.
            if ((bits & InputClose) != 0 && _own) MarkClosed();
            return bits;
        }
        finally
        {
            if (key != IntPtr.Zero) Marshal.FreeCoTaskMem(key);
        }
    }

    public void Resize(uint width, uint height) => Ok(ViewNative.cadaclysm_view_resize(Live("cadaclysm_view_resize"), width, height));

    /// <summary>What Image() reads, in physical pixels.</summary>
    public (uint Width, uint Height) Size
    {
        get
        {
            var h = Live("cadaclysm_view_size");
            uint w, ht;
            Ok(ViewNative.cadaclysm_view_size(h, &w, &ht));
            return (w, ht);
        }
    }

    /// <summary>Levels of detail: parts of `minTriangles` or more (0: the library's 2,048) get coarser
    /// levels, built in the background after each show; a moving frame draws as `motion` says --
    /// "detailed" or "smooth" (refines once the camera rests, see <see cref="WakeMs"/>). null turns levels off.</summary>
    public void SetLod(string? motion = "detailed", uint minTriangles = 0)
    {
        if (motion is null) { Ok(ViewNative.cadaclysm_view_set_lod(Live("cadaclysm_view_set_lod"), null)); return; }
        var lod = new RawViewLod { Size = (uint)sizeof(RawViewLod), MinTriangles = minTriangles, Motion = Named(LodMotion, motion, "motion") };
        Ok(ViewNative.cadaclysm_view_set_lod(Live("cadaclysm_view_set_lod"), &lod));
    }

    /// <summary>Milliseconds until NeedsDraw turns true by itself; 0 when a draw is owed now, null when none is coming.</summary>
    public uint? WakeMs { get { var ms = ViewNative.cadaclysm_view_wake_ms(Live("cadaclysm_view_wake_ms")); return ms == NoneComing ? null : ms; } }

    /// <summary>The window closed (its close button, Escape, the end of Run): calls now throw "the window is closed".</summary>
    private void MarkClosed()
    {
        _windowClosed = true;
        lock (Open) Open.Remove(this);
    }

    /// <summary>Destroy the view and its window. Idempotent.</summary>
    public void Dispose()
    {
        if (!_handle.IsClosed && Environment.CurrentManagedThreadId != _thread)
            throw new ViewException("close: a view belongs to the thread that made it");
        lock (Open) Open.Remove(this);
        _handle.Dispose();   // destroy first: the library lets go of what it shows, then the items drop it
        lock (Registry)
        {
            foreach (var item in Registry.Values) item.Shown = null;
            Registry.Clear();
        }
    }

    /// <summary>Removes every item that shows `obj` (a Scene, directly or through one of its nodes) from
    /// every live view before its handle is freed: a shown scene must stay open until its item is removed
    /// or the view destroyed. Scene.Close() calls it first. A view of this thread whose window the user
    /// closed is disposed instead. A view made on another thread cannot be called from this one: when one
    /// still shows `obj`, this throws after this thread's views are done, and the scene stays open
    /// (it leaks rather than crashes) -- Python's rule. Loads no library: only a view that exists is touched.</summary>
    internal static void Release(object obj)
    {
        List<View> views;
        lock (Alive)
        {
            Alive.RemoveAll(r => !r.TryGetTarget(out var v) || v._handle.IsClosed);
            views = Alive.Select(r => r.TryGetTarget(out var v) ? v : null).OfType<View>().ToList();
        }
        var foreign = 0;
        foreach (var v in views)
        {
            if (v._handle.IsClosed) continue;
            List<Item> showing;
            lock (v.Registry) showing = v.Registry.Values.Where(i => ReferenceEquals(i.Shown, obj) || (i.Shown is Node n && ReferenceEquals(n.Scene, obj))).ToList();
            if (showing.Count == 0) continue;
            if (v._thread != Environment.CurrentManagedThreadId) foreign++;
            else if (v._windowClosed) v.Dispose();
            else foreach (var i in showing) i.Remove();
        }
        if (foreign > 0)
            throw new ViewException($"{foreign} view(s) made on another thread still show this -- close them from their own thread first; it stays open until then");
    }

    internal static int PumpAll(uint timeoutMs)
    {
        View[] alive;
        lock (Open) alive = Open.Where(v => !v._handle.IsClosed && !v._windowClosed && v._thread == Environment.CurrentManagedThreadId).ToArray();
        if (alive.Length == 0)
        {
            if (timeoutMs > 0) Thread.Sleep((int)Math.Min(timeoutMs, int.MaxValue));   // with no window of its own, a loop around Pump does not spin
        }
        else
        {
            var wait = timeoutMs;
            ViewException? first = null;
            foreach (var v in alive)
            {
                var answer = ViewNative.cadaclysm_view_pump(v._handle, wait);
                wait = 0;
                if (answer == 2) v.MarkClosed();
                else if (answer != 1) first ??= ViewNative.Failure();
            }
            if (first is not null) throw first;
        }
        lock (Open) return Open.Count(v => !v._windowClosed);
    }

    // ---- show() and view() on the objects

    /// <summary>cadaclysm_view.py's _camera: azimuth and elevation, in radians, as Show takes them.</summary>
    internal static Camera CameraOf(float[] eye, float[] target, float[] up, bool ortho, Pick? pick, bool yUp)
    {
        double[] d = { eye[0] - target[0], eye[1] - target[1], eye[2] - target[2] };
        double[] u = { up[0], up[1], up[2] };
        if (yUp) { d = new[] { d[0], -d[2], d[1] }; u = new[] { u[0], -u[2], u[1] }; }
        var length = Math.Sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
        if (length == 0) length = 1;
        for (var i = 0; i < 3; i++) d[i] /= length;
        double azimuth;
        if (Math.Sqrt(d[0] * d[0] + d[1] * d[1]) < 1e-4)
        {
            var sign = d[2] < 0 ? -1.0 : 1.0;
            azimuth = Math.Atan2(-sign * u[1], -sign * u[0]);
        }
        else azimuth = Math.Atan2(d[1], d[0]);
        var elevation = Math.Asin(Math.Clamp(d[2], -1, 1));
        return new Camera(eye, target, up, ortho, azimuth, elevation, pick);
    }

    /// <summary>The camera the options ask for, as Python's _aim and _zoom: the top view straight down,
    /// any other angle an orbit from the front, then frame(0), then `fit` (a node's FrameNode), and only
    /// then the zoom, since framing resets the distance a zoom sets. The camera calls are not checked, as
    /// Python's are; `fit`'s own refusals are.</summary>
    internal void Aim(ShowOptions o, Action fit)
    {
        var b = Views[o.View];
        var az = o.Azimuth ?? b.Az;
        var el = o.Elevation ?? b.El;
        var h = Live("cadaclysm_view_standard");
        if (el >= Math.PI / 2 - 1e-9 && Math.Abs(az + Math.PI / 2) <= 1e-9) ViewNative.cadaclysm_view_standard(h, Standards["top"]);
        else
        {
            ViewNative.cadaclysm_view_standard(h, Standards["front"]);
            var dx = (float)(-(az + Math.PI / 2) / OrbitPerPixel);
            var dy = (float)(el / OrbitPerPixel);
            if (dx != 0 || dy != 0) ViewNative.cadaclysm_view_orbit(h, dx, dy);
        }
        ViewNative.cadaclysm_view_frame(h, 0);
        fit();
        if (o.Zoom is > 0) ViewNative.cadaclysm_view_zoom(h, (float)(Math.Log(o.Zoom.Value) / -Math.Log(ZoomPerStep)));
    }

    private static Scene? SceneOf(object obj) => obj as Scene ?? (obj as Node)?.Scene;

    /// <summary>The scene's file name (a node is titled by its scene, as Python's present is); "Solid" for a solid.</summary>
    internal static string TitleOf(object obj) => SceneOf(obj) is { } scene ? System.IO.Path.GetFileName(scene.Path) : "Solid";

    /// <summary>obj.Show() (`orbit` false) and obj.View() (true): a fresh view; on a window library it
    /// runs until the window is closed, on the terminal Show() prints a still.</summary>
    /// <remarks>`transforms`, for a scene: one posed world transform per node (Pose.Show), set on its item before drawing.</remarks>
    internal static Camera? Present(object obj, ShowOptions? options, bool orbit, IReadOnlyList<double[]>? transforms = null)
    {
        var o = options ?? new ShowOptions();
        var kind = transforms is not null ? "Pose" : obj is Scene ? "Scene" : obj is Node ? "Node" : "Solid";
        if (o.Tolerance is not null && kind != "Solid")
            throw new ViewException($"{kind}.{(orbit ? "View" : "Show")} takes no tolerance: a document is drawn at the tolerance it was read with");
        if (o.View is null || !Views.ContainsKey(o.View))
            throw new ViewException($"view \"{o.View}\": one of {string.Join(", ", Views.Keys.Order(StringComparer.Ordinal))}");
        var up = (o.Up ?? SceneOf(obj)?.DefaultUp ?? "z").ToLowerInvariant();
        if (up != "y" && up != "z") throw new ViewException($"up \"{o.Up}\": 'y' or 'z'");
        var wgpu = ViewLibrary.Kind == "wgpu";
        var viewOptions = new ViewOptions(o.Title ?? TitleOf(obj), o.Width, o.Height, "exact", up);
        // What the program printed goes out before the library writes a still (or a window's
        // messages) to the same output, as Python's present flushes.
        Console.Out.Flush();
        Console.Error.Flush();
        using var v = OwnView is null ? new View(viewOptions) : OwnView(viewOptions);
#pragma warning disable CS0618 // RgbText, obsolete, is still honoured and wins for one release
        var item = o.RgbText is not null ? v.Show(obj, o.RgbText, o.Tolerance ?? 0.05)
            : o.Rgb is { Text: { } text } ? v.Show(obj, text, o.Tolerance ?? 0.05)
            : v.Show(obj, o.Rgb is { } rgb && !rgb.IsNone ? rgb.Values : null, o.Tolerance ?? 0.05);
#pragma warning restore CS0618
        if (transforms is not null) item.SetNodeTransforms(transforms);
        v.SetLayer("edges", o.Edges);
        v.Aim(o, obj is Node node ? () => item.FrameNode(node.Index) : () => { });
        if (!orbit && !wgpu) { v.Draw(); return null; }
        var camera = RunOwn is null ? v.Run() : RunOwn(v);
        return orbit ? camera : null;
    }
}
